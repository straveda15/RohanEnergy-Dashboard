<?php
declare(strict_types=1);
/*
 * AppSsf: the text a spreadsheet cell shows, worked out as the web's SheetJS 0.18.5 does it (its "SSF" number-format code,
 * xlsx.mini.min.js). The web reads officer lists with sheet_to_json(..., {raw: false}): every cell becomes the text Excel
 * would show (its number format applied), so the app's reader must turn numbers into the very same text, quirks included
 * (a 12-digit mobile number in a "General" cell reads as "9.19877E+11", as on the web).
 *
 * A line-by-line copy of SheetJS: SSF_format (format), choose_fmt, eval_fmt, write_num (int and float), the date parts and
 * General. JavaScript number semantics come from AppJs. Where SheetJS throws ("unsupported format"), callers fall back to
 * General, as SheetJS does when it reads a cell.
 */

require_once __DIR__ . '/app-js.php';

final class AppSsfError extends RuntimeException {}

final class AppSsf {
    /** SheetJS's built-in format table (SSF_init_table) */
    public const TABLE = [0 => 'General', 1 => '0', 2 => '0.00', 3 => '#,##0', 4 => '#,##0.00', 9 => '0%', 10 => '0.00%', 11 => '0.00E+00', 12 => '# ?/?', 13 => '# ??/??',
        14 => 'm/d/yy', 15 => 'd-mmm-yy', 16 => 'd-mmm', 17 => 'mmm-yy', 18 => 'h:mm AM/PM', 19 => 'h:mm:ss AM/PM', 20 => 'h:mm', 21 => 'h:mm:ss', 22 => 'm/d/yy h:mm',
        37 => '#,##0 ;(#,##0)', 38 => '#,##0 ;[Red](#,##0)', 39 => '#,##0.00;(#,##0.00)', 40 => '#,##0.00;[Red](#,##0.00)', 45 => 'mm:ss', 46 => '[h]:mm:ss', 47 => 'mmss.0',
        48 => '##0.0E+0', 49 => '@', 56 => '"上午/下午 "hh"時"mm"分"ss"秒 "'];
    /** the formats Excel implies for ids it does not write out (SheetJS DEF_FORMATS / je): loaded into the table when a cell uses one */
    public const IMPLIED = [5 => '"$"#,##0_);\\("$"#,##0\\)', 6 => '"$"#,##0_);[Red]\\("$"#,##0\\)', 7 => '"$"#,##0.00_);\\("$"#,##0.00\\)', 8 => '"$"#,##0.00_);[Red]\\("$"#,##0.00\\)',
        23 => 'General', 24 => 'General', 25 => 'General', 26 => 'General', 27 => 'm/d/yy', 28 => 'm/d/yy', 29 => 'm/d/yy', 30 => 'm/d/yy', 31 => 'm/d/yy',
        32 => 'h:mm:ss', 33 => 'h:mm:ss', 34 => 'h:mm:ss', 35 => 'h:mm:ss', 36 => 'm/d/yy',
        41 => '_(* #,##0_);_(* (#,##0);_(* "-"_);_(@_)', 42 => '_("$"* #,##0_);_("$"* (#,##0);_("$"* "-"_);_(@_)',
        43 => '_(* #,##0.00_);_(* (#,##0.00);_(* "-"??_);_(@_)', 44 => '_("$"* #,##0.00_);_("$"* (#,##0.00);_("$"* "-"??_);_(@_)',
        50 => 'm/d/yy', 51 => 'm/d/yy', 52 => 'm/d/yy', 53 => 'm/d/yy', 54 => 'm/d/yy', 55 => 'm/d/yy', 56 => 'm/d/yy', 57 => 'm/d/yy', 58 => 'm/d/yy',
        59 => '0', 60 => '0.00', 61 => '#,##0', 62 => '#,##0.00', 63 => '"$"#,##0_);\\("$"#,##0\\)', 64 => '"$"#,##0_);[Red]\\("$"#,##0\\)',
        65 => '"$"#,##0.00_);\\("$"#,##0.00\\)', 66 => '"$"#,##0.00_);[Red]\\("$"#,##0.00\\)', 67 => '0%', 68 => '0.00%', 69 => '# ?/?', 70 => '# ??/??', 71 => 'm/d/yy', 72 => 'm/d/yy',
        73 => 'd-mmm-yy', 74 => 'd-mmm', 75 => 'mmm-yy', 76 => 'h:mm', 77 => 'h:mm:ss', 78 => 'm/d/yy h:mm', 79 => 'mm:ss', 80 => '[h]:mm:ss', 81 => 'mmss.0'];
    private const DAYS = [['Sun', 'Sunday'], ['Mon', 'Monday'], ['Tue', 'Tuesday'], ['Wed', 'Wednesday'], ['Thu', 'Thursday'], ['Fri', 'Friday'], ['Sat', 'Saturday']];
    private const MONTHS = [['J', 'Jan', 'January'], ['F', 'Feb', 'February'], ['M', 'Mar', 'March'], ['A', 'Apr', 'April'], ['M', 'May', 'May'], ['J', 'Jun', 'June'],
        ['J', 'Jul', 'July'], ['A', 'Aug', 'August'], ['S', 'Sep', 'September'], ['O', 'Oct', 'October'], ['N', 'Nov', 'November'], ['D', 'Dec', 'December']];

    /**
     * The text SheetJS gives a cell when it reads it (safe_format): $id is the cell's number format id, $table the workbook's
     * format table (SheetJS's global table after the file's styles were loaded; an id the table lacks is filled in, as SheetJS
     * does). $v: float, string or bool. Never throws: where SheetJS fails, the web shows General, and so does this.
     */
    public static function cellText(int $id, $v, array &$table): string {
        try {
            if (!isset($table[$id])) $table[$id] = self::IMPLIED[$id] ?? 'General';
            if ($id === 0) return self::general($v);
            return self::format($table[$id], $v);
        } catch (Throwable $e) {
            return self::general($v);
        }
    }

    /** SSF_format(fmt, v) for a format string (throws AppSsfError where SheetJS throws) */
    public static function format(string $fmt, $v): string {
        if (self::isGeneral($fmt, 0)) return self::general($v);
        [$a, $sect] = self::choose($fmt, $v);
        if (self::isGeneral($sect, 0)) return self::general($v);
        if ($v === true) $v = 'TRUE'; elseif ($v === false) $v = 'FALSE'; elseif ($v === '' || $v === null) return '';
        return self::evalFmt($sect, $v, $a);
    }

    /** SSF_isgeneral: the format starts with "General" (any case) */
    private static function isGeneral(string $e, int $r): bool { return strlen($e) >= 7 + $r && strtolower(substr($e, $r, 7)) === 'general'; }

    /** General (SSF_general) */
    public static function general($v): string {
        if (is_string($v)) return $v;
        if (is_bool($v)) return $v ? 'TRUE' : 'FALSE';
        if ($v === null) return '';
        $v = (float)$v;
        return AppJs::isInt32($v) ? AppJs::numStr($v) : self::generalNum($v);
    }
    /** SSF_general_num */
    private static function generalNum(float $e): string {
        if (is_nan($e)) return 'NAN';
        if (is_infinite($e)) return $e > 0 ? 'INFINITY' : '-INFINITY';
        $r = $e == 0.0 ? -INF : floor(log(abs($e)) * M_LOG10E);
        if ($r >= -4 && $r <= -1) $t = AppJs::toPrecision($e, (int)(10 + $r));
        elseif (abs($r) <= 9) $t = self::gnLarge($e);
        elseif ($r == 10) $t = substr(AppJs::toFixed($e, 10), 0, 12);
        else $t = self::gnSmall($e);
        return self::stripDec(self::stripExp(strtoupper($t)));
    }
    private static function gnLarge(float $e): string {
        $r = $e < 0 ? 12 : 11;
        $t = self::stripDec(AppJs::toFixed($e, 12));
        if (strlen($t) <= $r) return $t;
        $t = AppJs::toPrecision($e, 10);
        if (strlen($t) <= $r) return $t;
        return AppJs::toExponential($e, 5);
    }
    private static function gnSmall(float $e): string {
        $r = self::stripDec(AppJs::toFixed($e, 11));
        return strlen($r) > ($e < 0 ? 12 : 11) || $r === '0' || $r === '-0' ? AppJs::toPrecision($e, 6) : $r;
    }
    private static function stripDec(string $e): string { return strpos($e, '.') === false ? $e : preg_replace('/(?:\.0*|(\.\d*[1-9])0+)$/', '$1', $e); }
    private static function stripExp(string $e): string {
        if (strpos($e, 'E') === false) return $e;
        return preg_replace('/(E[+-])(\d)$/', '${1}0$2', preg_replace('/(?:\.0*|(\.\d*[1-9])0+)[Ee]/', '$1E', $e, 1), 1);
    }

    /* ── choose_fmt: which section of the format applies ── */
    private static function sections(string $e): array {
        $r = []; $t = false; $n = 0; $len = strlen($e);
        for ($a = 0; $a < $len; ++$a) {
            switch ($e[$a]) {
                case '"': $t = !$t; break;
                case '_': case '*': case '\\': ++$a; break;
                case ';': $r[] = substr($e, $n, $a - $n); $n = $a + 1; break;
            }
        }
        $r[] = (string)substr($e, $n);
        if ($t) throw new AppSsfError('Format |' . $e . '| unterminated string ');
        return $r;
    }
    private static function choose(string $e, $r): array {
        $t = self::sections($e);
        $a = count($t);
        $n = strpos($t[$a - 1], '@'); $n = $n === false ? -1 : $n;
        if ($a < 4 && $n > -1) --$a;
        if (count($t) > 4) throw new AppSsfError('cannot find right format');
        if (!is_float($r) && !is_int($r)) return [4, count($t) === 4 || $n > -1 ? $t[count($t) - 1] : '@'];
        switch (count($t)) {
            case 1: $t = $n > -1 ? ['General', 'General', 'General', $t[0]] : [$t[0], $t[0], $t[0], '@']; break;
            case 2: $t = $n > -1 ? [$t[0], $t[0], $t[0], $t[1]] : [$t[0], $t[1], $t[0], '@']; break;
            case 3: $t = $n > -1 ? [$t[0], $t[1], $t[0], $t[2]] : [$t[0], $t[1], $t[2], '@']; break;
        }
        $i = $r > 0 ? $t[0] : ($r < 0 ? $t[1] : $t[2]);
        if (strpos($t[0], '[') === false && strpos($t[1], '[') === false) return [$a, $i];
        if (preg_match('/\[[=<>]/', $t[0]) || preg_match('/\[[=<>]/', $t[1])) {
            $cond = '/\[(=|>[=]?|<[>=]?)(-?\d+(?:\.\d*)?)\]/';
            $s = preg_match($cond, $t[0], $sm) ? $sm : null;
            $l = preg_match($cond, $t[1], $lm) ? $lm : null;
            return self::cond($r, $s) ? [$a, $t[0]] : (self::cond($r, $l) ? [$a, $t[1]] : [$a, $t[$s !== null && $l !== null ? 2 : 1]]);
        }
        return [$a, $i];
    }
    private static function cond($e, ?array $r): bool {
        if ($r === null) return false;
        $t = (float)$r[2];
        switch ($r[1]) {
            case '=': return $e == $t;
            case '>': return $e > $t;
            case '<': return $e < $t;
            case '<>': return $e != $t;
            case '>=': return $e >= $t;
            case '<=': return $e <= $t;
        }
        return false;
    }

    /** SSF_is_date (fmt_is_date) */
    public static function isDate(string $fmt): bool {
        $e = mb_str_split($fmt, 1, 'UTF-8'); $len = count($e); $r = 0;
        $at = fn(int $i): string => $e[$i] ?? '';
        while ($r < $len) {
            $t = $e[$r];
            switch ($t) {
                case 'G': if (self::isGeneral(implode('', array_slice($e, $r, 7)), 0)) $r += 6; $r++; break;
                case '"': for (; ($at(++$r)) !== '"' && $r < $len;) {} ++$r; break;
                case '\\': $r += 2; break;
                case '_': $r += 2; break;
                case '@': ++$r; break;
                case 'B': case 'b': if ($at($r + 1) === '1' || $at($r + 1) === '2') return true; return true;   // (falls into the date letters)
                case 'M': case 'D': case 'Y': case 'H': case 'S': case 'E': case 'm': case 'd': case 'y': case 'h': case 's': case 'e': case 'g': return true;
                case 'A': case 'a': case '上':
                    if (mb_strtoupper(implode('', array_slice($e, $r, 3))) === 'A/P') return true;
                    if (mb_strtoupper(implode('', array_slice($e, $r, 5))) === 'AM/PM') return true;
                    if (implode('', array_slice($e, $r, 5)) === '上午/下午') return true;
                    ++$r; break;
                case '[':
                    $a = $t;
                    while ($at($r++) !== ']' && $r < $len) $a .= $at($r);
                    if (preg_match('/\[[HhMmSs\x{0E0A}\x{0E19}\x{0E17}]*\]/u', $a)) return true;
                    break;
                case '.': case '0': case '#':
                    while ($r < $len) {
                        $t = $at(++$r);
                        if ($t === '' || strpos('0#?.,E+-%', $t) !== false) continue;
                        if ($t === '\\' && $at($r + 1) === '-' && ($at($r + 2) === '' || strpos('0#', $at($r + 2)) !== false)) continue;
                        break;
                    }
                    break;
                case '?': while ($at(++$r) === $t) {} break;
                case '*': ++$r; if ($at($r) === ' ' || $at($r) === '*') ++$r; break;
                case '(': case ')': ++$r; break;
                case '1': case '2': case '3': case '4': case '5': case '6': case '7': case '8': case '9':
                    while ($r < $len && (($c = $at(++$r)) === '' || strpos('0123456789', $c) !== false)) {}
                    break;
                default: ++$r; break;
            }
        }
        return false;
    }

    /* ── SSF_parse_date_code ── */
    private static function dateCode(float $e, bool $b2 = false): ?array {
        if ($e > 2958465 || $e < 0) return null;
        $a = (int)$e;   // e|0 (0 <= e <= 2958465)
        $n = (int)floor(86400 * ($e - $a));
        $l = ['D' => $a, 'T' => $n, 'u' => 86400 * ($e - $a) - $n, 'y' => 0, 'm' => 0, 'd' => 0, 'H' => 0, 'M' => 0, 'S' => 0, 'q' => 0];
        if (abs($l['u']) < 1e-6) $l['u'] = 0;
        if ($l['u'] > .9999) { $l['u'] = 0; if (++$n == 86400) { $l['T'] = $n = 0; ++$a; ++$l['D']; } }
        if ($a === 60) { $s = $b2 ? [1317, 10, 29] : [1900, 2, 29]; $i = 3; }
        elseif ($a === 0) { $s = $b2 ? [1317, 8, 29] : [1900, 1, 0]; $i = 6; }
        else {
            if ($a > 60) --$a;
            $ts = gmmktime(0, 0, 0, 1, $a, 1900);   // new Date(1900, 0, 1) + (a - 1) days
            $s = [(int)gmdate('Y', $ts), (int)gmdate('n', $ts), (int)gmdate('j', $ts)];
            $i = (int)gmdate('w', $ts);
            if ($a < 60) $i = ($i + 6) % 7;
            if ($b2) { $s[0] -= 581; $i = (int)gmdate('w', $ts); $i = ($i + 6) % 7; }   // SSF_fix_hijri: (a Date before 1970 is "< 60")
        }
        $l['y'] = $s[0]; $l['m'] = $s[1]; $l['d'] = $s[2];
        $l['S'] = $n % 60; $n = intdiv($n, 60);
        $l['M'] = $n % 60; $n = intdiv($n, 60);
        $l['H'] = $n;
        $l['q'] = $i;
        return $l;
    }
    /** SSF_write_date: one date part */
    private static function datePart(int $e, string $r, array &$t, int $a): string {
        $l = $t['y']; $o = 0; $c = 0;
        switch ($e) {
            case 98: $l = $t['y'] + 543;   // b: Buddhist year, then as y
            // no break
            case 121:
                if (strlen($r) <= 2) { $o = $l % 100; $c = 2; } else { $o = $l % 10000; $c = 4; }
                break;
            case 109:
                switch (strlen($r)) {
                    case 1: case 2: $o = $t['m']; $c = strlen($r); break;
                    case 3: return self::MONTHS[$t['m'] - 1][1];
                    case 5: return self::MONTHS[$t['m'] - 1][0];
                    default: return self::MONTHS[$t['m'] - 1][2];
                }
                break;
            case 100:
                switch (strlen($r)) {
                    case 1: case 2: $o = $t['d']; $c = strlen($r); break;
                    case 3: return self::DAYS[$t['q']][0];
                    default: return self::DAYS[$t['q']][1];
                }
                break;
            case 104:
                if (strlen($r) > 2) throw new AppSsfError('bad hour format: ' . $r);
                $o = 1 + ($t['H'] + 11) % 12; $c = strlen($r); break;
            case 72:
                if (strlen($r) > 2) throw new AppSsfError('bad hour format: ' . $r);
                $o = $t['H']; $c = strlen($r); break;
            case 77:
                if (strlen($r) > 2) throw new AppSsfError('bad minute format: ' . $r);
                $o = $t['M']; $c = strlen($r); break;
            case 115:
                if ($r !== 's' && $r !== 'ss' && $r !== '.0' && $r !== '.00' && $r !== '.000') throw new AppSsfError('bad second format: ' . $r);
                if ($t['u'] == 0 && ($r === 's' || $r === 'ss')) return self::pad0($t['S'], strlen($r));
                $s = $a >= 2 ? ($a === 3 ? 1000 : 100) : ($a === 1 ? 10 : 1);
                $i = AppJs::round($s * ($t['S'] + $t['u']));
                if ($i >= 60 * $s) $i = 0;
                if ($r === 's') return $i == 0 ? '0' : AppJs::numStr($i / $s);
                $n = self::pad0($i, 2 + $a);
                if ($r === 'ss') return substr($n, 0, 2);
                return '.' . substr($n, 2, strlen($r) - 1);
            case 90:
                switch ($r) {
                    case '[h]': case '[hh]': $o = $t['D'] * 24 + $t['H']; break;
                    case '[m]': case '[mm]': $o = ($t['D'] * 24 + $t['H']) * 60 + $t['M']; break;
                    case '[s]': case '[ss]': $o = (($t['D'] * 24 + $t['H']) * 60 + $t['M']) * 60 + AppJs::round($t['S'] + $t['u']); break;
                    default: throw new AppSsfError('bad abstime format: ' . $r);
                }
                $c = strlen($r) === 3 ? 1 : 2;
                break;
            case 101: $o = $l; $c = 1; break;
        }
        return $c > 0 ? self::pad0($o, $c) : '';
    }

    /* ── eval_fmt: one section of a format, applied to a value ── */
    private static function evalFmt(string $fmt, $r, int $a): string {
        $e = mb_str_split($fmt, 1, 'UTF-8'); $len = count($e);
        $at = fn(int $i): string => $e[$i] ?? '';
        $sub = fn(int $i, int $n): string => implode('', array_slice($e, $i, $n));
        $isNum = is_float($r) || is_int($r);
        if ($isNum) $r = (float)$r;
        $n = []; $i = ''; $s = 0; $l = ''; $o = 't'; $c = null; $h = 'H';
        $code = function (bool $b2 = false) use (&$r, $isNum) {
            if (!$isNum) throw new AppSsfError('a date part on text');
            return self::dateCode($r, $b2);
        };
        while ($s < $len) {
            $l = $e[$s];
            switch ($l) {
                case 'G':
                    if (!self::isGeneral($sub($s, 7), 0)) throw new AppSsfError('unrecognized character ' . $l);
                    $n[] = ['t' => 'G', 'v' => 'General']; $s += 7; break;
                case '"':
                    for ($i = ''; ($u = $at(++$s)) !== '"' && $s < $len;) $i .= $u;
                    $n[] = ['t' => 't', 'v' => $i]; ++$s; break;
                case '\\':
                    $p = $at(++$s); $n[] = ['t' => ($p === '(' || $p === ')') ? $p : 't', 'v' => $p]; ++$s; break;
                case '_': $n[] = ['t' => 't', 'v' => ' ']; $s += 2; break;
                case '@': $n[] = ['t' => 'T', 'v' => $isNum ? AppJs::numStr($r) : $r]; ++$s; break;
                case 'B': case 'b':
                    if ($at($s + 1) === '1' || $at($s + 1) === '2') {
                        if ($c === null) { $c = $code($at($s + 1) === '2'); if ($c === null) return ''; }
                        $n[] = ['t' => 'X', 'v' => $sub($s, 2)]; $o = $l; $s += 2; break;
                    }
                    // no break: a lone b is a date letter
                case 'M': case 'D': case 'Y': case 'H': case 'S': case 'E':
                    $l = strtolower($l);
                    // no break
                case 'm': case 'd': case 'y': case 'h': case 's': case 'e': case 'g':
                    if ($isNum && $r < 0) return '';
                    if ($c === null) { $c = $code(); if ($c === null) return ''; }
                    $i = $l;
                    while (++$s < $len && mb_strtolower($e[$s]) === $l) $i .= $l;
                    if ($l === 'm' && strtolower($o) === 'h') $l = 'M';
                    if ($l === 'h') $l = $h;
                    $n[] = ['t' => $l, 'v' => $i]; $o = $l;
                    break;
                case 'A': case 'a': case '上':
                    $m = ['t' => $l, 'v' => $l];
                    if ($c === null && $isNum) $c = self::dateCode($r);
                    if (mb_strtoupper($sub($s, 3)) === 'A/P') { if ($c !== null) $m['v'] = $c['H'] >= 12 ? 'P' : 'A'; $m['t'] = 'T'; $h = 'h'; $s += 3; }
                    elseif (mb_strtoupper($sub($s, 5)) === 'AM/PM') { if ($c !== null) $m['v'] = $c['H'] >= 12 ? 'PM' : 'AM'; $m['t'] = 'T'; $s += 5; $h = 'h'; }
                    elseif ($sub($s, 5) === '上午/下午') { if ($c !== null) $m['v'] = $c['H'] >= 12 ? '下午' : '上午'; $m['t'] = 'T'; $s += 5; $h = 'h'; }
                    else { $m['t'] = 't'; ++$s; }
                    if ($c === null && $m['t'] === 'T') return '';
                    $n[] = $m; $o = $l;
                    break;
                case '[':
                    $i = $l;
                    while ($at($s++) !== ']' && $s < $len) $i .= $at($s);
                    if (mb_substr($i, -1) !== ']') throw new AppSsfError('unterminated "[" block');
                    if (preg_match('/\[[HhMmSs\x{0E0A}\x{0E19}\x{0E17}]*\]/u', $i)) {
                        if ($c === null) { $c = $code(); if ($c === null) return ''; }
                        $n[] = ['t' => 'Z', 'v' => mb_strtolower($i)]; $o = mb_substr($i, 1, 1);
                    } elseif (strpos($i, '$') !== false) {
                        $i = (preg_match('/\$([^-\[\]]*)/u', $i, $cm) && $cm[1] !== '') ? $cm[1] : '$';
                        if (!self::isDate($fmt)) $n[] = ['t' => 't', 'v' => $i];
                    }
                    break;
                case '.':
                    if ($c !== null) {
                        $i = $l;
                        while (++$s < $len && ($l = $e[$s]) === '0') $i .= $l;
                        $n[] = ['t' => 's', 'v' => $i]; break;
                    }
                    // no break
                case '0': case '#':
                    $i = $l;
                    while (++$s < $len && strpos('0#?.,E+-%', $l = $e[$s]) !== false && $l !== '') $i .= $l;
                    $n[] = ['t' => 'n', 'v' => $i]; break;
                case '?':
                    $i = $l;
                    while ($at(++$s) === $l) $i .= $l;
                    $n[] = ['t' => $l, 'v' => $i]; $o = $l; break;
                case '*': ++$s; if ($at($s) === ' ' || $at($s) === '*') ++$s; break;
                case '(': case ')': $n[] = ['t' => $a === 1 ? 't' : $l, 'v' => $l]; ++$s; break;
                case '1': case '2': case '3': case '4': case '5': case '6': case '7': case '8': case '9':
                    $i = $l;
                    while ($s < $len && (($d = $at(++$s)) === '' || strpos('0123456789', $d) !== false)) $i .= $d;
                    $n[] = ['t' => 'D', 'v' => $i]; break;
                case ' ': $n[] = ['t' => $l, 'v' => $l]; ++$s; break;
                case '$': $n[] = ['t' => 't', 'v' => '$']; ++$s; break;
                default:
                    if (mb_strpos(",$-+/():!^&'~{}<>=€acfijklopqrtuvwxzP", $l) === false) throw new AppSsfError('unrecognized character ' . $l);
                    $n[] = ['t' => 't', 'v' => $l]; ++$s; break;
            }
        }
        // the date and time parts: 12 or 24 hours, minutes vs months, what is rounded
        $v = 0; $g = 0;
        for ($s = count($n) - 1, $o = 't'; $s >= 0; --$s) {
            switch ($n[$s]['t']) {
                case 'h': case 'H': $n[$s]['t'] = $h; $o = 'h'; if ($v < 1) $v = 1; break;
                case 's':
                    if (preg_match('/\.0+$/', $n[$s]['v'], $b)) $g = max($g, strlen($b[0]) - 1);
                    if ($v < 3) $v = 3;
                    // no break
                case 'd': case 'y': case 'M': case 'e': $o = $n[$s]['t']; break;
                case 'm': if ($o === 's') { $n[$s]['t'] = 'M'; if ($v < 2) $v = 2; } break;
                case 'X': break;
                case 'Z':
                    if ($v < 1 && preg_match('/[Hh]/', $n[$s]['v'])) $v = 1;
                    if ($v < 2 && preg_match('/[Mm]/', $n[$s]['v'])) $v = 2;
                    if ($v < 3 && preg_match('/[Ss]/', $n[$s]['v'])) $v = 3;
            }
        }
        switch ($v) {
            case 1:
                if ($c['u'] >= .5) { $c['u'] = 0; ++$c['S']; }
                if ($c['S'] >= 60) { $c['S'] = 0; ++$c['M']; }
                if ($c['M'] >= 60) { $c['M'] = 0; ++$c['H']; }
                break;
            case 2:
                if ($c['u'] >= .5) { $c['u'] = 0; ++$c['S']; }
                if ($c['S'] >= 60) { $c['S'] = 0; ++$c['M']; }
                break;
        }
        $w = '';
        $cnt = count($n);
        for ($s = 0; $s < $cnt; ++$s) {
            switch ($n[$s]['t']) {
                case 't': case 'T': case ' ': case 'D': break;
                case 'X': $n[$s]['v'] = ''; $n[$s]['t'] = ';'; break;
                case 'd': case 'm': case 'y': case 'h': case 'H': case 'M': case 's': case 'e': case 'b': case 'Z':
                    $n[$s]['v'] = self::datePart(ord($n[$s]['t']), $n[$s]['v'], $c, $g); $n[$s]['t'] = 't'; break;
                case 'n': case '?':
                    $y = $s + 1;
                    while (isset($n[$y]) && (($l = $n[$y]['t']) === '?' || $l === 'D'
                        || (($l === ' ' || $l === 't') && isset($n[$y + 1]) && ($n[$y + 1]['t'] === '?' || $n[$y + 1]['t'] === 't' && $n[$y + 1]['v'] === '/'))
                        || ($n[$s]['t'] === '(' && ($l === ' ' || $l === 'n' || $l === ')'))
                        || ($l === 't' && ($n[$y]['v'] === '/' || $n[$y]['v'] === ' ' && isset($n[$y + 1]) && $n[$y + 1]['t'] === '?')))) {
                        $n[$s]['v'] .= $n[$y]['v'];
                        $n[$y] = ['v' => '', 't' => ';'];
                        ++$y;
                    }
                    $w .= $n[$s]['v'];
                    $s = $y - 1;
                    break;
                case 'G': $n[$s]['t'] = 't'; $n[$s]['v'] = self::general($r); break;
            }
        }
        // the number: written once with the whole pattern, then its digits shared out over the number parts
        if ($w !== '') {
            if (!$isNum) throw new AppSsfError('a number part on text');
            if (ord($w[0]) === 40) {
                $x = $r;
                $S = self::num('n', $w, $x);
            } else {
                $x = $r < 0 && $a > 1 ? -$r : $r;
                $S = self::num('n', $w, $x);
                if ($x < 0 && isset($n[0]) && $n[0]['t'] === 't') { $S = substr($S, 1); $n[0]['v'] = '-' . $n[0]['v']; }
            }
            $y = strlen($S) - 1;
            $C = $cnt;
            for ($s = 0; $s < $cnt; ++$s) if ($n[$s]['t'] !== 't' && strpos((string)$n[$s]['v'], '.') !== false) { $C = $s; break; }
            $_ = $cnt;
            $isPart = fn(string $t): bool => $t === 'n' || $t === '?';
            if ($C === $cnt && strpos($S, 'E') === false) {
                for ($s = $cnt - 1; $s >= 0; --$s) {
                    if (!$isPart($n[$s]['t'])) continue;
                    $vl = strlen($n[$s]['v']);
                    if ($y >= $vl - 1) { $y -= $vl; $n[$s]['v'] = self::jsSubstr($S, $y + 1, $vl); }
                    elseif ($y < 0) $n[$s]['v'] = '';
                    else { $n[$s]['v'] = substr($S, 0, $y + 1); $y = -1; }
                    $n[$s]['t'] = 't'; $_ = $s;
                }
                if ($y >= 0 && $_ < $cnt) $n[$_]['v'] = substr($S, 0, $y + 1) . $n[$_]['v'];
            } elseif ($C !== $cnt && strpos($S, 'E') === false) {
                $dot = strpos($S, '.'); $dot = $dot === false ? -1 : $dot;
                $y = $dot - 1;
                for ($s = $C; $s >= 0; --$s) {
                    if (!$isPart($n[$s]['t'])) continue;
                    $vv = $n[$s]['v'];
                    $f = strpos($vv, '.') !== false && $s === $C ? strpos($vv, '.') - 1 : strlen($vv) - 1;
                    $k = (string)substr($vv, $f + 1);
                    for (; $f >= 0; --$f) { if ($y >= 0 && ($vv[$f] === '0' || $vv[$f] === '#')) $k = $S[$y--] . $k; }
                    $n[$s]['v'] = $k; $n[$s]['t'] = 't'; $_ = $s;
                }
                if ($y >= 0 && $_ < $cnt) $n[$_]['v'] = substr($S, 0, $y + 1) . $n[$_]['v'];
                $y = $dot + 1;
                for ($s = $C; $s < $cnt; ++$s) {
                    if (!($isPart($n[$s]['t']) || $n[$s]['t'] === '(') && $s !== $C) continue;
                    $vv = (string)$n[$s]['v'];
                    $f = strpos($vv, '.') !== false && $s === $C ? strpos($vv, '.') + 1 : 0;
                    $k = substr($vv, 0, $f);
                    for (; $f < strlen($vv); ++$f) { if ($y < strlen($S)) $k .= $S[$y++]; }
                    $n[$s]['v'] = $k; $n[$s]['t'] = 't'; $_ = $s;
                }
            }
        }
        for ($s = 0; $s < $cnt; ++$s) {
            if ($n[$s]['t'] === 'n' || $n[$s]['t'] === '?') {
                $x = $a > 1 && $r < 0 && $s > 0 && $n[$s - 1]['v'] === '-' ? -$r : $r;
                $n[$s]['v'] = self::num($n[$s]['t'], $n[$s]['v'], $x); $n[$s]['t'] = 't';
            }
        }
        $A = '';
        foreach ($n as $tok) $A .= $tok['v'];
        return $A;
    }

    /* ── write_num: a number in a number pattern ── */
    private static function num(string $e, string $r, float $t): string {
        return AppJs::isInt32($t) ? self::numInt($e, $r, $t) : self::numFlt($e, $r, $t);
    }
    private static function numInt(string $e, string $r, float $t): string {
        if (ord($e[0] ?? "\0") === 40 && !preg_match('/\).*[0#]/', $r)) {
            $a = preg_replace('/\)/', '', preg_replace('/ \)/', '', preg_replace('/\( */', '', $r, 1), 1), 1);
            if ($t >= 0) return self::numInt('n', $a, $t);
            return '(' . self::numInt('n', $a, -$t) . ')';
        }
        if (substr($r, -1) === ',') return self::scaled($e, $r, $t);
        if (strpos($r, '%') !== false) return self::percent($e, $r, $t);
        if (strpos($r, 'E') !== false) return self::expInt($r, $t);
        if (($r[0] ?? '') === '$') return '$' . self::numInt($e, substr($r, ($r[1] ?? '') === ' ' ? 2 : 1), $t);
        $o = abs($t); $c = $t < 0 ? '-' : '';
        if (preg_match('/^00+$/', $r)) return $c . self::pad0($o, strlen($r));
        if (preg_match('/^[#?]+$/', $r)) {
            $n = AppJs::numStr($t); if ($t == 0) $n = '';
            return strlen($n) > strlen($r) ? $n : self::hashes(substr($r, 0, strlen($r) - strlen($n))) . $n;
        }
        if (preg_match('/# (\?+)( ?)\/( ?)(\d+)/', $r, $i)) return $c . ($o == 0 ? '' : AppJs::numStr($o)) . str_repeat(' ', strlen($i[1]) + 2 + strlen($i[4]));
        if (preg_match('/^#+0+$/', $r)) return $c . self::pad0($o, strlen($r) - strpos($r, '0'));
        if (preg_match('/^#*0*\.([0#]+)/', $r, $i)) {
            $y = self::hashes($i[1]);
            $n = AppJs::numStr($t);
            $n = preg_replace('/^([^\.]+)$/', '${1}.' . self::rq($y), $n, 1);
            $n = preg_replace('/\.$/', '.' . self::rq($y), $n, 1);
            $n = preg_replace_callback('/\.(\d*)$/', fn($m) => '.' . $m[1] . self::rep('0', strlen($y) - strlen($m[1])), $n, 1);
            return strpos($r, '0.') !== false ? $n : preg_replace('/^0\./', '.', $n, 1);
        }
        $r = preg_replace('/^#+([0.])/', '$1', $r, 1);
        if (preg_match('/^(0*)\.(#*)$/', $r, $i)) {
            $s = AppJs::numStr($o);
            $s = preg_replace('/\.(\d*[1-9])0*$/', '.$1', $s, 1);
            $s = preg_replace('/^(-?\d*)$/', '$1.', $s, 1);
            return $c . preg_replace('/^0\./', strlen($i[1]) ? '0.' : '.', $s, 1);
        }
        if (preg_match('/^#{1,3},##0(\.?)$/', $r)) return $c . self::commas(AppJs::numStr($o));
        if (preg_match('/^#,##0\.([#0]*0)$/', $r, $i)) return $t < 0 ? '-' . self::numInt($e, $r, -$t) : self::commas(AppJs::numStr($t)) . '.' . self::rep('0', strlen($i[1]));
        if (preg_match('/^#,#*,#0/', $r)) return self::numInt($e, preg_replace('/^#,#*,/', '', $r, 1), $t);
        if (preg_match('/^([0#]+)(\\\\?-([0#]+))+$/', $r)) {
            $n = strrev(self::numInt($e, preg_replace('/[\\\\-]/', '', $r), $t)); $s = 0;
            return strrev(preg_replace_callback('/[0#]/', function ($m) use ($n, &$s) { return $s < strlen($n) ? $n[$s++] : ($m[0] === '0' ? '0' : ''); }, strrev(str_replace('\\', '', $r))));
        }
        if (preg_match('/\(###\) ###\\\\?-####/', $r)) { $n = self::numInt($e, '##########', $t); return '(' . substr($n, 0, 3) . ') ' . substr($n, 3, 3) . '-' . (string)substr($n, 6); }
        if (($f = self::fraction($r, $o, $c)) !== null) return $f;
        if (preg_match('/^[#0?]+$/', $r)) {
            $n = AppJs::numStr($t);
            if (strlen($r) <= strlen($n)) return $n;
            return self::hashes(substr($r, 0, strlen($r) - strlen($n))) . $n;
        }
        if (preg_match('/^([#0]+)\.([#0]+)$/', $r, $i)) return self::fixedPattern($r, $t, $i);
        if (preg_match('/^00,000\.([#0]*0)$/', $r, $i)) {
            if ($t < 0) return '-' . self::numInt($e, $r, -$t);
            return self::zeroCommas(self::commas(AppJs::numStr($t))) . '.' . self::pad0(0, strlen($i[1]));
        }
        switch ($r) {
            case '###,###': case '##,###': case '#,###':
                $p = self::commas(AppJs::numStr($o)); return $p !== '0' ? $c . $p : '';
            default:
                if (preg_match('/\.[0#?]*$/', $r)) { $d = strrpos($r, '.'); return self::numInt($e, substr($r, 0, $d), $t) . self::hashes(substr($r, $d)); }
        }
        throw new AppSsfError('unsupported format |' . $r . '|');
    }
    private static function numFlt(string $e, string $r, float $t): string {
        if (ord($e[0] ?? "\0") === 40 && !preg_match('/\).*[0#]/', $r)) {
            $a = preg_replace('/\)/', '', preg_replace('/ \)/', '', preg_replace('/\( */', '', $r, 1), 1), 1);
            if ($t >= 0) return self::numFlt('n', $a, $t);
            return '(' . self::numFlt('n', $a, -$t) . ')';
        }
        if (substr($r, -1) === ',') return self::scaled($e, $r, $t);
        if (strpos($r, '%') !== false) return self::percent($e, $r, $t);
        if (strpos($r, 'E') !== false) return self::expFlt($r, $t);
        if (($r[0] ?? '') === '$') return '$' . self::numFlt($e, substr($r, ($r[1] ?? '') === ' ' ? 2 : 1), $t);
        $o = abs($t); $c = $t < 0 ? '-' : '';
        if (preg_match('/^00+$/', $r)) return $c . self::padRound($o, strlen($r));
        if (preg_match('/^[#?]+$/', $r)) {
            $n = self::padRound($t, 0); if ($n === '0') $n = '';
            return strlen($n) > strlen($r) ? $n : self::hashes(substr($r, 0, strlen($r) - strlen($n))) . $n;
        }
        if (preg_match('/# (\?+)( ?)\/( ?)(\d+)/', $r, $i)) {
            $a = (int)$i[4]; $nn = AppJs::round($o * $a); $ii = floor($nn / $a);
            $s = $nn - $ii * $a;
            return $c . ($ii == 0 ? '' : AppJs::numStr($ii)) . ' ' . ($s == 0 ? str_repeat(' ', strlen($i[1]) + 1 + strlen($i[4]))
                : self::padSp($s, strlen($i[1])) . $i[2] . '/' . $i[3] . self::pad0($a, strlen($i[4])));
        }
        if (preg_match('/^#+0+$/', $r)) return $c . self::padRound($o, strlen($r) - strpos($r, '0'));
        if (preg_match('/^#*0*\.([0#]+)/', $r, $i)) {
            $y = self::hashes($i[1]);
            $n = self::roundTo($t, strlen($i[1]));
            $n = preg_replace('/^([^\.]+)$/', '${1}.' . self::rq($y), $n, 1);
            $n = preg_replace('/\.$/', '.' . self::rq($y), $n, 1);
            $n = preg_replace_callback('/\.(\d*)$/', fn($m) => '.' . $m[1] . self::rep('0', strlen($y) - strlen($m[1])), $n, 1);
            return strpos($r, '0.') !== false ? $n : preg_replace('/^0\./', '.', $n, 1);
        }
        $r = preg_replace('/^#+([0.])/', '$1', $r, 1);
        if (preg_match('/^(0*)\.(#*)$/', $r, $i)) {
            $s = self::roundTo($o, strlen($i[2]));
            $s = preg_replace('/\.(\d*[1-9])0*$/', '.$1', $s, 1);
            $s = preg_replace('/^(-?\d*)$/', '$1.', $s, 1);
            return $c . preg_replace('/^0\./', strlen($i[1]) ? '0.' : '.', $s, 1);
        }
        if (preg_match('/^#{1,3},##0(\.?)$/', $r)) return $c . self::commas(self::padRound($o, 0));
        if (preg_match('/^#,##0\.([#0]*0)$/', $r, $i)) {
            if ($t < 0) return '-' . self::numFlt($e, $r, -$t);
            $k = strlen($i[1]);
            return self::commas(AppJs::numStr(floor($t) + self::carry($t, $k))) . '.' . self::pad0(self::fracDigits($t, $k), $k);
        }
        if (preg_match('/^#,#*,#0/', $r)) return self::numFlt($e, preg_replace('/^#,#*,/', '', $r, 1), $t);
        if (preg_match('/^([0#]+)(\\\\?-([0#]+))+$/', $r)) {
            $n = strrev(self::numFlt($e, preg_replace('/[\\\\-]/', '', $r), $t)); $s = 0;
            return strrev(preg_replace_callback('/[0#]/', function ($m) use ($n, &$s) { return $s < strlen($n) ? $n[$s++] : ($m[0] === '0' ? '0' : ''); }, strrev(str_replace('\\', '', $r))));
        }
        if (preg_match('/\(###\) ###\\\\?-####/', $r)) { $n = self::numFlt($e, '##########', $t); return '(' . substr($n, 0, 3) . ') ' . substr($n, 3, 3) . '-' . (string)substr($n, 6); }
        if (($f = self::fraction($r, $o, $c)) !== null) return $f;
        if (preg_match('/^[#0?]+$/', $r)) {
            $n = self::padRound($t, 0);
            if (strlen($r) <= strlen($n)) return $n;
            return self::hashes(substr($r, 0, strlen($r) - strlen($n))) . $n;
        }
        if (preg_match('/^([#0?]+)\.([#0]+)$/', $r, $i)) return self::fixedPattern($r, $t, $i);
        if (preg_match('/^00,000\.([#0]*0)$/', $r, $i)) {
            $s = self::fracDigits($t, strlen($i[1]));
            if ($t < 0) return '-' . self::numFlt($e, $r, -$t);
            return self::zeroCommas(self::commas(self::floorStr($t))) . '.' . self::pad0($s, strlen($i[1]));
        }
        switch ($r) {
            case '###,##0.00': return self::numFlt($e, '#,##0.00', $t);
            case '###,###': case '##,###': case '#,###':
                $p = self::commas(self::padRound($o, 0)); return $p !== '0' ? $c . $p : '';
            case '###,###.00': return preg_replace('/^0\./', '.', self::numFlt($e, '###,##0.00', $t), 1);
            case '#,###.00': return preg_replace('/^0\./', '.', self::numFlt($e, '#,##0.00', $t), 1);
        }
        throw new AppSsfError('unsupported format |' . $r . '|');
    }
    /** a pattern ending in commas: thousands dropped (write_num_scale) */
    private static function scaled(string $e, string $r, float $t): string {
        $a = strlen($r) - 1;
        while ($a - 1 >= 0 && $r[$a - 1] === ',') --$a;
        return self::num($e, substr($r, 0, $a), $t / (10 ** (3 * (strlen($r) - $a))));
    }
    private static function percent(string $e, string $r, float $t): string {
        $a = str_replace('%', '', $r); $n = strlen($r) - strlen($a);
        return self::num($e, $a, $t * (10 ** (2 * $n))) . str_repeat('%', $n);
    }
    /** the "0.00 / 1/4" fraction patterns (both writers have them), or null */
    private static function fraction(string $r, float $o, string $c): ?string {
        if (preg_match('/^([#0?]+)( ?)\/( ?)([#0?]+)/', $r, $i)) {
            $s = min(strlen($i[4]), 7);
            $l = self::approx($o, 10 ** $s - 1, false);
            $n = $c;
            $f = self::num('n', $i[1], $l[1]);
            if (substr($f, -1) === ' ') $f = substr($f, 0, -1) . '0';
            $n .= $f . $i[2] . '/' . $i[3];
            $f = self::padRight($l[2], $s);
            if (strlen($f) < strlen($i[4])) $f = self::hashes(substr($i[4], strlen($i[4]) - strlen($f))) . $f;
            return $n . $f;
        }
        if (preg_match('/^# ([#0?]+)( ?)\/( ?)([#0?]+)/', $r, $i)) {
            $s = min(max(strlen($i[1]), strlen($i[4])), 7);
            $l = self::approx($o, 10 ** $s - 1, true);
            return $c . ($l[0] != 0 ? AppJs::numStr($l[0]) : ($l[1] != 0 ? '' : '0')) . ' '
                . ($l[1] != 0 ? self::padSp($l[1], $s) . $i[2] . '/' . $i[3] . self::padRight($l[2], $s) : str_repeat(' ', 2 * $s + 1 + strlen($i[2]) + strlen($i[3])));
        }
        return null;
    }
    /** SSF_frac: a fraction close to e with a denominator up to r: [whole, numerator, denominator] */
    private static function approx(float $e, float $r, bool $t): array {
        $a = $e < 0 ? -1 : 1; $n = $e * $a;
        $i = 0; $s = 1; $l = 0; $o = 1; $c = 0; $f = 0;
        $u = floor($n);
        while ($c < $r) {
            $u = floor($n); $l = $u * $s + $i; $f = $u * $c + $o;
            if ($n - $u < 5e-8) break;
            $n = 1 / ($n - $u); $i = $s; $s = $l; $o = $c; $c = $f;
        }
        if ($f > $r) { if ($c > $r) { $f = $o; $l = $i; } else { $f = $c; $l = $s; } }
        if (!$t) return [0, $a * $l, $f];
        $h = floor($a * $l / $f);
        return [$h, $a * $l - $h * $f, $f];
    }
    /** "0.00"-like patterns through toFixed (both writers) */
    private static function fixedPattern(string $r, float $t, array $i): string {
        $n = preg_replace('/([^0])0+$/', '$1', AppJs::toFixed($t, min(strlen($i[2]), 10)), 1);
        $s = strpos($n, '.'); $s = $s === false ? -1 : $s;
        $u = strpos($r, '.') - $s;
        $h = strlen($r) - strlen($n) - $u;
        return self::hashes(self::jsSubstr($r, 0, $u) . $n . self::jsSubstr($r, strlen($r) - $h));
    }
    private static function expInt(string $e, float $r): string { return self::expo($e, $r, false); }
    private static function expFlt(string $e, float $r): string { return self::expo($e, $r, true); }
    /** write_num_exp (int and float versions differ only in the "0." clean-up) */
    private static function expo(string $e, float $r, bool $flt): string {
        $dotE = strpos($e, 'E') - (strpos($e, '.') === false ? -1 : strpos($e, '.')) - 1;
        if (preg_match('/^#+0.0E\+0$/', $e)) {
            if ($r == 0) return '0.0E+0';
            if ($r < 0) return '-' . self::expo($e, -$r, $flt);
            $n = strpos($e, '.'); if ($n === false) $n = strpos($e, 'E');
            $i = fmod(floor(log($r) * M_LOG10E), $n); if ($i < 0) $i += $n;
            $i = (int)$i;
            $t = AppJs::toPrecision($r / (10 ** $i), (int)($dotE + 1 + fmod($n + $i, $n)));
            if (!preg_match($flt ? '/e/' : '/[Ee]/', $t)) {
                $s = floor(log($r) * M_LOG10E);
                if (strpos($t, '.') === false) $t = $t[0] . '.' . substr($t, 1) . 'E+' . AppJs::numStr($s - strlen($t) + $i);
                else $t .= 'E+' . AppJs::numStr($s - $i);
                if ($flt) {
                    for ($guard = 0; substr($t, 0, 2) === '0.'; ++$guard) {
                        if ($guard > 64) throw new AppSsfError('format loops');   // (where SheetJS would hang)
                        $t = $t[0] . substr($t, 2, $n) . '.' . substr($t, 2 + $n);
                        $t = preg_replace('/^0+\./', '0.', preg_replace('/^0+([1-9])/', '$1', $t, 1), 1);
                    }
                }
                $t = preg_replace('/\+-/', '-', $t, 1);
            }
            $t = preg_replace_callback('/^([+-]?)(\d*)\.(\d*)[Ee]/', fn($m) => $m[1] . $m[2] . substr($m[3], 0, ($n + $i) % $n) . '.' . substr($m[3], $i) . 'E', $t, 1);
        } else {
            if ($dotE < 0 || $dotE > 100) throw new AppSsfError('toExponential() argument must be between 0 and 100');
            $t = AppJs::toExponential($r, $dotE);
        }
        if (preg_match('/E\+00$/', $e) && preg_match('/e[+-]\d$/', $t)) $t = substr($t, 0, -1) . '0' . substr($t, -1);
        if (preg_match('/E\-/', $e) && preg_match('/e\+/', $t)) $t = preg_replace('/e\+/', 'e', $t, 1);
        return preg_replace('/e/', 'E', $t, 1);
    }

    /* ── small SheetJS helpers ── */
    /** a JavaScript replacement string: "$" kept literal */
    private static function rq(string $s): string { return str_replace(['\\', '$'], ['\\\\', '\\$'], $s); }
    private static function rep(string $c, int $n): string { return $n > 0 ? str_repeat($c, $n) : ''; }
    /** fill: '#' nothing, '?' a space, '0' a zero, anything else itself */
    private static function hashes(string $e): string { return strtr(str_replace('#', '', $e), ['?' => ' ']); }
    private static function pad0($e, int $r): string { $t = is_string($e) ? $e : AppJs::numStr((float)$e); return strlen($t) >= $r ? $t : str_repeat('0', $r - strlen($t)) . $t; }
    private static function padSp($e, int $r): string { $t = AppJs::numStr((float)$e); return strlen($t) >= $r ? $t : str_repeat(' ', $r - strlen($t)) . $t; }
    private static function padRight($e, int $r): string { $t = AppJs::numStr((float)$e); return strlen($t) >= $r ? $t : $t . str_repeat(' ', $r - strlen($t)); }
    /** pad0r: rounded, then zero-padded */
    private static function padRound(float $e, int $r): string { return self::pad0(AppJs::numStr(AppJs::round($e)), $r); }
    private static function commas(string $e): string {
        if (strlen($e) <= 3) return $e;
        $t = strlen($e) % 3; $a = substr($e, 0, $t);
        for (; $t !== strlen($e); $t += 3) $a .= ($a !== '' ? ',' : '') . substr($e, $t, 3);
        return $a;
    }
    private static function zeroCommas(string $s): string {
        $s = preg_replace('/^\d,\d{3}$/', '0$0', $s, 1);
        return preg_replace_callback('/^\d*$/', fn($m) => '00,' . (strlen($m[0]) < 3 ? self::pad0(0, 3 - strlen($m[0])) : '') . $m[0], $s, 1);
    }
    /** rnd: Math.round(e * 10^r) / 10^r as JavaScript writes it */
    private static function roundTo(float $e, int $r): string { $t = 10 ** $r; return AppJs::numStr(AppJs::round($e * $t) / $t); }
    private static function fracDigits(float $e, int $r): float {
        $t = $e - floor($e); $a = 10 ** $r;
        if ($r < strlen(AppJs::numStr(AppJs::round($t * $a)))) return 0;
        return AppJs::round($t * $a);
    }
    private static function carry(float $e, int $r): int { return $r < strlen(AppJs::numStr(AppJs::round(($e - floor($e)) * (10 ** $r)))) ? 1 : 0; }
    /** flr: (e|0) for 32-bit numbers (one less for negatives), Math.floor beyond */
    private static function floorStr(float $e): string {
        if ($e < 2147483647 && $e > -2147483648) return AppJs::numStr($e >= 0 ? (float)(int)$e : (float)(int)($e - 1));
        return AppJs::numStr(floor($e));
    }
    /** String.prototype.substr */
    private static function jsSubstr(string $s, int $start, ?int $len = null): string {
        $L = strlen($s);
        if ($start < 0) $start = max($L + $start, 0);
        if ($start >= $L) return '';
        $len = $len === null ? $L - $start : min(max($len, 0), $L - $start);
        return (string)substr($s, $start, $len);
    }
}
