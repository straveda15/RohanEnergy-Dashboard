<?php
/**
 * Mobile app: the Dashboard and Raw Data pages, worked out on the server the way index.html (and dash-reports.js) work them out in the browser
 * from the rows of api.php "sales", so the app shows the same figures, charts, tables and files as the web for the same filters and account.
 *
 *   dash_view    the filters (with the choices each one offers), the figure cards, the six charts, the heatmap, month-over-month changes,
 *                target progress, top outlets and the "Filtered data" count                         (index.html applyFilters and what it draws)
 *   dash_sig     a short fingerprint of the rows: the app redraws only when it changes                (index.html salesSig / refreshSales)
 *   raw_view     the Raw Data table: visible columns, sort, the first rows ("Show 500 more" / "Show all")   (renderRawTable / sortData)
 *   outlet_dive  one outlet's details (click on an outlet name)                                        (showOutletDive)
 *   dash_csv     kind=dashboard: HPCL_Dashboard_Summary.csv, kind=raw: HPCL_Raw_Data.csv               (exportDashboardCSV / exportRawDataCSV)
 *   dash_report  the Excel reports of the download buttons (key, arg)                                  (dash-reports.js dlReport)
 *   exec_html    the Executive Summary document, as HTML (the app prints it / makes the PDF)          (exportExecutivePDF)
 *   admin_view   the Admin tab's "All entries" table (Rohan Energy Super Admin): rows, columns, ids  (renderAdminTable / getAdminData)
 * The filters come as f = JSON {m: months, z: zones, s: states, r: regional offices, i: products, os: order statuses, ps: payment statuses, q: search}.
 * The "pending" report needs the order list: orders.php dash_pending_xlsx (AppDash::pendingXlsx).
 *
 * Loaded by api.php (it uses salesPayload, ensureTargetsTable) and orders.php. Read only. KEEP IN STEP WITH index.html and dash-reports.js.
 * tools/admin_compare/dash_compare.py checks every answer against the web page itself.
 * Numbers the web writes with toLocaleString() (the browser's language) are written the Indian way (12,34,567), as an Indian browser does.
 */

require_once __DIR__ . '/app-js.php';
require_once __DIR__ . '/mis-xlsx.php';   // misZipWrite, misX, misColName, MIS_NS

/** a JavaScript object used as a map (o[k] = (o[k]||0) + v), with JavaScript's key order (Object.keys: whole numbers first, then insertion order) */
final class AppDashObj {
    private array $v = [];
    public function add($key, $x): void {
        $k = 'k' . AppDash::s($key);
        $c = $this->v[$k] ?? 0;
        if (!AppJs::truthy($c)) $c = 0;
        $this->v[$k] = $c + $x;
    }
    public function set($key, $x): void { $this->v['k' . AppDash::s($key)] = $x; }
    public function get($key) { return $this->v['k' . AppDash::s($key)] ?? null; }
    public function keys(): array {
        $idx = []; $rest = [];
        foreach (array_keys($this->v) as $k) {
            $s = substr((string)$k, 1);
            if (preg_match('/^(0|[1-9]\d*)$/', $s) && (float)$s < 4294967295) $idx[] = $s; else $rest[] = $s;
        }
        usort($idx, fn($a, $b) => (float)$a <=> (float)$b);
        return array_merge($idx, $rest);
    }
}

final class AppDash {
    // ── the constants of index.html ──
    private const ZONE_STATE = ['Central Zone' => ['Chhattisgarh', 'Madhya Pradesh'], 'East Central Zone' => ['Bihar'], 'North Central Retail' => ['Uttar Pradesh']];
    private const STATE_RO = [
        'Chhattisgarh' => ['BILASPUR RET RO', 'RAIPUR RET RO'],
        'Madhya Pradesh' => ['BHOPAL RET RO', 'INDORE RET RO', 'JABALPUR RET RO'],
        'Bihar' => ['BEGUSARAI RET RO', 'PATNA RET RO'],
        'Uttar Pradesh' => ['AGRA RET RO', 'BAREILLY RETAIL REGI', 'GORAKHPUR RET RO', 'KANPUR RET RO', 'LUCKNOW RET RO', 'MEERUT RET RO', 'PRAYAGRAJ RETAIL REG', 'VARANASI RET RO'],
    ];
    private const ALL_ROS = ['AGRA RET RO', 'BAREILLY RETAIL REGI', 'BEGUSARAI RET RO', 'BHOPAL RET RO', 'BILASPUR RET RO', 'GORAKHPUR RET RO', 'INDORE RET RO', 'JABALPUR RET RO', 'KANPUR RET RO',
        'LUCKNOW RET RO', 'MEERUT RET RO', 'PATNA RET RO', 'PRAYAGRAJ RETAIL REG', 'RAIPUR RET RO', 'VARANASI RET RO'];
    private const ALL_ITEMS = ['HP DEF - 1X20L', 'TATA MOTORS HP GENUINE DEF 20L'];
    private const SC = ['Bihar' => 'bBH', 'Chhattisgarh' => 'bCG', 'Madhya Pradesh' => 'bMP', 'Uttar Pradesh' => 'bUP'];
    private const SCOL = ['Bihar' => '#3b82f6', 'Chhattisgarh' => '#0e9f6e', 'Madhya Pradesh' => '#d97706', 'Uttar Pradesh' => '#7c3aed'];
    private const PAL = ['#0891b2', '#be185d', '#65a30d', '#ea580c', '#4f46e5', '#0d9488', '#b45309', '#9333ea', '#dc2626', '#2563eb'];
    private const ICOL = ['HP DEF - 1X20L' => '#1a56db', 'TATA MOTORS HP GENUINE DEF 20L' => '#e02424'];
    private const ILBL = ['HP DEF - 1X20L' => 'HP DEF 1x20L', 'TATA MOTORS HP GENUINE DEF 20L' => 'TM DEF 20L'];
    public const COL_DEFS = [['date', 'Date'], ['outlet', 'Outlet'], ['roCode', 'RO Code'], ['district', 'District'], ['state', 'State'], ['salesArea', 'Sales Area'],
        ['ro', 'Regional Office'], ['zone', 'Zone'], ['item', 'Item'], ['ea', 'EA'], ['vol', 'Vol (L)'], ['orderStatus', 'Order Status'], ['invoiceNo', 'Invoice No.'],
        ['invoiceAmount', 'Invoice Amt'], ['submittedHpcl', 'Sub. to HPCL'], ['emailDate', 'Email Date'], ['vssDate', 'VSS Date'], ['paymentStatus', 'Payment Status'], ['tataPayDate', 'TATA Pay Date']];
    private const HP = 'HP DEF - 1X20L';
    private const TM = 'TATA MOTORS HP GENUINE DEF 20L';
    public const RAW_PAGE = 300;
    // dash-reports.js
    private const BRAND = 'RohanEnergy-HPCL';
    public const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    private const DAY = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    public const N = '#,##0';
    public const K = '#,##0.0';
    public const P = '0.0%';
    public const DT = 'dd-mmm-yyyy';

    private array $D;           // the rows (api.php "sales"; hidden columns already left out)
    private ?array $os;         // the order pipeline (pending / transit / delivered)
    private int $rev;
    private array $me;          // the signed-in user (session)
    private array $zoneState, $stateRo, $allRos, $allItems, $scol;
    private array $F;           // the filters, after the choices that no longer exist were dropped
    private array $opt;         // what each filter offers
    private ?array $tg = null;  // targets (get_targets)
    private ?PDO $pdo;

    // ── JavaScript values: a row's missing column (hidden) is undefined = null here ──
    public static function u(array $d, string $k) { return array_key_exists($k, $d) ? $d[$k] : null; }
    /** String(v), with undefined */
    public static function s($v): string { return $v === null ? 'undefined' : AppJs::str($v); }
    /** a value in arithmetic (undefined = NaN) */
    private static function n($v) { if ($v === null) return NAN; if (is_int($v) || is_float($v)) return $v; return AppJs::num($v); }
    /** fmt(n): Math.round(n).toLocaleString() */
    public static function fmt($n): string { $f = (float)$n; return is_nan($f) ? 'NaN' : AppJs::localeIN(AppJs::round($f), 0, 3); }
    /** fmtKL(n): (n/1000).toFixed(1)+' KL' */
    public static function kl($n): string { return AppJs::toFixed((float)$n / 1000, 1) . ' KL'; }
    /** a comparator's answer as usort wants it (NaN = equal, as JavaScript's sort takes it) */
    private static function sg($x): int { $x = (float)$x; return is_nan($x) ? 0 : ($x < 0 ? -1 : ($x > 0 ? 1 : 0)); }
    private static ?Collator $coll = null;
    /** a.localeCompare(b) (ICU, like the browser) */
    public static function lc(string $a, string $b): int {
        if (class_exists('Collator')) { self::$coll ??= new Collator('en'); return (int)self::$coll->compare($a, $b); }
        return strcmp($a, $b) <=> 0;
    }
    /** a Set / Map key that tells undefined, strings and numbers apart */
    private static function vk($v): string { return $v === null ? 'u' : (is_string($v) ? 's' . $v : 'n' . AppJs::numStr((float)$v)); }
    /** [...new Set(vals)] */
    public static function uniq(array $vals): array { $o = []; foreach ($vals as $v) { $k = self::vk($v); if (!array_key_exists($k, $o)) $o[$k] = $v; } return array_values($o); }
    /** array.sort() without a comparator: undefined last, the rest as strings (UTF-16 order) */
    public static function jsSort(array $a): array {
        usort($a, function ($x, $y) {
            if ($x === null || $y === null) return ($x === null) <=> ($y === null);
            return strcmp(self::s($x), self::s($y)) <=> 0;
        });
        return $a;
    }
    /** new Map grouping (dash-reports.js by): [[key, rows], ...] in insertion order */
    private static function by(array $data, callable $kf): array {
        $m = [];
        foreach ($data as $d) { $k = $kf($d); $vk = self::vk($k); if (!isset($m[$vk])) $m[$vk] = [$k, []]; $m[$vk][1][] = $d; }
        return array_values($m);
    }
    /** dash-reports.js sum(a, f): s += f(x)||0 */
    private static function sum(array $a, callable $f) { $s = 0; foreach ($a as $x) { $v = $f($x); if (!AppJs::truthy($v)) $v = 0; $s = $s + $v; } return $s; }
    /** data.reduce((s,d)=>s+d[k], 0) (index.html: an undefined value makes NaN) */
    private static function tot(array $data, string $k) { $s = 0; foreach ($data as $d) $s = $s + self::n(self::u($d, $k)); return $s; }
    private static function monthOf(array $d): string {
        $m = self::u($d, 'month');
        if (AppJs::truthy($m)) return self::s($m);
        $dt = self::u($d, 'date');
        return AppJs::truthy($dt) ? mb_substr(self::s($dt), 0, 7) : '';
    }
    /** fmtMonth(m): "September 2026" ('All months' for none) */
    public static function fmtMonth($m): string {
        if (!AppJs::truthy($m)) return 'All months';
        $p = explode('-', self::s($m));
        $y = trim($p[0]); $mo = isset($p[1]) ? trim($p[1]) : null;   // new Date(+y, +mo-1): a missing or non-numeric part is an Invalid Date
        if ($mo === null || ($y !== '' && !is_numeric($y)) || ($mo !== '' && !is_numeric($mo))) return 'Invalid Date';
        return date('F Y', mktime(0, 0, 0, (int)$mo, 1, (int)$y));
    }
    private static function prevMonth(string $m): string {
        if ($m === '') return '';
        $p = array_map('intval', explode('-', $m));
        $y = $p[0]; $mo = $p[1] ?? 0;
        return $mo === 1 ? ($y - 1) . '-12' : $y . '-' . str_pad((string)($mo - 1), 2, '0', STR_PAD_LEFT);
    }
    private static function daysIn(string $m): int {   // new Date(y, mo, 0).getDate()
        $p = array_map('intval', explode('-', $m));
        return (int)date('j', mktime(0, 0, 0, ($p[1] ?? 0) + 1, 0, $p[0]));
    }
    private static function replaceFirst(string $s, string $a, string $b): string { $i = strpos($s, $a); return $i === false ? $s : substr($s, 0, $i) . $b . substr($s, $i + strlen($a)); }
    private static function ilbl($i): string { return $i !== null && isset(self::ILBL[$i]) ? self::ILBL[$i] : self::s($i); }

    // ── request ──
    public static function handle(PDO $pdo, string $action): void {
        if (empty($_SESSION['hpcl_user']['username'])) { http_response_code(401); echo json_encode(['error' => 'Not authenticated. Please sign in again.']); return; }
        $p = salesPayload($pdo);
        if ($p === null) return;
        $x = new self($p, $_SESSION['hpcl_user'], self::filtersIn($_GET['f'] ?? ''), $pdo);
        switch ($action) {
            case 'dash_view':   self::out($x->view()); return;
            case 'dash_sig':    self::out(['sig' => $x->sig()]); return;
            case 'raw_view':    self::out($x->raw((string)($_GET['sort'] ?? 'date'), (int)($_GET['dir'] ?? -1), (int)($_GET['limit'] ?? self::RAW_PAGE))); return;
            case 'outlet_dive': self::out($x->dive((string)($_GET['name'] ?? ''))); return;
            case 'dash_csv':
                [$csv, $name] = ($_GET['kind'] ?? '') === 'raw' ? $x->rawCsv() : $x->dashCsv();
                header('Content-Type: text/csv; charset=utf-8');
                header('Content-Disposition: attachment; filename="' . $name . '"');
                header('Cache-Control: private, no-store');
                echo $csv; return;
            case 'dash_report':
                $r = $x->report((string)($_GET['key'] ?? ''), (string)($_GET['arg'] ?? ''));
                if (is_string($r)) { self::fail(422, $r); return; }
                self::xlsxOut($r[0], $r[1]); return;
            case 'admin_view':
                if (!$x->isRohanSuper()) { self::fail(403, 'Access denied'); return; }
                self::out($x->admin((int)($_GET['limit'] ?? self::RAW_PAGE))); return;
            case 'exec_html':   $h = $x->execHtml(); self::out(['html' => $h, 'title' => 'HPCL DEF Executive Summary', 'parts' => $x->execParts]); return;   // parts: the same page as data (the app draws the PDF from it)
        }
    }
    private static function out(array $j): void { echo json_encode(['ok' => true] + $j, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE | JSON_PARTIAL_OUTPUT_ON_ERROR); }
    private static function fail(int $st, string $m): void { http_response_code($st); echo json_encode(['ok' => false, 'error' => $m]); }
    public static function xlsxOut(string $bytes, string $name): void {
        header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        header('Content-Disposition: attachment; filename="' . str_replace('"', '', $name) . '"');
        header('Content-Length: ' . strlen($bytes));
        header('Cache-Control: private, no-store');
        echo $bytes;
    }
    /** the filters the app sends: f = JSON {m, z, s, r, i, os, ps: lists of texts, q: text} */
    public static function filtersIn($raw): array {
        $j = is_string($raw) && $raw !== '' ? json_decode($raw, true) : (is_array($raw) ? $raw : []);
        if (!is_array($j)) $j = [];
        $f = [];
        foreach (['m', 'z', 's', 'r', 'i', 'os', 'ps'] as $k) {
            $l = is_array($j[$k] ?? null) ? $j[$k] : [];
            $f[$k] = array_values(array_unique(array_map('strval', array_filter($l, fn($v) => is_string($v) || is_int($v) || is_float($v)))));
        }
        $f['q'] = is_string($j['q'] ?? null) ? $j['q'] : '';
        return $f;
    }

    public function __construct(array $payload, array $me, array $f, ?PDO $pdo = null) {
        $this->D = $payload['data'] ?? [];
        $this->os = $payload['orders'] ?? null;
        $this->rev = (int)($payload['rev'] ?? 0);
        $this->me = $me;
        $this->pdo = $pdo;
        $this->syncRefMaps();
        $this->buildFilters($f);
    }
    /** the targets without the database (tools/admin_compare/server_dash.php) */
    public function withTargets(array $t): self { $this->tg = $t; return $this; }
    private function isSuper(): bool { return ($this->me['role'] ?? '') === 'superadmin'; }
    /** index.html isRohanSuper: the Admin tab */
    public function isRohanSuper(): bool { return $this->isSuper() && ($this->me['org'] ?? null) !== 'hpcl'; }
    /** the rows and the lists after syncRefMaps (app-entry.php: the entry forms) */
    public function rows(): array { return $this->D; }
    public function refs(): array { return ['zoneState' => $this->zoneState, 'stateRo' => $this->stateRo, 'allRos' => $this->allRos, 'allItems' => $this->allItems]; }
    private function who(): string { $l = $this->me['label'] ?? ''; return AppJs::truthy($l) ? (string)$l : (string)($this->me['username'] ?? ''); }
    private function colVis(string $k): bool { $h = $this->me['hidden_cols'] ?? []; return !is_array($h) || !in_array($k, $h, true); }
    private function visCols(): array { return array_values(array_filter(self::COL_DEFS, fn($c) => $this->colVis($c[0]))); }

    /** syncRefMaps: the zones / states / regions / products found in the rows join the fixed lists */
    private function syncRefMaps(): void {
        $this->zoneState = self::ZONE_STATE; $this->stateRo = self::STATE_RO; $this->allRos = self::ALL_ROS; $this->allItems = self::ALL_ITEMS; $this->scol = self::SCOL;
        foreach ($this->D as $d) {
            $z = self::u($d, 'zone'); $s = self::u($d, 'state'); $r = self::u($d, 'ro'); $it = self::u($d, 'item');
            $T = fn($v) => AppJs::truthy($v);
            if ($T($z) && $T($s)) { $z = (string)$z; if (!isset($this->zoneState[$z])) $this->zoneState[$z] = []; if (!in_array($s, $this->zoneState[$z], true)) $this->zoneState[$z][] = $s; }
            if ($T($s) && !isset($this->scol[(string)$s])) $this->scol[(string)$s] = self::PAL[count($this->scol) % count(self::PAL)];
            if ($T($s) && $T($r)) { if (!isset($this->stateRo[(string)$s])) $this->stateRo[(string)$s] = []; if (!in_array($r, $this->stateRo[(string)$s], true)) $this->stateRo[(string)$s][] = $r; }
            if ($T($r) && !in_array($r, $this->allRos, true)) $this->allRos[] = $r;
            if ($T($it) && !in_array($it, $this->allItems, true)) $this->allItems[] = $it;
        }
    }
    private function statesFor(array $zones): array {
        $st = [];
        if (!$zones) foreach ($this->zoneState as $l) foreach ($l as $s) $st[] = $s;
        else foreach ($zones as $z) foreach ($this->zoneState[$z] ?? [] as $s) $st[] = $s;
        return self::jsSort(self::uniq($st));
    }
    private function rosFor(array $zones, array $states): array {
        $ro = [];
        if ($states) { foreach ($states as $s) foreach ($this->stateRo[$s] ?? [] as $r) $ro[] = $r; }
        elseif ($zones) { foreach ($zones as $z) foreach ($this->zoneState[$z] ?? [] as $s) foreach ($this->stateRo[$s] ?? [] as $r) $ro[] = $r; }
        else foreach ($this->stateRo as $l) foreach ($l as $r) $ro[] = $r;
        return self::jsSort(self::uniq($ro));
    }
    private function months(): array { return array_reverse(self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => self::monthOf($d), $this->D)), fn($m) => $m !== '')))); }
    /** what each filter offers, and the selection with every choice that is not offered (any more) dropped (restoreFilters / msRebuild) */
    private function buildFilters(array $f): void {
        $ok = fn(array $sel, array $vals) => array_values(array_filter($sel, fn($v) => in_array($v, $vals, true)));
        $months = $this->months();
        $zones = self::jsSort(array_map('strval', array_keys($this->zoneState)));
        $F = ['m' => $ok($f['m'], $months), 'z' => $ok($f['z'], $zones)];
        $states = $this->statesFor($F['z']);
        $F['s'] = $ok($f['s'], $states);
        $ros = $this->rosFor($F['z'], $F['s']);
        $F['r'] = $ok($f['r'], $ros);
        $F['i'] = $ok($f['i'], $this->allItems);
        $osv = $psv = null;
        if ($this->isSuper()) {
            $osv = self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => AppJs::or(self::u($d, 'orderStatus'), '---'), $this->D)), fn($v) => AppJs::truthy($v))));
            $psv = self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => AppJs::or(self::u($d, 'paymentStatus'), '---'), $this->D)), fn($v) => AppJs::truthy($v))));
        }
        $F['os'] = $osv === null ? [] : $ok($f['os'], array_map('strval', $osv));
        $F['ps'] = $psv === null ? [] : $ok($f['ps'], array_map('strval', $psv));
        $F['q'] = $f['q'];
        $this->F = $F;
        $vl = fn(array $l) => array_map(fn($v) => ['value' => (string)$v, 'label' => (string)$v], $l);
        $this->opt = [
            'months' => array_map(fn($m) => ['value' => $m, 'label' => self::fmtMonth($m)], $months),
            'zones' => $vl($zones), 'states' => $vl($states), 'ros' => $vl($ros),
            'items' => array_map(fn($i) => ['value' => (string)$i, 'label' => self::ilbl($i)], $this->allItems),
            'order_status' => $osv === null ? null : $vl($osv), 'payment_status' => $psv === null ? null : $vl($psv),
        ];
    }

    /** filteredData(ov): the rows under the filters ($months replaces the month selection) */
    private function filtered(?array $months = null): array {
        $F = $this->F; $months ??= $F['m'];
        $q = mb_strtolower($F['q'], 'UTF-8');
        $out = [];
        foreach ($this->D as $d) {
            if ($months && !in_array(self::monthOf($d), $months, true)) continue;
            if ($F['z'] && !in_array(self::u($d, 'zone'), $F['z'], true)) continue;
            if ($F['s'] && !in_array(self::u($d, 'state'), $F['s'], true)) continue;
            if ($F['r'] && !in_array(self::u($d, 'ro'), $F['r'], true)) continue;
            if ($F['i'] && !in_array(self::u($d, 'item'), $F['i'], true)) continue;
            if ($F['os'] && !in_array(self::s(AppJs::or(self::u($d, 'orderStatus'), '---')), $F['os'], true)) continue;
            if ($F['ps'] && !in_array(self::s(AppJs::or(self::u($d, 'paymentStatus'), '---')), $F['ps'], true)) continue;
            if ($q !== '') {
                $h = '';
                foreach (['outlet', 'roCode', 'district', 'state', 'salesArea', 'ro', 'zone', 'item'] as $k) $h .= self::s(self::u($d, $k));
                if (mb_strpos(mb_strtolower($h, 'UTF-8'), $q) === false) continue;
            }
            $out[] = $d;
        }
        return $out;
    }
    private function targets(): array {
        if ($this->tg === null) {
            $this->tg = [];
            if ($this->pdo) {
                try { ensureTargetsTable($this->pdo); $this->tg = $this->pdo->query("SELECT * FROM `targets` ORDER BY `month` DESC")->fetchAll(PDO::FETCH_ASSOC); }
                catch (Throwable $e) { error_log('app-dash targets: ' . $e->getMessage()); }
            }
        }
        return $this->tg;
    }
    private function targetActual(array $t, ?array $months): float {
        $a = 0;
        foreach ($this->D as $d) {
            $dm = self::monthOf($d);
            if ($months === null ? $dm !== (string)$t['month'] : ($months && !in_array($dm, $months, true))) continue;
            $v = (string)$t['scope_value'];
            $hit = match ((string)$t['scope_type']) { 'zone' => self::u($d, 'zone') === $v, 'state' => self::u($d, 'state') === $v, 'ro' => self::u($d, 'ro') === $v, default => false };
            if ($hit) $a = $a + self::n(self::u($d, 'vol'));
        }
        return (float)$a;
    }

    // ═══════════ dash_view ═══════════
    public function view(): array {
        $F = $this->F;
        $data = $this->filtered();
        $months = $F['m'];
        return [
            'filters' => $this->opt + ['selected' => $F],
            'active_month' => count($months) === 1 ? $months[0] : '',
            'month_label' => !$months ? '— All months' : (count($months) === 1 ? '— ' . self::fmtMonth($months[0]) : '— ' . count($months) . ' months selected'),
            'metrics' => $this->metrics($data),
            'targets' => $this->targetBars(),
            'mom' => $this->trendAlerts(),
            'charts' => $this->charts($data),
            'heatmap' => $this->heatmap(),
            'top' => $this->topOutlets($data),
            'raw_count' => count($data),
            'raw_count_text' => '— ' . count($data) . ' records',
            'orders' => $this->os,
            'sig' => $this->sig(),
            'rev' => $this->rev,
        ];
    }
    /** index.html salesSig: changes when the rows, the order pipeline or an order's status changes */
    public function sig(): string {
        $s = 0; $st = '';
        foreach ($this->D as $d) { $s = $s + self::n(self::u($d, 'vol')) + self::n(self::u($d, 'ea')); if (self::u($d, 'src') === 'orders') $st .= self::s(self::u($d, 'orderStatus')) . self::s(self::u($d, 'paymentStatus')); }
        return md5($this->rev . '|' . count($this->D) . '|' . AppJs::numStr((float)$s) . '|' . json_encode($this->os) . '|' . $st);
    }
    private static function badge($c, $p): ?array {   // momBadge
        if (!AppJs::truthy($p)) return null;
        $pct = AppJs::round(((float)$c - (float)$p) / (float)$p * 100);
        if (is_nan($pct)) return ['text' => '▼ NaN%', 'dir' => -1];
        if ($pct == 0) return ['text' => '0%', 'dir' => 0];
        return ['text' => ($pct > 0 ? '▲' : '▼') . ' ' . AppJs::numStr(abs($pct)) . '%', 'dir' => $pct > 0 ? 1 : -1];
    }
    private function metrics(array $data): array {
        $tv = self::tot($data, 'vol');
        $outlets = count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $data)));
        $days = count(self::uniq(array_map(fn($d) => self::u($d, 'date'), $data)));
        $itemVol = fn(array $rows, string $it) => self::tot(array_values(array_filter($rows, fn($d) => self::u($d, 'item') === $it)), 'vol');
        $defVol = $itemVol($data, self::HP); $tmVol = $itemVol($data, self::TM);
        $sel = $this->F['m'];
        $pvol = $pout = $pdef = $ptm = 0; $has = false;
        if (count($sel) === 1) {
            $pd = $this->filtered([self::prevMonth($sel[0])]);
            if ($pd) { $has = true; $pvol = self::tot($pd, 'vol'); $pout = count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $pd))); $pdef = $itemVol($pd, self::HP); $ptm = $itemVol($pd, self::TM); }
        }
        $mb = fn($c, $p) => $has ? self::badge($c, $p) : null;
        $klv = fn($x) => AppJs::toFixed(AppJs::parseFloat(self::s($x)) / 1000, 1) . ' KL';   // the count-up's last value: parseFloat(dataset.count)
        $cnt = fn($x) => self::fmt(AppJs::parseFloat(self::s($x)));
        $pc = fn($x) => self::fmt(AppJs::round(AppJs::truthy($tv) ? (float)$x / (float)$tv * 100 : 0)) . '% of total';
        $out = [
            ['key' => 'mtd', 'report' => 'mtd', 'arg' => null, 'tone' => 'bl', 'label' => 'MTD Volume', 'badge' => $mb($tv, $pvol), 'value' => $klv($tv), 'sub' => self::fmt($tv) . ' litres', 'vs' => $has ? 'vs ' . self::kl($pvol) : null],
            ['key' => 'hp', 'report' => 'item', 'arg' => self::HP, 'tone' => 'gr', 'label' => 'HP DEF 1x20L', 'badge' => $mb($defVol, $pdef), 'value' => $klv($defVol), 'sub' => $pc($defVol), 'vs' => null],
            ['key' => 'tm', 'report' => 'item', 'arg' => self::TM, 'tone' => 'am', 'label' => 'TM DEF 20L', 'badge' => $mb($tmVol, $ptm), 'value' => $klv($tmVol), 'sub' => $pc($tmVol), 'vs' => null],
            ['key' => 'outlets', 'report' => 'outlets', 'arg' => null, 'tone' => 'pu', 'label' => 'Active Outlets', 'badge' => $mb($outlets, $pout), 'value' => $cnt($outlets), 'sub' => 'over ' . $days . ' days', 'vs' => $has ? 'vs ' . $pout : null],
        ];
        $os = $this->os;
        if ($os && ($os['pending']['c'] || $os['transit']['c'] || $os['delivered']['c'])) {
            foreach ([['pending', 'Orders pending approval', '#d97706', 'live'], ['transit', 'Orders in transit', '#2563eb', 'live'], ['delivered', 'Orders delivered', '#059669', 'POD uploaded']] as [$k, $l, $c, $sub])
                $out[] = ['key' => $k, 'report' => $k, 'arg' => null, 'tone' => $c, 'label' => $l, 'badge' => null, 'value' => self::fmt($os[$k]['c']), 'sub' => self::kl($os[$k]['vol']) . ' • ' . $sub, 'vs' => null];
        }
        if (count($sel) === 1 && $days > 0) {
            $dim = self::daysIn($sel[0]);
            $rate = $tv / $days;
            $proj = AppJs::round($rate * $dim);
            $rem = $dim - $days;
            if ($rem > 0) $out[] = ['key' => 'proj', 'report' => 'proj', 'arg' => null, 'tone' => '#6366f1', 'label' => 'Projected EOM', 'badge' => null, 'value' => $klv($proj), 'sub' => $rem . ' days left • ' . self::kl($rate) . '/day', 'vs' => null];
        }
        return $out;
    }
    /** renderTargetBars: only when exactly one month is selected */
    private function targetBars(): ?array {
        $sel = $this->F['m'];
        if (count($sel) !== 1) return null;
        $cur = $sel[0];
        $list = array_values(array_filter($this->targets(), fn($t) => (string)$t['month'] === $cur));
        if (!$list) return null;
        return array_map(function ($t) {
            $actual = $this->targetActual($t, null);
            $tv = $t['target_vol'];
            $pct = AppJs::truthy($tv) ? min(AppJs::round($actual / (float)$tv * 100), 100) : 0;
            $col = $pct >= 90 ? '#059669' : ($pct >= 60 ? '#d97706' : '#dc2626');
            return ['scope' => (string)$t['scope_value'], 'pct' => AppJs::json((float)$pct), 'color' => $col,
                'text' => AppJs::numStr((float)$pct) . '% (' . self::kl($actual) . ' / ' . self::kl(self::n($tv)) . ')'];
        }, $list);
    }
    /** checkTrendAlerts: the latest two months by state, under the other filters */
    private function trendAlerts(): ?array {
        $src = $this->filtered([]);
        $months = self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => self::monthOf($d), $src)), fn($m) => $m !== '')));
        if (count($months) < 2) return null;
        $cur = $months[count($months) - 1]; $prev = $months[count($months) - 2];
        $cv = new AppDashObj(); $pv = new AppDashObj();
        foreach ($src as $d) { $m = self::monthOf($d); if ($m === $cur) $cv->add(self::u($d, 'state'), self::n(self::u($d, 'vol'))); if ($m === $prev) $pv->add(self::u($d, 'state'), self::n(self::u($d, 'vol'))); }
        $all = self::uniq(array_merge($cv->keys(), $pv->keys()));
        $alerts = [];
        foreach ($all as $s) {
            $c = $cv->get($s); if (!AppJs::truthy($c)) $c = 0;
            $p = $pv->get($s); if (!AppJs::truthy($p)) $p = 0;
            if (AppJs::truthy($p) && $p > 0) $alerts[] = ['state' => $s, 'pct' => AppJs::round(($c - $p) / $p * 100), 'cur' => $c, 'prev' => $p];
            elseif ($c > 0) $alerts[] = ['state' => $s, 'pct' => 100.0, 'cur' => $c, 'prev' => 0];
        }
        usort($alerts, fn($a, $b) => self::sg($a['pct'] - $b['pct']));
        if (!$alerts) return null;
        return ['count' => count($alerts), 'latest' => $cur, 'previous' => $prev, 'alerts' => array_map(fn($a) => [
            'state' => $a['state'], 'pct' => AppJs::json((float)$a['pct']), 'dir' => $a['pct'] > 0 ? 1 : ($a['pct'] < 0 ? -1 : 0),
            'prev' => self::kl($a['prev']), 'cur' => self::kl($a['cur']), 'change' => ($a['pct'] > 0 ? '+' : '') . AppJs::numStr((float)$a['pct']) . '%'], $alerts)];
    }
    private function charts(array $data): array {
        $states = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'state'), $data)));
        $dates = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'date'), $data)));
        $items = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'item'), $data)));
        $lab = fn($dt) => mb_substr(self::s($dt), 5);
        $vol = fn($d) => self::n(self::u($d, 'vol'));
        // 1 cumulative by state
        $daily = [];
        foreach ($data as $d) { $k = self::s(self::u($d, 'state')); $daily[$k] ??= new AppDashObj(); $daily[$k]->add(self::u($d, 'date'), $vol($d)); }
        $cum = [];
        foreach ($states as $s) {
            $c = 0; $row = [];
            foreach ($dates as $dt) { $v = isset($daily[self::s($s)]) ? $daily[self::s($s)]->get($dt) : null; $c = $c + (AppJs::truthy($v) ? $v : 0); $row[] = $c; }
            $cum[] = ['label' => $s === null ? null : self::s($s), 'color' => $s !== null ? ($this->scol[$s] ?? null) : null, 'data' => array_map(fn($v) => AppJs::truthy($v) ? AppJs::json((float)$v) : 0, $row)];
        }
        // 2 state bar
        $stVol = new AppDashObj(); foreach ($data as $d) $stVol->add(self::u($d, 'state'), $vol($d));
        $stK = $stVol->keys(); usort($stK, fn($a, $b) => self::sg($stVol->get($b) - $stVol->get($a)));
        // 3 product doughnut
        $pVol = new AppDashObj(); foreach ($data as $d) $pVol->add(self::u($d, 'item'), $vol($d));
        $pK = $pVol->keys();
        // 4 daily by product
        $dBy = [];
        foreach ($items as $it) { $o = new AppDashObj(); foreach ($dates as $dt) $o->set($dt, 0); $dBy[self::s($it)] = $o; }
        foreach ($data as $d) { $k = self::s(self::u($d, 'item')); $dBy[$k] ??= new AppDashObj(); $dBy[$k]->add(self::u($d, 'date'), $vol($d)); }
        // 5 regional offices
        $roVol = new AppDashObj(); foreach ($data as $d) $roVol->add(self::u($d, 'ro'), $vol($d));
        $roK = $roVol->keys(); usort($roK, fn($a, $b) => self::sg($roVol->get($b) - $roVol->get($a)));
        // 6 daily total
        $dTot = new AppDashObj(); foreach ($data as $d) $dTot->add(self::u($d, 'date'), $vol($d));
        $dDates = self::jsSort($dTot->keys());
        $num = fn($v) => $v === null ? null : AppJs::json((float)$v);
        return [
            'cumulative' => ['labels' => array_map($lab, $dates), 'series' => $cum],
            'state' => ['labels' => $stK, 'data' => array_map(fn($k) => $num($stVol->get($k)), $stK), 'colors' => array_map(fn($k) => $this->scol[$k] ?? '#888', $stK)],
            'product' => ['labels' => array_map(fn($k) => self::ILBL[$k] ?? $k, $pK), 'data' => array_map(fn($k) => $num($pVol->get($k)), $pK), 'colors' => array_map(fn($k) => self::ICOL[$k] ?? '#888', $pK),
                'tips' => array_map(fn($k) => (self::ILBL[$k] ?? $k) . ': ' . self::kl($pVol->get($k)) . ' (' . self::fmt($pVol->get($k)) . 'L)', $pK)],
            'product_daily' => ['labels' => array_map($lab, $dates), 'series' => array_map(fn($it) => ['label' => self::ilbl($it), 'color' => $it !== null ? (self::ICOL[$it] ?? '#888') : '#888',
                'data' => array_map(function ($dt) use ($dBy, $it, $num) { $v = $dBy[self::s($it)]->get($dt); return AppJs::truthy($v) ? $num($v) : 0; }, $dates)], $items)],
            'ro' => ['labels' => array_map(fn($r) => self::replaceFirst(self::replaceFirst(self::replaceFirst($r, ' RET RO', ''), ' RETAIL REG', ''), ' RETAIL REGI', ''), $roK), 'names' => $roK,
                'data' => array_map(fn($k) => $num($roVol->get($k)), $roK)],
            'trend' => ['labels' => array_map($lab, $dDates), 'data' => array_map(fn($k) => $num($dTot->get($k)), $dDates)],
        ];
    }
    /** the State x Month heatmap: every month, under the other filters */
    private function heatmap(): array {
        $src = $this->filtered([]);
        $states = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'state'), $src)));
        $months = self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => self::monthOf($d), $src)), fn($m) => $m !== '')));
        $hm = []; $max = 0;
        foreach ($src as $d) {
            $k = self::s(self::u($d, 'state')) . '|' . self::monthOf($d);
            $c = $hm[$k] ?? 0; if (!AppJs::truthy($c)) $c = 0;
            $hm[$k] = $c + self::n(self::u($d, 'vol'));
            if ($hm[$k] > $max) $max = $hm[$k];
        }
        $color = function ($v) use ($max) {
            if (!AppJs::truthy($v) || !AppJs::truthy($max)) return '#f9fafb';
            $p = $v / $max;
            return $p < 0.15 ? '#dbeafe' : ($p < 0.3 ? '#93c5fd' : ($p < 0.5 ? '#3b82f6' : ($p < 0.75 ? '#1d4ed8' : '#1e3a8a')));
        };
        $rows = [];
        foreach ($states as $s) {
            $total = 0; $cells = [];
            foreach ($months as $m) {
                $v = $hm[self::s($s) . '|' . $m] ?? 0; if (!AppJs::truthy($v)) $v = 0;
                $total = $total + $v;
                $cells[] = ['v' => AppJs::json((float)$v), 'text' => AppJs::truthy($v) ? self::kl($v) : '—', 'bg' => $color($v),
                    'fg' => ($max != 0 && $v / $max > 0.3) ? '#fff' : '#374151', 'title' => self::s($s) . ' ' . self::fmtMonth($m) . ': ' . self::fmt($v) . 'L'];
            }
            $rows[] = ['state' => self::s($s), 'cells' => $cells, 'total' => self::kl($total)];
        }
        return ['months' => array_map(fn($m) => ['value' => $m, 'label' => self::fmtMonth($m)], $months), 'rows' => $rows];
    }
    private function topOutlets(array $data): array {
        $vol = new AppDashObj(); $ea = new AppDashObj(); $meta = new AppDashObj();
        foreach ($data as $d) { $o = self::u($d, 'outlet'); $vol->add($o, self::n(self::u($d, 'vol'))); $ea->add($o, self::n(self::u($d, 'ea'))); $meta->set($o, $d); }
        $keys = $vol->keys();
        $sorted = $keys; usort($sorted, fn($a, $b) => self::sg($vol->get($b) - $vol->get($a)));
        $sorted = array_slice($sorted, 0, 25);
        $rows = [];
        foreach ($sorted as $i => $o) {
            $m = $meta->get($o);
            $st = self::u($m, 'state');
            $rows[] = ['rank' => $i + 1, 'outlet' => $o, 'state' => self::s($st), 'state_class' => $st !== null ? (self::SC[$st] ?? '') : '', 'color' => $st !== null ? ($this->scol[$st] ?? null) : null,
                'district' => self::s(self::u($m, 'district')), 'ro' => self::s(self::u($m, 'ro')), 'sales_area' => self::s(self::u($m, 'salesArea')),
                'ea' => self::fmt($ea->get($o)), 'vol' => self::fmt($vol->get($o))];
        }
        return ['count_text' => 'Top ' . count($sorted) . ' of ' . count($keys) . ' outlets', 'rows' => $rows];
    }

    // ═══════════ raw_view ═══════════
    /** sortData: the Raw Data sort (newest first by default; rows of one date: the later row first) */
    private function sortRows(array $data, string $k, int $dir): array {
        $pos = array_keys($data);
        $idx = array_map(null, $pos, $data);
        usort($idx, function ($A, $B) use ($k, $dir) {
            [$pa, $a] = $A; [$pb, $b] = $B;
            if ($k === 'date' && self::s(self::u($a, 'date')) === self::s(self::u($b, 'date'))) return self::sg(($pb - $pa) * -$dir);
            $va = self::u($a, $k) ?? ''; $vb = self::u($b, $k) ?? '';
            if (in_array($k, ['ea', 'vol', 'invoiceAmount'], true)) {
                $fa = AppJs::parseFloat(self::s($va)); $fb = AppJs::parseFloat(self::s($vb));
                if (!AppJs::truthy($fa)) $fa = 0; if (!AppJs::truthy($fb)) $fb = 0;
                return self::sg(($fa - $fb) * $dir);
            }
            if ((is_int($va) || is_float($va)) && (is_int($vb) || is_float($vb))) return self::sg(($va - $vb) * $dir);
            return self::sg(self::lc(self::s($va), self::s($vb)) * $dir);
        });
        return array_map(fn($x) => $x[1], $idx);
    }
    /** rawCellHtml: what a Raw Data cell shows */
    public static function cell(array $d, string $k): string {
        $g = fn($x) => self::u($d, $x);
        switch ($k) {
            case 'outlet': case 'state': case 'salesArea': case 'ro': case 'zone': return self::s($g($k));
            case 'roCode': return self::s(AppJs::or($g('roCode'), ''));
            case 'item': return self::s($g('item') === self::TM ? 'TM DEF 20L' : $g('item'));
            case 'ea': return self::s($g('ea'));
            case 'vol': return self::fmt(self::n($g('vol')));
            case 'invoiceAmount': return self::s(AppJs::or($g('invoiceAmount'), '---'));
            case 'district': return self::s(AppJs::or($g('district'), '---'));
            default: return self::s(AppJs::or($g($k), '---'));
        }
    }
    public function raw(string $sort, int $dir, int $limit): array {
        $cols = $this->visCols();
        $keys = array_column(self::COL_DEFS, 0);
        if (!in_array($sort, $keys, true)) $sort = 'date';
        $dir = $dir > 0 ? 1 : -1;
        $limit = max(1, $limit);
        $data = $this->sortRows($this->filtered(), $sort, $dir);
        $n = count($data);
        $shown = array_slice($data, 0, $limit);
        $sel = $this->F['m'];
        return [
            'cols' => array_map(fn($c) => ['key' => $c[0], 'label' => $c[1]], $cols),
            'sort' => $sort, 'dir' => $dir,
            'rows' => array_map(fn($d) => ['outlet' => self::u($d, 'outlet'), 'state_class' => (($st = self::u($d, 'state')) !== null ? (self::SC[$st] ?? '') : ''),
                'cells' => array_map(fn($c) => self::cell($d, $c[0]), $cols)], $shown),
            'count' => $n, 'count_text' => $n . ' records', 'shown' => count($shown),
            'more_text' => count($shown) < $n ? 'Showing ' . self::fmt(count($shown)) . ' of ' . self::fmt($n) . ' rows' : null,
            'month_label' => !$sel ? '— All months' : (count($sel) === 1 ? '— ' . self::fmtMonth($sel[0]) : '— ' . count($sel) . ' months selected'),
            'q' => mb_strtolower($this->F['q'], 'UTF-8'),
        ];
    }

    // ═══════════ admin_view ═══════════
    /**
     * The Admin tab's "All entries" (getAdminData + renderAdminTable): the filtered rows without the ones of the order workflow, oldest date first
     * (a stable sort), the visible columns with the Raw Data cells, each row's id, note and values (the edit form and "update" send them back).
     * The first $limit rows (the phone shows them in steps); 'ids' = every row's id (select all).
     */
    public function admin(int $limit): array {
        $cols = $this->visCols();
        $data = array_values(array_filter($this->filtered(), fn($d) => self::u($d, 'src') !== 'orders'));
        $pos = array_keys($data);
        usort($pos, function ($a, $b) use ($data) {
            $c = self::sg(self::lc(self::s(self::u($data[$a], 'date')), self::s(self::u($data[$b], 'date'))));
            return $c !== 0 ? $c : $a <=> $b;
        });
        $data = array_map(fn($i) => $data[$i], $pos);
        $n = count($data);
        $shown = array_slice($data, 0, max(1, $limit));
        $sel = $this->F['m'];
        $keys = array_column(self::COL_DEFS, 0);
        return [
            'cols' => array_map(fn($c) => ['key' => $c[0], 'label' => $c[1]], $cols),
            'rows' => array_map(function ($d) use ($cols, $keys) {
                $v = [];
                foreach ($keys as $k) if (array_key_exists($k, $d)) $v[$k] = $d[$k];
                return ['id' => self::u($d, 'id'), 'outlet' => self::u($d, 'outlet'), 'notes' => self::u($d, 'notes'),
                    'state_class' => (($st = self::u($d, 'state')) !== null ? (self::SC[$st] ?? '') : ''),
                    'cells' => array_map(fn($c) => self::cell($d, $c[0]), $cols), 'row' => (object)$v];
            }, $shown),
            'ids' => array_map(fn($d) => self::u($d, 'id'), $data),
            'count' => $n, 'count_text' => $n . ' records', 'shown' => count($shown),
            'more_text' => count($shown) < $n ? 'Showing ' . self::fmt(count($shown)) . ' of ' . self::fmt($n) . ' rows' : null,
            'month_label' => !$sel ? '— All months' : (count($sel) === 1 ? '— ' . self::fmtMonth($sel[0]) : '— ' . count($sel) . ' months'),
            'filters' => $this->opt + ['selected' => $this->F],
            'sig' => $this->sig(),
        ];
    }

    // ═══════════ outlet_dive ═══════════
    public function dive(string $name): array {
        $entries = array_values(array_filter($this->D, fn($d) => self::u($d, 'outlet') === $name));
        if (!$entries) return ['found' => false];
        usort($entries, fn($a, $b) => self::lc(self::s(AppJs::or(self::u($b, 'date'), '')), self::s(AppJs::or(self::u($a, 'date'), ''))));
        $d0 = $entries[0];
        $meta = array_values(array_filter([self::u($d0, 'district'), self::u($d0, 'state'), self::u($d0, 'ro'), self::u($d0, 'zone'),
            AppJs::truthy(self::u($d0, 'roCode')) ? 'SAP: ' . self::s(self::u($d0, 'roCode')) : ''], fn($v) => AppJs::truthy($v)));
        $tv = self::tot($entries, 'vol'); $te = self::tot($entries, 'ea');
        $by = [];
        foreach ($entries as $d) {
            $m = AppJs::or(self::u($d, 'month'), AppJs::truthy(self::u($d, 'date')) ? mb_substr(self::s(self::u($d, 'date')), 0, 7) : null, '?');
            $m = self::s($m);
            $by['k' . $m] ??= ['m' => $m, 'vol' => 0, 'ea' => 0, 'n' => 0];
            $by['k' . $m]['vol'] = $by['k' . $m]['vol'] + self::n(self::u($d, 'vol'));
            $by['k' . $m]['ea'] = $by['k' . $m]['ea'] + self::n(self::u($d, 'ea'));
            $by['k' . $m]['n']++;
        }
        $mk = array_reverse(self::jsSort(array_map(fn($x) => $x['m'], $by)));
        return [
            'found' => true, 'title' => $name, 'meta' => implode(' • ', array_map(fn($v) => self::s($v), $meta)),
            'cards' => [['label' => 'Total Volume', 'value' => self::kl($tv), 'color' => '#1a56db'], ['label' => 'Total EA', 'value' => self::fmt($te), 'color' => '#059669'],
                ['label' => 'Transactions', 'value' => (string)count($entries), 'color' => '#7c3aed']],
            'months' => array_map(function ($m) use ($by, $tv) {
                $b = $by['k' . $m];
                return ['label' => self::fmtMonth($m), 'value' => self::kl($b['vol']), 'pct' => AppJs::json((float)(AppJs::truthy($tv) ? AppJs::round($b['vol'] / $tv * 100) : 0))];
            }, $mk),
            'cols' => ['Date', 'Item', 'EA', 'Volume (L)', 'Order Status', 'Invoice No.', 'Payment Status'],
            'rows' => array_map(fn($d) => [self::s(self::u($d, 'date')), self::u($d, 'item') === self::TM ? 'TM DEF 20L' : self::s(AppJs::or(self::u($d, 'item'), '')),
                self::s(self::u($d, 'ea')), self::fmt(self::n(self::u($d, 'vol'))), self::s(AppJs::or(self::u($d, 'orderStatus'), '---')),
                self::s(AppJs::or(self::u($d, 'invoiceNo'), '---')), self::s(AppJs::or(self::u($d, 'paymentStatus'), '---'))], $entries),
        ];
    }

    // ═══════════ CSV ═══════════
    private static function csv(array $rows): string {
        return "\u{FEFF}" . implode("\n", array_map(fn($r) => implode(',', array_map(function ($c) {
            $s = $c === null ? '' : AppJs::str($c);
            return (str_contains($s, ',') || str_contains($s, '"') || str_contains($s, "\n")) ? '"' . str_replace('"', '""', $s) . '"' : $s;
        }, $r)), $rows));
    }
    public function dashCsv(): array {
        $vol = new AppDashObj(); $ea = new AppDashObj(); $meta = new AppDashObj();
        foreach ($this->filtered() as $d) { $o = self::u($d, 'outlet'); $vol->add($o, self::n(self::u($d, 'vol'))); $ea->add($o, self::n(self::u($d, 'ea'))); $meta->set($o, $d); }
        $sorted = $vol->keys(); usort($sorted, fn($a, $b) => self::sg($vol->get($b) - $vol->get($a)));
        $rows = [['Outlet', 'State', 'District', 'Regional Office', 'Sales Area', 'Zone', 'EA', 'Volume (L)']];
        foreach ($sorted as $o) { $m = $meta->get($o); $rows[] = [$o, self::u($m, 'state'), self::u($m, 'district'), self::u($m, 'ro'), self::u($m, 'salesArea'), self::u($m, 'zone'), $ea->get($o), $vol->get($o)]; }
        return [self::csv($rows), 'HPCL_Dashboard_Summary.csv'];
    }
    public function rawCsv(): array {
        $data = $this->filtered();
        usort($data, fn($a, $b) => self::lc(self::s(self::u($a, 'date')), self::s(self::u($b, 'date'))));
        $cols = $this->visCols();
        $rows = [array_map(fn($c) => $c[1], $cols)];
        foreach ($data as $d) $rows[] = array_map(fn($c) => self::u($d, $c[0]) ?? '---', $cols);
        return [self::csv($rows), 'HPCL_Raw_Data.csv'];
    }

    // ═══════════ Executive Summary ═══════════
    /** execHtml's page as data, filled by execHtml (texts as the page shows them; tone of a target: green | orange | red) */
    public array $execParts = [];

    public function execHtml(): string {
        $this->execParts = [];
        $e = fn($s) => htmlspecialchars(self::s($s), ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
        $data = $this->filtered();
        $tv = self::tot($data, 'vol');
        $outlets = count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $data)));
        $defVol = self::tot(array_values(array_filter($data, fn($d) => self::u($d, 'item') === self::HP)), 'vol');
        $tmVol = self::tot(array_values(array_filter($data, fn($d) => self::u($d, 'item') === self::TM)), 'vol');
        $sel = $this->F['m'];
        $monthLabel = count($sel) === 1 ? self::fmtMonth($sel[0]) : 'All Months';
        $zoneVol = new AppDashObj(); $stVol = new AppDashObj(); $oVol = new AppDashObj(); $oMeta = new AppDashObj();
        foreach ($data as $d) {
            $v = self::n(self::u($d, 'vol'));
            $zoneVol->add(self::u($d, 'zone'), $v); $stVol->add(self::u($d, 'state'), $v); $oVol->add(self::u($d, 'outlet'), $v); $oMeta->set(self::u($d, 'outlet'), $d);
        }
        $desc = function (AppDashObj $o) { $k = $o->keys(); usort($k, fn($a, $b) => self::sg($o->get($b) - $o->get($a))); return $k; };
        $topO = array_slice($desc($oVol), 0, 10);
        $tgt = '';
        foreach ($this->targets() as $t) {
            if ($sel && !in_array((string)$t['month'], $sel, true)) continue;
            $actual = $this->targetActual($t, $sel);
            $tvol = $t['target_vol'];
            $pct = AppJs::truthy($tvol) ? AppJs::round($actual / (float)$tvol * 100) : 0;
            $this->execParts['targets'][] = ['scope' => self::s($t['scope_value']), 'target' => self::fmt(self::n($tvol)), 'actual' => self::fmt($actual), 'pct' => AppJs::numStr((float)$pct) . '%', 'tone' => $pct >= 90 ? 'green' : ($pct >= 60 ? 'orange' : 'red')];
            $tgt .= '<tr><td>' . $e($t['scope_value']) . '</td><td style="text-align:right">' . self::fmt(self::n($tvol)) . '</td><td style="text-align:right">' . self::fmt($actual) . '</td><td style="text-align:right;font-weight:bold;color:'
                . ($pct >= 90 ? 'green' : ($pct >= 60 ? 'orange' : 'red')) . '">' . AppJs::numStr((float)$pct) . '%</td></tr>';
        }
        $share = fn($v) => AppJs::numStr(AppJs::round(fdiv((float)$v, (float)$tv) * 100)) . '%';
        $this->execParts = [
            'title' => 'HPCL DEF Sales — Executive Summary',
            'sub' => self::s($monthLabel) . ' • Generated ' . date('j F Y') . ' • Rohan Energy',
            'brand' => 'HPCL',
            'kpis' => [['label' => 'Total Volume', 'value' => self::kl($tv)], ['label' => 'HP DEF 1x20L', 'value' => self::kl($defVol)], ['label' => 'TM DEF 20L', 'value' => self::kl($tmVol)], ['label' => 'Active Outlets', 'value' => (string)$outlets]],
            'targets' => $this->execParts['targets'] ?? [],
            'zones' => array_map(fn($z) => ['name' => self::s($z), 'vol' => self::fmt($zoneVol->get($z)), 'share' => $share($zoneVol->get($z))], $desc($zoneVol)),
            'states' => array_map(fn($st) => ['name' => self::s($st), 'vol' => self::fmt($stVol->get($st)), 'share' => $share($stVol->get($st))], $desc($stVol)),
            'top' => array_map(fn($o, $i) => ['rank' => $i + 1, 'outlet' => self::s($o), 'state' => self::s(self::u($oMeta->get($o), 'state')), 'ro' => self::s(self::u($oMeta->get($o), 'ro')), 'vol' => self::fmt($oVol->get($o))], $topO, array_keys($topO)),
            'footer' => 'HPCL DEF Dashboard — Rohan Energy • Confidential',
        ];
        $h = '<!DOCTYPE html><html><head><meta charset="utf-8"><title>HPCL DEF Executive Summary</title>
  <style>body{font-family:\'Segoe UI\',sans-serif;padding:40px;color:#1a1a2e;max-width:800px;margin:0 auto}
  h1{font-size:20px;margin-bottom:4px}h2{font-size:14px;color:#374151;margin:20px 0 8px;border-bottom:2px solid #e5e7eb;padding-bottom:4px}
  .header{display:flex;justify-content:space-between;align-items:center;border-bottom:3px solid #1a56db;padding-bottom:12px;margin-bottom:20px}
  .kpi-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:20px}
  .kpi{background:#f9fafb;border-radius:8px;padding:12px;text-align:center;border:1px solid #e5e7eb}
  .kpi .v{font-size:22px;font-weight:700;color:#1a56db}.kpi .l{font-size:10px;color:#6b7280;text-transform:uppercase;letter-spacing:.5px}
  table{width:100%;border-collapse:collapse;font-size:12px;margin-bottom:16px}th{background:#f9fafb;padding:6px 8px;text-align:left;font-size:10px;text-transform:uppercase;border-bottom:2px solid #e5e7eb}
  td{padding:5px 8px;border-bottom:1px solid #f3f4f6}.footer{margin-top:30px;text-align:center;font-size:10px;color:#9ca3af;border-top:1px solid #e5e7eb;padding-top:10px}
  @media print{body{padding:20px}}</style></head><body>
  <div class="header"><div><h1>HPCL DEF Sales — Executive Summary</h1><div style="font-size:12px;color:#6b7280">' . $e($monthLabel) . ' &bull; Generated ' . date('j F Y') . ' &bull; Rohan Energy</div></div><div style="font-size:28px;font-weight:800;color:#1a56db">HPCL</div></div>
  <div class="kpi-grid">
    <div class="kpi"><div class="l">Total Volume</div><div class="v">' . self::kl($tv) . '</div></div>
    <div class="kpi"><div class="l">HP DEF 1x20L</div><div class="v">' . self::kl($defVol) . '</div></div>
    <div class="kpi"><div class="l">TM DEF 20L</div><div class="v">' . self::kl($tmVol) . '</div></div>
    <div class="kpi"><div class="l">Active Outlets</div><div class="v">' . $outlets . '</div></div>
  </div>
  ' . ($tgt !== '' ? '<h2>Target Progress</h2><table><tr><th>Scope</th><th style="text-align:right">Target (L)</th><th style="text-align:right">Actual (L)</th><th style="text-align:right">%</th></tr>' . $tgt . '</table>' : '') . '
  <h2>Zone Breakdown</h2><table><tr><th>Zone</th><th style="text-align:right">Volume (L)</th><th style="text-align:right">Share</th></tr>
  ' . implode('', array_map(fn($z) => '<tr><td>' . $e($z) . '</td><td style="text-align:right">' . self::fmt($zoneVol->get($z)) . '</td><td style="text-align:right">' . $share($zoneVol->get($z)) . '</td></tr>', $desc($zoneVol))) . '</table>
  <h2>State Breakdown</h2><table><tr><th>State</th><th style="text-align:right">Volume (L)</th><th style="text-align:right">Share</th></tr>
  ' . implode('', array_map(fn($s) => '<tr><td>' . $e($s) . '</td><td style="text-align:right">' . self::fmt($stVol->get($s)) . '</td><td style="text-align:right">' . $share($stVol->get($s)) . '</td></tr>', $desc($stVol))) . '</table>
  <h2>Top 10 Outlets</h2><table><tr><th>#</th><th>Outlet</th><th>State</th><th>RO</th><th style="text-align:right">Volume (L)</th></tr>
  ' . implode('', array_map(fn($o, $i) => '<tr><td>' . ($i + 1) . '</td><td>' . $e($o) . '</td><td>' . $e(self::u($oMeta->get($o), 'state')) . '</td><td style="font-size:11px">' . $e(self::u($oMeta->get($o), 'ro'))
            . '</td><td style="text-align:right;font-weight:600">' . self::fmt($oVol->get($o)) . '</td></tr>', $topO, array_keys($topO))) . '</table>
  <div class="footer">HPCL DEF Dashboard — Rohan Energy &bull; Confidential</div>
  </body></html>';
        return $h;
    }

    // ═══════════ dash-reports.js: the Excel reports ═══════════
    private static function mLab($m): string { $p = explode('-', AppJs::truthy($m) ? self::s($m) : ''); return count($p) === 2 ? self::s(self::MON[(int)$p[1] - 1] ?? null) . '-' . $p[0] : (AppJs::truthy($m) ? self::s($m) : ''); }
    private static function slug(string $s): string { return preg_replace('/^-+|-+$/', '', preg_replace('/[^A-Za-z0-9]+/', '-', str_replace('&', 'and', $s))); }
    /** a date as a real Excel date (06-Nov-2026), not text */
    public static function xd($s) {
        if (preg_match('/^(\d{4})-(\d{2})-(\d{2})/', AppJs::truthy($s) ? self::s($s) : '', $m)) return ['v' => (int)floor(gmmktime(0, 0, 0, (int)$m[2], (int)$m[3], (int)$m[1]) / 86400) + 25569, 'z' => self::DT];
        return AppJs::truthy($s) ? $s : '';
    }
    private static function num($v) { return (is_string($v) && preg_match('/^-?\d+(\.\d+)?$/', AppJs::trim($v))) ? AppJs::number($v) : $v; }
    public static function stamp(): string { return date('d') . '-' . self::MON[(int)date('n') - 1] . '-' . date('Y H:i'); }
    private function monthsSel(): array { return self::jsSort($this->F['m']); }
    private function periodTag(): string { $s = $this->monthsSel(); return !$s ? 'All-Months' : (count($s) === 1 ? self::mLab($s[0]) : count($s) . '-Months'); }
    private function periodText(): string { $s = $this->monthsSel(); return $s ? implode(', ', array_map(fn($m) => self::fmtMonth($m), $s)) : 'All months'; }
    private function otherFilters(): array {
        $o = [];
        foreach ([['z', 'Zone'], ['s', 'State'], ['r', 'Regional Office'], ['i', 'Product'], ['os', 'Order status'], ['ps', 'Payment status']] as [$k, $l]) {
            $v = $this->F[$k];
            if ($v) $o[] = $l . ': ' . implode(', ', array_map(fn($x) => $k === 'i' ? self::ilbl($x) : $x, $v));
        }
        if ($this->F['q'] !== '') $o[] = 'Search: "' . $this->F['q'] . '"';
        return $o;
    }
    private function fileName(string $label, ?string $tag, bool $noFilter): string {
        return self::BRAND . '_' . self::slug($label) . '_' . ($tag ?: $this->periodTag()) . ((!$noFilter && $this->otherFilters()) ? '_Filtered' : '') . '_' . date('Y-m-d') . '.xlsx';
    }
    private function scopeLine(): string { return 'Period: ' . $this->periodText() . '  |  ' . (implode('  |  ', $this->otherFilters()) ?: 'No other filters'); }
    private static function isObj($c): bool { return is_array($c) && array_key_exists('v', $c); }
    private static function fmtAll(int $from, int $to, string $z): array { $o = []; for ($i = $from; $i <= $to; $i++) $o[$i] = $z; return $o; }
    private static function jlen(string $s): int { return count(AppJs::units($s)); }

    /** toWS: a sheet spec {name, title, head, body, totals, fmt, scope, note} -> ['cells' => [[value, format] | null ...] rows, 'cols' => widths, 'filter' => ref | null] */
    public static function toWS(array $s, string $scopeDefault, string $who): array {
        $aoa = [[[$s['title'] ?? $s['name'], null]], [[array_key_exists('scope', $s) ? $s['scope'] : $scopeDefault, null]],
            [['Generated ' . self::stamp() . ($who !== '' ? ' by ' . $who : '') . '  |  Rohan Energy – HPCL Cluster 2 Reporting Portal', null]], []];
        $conv = fn(array $row) => array_map(fn($c) => self::isObj($c) ? [$c['v'], $c['z'] ?? null] : [$c, null], $row);
        $hr = count($aoa);
        $aoa[] = array_map(fn($h) => [$h, null], $s['head']);
        foreach ($s['body'] as $row) $aoa[] = $conv($row);
        if (!empty($s['totals'])) $aoa[] = $conv($s['totals']);
        $last = count($aoa) - 1;
        if (!empty($s['note'])) { $aoa[] = []; $aoa[] = [[$s['note'], null]]; }
        // the column formats (numbers only), then a cell's own format
        $f = $s['fmt'] ?? [];
        for ($r = $hr + 1; $r <= $last; $r++) foreach ($f as $c => $z) {
            if (!isset($aoa[$r][$c])) continue;
            [$v, $own] = $aoa[$r][$c];
            if (is_int($v) || is_float($v)) $aoa[$r][$c] = [$v, $own ?? $z];
        }
        // own formats win (patches are applied after the column formats)
        for ($r = $hr + 1; $r <= $last; $r++) {
            $src = $r - $hr - 1 < count($s['body']) ? $s['body'][$r - $hr - 1] : ($s['totals'] ?? []);
            foreach ($src as $c => $cell) if (self::isObj($cell) && !empty($cell['z'])) $aoa[$r][$c] = [$cell['v'], $cell['z']];
        }
        // widths
        $w = array_map(fn($h) => self::jlen(self::s($h)), $s['head']);
        $rows = !empty($s['totals']) ? array_merge($s['body'], [$s['totals']]) : $s['body'];
        foreach ($rows as $row) foreach (array_values($row) as $i => $c) {
            $v = self::isObj($c) ? (($c['z'] ?? null) === self::DT ? '00-Mmm-0000' : $c['v']) : $c;
            $l = (is_int($v) || is_float($v)) ? strlen(AppJs::numStr(AppJs::round((float)$v))) + 4 : self::jlen($v === null ? '' : self::s($v));
            if ($l > ($w[$i] ?? 0)) $w[$i] = $l;
        }
        ksort($w);
        $cols = array_map(fn($x) => max(9, min(60, $x + 2)), $w);
        $filter = count($s['body']) > 1 ? 'A' . ($hr + 1) . ':' . misColName(count($s['head'])) . ($hr + count($s['body']) + 1) : null;
        return ['cells' => $aoa, 'cols' => $cols, 'filter' => $filter];
    }
    private const BUILTIN = ['General' => 0, '0' => 1, '0.00' => 2, '#,##0' => 3, '#,##0.00' => 4, '0%' => 9, '0.00%' => 10];
    /** the workbook (as SheetJS writes it: inline strings, number formats as cell styles, column widths, the auto filter) */
    public static function book(array $sheets): string {
        $xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' . "\n";
        $rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
        $type = 'application/vnd.openxmlformats-officedocument.spreadsheetml.';
        $fmtId = []; $xfs = ['General' => 0]; $custom = 164;
        $style = function (?string $z) use (&$fmtId, &$xfs, &$custom): int {
            if ($z === null || $z === 'General') return 0;
            if (!isset($xfs[$z])) { $fmtId[$z] = self::BUILTIN[$z] ?? $custom++; $xfs[$z] = count($xfs); }
            return $xfs[$z];
        };
        $files = []; $list = ''; $rels = ''; $over = ''; $names = ''; $n = 0;
        foreach ($sheets as $name => $ws) {
            $n++;
            $data = ''; $maxC = 0; $maxR = 0;
            foreach ($ws['cells'] as $r => $row) {
                $cells = '';
                foreach ($row as $c => $cell) {
                    if ($cell === null) continue;
                    [$v, $z] = $cell;
                    if ($v === null) continue;
                    $ref = misColName($c + 1) . ($r + 1);
                    $maxC = max($maxC, $c); $maxR = max($maxR, $r);
                    $sa = ($st = $style((is_int($v) || is_float($v)) ? $z : null)) ? ' s="' . $st . '"' : '';
                    if (is_bool($v)) $cells .= '<c r="' . $ref . '" t="b"' . $sa . '><v>' . ($v ? 1 : 0) . '</v></c>';
                    elseif (is_int($v) || is_float($v)) {
                        if (is_float($v) && !is_finite($v)) $cells .= '<c r="' . $ref . '" t="e"><v>' . (is_nan($v) ? '#NUM!' : '#DIV/0!') . '</v></c>';
                        else $cells .= '<c r="' . $ref . '"' . $sa . '><v>' . (is_int($v) ? (string)$v : AppJs::numStr($v)) . '</v></c>';
                    } else $cells .= '<c r="' . $ref . '" t="inlineStr"><is><t xml:space="preserve">' . misX(AppJs::str($v)) . '</t></is></c>';
                }
                if ($cells !== '') $data .= '<row r="' . ($r + 1) . '">' . $cells . '</row>';
            }
            $cols = '';
            foreach ($ws['cols'] as $i => $wch) $cols .= '<col min="' . ($i + 1) . '" max="' . ($i + 1) . '" width="' . ($wch + 0.83203125) . '" customWidth="1"/>';
            $dim = 'A1:' . misColName($maxC + 1) . ($maxR + 1);
            $af = $ws['filter'] ? '<autoFilter ref="' . $ws['filter'] . '"/>' : '';
            $files["xl/worksheets/sheet$n.xml"] = $xml . '<worksheet xmlns="' . MIS_NS . '" xmlns:r="' . $rel . '"><dimension ref="' . $dim . '"/>' . ($cols !== '' ? '<cols>' . $cols . '</cols>' : '') . '<sheetData>' . $data . '</sheetData>' . $af . '</worksheet>';
            $list .= '<sheet name="' . misX($name) . '" sheetId="' . $n . '" r:id="rId' . $n . '"/>';
            $rels .= '<Relationship Id="rId' . $n . '" Type="' . $rel . '/worksheet" Target="worksheets/sheet' . $n . '.xml"/>';
            $over .= '<Override PartName="/xl/worksheets/sheet' . $n . '.xml" ContentType="' . $type . 'worksheet+xml"/>';
            if ($ws['filter']) {
                [$a, $b] = explode(':', $ws['filter']);
                $abs = fn($x) => preg_replace('/^([A-Z]+)(\d+)$/', '\$$1\$$2', $x);
                $names .= '<definedName name="_xlnm._FilterDatabase" localSheetId="' . ($n - 1) . '" hidden="1">\'' . misX(str_replace("'", "''", $name)) . '\'!' . $abs($a) . ':' . $abs($b) . '</definedName>';
            }
        }
        $nf = ''; foreach ($fmtId as $z => $id) if ($id >= 164) $nf .= '<numFmt numFmtId="' . $id . '" formatCode="' . misX($z) . '"/>';
        $xf = '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>';
        foreach ($xfs as $z => $i) if ($i > 0) $xf .= '<xf numFmtId="' . $fmtId[$z] . '" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>';
        $files['xl/styles.xml'] = $xml . '<styleSheet xmlns="' . MIS_NS . '">' . ($nf !== '' ? '<numFmts count="' . substr_count($nf, '<numFmt ') . '">' . $nf . '</numFmts>' : '')
            . '<fonts count="1"><font><sz val="12"/><color theme="1"/><name val="Calibri"/><family val="2"/><scheme val="minor"/></font></fonts>'
            . '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
            . '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            . '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            . '<cellXfs count="' . count($xfs) . '">' . $xf . '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
            . '<dxfs count="0"/><tableStyles count="0" defaultTableStyle="TableStyleMedium9" defaultPivotStyle="PivotStyleMedium4"/></styleSheet>';
        $files['[Content_Types].xml'] = $xml . '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
            . '<Override PartName="/xl/workbook.xml" ContentType="' . $type . 'sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="' . $type . 'styles+xml"/>' . $over . '</Types>';
        $files['_rels/.rels'] = $xml . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="' . $rel . '/officeDocument" Target="xl/workbook.xml"/></Relationships>';
        $files['xl/workbook.xml'] = $xml . '<workbook xmlns="' . MIS_NS . '" xmlns:r="' . $rel . '"><sheets>' . $list . '</sheets>' . ($names !== '' ? '<definedNames>' . $names . '</definedNames>' : '') . '</workbook>';
        $files['xl/_rels/workbook.xml.rels'] = $xml . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' . $rels
            . '<Relationship Id="rId' . ($n + 1) . '" Type="' . $rel . '/styles" Target="styles.xml"/></Relationships>';
        return misZipWrite($files);
    }
    /** uniqueName: Excel's sheet name rules (no \ / ? * [ ] :, 31 characters, not twice) */
    private static function uniqueName(string $n, array &$used): string {
        $base = mb_substr(preg_replace('/[\\\\\/\?\*\[\]:]/', '', $n), 0, 31);
        if ($base === '') $base = 'Sheet';
        $nm = $base; $i = 2;
        while (isset($used[mb_strtolower($nm)])) { $sfx = ' (' . $i . ')'; $nm = mb_substr($base, 0, 31 - strlen($sfx)) . $sfx; $i++; }
        $used[mb_strtolower($nm)] = 1;
        return $nm;
    }
    /** a report's sheets -> [xlsx bytes, file name], or the web's message when there is nothing to download */
    public static function write(array $out, string $scope, string $who, callable $name) {
        $sheets = array_values(array_filter($out['sheets']));
        if (!array_filter($sheets, fn($s) => count($s['body']) > 0)) return 'Nothing to download for the current filters';
        $used = []; $wb = [];
        foreach ($sheets as $s) $wb[self::uniqueName($s['name'], $used)] = self::toWS($s, $scope, $who);
        return [self::book($wb), $name($out['label'], $out['tag'] ?? null, !empty($out['noFilter']))];
    }

    // the sheets (each takes the rows)
    private function shSummary(array $data): array {
        $vol = fn($d) => self::n(self::u($d, 'vol'));
        $tv = self::sum($data, $vol); $te = self::sum($data, fn($d) => self::n(self::u($d, 'ea')));
        $outlets = count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $data))); $days = count(self::uniq(array_map(fn($d) => self::u($d, 'date'), $data)));
        $rows = [['Period', $this->periodText()], ['Other filters', implode('  |  ', $this->otherFilters()) ?: 'None'], ['Total volume (L)', ['v' => $tv, 'z' => self::N]],
            ['Total volume (KL)', ['v' => $tv / 1000, 'z' => self::K]], ['Total quantity (EA)', ['v' => $te, 'z' => self::N]]];
        foreach (self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'item'), $data))) as $it) {
            $v = self::sum(array_values(array_filter($data, fn($d) => self::u($d, 'item') === $it)), $vol);
            $rows[] = [self::ilbl($it) . ' (L)', ['v' => $v, 'z' => self::N]];
            $rows[] = [self::ilbl($it) . ' share of total', ['v' => AppJs::truthy($tv) ? $v / $tv : 0, 'z' => self::P]];
        }
        $rows[] = ['Active outlets', ['v' => $outlets, 'z' => self::N]]; $rows[] = ['Billing days', ['v' => $days, 'z' => self::N]];
        $rows[] = ['Average volume per billing day (L)', ['v' => $days ? $tv / $days : 0, 'z' => self::N]];
        $ms = $this->F['m'];
        if (count($ms) === 1) {
            $pm = self::prevMonth($ms[0]); $pd = $this->filtered([$pm]);
            if ($pd) {
                $pv = self::sum($pd, $vol);
                $rows[] = ['Previous month (' . self::fmtMonth($pm) . ') volume (L)', ['v' => $pv, 'z' => self::N]];
                $rows[] = ['Change vs previous month', AppJs::truthy($pv) ? ['v' => ($tv - $pv) / $pv, 'z' => self::P] : 'n/a'];
            }
            $dim = self::daysIn($ms[0]); $rem = $dim - $days;
            if ($days > 0 && $rem > 0) { $rows[] = ['Projected month-end volume (L)', ['v' => AppJs::round($tv / $days * $dim), 'z' => self::N]]; $rows[] = ['Days remaining in month', ['v' => $rem, 'z' => self::N]]; }
        }
        if ($this->os) foreach ([['Orders pending approval', 'pending'], ['Orders in transit', 'transit'], ['Orders delivered', 'delivered']] as [$l, $k]) {
            $rows[] = [$l . ' (count)', ['v' => $this->os[$k]['c'], 'z' => self::N]]; $rows[] = [$l . ' (L)', ['v' => $this->os[$k]['vol'], 'z' => self::N]];
        }
        return ['name' => 'Summary', 'title' => 'Dashboard summary', 'head' => ['Metric', 'Value'], 'body' => $rows, 'scope' => $this->scopeLine()];
    }
    private static function byDesc(array $rows, int $i): array { usort($rows, fn($a, $b) => self::sg((float)$b[$i] - (float)$a[$i])); return $rows; }
    private function shState(array $data, ?string $title = null): array {
        $vol = fn($d) => self::n(self::u($d, 'vol')); $ea = fn($d) => self::n(self::u($d, 'ea'));
        $tv = self::sum($data, $vol);
        $rows = self::byDesc(array_map(function ($e) use ($vol, $ea, $tv) {
            $p = explode('|', $e[0]); $v = self::sum($e[1], $vol);
            return [$p[0], $p[1] ?? null, self::sum($e[1], $ea), $v, $v / 1000, AppJs::truthy($tv) ? $v / $tv : 0];
        }, self::by($data, fn($d) => self::s(self::u($d, 'zone')) . '|' . self::s(self::u($d, 'state')))), 3);
        return ['name' => 'Volume by State', 'title' => $title ?: 'Volume by state', 'head' => ['Zone', 'State', 'EA', 'Volume (L)', 'Volume (KL)', 'Share of total'], 'body' => $rows,
            'totals' => ['Total', '', self::sum($rows, fn($r) => $r[2]), $tv, $tv / 1000, AppJs::truthy($tv) ? 1 : 0], 'fmt' => [2 => self::N, 3 => self::N, 4 => self::K, 5 => self::P]];
    }
    private function shProduct(array $data, ?string $title = null): array {
        $vol = fn($d) => self::n(self::u($d, 'vol')); $ea = fn($d) => self::n(self::u($d, 'ea'));
        $tv = self::sum($data, $vol);
        $rows = self::byDesc(array_map(function ($e) use ($vol, $ea, $tv) {
            $v = self::sum($e[1], $vol);
            return [self::ilbl($e[0]), $e[0], self::sum($e[1], $ea), $v, $v / 1000, AppJs::truthy($tv) ? $v / $tv : 0];
        }, self::by($data, fn($d) => self::u($d, 'item'))), 3);
        return ['name' => 'Volume by Product', 'title' => $title ?: 'Volume by product', 'head' => ['Product', 'Product (full name)', 'EA', 'Volume (L)', 'Volume (KL)', 'Share of total'], 'body' => $rows,
            'totals' => ['Total', '', self::sum($rows, fn($r) => $r[2]), $tv, $tv / 1000, AppJs::truthy($tv) ? 1 : 0], 'fmt' => [2 => self::N, 3 => self::N, 4 => self::K, 5 => self::P]];
    }
    private function shRO(array $data, ?string $title = null, ?string $name = null): array {
        $vol = fn($d) => self::n(self::u($d, 'vol')); $ea = fn($d) => self::n(self::u($d, 'ea'));
        $tv = self::sum($data, $vol);
        $rows = self::byDesc(array_map(function ($e) use ($vol, $ea, $tv) {
            $p = explode('|', $e[0]); $v = self::sum($e[1], $vol);
            return [$p[0], $p[1] ?? null, $p[2] ?? null, count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $e[1]))), self::sum($e[1], $ea), $v, $v / 1000, AppJs::truthy($tv) ? $v / $tv : 0];
        }, self::by($data, fn($d) => self::s(self::u($d, 'zone')) . '|' . self::s(self::u($d, 'state')) . '|' . self::s(self::u($d, 'ro')))), 5);
        return ['name' => $name ?: 'Volume by Regional Office', 'title' => $title ?: 'Volume by Regional Office', 'head' => ['Zone', 'State', 'Regional Office', 'Active outlets', 'EA', 'Volume (L)', 'Volume (KL)', 'Share of total'],
            'body' => $rows, 'totals' => ['Total', '', '', count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $data))), self::sum($rows, fn($r) => $r[4]), $tv, $tv / 1000, AppJs::truthy($tv) ? 1 : 0],
            'fmt' => [3 => self::N, 4 => self::N, 5 => self::N, 6 => self::K, 7 => self::P]];
    }
    private function shDaily(array $data, bool $cum, ?string $title = null): array {
        $states = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'state'), $data))); $dates = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'date'), $data)));
        $m = new AppDashObj(); foreach ($data as $d) $m->add(self::s(self::u($d, 'date')) . '|' . self::s(self::u($d, 'state')), self::n(self::u($d, 'vol')));
        $run = []; foreach ($states as $s) $run[self::s($s)] = 0;
        $rows = array_map(function ($dt) use ($states, $m, $cum, &$run) {
            $vals = array_map(function ($s) use ($dt, $m, $cum, &$run) { $v = $m->get(self::s($dt) . '|' . self::s($s)); if (!AppJs::truthy($v)) $v = 0; if ($cum) { $run[self::s($s)] += $v; return $run[self::s($s)]; } return $v; }, $states);
            return array_merge([self::xd($dt)], $vals, [self::sum($vals, fn($x) => $x)]);
        }, $dates);
        $n = count($states);
        return ['name' => $cum ? 'Cumulative by State' : 'Daily by State', 'title' => $title ?: ($cum ? 'Cumulative daily sales (running total by state, litres)' : 'Daily sales by state (litres)'),
            'head' => array_merge(['Date'], array_map(fn($s) => self::s($s) . ' (L)', $states), ['Total (L)']), 'body' => $rows, 'fmt' => self::fmtAll(1, $n + 1, self::N)];
    }
    private function shDailyProduct(array $data, ?string $title = null): array {
        $items = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'item'), $data))); $dates = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'date'), $data)));
        $m = new AppDashObj(); foreach ($data as $d) $m->add(self::s(self::u($d, 'date')) . '|' . self::s(self::u($d, 'item')), self::n(self::u($d, 'vol')));
        $rows = array_map(function ($dt) use ($items, $m) {
            $vals = array_map(function ($it) use ($dt, $m) { $v = $m->get(self::s($dt) . '|' . self::s($it)); return AppJs::truthy($v) ? $v : 0; }, $items);
            return array_merge([self::xd($dt)], $vals, [self::sum($vals, fn($x) => $x)]);
        }, $dates);
        $tot = ['Total']; foreach ($items as $i => $it) $tot[] = self::sum($rows, fn($r) => $r[$i + 1]); $tot[] = self::sum($rows, fn($r) => $r[count($items) + 1]);
        return ['name' => 'Daily by Product', 'title' => $title ?: 'Daily sales by product (litres per billing day)', 'head' => array_merge(['Date'], array_map(fn($i) => self::ilbl($i) . ' (L)', $items), ['Total (L)']),
            'body' => $rows, 'totals' => $tot, 'fmt' => self::fmtAll(1, count($items) + 1, self::N)];
    }
    private function shTrend(array $data, ?string $title = null): array {
        $g = self::by($data, fn($d) => self::u($d, 'date'));
        usort($g, fn($a, $b) => (is_string($a[0]) && is_string($b[0]) && strcmp($a[0], $b[0]) < 0) ? -1 : 1);
        $rows = array_map(function ($e) {
            $v = self::sum($e[1], fn($d) => self::n(self::u($d, 'vol')));
            $day = '';
            if (preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', self::s($e[0]), $m) && checkdate((int)$m[2], (int)$m[3], (int)$m[1])) $day = self::DAY[(int)date('w', mktime(0, 0, 0, (int)$m[2], (int)$m[3], (int)$m[1]))];
            return [self::xd($e[0]), $day, count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $e[1]))), self::sum($e[1], fn($d) => self::n(self::u($d, 'ea'))), $v, $v / 1000];
        }, $g);
        $tv = self::sum($rows, fn($r) => $r[4]);
        return ['name' => 'Daily Sales', 'title' => $title ?: 'Daily sales per billing day', 'head' => ['Date', 'Day', 'Outlets billed', 'EA', 'Volume (L)', 'Volume (KL)'], 'body' => $rows,
            'totals' => ['Total', '', count(self::uniq(array_map(fn($d) => self::u($d, 'outlet'), $data))), self::sum($rows, fn($r) => $r[3]), $tv, $tv / 1000], 'fmt' => [2 => self::N, 3 => self::N, 4 => self::N, 5 => self::K]];
    }
    private function shHeat(array $data): array {
        $states = self::jsSort(self::uniq(array_map(fn($d) => self::u($d, 'state'), $data)));
        $months = self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => self::monthOf($d), $data)), fn($m) => $m !== '')));
        $m = new AppDashObj(); foreach ($data as $d) $m->add(self::s(self::u($d, 'state')) . '|' . self::monthOf($d), self::n(self::u($d, 'vol')));
        $rows = array_map(function ($s) use ($months, $m) {
            $vals = array_map(function ($mo) use ($s, $m) { $v = $m->get(self::s($s) . '|' . $mo); return AppJs::truthy($v) ? $v : 0; }, $months);
            return array_merge([$s], $vals, [self::sum($vals, fn($x) => $x)]);
        }, $states);
        $tot = ['Total']; foreach ($months as $i => $mo) $tot[] = self::sum($rows, fn($r) => $r[$i + 1]); $tot[] = self::sum($rows, fn($r) => $r[count($months) + 1]);
        return ['name' => 'State x Month', 'title' => 'State × month volume (litres)', 'scope' => 'All months side by side  |  ' . (implode('  |  ', $this->otherFilters()) ?: 'No other filters'),
            'head' => array_merge(['State'], array_map(fn($x) => self::mLab($x), $months), ['Total (L)']), 'body' => $rows, 'totals' => $tot, 'fmt' => self::fmtAll(1, count($months) + 1, self::N)];
    }
    private function shOutlets(array $data, ?string $title = null, ?string $name = null, ?string $note = null): array {
        $vol = fn($d) => self::n(self::u($d, 'vol'));
        $tv = self::sum($data, $vol);
        $rows = self::byDesc(array_map(function ($e) use ($vol, $tv) {
            $a = $e[1]; $m = $a[count($a) - 1];
            $dates = self::jsSort(array_map(fn($d) => self::u($d, 'date'), $a)); $v = self::sum($a, $vol);
            $t = fn($k) => AppJs::or(self::u($m, $k), '');
            return [$e[0], $t('roCode'), $t('district'), $t('state'), $t('ro'), $t('salesArea'), $t('zone'), count(self::uniq($dates)), self::sum($a, fn($d) => self::n(self::u($d, 'ea'))), $v, $v / 1000,
                AppJs::truthy($tv) ? $v / $tv : 0, self::xd($dates[0]), self::xd($dates[count($dates) - 1])];
        }, self::by($data, fn($d) => self::u($d, 'outlet'))), 9);
        foreach ($rows as $i => $r) $rows[$i] = array_merge([$i + 1], $r);
        return ['name' => $name ?: 'Outlets', 'title' => $title ?: 'Outlets ranked by volume', 'note' => $note,
            'head' => ['Rank', 'Outlet', 'RO / SAP code', 'District', 'State', 'Regional Office', 'Sales Area', 'Zone', 'Active days', 'EA', 'Volume (L)', 'Volume (KL)', 'Share of total', 'First billed', 'Last billed'], 'body' => $rows,
            'totals' => ['', 'Total (' . count($rows) . ' outlets)', '', '', '', '', '', '', '', self::sum($rows, fn($r) => $r[9]), $tv, $tv / 1000, AppJs::truthy($tv) ? 1 : 0, '', ''],
            'fmt' => [8 => self::N, 9 => self::N, 10 => self::N, 11 => self::K, 12 => self::P]];
    }
    private function shData(array $data, ?string $title = null): array {
        $cols = $this->visCols();
        $sorted = $data; usort($sorted, fn($a, $b) => self::lc(self::s(self::u($a, 'date')), self::s(self::u($b, 'date'))));
        $numK = ['ea', 'vol', 'invoiceAmount'];
        $rows = array_map(fn($d) => array_map(function ($c) use ($d, $numK) {
            $v = self::u($d, $c[0]);
            if ($c[0] === 'date') return self::xd($v);
            if ($v === null || $v === '---') return '';
            return in_array($c[0], $numK, true) ? self::num($v) : $v;
        }, $cols), $sorted);
        $f = []; $vi = -1; $ei = -1;
        foreach ($cols as $i => $c) { if (in_array($c[0], $numK, true)) $f[$i] = self::N; if ($c[0] === 'vol') $vi = $i; if ($c[0] === 'ea') $ei = $i; }
        $plus = fn($x) => is_string($x) ? AppJs::number($x) : (is_bool($x) ? (float)$x : (self::isObj($x) ? NAN : (float)$x));
        $tot = null;
        if ($vi >= 0 || $ei >= 0) $tot = array_map(fn($c, $i) => $i === 0 ? 'Total' : ($i === $vi ? self::sum($rows, fn($r) => $plus($r[$vi])) : ($i === $ei ? self::sum($rows, fn($r) => $plus($r[$ei])) : '')), $cols, array_keys($cols));
        return ['name' => 'Data', 'title' => $title ?: 'Transaction data (as filtered)', 'head' => array_map(fn($c) => $c[1], $cols), 'body' => $rows, 'totals' => $tot, 'fmt' => $f];
    }
    private function shTargets(): array {
        $sm = $this->F['m'];
        $rows = [];
        foreach ($this->targets() as $t) {
            if ($sm && !in_array((string)$t['month'], $sm, true)) continue;
            $a = 0;
            foreach ($this->D as $d) {
                if (self::monthOf($d) !== (string)$t['month']) continue;
                $v = (string)$t['scope_value'];
                $hit = match ((string)$t['scope_type']) { 'zone' => self::u($d, 'zone') === $v, 'state' => self::u($d, 'state') === $v, 'ro' => self::u($d, 'ro') === $v, default => false };
                if ($hit) { $x = self::n(self::u($d, 'vol')); $a = $a + (AppJs::truthy($x) ? $x : 0); }
            }
            $tg = AppJs::num($t['target_vol']); if (!AppJs::truthy($tg)) $tg = 0;
            $tg = AppJs::json((float)$tg);
            $pc = AppJs::truthy($tg) ? $a / $tg : 0;
            $rows[] = [self::fmtMonth($t['month']), ['zone' => 'Zone', 'state' => 'State', 'ro' => 'Regional Office'][(string)$t['scope_type']] ?? (string)$t['scope_type'], (string)$t['scope_value'], $tg, $a, $pc, $tg - $a,
                $pc >= 1 ? 'Target achieved' : ($pc >= .9 ? 'On track' : ($pc >= .6 ? 'Needs attention' : 'Behind'))];
        }
        return ['name' => 'Target Progress', 'title' => 'Target progress (actual vs target, litres)', 'scope' => 'Period: ' . $this->periodText() . '  |  Actuals count every product, whatever the product / search filter',
            'head' => ['Month', 'Scope type', 'Scope', 'Target (L)', 'Actual (L)', 'Achievement', 'Balance to target (L)', 'Status'], 'body' => $rows, 'fmt' => [3 => self::N, 4 => self::N, 5 => self::P, 6 => self::N]];
    }
    private function shMoM(): array {
        $src = $this->filtered([]);
        $months = self::jsSort(array_values(array_filter(self::uniq(array_map(fn($d) => self::monthOf($d), $src)), fn($m) => $m !== '')));
        if (count($months) < 2) return ['name' => 'Month-over-Month', 'title' => 'Month-over-month change by state', 'head' => ['State'], 'body' => []];
        $cur = $months[count($months) - 1]; $prev = $months[count($months) - 2];
        $cv = new AppDashObj(); $pv = new AppDashObj();
        foreach ($src as $d) { $m = self::monthOf($d); if ($m === $cur) $cv->add(self::u($d, 'state'), self::n(self::u($d, 'vol'))); elseif ($m === $prev) $pv->add(self::u($d, 'state'), self::n(self::u($d, 'vol'))); }
        $rows = array_map(function ($s) use ($cv, $pv, $prev, $cur) {
            $c = $cv->get($s); if (!AppJs::truthy($c)) $c = 0; $p = $pv->get($s); if (!AppJs::truthy($p)) $p = 0;
            return [$s, self::fmtMonth($prev), self::fmtMonth($cur), $p, $c, $c - $p, AppJs::truthy($p) ? ($c - $p) / $p : 'n/a'];
        }, self::uniq(array_merge($cv->keys(), $pv->keys())));
        usort($rows, fn($a, $b) => self::sg((is_string($a[6]) ? 9 : $a[6]) - (is_string($b[6]) ? 9 : $b[6])));
        return ['name' => 'Month-over-Month', 'title' => 'Month-over-month change by state (latest two months, litres)',
            'scope' => 'Compares ' . self::fmtMonth($prev) . ' with ' . self::fmtMonth($cur) . '  |  ' . (implode('  |  ', $this->otherFilters()) ?: 'No other filters'),
            'head' => ['State', 'Previous month', 'Latest month', 'Previous (L)', 'Latest (L)', 'Change (L)', 'Change %'], 'body' => $rows, 'fmt' => [3 => self::N, 4 => self::N, 5 => self::N, 6 => self::P]];
    }
    private function shProjection(array $data): array {
        $ms = $this->F['m']; $tv = self::sum($data, fn($d) => self::n(self::u($d, 'vol'))); $days = count(self::uniq(array_map(fn($d) => self::u($d, 'date'), $data)));
        if (count($ms) !== 1 || !$days) return ['name' => 'Projection', 'title' => 'Projected month-end volume', 'head' => ['Metric', 'Value'], 'body' => [['Note', 'Select exactly one month in the Month filter to see a projection.']], 'scope' => $this->scopeLine()];
        $dim = self::daysIn($ms[0]); $rem = max(0, $dim - $days); $rate = $tv / $days;
        return ['name' => 'Projection', 'title' => 'Projected month-end volume', 'scope' => $this->scopeLine(), 'head' => ['Metric', 'Value'], 'body' => [
            ['Month', self::fmtMonth($ms[0])], ['Billing days so far', ['v' => $days, 'z' => self::N]], ['Volume so far (L)', ['v' => $tv, 'z' => self::N]], ['Average per billing day (L)', ['v' => AppJs::round($rate), 'z' => self::N]],
            ['Days in month', ['v' => $dim, 'z' => self::N]], ['Days remaining', ['v' => $rem, 'z' => self::N]], ['Projected month-end volume (L)', ['v' => AppJs::round($rate * $dim), 'z' => self::N]],
            ['Projected month-end volume (KL)', ['v' => $rate * $dim / 1000, 'z' => self::K]]],
            'note' => 'Projection = average volume per billing day so far × days in the month (the same formula as the dashboard card).'];
    }
    private function shOrders(string $stage, string $title): array {
        $list = array_values(array_filter($this->D, fn($d) => self::u($d, 'src') === 'orders' && self::u($d, 'orderStatus') === $stage));
        usort($list, fn($a, $b) => self::lc(self::s(self::u($a, 'date')), self::s(self::u($b, 'date'))));
        $o = fn($d, $k) => AppJs::or(self::u($d, $k), '');
        $rows = array_map(fn($d) => [self::xd(self::u($d, 'date')), self::u($d, 'outlet'), $o($d, 'roCode'), $o($d, 'district'), $o($d, 'state'), $o($d, 'ro'), $o($d, 'zone'), self::ilbl(self::u($d, 'item')),
            self::u($d, 'ea'), self::u($d, 'vol'), $o($d, 'invoiceNo'), AppJs::truthy(self::u($d, 'invoiceAmount')) ? self::num(self::u($d, 'invoiceAmount')) : '', $o($d, 'orderStatus'), $o($d, 'paymentStatus')], $list);
        return ['name' => $stage, 'title' => $title, 'scope' => 'All portal orders in this stage, whatever the filters (same as the dashboard card)  |  one row per product line',
            'head' => ['Order date', 'Outlet', 'SAP code', 'District', 'State', 'Regional Office', 'Zone', 'Product', 'EA', 'Volume (L)', 'Invoice / voucher no.', 'Invoice amount (₹, incl. GST)', 'Order status', 'Payment status'], 'body' => $rows,
            'totals' => ['Total', '', '', '', '', '', '', '', self::sum($rows, fn($r) => $r[8]), self::sum($rows, fn($r) => $r[9]), '', '', '', ''], 'fmt' => [8 => self::N, 9 => self::N, 11 => self::N]];
    }
    /** shPending (orders.php's list of orders waiting for approval) */
    public static function shPending(array $list): array {
        $rows = array_map(fn($o) => [AppJs::or($o['ref'] ?? null, ''), self::xd($o['order_date'] ?? null), mb_substr(AppJs::str(AppJs::or($o['submitted_at'] ?? null, '')), 0, 16), AppJs::or($o['zone'] ?? null, ''), AppJs::or($o['state'] ?? null, ''),
            AppJs::or($o['ro'] ?? null, ''), AppJs::or($o['district'] ?? null, ''), AppJs::or($o['outlet'] ?? null, ''), AppJs::or($o['sap_code'] ?? null, ''),
            implode('; ', array_map(fn($i) => self::ilbl($i['item'] ?? null) . ' × ' . self::s($i['ea'] ?? null), is_array($o['items'] ?? null) ? $o['items'] : [])),
            AppJs::or($o['total_ea'] ?? null, 0), AppJs::or($o['total_vol'] ?? null, 0), AppJs::or($o['created_by_name'] ?? null, $o['created_by'] ?? null, ''),
            ($o['doc_type'] ?? '') === 'invoice' ? 'Super admin' : 'HPCL sales officer'], $list);
        return ['name' => 'Pending approval', 'title' => 'Orders pending approval', 'scope' => 'Orders waiting for approval that your account can see  |  one row per order',
            'head' => ['Order ref', 'Order date', 'Submitted at', 'Zone', 'State', 'Regional Office', 'District', 'Outlet', 'SAP code', 'Products (EA)', 'EA', 'Volume (L)', 'Raised by', 'Waiting for approval of'], 'body' => $rows,
            'totals' => ['Total', '', '', '', '', '', '', '', '', '', self::sum($rows, fn($r) => $r[10]), self::sum($rows, fn($r) => $r[11]), '', ''], 'fmt' => [10 => self::N, 11 => self::N]];
    }
    /** the pending report as the web downloads it (its sheet is all orders waiting for approval: no filters) */
    public static function pendingXlsx(array $orders, array $me) {
        $who = AppJs::truthy($me['label'] ?? '') ? (string)$me['label'] : (string)($me['username'] ?? '');
        return self::write(['label' => 'Orders-Pending-Approval', 'tag' => 'All-Orders', 'noFilter' => true, 'sheets' => [self::shPending($orders)]], '', $who,
            fn($l, $t, $nf) => self::BRAND . '_' . self::slug($l) . '_' . $t . '_' . date('Y-m-d') . '.xlsx');
    }

    /** dlReport(key, arg): [bytes, file name] or the message the web shows */
    public function report(string $key, string $arg) {
        $d = fn() => $this->filtered();
        $R = match ($key) {
            'mtd' => (fn($x) => ['label' => 'MTD-Volume', 'sheets' => [$this->shSummary($x), $this->shState($x), $this->shTrend($x, 'Volume by billing day'), $this->shProduct($x)]])($d()),
            'item' => (function () use ($d, $arg) {
                $it = $arg === '' ? null : $arg;
                $x = array_values(array_filter($d(), fn($r) => self::u($r, 'item') === $it)); $l = self::ilbl($it);
                return ['label' => $l . ' Volume', 'sheets' => [$this->shRO($x, $l . ' – volume by Regional Office', 'By Regional Office'), $this->shOutlets($x, $l . ' – volume by outlet', 'By Outlet')]];
            })(),
            'outlets' => ['label' => 'Active-Outlets', 'sheets' => [$this->shOutlets($d(), 'Active outlets (every outlet with sales in the selection)', 'Active Outlets')]],
            'proj' => (fn($x) => ['label' => 'Projected-EOM', 'sheets' => [$this->shProjection($x), $this->shTrend($x, 'Volume so far, by billing day')]])($d()),
            'transit' => ['label' => 'Orders-In-Transit', 'tag' => 'All-Orders', 'noFilter' => true, 'sheets' => [$this->shOrders('In transit', 'Orders in transit')]],
            'delivered' => ['label' => 'Orders-Delivered', 'tag' => 'All-Orders', 'noFilter' => true, 'sheets' => [$this->shOrders('Delivered', 'Orders delivered (Proof of Delivery uploaded)')]],
            'targets' => ['label' => 'Target-Progress', 'sheets' => [$this->shTargets()]],
            'mom' => ['label' => 'Month-over-Month-Changes', 'tag' => 'Latest-2-Months', 'sheets' => [$this->shMoM()]],
            'daily' => (fn($x) => ['label' => 'Cumulative-Daily-Sales', 'sheets' => [$this->shDaily($x, true), $this->shDaily($x, false)]])($d()),
            'state' => ['label' => 'Volume-by-State', 'sheets' => [$this->shState($d())]],
            'product' => ['label' => 'Volume-by-Product', 'sheets' => [$this->shProduct($d())]],
            'productDaily' => ['label' => 'Daily-Sales-by-Product', 'sheets' => [$this->shDailyProduct($d())]],
            'ro' => ['label' => 'Volume-by-Regional-Office', 'sheets' => [$this->shRO($d())]],
            'trend' => ['label' => 'Daily-Sales-per-Day', 'sheets' => [$this->shTrend($d())]],
            'heatmap' => ['label' => 'State-Month-Heatmap', 'tag' => 'All-Months', 'sheets' => [$this->shHeat($this->filtered([]))]],
            'top' => ['label' => 'Top-Outlets', 'sheets' => [$this->shOutlets($d(), 'Outlets ranked by volume', 'Outlet Ranking', 'The dashboard table shows the top 25; this file lists every outlet.')]],
            'data' => ['label' => 'Filtered-Data', 'sheets' => [$this->shData($d())]],
            'full' => (function () use ($d) {
                $x = $d(); $t = $this->shTargets(); $mm = $this->shMoM();
                return ['label' => 'Dashboard-Report', 'sheets' => [$this->shSummary($x), $t['body'] ? $t : null, $mm['body'] ? $mm : null, $this->shState($x), $this->shProduct($x), $this->shRO($x), $this->shTrend($x),
                    $this->shDaily($x, false), $this->shDailyProduct($x), $this->shHeat($this->filtered([])), $this->shOutlets($x, 'Outlets ranked by volume', 'Outlet Ranking'), $this->shData($x)]];
            })(),
            default => null,
        };
        if ($R === null) return 'Unknown report.';
        return self::write($R, $this->scopeLine(), $this->who(), fn($l, $t, $nf) => $this->fileName($l, $t, $nf));
    }
}

/** orders.php dash_pending_xlsx: the dashboard's "Orders pending approval" Excel. The web reads orders.php list&status=pending (the orders this account
 *  can see, newest first) and makes its sheet; this reads the same list the same way (ordList) and makes the same file. */
function appDashPendingXlsx(PDO $pdo, array $me): void {
    [$scope, $sp] = ordScope($me);
    $st = $pdo->prepare("SELECT " . ordSelect() . " FROM `" . ORD_T . "` o WHERE " . $scope . " AND o.status = ? ORDER BY o.submitted_at DESC, o.id DESC LIMIT " . ($me['kind'] === 'admin' ? 3000 : 500));
    $st->execute(array_merge($sp, ['pending']));
    $rows = $st->fetchAll();
    $itemMap = ordItemsFor($pdo, array_map(fn($r) => (int)$r['id'], $rows));
    $out = array_map(fn($r) => ordFormat($r, $itemMap[(int)$r['id']] ?? []), $rows);
    if (ordHpclInvHidden($pdo, $me)) foreach ($out as &$oo) ordHideInv($oo);
    unset($oo);
    $r = AppDash::pendingXlsx($out, $_SESSION['hpcl_user'] ?? []);
    if (is_string($r)) ordFail(422, $r);
    AppDash::xlsxOut($r[0], $r[1]);
    exit;
}
