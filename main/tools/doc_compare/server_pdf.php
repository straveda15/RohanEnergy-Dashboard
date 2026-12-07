<?php
// The SERVER's copy (site/app-docs.php) on the same cases as web_pdf.js.
//   php server_pdf.php <siteDir> <cases.json> <outDir> <pageUrl> <compress 0|1>
// Writes <outDir>/<id>.<doc>.srv.pdf and prints "<id>.<doc>\t<file name>" per document.
require $argv[1] . '/app-docs.php';
$cases = json_decode(file_get_contents($argv[2]), true);
$out = [];
foreach ($cases as $c) foreach ($c['docs'] ?? ['so', 'invoice'] as $k) {
    $o = $c['order'];
    try {
        $qr = $k === 'invoice' && !empty($o['doc_token']) ? preg_replace('~[^/]*$~', '', $argv[4]) . 'invoice.html?t=' . $o['doc_token'] : null;
        [$pdf, $name] = $k === 'invoice' ? AppDocs::taxInvoice($o, $qr, $argv[5] !== '0') : AppDocs::salesOrder($o, $argv[5] !== '0');
        file_put_contents("$argv[3]/{$c['id']}.$k.srv.pdf", $pdf);
        $out[] = "{$c['id']}.$k\t$name";
    } catch (Throwable $e) { $out[] = "{$c['id']}.$k\tERROR " . $e->getMessage() . ' @' . $e->getLine(); }
}
echo implode("\n", $out), "\n";
