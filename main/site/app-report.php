<?php
/**
 * Mobile app: the parts of the RO Report the web works out in the browser (orders.js drawRoReport / rrMatch / rrDownload), done on the server from the
 * same ordRoReportData() answer, so the app shows the same figures and downloads the same Excel file:
 *   AppRoReport::view()  the organisation / zone / search filters, the summary cards, each team's totals, the done %, the teams without Regional Officers
 *   AppRoReport::xlsx()  the Excel file: sheets Regional Officers, Orders, Order items, By sales area (same rows, columns, widths and file name)
 * tools/sheet_compare/ro_compare.py checks both against the web's own code. KEEP IN STEP WITH orders.js.
 */

require_once __DIR__ . '/app-js.php';
require_once __DIR__ . '/mis-xlsx.php';

final class AppRoReport {
    private const ORG_LBL = ['rohan' => 'Rohan Energy', 'hpcl' => 'HPCL'];
    private const RR_ST = ['pending' => 'Pending', 'transit' => 'In transit', 'completed' => 'Completed', 'rejected' => 'Rejected'];
    private const SUM_KEYS = ['total', 'pending', 'transit', 'completed', 'rejected', 'litres', 'amount'];

    /** orders.js roName: "BHOPAL RET RO" -> "Bhopal" */
    public static function roName($r): string {
        $s = preg_replace('/\s+RET(AIL)?(\s+(RO|REG\w*))?$/i', '', AppJs::str($r));
        return preg_replace_callback('/(^|\s)\S/u', fn($m) => mb_strtoupper($m[0], 'UTF-8'), mb_strtolower($s, 'UTF-8'));
    }
    private static function g($o, string $k) { return is_array($o) && array_key_exists($k, $o) ? $o[$k] : null; }
    private static function lc($v): string { return mb_strtolower(AppJs::str(AppJs::or($v, '')), 'UTF-8'); }
    /** g.zones || [g.zone] (an empty list counts: arrays are true in JavaScript) */
    private static function zonesOf(array $g): array { return is_array(self::g($g, 'zones')) ? $g['zones'] : [self::g($g, 'zone')]; }

    /** orders.js rrMatch */
    private static function match(array $g, array $o, string $q): bool {
        if ($q === '') return true;
        $vals = [self::g($g, 'label'), self::g($g, 'username'), self::g($o, 'label'), self::g($o, 'username'), self::roName(AppJs::or(self::g($o, 'region'), ''))];
        foreach ((array)(self::g($o, 'sales_areas') ?? []) as $x) $vals[] = $x;
        foreach ((array)(self::g($o, 'by_sales_area') ?? []) as $d) $vals[] = self::g($d, 'sales_area');
        foreach ((array)(self::g($o, 'orders') ?? []) as $x) foreach (['ref', 'outlet', 'sap', 'inv_no', 'so_no'] as $k) $vals[] = self::g($x, $k);
        foreach ($vals as $v) if (strpos(self::lc($v), $q) !== false) return true;
        return false;
    }
    private static function query(string $q): string { return AppJs::trim(mb_strtolower($q, 'UTF-8')); }

    /** The groups and officers drawRoReport shows for these filters. */
    private static function shown(array $D, string $org, string $zone, string $q): array {
        $out = [];
        foreach ((array)($D['groups'] ?? []) as $g) {
            if ($org !== '' && self::g($g, 'org') !== $org) continue;
            if ($zone !== '' && !in_array($zone, self::zonesOf($g), true)) continue;
            $g['officers'] = array_values(array_filter((array)(self::g($g, 'officers') ?? []), fn($o) => self::match($g, $o, $q)));
            if ($q !== '' && !$g['officers']) continue;
            $out[] = $g;
        }
        return $out;
    }
    private static function sum(array $acc, array $t): array {
        foreach (self::SUM_KEYS as $k) $acc[$k] += AppJs::num(AppJs::or(self::g($t, $k), 0));
        return $acc;
    }
    /** rrPct: the completed share, rounded (null when there are no orders: the web shows "—") */
    private static function pct(array $t): ?int {
        $total = AppJs::num(self::g($t, 'total'));
        return AppJs::truthy($total) ? (int)AppJs::round(AppJs::num(self::g($t, 'completed')) * 100 / $total) : null;
    }

    /** What the RO Report page shows for these filters (drawRoReport). $admin: the Super Admin's page (OM.kind === 'admin'). */
    public static function view(array $D, bool $admin, string $org, string $zone, string $q): array {
        $q = self::query($q);
        $zones = [];
        foreach ((array)($D['groups'] ?? []) as $g) {
            $z = is_array(self::g($g, 'zones')) && count($g['zones']) ? $g['zones'] : [self::g($g, 'zone')];
            foreach ($z as $x) if (AppJs::truthy($x)) $zones[AppJs::str($x)] = true;
        }
        $zones = array_keys($zones);
        sort($zones, SORT_STRING);   // JavaScript's default sort (the same order for these names)
        $shown = self::shown($D, $org, $zone, $q);
        $groups = $admin ? array_values(array_filter($shown, fn($g) => count($g['officers']) > 0)) : $shown;
        $noTeam = $admin && $q === '' ? array_values(array_filter($shown, fn($g) => !count($g['officers']))) : [];
        $zero = array_fill_keys(self::SUM_KEYS, 0.0);
        $all = $zero + ['n' => 0];
        foreach ($groups as &$g) {
            $T = $zero;
            foreach ($g['officers'] as &$o) {
                $T = self::sum($T, (array)(self::g($o, 'totals') ?? []));
                $all = self::sum($all, (array)(self::g($o, 'totals') ?? []));
                $all['n']++;
                $o['done_pct'] = self::pct((array)(self::g($o, 'totals') ?? []));
                foreach ($o['orders'] ?? [] as $xi => $x) foreach ($x['items'] ?? [] as $ii => $i)   // the order page's "Line total": amount + GST (orders.js rrOrderRows)
                    $o['orders'][$xi]['items'][$ii]['line_total'] = self::g($i, 'amount') === null ? null : AppJs::num($i['amount']) + AppJs::num(self::g($i, 'gst_amount'));
            }
            unset($o);
            $g['team_totals'] = $T + ['done_pct' => self::pct($T)];
        }
        unset($g);
        return [
            'zones' => $zones,
            'cards' => $all,
            'groups' => $groups,
            'no_team' => array_map(fn($g) => ['label' => self::g($g, 'label'), 'org' => self::g($g, 'org'), 'org_name' => self::ORG_LBL[self::g($g, 'org')] ?? self::g($g, 'org')], $noTeam),
        ];
    }

    /* ── rrDownload ── */
    /** xDate: "2026-12-03..." -> "03-12-2026" */
    private static function xDate($s): string { return preg_match('/^(\d{4})-(\d{2})-(\d{2})/', AppJs::truthy($s) ? AppJs::str($s) : '', $m) ? "$m[3]-$m[2]-$m[1]" : ''; }
    private static function xDT($s): string {
        return preg_match('/^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})/', AppJs::truthy($s) ? AppJs::str($s) : '', $m) ? "$m[3]-$m[2]-$m[1] $m[4]:$m[5]" : self::xDate($s);
    }

    /** The Excel file: [bytes, file name], or null when nothing matches ("Nothing to download for this selection."). $only = one Regional Officer's username. */
    public static function xlsx(array $D, string $org, string $zone, string $q, string $only): ?array {
        $q = self::query($q);
        $sum = [['Zone Officer', 'Organization', 'Zone', 'Regional Officer', 'Username', 'Region', 'Sales areas handled', 'Orders handled', 'Pending', 'In transit', 'Completed', 'Rejected', 'Completed %', 'Litres', 'Amount before GST (₹)', 'Amount incl. GST (₹)', 'Completed litres', 'Last order', 'Oldest pending since']];
        $det = [['Zone Officer', 'Regional Officer', 'Region', 'Sales area (SA)', 'Orders handled', 'Pending', 'In transit', 'Completed', 'Rejected', 'Litres', 'Completed litres']];
        $ord = [['Regional Officer', 'Order no.', 'Order date', 'Order type', 'Status', 'Outlet', 'SAP code', 'Region', 'District', 'State', 'Sales area', 'Outlet address', 'Outlet GSTIN', 'Placed by', 'Placed on', 'Submitted on', 'Decided by', 'Decided on', 'Approval comment / rejection reason', 'Products', 'Qty (EA)', 'Litres', 'Amount before GST (₹)', 'GST (₹)', 'Total incl. GST (₹)', 'Price basis', 'Sales Order no.', 'Tax Invoice no.', 'Tax Invoice date', 'Tax Invoice type', 'Payment receipt uploaded', 'Dispatched (in transit)', 'Proof of Delivery uploaded', 'Delivery confirmed', 'Remarks']];
        $itm = [['Regional Officer', 'Order no.', 'Order date', 'Status', 'Outlet', 'SAP code', 'District', 'Product', 'Qty (EA)', 'Litres', 'Rate (₹/EA)', 'Amount before GST (₹)', 'GST %', 'GST (₹)', 'Line total (₹)', 'Price basis']];
        $names = [];
        $G = fn($o, $k) => self::g($o, $k);
        foreach ((array)($D['groups'] ?? []) as $g) {
            if ($only === '' && (($org !== '' && $G($g, 'org') !== $org) || ($zone !== '' && !in_array($zone, self::zonesOf($g), true)))) continue;
            foreach ((array)($G($g, 'officers') ?? []) as $o) {
                if ($only !== '' ? $G($o, 'username') !== $only : !self::match($g, $o, $q)) continue;
                $t = (array)($G($o, 'totals') ?? []);
                $names[] = $G($o, 'label');
                $total = $G($t, 'total');
                $sum[] = [$G($g, 'label'), self::ORG_LBL[$G($g, 'org')] ?? $G($g, 'org'), AppJs::or($G($g, 'sheet_zone'), $G($g, 'zone')), $G($o, 'label'), $G($o, 'username'), self::roName(AppJs::or($G($o, 'region'), '')),
                          implode(', ', array_map([AppJs::class, 'str'], (array)(AppJs::or($G($o, 'sales_areas'), []) ?: []))), $total, $G($t, 'pending'), $G($t, 'transit'), $G($t, 'completed'), $G($t, 'rejected'),
                          AppJs::truthy($total) ? AppJs::round(AppJs::num($G($t, 'completed')) * 100 / AppJs::num($total)) : 0, $G($t, 'litres'), AppJs::or($G($t, 'taxable'), 0), AppJs::or($G($t, 'amount'), 0),
                          $G($t, 'completed_litres'), self::xDate($G($t, 'last')), self::xDate($G($t, 'oldest'))];
                foreach ((array)($G($o, 'by_sales_area') ?? []) as $d)
                    $det[] = [$G($g, 'label'), $G($o, 'label'), self::roName(AppJs::or($G($d, 'ro'), $G($o, 'region'), '')), $G($d, 'sales_area'), $G($d, 'total'), $G($d, 'pending'), $G($d, 'transit'), $G($d, 'completed'), $G($d, 'rejected'), $G($d, 'litres'), $G($d, 'completed_litres')];
                foreach ((array)(AppJs::or($G($o, 'orders'), []) ?: []) as $x) {
                    $items = (array)($G($x, 'items') ?? []);
                    $anyAmount = false;
                    foreach ($items as $i) if ($G($i, 'amount') !== null) $anyAmount = true;
                    $basis = AppJs::truthy($G($x, 'unpriced')) && !$anyAmount ? 'Not priced' : (AppJs::truthy($G($x, 'est')) ? 'List price (estimate)' : 'Fixed on order');
                    $st = self::RR_ST[AppJs::str($G($x, 'stage'))] ?? $G($x, 'stage');
                    $ord[] = [$G($o, 'label'), $G($x, 'ref'), self::xDate($G($x, 'date')), $G($x, 'type'), $st, $G($x, 'outlet'), $G($x, 'sap'), self::roName($G($x, 'ro')), $G($x, 'district'), $G($x, 'state'), $G($x, 'sales_area'),
                              $G($x, 'address'), $G($x, 'gstin'), $G($x, 'placed_by'), self::xDT($G($x, 'placed_at')), self::xDT($G($x, 'submitted_at')), $G($x, 'decided_by'), self::xDT($G($x, 'decided_at')), $G($x, 'comment'),
                              implode('; ', array_map(fn($i) => AppJs::str($G($i, 'item')) . ' × ' . AppJs::str($G($i, 'ea')) . ' EA', $items)), $G($x, 'ea'), $G($x, 'litres'), $G($x, 'taxable'), $G($x, 'gst_amount'), $G($x, 'total'), $basis,
                              $G($x, 'so_no'), AppJs::or($G($x, 'inv_no'), AppJs::truthy($G($x, 'tax_inv')) && $G($x, 'status') === 'approved' ? '(no number)' : ''), self::xDate($G($x, 'inv_date')), $G($x, 'inv_mode'),
                              self::xDT($G($x, 'receipt_at')), self::xDT($G($x, 'dispatch_at')), self::xDT($G($x, 'pod_at')), self::xDT($G($x, 'delivered_at')), $G($x, 'remarks')];
                    foreach ($items as $i) {
                        $amt = $G($i, 'amount');
                        $itm[] = [$G($o, 'label'), $G($x, 'ref'), self::xDate($G($x, 'date')), $st, $G($x, 'outlet'), $G($x, 'sap'), $G($x, 'district'), $G($i, 'item'), $G($i, 'ea'), $G($i, 'vol'),
                                  $G($i, 'rate') === null ? '' : $G($i, 'rate'), $amt === null ? '' : $amt, $G($i, 'gst') === null ? '' : $G($i, 'gst'), $G($i, 'gst_amount') === null ? '' : $G($i, 'gst_amount'),
                                  $amt === null ? '' : AppJs::round((AppJs::num($amt) + AppJs::num($G($i, 'gst_amount'))) * 100) / 100,
                                  $G($i, 'rate') === null ? 'Not priced' : (AppJs::truthy($G($i, 'est')) ? 'List price (estimate)' : 'Fixed on order')];
                    }
                }
            }
        }
        if (!$names) return null;
        $sheets = [
            'Regional Officers' => [$sum, [22, 13, 20, 22, 18, 18, 40, 10, 9, 10, 10, 9, 11, 10, 16, 16, 14, 12, 16]],
            'Orders' => [$ord, [22, 15, 12, 18, 12, 28, 11, 16, 14, 12, 18, 40, 18, 18, 17, 17, 18, 17, 30, 40, 9, 9, 14, 12, 14, 18, 16, 16, 13, 12, 17, 17, 17, 17, 25]],
            'Order items' => [$itm, [22, 15, 12, 12, 28, 11, 14, 22, 9, 9, 11, 14, 7, 11, 13, 18]],
            'By sales area' => [$det, [22, 22, 18, 26, 10, 9, 10, 10, 9, 10, 14]],
        ];
        $from = $D['from'] ?? ''; $to = $D['to'] ?? '';
        $period = AppJs::truthy($from) || AppJs::truthy($to) ? ' ' . AppJs::str(AppJs::or($from, 'start')) . ' to ' . AppJs::str(AppJs::or($to, 'today')) : '';
        $who = $only !== '' && count($names) === 1 ? AppJs::trim(preg_replace('/[\/:*?"<>|]/', '', AppJs::str($names[0]))) : '';
        return [self::book($sheets), ($who !== '' ? 'Regional Officer report - ' . $who : 'Regional Officer report') . $period . '.xlsx'];
    }

    /** A workbook like SheetJS aoa_to_sheet + writeFile makes: numbers, text (empty text is a cell), nothing for null, formulas (['f' => formula, 'v' => value]);
     *  column widths in characters. Also used for the FOC page's sheet format (app-orders.php). */
    public static function book(array $sheets): string {
        $xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' . "\n";
        $rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
        $type = 'application/vnd.openxmlformats-officedocument.spreadsheetml.';
        $files = []; $list = ''; $rels = ''; $over = ''; $n = 0;
        foreach ($sheets as $name => [$rows, $widths]) {
            $n++;
            $maxC = 0; $maxR = 0;
            $data = '';
            foreach ($rows as $r => $row) {
                $cells = '';
                foreach (array_values($row) as $c => $v) {
                    if ($v === null) continue;
                    $ref = misColName($c + 1) . ($r + 1);
                    $maxC = max($maxC, $c); $maxR = max($maxR, $r);
                    if (is_array($v)) $cells .= '<c r="' . $ref . '"><f>' . misX((string)$v['f']) . '</f><v>' . (is_int($v['v']) ? (string)$v['v'] : AppJs::numStr((float)$v['v'])) . '</v></c>';
                    elseif (is_bool($v)) $cells .= '<c r="' . $ref . '" t="b"><v>' . ($v ? 1 : 0) . '</v></c>';
                    elseif (is_int($v) || is_float($v)) $cells .= '<c r="' . $ref . '"><v>' . (is_int($v) ? (string)$v : AppJs::numStr($v)) . '</v></c>';
                    else $cells .= '<c r="' . $ref . '" t="inlineStr"><is><t xml:space="preserve">' . misX(AppJs::str($v)) . '</t></is></c>';
                }
                if ($cells !== '') $data .= '<row r="' . ($r + 1) . '">' . $cells . '</row>';   // SheetJS writes no empty rows
            }
            $cols = '';
            foreach ($widths as $i => $w) $cols .= '<col min="' . ($i + 1) . '" max="' . ($i + 1) . '" width="' . ($w + 0.83203125) . '" customWidth="1"/>';
            $dim = 'A1:' . misColName($maxC + 1) . ($maxR + 1);
            $files["xl/worksheets/sheet$n.xml"] = $xml . '<worksheet xmlns="' . MIS_NS . '" xmlns:r="' . $rel . '"><dimension ref="' . $dim . '"/><cols>' . $cols . '</cols><sheetData>' . $data . '</sheetData></worksheet>';
            $list .= '<sheet name="' . misX($name) . '" sheetId="' . $n . '" r:id="rId' . $n . '"/>';
            $rels .= '<Relationship Id="rId' . $n . '" Type="' . $rel . '/worksheet" Target="worksheets/sheet' . $n . '.xml"/>';
            $over .= '<Override PartName="/xl/worksheets/sheet' . $n . '.xml" ContentType="' . $type . 'worksheet+xml"/>';
        }
        $files['[Content_Types].xml'] = $xml . '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
            . '<Override PartName="/xl/workbook.xml" ContentType="' . $type . 'sheet.main+xml"/>' . $over . '</Types>';
        $files['_rels/.rels'] = $xml . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="' . $rel . '/officeDocument" Target="xl/workbook.xml"/></Relationships>';
        $files['xl/workbook.xml'] = $xml . '<workbook xmlns="' . MIS_NS . '" xmlns:r="' . $rel . '"><sheets>' . $list . '</sheets></workbook>';
        $files['xl/_rels/workbook.xml.rels'] = $xml . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' . $rels . '</Relationships>';
        return misZipWrite($files);
    }
}
