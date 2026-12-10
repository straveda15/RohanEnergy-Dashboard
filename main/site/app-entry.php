<?php
/**
 * Mobile app: what the web's Data Entry and Admin tabs work out in the browser from the rows of api.php "sales", worked out here the same way, so the
 * app offers the same choices and reads an upload the same way. Read only: entries are saved with the web's own actions (add, update, delete,
 * add_pending, edit_pending, delete_pending, save_note, save_target and the auth.php user actions).
 *
 *   entry_form          ?page=entry|admin  the lists of the entry form: states, zones, regional offices, items; the state -> zone / regions maps;
 *                                          the suggestions (outlets, districts, sales areas, RO codes); for the Admin tab also the inline editor's,
 *                                          the user manager's and the targets' lists, and the columns          (index.html: the Data Entry tab,
 *                                          entrySyncZone, formMaps / fillAdminForm / syncZoneFromState, editCellHtml, buildDataLists, buildPWGrid,
 *                                          onTgtScopeChange, openColPermsModal)
 *   entry_dup           POST {rows: [{outlet, date, vol}]}  -> {dup: [true | false]}   (checkDuplicate: the same outlet, date and volume already exist)
 *   entry_read_upload   POST {name, data: the file as base64} -> the rows of the Data Entry "Upload Excel / CSV", read as entryProcessFile reads them,
 *                       each with its duplicate mark, and the web's message                         (entryProcessFile / renderEntryUploadPreview)
 * The Data Entry page belongs to the "entry" role (Data Entry operators), the Admin tab to the Rohan Energy Super Admin (auth.php pages).
 *
 * Loaded by api.php (it uses salesPayload and refLists' lists). KEEP IN STEP WITH index.html. tools/admin_compare/entry_compare.py checks the answers
 * against the web page itself.
 */

require_once __DIR__ . '/app-dash.php';   // the rows after syncRefMaps, jsSort, uniq, localeCompare
require_once __DIR__ . '/app-sheet.php';  // the upload, read as SheetJS reads it

/** The JavaScript TypeError the web's upload reader runs into (shown as "File error: ...") */
final class AppEntryTypeError extends RuntimeException {}

final class AppEntry {
    // the fixed choices of the Data Entry form (index.html #e-state, #e-zone, #e-ro, #e-item) and of the user manager / targets (state lists)
    private const STATES4 = ['Bihar', 'Chhattisgarh', 'Madhya Pradesh', 'Uttar Pradesh'];
    private const ZONES3 = ['Central Zone', 'East Central Zone', 'North Central Retail'];
    private const ROS15 = ['AGRA RET RO', 'BAREILLY RETAIL REGI', 'BEGUSARAI RET RO', 'BHOPAL RET RO', 'BILASPUR RET RO', 'GORAKHPUR RET RO', 'INDORE RET RO', 'JABALPUR RET RO',
        'KANPUR RET RO', 'LUCKNOW RET RO', 'MEERUT RET RO', 'PATNA RET RO', 'PRAYAGRAJ RETAIL REG', 'RAIPUR RET RO', 'VARANASI RET RO'];
    private const ITEMS2 = ['HP DEF - 1X20L', 'TATA MOTORS HP GENUINE DEF 20L'];
    private const STATE_ZONE = ['Bihar' => 'East Central Zone', 'Chhattisgarh' => 'Central Zone', 'Madhya Pradesh' => 'Central Zone', 'Uttar Pradesh' => 'North Central Retail'];
    // the Admin tab: the status choices of the inline editor and the bulk bar, the role names of the user manager
    private const ORDER_STATUS = ['---', 'Dispatched', 'Pending', 'Delivered', 'Cancelled'];
    private const PAY_STATUS = ['---', 'Pending', 'Approved', 'Rejected', 'Paid'];
    private const BULK_VALUES = ['---', 'Dispatched', 'Pending', 'Delivered', 'Cancelled', 'Approved', 'Rejected', 'Paid'];
    private const ROLES = [['superadmin', 'Admin'], ['cluster', 'Cluster'], ['zone', 'Zone'], ['state', 'State'], ['ro', 'RO'], ['entry', 'Data Entry']];
    private const NEW_ROLES = ['entry', 'ro', 'state', 'zone', 'cluster', 'superadmin'];   // the order of the "Add new user" role box
    public const MAX_BYTES = 15 * 1024 * 1024;
    /** WebKit's words for the TypeError (the web portal is opened in Safari on the iPhone; Chrome says "Cannot read properties of undefined (reading 'includes')") */
    private const TYPE_ERROR = "undefined is not an object (evaluating 'h.includes')";

    private AppDash $dash;
    private array $D;
    private array $refs;
    private array $stateZone;   // STATE_ZONE after syncRefMaps

    public function __construct(AppDash $dash) {
        $this->dash = $dash;
        $this->D = $dash->rows();
        $this->refs = $dash->refs();
        $sz = self::STATE_ZONE;
        foreach ($this->D as $d) {   // syncRefMaps: if(s&&z&&!STATE_ZONE[s])STATE_ZONE[s]=z
            $s = AppDash::u($d, 'state'); $z = AppDash::u($d, 'zone');
            if (AppJs::truthy($s) && AppJs::truthy($z) && !isset($sz[(string)$s])) $sz[(string)$s] = $z;
        }
        $this->stateZone = $sz;
    }

    // ── request ──
    public static function handle(PDO $pdo, string $action, array $body): void {
        $me = $_SESSION['hpcl_user'] ?? [];
        if (empty($me['username'])) { http_response_code(401); echo json_encode(['error' => 'Not authenticated. Please sign in again.']); return; }
        $rohanSuper = ($me['role'] ?? '') === 'superadmin' && ($me['org'] ?? null) !== 'hpcl';
        $entry = ($me['role'] ?? '') === 'entry';
        $page = $action === 'entry_form' ? (string)($_GET['page'] ?? 'entry') : 'entry';
        if (!in_array($page, ['entry', 'admin'], true)) { http_response_code(400); echo json_encode(['error' => 'Unknown page.']); return; }
        if ($page === 'admin' ? !$rohanSuper : !$entry) { http_response_code(403); echo json_encode(['error' => 'Access denied']); return; }
        $p = salesPayload($pdo);
        if ($p === null) return;
        $x = new self(new AppDash($p, $me, AppDash::filtersIn(''), $pdo));
        switch ($action) {
            case 'entry_form':
                self::out($x->form($page, $page === 'admin' ? ['zones' => ORD_ZONES, 'state_ro' => ORD_STATE_RO] : null)); return;
            case 'entry_dup':
                $rows = is_array($body['rows'] ?? null) ? $body['rows'] : [];
                self::out(['dup' => array_map(fn($r) => is_array($r) && $x->isDup($r), array_values($rows))]); return;
            case 'entry_read_upload':
                $bytes = base64_decode((string)($body['data'] ?? ''), true);
                if ($bytes === false || $bytes === '') { http_response_code(422); echo json_encode(['error' => 'Choose the file to upload.']); return; }
                if (strlen($bytes) > self::MAX_BYTES) { http_response_code(422); echo json_encode(['error' => 'This file is larger than 15 MB.']); return; }
                self::out($x->readUpload($bytes)); return;
        }
        http_response_code(400); echo json_encode(['error' => 'Unknown action.']);
    }
    private static function out(array $j): void { echo json_encode(['ok' => true] + $j, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE | JSON_PARTIAL_OUTPUT_ON_ERROR); }

    /** an object of lists, with JavaScript's key order (a JSON object even when empty) */
    private static function obj(array $m): object { $o = new stdClass(); foreach (AppEntryKeys::of(array_keys($m)) as $k) $o->{$k} = $m[$k]; return $o; }
    private static function sortLc(array $a): array { usort($a, fn($x, $y) => AppDash::lc((string)$x, (string)$y)); return $a; }

    // ═══════════ entry_form ═══════════
    /** formMaps(): every zone / state / region of the portal (ref_lists), the fixed lists, then what the rows hold */
    private function formMaps(?array $ref): array {
        $zs = []; $sz = []; $sr = [];
        $add = function ($z, $s, $r) use (&$zs, &$sz, &$sr) {
            $T = fn($v) => AppJs::truthy($v);
            if ($T($z) && !isset($zs[(string)$z])) $zs[(string)$z] = [];
            if ($T($z) && $T($s) && !in_array($s, $zs[(string)$z], true)) $zs[(string)$z][] = $s;
            if ($T($s) && $T($z) && !isset($sz[(string)$s])) $sz[(string)$s] = $z;
            if ($T($s) && !isset($sr[(string)$s])) $sr[(string)$s] = [];
            if ($T($s) && $T($r) && !in_array($r, $sr[(string)$s], true)) $sr[(string)$s][] = $r;
        };
        if ($ref) {
            foreach ($ref['zones'] as $z => $ss) foreach ($ss as $s) $add((string)$z, $s, null);
            foreach ($ref['state_ro'] as $s => $rs) foreach ($rs as $r) $add($sz[(string)$s] ?? null, (string)$s, $r);
        }
        foreach ($this->refs['zoneState'] as $z => $ss) foreach ($ss as $s) $add((string)$z, $s, null);
        foreach ($this->refs['stateRo'] as $s => $rs) foreach ($rs as $r) $add(AppJs::or($this->stateZone[(string)$s] ?? null, $sz[(string)$s] ?? null, null), (string)$s, $r);
        foreach ($this->D as $d) $add(AppDash::u($d, 'zone'), AppDash::u($d, 'state'), AppDash::u($d, 'ro'));
        $all = [];
        foreach ($sr as $rs) foreach ($rs as $r) $all[] = $r;
        $ros = AppDash::jsSort(AppDash::uniq(array_merge($all, $this->refs['allRos'])));
        return ['zoneState' => $zs, 'stateZone' => $sz, 'stateRo' => $sr, 'states' => self::sortLc(array_map('strval', array_keys($sz))),
            'zones' => self::sortLc(array_map('strval', array_keys($zs))), 'ros' => $ros, 'items' => $this->refs['allItems']];
    }
    /** buildDataLists: the suggestions of the outlet / district / sales area / RO code boxes */
    private function lists(): array {
        $l = ['outlet' => [], 'district' => [], 'salesArea' => [], 'roCode' => []];
        foreach ($this->D as $d) foreach ($l as $k => $_) { $v = AppDash::u($d, $k); if (AppJs::truthy($v)) $l[$k][] = $v; }
        $f = fn(array $a) => array_map(fn($v) => AppDash::s($v), AppDash::jsSort(AppDash::uniq($a)));
        return ['outlets' => $f($l['outlet']), 'districts' => $f($l['district']), 'sales_areas' => $f($l['salesArea']), 'ro_codes' => $f($l['roCode'])];
    }
    public function form(string $page, ?array $ref): array {
        $syncedZones = array_map('strval', array_keys($this->refs['zoneState']));   // Object.keys(ZONE_STATE)
        $base = ['page' => $page, 'lists' => $this->lists(), 'today_free' => $page === 'admin'];
        if ($page === 'entry') {
            // the Data Entry form: fixed boxes; a state chosen gives its zone (STATE_ZONE) and its regions (STATE_RO) - both after syncRefMaps
            return $base + ['form' => ['states' => self::STATES4, 'zones' => self::ZONES3, 'ros' => self::ROS15, 'items' => self::ITEMS2,
                    'state_zone' => self::obj($this->stateZone), 'state_ro' => self::obj($this->refs['stateRo']), 'all_ros' => self::ROS15],
                // the queued entry's editor (renderEntryQueue) and the My submissions editor (renderPendingEditRow: items)
                'queue_edit' => ['states' => self::STATES4, 'zones' => $syncedZones, 'ros' => $this->refs['allRos'], 'items' => $this->refs['allItems']]];
        }
        $m = $this->formMaps($ref);
        return $base + [
            'form' => ['states' => $m['states'], 'zones' => $m['zones'], 'ros' => $m['ros'], 'items' => $m['items'],
                'state_zone' => self::obj($m['stateZone']), 'state_ro' => self::obj($m['stateRo']), 'all_ros' => $m['ros']],
            // the inline editor of "All entries" (editCellHtml): every state / zone / region / item (the row's own value is added by the app)
            'edit' => ['states' => $m['states'], 'zones' => $m['zones'], 'ros' => $m['ros'], 'items' => $this->refs['allItems'],
                'order_status' => self::ORDER_STATUS, 'payment_status' => self::PAY_STATUS],
            'bulk' => ['fields' => [['value' => 'orderStatus', 'label' => 'Order Status'], ['value' => 'paymentStatus', 'label' => 'Payment Status']], 'values' => self::BULK_VALUES],
            'cols' => array_map(fn($c) => ['key' => $c[0], 'label' => $c[1]], AppDash::COL_DEFS),
            // the user manager (buildPWGrid / onRoleChange) and the targets (onTgtScopeChange): zones = Object.keys(ZONE_STATE), the four states, ALL_ROS
            'roles' => array_map(fn($r) => ['value' => $r[0], 'label' => $r[1]], self::ROLES),
            'new_roles' => array_map(fn($v) => ['value' => $v, 'label' => array_column(self::ROLES, 1, 0)[$v]], self::NEW_ROLES),
            'scope' => ['zone' => $syncedZones, 'state' => self::STATES4, 'ro' => $this->refs['allRos']],
        ];
    }

    // ═══════════ entry_dup ═══════════
    /** checkDuplicate: salesData.find(d => d.outlet === row.outlet && d.date === row.date && d.vol === row.vol) */
    public function isDup(array $row): bool {
        $num = fn($v) => is_int($v) || is_float($v);
        $o = $row['outlet'] ?? null; $dt = $row['date'] ?? null; $v = $row['vol'] ?? null;
        foreach ($this->D as $d) {
            $dv = AppDash::u($d, 'vol');
            if (AppDash::u($d, 'outlet') === $o && is_string($o) && AppDash::u($d, 'date') === $dt && is_string($dt)
                && ($num($dv) && $num($v) ? (float)$dv == (float)$v : ($dv === $v && $v !== null))) return true;
        }
        return false;
    }

    // ═══════════ entry_read_upload ═══════════
    /**
     * entryProcessFile: XLSX.read(file, {cellDates: true}); the sheet "SECONDARY RO_BZR Wise " or "SALES_DATA" or the first; sheet_to_json(header: 1,
     * raw: false): each cell's text; the heading row = the first row with "date" in a cell; the columns found by words in the headings.
     * -> {rows, dup, message} or {error} (the web's red message).
     */
    public function readUpload(string $bytes): array {
        try {
            $book = AppSheet::book($bytes);
        } catch (Throwable $e) {
            return ['error' => 'File error: ' . self::readError($e)];
        }
        $names = $book['names'];
        $si = array_search('SECONDARY RO_BZR Wise ', $names, true);
        if ($si === false) $si = array_search('SALES_DATA', $names, true);
        if ($si === false) $si = 0;
        $ws = $book['sheets'][$si] ?? null;
        $rows = array_map([self::class, 'jsRow'], AppSheet::rows($ws, $book, false, null));
        try {
            $parsed = $this->parse($rows);
        } catch (AppEntryTypeError $e) {
            return ['error' => 'File error: ' . $e->getMessage()];
        }
        if (is_string($parsed)) return ['error' => $parsed];
        $dup = array_map(fn($r) => $this->isDup($r), $parsed);
        $n = count(array_filter($dup));
        return ['rows' => $parsed, 'dup' => $dup, 'message' => count($parsed) . ' rows loaded from file' . ($n ? ' (' . $n . ' possible duplicates)' : '')];
    }
    /** what SheetJS says when the file is not a workbook it can read (the web shows it after "File error: ") */
    private static function readError(Throwable $e): string {
        $m = $e->getMessage();
        return $m !== '' ? $m : 'Unsupported file';
    }
    /** a row as sheet_to_json(header: 1) gives it: no cell after the last one with a value (an empty cell inside the row stays a hole = null) */
    private static function jsRow(array $r): array {
        $n = count($r);
        while ($n > 0 && $r[$n - 1] === null) $n--;
        return array_slice($r, 0, $n);
    }
    /** String(v): the cells are texts (raw: false) */
    private static function str($v): string { return $v === null ? '' : AppJs::str($v); }
    private static function lower(string $s): string { return mb_strtolower($s, 'UTF-8'); }
    /** the parsing of entryProcessFile; a string = the web's red message */
    private function parse(array $rows) {
        $hdrIdx = -1;
        foreach ($rows as $i => $r) {
            foreach ($r as $c) if ($c !== null && str_contains(self::lower(self::str($c)), 'date')) { $hdrIdx = $i; break 2; }   // r.some(c => String(c||'').toLowerCase().includes('date'))
        }
        if ($hdrIdx < 0) return 'No header row found in file';
        $hdrs = array_map(fn($h) => $h === null ? null : self::lower(AppJs::trim(self::str($h))), $rows[$hdrIdx]);   // .map keeps the holes
        // hdrs.findIndex(h => h.includes(q)): a hole before the heading looked for is undefined -> TypeError
        $ci = function (string $q) use ($hdrs): int {
            foreach ($hdrs as $i => $h) {
                if ($h === null) throw new AppEntryTypeError(self::TYPE_ERROR);
                if (str_contains($h, $q)) return $i;
            }
            return -1;
        };
        $cDate = $ci('date'); $cOut = $ci('outlet');
        $cRoCode = $ci('sap code') >= 0 ? $ci('sap code') : $ci('ro code');
        $cDist = $ci('district'); $cState = $ci('state'); $cSA = $ci('sales area'); $cRO = $ci('regional');
        $cZone = $ci('zone'); $cItem = $ci('item');
        $cEA = $ci('volume in ea') >= 0 ? $ci('volume in ea') : $ci('(ea)');
        $cVol = $ci('volume in litres') >= 0 ? $ci('volume in litres') : $ci('litres');
        $cOS = $ci('status as per'); $cInv = $ci('invoice no'); $cInvAmt = $ci('invoice amount');
        $cSub = $ci('submitted to hpcl'); $cEmail = $ci('date of submission via'); $cVSS = $ci('submission date on vss');
        // hdrs.lastIndexOf(hdrs.find((h, idx) => h === 'status' && idx > cVol))
        $found = false;
        foreach ($hdrs as $i => $h) if ($h === 'status' && $i > $cVol) { $found = true; break; }
        $cPS = -1;
        if ($found) foreach ($hdrs as $i => $h) if ($h === 'status') $cPS = $i;
        $cTata = $ci('date of tata');

        $parsed = [];
        $num = fn(float $x) => AppJs::json($x);
        for ($i = $hdrIdx + 1; $i < count($rows); $i++) {
            $r = $rows[$i];
            $get = fn(int $c) => $c >= 0 ? ($r[$c] ?? null) : null;
            $dv = $get($cDate);
            if ($dv === null || $dv === '' || AppJs::trim(self::str($dv)) === '') continue;
            $ds = AppJs::trim(self::str($dv));
            if (preg_match('/^\d{1,2}\/\d{1,2}\/\d{4}$/', $ds)) { $p = explode('/', $ds); $ds = $p[2] . '-' . str_pad($p[0], 2, '0', STR_PAD_LEFT) . '-' . str_pad($p[1], 2, '0', STR_PAD_LEFT); }
            $ea = AppJs::parseInt(self::str($get($cEA)));
            if (!AppJs::truthy($ea)) $ea = 0.0;
            $vol = AppJs::parseInt(preg_replace('/[^0-9]/', '', self::str($get($cVol))));
            if (!AppJs::truthy($vol)) $vol = $ea * 20;
            if (!AppJs::truthy($vol)) continue;
            $t = fn(int $c) => AppJs::trim(self::str($get($c)));
            $state = $t($cState);
            $g = fn(int $c) => $get($c) !== null ? AppJs::trim(self::str($get($c))) : '---';
            $sp = explode('-', $ds);
            $day = AppJs::parseInt($sp[2] ?? '');
            $zone = $t($cZone);
            if ($zone === '') $zone = AppJs::truthy($this->stateZone[$state] ?? null) ? $this->stateZone[$state] : '';
            $item = $t($cItem);
            $parsed[] = ['date' => $ds, 'month' => mb_substr($ds, 0, 7), 'day' => AppJs::truthy($day) ? $num($day) : 0,
                'outlet' => $t($cOut), 'roCode' => $t($cRoCode), 'district' => $t($cDist), 'state' => $state, 'salesArea' => $t($cSA),
                'ro' => $t($cRO), 'zone' => $zone, 'item' => $item !== '' ? $item : 'HP DEF - 1X20L', 'ea' => $num($ea), 'vol' => $num($vol),
                'orderStatus' => $cOS >= 0 ? $g($cOS) : '---', 'invoiceNo' => $cInv >= 0 ? $g($cInv) : '---',
                'invoiceAmount' => $cInvAmt >= 0 ? $g($cInvAmt) : '---', 'submittedHpcl' => $cSub >= 0 ? $g($cSub) : '---',
                'emailDate' => $cEmail >= 0 ? $g($cEmail) : '---', 'vssDate' => $cVSS >= 0 ? $g($cVSS) : '---',
                'paymentStatus' => $cPS >= 0 ? $g($cPS) : '---', 'tataPayDate' => $cTata >= 0 ? $g($cTata) : '---'];
        }
        if (!$parsed) return 'No valid rows found in file';
        return $parsed;
    }
}

/** Object.keys order for a plain object: whole-number keys first (ascending), then the others in insertion order */
final class AppEntryKeys {
    public static function of(array $keys): array {
        $idx = []; $rest = [];
        foreach ($keys as $k) { $s = (string)$k; if (preg_match('/^(0|[1-9]\d*)$/', $s) && (float)$s < 4294967295) $idx[] = $s; else $rest[] = $s; }
        usort($idx, fn($a, $b) => (float)$a <=> (float)$b);
        return array_merge($idx, $rest);
    }
}
