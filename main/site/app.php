<?php
/**
 * app.php — actions only the mobile app uses. The web portal never calls this file.
 *
 *   token_issue      POST  Swap the session of a fresh sign-in (auth.php "login", cookie + csrf) for app tokens. The browser-style session is
 *                          ended; from then on the app sends "Authorization: Bearer <access_token>" to every endpoint.
 *                          The sign-in rules (password check, Rohan / HPCL / SAP No. tabs, outlet checks) stay in ONE place: auth.php.
 *   token_refresh    POST  { refresh_token } -> a new pair. The old pair stops working. A refresh token used twice signs that device out.
 *   token_revoke     POST  (bearer) sign this device out; { all: true } signs out every app session of the account.
 *   app_version      GET   ?platform=android|ios -> min_app_version, latest, update_url, message (no sign-in needed).
 *   device_register  POST  (bearer) { fcm_token, platform, app_version } -> the phone can receive push notifications for this account.
 *   device_unregister POST (bearer) { fcm_token }
 *   push_test        POST  (bearer) sends a test notification to this account's phones -> { server_on, registered, phones, sent, why }
 *   doc_check        POST  (bearer, multipart: kind = pod, file = a picture) -> { checked, stamp, signature, note } or { checked: false, why }
 *   notifications    GET   (bearer) the app's bell: { unread, items: [{id, title, body, type, ref, age, read}] }, newest 50
 *   notifications_read POST (bearer) { ids: [..] } or { all: true } -> { unread }
 *
 * Errors use the portal's format: { ok: false, error: "...", code?: "..." } with the HTTP status.
 */
require_once __DIR__ . '/app-auth.php';   // bearer token -> session (must come before session_start)

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

/** Version gate of the app. Edit these values when a new app version is published (or a too old one must stop working). */
const APP_VERSION_INFO = [
    'min_app_version' => '1.0.0',
    'latest'          => '1.0.0',
    'update_url'      => ['android' => '', 'ios' => ''],   // store links, once the app is published
    'message'         => '',
];

$body   = json_decode((string)file_get_contents('php://input'), true);
if (!is_array($body)) $body = [];
$action = (string)($_GET['action'] ?? ($body['action'] ?? ''));
$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';

function appOut(array $data): void { echo json_encode(['ok' => true] + $data); exit; }
function appPost(string $method): void { if ($method !== 'POST') appFail(405, 'Use POST for this action.'); }

/** The signed-in app session (bearer), or 401. */
function appNeedToken(): array {
    $t = $GLOBALS['APP_TOKEN'];
    if (!$t) appFail(401, 'Not authenticated. Please sign in again.', 'token_missing');
    return $t;
}

/** Make a new token pair for an account; returns the response fields. */
function appIssue(PDO $pdo, string $family, string $userKey, bool $isOutlet, string $passFp, bool $mustChange, string $device, string $platform, array $sess, ?int $accessTtl = null): array {
    $access  = appNewToken();
    $refresh = appNewToken();
    $ttl = $accessTtl ?? APP_ACCESS_TTL;
    $now = time();
    $pdo->prepare("INSERT INTO `" . APP_T_TOKENS . "` (family, user_key, is_outlet, access_hash, refresh_hash, access_expires, refresh_expires, pass_fp, must_change, device, platform, created_at)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)")
        ->execute([$family, $userKey, $isOutlet ? 1 : 0, appHash($access), appHash($refresh), appDate($now + $ttl), appDate($now + APP_REFRESH_TTL),
                   $passFp, $mustChange ? 1 : 0, mb_substr($device, 0, 150), $platform, appNow()]);
    return [
        'access_token'       => $access,
        'refresh_token'      => $refresh,
        'token_type'         => 'Bearer',
        'expires_in'         => $ttl,
        'refresh_expires_in' => APP_REFRESH_TTL,
        'csrf'               => appCsrf(appHash($access)),
        'user'               => $sess,
        'pages'              => appPages($sess),
        'must_change_password' => $mustChange,
    ];
}

/** How many of this account's notifications are unread. */
function appUnread(PDO $pdo, array $t): int {
    $st = $pdo->prepare("SELECT COUNT(*) FROM `" . APP_T_NOTES . "` WHERE user_key = ? AND is_outlet = ? AND read_at IS NULL");
    $st->execute([(string)$t['user_key'], (int)$t['is_outlet']]);
    return (int)$st->fetchColumn();
}

function appPlatform($p): string { return in_array($p, ['android', 'ios'], true) ? $p : ''; }

try {
    $pdo = ouDb();
    appEnsure($pdo);
} catch (Throwable $e) {
    error_log('app.php DB: ' . $e->getMessage());
    appFail(500, 'Database connection failed.');
}

switch ($action) {

    case 'app_version': {
        $p = appPlatform($_GET['platform'] ?? '');
        $i = APP_VERSION_INFO;
        appOut(['min_app_version' => $i['min_app_version'], 'latest' => $i['latest'], 'update_url' => $p !== '' ? (string)$i['update_url'][$p] : '', 'message' => $i['message']]);
    }

    case 'token_issue': {
        appPost($method);
        // needs the cookie session of auth.php "login" (and its csrf), not a bearer token
        session_start();
        $u = $_SESSION['hpcl_user'] ?? null;
        if (!$u || empty($u['username'])) appFail(401, 'Not authenticated. Please sign in again.', 'session_missing');
        $have = (string)($_SESSION['csrf_token'] ?? '');
        if ($have === '' || !hash_equals($have, (string)($body['csrf'] ?? ''))) appFail(403, 'Invalid security token. Please refresh the page and try again.');
        $isOutlet = !empty($u['outlet']);
        $key = !empty($u['distributor']) ? 'dist:' . $u['username'] : (string)$u['username'];   // a Distributor lives in its own table
        $acc = appAccount($key, $isOutlet);
        if (!$acc) appFail(401, 'This account no longer exists.');
        [$sess, $fp] = $acc;
        $ttl = null;
        if (defined('APP_TEST_HOOKS') && APP_TEST_HOOKS && isset($body['access_ttl'])) $ttl = max(1, (int)$body['access_ttl']);   // dev only: lets the contract check test expiry
        $out = appIssue($pdo, bin2hex(random_bytes(16)), $key, $isOutlet, $fp, !empty($_SESSION['must_change_password']),
                        (string)($body['device'] ?? ''), appPlatform($body['platform'] ?? ''), $sess, $ttl);
        // the browser-style session of this sign-in is not needed any more
        $_SESSION = [];
        session_destroy();
        appOut($out);
    }

    case 'token_refresh': {
        appPost($method);
        $rt = (string)($body['refresh_token'] ?? '');
        if (!preg_match('/^[A-Za-z0-9_\-]{20,200}$/', $rt)) appFail(400, 'refresh_token is required.');
        $pdo->beginTransaction();
        $st = $pdo->prepare("SELECT * FROM `" . APP_T_TOKENS . "` WHERE refresh_hash = ? FOR UPDATE");
        $st->execute([appHash($rt)]);
        $t = $st->fetch();
        if (!$t) { $pdo->rollBack(); appFail(401, 'Your session is not valid. Please sign in again.', 'token_invalid'); }
        if ($t['revoked_at'] !== null) {
            // a refresh token that was already exchanged: somebody holds a copy -> sign the whole session out
            if ($t['revoked_reason'] === 'rotated') { $pdo->commit(); appRevokeFamily($pdo, (string)$t['family'], 'reuse_detected'); appFail(401, 'You have been signed out. Please sign in again.', 'token_revoked'); }
            $pdo->rollBack(); appFail(401, 'You have been signed out. Please sign in again.', 'token_revoked');
        }
        if (appTime((string)$t['refresh_expires']) <= time()) { $pdo->rollBack(); appFail(401, 'Your session has expired. Please sign in again.', 'refresh_expired'); }
        $acc = appAccount((string)$t['user_key'], (bool)$t['is_outlet']);
        if (!$acc) { $pdo->commit(); appRevokeFamily($pdo, (string)$t['family'], 'account_gone'); appFail(401, 'This account no longer exists.', 'token_revoked'); }
        [$sess, $fp] = $acc;
        if (!hash_equals((string)$t['pass_fp'], $fp)) { $pdo->commit(); appRevokeFamily($pdo, (string)$t['family'], 'password_changed'); appFail(401, 'Your password was changed. Please sign in again.', 'token_revoked'); }
        $pdo->prepare("UPDATE `" . APP_T_TOKENS . "` SET revoked_at = ?, revoked_reason = 'rotated' WHERE id = ?")->execute([appNow(), $t['id']]);
        $ttl = null;
        if (defined('APP_TEST_HOOKS') && APP_TEST_HOOKS && isset($body['access_ttl'])) $ttl = max(1, (int)$body['access_ttl']);
        $out = appIssue($pdo, (string)$t['family'], (string)$t['user_key'], (bool)$t['is_outlet'], $fp, (bool)$t['must_change'], (string)$t['device'], (string)$t['platform'], $sess, $ttl);
        $pdo->commit();
        appOut($out);
    }

    case 'token_revoke': {
        appPost($method);
        $t = appNeedToken();
        if (!empty($body['all'])) appRevokeUser($pdo, (string)$t['user_key'], (bool)$t['is_outlet'], 'signed_out_all');
        else appRevokeFamily($pdo, (string)$t['family'], 'signed_out');
        appOut([]);
    }

    case 'device_register': {
        appPost($method);
        $t = appNeedToken();
        $fcm = trim((string)($body['fcm_token'] ?? ''));
        if ($fcm === '' || strlen($fcm) > 4096) appFail(422, 'fcm_token is required.');
        $platform = appPlatform($body['platform'] ?? '');
        if ($platform === '') appFail(422, 'platform must be android or ios.');
        $ver = mb_substr((string)($body['app_version'] ?? ''), 0, 20);
        $now = appNow();
        // one row per phone token: a phone that signs in with another account moves to that account
        $pdo->prepare("INSERT INTO `" . APP_T_DEVICES . "` (token_hash, fcm_token, user_key, is_outlet, family, platform, app_version, created_at, last_seen_at)
                       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                       ON DUPLICATE KEY UPDATE user_key = VALUES(user_key), is_outlet = VALUES(is_outlet), family = VALUES(family), platform = VALUES(platform),
                                               app_version = VALUES(app_version), last_seen_at = VALUES(last_seen_at)")
            ->execute([hash('sha256', $fcm), $fcm, (string)$t['user_key'], (int)$t['is_outlet'], (string)$t['family'], $platform, $ver, $now, $now]);
        appOut([]);
    }

    case 'device_unregister': {
        appPost($method);
        $t = appNeedToken();
        $fcm = trim((string)($body['fcm_token'] ?? ''));
        if ($fcm === '') appFail(422, 'fcm_token is required.');
        $pdo->prepare("DELETE FROM `" . APP_T_DEVICES . "` WHERE token_hash = ? AND user_key = ? AND is_outlet = ?")->execute([hash('sha256', $fcm), (string)$t['user_key'], (int)$t['is_outlet']]);
        appOut([]);
    }

    case 'push_test': {
        appPost($method);
        $t = appNeedToken();
        require_once __DIR__ . '/app-push.php';
        appOut(appPushTest($pdo, $t));
    }

    case 'doc_check': {
        appPost($method);
        appNeedToken();
        require_once __DIR__ . '/app-doccheck.php';
        appOut(appDocCheck($_FILES['file'] ?? null, (string)($_POST['kind'] ?? '')));
    }

    case 'notifications': {
        $t = appNeedToken();
        $st = $pdo->prepare("SELECT id, title, body, type, ref_id, created_at, read_at FROM `" . APP_T_NOTES . "` WHERE user_key = ? AND is_outlet = ? ORDER BY id DESC LIMIT 50");
        $st->execute([(string)$t['user_key'], (int)$t['is_outlet']]);
        $items = [];
        foreach ($st->fetchAll() as $r) $items[] = ['id' => (int)$r['id'], 'title' => $r['title'], 'body' => $r['body'], 'type' => $r['type'], 'ref' => (int)$r['ref_id'],
                                                   'age' => max(0, time() - appTime((string)$r['created_at'])), 'read' => $r['read_at'] !== null];   // age in seconds: the phone's clock zone does not matter
        appOut(['unread' => appUnread($pdo, $t), 'items' => $items]);
    }

    case 'notifications_read': {
        appPost($method);
        $t = appNeedToken();
        $sql = "UPDATE `" . APP_T_NOTES . "` SET read_at = ? WHERE user_key = ? AND is_outlet = ? AND read_at IS NULL";   // only ever this account's own
        $args = [appNow(), (string)$t['user_key'], (int)$t['is_outlet']];
        if (empty($body['all'])) {
            $ids = array_slice(array_values(array_unique(array_filter(array_map('intval', (array)($body['ids'] ?? []))))), 0, 200);
            if (!$ids) appFail(422, 'ids or all is required.');
            $sql .= " AND id IN (" . implode(',', array_fill(0, count($ids), '?')) . ")";
            $args = array_merge($args, $ids);
        }
        $pdo->prepare($sql)->execute($args);
        appOut(['unread' => appUnread($pdo, $t)]);
    }

    default:
        appFail(400, 'Unknown action.');
}
