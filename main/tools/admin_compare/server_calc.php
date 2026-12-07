<?php
// The server's pure helpers (app-orders.php) on JSON cases from stdin, for the compare tools: {"price_rate": [[dlp, gst], ...]}
require __DIR__ . '/../../site/app-orders.php';
$in = json_decode(stream_get_contents(STDIN), true);
$out = [];
foreach ($in['price_rate'] ?? [] as [$d, $g]) $out['price_rate'][] = appPriceRate($d, $g);
echo json_encode($out, JSON_UNESCAPED_UNICODE);
