<?php
/**
 * QR code for the Tax Invoice (mobile app documents): a line-by-line port of the parts of qrcode.js (Kazuhiko Arase, MIT licence) the web uses:
 * qrcode(0, 'M'), addData(url) in Byte mode, make(), getModuleCount(), isDark(). Same tables, same mask choice, so the same modules as the web's code.
 * JavaScript "undefined" (padding of a polynomial) is kept as null and treated the way JavaScript does in ^ and ==.
 */

final class AppQr {
    private const PAD0 = 0xEC;
    private const PAD1 = 0x11;
    private const ECL = ['L' => 1, 'M' => 0, 'Q' => 3, 'H' => 2];
    private const MODE_8BIT = 4;
    private const G15 = (1 << 10) | (1 << 8) | (1 << 5) | (1 << 4) | (1 << 2) | (1 << 1) | (1 << 0);
    private const G18 = (1 << 12) | (1 << 11) | (1 << 10) | (1 << 9) | (1 << 8) | (1 << 5) | (1 << 2) | (1 << 0);
    private const G15_MASK = (1 << 14) | (1 << 12) | (1 << 10) | (1 << 4) | (1 << 1);
    private const PATTERN_POSITION = [
        [], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50], [6, 30, 54], [6, 32, 58], [6, 34, 62],
        [6, 26, 46, 66], [6, 26, 48, 70], [6, 26, 50, 74], [6, 30, 54, 78], [6, 30, 56, 82], [6, 30, 58, 86], [6, 34, 62, 90], [6, 28, 50, 72, 94],
        [6, 26, 50, 74, 98], [6, 30, 54, 78, 102], [6, 28, 54, 80, 106], [6, 32, 58, 84, 110], [6, 30, 58, 86, 114], [6, 34, 62, 90, 118],
        [6, 26, 50, 74, 98, 122], [6, 30, 54, 78, 102, 126], [6, 26, 52, 78, 104, 130], [6, 30, 56, 82, 108, 134], [6, 34, 60, 86, 112, 138],
        [6, 30, 58, 86, 114, 142], [6, 34, 62, 90, 118, 146], [6, 30, 54, 78, 102, 126, 150], [6, 24, 50, 76, 102, 128, 154],
        [6, 28, 54, 80, 106, 132, 158], [6, 32, 58, 84, 110, 136, 162], [6, 26, 54, 82, 110, 138, 166], [6, 30, 58, 86, 114, 142, 170]];
    /** [count, totalCount, dataCount] per block group; 4 rows per version in the order L, M, Q, H */
    private const RS_BLOCK = [
        [1, 26, 19],
        [1, 26, 16],
        [1, 26, 13],
        [1, 26, 9],
        [1, 44, 34],
        [1, 44, 28],
        [1, 44, 22],
        [1, 44, 16],
        [1, 70, 55],
        [1, 70, 44],
        [2, 35, 17],
        [2, 35, 13],
        [1, 100, 80],
        [2, 50, 32],
        [2, 50, 24],
        [4, 25, 9],
        [1, 134, 108],
        [2, 67, 43],
        [2, 33, 15, 2, 34, 16],
        [2, 33, 11, 2, 34, 12],
        [2, 86, 68],
        [4, 43, 27],
        [4, 43, 19],
        [4, 43, 15],
        [2, 98, 78],
        [4, 49, 31],
        [2, 32, 14, 4, 33, 15],
        [4, 39, 13, 1, 40, 14],
        [2, 121, 97],
        [2, 60, 38, 2, 61, 39],
        [4, 40, 18, 2, 41, 19],
        [4, 40, 14, 2, 41, 15],
        [2, 146, 116],
        [3, 58, 36, 2, 59, 37],
        [4, 36, 16, 4, 37, 17],
        [4, 36, 12, 4, 37, 13],
        [2, 86, 68, 2, 87, 69],
        [4, 69, 43, 1, 70, 44],
        [6, 43, 19, 2, 44, 20],
        [6, 43, 15, 2, 44, 16],
        [4, 101, 81],
        [1, 80, 50, 4, 81, 51],
        [4, 50, 22, 4, 51, 23],
        [3, 36, 12, 8, 37, 13],
        [2, 116, 92, 2, 117, 93],
        [6, 58, 36, 2, 59, 37],
        [4, 46, 20, 6, 47, 21],
        [7, 42, 14, 4, 43, 15],
        [4, 133, 107],
        [8, 59, 37, 1, 60, 38],
        [8, 44, 20, 4, 45, 21],
        [12, 33, 11, 4, 34, 12],
        [3, 145, 115, 1, 146, 116],
        [4, 64, 40, 5, 65, 41],
        [11, 36, 16, 5, 37, 17],
        [11, 36, 12, 5, 37, 13],
        [5, 109, 87, 1, 110, 88],
        [5, 65, 41, 5, 66, 42],
        [5, 54, 24, 7, 55, 25],
        [11, 36, 12, 7, 37, 13],
        [5, 122, 98, 1, 123, 99],
        [7, 73, 45, 3, 74, 46],
        [15, 43, 19, 2, 44, 20],
        [3, 45, 15, 13, 46, 16],
        [1, 135, 107, 5, 136, 108],
        [10, 74, 46, 1, 75, 47],
        [1, 50, 22, 15, 51, 23],
        [2, 42, 14, 17, 43, 15],
        [5, 150, 120, 1, 151, 121],
        [9, 69, 43, 4, 70, 44],
        [17, 50, 22, 1, 51, 23],
        [2, 42, 14, 19, 43, 15],
        [3, 141, 113, 4, 142, 114],
        [3, 70, 44, 11, 71, 45],
        [17, 47, 21, 4, 48, 22],
        [9, 39, 13, 16, 40, 14],
        [3, 135, 107, 5, 136, 108],
        [3, 67, 41, 13, 68, 42],
        [15, 54, 24, 5, 55, 25],
        [15, 43, 15, 10, 44, 16],
        [4, 144, 116, 4, 145, 117],
        [17, 68, 42],
        [17, 50, 22, 6, 51, 23],
        [19, 46, 16, 6, 47, 17],
        [2, 139, 111, 7, 140, 112],
        [17, 74, 46],
        [7, 54, 24, 16, 55, 25],
        [34, 37, 13],
        [4, 151, 121, 5, 152, 122],
        [4, 75, 47, 14, 76, 48],
        [11, 54, 24, 14, 55, 25],
        [16, 45, 15, 14, 46, 16],
        [6, 147, 117, 4, 148, 118],
        [6, 73, 45, 14, 74, 46],
        [11, 54, 24, 16, 55, 25],
        [30, 46, 16, 2, 47, 17],
        [8, 132, 106, 4, 133, 107],
        [8, 75, 47, 13, 76, 48],
        [7, 54, 24, 22, 55, 25],
        [22, 45, 15, 13, 46, 16],
        [10, 142, 114, 2, 143, 115],
        [19, 74, 46, 4, 75, 47],
        [28, 50, 22, 6, 51, 23],
        [33, 46, 16, 4, 47, 17],
        [8, 152, 122, 4, 153, 123],
        [22, 73, 45, 3, 74, 46],
        [8, 53, 23, 26, 54, 24],
        [12, 45, 15, 28, 46, 16],
        [3, 147, 117, 10, 148, 118],
        [3, 73, 45, 23, 74, 46],
        [4, 54, 24, 31, 55, 25],
        [11, 45, 15, 31, 46, 16],
        [7, 146, 116, 7, 147, 117],
        [21, 73, 45, 7, 74, 46],
        [1, 53, 23, 37, 54, 24],
        [19, 45, 15, 26, 46, 16],
        [5, 145, 115, 10, 146, 116],
        [19, 75, 47, 10, 76, 48],
        [15, 54, 24, 25, 55, 25],
        [23, 45, 15, 25, 46, 16],
        [13, 145, 115, 3, 146, 116],
        [2, 74, 46, 29, 75, 47],
        [42, 54, 24, 1, 55, 25],
        [23, 45, 15, 28, 46, 16],
        [17, 145, 115],
        [10, 74, 46, 23, 75, 47],
        [10, 54, 24, 35, 55, 25],
        [19, 45, 15, 35, 46, 16],
        [17, 145, 115, 1, 146, 116],
        [14, 74, 46, 21, 75, 47],
        [29, 54, 24, 19, 55, 25],
        [11, 45, 15, 46, 46, 16],
        [13, 145, 115, 6, 146, 116],
        [14, 74, 46, 23, 75, 47],
        [44, 54, 24, 7, 55, 25],
        [59, 46, 16, 1, 47, 17],
        [12, 151, 121, 7, 152, 122],
        [12, 75, 47, 26, 76, 48],
        [39, 54, 24, 14, 55, 25],
        [22, 45, 15, 41, 46, 16],
        [6, 151, 121, 14, 152, 122],
        [6, 75, 47, 34, 76, 48],
        [46, 54, 24, 10, 55, 25],
        [2, 45, 15, 64, 46, 16],
        [17, 152, 122, 4, 153, 123],
        [29, 74, 46, 14, 75, 47],
        [49, 54, 24, 10, 55, 25],
        [24, 45, 15, 46, 46, 16],
        [4, 152, 122, 18, 153, 123],
        [13, 74, 46, 32, 75, 47],
        [48, 54, 24, 14, 55, 25],
        [42, 45, 15, 32, 46, 16],
        [20, 147, 117, 4, 148, 118],
        [40, 75, 47, 7, 76, 48],
        [43, 54, 24, 22, 55, 25],
        [10, 45, 15, 67, 46, 16],
        [19, 148, 118, 6, 149, 119],
        [18, 75, 47, 31, 76, 48],
        [34, 54, 24, 34, 55, 25],
        [20, 45, 15, 61, 46, 16]
    ];

    private int $type;
    private int $ecl;
    private array $modules = [];
    private int $count = 0;
    private ?array $cache = null;
    private array $data = [];          // byte strings
    private static ?array $exp = null;
    private static array $log = [];

    public function __construct(int $typeNumber, string $level) { $this->type = $typeNumber; $this->ecl = self::ECL[$level]; self::tables(); }

    /** qrcode.stringToBytes 'default': the low byte of each UTF-16 code unit */
    public function addData(string $utf8): void {
        $bytes = [];
        foreach (self::utf16Units($utf8) as $u) $bytes[] = $u & 0xff;
        $this->data[] = $bytes;
        $this->cache = null;
    }
    public function getModuleCount(): int { return $this->count; }
    public function isDark(int $r, int $c): bool { return (bool)$this->modules[$r][$c]; }

    public function make(): void {
        if ($this->type < 1) {
            $t = 1;
            for (; $t < 40; $t++) {
                $blocks = $this->rsBlocks($t);
                $buf = new AppQrBits();
                foreach ($this->data as $d) { $buf->put(self::MODE_8BIT, 4); $buf->put(count($d), self::lengthInBits($t)); foreach ($d as $b) $buf->put($b, 8); }
                $total = 0;
                foreach ($blocks as $b) $total += $b[1];
                if ($buf->length <= $total * 8) break;
            }
            $this->type = $t;
        }
        $this->makeImpl(false, $this->bestMask());
    }

    private static function utf16Units(string $s): array {
        $out = [];
        foreach (preg_split('//u', $s, -1, PREG_SPLIT_NO_EMPTY) ?: [] as $ch) {
            $cp = mb_ord($ch, 'UTF-8');
            if ($cp > 0xFFFF) { $cp -= 0x10000; $out[] = 0xD800 + ($cp >> 10); $out[] = 0xDC00 + ($cp & 0x3FF); }
            else $out[] = $cp;
        }
        return $out;
    }

    private static function tables(): void {
        if (self::$exp !== null) return;
        $e = [];
        for ($i = 0; $i < 8; $i++) $e[$i] = 1 << $i;
        for ($i = 8; $i < 256; $i++) $e[$i] = $e[$i - 4] ^ $e[$i - 5] ^ $e[$i - 6] ^ $e[$i - 8];
        $l = [];
        for ($i = 0; $i < 255; $i++) $l[$e[$i]] = $i;
        self::$exp = $e; self::$log = $l;
    }
    /** QRMath.glog / gexp, with JavaScript's undefined / NaN carried as null */
    private static function glog($n): ?int {
        if ($n === null) return null;
        if ($n < 1) throw new RuntimeException('glog(' . $n . ')');
        return self::$log[$n] ?? null;
    }
    private static function gexp($n): ?int {
        if ($n === null) return null;
        while ($n < 0) $n += 255;
        while ($n >= 256) $n -= 255;
        return self::$exp[$n] ?? null;
    }
    private static function add($a, $b) { return $a === null || $b === null ? null : $a + $b; }
    private static function xorJs($a, $b): int { return ($a ?? 0) ^ ($b ?? 0); }

    /** qrPolynomial(num, shift): leading zeros dropped (undefined is not == 0 in JavaScript), shift slots of undefined at the end */
    private static function poly(array $num, int $shift): array {
        $off = 0;
        $n = count($num);
        while ($off < $n && $num[$off] !== null && $num[$off] == 0) $off++;
        $out = [];
        for ($i = 0; $i < $n - $off; $i++) $out[$i] = $num[$i + $off];
        for ($i = 0; $i < $shift; $i++) $out[] = null;
        return $out;
    }
    private static function polyMultiply(array $a, array $e): array {
        $num = array_fill(0, count($a) + count($e) - 1, null);
        for ($i = 0; $i < count($a); $i++)
            for ($j = 0; $j < count($e); $j++)
                $num[$i + $j] = self::xorJs($num[$i + $j], self::gexp(self::add(self::glog($a[$i]), self::glog($e[$j]))));
        return self::poly($num, 0);
    }
    private static function polyMod(array $a, array $e): array {
        while (true) {
            if (count($a) - count($e) < 0) return $a;
            $ratio = self::add(self::glog($a[0]), ($g = self::glog($e[0])) === null ? null : -$g);
            $num = $a;
            for ($i = 0; $i < count($e); $i++) $num[$i] = self::xorJs($num[$i], self::gexp(self::add(self::glog($e[$i]), $ratio)));
            $a = self::poly($num, 0);
        }
    }
    private static function ecPoly(int $len): array {
        $a = self::poly([1], 0);
        for ($i = 0; $i < $len; $i++) $a = self::polyMultiply($a, self::poly([1, self::gexp($i)], 0));
        return $a;
    }

    private static function lengthInBits(int $type): int {
        if (1 <= $type && $type < 10) return 8;
        if ($type < 41) return 16;
        throw new RuntimeException('type:' . $type);
    }
    private function rsBlocks(int $type): array {
        $row = self::RS_BLOCK[($type - 1) * 4 + [1 => 0, 0 => 1, 3 => 2, 2 => 3][$this->ecl]];
        $list = [];
        for ($i = 0; $i < count($row) / 3; $i++)
            for ($j = 0; $j < $row[$i * 3]; $j++) $list[] = [$row[$i * 3 + 1], $row[$i * 3 + 2]];   // [totalCount, dataCount]
        return $list;
    }
    private static function bchDigit(int $d): int { $n = 0; while ($d != 0) { $n++; $d = ($d >> 1) & 0x7FFFFFFF; } return $n; }
    private static function bchTypeInfo(int $data): int {
        $d = $data << 10;
        while (self::bchDigit($d) - self::bchDigit(self::G15) >= 0) $d ^= (self::G15 << (self::bchDigit($d) - self::bchDigit(self::G15)));
        return (($data << 10) | $d) ^ self::G15_MASK;
    }
    private static function bchTypeNumber(int $data): int {
        $d = $data << 12;
        while (self::bchDigit($d) - self::bchDigit(self::G18) >= 0) $d ^= (self::G18 << (self::bchDigit($d) - self::bchDigit(self::G18)));
        return ($data << 12) | $d;
    }
    private static function mask(int $p, int $i, int $j): bool {
        switch ($p) {
            case 0: return ($i + $j) % 2 == 0;
            case 1: return $i % 2 == 0;
            case 2: return $j % 3 == 0;
            case 3: return ($i + $j) % 3 == 0;
            case 4: return (intdiv($i, 2) + intdiv($j, 3)) % 2 == 0;
            case 5: return ($i * $j) % 2 + ($i * $j) % 3 == 0;
            case 6: return (($i * $j) % 2 + ($i * $j) % 3) % 2 == 0;
            case 7: return (($i * $j) % 3 + ($i + $j) % 2) % 2 == 0;
        }
        throw new RuntimeException('bad maskPattern:' . $p);
    }

    private function makeImpl(bool $test, int $maskPattern): void {
        $this->count = $this->type * 4 + 17;
        $this->modules = array_fill(0, $this->count, array_fill(0, $this->count, null));
        $this->probe(0, 0);
        $this->probe($this->count - 7, 0);
        $this->probe(0, $this->count - 7);
        $this->adjust();
        $this->timing();
        $this->typeInfo($test, $maskPattern);
        if ($this->type >= 7) $this->typeNumber($test);
        if ($this->cache === null) $this->cache = $this->createData();
        $this->mapData($this->cache, $maskPattern);
    }
    private function probe(int $row, int $col): void {
        for ($r = -1; $r <= 7; $r++) {
            if ($row + $r <= -1 || $this->count <= $row + $r) continue;
            for ($c = -1; $c <= 7; $c++) {
                if ($col + $c <= -1 || $this->count <= $col + $c) continue;
                $this->modules[$row + $r][$col + $c] = (0 <= $r && $r <= 6 && ($c == 0 || $c == 6)) || (0 <= $c && $c <= 6 && ($r == 0 || $r == 6)) || (2 <= $r && $r <= 4 && 2 <= $c && $c <= 4);
            }
        }
    }
    private function bestMask(): int {
        $min = 0; $pattern = 0;
        for ($i = 0; $i < 8; $i++) {
            $this->makeImpl(true, $i);
            $lost = $this->lostPoint();
            if ($i == 0 || $min > $lost) { $min = $lost; $pattern = $i; }
        }
        return $pattern;
    }
    private function timing(): void {
        for ($r = 8; $r < $this->count - 8; $r++) { if ($this->modules[$r][6] !== null) continue; $this->modules[$r][6] = ($r % 2 == 0); }
        for ($c = 8; $c < $this->count - 8; $c++) { if ($this->modules[6][$c] !== null) continue; $this->modules[6][$c] = ($c % 2 == 0); }
    }
    private function adjust(): void {
        $pos = self::PATTERN_POSITION[$this->type - 1];
        foreach ($pos as $row) foreach ($pos as $col) {
            if ($this->modules[$row][$col] !== null) continue;
            for ($r = -2; $r <= 2; $r++) for ($c = -2; $c <= 2; $c++)
                $this->modules[$row + $r][$col + $c] = $r == -2 || $r == 2 || $c == -2 || $c == 2 || ($r == 0 && $c == 0);
        }
    }
    private function typeNumber(bool $test): void {
        $bits = self::bchTypeNumber($this->type);
        for ($i = 0; $i < 18; $i++) $this->modules[intdiv($i, 3)][$i % 3 + $this->count - 8 - 3] = (!$test && (($bits >> $i) & 1) == 1);
        for ($i = 0; $i < 18; $i++) $this->modules[$i % 3 + $this->count - 8 - 3][intdiv($i, 3)] = (!$test && (($bits >> $i) & 1) == 1);
    }
    private function typeInfo(bool $test, int $maskPattern): void {
        $bits = self::bchTypeInfo(($this->ecl << 3) | $maskPattern);
        for ($i = 0; $i < 15; $i++) {
            $mod = (!$test && (($bits >> $i) & 1) == 1);
            if ($i < 6) $this->modules[$i][8] = $mod;
            elseif ($i < 8) $this->modules[$i + 1][8] = $mod;
            else $this->modules[$this->count - 15 + $i][8] = $mod;
        }
        for ($i = 0; $i < 15; $i++) {
            $mod = (!$test && (($bits >> $i) & 1) == 1);
            if ($i < 8) $this->modules[8][$this->count - $i - 1] = $mod;
            elseif ($i < 9) $this->modules[8][15 - $i - 1 + 1] = $mod;
            else $this->modules[8][15 - $i - 1] = $mod;
        }
        $this->modules[$this->count - 8][8] = !$test;
    }
    private function mapData(array $data, int $maskPattern): void {
        $inc = -1; $row = $this->count - 1; $bitIndex = 7; $byteIndex = 0;
        for ($col = $this->count - 1; $col > 0; $col -= 2) {
            if ($col == 6) $col -= 1;
            while (true) {
                for ($c = 0; $c < 2; $c++) {
                    if ($this->modules[$row][$col - $c] === null) {
                        $dark = false;
                        if ($byteIndex < count($data)) $dark = ((($data[$byteIndex] >> $bitIndex) & 1) == 1);
                        if (self::mask($maskPattern, $row, $col - $c)) $dark = !$dark;
                        $this->modules[$row][$col - $c] = $dark;
                        $bitIndex--;
                        if ($bitIndex == -1) { $byteIndex++; $bitIndex = 7; }
                    }
                }
                $row += $inc;
                if ($row < 0 || $this->count <= $row) { $row -= $inc; $inc = -$inc; break; }
            }
        }
    }
    private function createData(): array {
        $blocks = $this->rsBlocks($this->type);
        $buf = new AppQrBits();
        foreach ($this->data as $d) { $buf->put(self::MODE_8BIT, 4); $buf->put(count($d), self::lengthInBits($this->type)); foreach ($d as $b) $buf->put($b, 8); }
        $total = 0;
        foreach ($blocks as $b) $total += $b[1];
        if ($buf->length > $total * 8) throw new RuntimeException('code length overflow. (' . $buf->length . '>' . $total * 8 . ')');
        if ($buf->length + 4 <= $total * 8) $buf->put(0, 4);
        while ($buf->length % 8 != 0) $buf->putBit(false);
        while (true) {
            if ($buf->length >= $total * 8) break;
            $buf->put(self::PAD0, 8);
            if ($buf->length >= $total * 8) break;
            $buf->put(self::PAD1, 8);
        }
        return $this->createBytes($buf, $blocks);
    }
    private function createBytes(AppQrBits $buf, array $blocks): array {
        $offset = 0; $maxDc = 0; $maxEc = 0; $dc = []; $ec = [];
        foreach ($blocks as $r => [$totalCount, $dcCount]) {
            $ecCount = $totalCount - $dcCount;
            $maxDc = max($maxDc, $dcCount); $maxEc = max($maxEc, $ecCount);
            $dc[$r] = [];
            for ($i = 0; $i < $dcCount; $i++) $dc[$r][$i] = 0xff & ($buf->buffer[$i + $offset] ?? 0);
            $offset += $dcCount;
            $rs = self::ecPoly($ecCount);
            $mod = self::polyMod(self::poly($dc[$r], count($rs) - 1), $rs);
            $ec[$r] = [];
            $n = count($rs) - 1;
            for ($i = 0; $i < $n; $i++) { $mi = $i + count($mod) - $n; $ec[$r][$i] = $mi >= 0 ? $mod[$mi] : 0; }
        }
        $data = [];
        for ($i = 0; $i < $maxDc; $i++) foreach ($blocks as $r => $_) if ($i < count($dc[$r])) $data[] = $dc[$r][$i];
        for ($i = 0; $i < $maxEc; $i++) foreach ($blocks as $r => $_) if ($i < count($ec[$r])) $data[] = $ec[$r][$i];
        return $data;
    }
    private function lostPoint() {
        $n = $this->count; $m = $this->modules; $lost = 0;
        for ($row = 0; $row < $n; $row++) for ($col = 0; $col < $n; $col++) {
            $same = 0; $dark = (bool)$m[$row][$col];
            for ($r = -1; $r <= 1; $r++) {
                if ($row + $r < 0 || $n <= $row + $r) continue;
                for ($c = -1; $c <= 1; $c++) {
                    if ($col + $c < 0 || $n <= $col + $c) continue;
                    if ($r == 0 && $c == 0) continue;
                    if ($dark == (bool)$m[$row + $r][$col + $c]) $same++;
                }
            }
            if ($same > 5) $lost += (3 + $same - 5);
        }
        for ($row = 0; $row < $n - 1; $row++) for ($col = 0; $col < $n - 1; $col++) {
            $cnt = (int)(bool)$m[$row][$col] + (int)(bool)$m[$row + 1][$col] + (int)(bool)$m[$row][$col + 1] + (int)(bool)$m[$row + 1][$col + 1];
            if ($cnt == 0 || $cnt == 4) $lost += 3;
        }
        for ($row = 0; $row < $n; $row++) for ($col = 0; $col < $n - 6; $col++)
            if ($m[$row][$col] && !$m[$row][$col + 1] && $m[$row][$col + 2] && $m[$row][$col + 3] && $m[$row][$col + 4] && !$m[$row][$col + 5] && $m[$row][$col + 6]) $lost += 40;
        for ($col = 0; $col < $n; $col++) for ($row = 0; $row < $n - 6; $row++)
            if ($m[$row][$col] && !$m[$row + 1][$col] && $m[$row + 2][$col] && $m[$row + 3][$col] && $m[$row + 4][$col] && !$m[$row + 5][$col] && $m[$row + 6][$col]) $lost += 40;
        $darkCount = 0;
        for ($col = 0; $col < $n; $col++) for ($row = 0; $row < $n; $row++) if ($m[$row][$col]) $darkCount++;
        $ratio = abs(100 * $darkCount / $n / $n - 50) / 5;
        return $lost + $ratio * 10;
    }
}

/** qrBitBuffer */
final class AppQrBits {
    public array $buffer = [];
    public int $length = 0;
    public function put(int $num, int $length): void { for ($i = 0; $i < $length; $i++) $this->putBit((($num >> ($length - $i - 1)) & 1) == 1); }
    public function putBit(bool $bit): void {
        $i = intdiv($this->length, 8);
        if (count($this->buffer) <= $i) $this->buffer[] = 0;
        if ($bit) $this->buffer[$i] |= (0x80 >> ($this->length % 8));
        $this->length++;
    }
}
