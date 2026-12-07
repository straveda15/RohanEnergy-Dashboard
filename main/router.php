<?php
// Router for the local preview server: pages, scripts and styles are always re-checked (Cache-Control: no-cache, like the live .htaccess),
// so an edited orders.js / orders.css is never served stale. Everything else is handled by PHP's built-in server as usual.
$p = rawurldecode((string)parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH));
if (preg_match('/\.(html|js|css)$/i', $p) && strpos($p, '..') === false) {
    $f = __DIR__ . '/site' . $p;
    if (is_file($f)) {
        $types = ['html' => 'text/html; charset=UTF-8', 'js' => 'application/javascript; charset=UTF-8', 'css' => 'text/css; charset=UTF-8'];
        header('Content-Type: ' . $types[strtolower(pathinfo($f, PATHINFO_EXTENSION))]);
        header('Cache-Control: no-cache');
        header('Content-Length: ' . filesize($f));
        readfile($f);
        return true;
    }
}
return false;
