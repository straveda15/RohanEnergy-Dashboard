<?php
/**
 * Mobile app: the Sales Order and the Tax Invoice as PDF, made on the server (orders.php?action=doc_pdf).
 *
 * The web portal draws these two documents in the browser (salesorder.js with jsPDF 2.5.1 and qrcode.js). This file is a line-by-line port of
 * salesorder.js on top of a small copy of the parts of jsPDF it uses, with jsPDF's own font metrics (app-docs-fonts.php) and number formatting,
 * so the PDF the app gets is the same, drawing command for drawing command, as the one the web makes for the same order.
 * tools/doc_compare (dev) checks that against the web's own code on every kind of order.
 *
 * KEEP IN STEP WITH salesorder.js: a change to the web's documents must be made here too (then run tools/doc_compare).
 * Nothing here decides who may see a document: orders.php does that before calling appDocPdf().
 */

require_once __DIR__ . '/app-js.php';
require_once __DIR__ . '/app-docs-qr.php';

/**
 * What the Tax Invoice's QR code opens: invoice.html?t=<token> next to this file, like the web's new URL('invoice.html?t=…', document.baseURI).
 * The web uses the address in the officer's browser; here it is the address the app called (or APP_PUBLIC_URL in config.php when set, e.g. behind a proxy).
 * Null when the order has no token (no QR code, as on the web).
 */
function appDocInvoiceUrl(string $token): ?string {
    if ($token === '') return null;
    if (defined('APP_PUBLIC_URL') && APP_PUBLIC_URL) $base = rtrim((string)APP_PUBLIC_URL, '/') . '/';
    else {
        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || strtolower((string)($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https';
        $host = (string)($_SERVER['HTTP_HOST'] ?? '');
        if (!preg_match('/^[A-Za-z0-9.\-]+(:\d{1,5})?$|^\[[0-9A-Fa-f:.]+\](:\d{1,5})?$/', $host)) $host = (string)($_SERVER['SERVER_NAME'] ?? 'localhost');
        $dir = rtrim(str_replace('\\', '/', dirname((string)($_SERVER['SCRIPT_NAME'] ?? '/orders.php'))), '/');
        $base = ($https ? 'https' : 'http') . '://' . $host . $dir . '/';
    }
    return $base . 'invoice.html?t=' . rawurlencode($token);
}

/* ───────────── the parts of jsPDF 2.5.1 the documents use (unit pt, compat API) ───────────── */

final class AppPdf {
    private const FONT_ID = ['normal' => 'F1', 'bold' => 'F2', 'italic' => 'F3', 'bolditalic' => 'F4'];
    private const STD_FONTS = ['Helvetica', 'Helvetica-Bold', 'Helvetica-Oblique', 'Helvetica-BoldOblique', 'Courier', 'Courier-Bold', 'Courier-Oblique',
        'Courier-BoldOblique', 'Times-Roman', 'Times-Bold', 'Times-Italic', 'Times-BoldItalic', 'ZapfDingbats', 'Symbol'];
    private static ?array $metrics = null;

    private float $pw;
    private float $ph;
    private array $out = [];
    private string $font = 'normal';
    private float $size = 16;
    private array $images = [];
    private string $title = '';
    private bool $compress;

    public function __construct(string $format, bool $compress = true) {
        [$this->pw, $this->ph] = $format === 'a4' ? [595.28, 841.89] : [612.0, 792.0];
        $this->compress = $compress;
        self::$metrics ??= require __DIR__ . '/app-docs-fonts.php';
        $this->out[] = self::hpf(0.200025) . ' w';   // beginPage: line width and stroke colour
        $this->out[] = '0 G';
    }

    /** jsPDF hpf: toFixed(16) without trailing zeros */
    public static function hpf(float $x): string { return rtrim(AppJs::toFixed($x, 16), '0'); }
    public static function f2(float $x): string { return rtrim(AppJs::toFixed($x, 2), '0'); }
    private function y(float $y): float { return $this->ph - 0 - $y; }

    public function setFont(string $style): void { $this->font = $style; }
    public function setFontSize(float $s): void { $this->size = $s; }
    public function write(string $raw): void { $this->out[] = $raw; }
    public function setLineWidth(float $w): void { $this->out[] = self::hpf($w) . ' w'; }
    public function setDrawColor(float $g): void { $this->out[] = self::f2($g / 255) . ' G'; }
    public function setFillColor(float $r, float $g, float $b): void {
        $this->out[] = ($r === $g && $g === $b) ? self::f2($r / 255) . ' g' : self::f2($r / 255) . ' ' . self::f2($g / 255) . ' ' . self::f2($b / 255) . ' rg';
    }
    public function setTitle(string $t): void { $this->title = $t; }

    /** getStringUnitWidth: widths (+ kerning against the previous character) / 1000 em */
    private function unitWidth(string $s, bool $kerning): float {
        $w = self::$metrics['widths'][$this->font];
        $k = self::$metrics['kerning'][$this->font];
        $def = $w[0] ?? 100;
        $sum = 0.0; $prev = 0;
        foreach (AppJs::units($s) as $c) {
            $d = ($kerning && isset($k[$c]) && isset($k[$c][$prev])) ? $k[$c][$prev] / -100 : 0;
            $sum = $sum + ((($w[$c] ?? 0) ?: $def) / 100 + $d);
            $prev = $c;
        }
        return $sum;
    }
    public function getTextWidth(string $s): float { return $this->unitWidth($s, true) * $this->size / 1; }

    /** the font encoding and escaping of jsPDF's text(): WinAnsi where it has the character, UCS-2 when anything is left above 255 */
    private static function pdfString(string $s): string {
        $map = self::$metrics['winansi'];
        $u = array_map(fn($c) => $map[$c] ?? $c, AppJs::units($s));
        $wide = false;
        foreach ($u as $c) if ($c >> 8) { $wide = true; break; }
        $bytes = '';
        foreach ($u as $c) $bytes .= $wide ? chr(($c >> 8) & 0xff) . chr($c & 0xff) : chr($c);
        return str_replace(['\\', '(', ')'], ['\\\\', '\\(', '\\)'], $bytes);
    }

    /** jsPDF text(text, x, y[, {align}]) */
    public function text(string $text, float $x, float $y, ?string $align = null): void {
        if ($text === '') return;
        $lines = preg_match('/[\r?\n]/', $text) ? preg_split('/\r\n|\r|\n/', $text) : [$text];
        $align = $align ?: 'left';
        $W = $this->size * 1.15;
        $enc = fn($t) => self::pdfString(str_replace("\t", str_repeat(' ', 8), $t));
        if ($align === 'left') {
            $body = self::hpf($x) . ' ' . self::hpf($this->y($y)) . " Td\n" . '(' . implode(") Tj\nT* (", array_map($enc, $lines)) . ") Tj\n";
        } else {
            $H = array_map(fn($l) => $this->unitWidth($l, false) * $this->size / 1, $lines);
            $parts = []; $K = 0;
            $x -= $align === 'right' ? $H[0] : $H[0] / 2;
            foreach ($lines as $i => $l) {
                if ($i === 0) { $X = $x; $J = $this->y($y); }
                else { $X = $align === 'right' ? $K - $H[$i] : ($K - $H[$i]) / 2; $J = -$W; }
                $parts[] = self::hpf($X) . ' ' . self::hpf($J) . " Td\n(" . $enc($l) . ')';
                $K = $H[$i];
            }
            $body = implode(" Tj\n", $parts) . " Tj\n";
        }
        $this->out[] = "BT\n/" . self::FONT_ID[$this->font] . ' ' . AppJs::numStr($this->size) . " Tf\n" . self::hpf($this->size * 1.15) . " TL\n0 g\n" . $body . 'ET';
    }
    public function line(float $x1, float $y1, float $x2, float $y2): void {
        $this->out[] = self::hpf($x1) . ' ' . self::hpf($this->y($y1)) . ' m';
        $gx = ($x2 - $x1) * 1 + $x1; $gy = ($y2 - $y1) * 1 + $y1;
        $this->out[] = self::hpf($gx) . ' ' . self::hpf($this->y($gy)) . ' l';
        $this->out[] = 'S';
    }
    public function rect(float $x, float $y, float $w, float $h, ?string $style = null): void {
        $this->out[] = self::hpf($x) . ' ' . self::hpf($this->y($y)) . ' ' . self::hpf($w) . ' ' . self::hpf(-$h) . ' re';
        $this->out[] = $style === 'F' ? 'f' : 'S';
    }
    /** addImage(JPEG): the JPEG bytes as they are (DCTDecode) */
    public function addJpeg(string $jpeg, float $x, float $y, float $w, float $h): void {
        [$iw, $ih, $comp] = self::jpegSize($jpeg);
        $idx = count($this->images);
        $this->images[] = ['data' => $jpeg, 'w' => $iw, 'h' => $ih, 'cs' => $comp === 1 ? 'DeviceGray' : ($comp === 4 ? 'DeviceCMYK' : 'DeviceRGB')];
        $this->out[] = 'q';
        $this->out[] = self::hpf($w) . ' 0 0 ' . self::hpf($h) . ' ' . self::hpf($x) . ' ' . self::hpf($this->y($y + $h)) . ' cm';
        $this->out[] = '/I' . $idx . ' Do';
        $this->out[] = 'Q';
    }
    private static function jpegSize(string $d): array {
        $i = 2; $n = strlen($d);
        while ($i + 9 < $n) {
            if (ord($d[$i]) !== 0xFF) { $i++; continue; }
            $m = ord($d[$i + 1]);
            $len = (ord($d[$i + 2]) << 8) | ord($d[$i + 3]);
            if (in_array($m, [0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF], true))
                return [(ord($d[$i + 7]) << 8) | ord($d[$i + 8]), (ord($d[$i + 5]) << 8) | ord($d[$i + 6]), ord($d[$i + 9])];
            $i += 2 + $len;
        }
        throw new RuntimeException('Not a JPEG.');
    }

    /** the whole file, laid out like jsPDF's output() */
    public function output(): string {
        $buf = ''; $offs = [];
        $put = function (string $s) use (&$buf) { $buf .= $s . "\n"; };
        $obj = function (int $n) use (&$buf, &$offs, $put) { $offs[$n] = strlen($buf); $put($n . ' 0 obj'); };
        $stream = function (string $data, array $dict, bool $flate) use ($put) {
            if ($flate) { $data = gzcompress($data); }
            $put('<<');
            foreach ($dict as $l) $put($l);
            $put('/Length ' . strlen($data));
            if ($flate) $put('/Filter /FlateDecode');
            $put('>>');
            $put('stream');
            $put($data);
            $put('endstream');
        };
        $put('%PDF-1.3');
        $put('%' . "\xBA\xDF\xAC\xE0");
        $obj(3);
        $put('<</Type /Page');
        $put('/Parent 1 0 R');
        $put('/Resources 2 0 R');
        $put('/MediaBox [0 0 ' . self::hpf($this->pw) . ' ' . self::hpf($this->ph) . ']');
        $put('/Contents 4 0 R');
        $put('>>');
        $put('endobj');
        $obj(4);
        $stream(implode("\n", $this->out), [], $this->compress);
        $put('endobj');
        $obj(1);
        $put('<</Type /Pages');
        $put('/Kids [3 0 R ]');
        $put('/Count 1');
        $put('>>');
        $put('endobj');
        $n = 5;
        foreach (self::STD_FONTS as $f) {
            $obj($n++);
            $put('<<');
            $put('/Type /Font');
            $put('/BaseFont /' . $f);
            $put('/Subtype /Type1');
            if ($f !== 'ZapfDingbats' && $f !== 'Symbol') $put('/Encoding /WinAnsiEncoding');
            $put('/FirstChar 32');
            $put('/LastChar 255');
            $put('>>');
            $put('endobj');
        }
        $imgObj = [];
        foreach ($this->images as $i => $im) {
            $imgObj[$i] = $n;
            $obj($n++);
            $put('<<');
            foreach (['/Type /XObject', '/Subtype /Image', '/Width ' . $im['w'], '/Height ' . $im['h'], '/ColorSpace /' . $im['cs'], '/BitsPerComponent 8',
                      '/Length ' . strlen($im['data']), '/Filter /DCTDecode'] as $l) $put($l);
            $put('>>');
            $put('stream');
            $put($im['data']);
            $put('endstream');
            $put('endobj');
        }
        $obj(2);
        $put('<<');
        $put('/ProcSet [/PDF /Text /ImageB /ImageC /ImageI]');
        $put('/Font <<');
        for ($i = 0; $i < 14; $i++) $put('/F' . ($i + 1) . ' ' . (5 + $i) . ' 0 R');
        $put('>>');
        $put('/XObject <<');
        foreach ($imgObj as $i => $on) $put('/I' . $i . ' ' . $on . ' 0 R');
        $put('>>');
        $put('>>');
        $put('endobj');
        $info = $n++;
        $obj($info);
        $put('<<');
        $put('/Producer (jsPDF 2.5.1)');
        if ($this->title !== '') $put('/Title (' . self::pdfString($this->title) . ')');
        $put('/CreationDate (D:' . date('YmdHis') . self::tzOffset() . ')');
        $put('>>');
        $put('endobj');
        $cat = $n++;
        $obj($cat);
        $put('<<');
        $put('/Type /Catalog');
        $put('/Pages 1 0 R');
        $put('/OpenAction [3 0 R /FitH null]');
        $put('/PageLayout /OneColumn');
        $put('>>');
        $put('endobj');
        $xref = strlen($buf);
        $put('xref');
        $put('0 ' . $n);
        $put('0000000000 65535 f ');
        for ($i = 1; $i < $n; $i++) $put(sprintf('%010d', $offs[$i]) . ' 00000 n ');
        $put('trailer');
        $put('<<');
        $put('/Size ' . $n);
        $put('/Root ' . $cat . ' 0 R');
        $put('/Info ' . $info . ' 0 R');
        $id = strtoupper(md5($buf));
        $put('/ID [ <' . $id . '> <' . $id . '> ]');
        $put('>>');
        $put('startxref');
        $put((string)$xref);
        return $buf . '%%EOF';
    }
    private static function tzOffset(): string {
        $o = (int)date('Z');
        $s = $o < 0 ? '-' : '+'; $o = abs($o);
        return $s . sprintf('%02d', intdiv($o, 3600)) . "'" . sprintf('%02d', intdiv($o % 3600, 60)) . "'";
    }
}

/* ───────────── salesorder.js ───────────── */

final class AppDocs {
    private const LOGO = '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';
    private const STATE_CODE = ['Bihar' => '10', 'Uttar Pradesh' => '09', 'Madhya Pradesh' => '23', 'Chhattisgarh' => '22'];
    private const ITEM_DESC = ['TATA MOTORS HP GENUINE DEF 20L' => 'FG-TATA MOTORS HP GENUINE DEF 20L', 'HP DEF - 1X20L' => 'FG - 20 LTRS Bucket (HPCL)', 'HP DEF - 1X5L' => 'FG - 5 LTRS Can (HPCL)'];
    private const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    private const R = 'normal', B = 'bold', I = 'italic';
    private const HSN = '31021090';
    private const ONES = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'];
    private const TENS = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

    private static function paise($x): float { return AppJs::round(AppJs::num($x) * 100); }
    private static function money(float $p): string { return self::fmt($p / 100, 2); }
    /** num(n, d) */
    private static function fmt($n, int $d): string { return AppJs::locale(AppJs::num($n), $d); }
    private static function desc(string $item): string { return self::ITEM_DESC[$item] ?? ('FG-' . $item); }
    private static function g($o, string $k) { return is_array($o) && array_key_exists($k, $o) ? $o[$k] : null; }
    /** a template-literal / concatenation piece */
    private static function s($v): string { return AppJs::str($v); }

    private static function below1000(int $n): string {
        $h = intdiv($n, 100); $r = $n % 100; $out = [];
        if ($h) $out[] = (self::ONES[$h] ?? 'undefined') . ' Hundred';   // above 999 crore the web prints "undefined": kept identical
        if ($r) $out[] = $r < 20 ? self::ONES[$r] : self::TENS[intdiv($r, 10)] . ($r % 10 ? ' ' . self::ONES[$r % 10] : '');
        return implode(' ', $out);
    }
    /** Indian system: crore / lakh / thousand */
    private static function words(float $p): string {
        $r = (int)floor($p / 100); $ps = (int)fmod($p, 100); $out = [];
        foreach ([[10000000, 'Crore'], [100000, 'Lakh'], [1000, 'Thousand']] as [$u, $name]) {
            $q = intdiv($r, $u);
            if ($q) { $out[] = self::below1000($q) . ' ' . $name; $r %= $u; }
        }
        if ($r) $out[] = self::below1000($r);
        $t = implode(' ', $out) ?: 'Zero';
        if ($ps) $t .= ' and ' . ($ps < 20 ? self::ONES[$ps] : self::TENS[intdiv($ps, 10)] . ($ps % 10 ? ' ' . self::ONES[$ps % 10] : '')) . ' Paise';
        return 'INR ' . $t . ' Only';
    }
    private static function dmy($s): string {
        $s = AppJs::truthy($s) ? self::s($s) : '';
        return preg_match('/^(\d{4})-(\d{2})-(\d{2})/', $s, $m) ? $m[3] . '-' . (self::MON[(int)$m[2] - 1] ?? 'undefined') . '-' . substr($m[1], 2) : '';
    }

    /** One line of text. o.w = exact width to fit, o.scale = horizontal scale %, o.max = squeeze to fit this width, o.r = right-aligned at x */
    private static function T(AppPdf $doc, $s, float $x, float $y, string $f, float $size, array $o = []): float {
        $s = $s === null ? '' : self::s($s);
        if ($s === '') return 0;
        $doc->setFont($f); $doc->setFontSize($size);
        $nat = $doc->getTextWidth($s);
        $sc = array_key_exists('scale', $o) && $o['scale'] !== null ? $o['scale'] : (AppJs::truthy($o['w'] ?? null) ? $o['w'] / $nat * 100 : 100);
        if (AppJs::truthy($o['max'] ?? null) && $nat * $sc / 100 > $o['max']) $sc = $o['max'] / $nat * 100;
        $w = $nat * $sc / 100;
        $x0 = AppJs::truthy($o['r'] ?? null) ? $x - $w : $x;
        $tz = abs($sc - 100) > 0.05;
        if ($tz) $doc->write(AppJs::toFixed((float)$sc, 2) . ' Tz');
        $doc->text($s, $x0, $y);
        if ($tz) $doc->write('100 Tz');
        return $w;
    }
    private static function wrap(AppPdf $doc, $s, string $f, float $size, float $maxW): array {
        $doc->setFont($f); $doc->setFontSize($size);
        $lines = []; $cur = '';
        foreach (AppJs::words(AppJs::truthy($s) ? self::s($s) : '') as $w) {
            $t = $cur !== '' ? $cur . ' ' . $w : $w;
            if ($cur !== '' && $doc->getTextWidth($t) > $maxW) { $lines[] = $cur; $cur = $w; } else $cur = $t;
        }
        if ($cur !== '') $lines[] = $cur;
        return $lines;
    }

    private static function frame(AppPdf $doc): void {
        $doc->setDrawColor(0); $doc->setLineWidth(0.375);
        $L = fn($l) => $doc->line(...$l);
        foreach ([[36.12, 119.64, 273.96, 119.64], [36.12, 195.12, 273.96, 195.12], [274.08, 44.16, 274.08, 270.6],
                  [274.32, 69.48, 388.8, 69.48], [274.32, 94.92, 388.8, 94.92], [274.32, 120.36, 388.8, 120.36], [274.32, 145.8, 388.8, 145.8], [388.8, 44.16, 388.8, 145.92],
                  [388.92, 69.48, 503.52, 69.48], [388.92, 94.92, 503.52, 94.92], [388.92, 120.36, 503.52, 120.36], [388.92, 145.8, 503.52, 145.8],
                  [36, 44.04, 504, 44.04], [36, 270.6, 504, 270.6], [503.88, 44.04, 503.88, 270.72], [36, 44.04, 36, 270.72]] as $l) $L($l);
        foreach ([[36.12, 270.96, 503.88, 270.96], [36.12, 270.72, 503.88, 270.72], [36.12, 293.88, 503.88, 293.88]] as $l) $L($l);
        foreach ([503.88, 36, 50.16, 367.68, 320.52, 200.16, 153, 435.6, 414.84, 273.36] as $x) $doc->line($x, 270.72, $x, 299.64);
        foreach ([503.88, 36, 50.16, 435.6, 414.84, 367.68, 320.52, 273.36, 200.16, 153] as $x) $doc->line($x, 299.64, $x, 483);
        foreach ([50.16, 435.6, 414.84, 367.68, 320.52, 273.36, 200.16, 153] as $x) $doc->line($x, 483.12, $x, 497.28);
        foreach ([[36, 483, 504, 483], [36, 497.28, 504, 497.28], [503.88, 483, 503.88, 497.4], [36, 483, 36, 497.4]] as $l) $L($l);
        foreach ([[270, 643.44, 503.88, 643.44], [270, 643.44, 270, 685.92], [36, 685.92, 504, 685.92], [503.88, 497.4, 503.88, 686.04], [36, 497.4, 36, 686.04]] as $l) $L($l);
    }

    private static function statics(AppPdf $doc, bool $direct): void {
        $R = self::R; $B = self::B;
        self::T($doc, 'SALES ORDER', 224.4, 29.2, $B, 12, ['w' => 86.4]);
        try { $doc->addJpeg(base64_decode(self::LOGO), 36.1, 44.2, 71.3, 59.4); } catch (Throwable $e) {}
        self::T($doc, 'ROHAN ENERGY SOLUTIONS PVT LTD - CHHATISGARH', 110, 56.2, $B, 9.96, ['w' => 159.9]);
        foreach ([['Plot No. 103, Near MRC JAckson ,Tatibandh, Raipur - 492009', 65.5, 159.3], ['Head Office - 6th Floor, S Cube Business Centre,', 74.2, 157.4],
                  ['Opposite Magnum Hospital Institute, Vasant Manket,', 82.8, 160.2], ['Canada Corner, Nashik, Maharashtra - 422005.', 91.4, 156.1],
                  ['GSTIN/UIN: 22AAHCR5321D1ZW', 100.1, 151.8], ['State Name :  Chhattisgarh, Code : 22', 108.7, 160.5], ['E-Mail : rohanenergy2020@gmail.com', 117.4, 159.1]] as $r)
            self::T($doc, $r[0], 110, $r[1], $R, 7.49, ['w' => $r[2]]);
        if ($direct) {
            self::T($doc, 'Despatch To', 38.8, 127.1, $R, 8.19, ['w' => 51.1]);
            self::T($doc, 'Invoice to', 38.8, 202.6, $R, 8.19, ['w' => 38.5]);
        } else {
            self::T($doc, 'Despatch To', 38.8, 127.8, $R, 9, ['w' => 51.1]);
            self::T($doc, 'Invoice to', 38.8, 201.7, $R, 7.2, ['w' => 38.1]);
            foreach ([['GSTIN/UIN', 250.0, 50.1], ['PAN/IT No', 259.1, 50.1], ['State Name', 268.2, 55.2]] as $r) {
                self::T($doc, $r[0], 38.8, $r[1], $R, 7.97, ['w' => $r[2]]);
                self::T($doc, ':', 116.5, $r[1], $R, 7.97, ['scale' => 125]);
            }
        }
        foreach ([['Voucher No.', 276.8, 52.2, 50.3], ["Buyer's Ref.", 276.8, 103.1, 48.9], ['Despatch Through', 276.8, 128.5, 74.4], ['Terms of Delivery', 276.8, 154.0, 70.8],
                  ['Dated', 391.4, 52.2, 24.1], ['Mode/Terms of Payment', 391.4, 77.6, 98.7], ['Other Reference', 391.4, 103.1, 66.9], ['Destination', 391.4, 128.5, 45.4]] as $r)
            self::T($doc, $r[0], $r[1], $r[2], $R, 9, ['w' => $r[3]]);
        self::T($doc, '15 Days', 391.4, 92.3, $B, 9.96, ['w' => 37.4]);
        self::T($doc, 'Sl', 38.8, 280.0, $R, 9.96, ['w' => 8.7]); self::T($doc, 'No.', 38.8, 291.4, $R, 9.96, ['w' => 9.0]);
        foreach ([['Description of Goods', 56.9, 279.1, 9, 84.5], ['HSN/SAC', 156.7, 279.1, 9, 40.0], ['GST', 206.8, 279.1, 9, 18.4], ['Rate', 206.4, 290.5, 9, 19.0],
                  ['Alt. Quantity', 276.0, 279.1, 9, 41.8], ['Quantity', 327.5, 279.1, 9, 33.6], ['Rate', 381.8, 279.1, 9, 19.1], ['per', 418.8, 279.1, 9, 13.1], ['Amount', 454.3, 279.1, 9, 31.2]] as $r)
            self::T($doc, $r[0], $r[1], $r[2], $R, $r[3], ['w' => $r[4]]);
        self::T($doc, 'Total', 130.7, 491.2, $R, 9);
        self::T($doc, 'Amount Chargeable (in words)', 38.8, 505.4, $R, 9, ['w' => 107.9]);
        self::T($doc, 'E. & O.E', 501.6, 505.4, self::I, 9, ['r' => true]);
        self::T($doc, 'for ROHAN ENERGY SOLUTIONS PVT LTD - CHHATISGARH', 275.3, 652.0, $B, 9, ['w' => 224.2]);
        self::T($doc, 'Authorised Signatory', 427.8, 683.8, $R, 9, ['w' => 73.8]);
        self::T($doc, 'This is a Computer Generated Document', 185.0, 699.7, $R, 9, ['w' => 165]);
    }

    private static function addrPhone(array $o): string {
        $tail = implode(', ', array_map([self::class, 's'], array_filter([self::g($o, 'outlet_phone'), self::g($o, 'outlet_pincode')], [AppJs::class, 'truthy'])));
        return implode(' ', array_map([self::class, 's'], array_filter([self::g($o, 'outlet_address'), $tail], [AppJs::class, 'truthy'])));
    }
    private static function partyName(array $o, string $sep): string {
        return AppJs::upper(self::s(AppJs::or(self::g($o, 'outlet'), ''))) . $sep . '(' . self::s(AppJs::or(self::g($o, 'sap_code'), self::g($o, 'ro_code'), '')) . ')';
    }
    private static function codeOf(string $gst, $state): string {
        return preg_match('/^\d{2}/', $gst) ? substr($gst, 0, 2) : self::s(AppJs::or(self::STATE_CODE[self::s($state)] ?? null, ''));
    }

    private static function despatch(AppPdf $doc, array $o): void {
        $R = self::R; $B = self::B;
        $name = self::partyName($o, '');
        $addr = self::addrPhone($o);
        $gst = self::s(AppJs::or(self::g($o, 'outlet_gstin'), ''));
        $code = self::codeOf($gst, self::g($o, 'state'));
        $stateTxt = AppJs::truthy(self::g($o, 'state')) ? self::s($o['state']) . ', Code : ' . $code : '';
        $maxW = 232;
        $tries = [];
        foreach ([100, 88, 76] as $sc) foreach ([9.96, 9.2, 8.5, 7.9, 7.3] as $sz) $tries[] = [$sz, $sc];
        foreach ($tries as $k => [$s, $sc]) {
            $w = $maxW * 100 / $sc;
            $nl = self::wrap($doc, $name, $B, $s, $w); $al = self::wrap($doc, $addr, $R, $s, $w); $lh = $s * 1.1446;
            $n = count($nl) + count($al) + 2;
            if (142.0 + ($n - 1) * $lh > 192.5 && $k < count($tries) - 1) continue;
            $y = 142.0;
            foreach ($nl as $t) { self::T($doc, $t, 38.8, $y, $B, $s, ['scale' => $sc, 'max' => $maxW]); $y += $lh; }
            foreach ($al as $t) { self::T($doc, $t, 38.8, $y, $R, $s, ['scale' => $sc, 'max' => $maxW]); $y += $lh; }
            self::T($doc, 'GSTIN/UIN', 38.8, $y, $R, $s, ['scale' => $sc]); self::T($doc, ':', 116.5, $y, $R, $s); self::T($doc, $gst, 124.2, $y, $R, $s, ['scale' => $sc]); $y += $lh;
            self::T($doc, 'State Name', 38.8, $y, $R, $s, ['scale' => $sc]); self::T($doc, ':', 116.5, $y, $R, $s); self::T($doc, $stateTxt, 124.2, $y, $R, $s, ['scale' => $sc, 'max' => 145]);
            return;
        }
    }

    private static function isDirect(array $o): bool {
        if (self::g($o, 'direct') !== null) return AppJs::truthy($o['direct']);
        foreach ((array)AppJs::or(self::g($o, 'items'), []) as $i) if (self::g($i, 'item') === 'HP DEF - 1X20L') return true;
        return false;
    }

    private static function party(AppPdf $doc, array $o, float $start, float $last, bool $despatchBox): void {
        $R = self::R; $B = self::B;
        $name = self::partyName($o, '');
        $gst = self::s(AppJs::or(self::g($o, 'outlet_gstin'), '')); $pan = self::s(AppJs::or(self::g($o, 'outlet_pan'), ''));
        $code = self::codeOf($gst, self::g($o, 'state'));
        $stateTxt = AppJs::truthy(self::g($o, 'state')) ? self::s($o['state']) . ', Code : ' . $code : '';
        $nl = self::wrap($doc, $name, $B, 9.96, 232); $al = self::wrap($doc, self::addrPhone($o), $R, 9.96, 232);
        $n = count($nl) + count($al) + 3;
        $k = 1.1518;
        $s = min(9.064, ($last - $start) / (($n - 1) * $k)); $p = $s * $k; $sc = 9.96 / $s * 100; $f = $s / 9.064;
        $y = $start;
        foreach ($nl as $i => $t) { self::T($doc, $t, 38.8, $y, $B, $s, ['scale' => $sc, 'max' => 232]); $y += $p + ($i === count($nl) - 1 ? 0.24 * $f : 0); }
        foreach ($al as $t) { self::T($doc, $t, 38.8, $y, $R, $s, ['scale' => $sc, 'max' => 232]); $y += $p; }
        $row = function (string $label, string $val, float $max, bool $small = false) use ($doc, &$y, $s, $sc, $f, $p, $R) {
            $ls = $small ? $s * 0.9036 : $s; $ly = $small ? $y - 0.84 * $f : $y;
            self::T($doc, $label, 38.8, $ly, $R, $ls, ['scale' => $sc]); self::T($doc, ':', $small ? 116.76 : 116.5, $ly, $R, $ls, ['scale' => $sc]);
            self::T($doc, $val, 124.2, $y, $R, $s, ['scale' => $sc, 'max' => $max]); $y += $p;
        };
        $row('GSTIN/UIN', $gst, 150);
        $row('PAN/IT No', $pan, 150, $despatchBox);
        $row('State Name', $stateTxt, 145);
    }

    private static function invoiceTo(AppPdf $doc, array $o): void {
        $gst = self::s(AppJs::or(self::g($o, 'invoice_gstin'), '')); $pan = self::s(AppJs::or(self::g($o, 'invoice_pan'), ''));
        $st = AppJs::or(self::g($o, 'invoice_state'), self::g($o, 'state'), '');
        $code = self::codeOf($gst, $st);
        $stateTxt = AppJs::truthy(AppJs::or(self::g($o, 'invoice_name'), $gst, self::g($o, 'invoice_address'))) ? (AppJs::truthy($st) ? self::s($st) . ', Code : ' . $code : '') : '';
        $k = 1;
        for (;;) { $lines = self::wrap($doc, self::g($o, 'invoice_address'), self::R, 7.968 * $k, 232 / 1.25 * 1); if (count($lines) <= 3 || $k < 0.5) break; $k -= 0.1; }
        self::T($doc, self::g($o, 'invoice_name'), 38.8, 212.88, self::B, 7.81, ['scale' => 105.9, 'max' => 232]);
        foreach ($lines as $i => $t) self::T($doc, $t, 38.8, 222.36 + $i * 9.12, self::R, 7.968 * $k, ['scale' => 125 / $k, 'max' => 232]);
        self::T($doc, $gst, 124.2, 250.0, self::R, 7.97, ['scale' => 125, 'max' => 150]);
        self::T($doc, $pan, 124.2, 259.1, self::R, 7.97, ['scale' => 125, 'max' => 150]);
        self::T($doc, $stateTxt, 124.2, 268.2, self::R, 7.97, ['scale' => 125, 'max' => 145]);
    }

    private static function billQty(array $i, bool $net): float {
        if (self::g($i, 'paid') !== null) return AppJs::num($i['paid']);
        return $net ? AppJs::num(self::g($i, 'ea')) - AppJs::num(AppJs::or(self::g($i, 'foc'), 0)) : AppJs::num(self::g($i, 'ea'));
    }
    private static function gstOf(array $i): float { return AppJs::num(self::g($i, 'gst') === null ? 18 : $i['gst']); }
    private static function gstText(array $i): string {
        $g = self::g($i, 'gst');
        $digits = fmod(AppJs::num($g), 1) == 0 ? 0 : 2;   // 0===(it.gst%1)
        return self::fmt($g === null ? 18 : $g, $digits) . ' %';
    }
    private static function sameState(array $o, ?string $buyerGstin, $gstin): bool {
        if ($buyerGstin !== null && preg_match('/^\d{2}/', $buyerGstin)) return substr($buyerGstin, 0, 2) === '22';
        $og = AppJs::trim(self::s(AppJs::or(self::g($o, 'outlet_gstin'), '')));
        if (preg_match('/^\d{2}/', $og)) return substr($og, 0, 2) === '22';
        if (AppJs::truthy(self::g($o, 'state'))) return self::g($o, 'state') === 'Chhattisgarh';
        return (bool)preg_match('/^22/', self::s(AppJs::or($gstin, '')));
    }
    /** the amounts in paise, or null while a line has no rate */
    private static function money_(array $o, $buyerGstin, bool $net): ?array {
        $its = (array)AppJs::or(self::g($o, 'items'), []);
        if (!$its) return null;
        foreach ($its as $i) if (!(AppJs::num(self::g($i, 'rate')) > 0)) return null;
        $gstin = $buyerGstin !== null ? $buyerGstin : (self::isDirect($o) ? AppJs::or(self::g($o, 'outlet_gstin'), '') : AppJs::or(self::g($o, 'invoice_gstin'), self::g($o, 'outlet_gstin'), ''));
        $intra = self::sameState($o, $buyerGstin === null ? null : self::s($buyerGstin), $gstin);
        $lines = array_map(fn($i) => self::paise(AppJs::num($i['rate']) * self::billQty($i, $net)), $its);
        $groups = [];
        foreach ($its as $k => $i) { $g = AppJs::numStr(self::gstOf($i)); $groups[$g] = ($groups[$g] ?? 0) + $lines[$k]; }
        $taxes = []; $total = 0;
        foreach ($lines as $l) $total = $total + $l;
        $taxable = $total;
        foreach (self::sortedGroups($groups) as [$g, $amt]) {
            if ($intra) { $c = AppJs::round($amt * $g / 200); $taxes[] = ['CGST', $g / 2, $c]; $taxes[] = ['SGST', $g / 2, $c]; $total += 2 * $c; }
            else { $tax = AppJs::round($amt * $g / 100); $taxes[] = ['IGST', $g, $tax]; $total += $tax; }
        }
        return ['lines' => $lines, 'taxes' => $taxes, 'total' => $total, 'taxable' => $taxable];
    }
    /** Object.keys(groups).map(Number).sort((a, b) => a - b) */
    private static function sortedGroups(array $groups): array {
        $out = [];
        foreach ($groups as $k => $v) $out[] = [AppJs::num((string)$k), $v];
        usort($out, fn($a, $b) => $a[0] <=> $b[0]);
        return $out;
    }
    private static function perCarton(array $it): int {
        $ea = AppJs::num(self::g($it, 'ea'));
        return $ea > 0 && AppJs::round(AppJs::num(self::g($it, 'vol')) / $ea) == 5 ? 4 : 1;
    }
    /** "(20 box)" under the cans of the 5 L */
    private static function boxText(array $it, float $qty): string {
        $per = self::perCarton($it);
        return $per > 1 && $qty > 0 && fmod($qty, $per) == 0 ? '(' . self::fmt($qty / $per, 0) . ' box)' : '';
    }

    private static function items(AppPdf $doc, array $o): void {
        $R = self::R; $B = self::B;
        $top = 299.64;
        $m = self::money_($o, null, true);
        foreach ((array)AppJs::or(self::g($o, 'items'), []) as $i => $it) {
            $qty = self::billQty($it, true);
            $ea = AppJs::num(self::g($it, 'ea')); $vol = AppJs::num(self::g($it, 'vol'));
            $qvol = AppJs::truthy(self::g($it, 'ea')) ? $vol / $ea * $qty : 0;
            $d = self::desc(self::s($it['item']));
            $lines = self::wrap($doc, $d, $B, 9.96, 95.5); $bx = self::boxText($it, $qty); $h = max($bx !== '' ? 2 : 1, count($lines)) * 11.88;
            $doc->setFillColor(239, 239, 239); $doc->rect(36.12, $top, 467.76, $h, 'F');
            self::T($doc, (string)($i + 1), 42.5, $top + 8.86, $R, 9.96);
            foreach ($lines as $j => $t) self::T($doc, $t, 52.9, $top + 9.26 + $j * 11.85, $B, 9.96);
            self::T($doc, self::fmt($qvol, 3) . ' Litre', 318.3, $top + 9.26, $B, 9.96, ['scale' => 70, 'r' => true, 'max' => 44]);
            self::T($doc, self::fmt($qty, 0) . ' NOS', 365.4, $top + 9.26, $B, 9.96, ['r' => true, 'max' => 44]);
            if ($bx !== '') self::T($doc, $bx, 365.4, $top + 9.26 + 11.85, $B, 9.96, ['r' => true, 'max' => 44]);
            self::T($doc, 'NOS', 417.5, $top + 8.06, $R, 9, ['scale' => 81]);
            self::T($doc, self::HSN, 156.7, $top + 9.26, $R, 9.96, ['max' => 46]);
            if ($m) {
                self::T($doc, self::gstText($it), 229, $top + 9.26, $R, 9.96, ['r' => true, 'max' => 27]);
                self::T($doc, self::fmt(AppJs::num($it['rate']), 2), 412, $top + 9.26, $R, 9.96, ['r' => true, 'max' => 44]);
                self::T($doc, self::money($m['lines'][$i]), 501.4, $top + 9.26, $B, 9.96, ['r' => true, 'max' => 62]);
            }
            $top += $h + 5.88;
            $foc = self::g($it, 'paid') !== null ? AppJs::num(AppJs::or(self::g($it, 'foc'), 0)) : 0;
            if ($foc > 0) {
                $fl = self::wrap($doc, $d . ' - FOC', $B, 9.96, 95.5); $fh = max(1, count($fl)) * 11.88;
                $doc->setFillColor(239, 239, 239); $doc->rect(36.12, $top, 467.76, $fh, 'F');
                foreach ($fl as $j => $t) self::T($doc, $t, 52.9, $top + 9.26 + $j * 11.85, $B, 9.96);
                self::T($doc, self::fmt(AppJs::truthy(self::g($it, 'ea')) ? $vol / $ea * $foc : 0, 3) . ' Litre', 318.3, $top + 9.26, $B, 9.96, ['scale' => 70, 'r' => true, 'max' => 44]);
                self::T($doc, self::fmt($foc, 0) . ' NOS', 365.4, $top + 9.26, $B, 9.96, ['r' => true, 'max' => 44]);
                self::T($doc, 'NOS', 417.5, $top + 8.06, $R, 9, ['scale' => 81]);
                self::T($doc, self::HSN, 156.7, $top + 9.26, $R, 9.96, ['max' => 46]);
                if ($m) {
                    self::T($doc, self::gstText($it), 229, $top + 9.26, $R, 9.96, ['r' => true, 'max' => 27]);
                    self::T($doc, 'FOC', 412, $top + 9.26, $R, 9.96, ['r' => true, 'max' => 44]);
                    self::T($doc, self::money(0), 501.4, $top + 9.26, $B, 9.96, ['r' => true, 'max' => 62]);
                }
                $top += $fh + 5.88;
            }
        }
        if ($m) {
            self::T($doc, 'Taxable value', 148, $top + 9.26, 'bolditalic', 9.96, ['r' => true]);
            self::T($doc, self::money($m['taxable']), 501.4, $top + 9.26, $B, 9.96, ['r' => true, 'max' => 62]);
            $top += 11.88;
            foreach ($m['taxes'] as $t) {
                self::T($doc, $t[0], 148, $top + 9.26, 'bolditalic', 9.96, ['r' => true]);
                self::T($doc, self::fmt($t[1], fmod($t[1], 1) != 0 ? 1 : 0), 412, $top + 9.26, $R, 9.96, ['r' => true, 'max' => 30]);
                self::T($doc, '%', 419, $top + 8.06, $R, 9);
                self::T($doc, self::money($t[2]), 501.4, $top + 9.26, $B, 9.96, ['r' => true, 'max' => 62]);
                $top += 11.88;
            }
        }
        self::T($doc, self::fmt(self::g($o, 'total_vol'), 3) . ' Litre', 318.3, 492.4, $B, 9.96, ['scale' => 70, 'r' => true, 'max' => 44]);
        self::T($doc, self::fmt(self::g($o, 'total_ea'), 0) . ' NOS', 365.4, 492.4, $B, 9.96, ['r' => true, 'max' => 44]);
        if ($m) {
            self::T($doc, self::money($m['total']), 501.4, 492.4, $B, 9.96, ['r' => true, 'max' => 62]);
            foreach (self::wrap($doc, self::words($m['total']), $B, 9.96, 460) as $k => $t) self::T($doc, $t, 38.8, 518.2 + $k * 11.9, $B, 9.96);
        }
    }

    private static function safe($s): string {
        $s = AppJs::truthy($s) ? self::s($s) : '';
        return AppJs::trim(preg_replace('/' . AppJs::WS . '+/u', ' ', preg_replace('/[^A-Za-z0-9 _.-]+/u', ' ', $s)));
    }

    /** The Sales Order: [pdf bytes, file name] (OM_SO.make) */
    public static function salesOrder(array $o, bool $compress = true): array {
        $doc = new AppPdf('letter', $compress);
        $direct = self::isDirect($o);
        self::items($doc, $o);
        self::statics($doc, $direct);
        self::T($doc, self::dmy(self::g($o, 'order_date')), 391.4, 66.8, self::B, 9.96);
        self::T($doc, self::g($o, 'voucher_no'), 276.8, 66.8, self::B, 9.96, ['max' => 108]);
        self::T($doc, self::g($o, 'voucher_no'), 276.8, 117.3, self::B, 9.96, ['max' => 108]);
        if ($direct) { self::party($doc, $o, 140.04, 192.6, true); self::party($doc, $o, 215.52, 268.1, false); }
        else { self::despatch($doc, $o); self::invoiceTo($doc, $o); }
        self::frame($doc);
        $base = ($b = self::safe(self::g($o, 'outlet'))) !== '' ? $b : ('Sales Order ' . self::safe(self::g($o, 'ref')));   // "0" is a name in JavaScript
        $doc->setTitle($base);
        return [$doc->output(), $base . '.pdf'];
    }

    /** invDefaults for the app's Edit Tax Invoice form ($o with JSON types) */
    public static function invDefaultsOf(array $o): array { return self::invDefaults($o); }

    /** The generated (uncorrected) value of every field a Rohan officer may correct on the Tax Invoice (OM_SO.invDefaults) */
    private static function invDefaults(array $o): array {
        $cons = ['name' => self::partyName($o, ' '), 'addr' => self::addrPhone($o), 'gstin' => AppJs::or(self::g($o, 'outlet_gstin'), ''), 'state' => AppJs::or(self::g($o, 'state'), '')];
        $buy = self::isDirect($o) ? $cons : ['name' => AppJs::or(self::g($o, 'invoice_name'), $cons['name']), 'addr' => AppJs::or(self::g($o, 'invoice_address'), $cons['addr']),
            'gstin' => AppJs::or(self::g($o, 'invoice_gstin'), ''), 'state' => AppJs::or(self::g($o, 'invoice_state'), self::g($o, 'state'), '')];
        return ['inv_date' => AppJs::or(self::g($o, 'order_date'), ''), 'order_date' => AppJs::or(self::g($o, 'order_date'), ''), 'despatch_doc_date' => '', 'ack_date' => '', 'irn' => '', 'ack_no' => '',
            'challan_no' => '', 'terms_payment' => '15 Days', 'other_ref' => AppJs::truthy(self::g($o, 'invoice_no')) ? AppJs::or(self::g($o, 'voucher_no'), '') : '',
            'order_no' => AppJs::or(self::g($o, 'ref'), ''), 'despatch_doc_no' => '', 'despatch_through' => '', 'destination' => AppJs::or(self::g($o, 'district'), ''), 'bl_no' => '',
            'vehicle_no' => '', 'terms_delivery' => '',
            'consignee_name' => $cons['name'], 'consignee_addr' => $cons['addr'], 'consignee_gstin' => $cons['gstin'], 'consignee_state' => $cons['state'],
            'buyer_name' => $buy['name'], 'buyer_addr' => $buy['addr'], 'buyer_gstin' => $buy['gstin'], 'buyer_state' => $buy['state']];
    }

    /** The Tax Invoice: [pdf bytes, file name] (OM_SO.makeInvoice). $qrUrl: what its QR code opens (invoice.html?t=...), null = no QR code. */
    public static function taxInvoice(array $o, ?string $qrUrl, bool $compress = true): array {
        $R = self::R; $B = self::B; $I = self::I;
        $D = self::invDefaults($o);
        $E = AppJs::truthy(self::g($o, 'invoice_edits')) ? $o['invoice_edits'] : [];
        if (!is_array($E)) $E = [];
        $V = fn($k) => array_key_exists($k, $E) ? $E[$k] : $D[$k];
        if (AppJs::truthy($E['items'] ?? null) && is_array($E['items'])) {
            $o['items'] = array_map(fn($i) => AppJs::truthy($E['items'][self::s(self::g($i, 'item'))] ?? null) ? array_merge($i, $E['items'][self::s($i['item'])]) : $i, (array)AppJs::or(self::g($o, 'items'), []));
        }
        $doc = new AppPdf('a4', $compress);
        $X0 = 30; $X1 = 568; $XM = 353; $XR = 459;
        $doc->setDrawColor(0); $doc->setLineWidth(0.5);
        $line = fn($a, $b, $c, $d) => $doc->line($a, $b, $c, $d);
        $box = fn($x, $y, $w, $h) => $doc->rect($x, $y, $w, $h);
        $txt = function ($s, $x, $y, $f = null, $sz = null, $al = null) use ($doc) {
            $doc->setFont($f ?: self::R); $doc->setFontSize($sz ?: 8);
            $doc->text($s === null ? '' : self::s($s), $x, $y, $al ?: null);
        };
        $fit = fn($s, $f, $sz, $w) => self::wrap($doc, $s, $f, $sz, $w);
        $direct = self::isDirect($o);
        $m = self::money_($o, array_key_exists('buyer_gstin', $E) ? $E['buyer_gstin'] : null, false);
        $outletParty = ['name' => $V('consignee_name'), 'addr' => $V('consignee_addr'), 'gstin' => $V('consignee_gstin'), 'state' => $V('consignee_state')];
        $buyer = ['name' => $V('buyer_name'), 'addr' => $V('buyer_addr'), 'gstin' => $V('buyer_gstin'), 'state' => $V('buyer_state')];
        $stateOf = function ($p) {
            $g = self::s($p['gstin']);
            $c = preg_match('/^\d{2}/', $g) ? substr($g, 0, 2) : self::s(AppJs::or(self::STATE_CODE[self::s($p['state'])] ?? null, ''));
            return AppJs::truthy($p['state']) ? self::s($p['state']) . ', Code : ' . $c : '';
        };

        $txt('Tax Invoice', 297.5, 20, $B, 10, 'center');
        $txt('e-Invoice', $X1, 20, $B, 8, 'right');
        foreach ([['IRN', 86], ['Ack No.', 106], ['Ack Date', 116]] as $r) { $txt($r[0], $X0 + 4, $r[1], $R, 8); $txt(':', $X0 + 52, $r[1], $R, 8); }
        foreach ([[$V('irn'), 86], [$V('ack_no'), 106], [self::dmy($V('ack_date')), 116]] as $r) if (AppJs::truthy($r[0])) $txt($r[0], $X0 + 58, $r[1], $B, 8);
        if (AppJs::truthy(self::g($o, 'doc_token')) && $qrUrl !== null) {
            $qr = new AppQr(0, 'M'); $qr->addData($qrUrl); $qr->make();
            $n = $qr->getModuleCount(); $sz = 96; $q = $sz / ($n + 2); $qx = $X1 - $sz; $qy = 30;
            $doc->setFillColor(0, 0, 0);
            for ($r = 0; $r < $n; $r++) for ($c = 0; $c < $n; $c++) if ($qr->isDark($r, $c)) $doc->rect($qx + ($c + 1) * $q, $qy + ($r + 1) * $q, $q + 0.15, $q + 0.15, 'F');
        }

        $top = 132; $H = 236;
        $box($X0, $top, $X1 - $X0, $H);
        $line($XM, $top, $XM, $top + $H);
        $y = $top + 9;
        $txt('ROHAN ENERGY SOLUTIONS PVT LTD - CHHATISGARH', $X0 + 3, $y, $B, 7.5); $y += 9.6;
        foreach (['Plot No. 103, Near MRC JAckson ,Tatibandh, Raipur - 492009', 'Head Office - 6th Floor, S Cube Business Centre,', 'Opposite Magnum Hospital Institute, Vasant Manket,',
                  'Canada Corner, Nashik, Maharashtra - 422005.', 'GSTIN/UIN: 22AAHCR5321D1ZW', 'State Name :  Chhattisgarh, Code : 22', 'E-Mail : rohanenergy2020@gmail.com'] as $t) { $txt($t, $X0 + 3, $y, $R, 7.5); $y += 9.4; }
        $party = function ($label, $p, $y0) use ($txt, $fit, $X0, $XM, $stateOf, $R, $B) {
            $yy = $y0 + 8;
            $txt($label, $X0 + 3, $yy, $R, 7.5); $yy += 10;
            foreach (array_slice($fit($p['name'], $B, 8, $XM - $X0 - 8), 0, 2) as $t) { $txt($t, $X0 + 3, $yy, $B, 8); $yy += 9.4; }
            foreach (array_slice($fit($p['addr'], $R, 7.5, $XM - $X0 - 8), 0, 3) as $t) { $txt($t, $X0 + 3, $yy, $R, 7.5); $yy += 9; }
            $txt('GSTIN/UIN', $X0 + 3, $yy, $R, 7.5); $txt(': ' . self::s($p['gstin']), $X0 + 70, $yy, $R, 7.5); $yy += 9;
            $txt('State Name', $X0 + 3, $yy, $R, 7.5); $txt(': ' . $stateOf($p), $X0 + 70, $yy, $R, 7.5);
        };
        $party('Consignee', $outletParty, $top + 82);
        $party('Buyer', $buyer, $top + 160);
        $rh = 21;
        $invNo = AppJs::or(self::g($o, 'invoice_no'), self::g($o, 'voucher_no'));
        $cells = [['Invoice No.', $invNo, 'Dated', self::dmy($V('inv_date'))], ['Challan No', $V('challan_no'), 'Mode/Terms of Payment', $V('terms_payment')], ["Supplier's Ref.", $invNo, 'Other Reference', $V('other_ref')],
                  ['Order No.', $V('order_no'), 'Dated', self::dmy($V('order_date'))], ['Despatch Doc No', $V('despatch_doc_no'), 'Dated', self::dmy($V('despatch_doc_date'))],
                  ['Despatch Through', $V('despatch_through'), 'Destination', $V('destination')], ['Bill of Lading/LR-RR No.', $V('bl_no'), 'Motor Vehicle No.', $V('vehicle_no')]];
        foreach ($cells as $r => $c) {
            $yy = $top + $r * $rh;
            if ($r) $line($XM, $yy, $X1, $yy);
            $txt($c[0], $XM + 3, $yy + 8, $R, 7.5); $txt($fit($c[1], $B, 8, $XR - $XM - 6)[0] ?? '', $XM + 3, $yy + 17, $B, 8, null);
            $txt($c[2], $XR + 3, $yy + 8, $R, 7.5); $txt($fit($c[3], $B, 8, $X1 - $XR - 6)[0] ?? '', $XR + 3, $yy + 17, $B, 8);
        }
        $line($XR, $top, $XR, $top + 7 * $rh); $line($XM, $top + 7 * $rh, $X1, $top + 7 * $rh);
        $txt('Terms of Delivery', $XM + 3, $top + 7 * $rh + 9, $R, 7.5);
        foreach (array_slice($fit($V('terms_delivery'), $B, 8, $X1 - $XM - 8), 0, 6) as $k => $t) $txt($t, $XM + 3, $top + 7 * $rh + 20 + $k * 9.4, $B, 8);

        $hy = $top + $H; $cols = [$X0, 43, $XM, 397, 440, 486, 505, $X1];
        $box($X0, $hy, $X1 - $X0, 18);
        foreach (array_slice($cols, 1, -1) as $x) $line($x, $hy, $x, $hy + 18);
        $txt('SI', $X0 + 3, $hy + 8, $R, 7.5); $txt('No.', $X0 + 3, $hy + 15, $R, 6);
        foreach ([['Description of Goods', 198, 'center'], ['HSN/SAC', $XM + 3], ['Quantity', $cols[3] + 3], ['Rate', $cols[4] + 3], ['per', $cols[5] + 3], ['Amount', $cols[6] + 3]] as $c)
            $txt($c[0], $c[1], $hy + 12, $R, 7.5, $c[2] ?? null);
        $bodyTop = $hy + 18; $bodyBot = 549;
        $box($X0, $bodyTop, $X1 - $X0, $bodyBot - $bodyTop);
        foreach (array_slice($cols, 1, -1) as $x) $line($x, $bodyTop, $x, $bodyBot);
        $ry = $bodyTop + 14;
        foreach ((array)AppJs::or(self::g($o, 'items'), []) as $i => $it) {
            $txt($i + 1, $X0 + 4, $ry, $R, 8);
            $dl = $fit(self::desc(self::s($it['item'])), $B, 8, $XM - 43 - 8);
            foreach ($dl as $j => $t) $txt($t, 46, $ry + $j * 9.5, $B, 8);
            $txt(self::HSN, $XM + 3, $ry, $R, 8);
            $bq = self::g($it, 'ea');
            $txt(self::fmt($bq, 0) . ' NOS', $cols[4] - 3, $ry, $B, 8, 'right'); $txt('(' . self::fmt(self::g($it, 'vol'), 0) . ' litre)', $cols[4] - 3, $ry + 9, 'italic', 7, 'right');
            $txt('NOS', $cols[5] + 3, $ry, $R, 7);
            $bx = self::boxText($it, AppJs::num($bq)); if ($bx !== '') $txt($bx, $cols[4] - 3, $ry + 18, $B, 8, 'right');
            if ($m) {
                $txt(self::fmt(AppJs::truthy($bq) ? AppJs::round($m['lines'][$i] / AppJs::num($bq)) / 100 : 0, 2), $cols[5] - 3, $ry, $R, 8, 'right');
                $txt(self::money($m['lines'][$i]), $X1 - 3, $ry, $B, 8, 'right');
            }
            $ry += max(count($dl) * 9.5, $bx !== '' ? 28 : 20) + 8;
        }
        $ry += 14;
        $rounded = null;
        if ($m) {
            foreach ($m['taxes'] as $t) {
                $r = self::fmt($t[1], fmod($t[1], 1) != 0 ? 1 : 0);
                $txt('OUTPUT ' . $t[0] . ' @' . $r . '%', $XM - 4, $ry, 'bolditalic', 8, 'right'); $txt($r, $cols[5] - 3, $ry, 'italic', 8, 'right'); $txt('%', $cols[5] + 3, $ry, 'italic', 8);
                $txt(self::money($t[2]), $X1 - 3, $ry, $B, 8, 'right'); $ry += 10.5;
            }
            $rounded = AppJs::round($m['total'] / 100) * 100;
            $ro = $rounded - $m['total'];
            if ($ro != 0) {
                $txt('Less :', $X0 + 22, $ry + 2, 'italic', 7.5); $txt('Rounded Off', $XM - 4, $ry + 2, 'bolditalic', 8, 'right');
                $txt(($ro < 0 ? '(-)' : '(+)') . self::fmt(abs($ro) / 100, 2), $X1 - 3, $ry + 2, $B, 8, 'right');
            }
        }
        $tY = $bodyBot; $box($X0, $tY, $X1 - $X0, 16);
        foreach (array_slice($cols, 1, -1) as $x) $line($x, $tY, $x, $tY + 16);
        $txt('Total', $XM - 4, $tY + 11, $R, 8, 'right');
        $txt(self::fmt(self::g($o, 'total_ea'), 0) . ' NOS', $cols[4] - 3, $tY + 11, $B, 8, 'right');
        if ($m) $txt('Rs. ' . self::money($rounded), $X1 - 3, $tY + 11, $B, 9, 'right');
        $wY = $tY + 16; $box($X0, $wY, $X1 - $X0, 25);
        $txt('Amount Chargeable (in words)', $X0 + 3, $wY + 8, $R, 7); $txt('E. & O.E', $X1 - 3, $wY + 8, $I, 7, 'right');
        if ($m) foreach ($fit(self::words($rounded), $B, 8, $X1 - $X0 - 8) as $k => $t) $txt($t, $X0 + 3, $wY + 19 + $k * 9.5, $B, 8);
        $yy = $wY + 25 + 3;
        if ($m) {
            $intra = false;
            foreach ($m['taxes'] as $t) if ($t[0] === 'CGST') $intra = true;
            $sc = $intra ? [$X0, 310, 360, 385, 445, 470, 518, $X1] : [$X0, 330, 400, 445, 505, $X1];
            $hh = 22;
            $box($X0, $yy, $X1 - $X0, $hh);
            foreach (array_slice($sc, 1, -1) as $i => $x) { if ($i === 2 || ($intra && $i === 4)) $line($x, $yy + $hh / 2, $x, $yy + $hh); else $line($x, $yy, $x, $yy + $hh); }
            $txt('HSN/SAC', ($sc[0] + $sc[1]) / 2, $yy + 13, $R, 7, 'center');
            if ($intra) {
                $txt('Taxable', $sc[2] - 3, $yy + 9, $R, 7, 'right'); $txt('Value', $sc[2] - 3, $yy + 18, $R, 7, 'right');
                $txt('CGST', ($sc[2] + $sc[4]) / 2, $yy + 8, $R, 7, 'center'); $line($sc[2], $yy + $hh / 2, $sc[4], $yy + $hh / 2);
                $txt('Rate', $sc[3] - 3, $yy + 18, $R, 7, 'right'); $txt('Amount', $sc[4] - 3, $yy + 18, $R, 7, 'right');
                $txt('SGST/UTGST', ($sc[4] + $sc[6]) / 2, $yy + 8, $R, 7, 'center'); $line($sc[4], $yy + $hh / 2, $sc[6], $yy + $hh / 2);
                $txt('Rate', $sc[5] - 3, $yy + 18, $R, 7, 'right'); $txt('Amount', $sc[6] - 3, $yy + 18, $R, 7, 'right');
                $txt('Total', $sc[7] - 3, $yy + 9, $R, 7, 'right'); $txt('Tax Amount', $sc[7] - 3, $yy + 18, $R, 7, 'right');
            } else {
                $txt('Taxable', $sc[2] - 3, $yy + 9, $R, 7, 'right'); $txt('Value', $sc[2] - 3, $yy + 18, $R, 7, 'right');
                $txt('IGST', ($sc[2] + $sc[4]) / 2, $yy + 8, $R, 7, 'center'); $line($sc[2], $yy + $hh / 2, $sc[4] - 0, $yy + $hh / 2);
                $txt('Rate', $sc[3] - 3, $yy + 18, $R, 7, 'right'); $txt('Amount', $sc[4] - 3, $yy + 18, $R, 7, 'right');
                $txt('Total', $sc[5] - 3, $yy + 9, $R, 7, 'right'); $txt('Tax Amount', $sc[5] - 3, $yy + 18, $R, 7, 'right');
            }
            $yy += $hh;
            $row = function (array $vals, string $f) use ($box, $line, $txt, $X0, $X1, $sc, &$yy) {
                $box($X0, $yy, $X1 - $X0, 12);
                foreach (array_slice($sc, 1, -1) as $x) $line($x, $yy, $x, $yy + 12);
                foreach ($vals as $i => $t) {
                    if ($t === '') continue;
                    if ($i === 0 && $f === self::R) $txt($t, $X0 + 3, $yy + 9, $f, 7.5);
                    else $txt($t, ($i === 0 ? $sc[1] : $sc[$i + 1]) - 3, $yy + 9, $f, 7.5, 'right');
                }
                $yy += 12;
            };
            $groups = [];
            foreach ((array)AppJs::or(self::g($o, 'items'), []) as $k => $it) { $g = AppJs::numStr(self::gstOf($it)); $groups[$g] = ($groups[$g] ?? 0) + $m['lines'][$k]; }
            $tVal = 0; $tHalf = 0; $tTax = 0;
            foreach (self::sortedGroups($groups) as [$g, $amt]) {
                $tVal += $amt;
                if ($intra) { $h = AppJs::round($amt * $g / 200); $rt = self::fmt($g / 2, fmod($g / 2, 1) != 0 ? 1 : 0) . '%'; $tHalf += $h; $tTax += 2 * $h; $row([self::HSN, self::money($amt), $rt, self::money($h), $rt, self::money($h), self::money(2 * $h)], $R); }
                else { $t = AppJs::round($amt * $g / 100); $rt = self::fmt($g, fmod($g, 1) != 0 ? 1 : 0) . '%'; $tTax += $t; $row([self::HSN, self::money($amt), $rt, self::money($t), self::money($t)], $R); }
            }
            $row($intra ? ['Total', self::money($tVal), '', self::money($tHalf), '', self::money($tHalf), self::money($tTax)] : ['Total', self::money($tVal), '', self::money($tTax), self::money($tTax)], $B);
            $txt('Tax Amount (in words) :', $X0 + 3, $yy + 13, $R, 8);
            foreach (array_slice($fit(self::words($tTax), $B, 8.5, $X1 - $X0 - 120), 0, 1) as $t) $txt($t, $X0 + 92, $yy + 13, $B, 8.5);
            $txt("Company's PAN :", $X0 + 3, $yy + 25, $R, 8); $txt('AAHCR5321D', $X0 + 92, $yy + 25, $B, 8);
            $dY = $yy + 32;
        } else {
            $txt('Rate and tax are blank: the price of an item has not been set yet.', $X0 + 3, $yy + 12, $I, 8);
            $dY = $yy + 24;
        }
        $box($X0, $dY, $X1 - $X0, 34); $line($XM - 100, $dY, $XM - 100, $dY + 34);
        $txt('Declaration', $X0 + 3, $dY + 8, $R, 7);
        foreach ($fit('We declare that this invoice shows the actual price of the goods described and that all particulars are true and correct.', $R, 7.5, $XM - 100 - $X0 - 8) as $k => $t) $txt($t, $X0 + 3, $dY + 17 + $k * 8.5, $R, 7.5);
        $txt('for ROHAN ENERGY SOLUTIONS PVT LTD - CHHATISGARH', $XM - 97, $dY + 10, $B, 7.5);
        $txt('Authorised Signatory', $X1 - 3, $dY + 30, $R, 7, 'right');
        $txt('SUBJECT TO NASHIK JURISDICTION', 297.5, $dY + 48, $R, 7.5, 'center');
        $txt('This is a Computer Generated Invoice', 297.5, $dY + 62, $R, 7.5, 'center');
        $base = AppJs::trim('Tax Invoice ' . (($b = self::safe($invNo)) !== '' ? $b : self::safe(self::g($o, 'ref'))) . ' ' . self::safe(self::g($o, 'outlet')));
        $doc->setTitle($base);
        return [$doc->output(), $base . '.pdf'];
    }
}
