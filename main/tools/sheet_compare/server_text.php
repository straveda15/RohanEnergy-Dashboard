<?php
// The server's way (AppSheet::book + rows raw:false) on the same files as read_text.js; same output.
require $argv[1] . '/app-sheet.php';
$out = [];
foreach (json_decode(file_get_contents($argv[2]), true) as $f) {
    $b = file_get_contents($f);
    try { $book = AppSheet::book($b); } catch (AppSheetError $e) { $out[] = ['file' => $f, 'error' => 'unreadable']; continue; }
    $s = [];
    foreach ($book['names'] as $k => $n) $s[$n] = $book['sheets'][$k] === null ? null : AppSheet::rows($book['sheets'][$k], $book, false, '');
    $out[] = ['file' => $f, 'names' => $book['names'], 'sheets' => $s ?: new stdClass()];
}
echo json_encode($out, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE);
