<?php
/**
 * Mobile app: the Users & Zones, Regional Officers and Outlet Profiles pages, worked out on the server the way orders.js works them out in the browser,
 * so the app shows the same lists, filters, warnings and forms and sends the same requests. The accounts themselves are still made, changed and removed
 * by the web's own actions (add_user, update_user_access, add_regional_officer, ... outlet_add ...): the rules of who may manage whom stay in auth.php.
 *
 *   users_view           Users & Zones (zone cards, Zone Officers with their Regional Officers, filters, Super Admins) / Regional Officers (a Zone Officer's team)
 *   user_form            what an add / edit form offers: zones and regions, states, Zone Officers, regions and sales areas, page access
 *   officer_read         an officer list (Excel / CSV) read as impFile reads it in the browser
 *   officer_import       import_officers + the table and texts the web shows for its answer
 *   officer_logins_xlsx  the "Officer logins.xlsx" the web makes after an import
 *   outlet_view          outlet_list + what drawOutlets shows (titles, regions, "goes under", password lines, filters, pager)
 *   outlet_hint          outlet_lookup + the hint under the SAP number box
 *   outlet_read          an outlet sheet read as outFile reads it in the browser
 *   outlet_logins_xlsx   the "Outlet logins.xlsx" login sheet
 *
 * Loaded by auth.php only (it uses auth.php's functions: actor, listUsersOf, outletActor, importOfficers ...). KEEP IN STEP WITH orders.js.
 * tools/admin_compare/users_compare.py checks the answers against the web page itself.
 */

require_once __DIR__ . '/app-js.php';
require_once __DIR__ . '/app-report.php';   // AppRoReport::roName (orders.js roName), AppRoReport::book (an Excel file like SheetJS writes)
require_once __DIR__ . '/app-sheet.php';

final class AppUsers {
    private const ORG_LBL = ['rohan' => 'Rohan Energy', 'hpcl' => 'HPCL'];
    private const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    public const PAGE_LABEL = ['dashboard' => 'Dashboard', 'rawdata' => 'Raw Data', 'mis' => 'MIS', 'entry' => 'Data Entry', 'admin' => 'Admin', 'neworder' => 'New Order', 'myorders' => 'My Orders',
        'approvals' => 'Pending Approvals', 'allorders' => 'All Orders', 'returns' => 'Returns', 'inventory' => 'Inventory', 'foc' => 'FOC', 'sap' => 'SAP Numbers', 'roreport' => 'RO Report',
        'perms' => 'Permissions', 'zones' => 'Users & Zones', 'team' => 'Regional Officers', 'outlets' => 'Outlet Profiles'];
    private const IMP_LEVEL = ['zone' => 'Zone Officer', 'regional' => 'Regional Officer', 'skip' => 'Skip this sheet'];
    private const RO_ALIAS = ['bhatinda' => 'bathinda', 'bhubaneswar' => 'bhubaneshwar', 'hisar' => 'hissar', 'kozhikode' => 'kozhicode', 'nashik' => 'nasik', 'secunderabad' => 'secundrabad',
        'visakhapatnam' => 'visakh', 'mahbubnagar' => 'mahaboobnagar', 'mahabubnagar' => 'mahaboobnagar'];
    private const ZONE_ALIAS = ['bhopal' => 'Bhopal Zone', 'bhubaneswar' => 'Bhubaneswar Zone', 'ez' => 'East Zone', 'east' => 'East Zone', 'cochin' => 'Cochin Zone', 'guwahati' => 'Guwahati Zone',
        'patna' => 'Patna Zone', 'ncz' => 'North Central Retail', 'northcentralretail' => 'North Central Retail', 'northcentral' => 'North Central Retail',
        'chandigarh' => 'Chandigarh Zone', 'nwfzjaipur' => 'Jaipur Zone', 'nwfz' => 'Jaipur Zone', 'jaipur' => 'Jaipur Zone', 'nwz' => 'North West Retail Zone', 'northwestretail' => 'North West Retail Zone',
        'northwest' => 'North West Retail Zone', 'nz' => 'North Zone', 'north' => 'North Zone',
        'scz' => 'South Central Retail', 'southcentralretail' => 'South Central Retail', 'southcentral' => 'South Central Retail', 'bengaluru' => 'Bengaluru Zone', 'bangalore' => 'Bengaluru Zone',
        'sz' => 'South Zone', 'south' => 'South Zone', 'wz' => 'West Zone', 'west' => 'West Zone', 'noidaupw' => 'Noida (UP-West) Zone', 'noidaupwest' => 'Noida (UP-West) Zone', 'noida' => 'Noida (UP-West) Zone'];
    private const OUT_PER = 50;
    /** JavaScript's "." (anything but a line end) */
    private const DOT = '[^\n\r\x{2028}\x{2029}]';
    /** a JavaScript \b next to a letter: no ASCII word character there */
    private const NW_B = '(?<![A-Za-z0-9_])';
    private const NW_A = '(?![A-Za-z0-9_])';

    public static function handle(string $action, array $body, array $users): void {
        switch ($action) {
            case 'users_view': self::out(self::view($users, (string)($_GET['page'] ?? 'zones'), (string)($_GET['org'] ?? ''), (string)($_GET['zone'] ?? ''), (string)($_GET['q'] ?? ''))); return;
            case 'user_form': self::out(self::form($users, (string)($_GET['form'] ?? ''), (string)($_GET['username'] ?? ''), (string)($_GET['parent'] ?? ''))); return;
            case 'officer_read':
                self::csrf($body); actor($users, 'super');
                self::out(self::officerRead(self::upload()));
                return;
            case 'officer_import':
                self::csrf($body);
                [$an, $ad] = actor($users, 'super');
                self::out(self::officerImport($users, $an, $ad, $body));
                return;
            case 'officer_logins_xlsx':
                self::csrf($body); actor($users, 'super');
                self::officerLogins($body);
                return;
            case 'outlet_view': self::out(self::outletView(outletActor($users, $body), $body)); return;
            case 'outlet_hint': self::out(self::outletHint(outletActor($users, $body), $body)); return;
            case 'outlet_read':
                outletActor($users, ['csrf' => (string)($_POST['csrf'] ?? ($body['csrf'] ?? ''))]);
                self::out(self::outletRead(self::upload()));
                return;
            case 'outlet_logins_xlsx': self::outletLogins(outletActor($users, $body), $body); return;
        }
        denyJson(400, 'Unknown action.');
    }

    private static function out(array $j): void { echo json_encode(['ok' => true] + $j, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE); }
    private static function csrf(array $body): void {
        $sent = (string)($body['csrf'] ?? ($_POST['csrf'] ?? ''));
        if (empty($_SESSION['csrf_token']) || !hash_equals((string)$_SESSION['csrf_token'], $sent)) denyJson(403, 'Invalid security token. Please refresh the page and try again.');
    }
    /** the uploaded file's bytes (multipart "file") */
    private static function upload(): string {
        $f = $_FILES['file'] ?? null;
        if (!$f || !is_array($f) || ($f['error'] ?? 1) !== UPLOAD_ERR_OK || !is_uploaded_file($f['tmp_name'])) denyJson(422, 'Choose the Excel file to upload.');
        if (($f['size'] ?? 0) > 25 * 1024 * 1024) denyJson(422, 'This file is larger than 25 MB.');
        return (string)file_get_contents($f['tmp_name']);
    }
    private static function xlsxOut(string $bytes, string $name): void {
        header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        header('Content-Disposition: attachment; filename="' . str_replace('"', '', $name) . '"');
        header('Content-Length: ' . strlen($bytes));
        header('Cache-Control: private, no-store');
        echo $bytes;
    }

    /* ── JavaScript helpers ── */
    private static ?Collator $coll = null;
    /** a.localeCompare(b) (ICU, like the browser) */
    private static function cmp(string $a, string $b): int {
        if (class_exists('Collator')) { self::$coll ??= new Collator('en'); return (int)self::$coll->compare($a, $b); }
        return strcasecmp($a, $b);   // (no intl extension: close, not the same for accents)
    }
    private static function lower($v): string { return mb_strtolower(AppJs::str($v), 'UTF-8'); }
    /** String(v || '').toLowerCase().includes(q) */
    private static function has(array $vals, string $q): bool {
        foreach ($vals as $v) if ($q === '' || str_contains(self::lower(AppJs::truthy($v) ? $v : ''), $q)) return true;
        return false;
    }
    /** Object.entries order: integer-like keys first (ascending), then the rest as inserted */
    private static function jsOrder(array $o): array {
        $ints = []; $rest = [];
        foreach ($o as $k => $v) {
            $s = (string)$k;
            if (preg_match('/^(0|[1-9]\d*)$/', $s) && (float)$s < 4294967295) $ints[$s] = $v; else $rest[$s] = $v;
        }
        uksort($ints, fn($a, $b) => (float)$a <=> (float)$b);
        $out = [];
        foreach ($ints as $k => $v) $out[] = [(string)$k, $v];
        foreach ($rest as $k => $v) $out[] = [(string)$k, $v];
        return $out;
    }
    private static function roName($r): string { return AppRoReport::roName($r); }
    private static function plural(int $n, string $one, string $many = ''): string { return $n . ' ' . ($n === 1 ? $one : ($many !== '' ? $many : $one . 's')); }

    /* ── the user list of the page (list_users) and orders.js's helpers on it ── */
    /** [me, my data, super?, list_users' answer, orderUsers()] */
    private static function load(array $users, string $who): array {
        [$name, $data, $super] = actor($users, $who);
        $list = listUsersOf($users, $name, $data, $super);
        $ou = [];
        foreach (self::jsOrder($list) as [$k, $u]) {
            if (!AppJs::truthy($u['org'] ?? null) || ($u['role'] ?? '') !== 'zone') continue;
            $ou[] = ['username' => $k, 'label' => (string)($u['label'] ?? ''), 'org' => (string)$u['org'], 'level' => ($u['level'] ?? '') === 'regional' ? 'regional' : 'zone',
                'hiddenPages' => array_values((array)($u['hidden_pages'] ?? [])), 'createdBy' => (string)AppJs::or($u['created_by'] ?? '', ''), 'salesAreas' => array_values((array)($u['sales_areas'] ?? [])),
                'zone' => (string)AppJs::or($u['filter']['zone'] ?? '', ''), 'sheetZone' => (string)AppJs::or($u['sheet_zone'] ?? '', ''), 'sheetZones' => array_values((array)($u['sheet_zones'] ?? [])),
                'zones' => array_values((array)($u['zones'] ?? [])), 'ros' => array_values((array)($u['ros'] ?? [])), 'email' => (string)AppJs::or($u['email'] ?? '', ''), 'mobile' => (string)AppJs::or($u['mobile'] ?? '', ''),
                'canSee' => !empty($u['can_see_pw']), 'password' => (string)AppJs::or($u['password'] ?? '', ''), 'passBy' => (string)AppJs::or($u['pass_by'] ?? '', ''), 'passAt' => (string)AppJs::or($u['pass_at'] ?? '', '')];
        }
        return [$name, $data, $super, $list, $ou];
    }
    private static function sheetZoneOf(array $u): string {
        $sz = ORD_SHEET_ZONES;
        if ($u['sheetZone'] !== '' && isset($sz[$u['sheetZone']])) return $u['sheetZone'];
        foreach ($sz as $n => $v) {
            if (!$u['ros']) break;
            $all = true;
            foreach ($u['ros'] as $r) if (!in_array($r, $v['ros'], true)) { $all = false; break; }
            if ($all) return (string)$n;
        }
        return '';
    }
    private static function sheetZonesOf(array $u): array { return $u['sheetZones'] ?: array_values(array_filter([self::sheetZoneOf($u)], fn($x) => $x !== '')); }
    private static function zonesOf(array $u): array { return $u['zones'] ?: ($u['zone'] !== '' ? [$u['zone']] : []); }
    private static function zoneLine(array $u): string { $s = self::sheetZonesOf($u); return $s ? implode(' + ', $s) : implode(' + ', self::zonesOf($u)); }
    private static function regLine(array $u): string {
        $r = $u['ros'];
        if (!$r) return 'Whole zone';
        return count($r) <= 3 ? implode(', ', array_map([self::class, 'roName'], $r)) : count($r) . ' regions';
    }
    private static function allRosOf(array $names): array {
        $out = [];
        foreach ($names as $n) foreach ((ORD_SHEET_ZONES[$n]['ros'] ?? []) as $r) $out[] = $r;
        return $out;
    }
    private static function zoRegions(array $z): array { return $z['ros'] ?: self::allRosOf(self::sheetZonesOf($z)); }
    private static function orgShort(string $o): string { return $o === 'rohan' ? 'Rohan' : 'HPCL'; }
    private static function hpclFirst(array $a, array $b): int { return ($a['org'] === $b['org'] ? 0 : ($a['org'] === 'hpcl' ? -1 : 1)) ?: self::cmp($a['label'], $b['label']); }
    private static function pwWhen(string $t): string {
        if (!preg_match('/^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})/', $t, $m)) return '';
        return (int)$m[3] . ' ' . (self::MON[(int)$m[2] - 1] ?? 'undefined') . ', ' . $m[4] . ':' . $m[5];
    }
    /** pwCell: the readable password and who set it last (null = this user may not see it) */
    private static function pw(array $u, string $me, array $list): ?array {
        if (!$u['canSee']) return null;
        if ($u['password'] === '') return ['value' => '', 'recorded' => false, 'who' => 'Not recorded', 'own' => false, 'when' => '', 'hint' => 'Reset it to set one'];
        $own = $u['passBy'] === $u['username'];
        $by = $u['passBy'];
        $lbl = isset($list[$by]) ? (string)($list[$by]['label'] ?? '') : '';
        $who = $own ? 'Changed by the user' : 'Set by ' . ($by === $me ? 'you' : ($lbl !== '' ? $lbl : ($by === 'superadmin' ? 'Super Admin' : $by)));
        return ['value' => $u['password'], 'recorded' => true, 'who' => $who, 'own' => $own, 'when' => self::pwWhen($u['passAt']), 'hint' => ''];
    }
    /** one person of a list, with what each line of the web's tables shows */
    private static function row(array $u, string $me, array $list): array {
        $ro = $u['ros'][0] ?? '';
        $sa = $u['salesAreas'];
        return ['username' => $u['username'], 'label' => $u['label'], 'org' => $u['org'], 'org_short' => self::orgShort($u['org']), 'level' => $u['level'],
            'email' => $u['email'], 'mobile' => $u['mobile'], 'region' => (string)$ro, 'region_name' => self::roName((string)$ro), 'sales_areas' => $sa,
            'sales_areas_text' => $sa ? implode(', ', array_slice($sa, 0, 3)) . (count($sa) > 3 ? ' + ' . (count($sa) - 3) . ' more' : '') : '',
            'sales_areas_count' => $sa ? self::plural(count($sa), 'sales area') : '',
            'zone_line' => self::zoneLine($u) ?: $u['zone'], 'reg_line' => self::regLine($u), 'created_by' => $u['createdBy'], 'password' => self::pw($u, $me, $list)];
    }

    /* ── users_view ── */
    private static function view(array $users, string $page, string $fOrg, string $fZone, string $fq): array {
        if ($page === 'team') {
            [$me, $data, $super, $list, $ou] = self::load($users, 'any');
            $regs = array_values(array_filter($ou, fn($u) => $u['level'] === 'regional'));
            usort($regs, fn($a, $b) => self::cmp($a['label'], $b['label']));
            $zones = array_values(array_filter(array_map('strval', (array)($data['zones'] ?? [])), fn($z) => isset(ORD_ZONES[$z])));
            $zone = (string)($data['filter']['zone'] ?? '');
            if (!$zones && $zone !== '' && isset(ORD_ZONES[$zone])) $zones = [$zone];
            $org = $super ? 'admin' : (string)($data['org'] ?? '');
            return ['page' => 'team', 'me' => ['username' => $me, 'super' => $super],
                'intro' => 'A Regional Officer works for ' . (self::ORG_LBL[$org] ?? 'undefined') . ' in ' . (implode(' + ', $zones) ?: $zone) . ' and handles one region and the sales areas (SA) you tick in it — they see and act on orders of those sales areas only. Share the username and password with them yourself. They can change their own password later; you will see the new one here and can replace it at any time.',
                'title' => 'My Regional Officers (' . count($regs) . ')', 'empty' => 'No Regional Officers yet. Add the first one above.',
                'regionals' => array_map(fn($u) => self::row($u, $me, $list), $regs)];
        }
        [$me, $data, $super, $list, $ou] = self::load($users, 'super');
        $hsuper = isHpclSuper($data);
        $zos = array_values(array_filter($ou, fn($u) => $u['level'] === 'zone'));
        $ros = array_values(array_filter($ou, fn($u) => $u['level'] === 'regional'));
        // the zone cards (drawZones)
        $cards = [];
        foreach (array_keys(ORD_ZONES) as $z) {
            $us = array_values(array_filter($zos, fn($u) => in_array($z, self::zonesOf($u), true)));
            usort($us, [self::class, 'hpclFirst']);
            $nR = count(array_filter($ros, fn($u) => in_array($z, self::zonesOf($u), true)));
            $hasH = false; $hasR = false;
            foreach ($ou as $u) if (in_array($z, self::zonesOf($u), true)) { if ($u['org'] === 'hpcl') $hasH = true; if ($u['org'] === 'rohan') $hasR = true; }
            $warn = [];
            if (!$hasH) $warn[] = '⚠ No HPCL officer mapped — orders from this zone cannot be submitted';
            if (!$hasR && !$hsuper) $warn[] = 'No Rohan Energy officer mapped';
            $cards[] = ['zone' => $z, 'count' => self::plural(count($us), 'Zone Officer') . ($nR ? ' · ' . $nR . ' Regional' : ''),
                'officers' => array_map(fn($u) => ['label' => $u['label'], 'org' => $u['org'], 'org_short' => self::orgShort($u['org']), 'zone_line' => self::zoneLine($u) ?: $u['zone']], array_slice($us, 0, 5)),
                'more' => count($us) > 5 ? '+ ' . (count($us) - 5) . ' more — see the table below' : '', 'warnings' => $warn];
        }
        $noSA = count(array_filter($ros, fn($u) => !$u['salesAreas']));
        // the Zone Officers with their Regional Officers (drawGroups)
        $q = AppJs::trim(mb_strtolower($fq, 'UTF-8'));
        $kidsOf = [];
        foreach ($ros as $r) $kidsOf[$r['createdBy']][] = $r;
        $orgOk = fn($u) => $fOrg === '' || $u['org'] === $fOrg;
        $zoneOk = fn($u) => $fZone === '' || in_array($fZone, self::zonesOf($u), true);
        $hasR = fn($r) => self::has(array_merge([$r['label'], $r['username'], $r['email'], $r['mobile'], self::roName($r['ros'][0] ?? '')], $r['salesAreas']), $q);
        $groups = [];
        foreach ($zos as $z) {
            if (!$orgOk($z) || !$zoneOk($z)) continue;
            $kids = $kidsOf[$z['username']] ?? [];
            usort($kids, fn($a, $b) => self::cmp(self::roName($a['ros'][0] ?? ''), self::roName($b['ros'][0] ?? '')) ?: self::cmp($a['label'], $b['label']));
            $self = $q === '' || self::has([$z['label'], $z['username'], $z['email'], $z['mobile'], self::regLine($z)], $q);
            $shown = $self ? $kids : array_values(array_filter($kids, $hasR));
            if (!$self && !$shown) continue;
            $groups[] = ['z' => $z, 'kids' => $kids, 'self' => $self, 'shown' => $shown];
        }
        usort($groups, fn($a, $b) => self::hpclFirst($a['z'], $b['z']));
        $zset = array_flip(array_map(fn($z) => $z['username'], $zos));
        $orph = array_values(array_filter($ros, fn($r) => !isset($zset[$r['createdBy']]) && $orgOk($r) && $zoneOk($r) && ($q === '' || $hasR($r))));
        $nKids = array_sum(array_map(fn($g) => count($g['shown']), $groups)) + count($orph);
        $sum = [];
        foreach (['hpcl', 'rohan'] as $o) {
            $nz = count(array_filter($zos, fn($u) => $u['org'] === $o)); $nr = count(array_filter($ros, fn($u) => $u['org'] === $o));
            if ($nz || $nr) $sum[] = ['org' => $o, 'label' => $o === 'rohan' ? 'Rohan Energy' : 'HPCL', 'text' => self::plural($nz, 'Zone Officer') . ' · ' . self::plural($nr, 'Regional Officer')];
        }
        $parents = $zos;
        usort($parents, [self::class, 'hpclFirst']);
        $out = ['page' => 'zones', 'me' => ['username' => $me, 'super' => true, 'hsuper' => $hsuper],
            'convert' => $noSA ? ['count' => $noSA, 'title' => $noSA . ' Regional Officer' . ($noSA === 1 ? ' has' : 's have') . ' no sales areas (SA) yet',
                'text' => 'Made when officers were given districts, and cannot work on orders until they have sales areas.',
                'hint' => 'Each one gets the sales area named in the Excel they were imported from, or the sales areas of their old districts, or the whole region if they had the whole region. An officer whose old districts match no sales area stays as they are — open them with Edit and tick their sales areas.'] : null,
            'cards' => $cards,
            'filters' => ['orgs' => $hsuper ? null : [['value' => '', 'label' => 'All'], ['value' => 'rohan', 'label' => 'Rohan Energy'], ['value' => 'hpcl', 'label' => 'HPCL']],
                'zones' => array_merge([['value' => '', 'label' => 'All']], array_map(fn($z) => ['value' => $z, 'label' => $z], array_keys(ORD_ZONES))), 'org' => $fOrg, 'zone' => $fZone, 'q' => $fq],
            'title' => 'Zone Officers (' . count($groups) . ') and their Regional Officers (' . $nKids . ')',
            'summary' => $sum,
            'groups' => array_map(fn($g) => ['zone_officer' => self::row($g['z'], $me, $list) + ['kids' => self::plural(count($g['kids']), 'Regional Officer')],
                'open' => $q !== '' && !$g['self'] && $g['shown'] ? true : false,
                'regionals' => array_map(fn($u) => self::row($u, $me, $list), $g['shown']),
                'empty' => $g['shown'] ? '' : ($g['kids'] ? 'No Regional Officer matches the search.' : 'No Regional Officers under this Zone Officer yet.')], $groups),
            'orphans' => $orph ? ['title' => 'Regional Officers without a Zone Officer', 'hint' => 'Open each one with Edit and choose the Zone Officer they work under', 'count' => self::plural(count($orph), 'Regional Officer'),
                'regionals' => array_map(fn($u) => self::row($u, $me, $list), $orph)] : null,
            'empty' => (!$groups && !$orph) ? 'No Zone Officers match. Add a Rohan Energy or HPCL Zone Officer above, or clear the filters.' : '',
            'add_regional' => $zos ? ['parents' => array_map(fn($z) => ['username' => $z['username'], 'label' => $z['label'] . ' — ' . self::orgShort($z['org']) . ' · ' . (self::sheetZoneOf($z) ?: $z['zone'])], $parents)]
                : ['parents' => [], 'empty' => 'Add a Zone Officer first (above) — Regional Officers work under one.'],
            'super_admins' => null];
        if (!$hsuper) {
            $sas = [];
            foreach (self::jsOrder($list) as [$k, $u]) {
                if (($u['role'] ?? '') !== 'superadmin') continue;
                $sas[] = ['username' => $k, 'label' => (string)($u['label'] ?? ''), 'org' => ($u['org'] ?? null) === 'hpcl' ? 'hpcl' : 'rohan', 'createdBy' => (string)AppJs::or($u['created_by'] ?? '', ''), 'states' => array_values((array)($u['states'] ?? []))];
            }
            usort($sas, fn($a, $b) => ($a['org'] === $b['org'] ? 0 : ($a['org'] === 'rohan' ? -1 : 1)) ?: self::cmp($a['label'], $b['label']));
            $out['super_admins'] = ['title' => 'Super Admins (' . count($sas) . ')', 'list' => array_map(fn($u) => ['username' => $u['username'], 'label' => $u['label'], 'org' => $u['org'],
                'type' => $u['org'] === 'hpcl' ? 'HPCL Super Admin' : 'Rohan Energy Super Admin',
                'states' => $u['states'] ? implode(', ', array_slice($u['states'], 0, 2)) : 'All states', 'states_more' => count($u['states']) > 2 ? '+' . self::plural(count($u['states']) - 2, 'state') : '',
                'states_all' => implode(', ', $u['states']), 'created_by' => $u['createdBy'] !== '' ? $u['createdBy'] : '—', 'you' => $u['username'] === $me], $sas)];
        }
        return $out;
    }

    /* ── user_form ── */
    /** pagesOf: the pages a user of this kind has, each ticked unless switched off */
    private static function pages(bool $admin, string $org, string $level, array $hidden): array {
        if ($admin) $p = $org === 'hpcl' ? ['approvals', 'allorders', 'returns', 'neworder', 'sap', 'roreport', 'zones', 'outlets'] : ['admin', 'approvals', 'allorders', 'returns', 'neworder', 'inventory', 'foc', 'sap', 'roreport', 'perms', 'zones', 'outlets'];
        elseif ($org === 'hpcl') $p = $level === 'regional' ? ['approvals', 'allorders', 'returns', 'neworder', 'sap'] : ['approvals', 'allorders', 'returns', 'neworder', 'sap', 'team', 'roreport', 'outlets'];
        else $p = $level === 'regional' ? ['neworder', 'myorders', 'approvals', 'returns', 'sap'] : ['neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport'];
        return array_map(fn($id) => ['id' => $id, 'label' => self::PAGE_LABEL[$id] ?? $id, 'on' => !in_array($id, $hidden, true)], array_merge(['dashboard', 'rawdata', 'mis'], $p));
    }
    /** list_sales_areas: region => its sales areas, for this user */
    private static function salesAreas(array $data, bool $super): array {
        $regions = [];
        if ($super) { $lim = superLimit($data); foreach (sheetZones() as $z) foreach ($z['ros'] as $r) if ($lim === null || in_array($r, $lim, true)) $regions[] = $r; }
        else $regions = officerRegions($data);
        return regionSalesAreas($regions);
    }
    private static function regionOpts(array $rs): array { return array_map(fn($r) => ['value' => $r, 'name' => self::roName($r)], array_values($rs)); }
    /** zonePicker: every zone with its regions (only the ones this Super Admin has), ticked as given */
    private static function zonePicker(?array $allowed, array $sel): array {
        $out = [];
        foreach (ORD_SHEET_ZONES as $n => $z) {
            $rs = array_values(array_filter($z['ros'], fn($r) => $allowed === null || in_array($r, $allowed, true)));
            if (!$rs) continue;
            $out[] = ['name' => (string)$n, 'zone' => $z['zone'], 'regions' => array_map(fn($r) => ['value' => $r, 'name' => self::roName($r), 'on' => in_array($r, $sel, true)], $rs)];
        }
        return $out;
    }
    private static function form(array $users, string $kind, string $username, string $parent): array {
        if ($kind === 'sa') return self::saForm($users, $username);
        [$me, $data, $super, $list, $ou] = self::load($users, $kind === 'zo' ? 'super' : 'any');
        $hsuper = isHpclSuper($data);
        $sas = self::salesAreas($data, $super);
        $keys = array_map('strval', array_keys($sas));
        $find = function (string $n) use ($ou) { foreach ($ou as $u) if ($u['username'] === $n) return $u; return null; };
        $orgs = $hsuper ? [['value' => 'hpcl', 'label' => 'HPCL']] : [['value' => 'rohan', 'label' => 'Rohan Energy'], ['value' => 'hpcl', 'label' => 'HPCL']];
        $x = null;
        if ($username !== '') {
            $x = $find($username);
            if ($x === null || $x['level'] !== ($kind === 'zo' ? 'zone' : 'regional')) denyJson(404, 'This user is not in your list.');
        }
        $user = $x === null ? null : ['username' => $x['username'], 'label' => $x['label'], 'email' => $x['email'], 'mobile' => $x['mobile'], 'org' => $x['org'], 'parent' => $x['createdBy'],
            'region' => (string)($x['ros'][0] ?? ''), 'sales_areas' => $x['salesAreas']];
        if ($kind === 'zo') {
            $kids = $x === null ? 0 : count(array_filter($ou, fn($r) => $r['createdBy'] === $x['username']));
            $sel = $x === null ? [] : ($x['ros'] ?: self::allRosOf(self::sheetZonesOf($x)));
            return ['form' => 'zo', 'user' => $user, 'orgs' => $orgs, 'zones' => self::zonePicker($keys, $sel), 'send_ros' => $hsuper ? 'always' : 'partial',
                'kids' => $kids, 'org_hint' => $kids ? "Changing the organization also moves this officer's " . self::plural($kids, 'Regional Officer') . ' to it.' : '',
                'zones_hint' => $x === null ? 'Tick every zone this officer covers — you can pick more than one. Untick a region to leave it out (for example, a manager who handles one region only).'
                    : ($kids ? self::plural($kids, 'Regional Officer') . ' work under this officer: every region they handle must stay ticked (move them to another Zone Officer first if you want to drop a region).' : 'Tick every zone this officer covers; untick a region to leave it out.'),
                'org_confirm' => $kids ? ['title' => 'Change organization', 'text' => '%label% and ' . self::plural($kids, 'Regional Officer') . ' will move from %from% to %to%.'] : null,
                'pages' => $x === null || $x['username'] === $me ? null : self::pages(false, $x['org'], 'zone', $x['hiddenPages'])];
        }
        if ($kind !== 'ro') denyJson(400, 'Unknown form.');
        $zos = array_values(array_filter($ou, fn($u) => $u['level'] === 'zone'));
        $within = fn(array $rs) => array_values(array_filter($rs, fn($r) => in_array($r, $keys, true)));
        $out = ['form' => 'ro', 'user' => $user, 'sales_areas' => $sas ?: new stdClass(), 'sa_info' => $sas ? regionSaInfo(array_keys($sas)) : new stdClass(), 'regions' => null, 'parents' => null, 'orgs' => null, 'parent' => '',
            'pages' => $x === null || $x['username'] === $me ? null : self::pages(false, $x['org'], 'regional', $x['hiddenPages'])];
        if (!$super) {   // a Zone Officer: their own regions
            $out['regions'] = self::regionOpts($keys);
            return $out;
        }
        if ($x === null) {   // Users & Zones -> Add Regional Officer: any Zone Officer, the regions of the one chosen
            usort($zos, [self::class, 'hpclFirst']);
            $out['parents'] = array_map(fn($z) => ['username' => $z['username'], 'label' => $z['label'] . ' — ' . self::orgShort($z['org']) . ' · ' . (self::sheetZoneOf($z) ?: $z['zone']), 'org' => $z['org'],
                'regions' => self::regionOpts($within(self::zoRegions($z)))], $zos);
            $out['parent'] = $find($parent) !== null ? $parent : '';
            return $out;
        }
        // edit: the organization and the Zone Officer it works under can change; the regions follow the Zone Officer
        $out['orgs'] = $orgs;
        $by = [];
        foreach (['rohan', 'hpcl'] as $o) {
            $l = array_values(array_filter($zos, fn($z) => $z['org'] === $o));
            usort($l, fn($a, $b) => self::cmp($a['label'], $b['label']));
            $by[$o] = array_map(fn($z) => ['username' => $z['username'], 'label' => $z['label'] . ' — ' . self::regLine($z), 'org' => $o, 'regions' => self::regionOpts($within(self::zoRegions($z)))], $l);
        }
        $out['parents'] = $by;
        $out['parent'] = $x['createdBy'];
        $p = $find($x['createdBy']) ?? $x;
        $out['regions'] = self::regionOpts($within($p['ros'] ?: self::allRosOf(self::sheetZonesOf($p))));
        return $out;
    }
    /** add / edit a Super Admin (the Rohan Energy Super Admin only): the states whose orders it approves */
    private static function saForm(array $users, string $username): array {
        [$me, $data, $super, $list] = self::load($users, 'rsuper');
        $all = [];
        foreach (ORD_SHEET_STATES as $sts) foreach ($sts as $s) if (!in_array($s, $all, true)) $all[] = $s;
        $x = null;
        if ($username !== '') {
            foreach (self::jsOrder($list) as [$k, $u]) if ($k === $username && ($u['role'] ?? '') === 'superadmin') $x = ['username' => $k, 'label' => (string)($u['label'] ?? ''), 'org' => ($u['org'] ?? null) === 'hpcl' ? 'hpcl' : 'rohan',
                'states' => array_values((array)($u['states'] ?? [])), 'hidden' => array_values((array)($u['hidden_pages'] ?? [])), 'email' => (string)AppJs::or($u['email'] ?? '', ''), 'mobile' => (string)AppJs::or($u['mobile'] ?? '', '')];
            if ($x === null) denyJson(404, 'This user is not in your list.');
        }
        $sel = $x === null ? $all : ($x['states'] ?: $all);
        $zones = [];
        foreach (ORD_SHEET_STATES as $z => $sts) $zones[] = ['name' => (string)$z, 'zone' => '', 'regions' => array_map(fn($s) => ['value' => $s, 'name' => $s, 'on' => in_array($s, $sel, true)], array_values($sts))];
        return ['form' => 'sa', 'user' => $x === null ? null : ['username' => $x['username'], 'label' => $x['label'], 'org' => $x['org'], 'email' => $x['email'], 'mobile' => $x['mobile']],
            'types' => [['value' => 'rohan', 'label' => 'Rohan Energy Super Admin'], ['value' => 'hpcl', 'label' => 'HPCL Super Admin']],
            'states' => $zones, 'pages' => $x === null || $x['username'] === $me ? null : self::pages(true, $x['org'], 'zone', $x['hidden'])];
    }

    /* ── officer import (impFile, impRows, impTable, impDownload) ── */
    private static function roKey($t): string {
        $k = self::lower(AppJs::truthy($t) ? $t : '');
        $k = preg_replace('/(?:' . AppJs::WS . ')*' . self::NW_B . '(retail|ret)' . self::NW_A . self::DOT . '*\z/u', '', $k, 1);
        $k = preg_replace('/[^a-z]/u', '', $k);
        return self::RO_ALIAS[$k] ?? $k;
    }
    private static function regionFromText($t): string {
        $k = self::roKey($t);
        if ($k === '') return '';
        foreach (ORD_SHEET_ZONES as $z) foreach ($z['ros'] as $r) if (self::roKey($r) === $k) return $r;
        return '';
    }
    private static function zoneFromText($t): string {
        $k = preg_replace('/[^a-z]/u', '', self::lower(AppJs::truthy($t) ? $t : ''));
        if ($k === '') return '';
        $z = self::ZONE_ALIAS[$k] ?? (self::ZONE_ALIAS[preg_replace('/zone\z/', '', $k, 1)] ?? '');
        return $z !== '' && isset(ORD_SHEET_ZONES[$z]) ? $z : '';
    }
    /** KUMARI RUCHI -> Kumari Ruchi (mixed-case names stay as typed) */
    private static function impCase(string $s): string {
        if (preg_match('/[a-z]/', $s)) return $s;
        return preg_replace_callback("/(^|" . AppJs::WS . "|[.'-])([a-z])/u", fn($m) => $m[1] . strtoupper($m[2]), mb_strtolower($s, 'UTF-8'));
    }
    private static function saFromDesignation($t): string {
        $d = AppJs::trim(preg_replace('/' . AppJs::WS . '+/u', ' ', AppJs::str(AppJs::truthy($t) ? $t : '')));
        if (!preg_match('/S\/A(?:' . AppJs::WS . ')*\z/iu', $d)) return '';
        $x = preg_replace('/(?:' . AppJs::WS . ')*S\/A(?:' . AppJs::WS . ')*\z/iu', '', $d, 1);
        $c = strrpos($x, ',');
        if ($c !== false) return AppJs::trim(substr($x, $c + 1));
        if (preg_match('/' . self::NW_B . 'Retail(?:' . AppJs::WS . ')*-(?:' . AppJs::WS . ')*(' . self::DOT . '+)\z/iu', $x, $m) || preg_match('/' . self::NW_B . 'Retail(?:' . AppJs::WS . ')+(' . self::DOT . '+)\z/iu', $x, $m)) return AppJs::trim($m[1]);
        return '';
    }
    private static function officerRead(string $bytes): array {
        try { $book = AppSheet::book($bytes); }
        catch (Throwable $e) { return ['sheets' => [], 'levels' => self::levels(), 'error' => 'Could not read the file: ' . $e->getMessage()]; }
        $sheets = [];
        $s = fn($v) => AppJs::str(AppJs::truthy($v) ? $v : '');
        foreach ($book['names'] as $k => $name) {
            $aoa = AppSheet::rows($book['sheets'][$k], $book, false, '');
            $h = -1;
            for ($i = 0; $i < min(count($aoa), 15); $i++) {
                $r = array_map(fn($c) => self::lower($c), $aoa[$i]);
                $em = false; $nm = false;
                foreach ($r as $c) { if (preg_match('/e-?mail/', $c)) $em = true; if (str_contains($c, 'name')) $nm = true; }
                if ($em && $nm) { $h = $i; break; }
            }
            if ($h < 0) continue;
            $hd = array_map(fn($c) => AppJs::trim(self::lower($c)), $aoa[$h]);
            $col = function (string $re) use ($hd) { foreach ($hd as $i => $c) if (preg_match($re, $c)) return $i; return -1; };
            $cSt = $col('/^states?$|^coverage$|^state coverage$/D'); $cName = $col('/employee name|^name$|full name|co-?ordinator' . self::DOT . '?s? name/uD'); $cMail = $col('/e-?mail/');
            $cMob = $col('/mobile|phone|contact/'); $cReg = $col('/^region$|bu code|regional office|retail office|^ro$/D'); $cSa = $col('/sales area/'); $cDes = $col('/designation/');
            $cZone = $col('/^zone$|^area \(zone\)|^area$/D');
            if ($cName < 0 || ($cReg < 0 && $cZone < 0)) continue;
            $zoneSheet = $cReg < 0;
            $rows = [];
            for ($i = $h + 1; $i < count($aoa); $i++) {
                $r = $aoa[$i];
                $nm = AppJs::trim($s($r[$cName] ?? null));
                if ($nm === '') { if ($zoneSheet) break; continue; }
                $pn = self::impCase(preg_replace('/' . AppJs::WS . '+/u', ' ', $nm));
                $email = AppJs::trim(AppJs::str($cMail >= 0 ? ($r[$cMail] ?? null) : ''));
                $mobile = AppJs::trim(AppJs::str($cMob >= 0 ? ($r[$cMob] ?? null) : ''));
                if ($zoneSheet) {
                    $txt = AppJs::trim($s($r[$cZone] ?? null));
                    if (preg_match('/^all(?:(?:' . AppJs::WS . ')+zones?)?\z/iu', $txt)) $zs = array_map('strval', array_keys(ORD_SHEET_ZONES));
                    else { $zs = []; foreach (explode(',', $txt) as $p) { $z = self::zoneFromText($p); if ($z !== '' && !in_array($z, $zs, true)) $zs[] = $z; } }
                    $states = [];
                    if ($cSt >= 0) foreach (preg_split('/[,;\/]/', $s($r[$cSt] ?? null)) as $p) { $p = AppJs::trim($p); if ($p !== '') $states[] = $p; }
                    $rows[] = ['name' => $pn, 'email' => $email, 'mobile' => $mobile, 'regionText' => $txt, 'ro' => '', 'zoneNames' => $zs, 'sales_area' => '', 'states' => $states];
                } else {
                    $sa = $cSa >= 0 ? $s($r[$cSa] ?? null) : self::saFromDesignation($cDes >= 0 ? ($r[$cDes] ?? null) : '');
                    $rows[] = ['name' => $pn, 'email' => $email, 'mobile' => $mobile, 'regionText' => AppJs::trim($s($r[$cReg] ?? null)), 'ro' => self::regionFromText($r[$cReg] ?? null), 'zoneNames' => [],
                        'sales_area' => AppJs::trim(preg_replace('/' . AppJs::WS . '+/u', ' ', $sa)), 'states' => []];
                }
            }
            if ($rows) $sheets[] = ['name' => $name, 'level' => ($zoneSheet || preg_match('/^(rm|zo)\z|' . self::NW_B . 'rms?' . self::NW_A . '|manager|zone|zonal|coordinator/iu', $name)) ? 'zone' : 'regional', 'rows' => $rows];
        }
        if (!$sheets) return ['sheets' => [], 'levels' => self::levels(), 'error' => 'No people were found in this file. It needs a header row with Employee Name, Email ID and a Region (or BU Code Description) column.'];
        return ['sheets' => array_map(fn($x) => $x + ['label' => 'Sheet “' . $x['name'] . '” — ' . count($x['rows']) . ' people'], $sheets),
            'levels' => self::levels(), 'error' => ''];
    }
    private static function levels(): array { return array_map(fn($k) => ['value' => $k, 'label' => self::IMP_LEVEL[$k]], array_keys(self::IMP_LEVEL)); }
    /** impRows: everybody on the sheets that are not skipped, with the level of their sheet */
    private static function impRows(array $sheets): array {
        $out = [];
        foreach ($sheets as $s) {
            $lv = (string)($s['level'] ?? '');
            if ($lv === 'skip') continue;
            foreach ((array)($s['rows'] ?? []) as $r) $out[] = ['name' => $r['name'] ?? '', 'email' => $r['email'] ?? '', 'mobile' => $r['mobile'] ?? '', 'level' => $lv, 'ro' => $r['ro'] ?? '',
                'zones' => $r['zoneNames'] ?? [], 'states' => $r['states'] ?? [], 'sales_area' => $r['sales_area'] ?? '', 'regionText' => $r['regionText'] ?? '', 'sheet' => $s['name'] ?? ''];
        }
        return $out;
    }
    private static function officerImport(array $users, string $an, array $ad, array $body): array {
        $sent = self::impRows(is_array($body['sheets'] ?? null) ? $body['sheets'] : []);
        if (!$sent) return ['sent' => [], 'result' => null, 'table' => [], 'note' => '', 'warn' => false, 'confirm' => '', 'button' => ''];
        $res = importOfficers($users, __DIR__ . '/users.php', $an, $ad, ['dry_run' => !empty($body['dry_run']), 'org' => $body['org'] ?? 'hpcl', 'areas_by' => $body['areas_by'] ?? 'sales_area',
            'rows' => array_map(fn($r) => ['name' => $r['name'], 'email' => $r['email'], 'mobile' => $r['mobile'], 'level' => $r['level'], 'ro' => $r['ro'], 'zones' => $r['zones'], 'states' => $r['states'], 'sales_area' => $r['sales_area']], $sent)]);
        if (empty($res['ok'])) denyJson(422, (string)($res['error'] ?? 'The import failed.'));
        $dry = !empty($res['dry_run']);
        $c = $res['counts'];
        $lbl = ['created' => $dry ? 'Will be created' : 'Created', 'exists' => 'Already has an account', 'error' => 'Problem'];
        $table = array_map(function ($x) use ($sent, $lbl) {
            $s = $sent[$x['row']] ?? [];
            $reg = $x['level'] === 'regional';
            $sa = $x['sales_areas'];
            return ['name' => $x['name'], 'email' => $x['email'], 'role' => self::IMP_LEVEL[$x['level']] ?? $x['level'],
                'region' => $x['zones'] ? implode(' + ', $x['zones']) : ($x['ro'] !== '' ? self::roName($x['ro']) : (AppJs::truthy($s['regionText'] ?? '') ? $s['regionText'] : '—')), 'region_bad' => !$x['zones'] && $x['ro'] === '',
                'parent' => $reg ? ($x['parent'] !== '' ? $x['parent'] : '—') : '—',
                'sales_areas' => $reg ? ($sa ? (count($sa) === 1 ? $sa[0] : count($sa) . ' sales areas') : '—') : '—', 'sales_areas_all' => implode(', ', $sa), 'sales_area' => $reg ? $x['sales_area'] : '',
                'username' => $x['username'] !== '' ? $x['username'] : '—', 'password' => $x['password'] !== '' ? $x['password'] : '—', 'status' => $x['status'], 'status_label' => $lbl[$x['status']],
                'note' => $x['note'] !== '' && $x['status'] !== 'created' ? $x['note'] : ''];
        }, $res['results']);
        $note = $dry ? $c['created'] . ' to create · ' . $c['exists'] . ' already exist · ' . $c['error'] . ' with a problem' . ($c['error'] ? ' (these are skipped — fix the sheet or the sheet settings above)' : '')
            : '✔ ' . self::plural($c['created'], 'account') . ' created' . ($c['exists'] ? ', ' . $c['exists'] . ' already existed' : '') . ($c['error'] ? ', ' . $c['error'] . ' with a problem' : '') . '. Download the logins and share them with each person — you can also read every password in the tables below (eye icon).';
        $confirm = $dry && $c['created'] ? self::plural($c['created'], 'account') . ' will be created' . ($c['exists'] ? ' (' . $c['exists'] . ' already exist and stay as they are)' : '')
            . ($c['error'] ? ' and ' . $c['error'] . ' row' . ($c['error'] === 1 ? '' : 's') . ' with a problem will be skipped' : '') . '. Each gets the password ' . IMPORT_PASSWORD . ', which you can see and replace in the tables below.' : '';
        return ['sent' => $sent, 'result' => $res, 'table' => $table, 'note' => $note, 'warn' => $c['error'] > 0, 'confirm' => $confirm,
            'button' => $dry ? '+ Create ' . self::plural($c['created'], 'account') : ''];
    }
    private static function officerLogins(array $body): void {
        $d = is_array($body['result'] ?? null) ? $body['result'] : [];
        $sent = is_array($body['sent'] ?? null) ? array_values($body['sent']) : [];
        $rows = [['Name', 'Role', 'Organization', 'Region', 'Reports to', 'Username', 'Password', 'Email', 'Mobile', 'Sales areas']];
        foreach ((array)($d['results'] ?? []) as $x) {
            if (!is_array($x) || ($x['status'] ?? '') !== 'created') continue;
            $s = $sent[(int)($x['row'] ?? -1)] ?? [];
            $zones = is_array($x['zones'] ?? null) ? $x['zones'] : [];
            $org = (string)($d['org'] ?? '');
            $rows[] = [(string)($x['name'] ?? ''), self::IMP_LEVEL[(string)($x['level'] ?? '')] ?? null, self::ORG_LBL[$org] ?? $org, $zones ? implode(' + ', array_map('strval', $zones)) : self::roName((string)($x['ro'] ?? '')),
                (string)($x['parent'] ?? ''), (string)($x['username'] ?? ''), (string)($x['password'] ?? ''), (string)($x['email'] ?? ''), (string)AppJs::or($s['mobile'] ?? '', ''),
                implode(', ', array_map('strval', (array)($x['sales_areas'] ?? [])))];
        }
        self::xlsxOut(AppRoReport::book(['Logins' => [$rows, [22, 16, 13, 14, 22, 22, 14, 30, 14, 50]]]), 'Officer logins.xlsx');
    }

    /* ── Outlet Profiles ── */
    /** outlet_list's answer as it is echoed */
    private static function outletList(array $who, array $q): array {
        ob_start();
        outletApi('outlet_list', $q, $who);
        $j = json_decode((string)ob_get_clean(), true);
        if (!is_array($j) || empty($j['ok'])) denyJson(500, 'The outlet profiles could not be loaded.');
        return $j;
    }
    private static function outletView(array $who, array $body): array {
        [$an, $ad, $super] = $who;
        $f = ['q' => (string)($body['q'] ?? ''), 'ro' => (string)($body['ro'] ?? ''), 'zo' => (string)($body['zo'] ?? '')];
        $j = self::outletList($who, $f + ['page' => (int)($body['page'] ?? 1), 'per' => self::OUT_PER]);
        $filtered = $f['q'] !== '' || $f['ro'] !== '' || $f['zo'] !== '';
        $pages = max(1, (int)ceil($j['total'] / $j['per']));
        $from = ($j['page'] - 1) * $j['per'];
        $rows = array_map(function ($r) {
            $zo = array_map(fn($z) => (string)$z['label'], $r['zone_officers'] ?? []);
            $own = $r['pass_by'] === $r['sap_code'];
            return ['sap_code' => (string)$r['sap_code'], 'label' => (string)$r['label'], 'region' => (string)$r['ro'] !== '' ? self::roName($r['ro']) : '', 'sales_area' => (string)$r['sales_area'],
                'under' => $zo ? (count($zo) <= 2 ? implode(' + ', $zo) : $zo[0] . ' + ' . (count($zo) - 1) . ' more') : '', 'under_all' => implode(', ', $zo),
                'password' => $r['password'] !== '' ? ['value' => $r['password'], 'own' => $own, 'who' => $own ? 'Changed by the outlet' : 'Set by ' . $r['pass_by'], 'when' => self::pwWhen($r['pass_at'])] : null];
        }, $j['rows']);
        $zos = null;
        if ($super) {   // an HPCL Zone Officer only has their own outlets
            $zos = [['value' => '', 'label' => 'All Zone Officers']];
            if ($j['unassigned']) $zos[] = ['value' => '__none', 'label' => 'No HPCL Zone Officer (' . AppJs::fmtN($j['unassigned']) . ')'];
            foreach ($j['zos'] as $z) $zos[] = ['value' => $z['username'], 'label' => $z['label']];
        }
        return ['title' => 'Outlet profiles (' . AppJs::fmtN($j['profiles']) . ' of ' . AppJs::fmtN($j['outlets']) . ' outlets)' . ($filtered ? ' · ' . AppJs::fmtN($j['total']) . ' shown' : ''),
            'total' => $j['total'], 'page' => $j['page'], 'pages' => $pages, 'per' => $j['per'], 'rows' => $rows,
            'pager' => $pages < 2 ? '' : 'Showing ' . AppJs::fmtN($from + 1) . '–' . AppJs::fmtN(min($from + $j['per'], $j['total'])) . ' of ' . AppJs::fmtN($j['total']),
            'empty' => $j['total'] ? '' : ($filtered ? 'No outlet profile matches.' : 'No outlet profiles yet. Add one above, or upload the outlet Excel.'),
            'regions' => array_merge([['value' => '', 'label' => 'All regions']], array_map(fn($r) => ['value' => $r, 'label' => self::roName($r)], $j['regions'])), 'zos' => $zos,
            'filters' => $f, 'delete_all' => $filtered ? 'Delete all ' . AppJs::fmtN($j['total']) . ' shown' : 'Delete all ' . AppJs::fmtN($j['total']) . ' profiles',
            'import_note' => $super ? '' : ' of your regions'];
    }
    private static function outletHint(array $who, array $body): array {
        $code = AppJs::trim((string)($body['sap_code'] ?? ''));
        if (!preg_match('/^\d{6,12}$/D', $code)) return ['ok_hint' => false, 'text' => 'Enter a valid SAP number (digits only).'];
        ob_start();
        try { outletApi('outlet_lookup', ['sap_code' => $code], $who); }
        catch (Throwable $e) { ob_end_clean(); throw $e; }
        $j = json_decode((string)ob_get_clean(), true);
        if (!is_array($j) || empty($j['ok'])) return ['ok_hint' => false, 'text' => (string)($j['error'] ?? 'The outlet could not be looked up.')];
        $o = $j['outlet'];
        if (!empty($j['exists'])) return ['ok_hint' => false, 'text' => 'This outlet already has a profile (' . $o['outlet_name'] . ').'];
        $zo = implode(', ', array_map(fn($z) => (string)$z['label'], $j['zone_officers'] ?? []));
        return ['ok_hint' => true, 'text' => '✓ ' . $o['outlet_name'] . ' · ' . self::roName($o['ro']) . (AppJs::truthy($o['sales_area'] ?? '') ? ' · ' . $o['sales_area'] : '') . ' · goes under ' . ($zo !== '' ? $zo : 'no HPCL Zone Officer yet'),
            'name' => (string)$o['outlet_name'], 'password' => (string)($j['suggested'] ?? '')];
    }
    /** outRulePw: the password the import gives the row at this place (outletname_123 ...) */
    private static function rulePw($name, int $i): string {
        $n = preg_replace('/[^a-z0-9]+/', '', mb_strtolower(AppJs::str(AppJs::truthy($name) ? $name : ''), 'UTF-8'));
        return ($n !== '' ? $n : 'outlet') . '_' . OU_SUFFIXES[intdiv(max(0, $i), OU_BLOCK) % count(OU_SUFFIXES)];
    }
    private static function outletRead(string $bytes): array {
        try { $book = AppSheet::book($bytes); }
        catch (Throwable $e) { denyJson(422, 'This file could not be read as an Excel sheet.'); }
        $found = null;
        foreach ($book['names'] as $k => $name) {
            $a = AppSheet::rows($book['sheets'][$k], $book, true, '');
            for ($i = 0; $i < min(count($a), 15); $i++) {
                $keys = array_map([AppSheet::class, 'hdrKey'], $a[$i]);
                $cs = -1; $cn = -1;
                foreach ($keys as $j => $kk) if ($cs < 0 && in_array($kk, ['sapcode', 'sapno', 'sapnumber', 'sap'], true)) $cs = $j;
                foreach ($keys as $j => $kk) if ($cn < 0 && in_array($kk, ['name', 'outletname', 'outlet'], true)) $cn = $j;
                if ($cs >= 0 && $cn >= 0) { $found = ['sheet' => $name, 'cs' => $cs, 'cn' => $cn, 'from' => $i + 1, 'a' => $a]; break; }
            }
            if ($found) break;
        }
        if (!$found) denyJson(422, 'This file has no SAP_CODE and NAME columns. Use the outlet sheet (Retail Outlet Details).');
        $seen = []; $rows = []; $dup = 0; $bad = 0;
        for ($i = $found['from']; $i < count($found['a']); $i++) {
            $r = $found['a'][$i];
            $sv = $r[$found['cs']] ?? null; $nv = $r[$found['cn']] ?? null;
            $sap = preg_replace('/\.0+\z/', '', preg_replace('/' . AppJs::WS . '+/u', '', $sv === null ? '' : AppJs::str($sv)), 1);
            $name = AppJs::trim(preg_replace('/' . AppJs::WS . '+/u', ' ', $nv === null ? '' : AppJs::str($nv)));
            if ($sap === '' && $name === '') continue;
            if (!preg_match('/^\d{6,12}$/D', $sap)) { $bad++; continue; }
            if (isset($seen[$sap])) { $dup++; continue; }
            $seen[$sap] = true; $rows[] = ['sap' => $sap, 'name' => $name, 'idx' => count($rows)];
        }
        if (!$rows) denyJson(422, 'No rows with a SAP code were found in the sheet.');
        $n = count($rows); $blocks = [];
        for ($b = 0; $b * OU_BLOCK < $n; $b++) $blocks[] = 'rows ' . AppJs::fmtN($b * OU_BLOCK + 1) . '–' . AppJs::fmtN(min($n, ($b + 1) * OU_BLOCK)) . ': _' . OU_SUFFIXES[$b % count(OU_SUFFIXES)];
        $ex = $rows[0];
        return ['sheet' => $found['sheet'], 'rows' => $rows, 'dup' => $dup, 'bad' => $bad,
            'summary' => AppJs::fmtN($n) . ' outlets found in ' . $found['sheet'] . ($dup ? ' · ' . AppJs::fmtN($dup) . ' repeated SAP codes ignored' : '') . ($bad ? ' · ' . AppJs::fmtN($bad) . ' rows without a valid SAP code ignored' : '') . '.',
            'example' => 'Example: username ' . $ex['sap'] . ', name ' . $ex['name'] . ', password ' . self::rulePw($ex['name'], 0) . '.', 'blocks' => 'Password endings: ' . implode(' · ', $blocks) . '.',
            'button' => 'Create ' . AppJs::fmtN($n) . ' profiles'];
    }
    private static function outletLogins(array $who, array $body): void {
        $f = ['q' => (string)($body['q'] ?? ''), 'ro' => (string)($body['ro'] ?? ''), 'zo' => (string)($body['zo'] ?? '')];
        $rows = [['Username (SAP no.)', 'Outlet name', 'Password', 'Region', 'Sales area', 'Zone', 'HPCL Zone Officer']];
        for ($page = 1; ; $page++) {
            $j = self::outletList($who, $f + ['page' => $page, 'per' => 1000]);
            foreach ($j['rows'] as $r) $rows[] = [$r['sap_code'], $r['label'], $r['password'], $r['ro'], $r['sales_area'], $r['zone'], implode(', ', array_map(fn($z) => (string)$z['label'], $r['zone_officers'] ?? []))];
            if ($page * 1000 >= $j['total']) break;
        }
        self::xlsxOut(AppRoReport::book(['Outlet logins' => [$rows, [18, 36, 36, 24, 26, 22, 30]]]), 'Outlet logins.xlsx');
    }
}
