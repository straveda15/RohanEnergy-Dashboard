<?php
/**
 * Mobile app: the MIS page's "Upload Excel", read on the server exactly as mis.js reads the file in the browser (readWorkbook: which sheet, the
 * heading row, dates, numbers, litres from the pack size, the lines left out), with the texts of the web's upload window. The app shows them and
 * then sends the rows to mis.php "import", as the web does. Nothing is saved here.
 *   mis.php read_upload  (multipart: file, csrf)  -> {file, sheet, sheets, rows, skipped, ea, lt, dmin, dmax, months, missing, view: the window's texts}
 * KEEP IN STEP WITH mis.js. tools/admin_compare/mis_compare.py checks the answers against the web's own code.
 */

require_once __DIR__ . '/app-js.php';
require_once __DIR__ . '/app-sheet.php';

final class AppMisUpload {
    public const MAX_ROWS = 30000;
    public const MAX_BYTES = 15 * 1024 * 1024;
    private const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    /** how the headings are recognised (in this order; one heading serves one column) */
    private const HEAD = [['t', '/sale\s*type/'], ['d', '/^date/'], ['s', '/sap|ro\s*code|customer\s*code/'], ['o', '/outlet|bazaar|customer\s*name|^name/'], ['l', '/location|address/'],
        ['di', '/district/'], ['st', '/^state/'], ['sa', '/sales\s*area/'], ['ro', '/regional\s*office|^ro$|^region/'], ['z', '/^zone/'], ['i', '/item/'],
        ['e', '/volume\s*in\s*ea|^ea$|\bea\b|quantity|^qty/'], ['v', '/litre|liter|volume\s*in\s*l\b/']];
    public const NAME = ['d' => 'Date', 't' => 'Sale Type', 'o' => 'Retail Outlet Name', 's' => 'SAP Code', 'l' => 'Location', 'di' => 'District', 'st' => 'State', 'sa' => 'Sales Area',
        'ro' => 'Regional Office', 'z' => 'Zone', 'i' => 'Item Name', 'e' => 'Volume in EA', 'v' => 'Volume in Litres'];
    private const STD = ['d', 't', 'o', 's', 'l', 'di', 'st', 'sa', 'ro', 'z', 'i', 'e', 'v'];
    private const UP_MON = ['jan' => 1, 'feb' => 2, 'mar' => 3, 'apr' => 4, 'may' => 5, 'jun' => 6, 'jul' => 7, 'aug' => 8, 'sep' => 9, 'oct' => 10, 'nov' => 11, 'dec' => 12];

    /** String(v) of a cell value */
    private static function str($v): string { return AppJs::str($v); }
    /** mis.js fmt: Number(v).toLocaleString('en-IN', {maximumFractionDigits: 2}), '' for nothing */
    public static function fmt($v): string { return $v === null || $v === '' ? '' : AppJs::localeIN(AppJs::num($v), 0, 2); }
    private static function p2($n): string { return str_pad((string)$n, 2, '0', STR_PAD_LEFT); }
    public static function dShow(string $d): string { return $d !== '' ? substr($d, 8, 2) . '/' . substr($d, 5, 2) . '/' . substr($d, 0, 4) : ''; }
    public static function mShow(string $m): string { return (self::MON[(int)substr($m, 5, 2) - 1] ?? 'undefined') . '-' . substr($m, 2, 2); }
    /** hk: a heading made comparable */
    private static function hk($v): string {
        $s = mb_strtolower($v === null ? '' : self::str($v), 'UTF-8');
        $s = preg_replace('/(?:\x{00A0}|' . AppJs::WS . ')+/u', ' ', $s);
        $s = preg_replace('/[^a-z0-9 ]/u', ' ', $s);
        return AppJs::trim(preg_replace('/\s+/', ' ', $s));
    }
    /** upDate: 'YYYY-MM-DD' or '' */
    private static function upDate($v): string {
        if ($v === null || $v === '') return '';
        if (is_float($v) || is_int($v)) {
            if ($v < 30000 || $v > 80000) return '';
            $ms = AppJs::round(($v - 25569) * 86400000);
            return gmdate('Y-m-d', (int)floor($ms / 86400000) * 86400);
        }
        $s = AppJs::trim(self::str($v));
        if (preg_match('/^([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})/', $s, $m)) return $m[1] . '-' . self::p2($m[2]) . '-' . self::p2($m[3]);
        if (preg_match('/^([0-9]{1,2})[\/.\-]([0-9]{1,2})[\/.\-]([0-9]{4}|[0-9]{2})$/', $s, $m)) return (strlen($m[3]) === 2 ? '20' . $m[3] : $m[3]) . '-' . self::p2($m[2]) . '-' . self::p2($m[1]);
        if (preg_match('/^([0-9]{1,2})[ \-]([A-Za-z]{3})[a-z]*[ ,\-]+([0-9]{4}|[0-9]{2})$/', $s, $m) && isset(self::UP_MON[strtolower($m[2])]))
            return (strlen($m[3]) === 2 ? '20' . $m[3] : $m[3]) . '-' . self::p2(self::UP_MON[strtolower($m[2])]) . '-' . self::p2($m[1]);
        return '';
    }
    /** upNum */
    private static function upNum($v) {
        if ($v === null || $v === '') return null;
        if (is_float($v) || is_int($v)) return is_finite((float)$v) ? $v : null;
        $t = self::str($v);
        $n = AppJs::number(AppJs::trim(str_replace(',', '', $t)));
        return is_finite($n) && AppJs::trim($t) !== '' ? AppJs::json($n) : null;
    }
    /** upTxt */
    private static function upTxt($v): ?string {
        if ($v === null) return null;
        if (is_float($v) || is_int($v)) return AppJs::numStr((float)$v);
        $s = preg_replace('/[\x{0000}-\x{0008}\x{000B}\x{000C}\x{000E}-\x{001F}]/u', '', self::str($v)) ?? self::str($v);
        return AppJs::trim($s) === '' ? null : $s;
    }
    /** upHeader: the heading row (of the first 15) that names the most fields */
    private static function header(array $aoa): array {
        $best = ['h' => -1, 'col' => [], 'n' => 0];
        for ($i = 0; $i < min(count($aoa), 15); $i++) {
            $col = []; $used = [];
            foreach ($aoa[$i] ?? [] as $ci => $c) {
                $k = self::hk($c);
                if ($k === '') continue;
                foreach (self::HEAD as [$key, $re]) {
                    if (!isset($col[$key]) && !isset($used[$ci]) && preg_match($re, $k)) { $col[$key] = $ci; $used[$ci] = true; break; }
                }
            }
            $n = count($col);
            if ($n > $best['n']) $best = ['h' => $i, 'col' => $col, 'n' => $n];
        }
        return $best;
    }

    /** readWorkbook(file): the answer, or ['error' => the web's message] */
    public static function read(string $bytes, string $name, int $size): array {
        if (!preg_match('/\.(xlsx|xls|csv)$/i', $name)) return ['error' => 'Please choose an Excel file (.xlsx).'];
        if ($size > self::MAX_BYTES) return ['error' => 'This file is larger than 15 MB. Please check that it is the MIS workbook.'];
        try { $book = AppSheet::book($bytes); }
        catch (Throwable $e) { return ['error' => 'This file could not be read as an Excel workbook.']; }
        $pick = null;
        foreach ($book['names'] as $si => $sn) {
            $ws = $book['sheets'][$si] ?? null;
            if ($ws === null || ($ws['ref'] ?? '') === '') continue;
            // sheet_to_json(ws, {header: 1, raw: true, defval: null, blankrows: false})
            $aoa = array_values(array_filter(AppSheet::rows($ws, $book, true, null), fn($r) => array_filter($r, fn($c) => $c !== null) !== []));
            $hd = self::header($aoa);
            $named = (bool)preg_match('/secondary|ro[_ ]?bzr/i', $sn);
            $score = $hd['n'] + ($named ? 5 : 0);
            if ($hd['n'] >= 5 && (!$pick || $score > $pick['score'])) $pick = ['name' => (string)$sn, 'aoa' => $aoa, 'hd' => $hd, 'score' => $score];
        }
        if (!$pick) return ['error' => 'No sheet with the MIS columns (Date, Retail Outlet Name, SAP Code, Sales Area, Regional Office, Zone, Item Name, Volume in EA …) was found in this file.'];
        $aoa = $pick['aoa']; $col = $pick['hd']['col'];
        $rows = []; $skipped = []; $ea = 0; $lt = 0; $dmin = ''; $dmax = ''; $months = [];
        for ($i = $pick['hd']['h'] + 1; $i < count($aoa); $i++) {
            $a = $aoa[$i] ?? [];
            if (!array_filter($a, fn($c) => $c !== null && AppJs::trim(self::str($c)) !== '')) continue;
            $get = fn($k) => isset($col[$k]) ? ($a[$col[$k]] ?? null) : null;
            $d = self::upDate($get('d'));
            if ($d === '') { $skipped[] = $i + 1; continue; }
            $r = ['d' => $d];
            foreach (['t', 'o', 'l', 'di', 'st', 'sa', 'ro', 'z', 'i'] as $k) $r[$k] = self::upTxt($get($k));
            $sap = $get('s');
            $r['s'] = (is_float($sap) || is_int($sap)) && AppJs::isInt((float)$sap) ? AppJs::numStr((float)$sap) : self::upTxt($sap);
            $r['e'] = self::upNum($get('e')); $r['v'] = self::upNum($get('v'));
            foreach (['e', 'v'] as $k) if ($r[$k] !== null) $r[$k] = AppJs::json((float)$r[$k]);   // a whole number as an int (as JSON.stringify writes it)
            if ($r['v'] === null && $r['e'] !== null) {   // litres = EA x the pack size in the item name (1X5L = 5, else 20)
                $pl = 20;
                if (preg_match_all('/([0-9]{1,3})' . AppJs::WS . '*L(?:TR|TRS|ITRE|ITRES)?(?![A-Za-z0-9_])/iu', $r['i'] ?? '', $pm)) $pl = (int)AppJs::parseInt($pm[0][count($pm[0]) - 1]);
                $r['v'] = AppJs::json(AppJs::round($r['e'] * ($pl >= 1 && $pl <= 200 ? $pl : 20) * 100) / 100);
            }
            if ($r['o'] === null && $r['s'] === null && $r['e'] === null && $r['v'] === null) { $skipped[] = $i + 1; continue; }
            $rows[] = $r;
            $ea = $ea + (AppJs::truthy($r['e']) ? $r['e'] : 0); $lt = $lt + (AppJs::truthy($r['v']) ? $r['v'] : 0);
            if ($dmin === '' || strcmp($d, $dmin) < 0) $dmin = $d;
            if ($dmax === '' || strcmp($d, $dmax) > 0) $dmax = $d;
            $m = substr($d, 0, 7); $months[$m] = ($months[$m] ?? 0) + 1;
        }
        if (!$rows) return ['error' => 'The sheet "' . $pick['name'] . '" has no rows with a valid date. Dates must be real Excel dates or look like 31/10/2026.'];
        if (count($rows) > self::MAX_ROWS) return ['error' => 'The file has more than ' . self::fmt(self::MAX_ROWS) . ' rows.'];
        $missing = array_values(array_filter(self::STD, fn($k) => !isset($col[$k])));
        return ['file' => $name, 'sheet' => $pick['name'], 'sheets' => count($book['names']), 'rows' => $rows, 'skipped' => $skipped, 'ea' => AppJs::json((float)$ea), 'lt' => AppJs::json((float)$lt),
            'dmin' => $dmin, 'dmax' => $dmax, 'months' => (object)$months, 'missing' => $missing];
    }

    /** the texts of the web's upload window (startUpload): cur = the rows the MIS has now (for this account), adm = may replace the whole MIS */
    public static function view(array $u, int $cur, bool $adm): array {
        $months = (array)$u['months']; ksort($months, SORT_STRING);
        $n = count($u['rows']); $sk = $u['skipped'];
        $modes = [];
        if ($adm) $modes[] = ['value' => 'replace', 'title' => 'Replace all data', 'text' => 'the MIS becomes exactly this file (the ' . self::fmt($cur) . ' rows it has now are removed).', 'checked' => true];
        $modes[] = ['value' => 'append', 'title' => 'Add to the current data', 'text' => 'keep the current rows and add these ' . self::fmt($n) . ' rows.' . ($adm ? '' : ' Only the rows of your own zone / regions are added; the others are left out.'), 'checked' => !$adm];
        return [
            'summary' => [['value' => self::fmt($n), 'label' => 'rows found'], ['value' => self::fmt($u['ea']), 'label' => 'EA'], ['value' => self::fmt($u['lt']), 'label' => 'litres'],
                ['value' => self::dShow($u['dmin']) . ' – ' . self::dShow($u['dmax']), 'label' => 'dates']],
            'info' => 'Sheet ' . $u['sheet'] . ($u['sheets'] > 1 ? ' (of ' . $u['sheets'] . ' sheets)' : '') . ' · rows per month: ' . implode(' · ', array_map(fn($m) => self::mShow((string)$m) . ' (' . self::fmt($months[$m]) . ')', array_keys($months))),
            'skipped_note' => $sk ? self::fmt(count($sk)) . ' line' . (count($sk) === 1 ? ' was' : 's were') . ' left out because they have no valid date (e.g. totals or empty lines): row' . (count($sk) === 1 ? '' : 's') . ' '
                . implode(', ', array_slice($sk, 0, 8)) . (count($sk) > 8 ? ' …' : '') . '.' : null,
            'missing_note' => $u['missing'] ? 'Column not found in the file (left empty): ' . implode(', ', array_map(fn($k) => self::NAME[$k], $u['missing'])) . '.' : null,
            'preview_head' => ['Date', 'Outlet', 'SAP Code', 'Item', 'EA', 'Litres'],
            'preview' => array_map(fn($r) => [self::dShow($r['d']), (string)($r['o'] ?? ''), (string)($r['s'] ?? ''), str_replace("\u{00A0}", ' ', (string)($r['i'] ?? '')), self::fmt($r['e']), self::fmt($r['v'])], array_slice($u['rows'], 0, 6)),
            'modes' => $modes,
            'note' => 'The Region Wise, SA Wise and State wise sheets, the Dashboard and Raw Data all follow at once. Orders approved from now on are added by themselves, as before.',
            'button' => 'Import ' . self::fmt($n) . ' rows',
            'replace_confirm' => 'All current MIS rows will be replaced by the ' . self::fmt($n) . ' rows of "' . $u['file'] . '". The Dashboard and Raw Data change with it. This cannot be undone.',
        ];
    }
}
