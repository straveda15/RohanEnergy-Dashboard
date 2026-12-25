<?php
/**
 * distributor.php — Distributor profiles and their Purchase Orders (PO) for HP DEF.
 *
 *  - A Distributor is an account made by the Rohan Energy Super Admin (page "Distributors"). It lives in the table portal_distributors, NOT in users.php
 *    (like the outlet profiles), and it can only use the Purchase Order pages: nothing else of the portal is open to it.
 *  - The Distributor places a Purchase Order for HP DEF SKUs at the price + GST set under Inventory (the Super Admin may change the rate while deciding).
 *  - The Rohan Energy Super Admin approves or rejects it (page "Purchase Orders"). Rohan's own stock is used up at the moment of approval,
 *    exactly like an order (orders.php ordStock counts approved POs).
 *  - After approval the Distributor uploads the Invoice (stored under the file kind 'pod', status 'pod'), confirms the payment (UTR) and uploads the payment receipt. With the receipt the PO is
 *    completed, and only then do its EA count as that Distributor's inventory (Inventory page: total + Distributor wise).
 *
 * The requests arrive at orders.php?action=po_* (orders.php hands them to poHandle() before it looks for an officer: a Distributor is never an officer).
 * Nothing here changes an order, an outlet or the MIS.
 */

const PO_T_DIST  = 'portal_distributors';
const PO_T       = 'portal_pos';
const PO_T_ITEMS = 'portal_po_items';
const PO_T_FILES = 'portal_po_files';
const PO_T_LOG   = 'portal_po_log';
const PO_MAX_EA  = 100000;
const PO_STATUS  = ['pending', 'approved', 'pod', 'paid', 'completed', 'rejected'];   // approved = waiting for the invoice, pod = invoice uploaded (waiting for the payment), paid = waiting for the receipt

/** Tables (made the first time they are needed). */
function poEnsure(PDO $pdo): void {
    static $done = false;
    if ($done) return;
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . PO_T_DIST . "` (
        `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `username` VARCHAR(40) NOT NULL,
        `label` VARCHAR(150) NOT NULL,
        `contact` VARCHAR(100) NOT NULL DEFAULT '',
        `phone` VARCHAR(20) NOT NULL DEFAULT '',
        `email` VARCHAR(150) NOT NULL DEFAULT '',
        `gstin` VARCHAR(20) NOT NULL DEFAULT '',
        `address` VARCHAR(400) NOT NULL DEFAULT '',
        `state` VARCHAR(50) NOT NULL DEFAULT '',
        `pass` VARCHAR(100) NOT NULL,
        `pass_by` VARCHAR(100) NOT NULL DEFAULT '',
        `pass_at` DATETIME NULL,
        `created_by` VARCHAR(100) NOT NULL DEFAULT '',
        `created_at` DATETIME NOT NULL,
        UNIQUE KEY `uk_user` (`username`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    // where the Distributor works (zones -> regions -> districts, as JSON); added later, so older tables get the columns
    $have = array_flip($pdo->query("SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = '" . PO_T_DIST . "'")->fetchAll(PDO::FETCH_COLUMN));
    foreach (['zones' => 'TEXT NULL', 'regions' => 'TEXT NULL', 'districts' => 'MEDIUMTEXT NULL', 'pages' => 'TEXT NULL'] as $c => $def) if (!isset($have[$c])) $pdo->exec("ALTER TABLE `" . PO_T_DIST . "` ADD COLUMN `$c` $def");
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . PO_T . "` (
        `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `dist_id` INT NOT NULL,
        `status` VARCHAR(12) NOT NULL DEFAULT 'pending',
        `remarks` VARCHAR(500) NOT NULL DEFAULT '',
        `created_at` DATETIME NOT NULL,
        `decided_by` VARCHAR(100) NOT NULL DEFAULT '',
        `decided_at` DATETIME NULL,
        `review_comment` VARCHAR(500) NOT NULL DEFAULT '',
        `utr` VARCHAR(40) NOT NULL DEFAULT '',
        `pay_date` DATE NULL,
        `pay_amount` DECIMAL(14,2) NULL,
        `paid_at` DATETIME NULL,
        `completed_at` DATETIME NULL,
        `updated_at` DATETIME NOT NULL,
        KEY `idx_dist` (`dist_id`), KEY `idx_status` (`status`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . PO_T_ITEMS . "` (
        `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `po_id` INT NOT NULL,
        `pid` INT NOT NULL,
        `item` VARCHAR(100) NOT NULL,
        `ea` INT NOT NULL,
        `rate` DECIMAL(14,6) NOT NULL,
        `gst` DECIMAL(5,2) NOT NULL,
        `amount` DECIMAL(14,2) NOT NULL,
        KEY `idx_po` (`po_id`), KEY `idx_item` (`item`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . PO_T_FILES . "` (
        `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `po_id` INT NOT NULL,
        `kind` VARCHAR(12) NOT NULL,
        `orig_name` VARCHAR(200) NOT NULL,
        `stored_name` VARCHAR(80) NOT NULL,
        `mime` VARCHAR(100) NOT NULL,
        `size` INT NOT NULL,
        `uploaded_by` VARCHAR(100) NOT NULL,
        `created_at` DATETIME NOT NULL,
        UNIQUE KEY `uk_po_kind` (`po_id`, `kind`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $pdo->exec("CREATE TABLE IF NOT EXISTS `" . PO_T_LOG . "` (
        `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `po_id` INT NOT NULL,
        `action` VARCHAR(20) NOT NULL,
        `by_name` VARCHAR(150) NOT NULL,
        `note` VARCHAR(500) NOT NULL DEFAULT '',
        `created_at` DATETIME NOT NULL,
        KEY `idx_po` (`po_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $done = true;
}

// ── the Distributor login (used by auth.php) ──────────────────────────────────────────────────────

/** The Distributor account of a login name, or null. */
function distFind(PDO $pdo, string $username): ?array {
    poEnsure($pdo);
    $st = $pdo->prepare("SELECT * FROM `" . PO_T_DIST . "` WHERE username = ?");
    $st->execute([strtolower(trim($username))]);
    return $st->fetch() ?: null;
}
function distFindId(PDO $pdo, int $id): ?array {
    poEnsure($pdo);
    $st = $pdo->prepare("SELECT * FROM `" . PO_T_DIST . "` WHERE id = ?");
    $st->execute([$id]);
    return $st->fetch() ?: null;
}
/** The session record of a signed-in Distributor. role 'distributor' is unknown to every officer page, so those pages give it nothing. */
function distSession(array $d): array {
    return ['username' => (string)$d['username'], 'role' => 'distributor', 'label' => (string)$d['label'], 'filter' => null, 'hidden_cols' => [], 'hidden_pages' => [],
            'org' => null, 'ros' => array_values((array)(json_decode((string)($d['regions'] ?? ''), true) ?: [])), 'level' => '', 'sales_areas' => [], 'distributor' => true, 'dist_id' => (int)$d['id'],
            'pages' => distPages($d), 'zones' => distPortalZones((array)(json_decode((string)($d['regions'] ?? ''), true) ?: []))];
}

// ── helpers ────────────────────────────────────────────────────────────────────────────────────

function poNo(int $id): string { return 'PO-' . str_pad((string)$id, 5, '0', STR_PAD_LEFT); }
function poLog(PDO $pdo, int $id, string $action, string $by, string $note = ''): void {
    $pdo->prepare("INSERT INTO `" . PO_T_LOG . "` (po_id, action, by_name, note, created_at) VALUES (?,?,?,?,NOW())")->execute([$id, $action, $by, mb_substr($note, 0, 500)]);
    if (function_exists('appPushQueue')) appPushQueue('po', $id, $action, $by);
}
/** The HP DEF SKUs a Distributor may order: pid => [pid, name, litres, rate (ex GST) | null, gst]. */
function poProducts(PDO $pdo): array {
    $prices = []; foreach (ordPrices($pdo) as $p) $prices[$p['pid']] = $p;
    $out = [];
    foreach (ordProducts($pdo) as $pid => $p) {
        if ($p['brand'] !== 'hp') continue;
        $pr = $prices[$pid] ?? ['rate' => null, 'gst' => ORD_GST_DEFAULT];
        $rate = ($pr['rate'] ?? 0) > 0 ? (float)$pr['rate'] : null;
        $out[$pid] = ['pid' => $pid, 'name' => $p['name'], 'litres' => (int)$p['litres'], 'rate' => $rate, 'gst' => (float)$pr['gst'],
                      'rate_incl' => $rate === null ? null : round($rate * (1 + (float)$pr['gst'] / 100), 2)];
    }
    return $out;
}
/** Purchase Orders in the shape the pages use. $ids = null: every one of the filter. */
function poLoad(PDO $pdo, string $where, array $args): array {
    $st = $pdo->prepare("SELECT p.*, d.label AS dist_label, d.username AS dist_user FROM `" . PO_T . "` p JOIN `" . PO_T_DIST . "` d ON d.id = p.dist_id WHERE $where ORDER BY p.id DESC LIMIT 1000");
    $st->execute($args);
    $rows = $st->fetchAll();
    if (!$rows) return [];
    $ids = array_map(fn($r) => (int)$r['id'], $rows);
    $in = implode(',', array_fill(0, count($ids), '?'));
    $items = []; $files = []; $logs = [];
    $q = $pdo->prepare("SELECT * FROM `" . PO_T_ITEMS . "` WHERE po_id IN ($in) ORDER BY id"); $q->execute($ids);
    $lit = []; foreach (ordProducts($pdo) as $pr) $lit[$pr['name']] = (int)$pr['litres'];
    foreach ($q->fetchAll() as $i) {
        $gst = (float)$i['gst']; $rate = (float)$i['rate'];
        $items[(int)$i['po_id']][] = ['id' => (int)$i['id'], 'pid' => (int)$i['pid'], 'item' => $i['item'], 'ea' => (int)$i['ea'], 'rate' => $rate, 'gst' => $gst,
            'rate_incl' => round($rate * (1 + $gst / 100), 2), 'amount' => (float)$i['amount'], 'litres' => (int)$i['ea'] * ($lit[$i['item']] ?? ORD_L_PER_EA)];
    }
    $q = $pdo->prepare("SELECT po_id, kind, orig_name, size, created_at FROM `" . PO_T_FILES . "` WHERE po_id IN ($in)"); $q->execute($ids);
    foreach ($q->fetchAll() as $f) $files[(int)$f['po_id']][$f['kind']] = ['name' => $f['orig_name'], 'size' => (int)$f['size'], 'at' => $f['created_at']];
    $q = $pdo->prepare("SELECT po_id, action, by_name, note, created_at FROM `" . PO_T_LOG . "` WHERE po_id IN ($in) ORDER BY id"); $q->execute($ids);
    foreach ($q->fetchAll() as $l) $logs[(int)$l['po_id']][] = ['action' => $l['action'], 'by' => $l['by_name'], 'note' => $l['note'], 'at' => $l['created_at']];
    $out = [];
    foreach ($rows as $r) {
        $id = (int)$r['id']; $it = $items[$id] ?? [];
        $out[] = ['id' => $id, 'po_no' => poNo($id), 'dist_id' => (int)$r['dist_id'], 'dist' => $r['dist_label'], 'dist_user' => $r['dist_user'], 'status' => $r['status'],
            'remarks' => $r['remarks'], 'created_at' => $r['created_at'], 'decided_by' => $r['decided_by'], 'decided_at' => $r['decided_at'], 'review_comment' => $r['review_comment'],
            'utr' => $r['utr'], 'pay_date' => $r['pay_date'], 'pay_amount' => $r['pay_amount'] === null ? null : (float)$r['pay_amount'], 'paid_at' => $r['paid_at'], 'completed_at' => $r['completed_at'],
            'items' => $it, 'ea' => array_sum(array_column($it, 'ea')), 'litres' => array_sum(array_column($it, 'litres')), 'amount' => round(array_sum(array_column($it, 'amount')), 2),
            'files' => $files[$id] ?? new stdClass(), 'log' => $logs[$id] ?? []];
    }
    return $out;
}
/** Who is asking: ['kind' => 'dist', 'd' => account] or ['kind' => 'admin', ...]. Anybody else is turned away. */
function poWho(PDO $pdo): array {
    $s = $_SESSION['hpcl_user'] ?? [];
    $uname = (string)($s['username'] ?? '');
    if ($uname === '') ordFail(401, 'Not authenticated. Please sign in again.');
    if (!empty($s['distributor'])) {
        $d = distFindId($pdo, (int)($s['dist_id'] ?? 0));
        if (!$d) { session_destroy(); ordFail(401, 'This Distributor account no longer exists.'); }
        return ['kind' => 'dist', 'd' => $d, 'username' => (string)$d['username'], 'label' => (string)$d['label']];
    }
    $users = usersLoad();
    $u = $users[$uname] ?? null;
    if (!$u) { session_destroy(); ordFail(401, 'This account no longer exists.'); }
    if (($u['role'] ?? '') === 'superadmin' && ($u['org'] ?? null) !== 'hpcl') return ['kind' => 'admin', 'username' => $uname, 'label' => (string)($u['label'] ?? $uname)];
    ordFail(403, 'Purchase Orders are only for the Rohan Energy Super Admin and Distributors.');
}
/** The pages (tabs) of the Distributor portal; a Distributor sees the ones ticked in its profile (no value = all of them). */
const PO_PAGES = ['dnew', 'dpo', 'dinv'];
/** The normal portal pages a Distributor can be given: read-only, with the data of its own area (regions + districts) only. */
const DIST_VIEW_PAGES = ['dashboard', 'rawdata', 'mis', 'approvals', 'allorders', 'returns', 'foc', 'sap', 'roreport'];
function distPages(?array $d): array {
    $all = array_merge(PO_PAGES, DIST_VIEW_PAGES);
    $p = $d ? json_decode((string)($d['pages'] ?? ''), true) : null;
    if (is_array($p) && in_array('myorders', $p, true)) $p[] = 'allorders';   // the first version offered "My Orders": it is the All Orders page now
    $p = is_array($p) ? array_values(array_intersect($all, $p)) : PO_PAGES;   // an older profile (no list saved) keeps the three Purchase Order pages only
    return $p ?: PO_PAGES;
}
/** Where a Distributor works, in the terms of the officer logic: portal zones, regions (regional offices) and the sales areas of the districts it was given.
 *  A sales area is shown whole (as for a Regional Officer); no district at all = nothing (never the whole region). */
function distPortalZones(array $regions): array {
    $zones = [];
    foreach (ORD_SHEET_ZONES as $z) if (array_intersect($z['ros'], $regions)) $zones[$z['zone']] = true;
    return array_keys($zones);
}
function distScope(PDO $pdo, array $d): array {
    $regions = array_values(array_filter(array_map('strval', (array)(json_decode((string)($d['regions'] ?? ''), true) ?: []))));
    $dists = (array)(json_decode((string)($d['districts'] ?? ''), true) ?: []);
    $zones = distPortalZones($regions);
    $sas = [];
    $eff = portalSaEffSql('sales_area', 'district');
    foreach ($regions as $ro) {
        $ds = array_values(array_filter(array_map('strval', (array)($dists[$ro] ?? []))));
        if (!$ds) continue;
        $st = $pdo->prepare("SELECT DISTINCT $eff FROM portal_outlets WHERE ro = ? AND district IN (" . implode(',', array_fill(0, count($ds), '?')) . ")");
        $st->execute(array_merge([$ro], $ds));
        foreach ($st->fetchAll(PDO::FETCH_COLUMN) as $sa) if (trim((string)$sa) !== '') $sas[(string)$sa] = true;
    }
    return ['zones' => $zones, 'ros' => $regions, 'sales_areas' => array_keys($sas) ?: ['(NONE)']];
}
function distNeedPage(array $who, string $page): void { if ($who['kind'] === 'dist' && !in_array($page, distPages($who['d']), true)) ordFail(403, 'This page is not switched on for your login.'); }
function poAdmin(array $who): void { if ($who['kind'] !== 'admin') ordFail(403, 'Only the Rohan Energy Super Admin can do this.'); }
function poDist(array $who): void { if ($who['kind'] !== 'dist') ordFail(403, 'Only a Distributor can do this.'); }
function poMyPo(PDO $pdo, array $who, int $id, bool $lock = false): array {
    $st = $pdo->prepare("SELECT * FROM `" . PO_T . "` WHERE id = ?" . ($lock ? ' FOR UPDATE' : ''));
    $st->execute([$id]);
    $p = $st->fetch();
    if (!$p || ($who['kind'] === 'dist' && (int)$p['dist_id'] !== (int)$who['d']['id'])) { if ($pdo->inTransaction()) $pdo->rollBack(); ordFail(404, 'Purchase Order not found.'); }
    return $p;
}
function poPos(array $who, PDO $pdo, int $id): array {
    $r = poLoad($pdo, 'p.id = ?', [$id]);
    return $r[0];
}

// ── the requests ──────────────────────────────────────────────────────────────────────────────

function poHandle(string $action, array $body): void {
    $pdo = ordDB();
    try { ordEnsureSchema($pdo); poEnsure($pdo); }
    catch (Exception $e) { error_log('distributor.php schema: ' . $e->getMessage()); ordFail(500, 'Could not prepare the Purchase Order tables. Check that the database user may create tables.'); }
    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if ($method === 'POST' && !$_POST && !$_FILES && (int)($_SERVER['CONTENT_LENGTH'] ?? 0) > 0 && stripos((string)($_SERVER['CONTENT_TYPE'] ?? ''), 'multipart/') === 0) ordFail(413, ordPodLimitMsg());
    if ($method === 'POST') ordRequireCsrf($body);
    $who = poWho($pdo);
    try {
        switch ($action) {
            case 'po_meta':      poMeta($pdo, $who); break;
            case 'po_list':      poList($pdo, $who); break;
            case 'po_create':    poDist($who); distNeedPage($who, 'dnew'); poCreate($pdo, $who, $body); break;
            case 'po_decide':    poAdmin($who); poDecide($pdo, $who, $body); break;
            case 'po_upload':    poUpload($pdo, $who, $body); break;
            case 'po_pay':       poDist($who); poPay($pdo, $who, $body); break;
            case 'po_download':  poDownload($pdo, $who); break;
            case 'po_inventory': distNeedPage($who, 'dinv'); poInventory($pdo, $who); break;
            case 'po_geo': poAdmin($who); ordOut(['geo' => (object)poGeo($pdo)]); break;
            case 'po_dist_list': poAdmin($who); poDistList($pdo); break;
            case 'po_dist_save': poAdmin($who); poDistSave($pdo, $who, $body); break;
            case 'po_dist_delete': poAdmin($who); if (portalNoDelete()) ordFail(403, NO_DELETE_MSG); poDistDelete($pdo, $body); break;
            case 'po_password':  poDist($who); poPassword($pdo, $who, $body); break;
            case 'po_profile':   poDist($who); poProfile($who); break;
            case 'po_profile_save': poDist($who); poProfileSave($pdo, $who, $body); break;
            default: ordFail(400, 'Unknown action.');
        }
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        error_log('distributor.php ' . $action . ': ' . $e->getMessage());
        ordFail(500, 'The request could not be completed. Please try again.');
    }
}

function poMeta(PDO $pdo, array $who): void {
    $out = ['kind' => $who['kind'], 'products' => array_values(poProducts($pdo)), 'csrf' => (string)($_SESSION['csrf_token'] ?? ''), 'pod' => ['max_bytes' => ordPodMaxBytes(), 'types' => array_keys(ORD_POD_EXT)],
            'receipt' => ['max_bytes' => ordPodMaxBytes(), 'types' => array_keys(ORD_REC_EXT)]];
    if ($who['kind'] === 'dist') {
        $d = $who['d'];
        $out['me'] = ['label' => $d['label'], 'username' => $d['username'], 'contact' => $d['contact'], 'phone' => $d['phone'], 'email' => $d['email'], 'gstin' => $d['gstin'], 'address' => $d['address'], 'state' => $d['state'], 'pages' => distPages($d)];
    } else {
        $out['pending'] = (int)$pdo->query("SELECT COUNT(*) FROM `" . PO_T . "` WHERE status = 'pending'")->fetchColumn();
    }
    ordOut($out);
}
function poList(PDO $pdo, array $who): void {
    if ($who['kind'] === 'dist') ordOut(['pos' => poLoad($pdo, 'p.dist_id = ?', [(int)$who['d']['id']])]);
    ordOut(['pos' => poLoad($pdo, '1 = 1', []), 'pending' => (int)$pdo->query("SELECT COUNT(*) FROM `" . PO_T . "` WHERE status = 'pending'")->fetchColumn()]);
}

/** A Distributor places a Purchase Order: items = [{pid, ea}], remarks. */
function poCreate(PDO $pdo, array $who, array $body): void {
    $prods = poProducts($pdo);
    $in = is_array($body['items'] ?? null) ? $body['items'] : [];
    $lines = []; $errors = [];
    foreach ($in as $x) {
        $pid = (int)($x['pid'] ?? -1); $eaRaw = trim((string)($x['ea'] ?? ''));
        if ($eaRaw === '' || $eaRaw === '0') continue;   // an empty line is ignored
        if (!isset($prods[$pid])) { $errors['items'] = 'Choose an HP DEF product.'; continue; }
        if (!ctype_digit($eaRaw) || (int)$eaRaw < 1 || (int)$eaRaw > PO_MAX_EA) { $errors["ea_$pid"] = 'Enter a whole number between 1 and ' . number_format(PO_MAX_EA) . '.'; continue; }
        if ($prods[$pid]['rate'] === null) { $errors["ea_$pid"] = 'The price of ' . $prods[$pid]['name'] . ' has not been set by Rohan Energy yet.'; continue; }
        $lines[$pid] = ($lines[$pid] ?? 0) + (int)$eaRaw;
    }
    if (!$lines && !$errors) $errors['items'] = 'Enter the quantity of at least one product.';
    if ($errors) { http_response_code(422); echo json_encode(['ok' => false, 'error' => 'Please correct the quantities.', 'fields' => $errors]); exit; }
    $pdo->beginTransaction();
    $pdo->prepare("INSERT INTO `" . PO_T . "` (dist_id, status, remarks, created_at, updated_at) VALUES (?, 'pending', ?, NOW(), NOW())")
        ->execute([(int)$who['d']['id'], ordStr($body['remarks'] ?? '', 500)]);
    $id = (int)$pdo->lastInsertId();
    $ins = $pdo->prepare("INSERT INTO `" . PO_T_ITEMS . "` (po_id, pid, item, ea, rate, gst, amount) VALUES (?,?,?,?,?,?,?)");
    foreach ($lines as $pid => $ea) {
        $p = $prods[$pid];
        $ins->execute([$id, $pid, $p['name'], $ea, $p['rate'], $p['gst'], round($ea * $p['rate'] * (1 + $p['gst'] / 100), 2)]);
    }
    poLog($pdo, $id, 'placed', $who['label']);
    $pdo->commit();
    ordOut(['po' => poPos($who, $pdo, $id)]);
}

/** The Rohan Energy Super Admin approves (rates = {pid: rate incl. GST per EA} may change the price) or rejects a pending Purchase Order. */
function poDecide(PDO $pdo, array $who, array $body): void {
    $id = (int)($body['id'] ?? 0);
    $approve = !empty($body['approve']);
    $comment = ordStr($body['comment'] ?? '', 500);
    if (!$approve && $comment === '') ordFail(422, 'Write the reason for rejecting this Purchase Order.');
    $pdo->beginTransaction();
    $po = poMyPo($pdo, $who, $id, true);
    if ($po['status'] !== 'pending') { $pdo->rollBack(); ordFail(409, 'This Purchase Order has already been decided.'); }
    if ($approve) {
        // a changed rate (incl. GST) per product
        $rates = is_array($body['rates'] ?? null) ? $body['rates'] : [];
        $q = $pdo->prepare("SELECT * FROM `" . PO_T_ITEMS . "` WHERE po_id = ? ORDER BY id"); $q->execute([$id]);
        $items = $q->fetchAll();
        foreach ($items as $i) {
            $k = (string)$i['pid'];
            if (!isset($rates[$k]) || trim((string)$rates[$k]) === '') continue;
            $incl = (float)$rates[$k];
            if (!is_finite($incl) || $incl <= 0 || $incl > 1000000) { $pdo->rollBack(); ordFail(422, 'Enter a valid rate for ' . $i['item'] . '.'); }
            $rate = $incl / (1 + (float)$i['gst'] / 100);
            $pdo->prepare("UPDATE `" . PO_T_ITEMS . "` SET rate = ?, amount = ? WHERE id = ?")->execute([$rate, round((int)$i['ea'] * $incl, 2), $i['id']]);
        }
        // Rohan's stock is used up now (rows locked first: two approvals at the same moment cannot both take the last quantity)
        $pdo->query("SELECT skey FROM `" . ORD_T_SET . "` WHERE skey LIKE 'stock\\_%' FOR UPDATE")->fetchAll();
        $left = array_column(ordStock($pdo), 'ea', 'item');
        foreach ($items as $i) {
            $av = $left[$i['item']] ?? null;
            if ($av !== null && (int)$i['ea'] > $av) { $pdo->rollBack(); ordFail(409, 'Cannot approve: only ' . number_format($av) . ' EA of ' . $i['item'] . ' is available, but this Purchase Order has ' . number_format((int)$i['ea']) . ' EA.'); }
        }
    }
    $pdo->prepare("UPDATE `" . PO_T . "` SET status = ?, decided_by = ?, decided_at = NOW(), review_comment = ?, updated_at = NOW() WHERE id = ? AND status = 'pending'")
        ->execute([$approve ? 'approved' : 'rejected', $who['label'], $comment, $id]);
    poLog($pdo, $id, $approve ? 'approved' : 'rejected', $who['label'], $comment);
    $pdo->commit();
    ordOut(['po' => poPos($who, $pdo, $id)]);
}

/** The Distributor uploads the invoice (kind invoice = stored as pod, PO approved; can be replaced until the payment is confirmed) and or the payment receipt (kind payment, payment confirmed: completes the PO). */
function poUpload(PDO $pdo, array $who, array $body): void {
    $kind = (string)($body['kind'] ?? '');
    if ($kind === 'invoice') $kind = 'pod';   // the invoice is stored as the first document of the PO (file kind 'pod')
    if (!in_array($kind, ['pod', 'payment'], true)) ordFail(400, 'Unknown document.');
    poDist($who);   // the Distributor uploads both the invoice and the payment receipt
    $label = $kind === 'pod' ? 'invoice' : 'payment receipt';
    $types = ORD_REC_EXT;
    $id = (int)($body['id'] ?? 0);
    $f = $_FILES['file'] ?? null;
    if (!$f && (int)($_SERVER['CONTENT_LENGTH'] ?? 0) > 0 && !$_POST) ordFail(413, ordPodLimitMsg());
    if (!$f || !is_array($f) || is_array($f['name']) || $f['error'] === UPLOAD_ERR_NO_FILE) ordFail(422, "Choose the $label file to upload.");
    if ($f['error'] === UPLOAD_ERR_INI_SIZE || $f['error'] === UPLOAD_ERR_FORM_SIZE) ordFail(413, ordPodLimitMsg());
    if ($f['error'] !== UPLOAD_ERR_OK || !is_uploaded_file($f['tmp_name'])) ordFail(500, 'The upload did not complete. Please try again.');
    $size = (int)$f['size'];
    if ($size < 1) ordFail(422, 'The file is empty.');
    if ($size > ordPodMaxBytes()) ordFail(413, ordPodLimitMsg());
    $orig = ordStr(basename(str_replace('\\', '/', (string)$f['name'])), 200);
    $ext = strtolower(pathinfo($orig, PATHINFO_EXTENSION));
    if (!isset($types[$ext])) ordFail(422, 'Only PDF, Excel (xls, xlsx), Word (doc, docx), CSV or image (jpg, jpeg, png) files can be uploaded.');
    if (!ordPodContentOk($f['tmp_name'], $ext)) ordFail(422, 'This file does not look like a real .' . $ext . ' file.');
    $dir = ordPodDir();
    $pdo->beginTransaction();
    $po = poMyPo($pdo, $who, $id, true);
    if ($kind === 'pod' && !in_array($po['status'], ['approved', 'pod'], true)) { $pdo->rollBack(); ordFail(409, $po['status'] === 'pending' ? 'The invoice can only be uploaded after Rohan Energy approves the Purchase Order.' : 'The invoice cannot be changed any more: the payment is already confirmed.'); }
    if ($kind === 'payment' && $po['status'] !== 'paid') { $pdo->rollBack(); ordFail(409, $po['status'] === 'completed' ? 'This Purchase Order is already completed.' : 'Confirm the payment first (enter the UTR / transaction id): the payment receipt comes after it.'); }
    $stored = bin2hex(random_bytes(16)) . '.' . $ext;
    if (!move_uploaded_file($f['tmp_name'], $dir . '/' . $stored)) { $pdo->rollBack(); ordFail(500, 'Could not save the file on the server. Please contact the administrator.'); }
    try {
        $q = $pdo->prepare("SELECT stored_name FROM `" . PO_T_FILES . "` WHERE po_id = ? AND kind = ?"); $q->execute([$id, $kind]);
        $old = $q->fetchColumn();
        if ($old !== false) $pdo->prepare("DELETE FROM `" . PO_T_FILES . "` WHERE po_id = ? AND kind = ?")->execute([$id, $kind]);
        $pdo->prepare("INSERT INTO `" . PO_T_FILES . "` (po_id, kind, orig_name, stored_name, mime, size, uploaded_by, created_at) VALUES (?,?,?,?,?,?,?,NOW())")
            ->execute([$id, $kind, $orig, $stored, $types[$ext], $size, $who['label']]);
        if ($kind === 'pod') $pdo->prepare("UPDATE `" . PO_T . "` SET status = 'pod', updated_at = NOW() WHERE id = ?")->execute([$id]);
        else                 $pdo->prepare("UPDATE `" . PO_T . "` SET status = 'completed', completed_at = NOW(), updated_at = NOW() WHERE id = ?")->execute([$id]);
        poLog($pdo, $id, $kind === 'pod' ? 'invoice' : 'receipt', $who['label'], $orig);
        if ($kind === 'payment') poLog($pdo, $id, 'completed', 'System', 'The units are now in the Distributor inventory.');
        $pdo->commit();
    } catch (Exception $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        @unlink($dir . '/' . $stored);
        error_log('distributor.php upload: ' . $e->getMessage());
        ordFail(500, 'The file could not be saved. Please try again.');
    }
    if ($old !== false && $old !== null && $old !== '') @unlink($dir . '/' . basename((string)$old));
    ordOut(['po' => poPos($who, $pdo, $id)]);
}

/** Confirm the payment: utr, pay_date, amount (default: the PO total). The invoice comes first. */
function poPay(PDO $pdo, array $who, array $body): void {
    $id = (int)($body['id'] ?? 0);
    $utr = strtoupper(trim((string)($body['utr'] ?? '')));
    $errors = [];
    if (!preg_match('/^[A-Z0-9\-\/]{6,40}$/', $utr)) $errors['utr'] = 'Enter the UTR / transaction id (6 to 40 letters and digits).';
    if ($errors) { http_response_code(422); echo json_encode(['ok' => false, 'error' => $errors['utr'], 'fields' => $errors]); exit; }
    $pdo->beginTransaction();
    $po = poMyPo($pdo, $who, $id, true);
    if ($po['status'] !== 'pod') { $pdo->rollBack(); ordFail(409, in_array($po['status'], ['paid', 'completed'], true) ? 'The payment of this Purchase Order is already confirmed.' : 'Upload the invoice first: the payment is confirmed after it.'); }
    $q = $pdo->prepare("SELECT COALESCE(SUM(amount), 0) FROM `" . PO_T_ITEMS . "` WHERE po_id = ?"); $q->execute([$id]);   // only the UTR is asked: the date is today, the amount the PO total
    $pdo->prepare("UPDATE `" . PO_T . "` SET status = 'paid', utr = ?, pay_date = CURDATE(), pay_amount = ?, paid_at = NOW(), updated_at = NOW() WHERE id = ?")->execute([$utr, round((float)$q->fetchColumn(), 2), $id]);
    poLog($pdo, $id, 'payment', $who['label'], 'UTR ' . $utr);
    $pdo->commit();
    ordOut(['po' => poPos($who, $pdo, $id)]);
}

/** Invoice / payment receipt of a PO: its Distributor and the Super Admin. */
function poDownload(PDO $pdo, array $who): void {
    $id = (int)($_GET['id'] ?? 0);
    $kind = ($_GET['kind'] ?? '') === 'payment' ? 'payment' : 'pod';
    poMyPo($pdo, $who, $id);
    $st = $pdo->prepare("SELECT orig_name, stored_name, mime, size FROM `" . PO_T_FILES . "` WHERE po_id = ? AND kind = ?");
    $st->execute([$id, $kind]);
    $f = $st->fetch();
    $path = $f ? ORD_POD_DIR . '/' . basename($f['stored_name']) : '';
    if (!$f || !is_file($path)) ordFail(404, 'This document has not been uploaded.');
    $inline = ($_GET['inline'] ?? '') === '1' && in_array($f['mime'], ['application/pdf', 'image/jpeg', 'image/png'], true);
    $name = preg_replace('/[^A-Za-z0-9._ -]+/', '_', $f['orig_name']);
    header_remove('Content-Type');
    header('Content-Type: ' . $f['mime']);
    header('Content-Length: ' . (int)$f['size']);
    header('X-Content-Type-Options: nosniff');
    header('Content-Security-Policy: sandbox');
    header('Content-Disposition: ' . ($inline ? 'inline' : 'attachment') . '; filename="' . $name . '"');
    header('Cache-Control: private, no-store');
    readfile($path);
    exit;
}

/**
 * Inventory of the Distributors: only COMPLETED Purchase Orders count. The Super Admin gets every Distributor (with the totals and Rohan's own stock),
 * a Distributor only its own. rows = [{dist_id, dist, by_item: {SKU: EA}, ea}], totals = {SKU: EA}.
 */
function poInventory(PDO $pdo, array $who): void {
    $prods = poProducts($pdo);
    $names = array_values(array_map(fn($p) => $p['name'], $prods));
    $sql = "SELECT d.id, d.label, d.username, i.item, SUM(i.ea) ea FROM `" . PO_T_DIST . "` d
            LEFT JOIN `" . PO_T . "` p ON p.dist_id = d.id AND p.status = 'completed'
            LEFT JOIN `" . PO_T_ITEMS . "` i ON i.po_id = p.id" . ($who['kind'] === 'dist' ? " WHERE d.id = ?" : "") . " GROUP BY d.id, d.label, d.username, i.item ORDER BY d.label";
    $st = $pdo->prepare($sql); $st->execute($who['kind'] === 'dist' ? [(int)$who['d']['id']] : []);
    $rows = []; $totals = array_fill_keys($names, 0);
    foreach ($st->fetchAll() as $r) {
        $id = (int)$r['id'];
        if (!isset($rows[$id])) $rows[$id] = ['dist_id' => $id, 'dist' => $r['label'], 'username' => $r['username'], 'by_item' => array_fill_keys($names, 0), 'ea' => 0];
        if ($r['item'] !== null && isset($rows[$id]['by_item'][$r['item']])) {
            $rows[$id]['by_item'][$r['item']] += (int)$r['ea']; $rows[$id]['ea'] += (int)$r['ea']; $totals[$r['item']] += (int)$r['ea'];
        }
    }
    $out = ['items' => $names, 'rows' => array_values($rows), 'totals' => $totals, 'total_ea' => array_sum($totals)];
    if ($who['kind'] === 'admin') {
        $out['rohan'] = array_values(array_filter(ordStock($pdo), fn($s) => in_array($s['item'], $names, true)));
        $out['stock_enabled'] = ordStockEnabled($pdo);
    }
    ordOut($out);
}

// ── the Super Admin's Distributors page ─────────────────────────────────────────────────────

/** Every region's districts with the number of SAP numbers in each, from the outlet list: what the Distributor form lets the admin tick. */
function poGeo(PDO $pdo): array {
    $out = [];
    try { foreach ($pdo->query("SELECT ro, district, COUNT(*) c FROM portal_outlets WHERE district <> '' AND ro <> '' GROUP BY ro, district ORDER BY ro, district")->fetchAll() as $x) $out[(string)$x['ro']][(string)$x['district']] = (int)$x['c']; }
    catch (Throwable $e) { error_log('distributor.php poGeo: ' . $e->getMessage()); }
    return $out;
}
function poDistList(PDO $pdo): void {
    $rows = $pdo->query("SELECT d.id, d.username, d.label, d.contact, d.phone, d.email, d.gstin, d.address, d.state, d.zones, d.regions, d.districts, d.pages, d.created_by, d.created_at, d.pass_by, d.pass_at,
            (SELECT COUNT(*) FROM `" . PO_T . "` p WHERE p.dist_id = d.id) AS pos, (SELECT COUNT(*) FROM `" . PO_T . "` p WHERE p.dist_id = d.id AND p.status = 'pending') AS pending
            FROM `" . PO_T_DIST . "` d ORDER BY d.label")->fetchAll();
    foreach ($rows as &$r) { $r['zones'] = array_values((array)(json_decode((string)$r['zones'], true) ?: [])); $r['regions'] = array_values((array)(json_decode((string)$r['regions'], true) ?: [])); $r['districts'] = (object)(json_decode((string)$r['districts'], true) ?: []); $r['pages'] = distPages($r); $r['id'] = (int)$r['id']; $r['pos'] = (int)$r['pos']; $r['pending'] = (int)$r['pending']; }
    ordOut(['distributors' => $rows]);
}
function poDistSave(PDO $pdo, array $who, array $body): void {
    $id = (int)($body['id'] ?? 0);
    $cur = $id ? distFindId($pdo, $id) : null;
    if ($id && !$cur) ordFail(404, 'Distributor not found.');
    $errors = [];
    $label = ordStr($body['label'] ?? '', 150);
    if ($label === '') $errors['label'] = 'Enter the Distributor name.';
    $user = $cur ? (string)$cur['username'] : strtolower(trim((string)($body['username'] ?? '')));
    if (!$cur) {
        if (!preg_match('/^[a-z0-9][a-z0-9._-]{2,38}$/', $user)) $errors['username'] = 'The username is 3 to 40 letters, digits, dot, dash or underscore.';
        else {
            $users = usersLoad();
            foreach ($users as $k => $_) if (strcasecmp((string)$k, $user) === 0) $errors['username'] = 'This username is already used by another account.';
            if (!isset($errors['username']) && distFind($pdo, $user)) $errors['username'] = 'This username is already used by another Distributor.';
        }
    }
    $pass = (string)($body['password'] ?? '');
    if (!$cur && strlen($pass) < 8) $errors['password'] = 'The password needs at least 8 characters.';
    elseif ($pass !== '' && strlen($pass) < 8) $errors['password'] = 'The password needs at least 8 characters.';
    $email = ordStr($body['email'] ?? '', 150);
    if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) $errors['email'] = 'Enter a valid e-mail address.';
    $phone = ordStr($body['phone'] ?? '', 20);
    if ($phone !== '' && !preg_match('/^[0-9+() -]{6,20}$/', $phone)) $errors['phone'] = 'Enter a valid phone number.';
    $gstin = strtoupper(ordStr($body['gstin'] ?? '', 20));
    if ($gstin !== '' && !preg_match('/^[0-9A-Z]{15}$/', $gstin)) $errors['gstin'] = 'A GSTIN has 15 letters and digits.';
    // where the Distributor works: the regions ticked (from the zones), and for each the districts ticked (from the outlet list)
    $regions = []; $districts = []; $geo = poGeo($pdo);
    foreach ((is_array($body['regions'] ?? null) ? $body['regions'] : []) as $r) {
        $r = (string)$r; $known = false;
        foreach (ORD_SHEET_ZONES as $z) if (in_array($r, $z['ros'], true)) $known = true;
        if (!$known) { $errors['regions'] = 'A region is not in the zone list.'; break; }
        $regions[$r] = $r;
    }
    if (!$regions && !isset($errors['regions'])) $errors['regions'] = 'Tick at least one region.';
    if (!isset($errors['regions'])) {
        $want = is_array($body['districts'] ?? null) ? $body['districts'] : [];
        foreach ($regions as $r) {
            $have = $geo[$r] ?? []; $pick = [];
            foreach ((array)($want[$r] ?? []) as $dn) {
                $dn = (string)$dn;
                if (!isset($have[$dn])) { $errors['districts'] = 'A district does not belong to its region.'; break 2; }
                $pick[$dn] = $dn;
            }
            if ($have && !$pick) { $errors['districts'] = 'Tick at least one district of ' . $r . '.'; break; }
            $districts[$r] = array_values($pick);
        }
    }
    $pages = is_array($body['pages'] ?? null) ? array_values(array_intersect(array_merge(PO_PAGES, DIST_VIEW_PAGES), array_map('strval', $body['pages']))) : ($cur ? distPages($cur) : array_merge(PO_PAGES, DIST_VIEW_PAGES));   // not sent: an edit keeps the pages, a new Distributor gets all of them (changed later with Edit)
    if (!$pages) $errors['pages'] = 'Tick at least one page the Distributor can see.';
    $zones = []; foreach (ORD_SHEET_ZONES as $zn => $z) if (array_intersect($z['ros'], $regions)) $zones[] = $zn;
    if ($errors) { http_response_code(422); echo json_encode(['ok' => false, 'error' => 'Please correct the highlighted fields.', 'fields' => $errors]); exit; }
    // the form asks for the name, login and area (a new profile), and the phone number and e-mail (an edit): what is not sent stays as it is
    $keep = fn(string $k, int $max) => array_key_exists($k, $body) ? ordStr($body[$k], $max) : (string)($cur[$k] ?? '');
    $phone = array_key_exists('phone', $body) ? $phone : (string)($cur['phone'] ?? '');
    $email = array_key_exists('email', $body) ? $email : (string)($cur['email'] ?? '');
    $gstin = array_key_exists('gstin', $body) ? $gstin : (string)($cur['gstin'] ?? '');
    $f = ['label' => $label, 'contact' => $keep('contact', 100), 'phone' => $phone, 'email' => $email, 'gstin' => $gstin, 'address' => $keep('address', 400),
          'state' => ordStr($body['state'] ?? '', 50), 'zones' => json_encode($zones, JSON_UNESCAPED_UNICODE), 'regions' => json_encode(array_values($regions), JSON_UNESCAPED_UNICODE), 'districts' => json_encode((object)$districts, JSON_UNESCAPED_UNICODE), 'pages' => json_encode($pages)];
    if ($cur) {
        $set = implode(', ', array_map(fn($c) => "`$c` = ?", array_keys($f))); $args = array_values($f);
        if ($pass !== '') { $set .= ', pass = ?, pass_by = ?, pass_at = CURDATE()'; array_push($args, password_hash($pass, PASSWORD_BCRYPT), $who['label']); }
        $args[] = $id;
        $pdo->prepare("UPDATE `" . PO_T_DIST . "` SET $set WHERE id = ?")->execute($args);
    } else {
        $pdo->prepare("INSERT INTO `" . PO_T_DIST . "` (username, label, contact, phone, email, gstin, address, state, zones, regions, districts, pages, pass, pass_by, pass_at, created_by, created_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,CURDATE(),?,NOW())")
            ->execute([$user, $f['label'], $f['contact'], $f['phone'], $f['email'], $f['gstin'], $f['address'], $f['state'], $f['zones'], $f['regions'], $f['districts'], $f['pages'], password_hash($pass, PASSWORD_BCRYPT), $who['label'], $who['label']]);
    }
    poDistList($pdo);
}
/** Delete a Distributor (Rohan Energy Super Admin only, not an Admin account). Without confirm=1 nothing is deleted: the answer lists what would go with it. With confirm=1 the profile,
 *  its login, all its Purchase Orders (items, log) and the uploaded POD / payment files are removed. */
function poDistDelete(PDO $pdo, array $body): void {
    $id = (int)($body['id'] ?? 0);
    $st = $pdo->prepare("SELECT id, username, label FROM `" . PO_T_DIST . "` WHERE id = ?"); $st->execute([$id]);
    $d = $st->fetch();
    if (!$d) ordFail(404, 'This Distributor was not found. Please reload the page.');
    $st = $pdo->prepare("SELECT status, COUNT(*) c FROM `" . PO_T . "` WHERE dist_id = ? GROUP BY status"); $st->execute([$id]);
    $by = []; $n = 0; foreach ($st->fetchAll() as $r) { $by[$r['status']] = (int)$r['c']; $n += (int)$r['c']; }
    $st = $pdo->prepare("SELECT f.stored_name FROM `" . PO_T_FILES . "` f JOIN `" . PO_T . "` p ON p.id = f.po_id WHERE p.dist_id = ?"); $st->execute([$id]);
    $files = $st->fetchAll(PDO::FETCH_COLUMN);
    $st = $pdo->prepare("SELECT COALESCE(SUM(i.ea),0) FROM `" . PO_T_ITEMS . "` i JOIN `" . PO_T . "` p ON p.id = i.po_id WHERE p.dist_id = ? AND p.status = 'completed'"); $st->execute([$id]);
    $inv = (int)$st->fetchColumn();
    if (empty($body['confirm'])) ordOut(['distributor' => $d, 'pos' => $n, 'by_status' => (object)$by, 'files' => count($files), 'inventory_ea' => $inv]);
    try {
        $pdo->beginTransaction();
        $ids = "SELECT id FROM `" . PO_T . "` WHERE dist_id = ?";
        foreach ([PO_T_ITEMS, PO_T_FILES, PO_T_LOG] as $t) $pdo->prepare("DELETE FROM `$t` WHERE po_id IN ($ids)")->execute([$id]);
        $pdo->prepare("DELETE FROM `" . PO_T . "` WHERE dist_id = ?")->execute([$id]);
        $pdo->prepare("DELETE FROM `" . PO_T_DIST . "` WHERE id = ?")->execute([$id]);
        $pdo->commit();
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        ordFail(500, 'The Distributor could not be deleted, nothing was changed.');
    }
    $dir = ordPodDir();
    foreach ($files as $f) { $p = $dir . '/' . basename((string)$f); if (is_file($p)) @unlink($p); }
    ordOut(['deleted' => $d['label']]);
}
/** The Distributor's own profile: its details (read only) and the phone number and e-mail it can change. */
function poProfile(array $who, ?array $d = null): void {
    $d = $d ?? $who['d'];
    $j = fn($k) => array_values(array_filter(array_map('strval', (array)(json_decode((string)($d[$k] ?? ''), true) ?: []))));
    $dists = (array)(json_decode((string)($d['districts'] ?? ''), true) ?: []);
    $names = []; foreach ($dists as $list) foreach ((array)$list as $n) $names[(string)$n] = (string)$n;
    ordOut(['profile' => ['label' => (string)$d['label'], 'username' => (string)$d['username'], 'phone' => (string)($d['phone'] ?? ''), 'email' => (string)($d['email'] ?? ''),
        'zones' => $j('zones'), 'regions' => $j('regions'), 'districts' => array_values($names), 'pass_at' => $d['pass_at'] ?? null]]);
}
function poProfileSave(PDO $pdo, array $who, array $body): void {
    $email = ordStr($body['email'] ?? '', 150);
    $phone = ordStr($body['phone'] ?? '', 20);
    $errors = [];
    if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) $errors['email'] = 'Enter a valid e-mail address.';
    if ($phone !== '' && !preg_match('/^[0-9+() -]{6,20}$/', $phone)) $errors['phone'] = 'Enter a valid phone number.';
    if ($errors) { http_response_code(422); echo json_encode(['ok' => false, 'error' => reset($errors), 'fields' => $errors]); exit; }
    $pdo->prepare("UPDATE `" . PO_T_DIST . "` SET phone = ?, email = ? WHERE id = ?")->execute([$phone, $email, (int)$who['d']['id']]);
    $d = $who['d']; $d['phone'] = $phone; $d['email'] = $email;
    poProfile($who, $d);
}
function poPassword(PDO $pdo, array $who, array $body): void {
    $d = $who['d'];
    if (!password_verify((string)($body['current'] ?? ''), (string)$d['pass'])) ordFail(422, 'The current password is not correct.');
    $new = (string)($body['password'] ?? '');
    if (strlen($new) < 8) ordFail(422, 'The new password needs at least 8 characters.');
    if ($new === (string)($body['current'] ?? '')) ordFail(422, 'Choose a password different from the current one.');
    $pdo->prepare("UPDATE `" . PO_T_DIST . "` SET pass = ?, pass_by = ?, pass_at = CURDATE() WHERE id = ?")->execute([password_hash($new, PASSWORD_BCRYPT), $d['label'], (int)$d['id']]);
    ordOut([]);
}
