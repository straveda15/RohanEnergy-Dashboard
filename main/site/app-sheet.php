<?php
/**
 * Mobile app: reading an uploaded Excel / CSV file on the server the way the web reads it in the browser.
 *
 * The web reads an upload with SheetJS 0.18.5 (site/xlsx.mini.min.js) and then turns the rows into what it sends (e.g. sapuRead in orders.js for the
 * SAP Numbers upload). The app sends the file itself; this file copies both steps, so the server gets the rows the web would have sent:
 *   AppSheet::firstSheet()  = XLSX.read(file) + sheet_to_json(first sheet, {header:1, raw:true, defval:null, blankrows:true})
 *   AppSheet::sapRows()     = sapuRead() of orders.js (same checks, same messages)
 * Like the web's build of SheetJS (the "mini" one), it reads .xlsx / .xlsm and CSV / text; an old .xls cannot be read (the web cannot either).
 * Only zlib is needed (no zip extension). tools/sheet_compare checks it against the web's own code.
 * CSV: a value is taken as a date the way Safari's JavaScript takes it (browsers differ here; the SAP sheet has no dates).
 *
 * KEEP IN STEP WITH orders.js (sapuRead, hdrKey) and xlsx.mini.min.js.
 */

require_once __DIR__ . '/app-js.php';
require_once __DIR__ . '/app-ssf.php';

final class AppSheetError extends RuntimeException {}

/** A zip archive read with zlib only (stored and deflated entries). */
final class AppZip {
    /** @var array<string, array{0:int,1:int,2:int,3:int}> name => [method, compressed size, size, local header offset] */
    private array $entries = [];

    public function __construct(private string $data) {
        $n = strlen($data);
        $eocd = strrpos($data, "PK\x05\x06");   // the end-of-directory record, the last one in the file
        if ($eocd === false || $eocd < $n - 65557) throw new AppSheetError('not a zip');
        $e = unpack('vdisk/vcdisk/ventries/vtotal/Vsize/Voffset/vcomment', substr($data, $eocd + 4, 18));
        $p = $e['offset'];
        for ($i = 0; $i < $e['total']; $i++) {
            if (substr($data, $p, 4) !== "PK\x01\x02") throw new AppSheetError('bad zip directory');
            $c = unpack('vmade/vneed/vflags/vmethod/vtime/vdate/Vcrc/Vcsize/Vsize/vnlen/velen/vclen/vdisk/vint/Vext/Voffset', substr($data, $p + 4, 42));
            $name = substr($data, $p + 46, $c['nlen']);
            $this->entries[$name] = [$c['method'], $c['csize'], $c['size'], $c['offset']];
            $p += 46 + $c['nlen'] + $c['elen'] + $c['clen'];
        }
    }
    public function has(string $name): bool { return isset($this->entries[$name]) || $this->find($name) !== null; }
    /** SheetJS finds entries without regard to case and to a leading slash */
    private function find(string $name): ?string {
        $want = strtolower(ltrim($name, '/'));
        foreach ($this->entries as $k => $_) if (strtolower(ltrim($k, '/')) === $want) return $k;
        return null;
    }
    public function get(string $name): ?string {
        $k = isset($this->entries[$name]) ? $name : $this->find($name);
        if ($k === null) return null;
        [$method, $csize, $size, $off] = $this->entries[$k];
        if (substr($this->data, $off, 4) !== "PK\x03\x04") throw new AppSheetError('bad zip entry');
        $h = unpack('vnlen/velen', substr($this->data, $off + 26, 4));
        $raw = substr($this->data, $off + 30 + $h['nlen'] + $h['elen'], $csize);
        if ($method === 0) return $raw;
        if ($method === 8) {
            $out = @gzinflate($raw);
            if ($out === false) throw new AppSheetError('bad zip data');
            return $out;
        }
        throw new AppSheetError('unsupported zip compression');
    }
}

final class AppSheet {
    private const XML_ENC = ['&quot;' => '"', '&apos;' => "'", '&gt;' => '>', '&lt;' => '<', '&amp;' => '&'];
    /** Safari in India counts dates from 30 Dec 1899 in Madras time (+5:21:10) rounded to whole minutes: 10 seconds more. Only dates are affected. */
    private const LMT_S = 10;
    private const ERRORS = ['#NULL!' => 0, '#DIV/0!' => 7, '#VALUE!' => 15, '#REF!' => 23, '#NAME?' => 29, '#NUM!' => 36, '#N/A' => 42, '#GETTING_DATA' => 43, '#WAITING!' => 255];

    /**
     * The first sheet as the web sees it: ['ref' => 'A1:E9', 'r0' => first row (0-based), 'aoa' => rows of cells (string | float | bool | null)].
     * Null when the first sheet is empty (no range). Throws AppSheetError when the file cannot be read at all.
     */
    public static function firstSheet(string $bytes): ?array { return self::sheet($bytes, null); }

    /** The sheet the web takes: wb.SheetNames.find($pick) || wb.SheetNames[0] ($pick null = the first sheet). Same answer as firstSheet(). */
    public static function sheet(string $bytes, ?callable $pick): ?array {
        try {
            $ws = self::read($bytes, $pick);
        } catch (AppSheetError $e) {
            throw $e;
        } catch (Throwable $e) {
            throw new AppSheetError($e->getMessage(), 0, $e);
        }
        if ($ws === null || ($ws['ref'] ?? '') === '') return null;
        $rg = self::decodeRange($ws['ref']);
        return ['ref' => $ws['ref'], 'r0' => $rg['s']['r'], 'aoa' => self::toAoa($ws['cells'], $rg)];
    }

    /**
     * The whole workbook, as XLSX.read gives it to the web: ['names' => sheet names, 'sheets' => [sheet | null (no cells for the web)],
     * 'fmt' => the number formats (SheetJS's format table after the file's own were loaded), 'xf' => each cell style's format id | null].
     * Throws AppSheetError when the file cannot be read at all.
     */
    public static function book(string $bytes): array {
        try {
            return self::read($bytes, null, true);
        } catch (AppSheetError $e) {
            throw $e;
        } catch (Throwable $e) {
            throw new AppSheetError($e->getMessage(), 0, $e);
        }
    }

    /**
     * sheet_to_json(ws, {header: 1, raw, defval}) with blank rows kept: rows of values from the sheet's range. raw = false gives each cell's
     * text as the web shows it (its number format applied, AppSsf). $book is book()'s answer (its format table fills in as cells use it).
     */
    public static function rows(?array $ws, array &$book, bool $raw, $defval): array {
        if ($ws === null || ($ws['ref'] ?? '') === '') return [];
        $rg = self::decodeRange($ws['ref']);
        $out = [];
        for ($R = $rg['s']['r']; $R <= $rg['e']['r']; ++$R) {
            $row = [];
            for ($C = $rg['s']['c']; $C <= $rg['e']['c']; ++$C) {
                $cell = $ws['cells'][self::encodeCell($R, $C)] ?? null;
                if ($cell === null) { $row[] = $defval; continue; }
                [$t, $v] = $cell;
                if ($t === 'e') { $row[] = $v === 0 ? null : $defval; continue; }   // #NULL! is null, other errors the default
                if ($v === null) { $row[] = $defval; continue; }
                $row[] = $raw ? $v : self::text($cell, $book);
            }
            $out[] = $row;
        }
        return $out;
    }

    /** a cell's text (SheetJS safe_format when it reads the cell; General where that fails, as format_cell then does) */
    private static function text(array $cell, array &$book): string {
        [$t, $v] = $cell;
        if (isset($cell[3])) return $cell[3];   // CSV: the text as written (numbers) or SheetJS's date text
        $id = 0;
        $s = $cell[2] ?? null;
        if (is_array($book['xf']) && $s !== null && preg_match('/^(0|[1-9]\d*)$/', (string)$s)) $id = $book['xf'][(int)$s] ?? 0;
        if ($id === null) $id = 0;
        return AppSsf::cellText($id, $v, $book['fmt']);
    }

    /** SSF "m/d/yy": how the web writes a date it found in a CSV */
    private static function mdyy(float $serial): string {
        try { return AppSsf::format(AppSsf::TABLE[14], $serial); } catch (Throwable $e) { return AppSsf::general($serial); }
    }

    /**
     * parse_sty_xml (number formats and cell styles only): [format table, numFmtId of each cell style (null: none) | null when the file has
     * no cell styles]. A format id over 392 moves to a free id at or under 392, as in SheetJS.
     */
    private static function styles(?string $x): array {
        $table = AppSsf::TABLE;
        if ($x === null || $x === '') return [$table, null];
        $x = preg_replace('/<!--([\s\S]*?)-->/', '', $x);
        $x = preg_replace('/<!DOCTYPE[^\[]*\[[^\]]*\]>/', '', $x);
        $fmts = $table;   // the styles' own NumberFmt list
        $tag = '/<[\/\?]?[a-zA-Z0-9:_-]+(?:\s+[^"\s?>\/]+\s*=\s*(?:"[^"]*"|\'[^\']*\'|[^\'">\s=]+))*\s*[\/\?]?>/';
        $name = function (string $t): string {
            $n = strcspn($t, " \n\r");
            return preg_replace('/<(\/?)\w+:/', '<$1', substr($t, 0, $n), 1);
        };
        if (preg_match('/<(?:\w+:)?numFmts([^>]*)>[\S\s]*?<\/(?:\w+:)?numFmts>/', $x, $m)) {
            preg_match_all($tag, $m[0], $tm);
            foreach ($tm[0] as $t) {
                if ($name($t) !== '<numFmt') continue;
                $a = self::attrs($t);
                $l = self::unescape((string)($a['formatCode'] ?? ''));
                $o = self::jsParseInt((string)($a['numFmtId'] ?? ''), null);
                if ($o === null) continue;
                $fmts[$o] = $l;
                if ($o > 0) {
                    if ($o > 392) { for ($o = 392; $o > 60; --$o) if (!isset($fmts[$o])) break; $fmts[$o] = $l; }
                    $table[$o] = $l;
                }
            }
        }
        $xf = null;
        if (preg_match('/<(?:\w+:)?cellXfs([^>]*)>[\S\s]*?<\/(?:\w+:)?cellXfs>/', $x, $m)) {
            $xf = [];
            preg_match_all($tag, $m[0], $tm);
            foreach ($tm[0] as $t) {
                $n = $name($t);
                if ($n !== '<xf' && $n !== '<xf/>') continue;
                $a = self::attrs($t);
                $id = isset($a['numFmtId']) && $a['numFmtId'] !== '' ? self::jsParseInt($a['numFmtId'], null) : null;
                if ($id !== null && $id > 392) { for ($s = 392; $s > 60; --$s) if (($fmts[$id] ?? null) === ($fmts[$s] ?? null)) { $id = $s; break; } }
                $xf[] = $id;
            }
        }
        return [$table, $xf];
    }

    /* ── XLSX.read: what kind of file is it (SheetJS $o: the first bytes decide) ── */
    private static function read(string $d, ?callable $pick = null, bool $all = false): ?array {
        $n = array_map('ord', str_split(substr($d . "\0\0\0\0\0\0\0\0", 0, 8)));
        switch ($n[0]) {
            case 0xD0: if ($n[1] === 0xCF && $n[2] === 0x11 && $n[3] === 0xE0) throw new AppSheetError('old Excel / encrypted file (the web cannot read it either)'); break;
            case 0x09: if ($n[1] <= 8) throw new AppSheetError('old Excel file'); break;
            case 0x3C: throw new AppSheetError('XML / HTML spreadsheet');
            case 0x49: if ($n[1] === 0x49 && $n[2] === 0x2A && $n[3] === 0) throw new AppSheetError('TIFF'); if ($n[1] === 0x44) return self::csv($d, $all); break;   // SYLK is tried, then text
            case 0x54: if ($n[1] === 0x41 && $n[2] === 0x42 && $n[3] === 0x4C) throw new AppSheetError('DIF file'); break;
            case 0x50: return $n[1] === 0x4B && $n[2] < 9 && $n[3] < 9 ? self::xlsx($d, $pick, $all) : self::csv($d, $all);
            case 0xEF: if ($n[3] === 0x3C) throw new AppSheetError('XML spreadsheet'); return self::csv($d, $all);
            case 0xFF: if ($n[1] === 0xFE) throw new AppSheetError('UTF-16 text'); if ($n[1] === 0 && $n[2] === 2 && $n[3] === 0) throw new AppSheetError('Lotus file'); break;
            case 0x00: if ($n[1] === 0 && (($n[2] >= 2 && $n[3] === 0) || ($n[2] === 0 && ($n[3] === 8 || $n[3] === 9)))) throw new AppSheetError('Lotus file'); break;
            case 0x03: case 0x83: case 0x8B: case 0x8C: throw new AppSheetError('dBASE file');
            case 0x7B: if ($n[1] === 0x5C && $n[2] === 0x72 && $n[3] === 0x74) throw new AppSheetError('RTF'); break;
            case 0x0A: case 0x0D: case 0x20: return self::csv($d, $all);
            case 0x89: if ($n[1] === 0x50 && $n[2] === 0x4E && $n[3] === 0x47) throw new AppSheetError('PNG'); break;
        }
        if (in_array($n[0], [0x02, 0x03, 0x30, 0x31, 0x83, 0x8B, 0x8C, 0xF5], true) && $n[2] <= 12 && $n[3] <= 31) throw new AppSheetError('dBASE file');
        return self::csv($d, $all);
    }

    /* ── .xlsx (SheetJS parse_zip, parse_ws_xml) ── */
    /** One sheet (the first, or the one $pick chooses), or with $all the whole workbook (see book()). */
    private static function xlsx(string $d, ?callable $pick = null, bool $all = false): ?array {
        $z = new AppZip($d);
        if (!$z->has('[Content_Types].xml')) throw new AppSheetError('Unsupported ZIP file');
        $ct = (string)$z->get('[Content_Types].xml');
        $wb = ''; $sst = ''; $sty = '';
        if (!preg_match('/<(?:\w+:)?Types\b[^>]*xmlns(?::\w+)?=["\']http:\/\/schemas\.openxmlformats\.org\/package\/2006\/content-types["\']/', $ct)) throw new AppSheetError('Unknown Namespace');
        preg_match_all('/<(?:\w+:)?Override\b[^>]*>/', $ct, $m);
        foreach ($m[0] as $tag) {
            $a = self::attrs($tag);
            $type = $a['ContentType'] ?? '';
            if ($wb === '' && preg_match('/\.(sheet\.main|sheet\.macroEnabled\.main|template\.main|addin\.macroEnabled\.main|template\.macroEnabled\.main)\+xml$/', $type)) $wb = ltrim($a['PartName'] ?? '', '/');
            if ($sst === '' && preg_match('/sharedStrings\+xml$/', $type)) $sst = ltrim($a['PartName'] ?? '', '/');
            if ($sty === '' && preg_match('/\.styles\+xml$/', $type)) $sty = ltrim($a['PartName'] ?? '', '/');
            if (preg_match('/sheet\.binary\.macroEnabled\.main$/', $type)) throw new AppSheetError('XLSB file');
        }
        if ($wb === '') { if ($z->has('xl/workbook.xml')) $wb = 'xl/workbook.xml'; else throw new AppSheetError('Could not find workbook'); }
        $strings = [];
        if ($sst !== '') { try { $strings = self::sst((string)$z->get($sst)); } catch (Throwable $e) { $strings = []; } }
        $wbx = (string)$z->get($wb);
        preg_match_all('/<(?:\w+:)?sheet\b[^>]*>/', $wbx, $m);
        $tags = $m[0];
        $book = ['names' => [], 'sheets' => [], 'fmt' => AppSsf::TABLE, 'xf' => null];
        if ($all && $sty !== '') { try { [$book['fmt'], $book['xf']] = self::styles($z->get($sty)); } catch (Throwable $e) {} }
        if (!$tags) return $all ? $book : null;
        $slash = strrpos($wb, '/');
        $dir = $slash === false ? '' : substr($wb, 0, $slash + 1);
        $relsPath = $dir . '_rels/' . substr($wb, $slash === false ? 0 : $slash + 1) . '.rels';
        if (!$z->has($relsPath)) $relsPath = 'xl/_rels/workbook.xml.rels';
        // SheetJS safe_parse_wbrels: each sheet's target and type through its relationship id; one sheet without one = none of them has one
        $rel = [];
        $rels = $z->get($relsPath);
        if ($rels !== null) {
            preg_match_all('/<(?:\w+:)?Relationship\b[^>]*>/', $rels, $rm);
            foreach ($rm[0] as $tag) { $a = self::attrs($tag); if (isset($a['Id'])) $rel[$a['Id']] = [$a['Target'] ?? '', $a['Type'] ?? '']; }   // (the last one of an id wins, as in SheetJS)
        }
        $ids = [];
        foreach ($tags as $tag) { $a = self::attrs($tag); $rid = $a['id'] ?? ($a['strRelID'] ?? ''); $ids[] = isset($rel[$rid]) ? $rel[$rid] : null; }
        $byRel = $rels !== null && !in_array(null, $ids, true);
        $nmode = $z->has('xl/worksheets/sheet.xml') ? 1 : 0;
        $sheetAt = function (int $k) use ($z, $ids, $byRel, $nmode, $relsPath, $strings): ?array {
            if ($byRel) {
                [$t, $type] = $ids[$k];
                $path = 'xl/' . preg_replace('/^[\/]?xl\//', '', $t);
                if (!$z->has($path)) $path = $t;
                if (!$z->has($path)) $path = preg_replace('/_rels\/.*$/', '', $relsPath) . $t;
                if (!preg_match('/\/worksheet$/', $type)) return null;   // a chart / dialog / macro sheet: no cells for the web
            } else {
                $path = str_replace('sheet0.', 'sheet.', 'xl/worksheets/sheet' . ($k + 1 - $nmode) . '.xml');
            }
            try {
                $xml = $z->get($path);
                if ($xml === null) return null;
                return self::worksheet($xml, $strings);
            } catch (Throwable $e) {
                return null;   // SheetJS skips a sheet it cannot parse: the web then says "The sheet is empty."
            }
        };
        if ($all) {
            foreach ($tags as $k => $tag) { $book['names'][] = self::unescape((string)(self::attrs($tag)['name'] ?? '')); $book['sheets'][] = $sheetAt($k); }
            return $book;
        }
        $at = 0;
        if ($pick !== null) foreach ($tags as $k => $tag) { if ($pick(self::unescape((string)(self::attrs($tag)['name'] ?? '')))) { $at = $k; break; } }
        return $sheetAt($at);
    }

    /** parsexmltag: the attributes of a tag, namespace prefixes dropped */
    private static function attrs(string $tag): array {
        $out = [];
        preg_match_all('/([^"\s?>\/]+)\s*=\s*((?:")([^"]*)(?:")|(?:\')([^\']*)(?:\')|([^\'">\s]+))/', $tag, $m, PREG_SET_ORDER);
        foreach ($m as $x) {
            $name = trim($x[1]);
            $val = $x[3] !== '' || ($x[2][0] ?? '') === '"' ? $x[3] : (($x[2][0] ?? '') === "'" ? $x[4] : $x[5]);
            $colon = strpos($name, ':');
            if ($colon === false) { if (strpos($name, '_') > 0) $name = substr($name, 0, strpos($name, '_')); $out[$name] = $val; }
            else { $k = (substr($name, 0, 5) === 'xmlns' && $colon === 5 ? 'xmlns' : '') . substr($name, $colon + 1); $out[$k] = $val; }
        }
        return $out;
    }

    /** unescapexml: the five entities, &#NNN; / &#xHH;, _xHHHH_ and CDATA */
    public static function unescape(string $s): string {
        $i = strpos($s, '<![CDATA[');
        if ($i === false) {
            $s = preg_replace_callback('/&(?:quot|apos|gt|lt|amp|#x?([\da-fA-F]+));/i', function ($m) {
                if (isset(self::XML_ENC[$m[0]])) return self::XML_ENC[$m[0]];
                $code = intval($m[1], stripos($m[0], 'x') !== false ? 16 : 10);
                return $code ? self::chr($code) : $m[0];
            }, $s) ?? $s;
            return preg_replace_callback('/_x([\da-fA-F]{4})_/i', fn($m) => self::chr(hexdec($m[1])), $s) ?? $s;
        }
        $e = strpos($s, ']]>', $i);
        $e = $e === false ? strlen($s) : $e;
        return self::unescape(substr($s, 0, $i)) . substr($s, $i + 9, $e - $i - 9) . self::unescape(substr($s, $e + 3));
    }
    private static function chr(int $code): string { return mb_chr($code & 0xFFFF, 'UTF-8') ?: ''; }

    /** the shared strings (parse_sst_xml + parse_si) */
    private static function sst(string $x): array {
        if (!preg_match('/<(?:\w+:)?sst([^>]*)>([\s\S]*)<\/(?:\w+:)?sst>/', $x, $m)) return [];
        $parts = preg_split('/<\/(?:\w+:)?(?:si|sstItem)>/', preg_replace('/<(?:\w+:)?(?:si|sstItem)>/', '', $m[2]));
        return array_map(fn($p) => self::si(trim($p)), $parts);
    }
    /** parse_si: the text of a string item; null = SheetJS has no text for it (undefined) */
    private static function si(string $x): ?string {
        if ($x === '') return '';
        if (preg_match('/^\s*<(?:\w+:)?t[^>]*>/', $x)) {
            $body = substr($x, strpos($x, '>') + 1);
            return self::unescape(preg_split('/<\/(?:\w+:)?t>/', $body)[0] ?? '');
        }
        if (preg_match('/<(?:\w+:)?r>/', $x)) {
            $y = preg_replace('/<(?:\w+:)?rPh.*?>([\s\S]*?)<\/(?:\w+:)?rPh>/', '', $x);
            preg_match_all('/<(?:\w+:)?t[^>]*>([^<]*)<\/(?:\w+:)?t>/', $y, $tm);
            return self::unescape(preg_replace('/<[\/\?]?[a-zA-Z0-9:_-]+(?:\s+[^"\s?>\/]+\s*=\s*(?:"[^"]*"|\'[^\']*\'|[^\'">\s=]+))*\s*[\/\?]?>/', '', implode('', $tm[0])));
        }
        return null;
    }

    /** parse_ws_xml + parse_ws_xml_data: cells by address string, and the range */
    private static function worksheet(string $x, array $sst): array {
        $cells = [];
        $ref = '';
        $guess = ['s' => ['r' => 2000000, 'c' => 2000000], 'e' => ['r' => 0, 'c' => 0]];
        $before = $x;
        $sd = null;
        if (preg_match('/<(?:\w+:)?sheetData[^>]*>([\s\S]*)<\/(?:\w+:)?sheetData>/', $x, $m, PREG_OFFSET_CAPTURE)) { $before = substr($x, 0, $m[0][1]); $sd = $m[1][0]; }
        if (preg_match('/<(?:\w*:)?dimension/', $before, $dm, PREG_OFFSET_CAPTURE) && $dm[0][1] > 0) {
            if (preg_match('/"(\w*:\w*)"/', substr($before, $dm[0][1], 50), $rm)) {
                $r = self::decodeRange($rm[1]);
                if ($r['s']['r'] <= $r['e']['r'] && $r['s']['c'] <= $r['e']['c'] && $r['s']['r'] >= 0 && $r['s']['c'] >= 0) $ref = self::encodeRange($r);
            }
        }
        if ($sd !== null) self::sheetData($sd, $cells, $guess, $sst);
        if ($ref === '' && $guess['e']['c'] >= $guess['s']['c'] && $guess['e']['r'] >= $guess['s']['r']) $ref = self::encodeRange($guess);
        return ['ref' => $ref, 'cells' => $cells];
    }

    private static function sheetData(string $o, array &$cells, array &$u, array $sst): void {
        $C = 0;
        $shared = []; $arrays = [];
        foreach (preg_split('/<\/(?:\w+:)?row>/', $o) as $chunk) {
            $m = trim($chunk);
            $W = strlen($m);
            if ($W === 0) continue;
            $j = 0;
            for ($d = 0; $d < $W; ++$d) {
                if ($m[$d] === '>') { if ($d === 0 || $m[$d - 1] !== '/') { ++$d; break; } }
                elseif ($m[$d] === '<') $j = $d;
            }
            if ($j >= $d) break;
            $S = self::attrs(substr($m, $j, $d - $j));
            $C = isset($S['r']) ? self::jsParseInt($S['r'], $C + 1) : $C + 1;
            $col = -1;
            if ($u['s']['r'] > $C - 1) $u['s']['r'] = $C - 1;
            if ($u['e']['r'] < $C - 1) $u['e']['r'] = $C - 1;
            $v = preg_split('/<(?:\w+:)?c[ \/>]/', substr($m, $d));
            $H = 0;
            for (; $H < count($v); ++$H) if (substr(trim($v[$H]), 0, 1) !== '<') break;
            $v = array_slice($v, $H);
            foreach ($v as $part) {
                $c = trim($part);
                if ($c === '') continue;
                if (preg_match('/r=["\']([^"\']*)["\']/', $c, $g)) {
                    $b = 0;
                    $k = $g[1];
                    for ($w = 0; $w < strlen($k); ++$w) { $y = ord($k[$w]) - 64; if ($y < 1 || $y > 26) break; $b = 26 * $b + $y; }
                    $col = $b - 1;
                } else ++$col;
                $c = '<c ' . ($c[0] === '<' ? '>' : '') . $c;
                $w = strpos($c, '>');
                $w = $w === false ? strlen($c) : $w + 1;
                $A = self::attrs(substr($c, 0, $w));
                $addr = isset($A['r']) && $A['r'] !== '' ? $A['r'] : self::encodeCell($C - 1, $col);
                $k = substr($c, $w);
                $x = ['t' => '', 'v' => null, 'has' => false];
                if (preg_match('/<(?:\w+:)?v(?: xml:space="preserve")?(?:[^>]*)>([\s\S]*?)<\/(?:\w+:)?v>/', $k, $g) && $g[1] !== '') { $x['v'] = self::unescape($g[1]); $x['has'] = true; }
                // formulas: a cell with one (its own, a shared one already seen, or inside an array formula's range) and no saved value
                // widens the sheet's range but has no value: SheetJS gives it 0, then drops it (in JavaScript 0 == "")
                $formula = false;
                if (preg_match('/<(?:\w+:)?f(?: xml:space="preserve")?(?:[^>]*)>([\s\S]*?)<\/(?:\w+:)?f>/', $k, $fg) && $fg[1] !== '') {
                    $formula = true;
                    if (strpos($fg[0], 't="array"') !== false && preg_match('/ref=["\']([^"\']*)["\']/', $k, $am) && strpos($am[1], ':') !== false) $arrays[] = self::decodeRange($am[1]);
                    elseif (strpos($fg[0], 't="shared"') !== false) { $fa = self::attrs($fg[0]); if (isset($fa['si'])) $shared[(int)$fa['si']] = true; }
                } elseif (preg_match('/<f[^>]*\/>/', $k, $fm)) {
                    $fa = self::attrs($fm[0]);
                    if (isset($fa['si']) && isset($shared[(int)$fa['si']])) $formula = true;
                }
                if (!$formula && $arrays) {
                    $at = self::decodeRange($addr)['s'];
                    foreach ($arrays as $ar) if ($at['r'] >= $ar['s']['r'] && $at['r'] <= $ar['e']['r'] && $at['c'] >= $ar['s']['c'] && $at['c'] <= $ar['e']['c']) $formula = true;
                }
                $t = $A['t'] ?? null;
                if ($t === null && !$x['has']) {
                    if (!$formula) continue;
                    $x['t'] = 'formula';
                } else $x['t'] = ($t !== null && $t !== '') ? $t : 'n';
                if ($u['s']['c'] > $col) $u['s']['c'] = $col;
                if ($u['e']['c'] < $col) $u['e']['c'] = $col;
                if ($x['t'] === 'formula') continue;
                switch ($x['t']) {
                    case 'n':
                        if (!$x['has'] || $x['v'] === '') continue 2;
                        if (!is_float($x['v'])) $x['v'] = self::jsParseFloat((string)$x['v']);
                        break;
                    case 's':
                        if (!$x['has']) continue 2;
                        $i = self::jsParseInt((string)$x['v'], null);
                        if ($i === null || !array_key_exists($i, $sst)) throw new AppSheetError('string ' . $x['v'] . ' missing');   // SheetJS: TypeError, the sheet is skipped
                        $x['v'] = $sst[$i];
                        break;
                    case 'str':
                        $x['t'] = 's';
                        $x['v'] = $x['has'] ? (string)$x['v'] : '';
                        break;
                    case 'inlineStr':
                        $x['t'] = 's';
                        $x['v'] = preg_match('/<(?:\w+:)?is>([\S\s]*?)<\/(?:\w+:)?is>/', $k, $g) ? self::si($g[1]) : '';
                        break;
                    case 'b':
                        $x['v'] = in_array($x['v'], ['1', 'true', 'TRUE'], true);
                        break;
                    case 'd':
                        $x['t'] = 'n';
                        $x['v'] = self::isoSerial((string)$x['v']);
                        break;
                    case 'e':
                        $x['v'] = self::ERRORS[(string)$x['v']] ?? null;
                        break;
                    default:
                        throw new AppSheetError('unrecognized type ' . $x['t']);
                }
                $cells[$addr] = [$x['t'], $x['v'], $A['s'] ?? null];   // + the style (its number format: the text the web shows, book() / rows())
            }
        }
    }

    /* ── CSV / text (SheetJS PRN.to_workbook -> dsv_to_sheet_str) ── */
    private static function csv(string $d, bool $all = false): array {
        if (strncmp($d, "\xEF\xBB\xBF", 3) === 0) $t = substr($d, 3);   // UTF-8 with a BOM: decoded
        else $t = mb_convert_encoding($d, 'UTF-8', 'ISO-8859-1');      // no BOM: the web reads byte by byte (each byte one character)
        if (strncmp($t, 'socialcalc:version:', 19) === 0) throw new AppSheetError('SocialCalc file');
        $ws = self::dsv($t);
        return $all ? ['names' => ['Sheet1'], 'sheets' => [$ws], 'fmt' => AppSsf::TABLE, 'xf' => null] : $ws;
    }
    private static function sep(string $e): string {
        $count = []; $q = false;
        foreach (AppJs::units($e) as $c) {
            if ($c === 34) $q = !$q;
            elseif (!$q && in_array($c, [44, 9, 59, 124], true)) $count[$c] = ($count[$c] ?? 0) + 1;
        }
        $prio = [44 => 3, 9 => 2, 59 => 1, 124 => 0];
        if (!$count) $count = $prio;
        $s = [];
        foreach ($count as $k => $n) $s[] = [$n, $k];
        usort($s, fn($a, $b) => ($a[0] <=> $b[0]) ?: ($prio[$a[1]] <=> $prio[$b[1]]));
        return chr(end($s)[1]);
    }
    private static function dsv(string $e): array {
        $u16 = AppJs::units($e);
        if (mb_substr($e, 0, 4) === 'sep=') {
            if (($u16[5] ?? 0) === 13 && ($u16[6] ?? 0) === 10) { $sep = mb_substr($e, 4, 1); $e = mb_substr($e, 7); }
            elseif (($u16[5] ?? 0) === 13 || ($u16[5] ?? 0) === 10) { $sep = mb_substr($e, 4, 1); $e = mb_substr($e, 6); }
            else $sep = self::sep(mb_substr($e, 0, 1024));
        } else $sep = self::sep(mb_substr($e, 0, 1024));
        $e = str_replace("\r\n", "\n", $e);
        $chars = mb_str_split($e, 1, 'UTF-8');
        $h = $sep;
        $cells = []; $range = ['s' => ['r' => 0, 'c' => 0], 'e' => ['r' => 0, 'c' => 0]];
        $l = 0; $o = 0; $f = 0; $p = false; $v = $chars[0] ?? '';
        $n = count($chars);
        $field = function (int $f, int $u, string $endChar) use (&$chars, &$cells, &$range, &$l, &$o, $h) {
            $r = implode('', array_slice($chars, $f, $u - $f));
            if ($r !== '' && $r[0] === '"' && substr($r, -1) === '"') $r = str_replace('""', '"', substr($r, 1, -1));
            $cell = self::dsvValue($r);
            if ($cell !== null) $cells[self::encodeCell($l, $o)] = $cell;
            if ($range['e']['c'] < $o) $range['e']['c'] = $o;
            if ($range['e']['r'] < $l) $range['e']['r'] = $l;
            if ($endChar === $h) ++$o; else { $o = 0; ++$l; }
        };
        for ($u = 0; $u < $n; ++$u) {
            $d = $chars[$u];
            if ($d === '"') { if ($v === '"') $p = !$p; }
            elseif ($d === $h || $d === "\n" || $d === "\r") {
                if (!$p) { $field($f, $u, $d); $f = $u + 1; $v = $chars[$f] ?? ''; }
            }
        }
        if ($u - $f > 0) $field($f, $u, '');
        return ['ref' => self::encodeRange($range), 'cells' => $cells];
    }
    /** one CSV value: [type, value] like SheetJS, null for an empty one */
    private static function dsvValue(string $r): ?array {
        if ($r === '') return null;
        if (AppJs::trim($r) === '') return ['s', $r];
        if ($r[0] === '=') {
            if (strlen($r) > 1 && $r[1] === '"' && substr($r, -1) === '"') return ['s', str_replace('""', '"', mb_substr($r, 2, -1))];
            if (mb_strlen($r) > 1) return ['n', null];   // a formula: no value (the web reads it as empty)
            return ['s', $r];
        }
        if ($r === 'TRUE') return ['b', true];
        if ($r === 'FALSE') return ['b', false];
        $num = self::fuzzyNum($r);
        if (!is_nan($num)) return ['n', $num, null, $r];                    // w = the text as written
        $date = self::fuzzyDate($r);
        if ($date !== null) return ['n', $date, null, self::mdyy($date)];  // w = SSF "m/d/yy"
        return ['s', $r];
    }
    /** SheetJS fuzzynum */
    private static function fuzzyNum(string $s): float {
        $v = self::jsNumber($s);
        if (!is_nan($v)) return is_finite($v) ? $v : NAN;
        if (!preg_match('/\d/', $s)) return $v;
        $wt = 1;
        $ss = preg_replace('/([\d]),([\d])/', '$1$2', $s);
        $ss = str_replace('$', '', $ss);
        $ss = preg_replace_callback('/[%]/', function () use (&$wt) { $wt *= 100; return ''; }, $ss);
        if (!is_nan($v = self::jsNumber($ss))) return $v / $wt;
        $ss = preg_replace_callback('/[(](.*)[)]/', function ($m) use (&$wt) { $wt = -$wt; return $m[1]; }, $ss, 1);
        if (!is_nan($v = self::jsNumber($ss))) return $v / $wt;
        return $v;
    }
    /** JavaScript Number(string) */
    public static function jsNumber(string $s): float {
        $t = AppJs::trim($s);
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
    /** JavaScript parseFloat */
    private static function jsParseFloat(string $s): float {
        if (preg_match('/^' . AppJs::WS . '*([+-]?(Infinity|(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?))/u', $s, $m)) {
            if ($m[2] === 'Infinity') return $m[1][0] === '-' ? -INF : INF;
            return (float)$m[1];
        }
        return NAN;
    }
    private static function jsParseInt(string $s, ?int $nan): ?int {
        return preg_match('/^' . AppJs::WS . '*([+-]?\d+)/u', $s, $m) ? (int)$m[1] : $nan;
    }
    /**
     * SheetJS fuzzydate, with the date forms Safari's JavaScript reads (YYYY-MM-DD[Thh:mm[:ss]], M/D/YYYY, M/D/YY): Excel's day number in India time,
     * or null when it is not taken as a date.
     */
    private static function fuzzyDate(string $s): ?float {
        $low = strtolower($s);
        if (preg_match('/[a-z]/', $low)) return null;   // month names are not read as dates here (browsers differ)
        if (preg_match('/^(\d{4})-(\d{2})(?:-(\d{2}))?(?:T(\d{2}):(\d{2})(?::(\d{2}))?)?$/', $s, $m)) {
            [$y, $mo, $d] = [(int)$m[1], (int)$m[2], (int)($m[3] ?? 1) ?: 1];
            $utc = !isset($m[4]) || $m[4] === '';   // a date alone is UTC in JavaScript, a date with a time is local
            $hh = (int)($m[4] ?? 0); $mm = (int)($m[5] ?? 0); $ss = (int)($m[6] ?? 0);
        } elseif (preg_match('/^(\d{1,2})\/(\d{1,2})\/(\d{2}|\d{4})$/', $s, $m)) {
            [$mo, $d, $y] = [(int)$m[1], (int)$m[2], (int)$m[3]];
            if (strlen($m[3]) === 2) $y += $y < 50 ? 2000 : 1900;
            $utc = false; $hh = $mm = $ss = 0;
        } else return null;
        if ($mo < 1 || $mo > 12 || $d < 1 || $d > 31 || !checkdate($mo, $d, $y)) return null;
        if ($y - 1900 < 0 || $y - 1900 > 8099) return null;
        // SheetJS: a 1 January (or any date of 2001) only counts when the text has nothing but digits and - : , / \\
        if ((!(($mo - 1) > 0 || $d > 1) || $y - 1900 === 101) && preg_match('/[^-0-9:,\/\\\\]/', $s)) return null;
        $ist = 19800;   // India: UTC+5:30
        $t = gmmktime($hh, $mm, $ss, $mo, $d, $y) - ($utc ? 0 : $ist);
        return ($t + $ist - gmmktime(0, 0, 0, 12, 30, 1899) + self::LMT_S) / 86400;
    }
    private static function isoSerial(string $v): float {
        $t = strtotime($v . (preg_match('/[zZ]|[+-]\d\d:?\d\d$/', $v) ? '' : ' UTC'));
        return $t === false ? NAN : ($t - gmmktime(0, 0, 0, 12, 30, 1899) + self::LMT_S) / 86400;
    }

    /* ── cell addresses (SheetJS decode_range / encode_cell) ── */
    public static function decodeRange(string $e): array {
        $r = ['s' => ['c' => 0, 'r' => 0], 'e' => ['c' => 0, 'r' => 0]];
        $i = strlen($e); $a = 0; $t = 0; $n = 0;
        for ($t = 0; $a < $i; ++$a) { $n = ord($e[$a]) - 64; if ($n < 1 || $n > 26) break; $t = 26 * $t + $n; }
        $r['s']['c'] = --$t;
        for ($t = 0; $a < $i; ++$a) { $n = ord($e[$a]) - 48; if ($n < 0 || $n > 9) break; $t = 10 * $t + $n; }
        $r['s']['r'] = --$t;
        if ($a === $i || $n !== 10) { $r['e'] = $r['s']; return $r; }
        ++$a;
        for ($t = 0; $a !== $i; ++$a) { $n = ord($e[$a]) - 64; if ($n < 1 || $n > 26) break; $t = 26 * $t + $n; }
        $r['e']['c'] = --$t;
        for ($t = 0; $a !== $i; ++$a) { $n = ord($e[$a]) - 48; if ($n < 0 || $n > 9) break; $t = 10 * $t + $n; }
        $r['e']['r'] = --$t;
        return $r;
    }
    public static function encodeCol(int $c): string {
        $s = ''; $r = $c + 1;
        for (; $r; $r = intdiv($r - 1, 26)) $s = chr(($r - 1) % 26 + 65) . $s;
        return $s;
    }
    public static function encodeCell(int $r, int $c): string { return self::encodeCol($c) . ($r + 1); }
    private static function encodeRange(array $g): string {
        $s = self::encodeCell($g['s']['r'], $g['s']['c']); $e = self::encodeCell($g['e']['r'], $g['e']['c']);
        return $s === $e ? $s : $s . ':' . $e;
    }

    /** sheet_to_json(ws, {header: 1, raw: true, defval: null, blankrows: true}) */
    private static function toAoa(array $cells, array $rg): array {
        $out = [];
        for ($R = $rg['s']['r']; $R <= $rg['e']['r']; ++$R) {
            $row = [];
            for ($C = $rg['s']['c']; $C <= $rg['e']['c']; ++$C) {
                $cell = $cells[self::encodeCell($R, $C)] ?? null;
                $v = null;
                if ($cell !== null) {
                    [$t, $val] = $cell;
                    $v = $t === 'e' ? null : $val;   // an error cell is empty
                }
                $row[] = $v;
            }
            $out[] = $row;
        }
        return $out;
    }

    /* ── orders.js sapuRead: the rows the web sends to orders.php?action=sap_import ── */
    public static function hdrKey($s): string { return preg_replace('/[^a-z0-9]/', '', mb_strtolower(AppJs::str($s === null ? '' : $s), 'UTF-8')); }

    /** The rows of an outlet sheet, exactly as the web reads them; throws AppSheetError with the web's message when the file is refused. */
    public static function sapRows(string $bytes, string $name): array {
        if (!preg_match('/\.(xlsx|xls|csv)$/i', $name)) throw new AppSheetError('Please choose the outlet Excel sheet (.xlsx).');
        if (strlen($bytes) > 25 * 1024 * 1024) throw new AppSheetError('This file is larger than 25 MB. Please check that it is the outlet sheet.');
        try { $ws = self::firstSheet($bytes); }
        catch (AppSheetError $e) { throw new AppSheetError('This file could not be read as an Excel sheet.'); }
        if ($ws === null) throw new AppSheetError('The sheet is empty.');
        $r0 = $ws['r0']; $aoa = $ws['aoa'];
        $h = -1;
        for ($i = 0; $i < min(count($aoa), 10) && $h < 0; $i++) foreach ($aoa[$i] ?? [] as $c) if (self::hdrKey($c) === 'sapcode') { $h = $i; break; }
        if ($h < 0) throw new AppSheetError('The SAP_CODE column was not found. Please use the outlet sheet (SAP_CODE, NAME, REGIONAL_OFFICE_NAME, SALES_AREA_NAME, STATE_NAME, DISTRICT_NM, ADD_LN_1 … ADD_LN_5, TELE_NUM, PINCODE, GST_NUMBER, PAN_NUM).');
        $want = ['sapcode' => 'sap', 'name' => 'name', 'regionalofficename' => 'ro', 'salesareaname' => 'sa', 'statename' => 'state', 'districtnm' => 'district', 'telenum' => 'phone', 'pincode' => 'pin',
                 'gstnumber' => 'gstin', 'pannum' => 'pan', 'addln1' => 'a0', 'addln2' => 'a1', 'addln3' => 'a2', 'addln4' => 'a3', 'addln5' => 'a4'];
        $col = [];
        foreach ($aoa[$h] ?? [] as $i => $c) { $k = $want[self::hdrKey($c)] ?? null; if ($k !== null && !isset($col[$k])) $col[$k] = $i; }
        $miss = [];
        foreach ([['sap', 'SAP_CODE'], ['name', 'NAME'], ['ro', 'REGIONAL_OFFICE_NAME']] as [$k, $label]) if (!isset($col[$k])) $miss[] = $label;
        if ($miss) throw new AppSheetError('Column' . (count($miss) > 1 ? 's' : '') . ' not found: ' . implode(', ', $miss) . '.');
        $g = function (array $r, string $k) use ($col): string {
            $v = isset($col[$k]) ? ($r[$col[$k]] ?? null) : null;
            return $v === null ? '' : AppJs::str($v);
        };
        $rows = [];
        for ($i = $h + 1; $i < count($aoa); $i++) {
            $r = $aoa[$i] ?? [];
            $sap = AppJs::trim($g($r, 'sap')); $nm = AppJs::trim($g($r, 'name'));
            if ($sap === '' && $nm === '') continue;
            $rows[] = ['r' => $r0 + $i + 1, 'sap' => $sap, 'name' => $nm, 'ro' => $g($r, 'ro'), 'sa' => $g($r, 'sa'), 'state' => $g($r, 'state'), 'district' => $g($r, 'district'),
                       'a' => [$g($r, 'a0'), $g($r, 'a1'), $g($r, 'a2'), $g($r, 'a3'), $g($r, 'a4')], 'phone' => $g($r, 'phone'), 'pin' => $g($r, 'pin'), 'gstin' => $g($r, 'gstin'), 'pan' => $g($r, 'pan')];
        }
        if (!$rows) throw new AppSheetError('No outlet rows were found under the column headings.');
        if (count($rows) > 20000) throw new AppSheetError('The sheet has ' . count($rows) . ' rows; at most 20,000 can be uploaded at once. Please split it.');
        return $rows;
    }

    /* ── orders.js bulkRead: the rows the web sends to orders.php?action=bulk ── */
    /** a raw cell as JSON.stringify sends it and json_decode reads it back */
    private static function json($v) { return is_float($v) ? AppJs::json($v) : $v; }
    /** new Date(ms).toISOString().slice(0, 10) (ms a whole number of days); '' for an invalid date */
    private static function isoDay(float $days): string {
        if (!is_finite($days) || abs($days * 86400000) > 8.64e15) return '';
        $z = (int)$days + 719468;   // days from 0000-03-01 (H. Hinnant's civil_from_days)
        $era = intdiv($z >= 0 ? $z : $z - 146096, 146097);
        $doe = $z - $era * 146097;
        $yoe = intdiv($doe - intdiv($doe, 1460) + intdiv($doe, 36524) - intdiv($doe, 146096), 365);
        $y = $yoe + $era * 400; $doy = $doe - (365 * $yoe + intdiv($yoe, 4) - intdiv($yoe, 100)); $mp = intdiv(5 * $doy + 2, 153);
        $d = $doy - intdiv(153 * $mp + 2, 5) + 1; $m = $mp < 10 ? $mp + 3 : $mp - 9; if ($m <= 2) $y++;
        $iso = ($y >= 0 && $y <= 9999) ? sprintf('%04d-%02d-%02d', $y, $m, $d) : sprintf('%s%06d-%02d-%02d', $y < 0 ? '-' : '+', abs($y), $m, $d);
        return substr($iso, 0, 10);
    }
    /** bulkDate */
    private static function bulkDate($v): string {
        if ($v === null || $v === '') return '';
        if (is_float($v) || is_int($v)) return self::isoDay(floor((float)$v - 25569));   // Excel serial day
        $s = AppJs::trim(AppJs::str($v));
        if (preg_match('/^(\d{4})-(\d{1,2})-(\d{1,2})/', $s, $m)) return $m[1] . '-' . str_pad($m[2], 2, '0', STR_PAD_LEFT) . '-' . str_pad($m[3], 2, '0', STR_PAD_LEFT);
        if (preg_match('/^(\d{1,2})[\/.-](\d{1,2})[\/.-](\d{4}|\d{2})$/', $s, $m)) return (strlen($m[3]) === 2 ? '20' . $m[3] : $m[3]) . '-' . str_pad($m[2], 2, '0', STR_PAD_LEFT) . '-' . str_pad($m[1], 2, '0', STR_PAD_LEFT);
        return $s;
    }
    /** bulkSap: the format's dropdown fills "code | outlet name" */
    private static function bulkSap($v): string {
        if ($v === null) return '';
        if (is_float($v) || is_int($v)) return AppJs::numStr(AppJs::round((float)$v));
        return AppJs::trim(explode('|', AppJs::str($v))[0]);
    }
    /** The rows of a bulk order sheet, exactly as the web reads them; throws AppSheetError with the web's message when the file is refused. */
    public static function bulkRows(string $bytes, string $name, int $max): array {
        if (!preg_match('/\.(xlsx|xls|csv)$/i', $name)) throw new AppSheetError('Please choose the bulk order Excel file (.xlsx).');
        if (strlen($bytes) > 5 * 1024 * 1024) throw new AppSheetError('This file is larger than 5 MB. Please check that it is the bulk order sheet.');
        try { $ws = self::sheet($bytes, fn(string $n) => preg_match('/def' . AppJs::WS . '*order/iu', $n) === 1); }
        catch (AppSheetError $e) { throw new AppSheetError('This file could not be read as an Excel sheet.'); }
        if ($ws === null) throw new AppSheetError('The sheet is empty.');
        $r0 = $ws['r0']; $aoa = $ws['aoa'];
        $h = -1;
        for ($i = 0; $i < min(count($aoa), 15) && $h < 0; $i++) foreach ($aoa[$i] ?? [] as $c) if (self::hdrKey($c) === 'sapcode') { $h = $i; break; }
        if ($h < 0) throw new AppSheetError('The SAP_CODE column was not found. Please use the bulk order format (use “Download the sheet format”).');
        $col = [];
        foreach ($aoa[$h] ?? [] as $i => $c) {
            $k = self::hdrKey($c);
            if ($k === '') continue;
            if ($k === 'podate' || $k === 'orderdate' || $k === 'date') $col['date'] ??= $i;
            elseif ($k === 'name' || $k === 'outletname') $col['name'] ??= $i;
            elseif (strncmp($k, 'packsize', 8) === 0) $col['pack'] ??= $i;
            elseif (strncmp($k, 'orderqty', 8) === 0 || $k === 'qty' || $k === 'quantity') $col['qty'] ??= $i;
            elseif ($k === 'focqty' || $k === 'foc') $col['foc'] ??= $i;
            elseif ($k === 'brand') $col['brand'] ??= $i;
            elseif ($k === 'sapcode') $col['sap'] ??= $i;
        }
        $miss = [];
        foreach ([['date', 'PO Date'], ['qty', 'ORDER Qty'], ['brand', 'Brand'], ['sap', 'SAP_CODE']] as [$k, $label]) if (!isset($col[$k])) $miss[] = $label;
        if ($miss) throw new AppSheetError('Column' . (count($miss) > 1 ? 's' : '') . ' not found: ' . implode(', ', $miss) . '. Please use the bulk order format.');
        $g = fn(array $r, string $k) => isset($col[$k]) ? ($r[$col[$k]] ?? null) : null;
        $rows = [];
        for ($i = $h + 1; $i < count($aoa); $i++) {
            $r = $aoa[$i] ?? [];
            $nm = $g($r, 'name'); $br = $g($r, 'brand');
            $row = ['row' => $r0 + $i + 1, 'date' => self::bulkDate($g($r, 'date')), 'name' => AppJs::trim($nm === null ? '' : AppJs::str($nm)),
                    'pack' => self::json($g($r, 'pack')), 'qty' => self::json($g($r, 'qty')), 'foc' => self::json($g($r, 'foc')),
                    'brand' => AppJs::trim($br === null ? '' : AppJs::str($br)), 'sap_code' => self::bulkSap($g($r, 'sap'))];
            if ($row['date'] === '' && $row['name'] === '' && $row['sap_code'] === '' && ($row['qty'] === null || $row['qty'] === '')) continue;   // empty line, or a note under the table
            $rows[] = $row;
        }
        if (!$rows) throw new AppSheetError('No order rows were found under the column headings.');
        if (count($rows) > $max) throw new AppSheetError('The sheet has ' . count($rows) . ' rows; a bulk upload can have at most ' . $max . '. Please split it.');
        return $rows;
    }

    /* ── orders.js focReadSheet: the rows an FOC list upload puts on the FOC page (sorted as focLoadFile sorts them) ── */
    public static function focRows(string $bytes, string $name): array {
        if (!preg_match('/\.(xlsx|xls|csv)$/i', $name)) throw new AppSheetError('Please choose an Excel file (.xlsx).');
        if (strlen($bytes) > 5 * 1024 * 1024) throw new AppSheetError('This file is larger than 5 MB.');
        try { $ws = self::firstSheet($bytes); }
        catch (AppSheetError $e) { throw new AppSheetError('This file could not be read as an Excel sheet.'); }
        if ($ws === null) throw new AppSheetError('The sheet is empty.');
        $aoa = $ws['aoa'];
        $QK = ['quantity', 'purchasequantity', 'purchasequantityinea', 'purchaseqty', 'qty', 'orderqty'];
        $FK = ['foc', 'freequantity', 'freequantityinea', 'freeqty', 'focqty', 'free'];
        $h = -1; $cq = -1; $cf = -1;
        for ($i = 0; $i < min(count($aoa), 20) && $h < 0; $i++) {
            $q = -1; $f = -1;
            foreach ($aoa[$i] ?? [] as $j => $c) { $k = self::hdrKey($c); if ($q < 0 && in_array($k, $QK, true)) $q = $j; elseif ($f < 0 && in_array($k, $FK, true)) $f = $j; }
            if ($q >= 0 && $f >= 0) { $h = $i; $cq = $q; $cf = $f; }
        }
        if ($h < 0) throw new AppSheetError('The Quantity and FOC columns were not found. Please use the sheet format (button “Sheet format”).');
        $cand = [];
        for ($i = $h + 1; $i < count($aoa); $i++) {
            $r = $aoa[$i] ?? []; $p = $r[$cq] ?? null; $f = $r[$cf] ?? null;
            if (!is_float($p) && !is_int($p) || !is_float($f) && !is_int($f)) continue;   // blank rows and the "As per Price List" / "2+3" description row
            $text = false;
            foreach ($r as $c) if (is_string($c) && AppJs::trim($c) !== '') { $text = true; break; }
            $cand[] = ['p' => (float)$p, 'f' => (float)$f, 'text' => $text, 'row' => $i + 1];
        }
        $use = array_values(array_filter($cand, fn($c) => $c['text']));
        if (!$use) $use = $cand;   // the numbered row under the headings (1 2 3 ...) has no text; a bare two-column sheet has none either
        if (!$use) throw new AppSheetError('No rows with a Quantity and an FOC were found under the headings.');
        foreach ($use as $c) if (!AppJs::isInt($c['p']) || $c['p'] < 1 || !AppJs::isInt($c['f']) || $c['f'] < 0)
            throw new AppSheetError('Row ' . $c['row'] . ': Quantity must be a whole number (1 or more) and FOC a whole number (0 or more).');
        $seen = [];
        foreach ($use as $c) { $k = AppJs::numStr($c['p']); if (isset($seen[$k])) throw new AppSheetError('Row ' . $c['row'] . ': the Quantity ' . AppJs::fmtN($c['p']) . ' appears twice.'); $seen[$k] = 1; }
        if (count($use) > 100) throw new AppSheetError('A FOC list can have at most 100 rows.');
        $rows = array_map(fn($c) => ['p' => AppJs::numStr($c['p']), 'f' => AppJs::numStr($c['f'])], $use);
        usort($rows, fn($a, $b) => ((float)$a['p'] <=> (float)$b['p']));
        return $rows;
    }
}
