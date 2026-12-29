<?php
/**
 * app-auth.php — sign-in for the mobile app with a bearer token (the web portal keeps its session cookie).
 *
 * WHAT IT DOES, in plain terms
 *   Every endpoint (auth.php, orders.php, api.php, mis.php, app.php) loads this file FIRST, before it starts its PHP session.
 *   - A request WITHOUT "Authorization: Bearer ..." (every request of the web portal): this file does nothing at all.
 *   - A request WITH a token: the token is looked up (only its SHA-256 hash is stored), checked (not expired, not revoked, the account still
 *     exists, its password has not changed since the token was issued) and then the PHP session of this ONE request is filled with exactly the
 *     same values a browser sign-in puts there ($_SESSION['hpcl_user'] and a CSRF token). The endpoints then run unchanged: they re-read the
 *     account and check every permission as they always do.
 *   The token session lives only in memory for that request (nothing is written to the session folder, no cookie is sent).
 *   session_destroy() in token mode (sign out, or "this account no longer exists") revokes the token.
 *
 * Tokens: an access token (1 hour) + a refresh token (30 days, renewed at every refresh). Refreshing replaces both; presenting a refresh token
 * that was already used revokes the whole sign-in (a stolen copy stops working for everybody). See app.php for issue / refresh / revoke.
 */
require_once __DIR__ . '/config.php';
require_once __DIR__ . '/users-store.php';
require_once __DIR__ . '/outlet-users.php';

const APP_T_TOKENS  = 'portal_app_tokens';
const APP_T_DEVICES = 'portal_app_devices';
const APP_T_NOTES   = 'portal_app_notifications';   // the app's bell: what each account was told
const APP_ACCESS_TTL  = 3600;            // seconds: access token
const APP_REFRESH_TTL = 30 * 86400;      // seconds: refresh token (sliding: every refresh starts a new 30 days)

/** Passwords that are known to everybody (the Excel import, the kit's test accounts): an account still on one of them must change it in the app. */
const APP_DEFAULT_PASSWORDS = ['Rohan@123', 'Admin#12345', 'Legacy#12345', 'Rohan#12345', 'Hpcl#12345'];

/** The token row of this request (token mode), or null (web / no token). */
$GLOBALS['APP_TOKEN'] = null;

// The app's times are always written and read as India time. Without this they follow PHP's default zone, which is not the same in every script
// (mis-core.php, used by api.php and mis.php, switches to India): on a server set to UTC or US time a new token then looked already expired.
const APP_TZ = 'Asia/Kolkata';
function appDate(int $ts): string { return (new DateTime('@' . $ts))->setTimezone(new DateTimeZone(APP_TZ))->format('Y-m-d H:i:s'); }
function appTime(string $stored): int { return (new DateTime($stored, new DateTimeZone(APP_TZ)))->getTimestamp(); }
function appNow(): string { return appDate(time()); }
function appHash(string $token): string { return hash('sha256', $token); }
function appNewToken(): string { return rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '='); }

/** Create the two tables the first time they are needed (same approach as the other tables of the portal; see also db/migrations). */
function appEnsure(PDO $pdo): void {
    static $done = false;
    if ($done) return;
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . APP_T_TOKENS . "` (
        `id`              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `family`          CHAR(32)     NOT NULL,
        `user_key`        VARCHAR(100) NOT NULL,
        `is_outlet`       TINYINT(1)   NOT NULL DEFAULT 0,
        `access_hash`     CHAR(64)     NOT NULL,
        `refresh_hash`    CHAR(64)     NOT NULL,
        `access_expires`  DATETIME     NOT NULL,
        `refresh_expires` DATETIME     NOT NULL,
        `pass_fp`         CHAR(64)     NOT NULL,
        `must_change`     TINYINT(1)   NOT NULL DEFAULT 0,
        `device`          VARCHAR(150) NOT NULL DEFAULT '',
        `platform`        VARCHAR(10)  NOT NULL DEFAULT '',
        `created_at`      DATETIME     NOT NULL,
        `last_used_at`    DATETIME     NULL,
        `revoked_at`      DATETIME     NULL,
        `revoked_reason`  VARCHAR(20)  NULL,
        UNIQUE KEY `uq_access` (`access_hash`),
        UNIQUE KEY `uq_refresh` (`refresh_hash`),
        KEY `idx_user` (`user_key`),
        KEY `idx_family` (`family`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . APP_T_DEVICES . "` (
        `id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `token_hash`   CHAR(64)     NOT NULL,
        `fcm_token`    TEXT         NOT NULL,
        `user_key`     VARCHAR(100) NOT NULL,
        `is_outlet`    TINYINT(1)   NOT NULL DEFAULT 0,
        `family`       CHAR(32)     NOT NULL,
        `platform`     VARCHAR(10)  NOT NULL DEFAULT '',
        `app_version`  VARCHAR(20)  NOT NULL DEFAULT '',
        `created_at`   DATETIME     NOT NULL,
        `last_seen_at` DATETIME     NOT NULL,
        UNIQUE KEY `uq_token` (`token_hash`),
        KEY `idx_user` (`user_key`),
        KEY `idx_family` (`family`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . APP_T_NOTES . "` (
        `id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `user_key`   VARCHAR(100) NOT NULL,
        `is_outlet`  TINYINT(1)   NOT NULL DEFAULT 0,
        `title`      VARCHAR(150) NOT NULL,
        `body`       VARCHAR(500) NOT NULL,
        `type`       VARCHAR(20)  NOT NULL,
        `ref_id`     INT          NOT NULL DEFAULT 0,
        `created_at` DATETIME     NOT NULL,
        `read_at`    DATETIME     NULL,
        KEY `idx_user` (`user_key`, `is_outlet`, `id`),
        KEY `idx_created` (`created_at`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $done = true;
}

/** The bearer token sent with this request, or ''. (Apache on shared hosting may hide the Authorization header from PHP: see .htaccess.) */
function appBearer(): string {
    $h = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if ($h === '' && function_exists('apache_request_headers')) {
        foreach ((array)apache_request_headers() as $k => $v) if (strcasecmp((string)$k, 'Authorization') === 0) { $h = (string)$v; break; }
    }
    if ($h === '') $h = $_SERVER['HTTP_X_APP_AUTHORIZATION'] ?? '';   // fallback header, for hosts that strip Authorization completely
    return preg_match('/^\s*Bearer\s+([A-Za-z0-9_\-]{20,200})\s*$/', (string)$h, $m) ? $m[1] : '';
}

/** Stop the request with the JSON error format of the portal. */
function appFail(int $code, string $msg, string $reason = ''): void {
    http_response_code($code);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    $out = ['ok' => false, 'error' => $msg];
    if ($reason !== '') $out['code'] = $reason;
    echo json_encode($out);
    exit;
}

/**
 * The account behind a user key, read fresh: [session record (same shape a browser sign-in stores), password fingerprint], or null when the
 * account no longer exists / cannot sign in. $isOutlet: the "SAP No." login (portal_outlet_users) instead of users.php.
 */
function appAccount(string $userKey, bool $isOutlet): ?array {
    if (!$isOutlet && strncmp($userKey, 'dist:', 5) === 0) {   // a Distributor (own table portal_distributors; its user key is "dist:<username>")
        require_once __DIR__ . '/regions.php';
        require_once __DIR__ . '/distributor.php';
        $d = distFind(ouDb(), substr($userKey, 5));
        if (!$d || !(int)$d['active']) return null;
        return [distSession($d), hash('sha256', (string)$d['pass'])];
    }
    if ($isOutlet) {
        $row = ouFind(ouDb(), $userKey);
        if (!$row) return null;
        $sess = ouSession($row);
        return $sess ? [$sess, hash('sha256', (string)$row['pass'])] : null;
    }
    $users = usersLoad();
    if (!isset($users[$userKey])) return null;
    $u = $users[$userKey];
    $level = (($u['role'] ?? '') === 'zone' && in_array($u['org'] ?? null, ['rohan', 'hpcl'], true)) ? ((($u['level'] ?? '') === 'regional') ? 'regional' : 'zone') : '';
    // exactly the record auth.php "login" stores in $_SESSION['hpcl_user']
    $sess = [
        'username'     => $userKey,
        'role'         => $u['role'],
        'label'        => $u['label'],
        'filter'       => $u['filter'],
        'hidden_cols'  => $u['hidden_cols'] ?? [],
        'hidden_pages' => $u['hidden_pages'] ?? [],
        'org'          => $u['org'] ?? null,
        'ros'          => $u['ros'] ?? [],
        'level'        => $level,
        'sales_areas'  => $u['sales_areas'] ?? [],
        'nodelete'     => isAdminNoDelete($u),   // the "Admin" account type: a Super Admin who cannot delete
    ];
    return [$sess, hash('sha256', (string)($u['pass'] ?? ''))];
}

/** The CSRF token of a token session: fixed for the life of the access token, so it survives across requests without a stored session. */
function appCsrf(string $accessHash): string { return hash('sha256', 'csrf|' . $accessHash); }

/** Revoke one sign-in (all tokens of its family) and forget the devices registered with it. */
function appRevokeFamily(PDO $pdo, string $family, string $reason): void {
    appEnsure($pdo);
    $pdo->prepare("UPDATE `" . APP_T_TOKENS . "` SET revoked_at = ?, revoked_reason = ? WHERE family = ? AND revoked_at IS NULL")->execute([appNow(), $reason, $family]);
    $pdo->prepare("DELETE FROM `" . APP_T_DEVICES . "` WHERE family = ?")->execute([$family]);
}

/** Revoke every app sign-in of an account (optionally keeping one). */
function appRevokeUser(PDO $pdo, string $userKey, bool $isOutlet, string $reason, string $exceptFamily = ''): void {
    appEnsure($pdo);
    $pdo->prepare("UPDATE `" . APP_T_TOKENS . "` SET revoked_at = ?, revoked_reason = ? WHERE user_key = ? AND is_outlet = ? AND family <> ? AND revoked_at IS NULL")
        ->execute([appNow(), $reason, $userKey, $isOutlet ? 1 : 0, $exceptFamily]);
    $pdo->prepare("DELETE FROM `" . APP_T_DEVICES . "` WHERE user_key = ? AND is_outlet = ? AND family <> ?")->execute([$userKey, $isOutlet ? 1 : 0, $exceptFamily]);
}

/** Is this one of the published / rule-based passwords? ($outletNames: the outlet's names, for the "name_123" rule of the outlet upload.) */
function appIsDefaultPassword(string $plain, array $outletNames = []): bool {
    if (in_array($plain, APP_DEFAULT_PASSWORDS, true)) return true;
    foreach ($outletNames as $n) {
        if (trim((string)$n) === '') continue;
        foreach (OU_SUFFIXES as $s) if (hash_equals(ouRuleName((string)$n) . '_' . $s, $plain)) return true;
    }
    return false;
}

/** Must the signed-in user change the password before using the app? (token: stored with the sign-in; web session: set at sign-in by auth.php) */
function appMustChange(): bool {
    if ($GLOBALS['APP_TOKEN']) return (bool)$GLOBALS['APP_TOKEN']['must_change'];
    return !empty($_SESSION['must_change_password']);
}

/**
 * The pages (tabs) of the portal this user has, in the order the web shows them: [{id, label}].
 * A copy of the rules of index.html (sign-in) and orders.js (TABS, init): keep the two in step. The server still checks every action.
 */
function appPages(array $u): array {
    $L = ['dashboard' => 'Dashboard', 'rawdata' => 'Raw Data', 'mis' => 'MIS', 'entry' => 'Data Entry', 'admin' => 'Admin',
          'neworder' => 'New Order', 'myorders' => 'My Orders', 'approvals' => 'Pending Approvals', 'allorders' => 'All Orders', 'returns' => 'Returns',
          'inventory' => 'Inventory', 'foc' => 'FOC', 'sap' => 'SAP Numbers', 'roreport' => 'RO Report', 'perms' => 'Permissions', 'zones' => 'Users & Zones',
          'team' => 'Regional Officers', 'outlets' => 'Outlet Profiles', 'officers' => 'My Officers',
          'purchase' => 'Purchase Orders', 'dnew' => 'New Purchase', 'dpo' => 'Purchase Orders', 'dinv' => 'My Inventory'];
    $TABS = [
        'rohan' => ['neworder', 'myorders', 'approvals', 'returns', 'sap'],
        'hpcl'  => ['approvals', 'allorders', 'returns', 'neworder', 'sap'],
        'admin' => ['approvals', 'allorders', 'returns', 'neworder', 'inventory', 'purchase', 'foc', 'sap', 'roreport', 'perms', 'zones'],
    ];
    if (!empty($u['distributor'])) {   // a Distributor: the read-only portal pages ticked in its profile (Dashboard first), then its own Purchase Order pages (distributor.js distEnter)
        $mine = array_map('strval', (array)($u['pages'] ?? ['dnew', 'dpo', 'dinv']));
        $ids = array_merge(array_values(array_intersect(['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'sap', 'foc', 'roreport', 'mis'], $mine)),
                           array_values(array_intersect(['dnew', 'dpo', 'dinv'], $mine)));
        return array_map(fn($id) => ['id' => $id, 'label' => $L[$id]], $ids);
    }
    $role = $u['role'] ?? ''; $org = $u['org'] ?? null;
    $kind = $role === 'superadmin' ? 'admin' : (($role === 'zone' && $org === 'rohan') ? 'rohan' : (($role === 'zone' && $org === 'hpcl') ? 'hpcl' : null));
    $rohanSuper = $role === 'superadmin' && $org !== 'hpcl';

    // the pages of the original portal (index.html)
    // (a Data Entry operator: Data Entry first - the web opens on that tab for them, and the app opens on the first page)
    $base = $role === 'entry' ? ['entry', 'dashboard', 'rawdata', 'mis'] : ['dashboard', 'rawdata', 'mis'];
    if ($rohanSuper && $role !== 'entry') $base[] = 'admin';
    if (!$kind) return array_map(fn($id) => ['id' => $id, 'label' => $L[$id]], $base);   // no order access: hidden_pages are not applied (as on the web)

    // the order pages (orders.js init)
    $hsuper = $kind === 'admin' && $org === 'hpcl';
    $level  = $kind === 'admin' ? 'admin' : (($u['level'] ?? '') === 'regional' ? 'regional' : 'zone');
    $tabs = array_values(array_filter($TABS[$kind], fn($t) => !($hsuper && in_array($t, ['inventory', 'purchase', 'foc', 'perms'], true))));
    if ($level === 'zone') { $tabs[] = 'team'; $tabs[] = 'roreport'; }
    if ($kind === 'admin' || ($kind === 'hpcl' && $level === 'zone')) $tabs[] = 'outlets';
    if (!empty($u['outlet'])) $tabs[] = 'officers';
    // officers (Rohan / HPCL) see the MIS after their order pages
    if ($kind === 'rohan' || $kind === 'hpcl') { $base = array_values(array_diff($base, ['mis'])); $tabs[] = 'mis'; }

    $hidden = array_flip(array_map('strval', (array)($u['hidden_pages'] ?? [])));
    $out = [];
    foreach (array_merge($base, $tabs) as $id) if (!isset($hidden[$id]) && !isset($out[$id])) $out[$id] = ['id' => $id, 'label' => $L[$id] ?? $id];
    return array_values($out);
}

/** In-memory PHP session for a token request: read gives the prepared values, nothing is written, destroy revokes the token. */
final class AppTokenSession implements SessionHandlerInterface {
    public function __construct(private array $data) {}
    public function open(string $path, string $name): bool { return true; }
    public function close(): bool { return true; }
    public function read(string $id): string|false { return serialize($this->data); }
    public function write(string $id, string $data): bool { return true; }
    public function destroy(string $id): bool {
        $t = $GLOBALS['APP_TOKEN'];
        if ($t) { try { appRevokeFamily(ouDb(), (string)$t['family'], 'signed_out'); } catch (Throwable $e) { error_log('app-auth revoke: ' . $e->getMessage()); } }
        return true;
    }
    public function gc(int $max): int|false { return 0; }
}

/**
 * Token mode, if this request carries a bearer token: check it and prepare the session. Called right below, before the endpoint's session_start().
 * Not used for auth.php "login" (the sign-in itself) or app.php "token_refresh" (the refresh token is in the body).
 */
function appTokenBoot(): void {
    $token = appBearer();
    if ($token === '') return;
    $script = basename((string)($_SERVER['SCRIPT_FILENAME'] ?? ''));
    $action = (string)($_GET['action'] ?? '');
    if ($action === '') { $b = json_decode((string)file_get_contents('php://input'), true); $action = is_array($b) ? (string)($b['action'] ?? '') : ''; }
    if (($script === 'auth.php' && $action === 'login') || ($script === 'app.php' && in_array($action, ['token_refresh', 'token_issue', 'app_version'], true))) return;

    try {
        $pdo = ouDb();
        appEnsure($pdo);
        $st = $pdo->prepare("SELECT * FROM `" . APP_T_TOKENS . "` WHERE access_hash = ?");
        $st->execute([appHash($token)]);
        $t = $st->fetch();
    } catch (Throwable $e) {
        error_log('app-auth lookup: ' . $e->getMessage());
        appFail(500, 'The sign-in could not be checked. Please try again in a moment.');
    }
    if (!$t)                                         appFail(401, 'Your session is not valid. Please sign in again.', 'token_invalid');
    if ($t['revoked_at'] !== null)                   appFail(401, 'You have been signed out. Please sign in again.', 'token_revoked');
    if (appTime((string)$t['access_expires']) <= time()) appFail(401, 'Your session has expired.', 'token_expired');

    $acc = appAccount((string)$t['user_key'], (bool)$t['is_outlet']);
    if (!$acc) { appRevokeFamily($pdo, (string)$t['family'], 'account_gone'); appFail(401, 'This account no longer exists.', 'token_revoked'); }
    [$sess, $fp] = $acc;
    if (!hash_equals((string)$t['pass_fp'], $fp)) { appRevokeFamily($pdo, (string)$t['family'], 'password_changed'); appFail(401, 'Your password was changed. Please sign in again.', 'token_revoked'); }

    if ($t['last_used_at'] === null || appTime((string)$t['last_used_at']) < time() - 300) {   // at most one write every 5 minutes
        $pdo->prepare("UPDATE `" . APP_T_TOKENS . "` SET last_used_at = ? WHERE id = ?")->execute([appNow(), $t['id']]);
    }
    $GLOBALS['APP_TOKEN'] = $t;

    ini_set('session.use_cookies', '0');
    ini_set('session.use_only_cookies', '1');
    ini_set('session.use_strict_mode', '0');
    ini_set('session.serialize_handler', 'php_serialize');
    session_set_save_handler(new AppTokenSession(['hpcl_user' => $sess, 'csrf_token' => appCsrf((string)$t['access_hash'])]), true);
    session_id(bin2hex(random_bytes(16)));

    // Changing the password from the app (auth.php change_password) changes the account's password fingerprint: keep THIS sign-in valid,
    // clear its "must change" flag and sign every other app session of the account out.
    if (($script === 'auth.php' && $action === 'change_password') || ($script === 'orders.php' && $action === 'po_password')) {
        register_shutdown_function(function () use ($t, $pdo) {
            try {
                $acc = appAccount((string)$t['user_key'], (bool)$t['is_outlet']);
                if (!$acc || hash_equals((string)$t['pass_fp'], $acc[1])) return;   // not changed
                $pdo->prepare("UPDATE `" . APP_T_TOKENS . "` SET pass_fp = ?, must_change = 0 WHERE family = ? AND revoked_at IS NULL")->execute([$acc[1], $t['family']]);
                appRevokeUser($pdo, (string)$t['user_key'], (bool)$t['is_outlet'], 'password_changed', (string)$t['family']);
            } catch (Throwable $e) { error_log('app-auth password change: ' . $e->getMessage()); }
        });
    }
    // A Super Admin renaming their own account (auth.php update_super_admin with new_username): the web keeps that browser signed in under the new name,
    // so THIS app sign-in (and its notifications) follows the new username too. Other sign-ins of the old name end, as other browsers do on the web.
    if ($script === 'auth.php' && $action === 'update_super_admin' && !$t['is_outlet']) {
        $b = json_decode((string)file_get_contents('php://input'), true);
        $old = (string)$t['user_key'];
        $new = is_array($b) ? trim((string)($b['new_username'] ?? '')) : '';
        if ($new !== '' && $new !== $old && is_array($b) && (string)($b['username'] ?? '') === $old) {
            register_shutdown_function(function () use ($t, $pdo, $old, $new) {
                try {
                    $users = usersLoad();
                    if (isset($users[$old]) || !isset($users[$new])) return;   // not renamed
                    $pdo->prepare("UPDATE `" . APP_T_TOKENS . "` SET user_key = ? WHERE family = ? AND is_outlet = 0 AND revoked_at IS NULL")->execute([$new, $t['family']]);
                    $pdo->prepare("UPDATE `" . APP_T_DEVICES . "` SET user_key = ? WHERE family = ? AND is_outlet = 0")->execute([$new, $t['family']]);
                    $pdo->prepare("UPDATE `" . APP_T_NOTES . "` SET user_key = ? WHERE user_key = ? AND is_outlet = 0")->execute([$new, $old]);
                } catch (Throwable $e) { error_log('app-auth rename: ' . $e->getMessage()); }
            });
        }
    }
}

appTokenBoot();
