<?php
// The SERVER's dashboard (site/app-dash.php) on rows given in a file, for the cases dash_compare.py cannot make through the portal (hidden columns).
//   php server_dash.php <siteDir> <in.json>   in = {payload: {data, orders, rev}, me, targets, cases: [{id, f, raw: [[sort, dir, limit] ...], dives, csv, exec, reports: [[key, arg]]}]}
require $argv[1] . '/app-dash.php';
$in = json_decode(file_get_contents($argv[2]), true);
$out = [];
foreach ($in['cases'] as $c) {
    $x = (new AppDash($in['payload'], $in['me'], AppDash::filtersIn(json_encode($c['f']))))->withTargets($in['targets']);
    $r = ['id' => $c['id'], 'view' => $x->view(), 'raw' => [], 'dives' => [], 'reports' => []];
    foreach ($c['raw'] as [$s, $d, $l]) $r['raw'][] = $x->raw($s, $d, $l);
    foreach ($c['dives'] as $n) $r['dives'][] = $x->dive($n);
    if (!empty($c['csv'])) { $r['dash_csv'] = $x->dashCsv(); $r['raw_csv'] = $x->rawCsv(); }
    if (!empty($c['exec'])) $r['exec'] = $x->execHtml();
    foreach ($c['reports'] as [$k, $a]) { $w = $x->report($k, (string)$a); $r['reports'][$k . ($a ? ':' . $a : '')] = is_string($w) ? ['error' => $w] : ['name' => $w[1], 'b64' => base64_encode($w[0])]; }
    $out[] = $r;
}
echo json_encode($out, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE | JSON_PARTIAL_OUTPUT_ON_ERROR);
