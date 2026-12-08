<?php
/**
 * Mobile app: how JavaScript does a few things (truthiness, Number(), toFixed, toLocaleString, toString of numbers, UTF-16 strings, \s), for the server-side
 * copies of the web's browser code (app-docs.php: the Sales Order / Tax Invoice; app-sheet.php: reading an Excel sheet; the RO Report). Exact JavaScript
 * behaviour is what makes those copies give the same result as the browser.
 */

final class AppJs {
    /** JavaScript's \s */
    public const WS = '[\x{0009}-\x{000D}\x{0020}\x{00A0}\x{1680}\x{2000}-\x{200A}\x{2028}\x{2029}\x{202F}\x{205F}\x{3000}\x{FEFF}]';

    public static function truthy($v): bool {
        if ($v === null || $v === false || $v === '' || $v === 0) return false;
        if (is_float($v)) return $v != 0.0 && !is_nan($v);
        return true;
    }
    /** a || b || c */
    public static function or(...$vals) {
        foreach ($vals as $v) if (self::truthy($v)) return $v;
        return end($vals);
    }
    /** Number(v) */
    public static function num($v): float {
        if ($v === null || $v === false) return 0.0;
        if ($v === true) return 1.0;
        if (is_int($v) || is_float($v)) return (float)$v;
        if (is_string($v)) {
            $t = self::trim($v);
            if ($t === '') return 0.0;
            return is_numeric($t) ? (float)$t : NAN;
        }
        return NAN;
    }
    /** String(v) for the values an order holds */
    public static function str($v): string {
        if ($v === null) return 'null';
        if ($v === true) return 'true';
        if ($v === false) return 'false';
        if (is_int($v)) return (string)$v;
        if (is_float($v)) return self::numStr($v);
        if (is_array($v)) return '[object Object]';
        return (string)$v;
    }
    public static function trim(string $s): string { return preg_replace('/^' . self::WS . '+|' . self::WS . '+$/u', '', $s) ?? $s; }
    /** Math.round: halves go up */
    public static function round(float $x): float {
        if (is_nan($x) || is_infinite($x)) return $x;
        $f = floor($x);
        return ($x - $f >= 0.5) ? $f + 1 : $f;
    }
    /** Number.prototype.toString(): the shortest digits that read back as the same number */
    public static function numStr(float $x): string {
        if (is_nan($x)) return 'NaN';
        if (is_infinite($x)) return $x > 0 ? 'Infinity' : '-Infinity';
        if ($x == 0.0) return '0';
        $neg = $x < 0; $a = abs($x);
        [$digits, $exp] = self::shortest($a);
        $k = strlen($digits); $n = $exp + 1;
        if ($k <= $n && $n <= 21) $s = $digits . str_repeat('0', $n - $k);
        elseif (0 < $n && $n <= 21) $s = substr($digits, 0, $n) . '.' . substr($digits, $n);
        elseif (-6 < $n && $n <= 0) $s = '0.' . str_repeat('0', -$n) . $digits;
        else { $e = $n - 1; $s = $digits[0] . ($k > 1 ? '.' . substr($digits, 1) : '') . 'e' . ($e < 0 ? '-' : '+') . abs($e); }
        return ($neg ? '-' : '') . $s;
    }
    /** shortest round-trip digits of a positive number: [digits without trailing zeros, decimal exponent of the first digit] */
    private static function shortest(float $a): array {
        for ($p = 1; $p <= 17; $p++) {
            $e = sprintf('%.' . ($p - 1) . 'E', $a);
            if ((float)$e === $a) break;
        }
        [$m, $ex] = explode('E', $e);
        $digits = rtrim(str_replace('.', '', $m), '0');
        return [$digits === '' ? '0' : $digits, (int)$ex];
    }
    /** an exact (or 53-decimal) expansion of a non-negative number: [integer digits, fraction digits] */
    private static function expand(float $a): array {
        $s = sprintf('%.53F', $a);
        $dot = strpos($s, '.');
        return [substr($s, 0, $dot), substr($s, $dot + 1)];
    }
    /** add one to a string of digits */
    private static function inc(string $d): string {
        $i = strlen($d) - 1;
        while ($i >= 0 && $d[$i] === '9') { $d[$i] = '0'; $i--; }
        return $i < 0 ? '1' . $d : substr($d, 0, $i) . chr(ord($d[$i]) + 1) . substr($d, $i + 1);
    }
    /** round the decimal int.frac to $f fraction digits, halves away from zero */
    private static function roundDec(string $int, string $frac, int $f): string {
        $frac = str_pad($frac, $f + 1, '0');
        $keep = $int . substr($frac, 0, $f);
        if ($frac[$f] >= '5') $keep = self::inc($keep);
        $il = strlen($keep) - $f;
        return $f > 0 ? substr($keep, 0, $il) . '.' . substr($keep, $il) : $keep;
    }
    /** Number.prototype.toFixed(f): the exact value, halves up */
    public static function toFixed(float $x, int $f): string {
        if (is_nan($x)) return 'NaN';
        if (abs($x) >= 1e21) return self::numStr($x);
        $neg = $x < 0;
        [$i, $fr] = self::expand(abs($x));
        return ($neg ? '-' : '') . self::roundDec(ltrim($i, '0') ?: '0', $fr, $f);
    }
    /** the first $n significant digits of a positive number, the exact value rounded with halves up: [digits, decimal exponent of the first one] */
    private static function sig(float $a, int $n): array {
        [$i, $fr] = self::expand($a);
        $i = ltrim($i, '0');
        if ($i !== '') { $e = strlen($i) - 1; $d = $i . $fr; }
        else { $lead = strspn($fr, '0'); $e = -($lead + 1); $d = substr($fr, $lead); }
        $d = str_pad($d, $n + 1, '0');
        $keep = substr($d, 0, $n);
        if ($d[$n] >= '5') { $keep = self::inc($keep); if (strlen($keep) > $n) { $keep = substr($keep, 0, $n); $e++; } }
        return [$keep, $e];
    }
    /** Number.prototype.toExponential(f) */
    public static function toExponential(float $x, int $f): string {
        if (is_nan($x) || is_infinite($x)) return self::numStr($x);
        if ($x == 0.0) { $keep = str_repeat('0', $f + 1); $e = 0; }
        else [$keep, $e] = self::sig(abs($x), $f + 1);
        return ($x < 0 ? '-' : '') . $keep[0] . ($f > 0 ? '.' . substr($keep, 1) : '') . 'e' . ($e < 0 ? '-' : '+') . abs($e);
    }
    /** Number.prototype.toPrecision(p) */
    public static function toPrecision(float $x, int $p): string {
        if (is_nan($x) || is_infinite($x)) return self::numStr($x);
        if ($x == 0.0) { $keep = str_repeat('0', $p); $e = 0; }
        else [$keep, $e] = self::sig(abs($x), $p);
        $s = $x < 0 ? '-' : '';
        if ($e < -6 || $e >= $p) return $s . $keep[0] . ($p > 1 ? '.' . substr($keep, 1) : '') . 'e' . ($e < 0 ? '-' : '+') . abs($e);
        if ($e >= 0) return $s . substr($keep, 0, $e + 1) . ($e + 1 < $p ? '.' . substr($keep, $e + 1) : '');
        return $s . '0.' . str_repeat('0', -$e - 1) . $keep;
    }
    /** (v|0) === v: a whole number that fits in 32 bits */
    public static function isInt32(float $x): bool { return is_finite($x) && floor($x) == $x && $x >= -2147483648 && $x <= 2147483647; }
    /** toLocaleString('en-US', {minimumFractionDigits: d, maximumFractionDigits: d}) (ICU: shortest digits first, then halves away from zero) */
    public static function locale(float $x, int $d): string {
        if (is_nan($x)) return 'NaN';
        $neg = $x < 0 || ($x == 0.0 && fdiv(1, $x) < 0);   // ICU writes -0 as "-0"
        $a = abs($x);
        if ($a == 0.0) { $int = '0'; $frac = ''; }
        else {
            [$digits, $exp] = self::shortest($a);
            $n = $exp + 1;
            if ($n <= 0) { $int = '0'; $frac = str_repeat('0', -$n) . $digits; }
            elseif ($n >= strlen($digits)) { $int = $digits . str_repeat('0', $n - strlen($digits)); $frac = ''; }
            else { $int = substr($digits, 0, $n); $frac = substr($digits, $n); }
        }
        $r = self::roundDec($int, $frac, $d);
        $parts = explode('.', $r);
        $g = strrev(implode(',', str_split(strrev($parts[0]), 3)));
        return ($neg ? '-' : '') . $g . (isset($parts[1]) ? '.' . $parts[1] : '');
    }
    /** toLocaleString('en-IN', {minimumFractionDigits: $min, maximumFractionDigits: $max}): Indian grouping (12,34,567), ICU rounding as locale() */
    public static function localeIN(float $x, int $min = 0, int $max = 3): string {
        if (is_nan($x)) return 'NaN';
        if (is_infinite($x)) return $x > 0 ? '∞' : '-∞';
        $s = self::locale($x, $max);
        $neg = $s[0] === '-';
        if ($neg) $s = substr($s, 1);
        $parts = explode('.', str_replace(',', '', $s));
        $int = $parts[0]; $frac = $parts[1] ?? '';
        while (strlen($frac) > $min && substr($frac, -1) === '0') $frac = substr($frac, 0, -1);
        if (strlen($int) > 3) {
            $head = substr($int, 0, -3);
            $int = strrev(implode(',', str_split(strrev($head), 2))) . ',' . substr($int, -3);
        }
        return ($neg ? '-' : '') . $int . ($frac !== '' ? '.' . $frac : '');
    }
    /** orders.js fmtN: Number(n||0).toLocaleString('en-IN') */
    public static function fmtN($v): string { return self::localeIN(self::num(self::or($v, 0))); }
    /** orders.js money2: Number(n).toLocaleString('en-IN', {minimumFractionDigits: 2, maximumFractionDigits: 2}) */
    public static function money2($v): string { return self::localeIN(self::num($v), 2, 2); }
    /** Number(string), the full JavaScript reading (hex / octal / binary, Infinity) */
    public static function number(string $s): float {
        $t = self::trim($s);
        if ($t === '') return 0.0;
        if (preg_match('/^[+-]?(Infinity|(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?)$/', $t, $m)) {
            if ($m[1] === 'Infinity') return $t[0] === '-' ? -INF : INF;
            return (float)$t;
        }
        if (preg_match('/^0[xX]([0-9a-fA-F]+)$/', $t, $m)) return (float)hexdec($m[1]);
        if (preg_match('/^0[oO]([0-7]+)$/', $t, $m)) return (float)octdec($m[1]);
        if (preg_match('/^0[bB]([01]+)$/', $t, $m)) return (float)bindec($m[1]);
        return NAN;
    }
    /** parseFloat(s) */
    public static function parseFloat(string $s): float {
        if (preg_match('/^' . self::WS . '*([+-]?(Infinity|(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?))/u', $s, $m)) {
            if ($m[2] === 'Infinity') return $m[1][0] === '-' ? -INF : INF;
            return (float)$m[1];
        }
        return NAN;
    }
    /** parseInt(s, 10) (NaN when no digits) */
    public static function parseInt(string $s): float {
        return preg_match('/^' . self::WS . '*([+-]?)(\d+)/u', $s, $m) ? ($m[1] === '-' ? -1 : 1) * (float)$m[2] : NAN;
    }
    /** Number.isInteger */
    public static function isInt(float $x): bool { return is_finite($x) && floor($x) == $x; }
    /** a number as JSON.stringify writes it, read back as json_decode would (int when whole and in range, float otherwise, null for NaN / Infinity) */
    public static function json(float $x) {
        if (!is_finite($x)) return null;
        $s = self::numStr($x);
        if ($s === '-0') return 0;
        if (preg_match('/^-?\d+$/', $s) && abs($x) < 9.2e18) return (int)$s;
        return $x;
    }
    /** String.prototype.toUpperCase() */
    public static function upper(string $s): string { return mb_strtoupper($s, 'UTF-8'); }
    /** the UTF-16 code units of a string (JavaScript's charCodeAt) */
    public static function units(string $s): array {
        $out = [];
        if ($s === '') return $out;
        $cps = mb_check_encoding($s, 'UTF-8') ? mb_str_split($s, 1, 'UTF-8') : str_split($s);
        foreach ($cps as $ch) {
            $cp = strlen($ch) === 1 ? ord($ch) : mb_ord($ch, 'UTF-8');
            if ($cp > 0xFFFF) { $cp -= 0x10000; $out[] = 0xD800 + ($cp >> 10); $out[] = 0xDC00 + ($cp & 0x3FF); }
            else $out[] = $cp;
        }
        return $out;
    }
    /** s.split(/\s+/).filter(Boolean) */
    public static function words(string $s): array {
        return array_values(array_filter(preg_split('/' . self::WS . '+/u', $s) ?: [], fn($w) => $w !== ''));
    }
}

