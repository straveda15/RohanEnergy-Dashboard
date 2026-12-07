<?php
// The SERVER's way (site/app-sheet.php) on the same files as web_sheet.js; same output format.
//   php server_sheet.php <siteDir> <files.json>
require $argv[1] . '/app-sheet.php';
function clean($v) { if (is_float($v) && (is_nan($v) || is_infinite($v))) return null; if (is_array($v)) return array_map('clean', $v); return $v; }   // JSON.stringify writes NaN as null
$out = [];
foreach (json_decode(file_get_contents($argv[2]), true) as $f) {
    $b = file_get_contents($f); $r = ['file' => basename($f)];
    try { $ws = AppSheet::firstSheet($b); $r['sheet'] = $ws === null ? ['error' => 'empty'] : ['ref' => $ws['ref'], 'r0' => $ws['r0'], 'aoa' => clean($ws['aoa'])]; }
    catch (AppSheetError $e) { $r['sheet'] = ['error' => 'unreadable: ' . $e->getMessage()]; }
    try { $r['sap'] = ['rows' => AppSheet::sapRows($b, basename($f))]; } catch (AppSheetError $e) { $r['sap'] = ['error' => $e->getMessage()]; }
    $out[] = $r;
}
echo json_encode($out, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE);
