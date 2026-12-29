<?php
/**
 * app-push.php — the mobile app's notifications: the history behind its bell, and push (Firebase Cloud Messaging, HTTP v1). The web portal behaves
 * the same with or without it.
 *
 * Push is switched on in config.php:  define('FCM_SERVICE_ACCOUNT', '/home/CPANELUSER/rohan-secrets/firebase-service-account.json');
 * That is the key file from the Firebase console, kept OUTSIDE public_html. Not defined = nothing is sent (the history is still kept).
 *
 * ordLogEvent() / poLog() call appPushQueue(). When the answer has gone out, appPushFlush() reads the database again (so a change that was
 * rolled back tells nobody), finds who it concerns with the same rules the pages use, records it for each and sends. Short texts, no amounts.
 * The person who did it is told too when it concerns them (28 Dec 2026, user's decision: placing an order you may approve yourself must show up).
 * Included by orders.php (the rules used here - ordUser, ordScope, ordAwaitCond ... - are its own) and by app.php for the test button.
 */
require_once __DIR__ . '/app-auth.php';

/** The events somebody is told about: the ones behind the web's badges and its "waiting for your approval" message. */
const APP_PUSH_EVENTS = [
    'order' => ['submitted', 'approved', 'rejected', 'return_requested', 'return_approved', 'return_rejected'],
    'po'    => ['placed', 'approved', 'rejected'],
];
/** Group of messages => [title of one, title of several (%d), type the app opens for one, type for several]. */
const APP_PUSH_TEXT = [
    'approve'         => ['Order waiting for your approval', '%d orders are waiting for your approval', 'order', 'approvals'],
    'approved'        => ['Order approved', '%d of your orders were approved', 'order', 'orders'],
    'rejected'        => ['Order rejected', '%d of your orders were rejected', 'order', 'orders'],
    'return_wait'     => ['Return waiting for your approval', '%d returns are waiting for your approval', 'returns', 'returns'],
    'return_approved' => ['Return approved', '%d of your returns were approved', 'order', 'returns'],
    'return_rejected' => ['Return rejected', '%d of your returns were rejected', 'order', 'returns'],
    'po_new'          => ['New Purchase Order', '%d new Purchase Orders', 'purchase', 'purchase'],
    'po_approved'     => ['Purchase Order approved', '%d Purchase Orders were approved', 'dpo', 'dpo'],
    'po_rejected'     => ['Purchase Order rejected', '%d Purchase Orders were rejected', 'dpo', 'dpo'],
];

function appPushOn(): bool { return defined('FCM_SERVICE_ACCOUNT') && FCM_SERVICE_ACCOUNT !== ''; }

/** Remember an order / Purchase Order event; it is recorded and sent after the request has been answered. */
function appPushQueue(string $kind, int $id, string $action, string $actor): void {
    if (!in_array($action, APP_PUSH_EVENTS[$kind] ?? [], true)) return;
    if (!isset($GLOBALS['APP_PUSH'])) register_shutdown_function('appPushFlush');
    $GLOBALS['APP_PUSH'][] = ['kind' => $kind, 'id' => $id, 'action' => $action, 'actor' => $actor];
}

function appPushFlush(): void {
    $events = $GLOBALS['APP_PUSH'] ?? [];
    $GLOBALS['APP_PUSH'] = [];
    if (!$events) return;
    try {
        ignore_user_abort(true);
        set_time_limit(60);
        if (session_status() === PHP_SESSION_ACTIVE) session_write_close();   // other requests of this user are not held up; nothing below is saved in it
        if (function_exists('fastcgi_finish_request')) fastcgi_finish_request();
        elseif (function_exists('litespeed_finish_request')) litespeed_finish_request();
        $pdo = ordDB();
        $accounts = appPushAccounts($pdo);
        if (!$accounts) return;   // nobody uses the app
        $all = appPushMessages($pdo, $events, $accounts);
        if (appPushOn()) appPushSend($pdo, $all);
    } catch (Throwable $e) {
        error_log('app-push: ' . $e->getMessage());
    }
}

/**
 * The accounts that have used the app (they get a history), each with the phones of its sign-ins that are still good (not signed out, not
 * expired, password unchanged): "0:username" (outlet login: "1:...") => [token hash => phone].
 */
function appPushAccounts(PDO $pdo): array {
    appEnsure($pdo);
    $out = []; $now = [];
    foreach ($pdo->query("SELECT DISTINCT user_key, is_outlet FROM `" . APP_T_TOKENS . "`")->fetchAll() as $r) {
        $acc = (int)$r['is_outlet'] . ':' . $r['user_key'];
        $a = appAccount((string)$r['user_key'], (bool)$r['is_outlet']);
        if ($a) { $out[$acc] = []; $now[$acc] = $a[1]; continue; }
        // the account was removed: its history goes too, so a later account of the same name does not see it
        $pdo->prepare("DELETE FROM `" . APP_T_NOTES . "` WHERE user_key = ? AND is_outlet = ?")->execute([$r['user_key'], (int)$r['is_outlet']]);
    }
    $st = $pdo->prepare("SELECT d.token_hash, d.fcm_token, d.platform, d.user_key, d.is_outlet, t.pass_fp FROM `" . APP_T_DEVICES . "` d
                         JOIN `" . APP_T_TOKENS . "` t ON t.family = d.family AND t.revoked_at IS NULL AND t.refresh_expires > ?");
    $st->execute([appNow()]);
    foreach ($st->fetchAll() as $r) {
        $acc = (int)$r['is_outlet'] . ':' . $r['user_key'];
        if (isset($now[$acc]) && hash_equals((string)$r['pass_fp'], $now[$acc])) $out[$acc][$r['token_hash']] = $r;
    }
    return $out;
}

/** What the pages treat the users.php account $name as, or null when it has no access to orders. */
function appPushOfficer(string $name): ?array {
    $_SESSION['hpcl_user'] = ['username' => $name];   // only read by ordUser(); the real session is already closed
    $GLOBALS['ORD_FAIL_THROWS'] = true;
    try { return ordUser(); }
    catch (RuntimeException $e) { return null; }
    finally { unset($GLOBALS['ORD_FAIL_THROWS']); }
}

/** Record the queued events for the accounts they concern (from what the database says now) and return what to push: account => [message, ...]. */
function appPushMessages(PDO $pdo, array $events, array $accounts): array {
    $want = [];   // action => [id => who did it]
    foreach ($events as $e) $want[$e['kind'] . ':' . $e['action']][$e['id']] = $e['actor'];

    $found = [];  // account => group => [id => line]
    $add = function (string $acc, string $group, int $id, string $line) use (&$found, $accounts) {
        if (isset($accounts[$acc])) $found[$acc][$group][$id] = $line;
    };
    $marks = fn(array $a) => implode(',', array_fill(0, count($a), '?'));

    // the orders concerned
    $ids = [];
    foreach ($want as $k => $v) if (strncmp($k, 'order:', 6) === 0) $ids += $v;
    $ids = array_keys($ids);
    $orders = []; $returns = [];
    if ($ids) {
        $st = $pdo->prepare("SELECT id, order_ref, outlet, status, created_by, placed_role, decided_by_name FROM `" . ORD_T . "` WHERE id IN (" . $marks($ids) . ")");
        $st->execute($ids);
        foreach ($st->fetchAll() as $r) $orders[(int)$r['id']] = $r;
        $st = $pdo->prepare("SELECT order_id, status, requested_by, decided_by_name FROM `" . ORD_T_RET . "` WHERE order_id IN (" . $marks($ids) . ") ORDER BY id");
        $st->execute($ids);
        foreach ($st->fetchAll() as $r) $returns[(int)$r['order_id']] = $r;   // the latest one wins
    }
    $line = fn(int $id) => ($orders[$id]['order_ref'] ?: sprintf('RE-ORD-%06d', $id)) . ' · ' . $orders[$id]['outlet'];

    // the person who asked hears the answer
    foreach (['approved', 'rejected'] as $a) {
        foreach ($want["order:$a"] ?? [] as $id => $actor) {
            $o = $orders[$id] ?? null;
            if (!$o || $o['status'] !== $a) continue;
            $acc = ($o['placed_role'] === 'hpcl_outlet' ? '1:' : '0:') . $o['created_by'];
            $add($acc, $a, $id, $line($id) . "\n" . ucfirst($a) . ' by ' . $o['decided_by_name']);
        }
        foreach ($want["order:return_$a"] ?? [] as $id => $actor) {
            $r = $returns[$id] ?? null;
            if (!$r || !isset($orders[$id]) || $r['status'] !== $a) continue;
            foreach (['0:', '1:'] as $p) $add($p . $r['requested_by'], "return_$a", $id, $line($id) . "\n" . ucfirst($a) . ' by ' . $r['decided_by_name']);
        }
    }

    // the officers who decide hear that something is waiting (outlet and Distributor logins decide nothing)
    $new = $want['order:submitted'] ?? [];
    $ret = $want['order:return_requested'] ?? [];
    if ($new || $ret) {
        $users = usersLoad();
        foreach (array_keys($accounts) as $acc) {
            $name = substr($acc, 2);
            if ($acc[0] !== '0' || !isset($users[$name]) || !($me = appPushOfficer($name))) continue;
            [$scope, $sp] = ordScope($me);
            if ($new) {
                [$wc, $wp] = ordAwaitCond($me);
                $st = $pdo->prepare("SELECT o.id FROM `" . ORD_T . "` o WHERE o.id IN (" . $marks($new) . ") AND o.status = 'pending' AND ($scope) AND ($wc)");
                $st->execute(array_merge(array_keys($new), $sp, $wp));
                foreach ($st->fetchAll(PDO::FETCH_COLUMN) as $id) $add($acc, 'approve', (int)$id, $line((int)$id));
            }
            if ($ret && ordRetMayDecide($pdo, $me)) {
                [$dSql, $dP] = ordRetDecidable($me);
                $st = $pdo->prepare("SELECT r.order_id FROM `" . ORD_T_RET . "` r JOIN `" . ORD_T . "` o ON o.id = r.order_id WHERE r.order_id IN (" . $marks($ret) . ") AND $scope$dSql");
                $st->execute(array_merge(array_keys($ret), $sp, $dP));
                foreach ($st->fetchAll(PDO::FETCH_COLUMN) as $id) $add($acc, 'return_wait', (int)$id, $line((int)$id));
            }
        }
    }

    // Purchase Orders: a new one goes to the Rohan Energy Super Admins, the decision to its Distributor
    $pos = ($want['po:placed'] ?? []) + ($want['po:approved'] ?? []) + ($want['po:rejected'] ?? []);
    if ($pos) {
        $st = $pdo->prepare("SELECT p.id, p.status, d.username, d.label FROM `" . PO_T . "` p JOIN `" . PO_T_DIST . "` d ON d.id = p.dist_id WHERE p.id IN (" . $marks($pos) . ")");
        $st->execute(array_keys($pos));
        $rows = [];
        foreach ($st->fetchAll() as $r) $rows[(int)$r['id']] = $r;
        foreach ($want['po:placed'] ?? [] as $id => $_) {
            $p = $rows[$id] ?? null;
            if (!$p || $p['status'] !== 'pending') continue;
            foreach (usersLoad() as $name => $u) if (($u['role'] ?? '') === 'superadmin' && ($u['org'] ?? null) !== 'hpcl') $add('0:' . $name, 'po_new', $id, poNo($id) . ' from ' . $p['label']);
        }
        foreach (['approved', 'rejected'] as $a) {
            foreach ($want["po:$a"] ?? [] as $id => $_) {
                $p = $rows[$id] ?? null;
                if ($p && $p['status'] === $a) $add('0:dist:' . $p['username'], "po_$a", $id, poNo($id));
            }
        }
    }

    // one history row each; the push is one per row, or one summary for several of a kind in one go (a split order, a bulk upload)
    if ($found) $pdo->prepare("DELETE FROM `" . APP_T_NOTES . "` WHERE created_at < ?")->execute([appDate(time() - 90 * 86400)]);
    $ins = $pdo->prepare("INSERT INTO `" . APP_T_NOTES . "` (user_key, is_outlet, title, body, type, ref_id, created_at) VALUES (?,?,?,?,?,?,?)");
    $out = [];
    foreach ($found as $acc => $groups) {
        foreach ($groups as $group => $lines) {
            [$one, $many, $oneType, $manyType] = APP_PUSH_TEXT[$group];
            $nids = [];
            foreach ($lines as $id => $text) {
                $ins->execute([substr($acc, 2), (int)$acc[0], $one, mb_substr($text, 0, 500), $oneType, $id, appNow()]);
                $nids[] = (int)$pdo->lastInsertId();
            }
            $n = count($lines);
            // nid: the history row(s) this push stands for, so tapping it marks them read
            $out[$acc][] = $n === 1 ? ['title' => $one, 'body' => reset($lines), 'type' => $oneType, 'id' => (string)array_key_first($lines), 'nid' => (string)$nids[0]]
                                    : ['title' => sprintf($many, $n), 'body' => 'Open the app to see them.', 'type' => $manyType, 'id' => '', 'nid' => implode(',', array_slice($nids, 0, 100))];
        }
    }
    return ['phones' => $accounts, 'messages' => $out];
}

/** The FCM message for one phone. Android: data only, the app draws the notification (with the logo); iPhone: the system draws it. */
function appPushPayload(array $phone, array $m): array {
    $msg = ['token' => $phone['fcm_token'], 'data' => ['title' => $m['title'], 'body' => $m['body'], 'type' => $m['type'], 'id' => $m['id'], 'nid' => $m['nid']]];
    if ($phone['platform'] === 'ios') {
        $msg['notification'] = ['title' => $m['title'], 'body' => $m['body']];
        $msg['apns'] = ['payload' => ['aps' => ['sound' => 'default']]];
    } else {
        $msg['android'] = ['priority' => 'HIGH'];
    }
    return ['message' => $msg];
}

function appPushCurl(string $url, string $body, array $headers) {
    $ch = curl_init($url);
    curl_setopt_array($ch, [CURLOPT_POST => true, CURLOPT_POSTFIELDS => $body, CURLOPT_HTTPHEADER => $headers, CURLOPT_RETURNTRANSFER => true,
                            CURLOPT_CONNECTTIMEOUT => 5, CURLOPT_TIMEOUT => 10]);
    // a Windows PHP (local development) has no certificate list of its own: use the one of Windows
    if (PHP_OS_FAMILY === 'Windows' && defined('CURLSSLOPT_NATIVE_CA')) curl_setopt($ch, CURLOPT_SSL_OPTIONS, CURLSSLOPT_NATIVE_CA);
    return $ch;
}

/** Why a send cannot work: to the server's error log, and kept for the test button (appPushTest). */
function appPushWhy(string $why): void { $GLOBALS['APP_PUSH_WHY'] = $why; error_log('app-push: ' . $why); }

/** The service-account key file of config.php, or null (with the reason in appPushWhy). */
function appPushKey(): ?array {
    if (!function_exists('curl_init') || !function_exists('openssl_sign')) { appPushWhy('PHP on the server is missing the curl or openssl extension'); return null; }
    $path = realpath(FCM_SERVICE_ACCOUNT);
    if ($path === false) { appPushWhy('the key file named in config.php (FCM_SERVICE_ACCOUNT) was not found'); return null; }
    foreach ([__DIR__, (string)($_SERVER['DOCUMENT_ROOT'] ?? '')] as $web) {
        $web = $web !== '' ? realpath($web) : false;
        if ($web !== false && strncmp($path, $web . DIRECTORY_SEPARATOR, strlen($web) + 1) === 0) {
            appPushWhy('the key file is inside the web folder, where it could be downloaded. Move it outside public_html (and make a new key)');
            return null;
        }
    }
    $k = json_decode((string)file_get_contents($path), true);
    if (!is_array($k) || empty($k['client_email']) || empty($k['private_key']) || empty($k['project_id']) || empty($k['token_uri'])) {
        appPushWhy('FCM_SERVICE_ACCOUNT is not a service-account key file');
        return null;
    }
    return $k + ['path' => $path];
}

/** Google's one-hour access token for the key (kept next to the key file, so it is not asked for every time). */
function appPushAccessToken(array $key): ?string {
    $cache = $key['path'] . '.token';
    $c = json_decode((string)@file_get_contents($cache), true);
    if (is_array($c) && ($c['for'] ?? '') === $key['client_email'] && (int)($c['exp'] ?? 0) > time() + 60) return (string)$c['token'];

    $b64 = fn(string $s) => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
    $now = time();
    $jwt = $b64(json_encode(['alg' => 'RS256', 'typ' => 'JWT'])) . '.' . $b64(json_encode(['iss' => $key['client_email'],
        'scope' => 'https://www.googleapis.com/auth/firebase.messaging', 'aud' => $key['token_uri'], 'iat' => $now, 'exp' => $now + 3600]));
    if (!openssl_sign($jwt, $sig, $key['private_key'], OPENSSL_ALGO_SHA256)) { appPushWhy('the private key could not be used'); return null; }

    $ch = appPushCurl((string)$key['token_uri'], http_build_query(['grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion' => $jwt . '.' . $b64($sig)]),
                      ['Content-Type: application/x-www-form-urlencoded']);
    $res = curl_exec($ch);
    $j = json_decode((string)$res, true);
    if (!is_array($j) || empty($j['access_token'])) { appPushWhy('Google sign-in failed: ' . ($res === false ? curl_error($ch) : substr((string)$res, 0, 200))); return null; }
    @file_put_contents($cache, json_encode(['for' => $key['client_email'], 'token' => $j['access_token'], 'exp' => $now + (int)($j['expires_in'] ?? 3600)]), LOCK_EX);
    @chmod($cache, 0600);
    return (string)$j['access_token'];
}

/** Send everything, 20 at a time. A phone Firebase no longer knows (app removed) is forgotten. */
function appPushSend(PDO $pdo, array $all): int {
    $queue = []; $sent = 0;
    foreach ($all['messages'] as $acc => $list) foreach ($all['phones'][$acc] as $phone) foreach ($list as $m) $queue[] = [$phone, $m];
    if (!$queue || !($key = appPushKey()) || !($access = appPushAccessToken($key))) return 0;

    $base = (defined('APP_TEST_HOOKS') && APP_TEST_HOOKS && defined('FCM_API_BASE')) ? FCM_API_BASE : 'https://fcm.googleapis.com';   // tests use a stand-in
    $url = $base . '/v1/projects/' . rawurlencode($key['project_id']) . '/messages:send';
    $headers = ['Authorization: Bearer ' . $access, 'Content-Type: application/json'];
    $gone = $pdo->prepare("DELETE FROM `" . APP_T_DEVICES . "` WHERE token_hash = ?");

    foreach (array_chunk($queue, 20) as $chunk) {
        $multi = curl_multi_init();
        $handles = [];
        foreach ($chunk as [$phone, $m]) {
            $ch = appPushCurl($url, json_encode(appPushPayload($phone, $m), JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE), $headers);
            curl_multi_add_handle($multi, $ch);
            $handles[] = [$ch, $phone['token_hash']];
        }
        do {
            $status = curl_multi_exec($multi, $running);
            if ($running) curl_multi_select($multi, 1.0);
        } while ($running && $status === CURLM_OK);
        foreach ($handles as [$ch, $hash]) {
            $code = (int)curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
            $res = (string)curl_multi_getcontent($ch);
            if ($code === 200) $sent++;
            elseif ($code === 404 || str_contains($res, 'UNREGISTERED')) { $gone->execute([$hash]); appPushWhy('Firebase no longer knows this phone: sign out and in again'); }
            else appPushWhy('send failed (' . $code . '): ' . ($res !== '' ? substr($res, 0, 200) : curl_error($ch)));
            curl_multi_remove_handle($multi, $ch);
        }
        curl_multi_close($multi);
    }
    return $sent;
}

/** The app's "Send a test notification": to the phones of the signed-in account, saying at which step it fails. $t: the request's token row. */
function appPushTest(PDO $pdo, array $t): array {
    $st = $pdo->prepare("SELECT token_hash, fcm_token, platform, family FROM `" . APP_T_DEVICES . "` WHERE user_key = ? AND is_outlet = ?");
    $st->execute([(string)$t['user_key'], (int)$t['is_outlet']]);
    $phones = $st->fetchAll();
    $out = ['server_on' => appPushOn(), 'registered' => in_array((string)$t['family'], array_column($phones, 'family'), true), 'phones' => count($phones), 'sent' => 0, 'why' => ''];
    if (!$out['server_on']) return ['why' => 'push is not set up on the server: config.php has no FCM_SERVICE_ACCOUNT line'] + $out;
    if (!$phones) return ['why' => 'the server has no phone for this account: allow notifications, then sign out and in again'] + $out;
    $GLOBALS['APP_PUSH_WHY'] = '';
    $msg = ['title' => 'Test notification', 'body' => 'Notifications are working on this phone.', 'type' => 'test', 'id' => '', 'nid' => ''];
    $out['sent'] = appPushSend($pdo, ['phones' => ['me' => $phones], 'messages' => ['me' => [$msg]]]);
    if ($out['sent'] === 0) $out['why'] = (string)($GLOBALS['APP_PUSH_WHY'] ?? '') ?: 'nothing was sent';
    return $out;
}
