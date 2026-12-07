<?php
// Dev-only router for `php -S` on the Mac. PHP's built-in server ignores .htaccess, so without this it would serve files that
// Apache on cPanel refuses (mis-data/, pod-files/ with the uploaded receipts / PODs / invoices, config.php, users.php).
// This repeats those denies so the dev server behaves like the live site, then hands over to the kit's router.php.
// Not deployed: cPanel uses .htaccess.
$p = rawurldecode((string)parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH));
$p = '/' . ltrim(str_replace('\\', '/', $p), '/');
if (preg_match('#^/(mis-data|pod-files)(/|$)#i', $p) || preg_match('#^/(config|users)\.php$#i', $p) || preg_match('#/\.ht#i', $p)) {
    http_response_code(403);
    header('Content-Type: text/plain');
    echo 'Forbidden';
    return true;
}
return require __DIR__ . '/../../router.php';
