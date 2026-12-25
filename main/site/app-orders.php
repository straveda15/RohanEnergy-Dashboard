<?php
/**
 * Mobile app, Phase 8 (order administration): the parts of the web's browser code (orders.js) that work something out, copied here so the app shows
 * exactly what the web shows and the server stays the only place that calculates. Included by orders.php for the app's actions only: nothing here
 * runs for the web, and no web action changes.
 *  - appCorrectQuote: the Super Admin's "Edit order & rates" form (renderForm / updateTotals / rateLink / saveForm's checks), worked out as it is typed
 *  - appOrderFigures: an order's lines with rates and amounts as the order page and the review show them (itemsTable / reviewItemsTable)
 *  - appInvoiceForm / appInvoiceEdits: the Edit Tax Invoice form (openInvoiceEdit) and the corrections its Save sends (saveInvoiceEdit)
 *  - appFocView / appFocTemplate: the FOC page's figures (focCalc / focCells / focSave's checks) and its "Sheet format" workbook (focTemplate)
 *  - appPricesForm / appPriceRate: Set prices (openPrices / ratesCard: the DLP shown; savePrices: DLP -> rate before GST)
 *  - appMinHint: the Inventory page's minimum order hints and checks (drawInventory / saveMinOrder)
 *  - appBulkFile / appBulkRef: the bulk order upload read from the file (bulkRead), and one result per client_ref (a retry never creates the orders twice)
 */
require_once __DIR__ . '/app-js.php';

/** Number(v) for the values the browser has (JSON numbers, strings typed in a box) */
function appNum($v): float {
    if ($v === null || $v === false) return 0.0;
    if ($v === true) return 1.0;
    if (is_int($v) || is_float($v)) return (float)$v;
    if (is_string($v)) return AppJs::number($v);
    return NAN;
}
/** PHP data as the browser receives it (JSON types) */
function appJsonTypes($v) { return json_decode(json_encode($v, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE), true); }
/** orders.js rate4: the rate before GST from a price incl. GST, up to 4 decimals (UPDATE 29: the typed DLP stays exact) */
function appRate4(float $dlp, float $gst): string {
    return AppJs::numStr(AppJs::round($dlp / (1 + $gst / 100) * 1e4) / 1e4);
}
/** dlpOf: the price per EA incl. GST, 2 decimals */
function appDlpOf($rate, $gst): float {
    $g = ($gst === null || $gst === '') ? 18.0 : appNum($gst);
    return AppJs::round(appNum($rate) * (1 + $g / 100) * 100) / 100;
}
/** focFor: the free EA of the FOC list for an order of $paid EA */
function appFocFor(array $rules, string $item, float $paid): int {
    $f = 0; $at = 0;
    foreach ($rules as $r) if ($r['item'] === $item && $r['min_qty'] <= $paid && $r['min_qty'] >= $at) { $at = $r['min_qty']; $f = $r['foc_qty']; }
    return max(0, $f);
}
/** focCalcNote: "DLP 1,652.00 × 100 = 1,558.49 after FOC × 106 = 1,65,200.00 (incl. GST)" */
function appFocCalcNote($paid, $tot, $rate, $gst): string {
    $g = $gst === null ? 18.0 : appNum($gst);
    $dlp = appNum($rate) * (1 + $g / 100);
    if (!($dlp > 0) || !($tot > 0)) return '';
    return 'DLP ' . AppJs::money2($dlp) . ' × ' . AppJs::fmtN($paid) . ' = ' . AppJs::money2($dlp * $paid / $tot) . ' after FOC × ' . AppJs::fmtN($tot) . ' = ' . AppJs::money2($dlp * $paid) . ' (incl. GST)';
}
/** lineRate: the rate (before GST) and GST % fixed on a line, else the current list price; null = none */
function appLineRate(array $i, array $prices): ?array {
    if (($i['rate'] ?? null) !== null) return ['rate' => appNum($i['rate']), 'gst' => ($i['gst'] ?? null) === null ? 18.0 : appNum($i['gst']), 'list' => false];
    foreach ($prices as $p) if ($p['item'] === $i['item']) return AppJs::truthy($p['rate']) ? ['rate' => appNum($p['rate']), 'gst' => $p['gst'], 'list' => true] : null;
    return null;
}
/** rvLine: a line's FOC and ordered EA as they stand */
function appRvLine(array $i): array {
    $foc0 = $i['paid'] !== null ? max(0, AppJs::truthy($i['foc'] ?? 0) ? $i['foc'] : 0) : (AppJs::truthy($i['foc'] ?? 0) ? min($i['foc'], max(0, $i['ea'] - 1)) : 0);
    return [$foc0, $i['paid'] !== null ? $i['paid'] : max(1, $i['ea'] - $foc0)];
}
function appProducts(PDO $pdo): array { $o = []; foreach (ordProducts($pdo) as $p) $o[$p['name']] = $p; return $o; }

/**
 * An order's lines as the web's order page (itemsTable) and review (reviewItemsTable, for an order this user decides) show them: every figure a
 * display text, as the web writes it. $o and $prices with JSON types.
 */
function appOrderFigures(array $o, array $prices, array $me): array {
    $priced = $o['doc_type'] === 'invoice' || AppJs::truthy($o['tax_inv'] ?? false);
    $adminKind = $me['kind'] === 'admin';
    $rohanAdmin = $adminKind && empty($me['hsuper']);
    $focNote = function (array $i, ?array $r): string {
        if (!($i['foc'] > 0)) return '';
        return ($i['paid'] !== null ? AppJs::fmtN($i['paid']) . ' ordered + ' . AppJs::fmtN($i['foc']) . ' EA FOC (free of cost)' : 'Includes ' . AppJs::fmtN($i['foc']) . ' EA FOC (free of cost)');
    };
    // itemsTable
    $lines = []; $tot = 0.0; $anyList = false; $missing = false;
    foreach ($o['items'] as $i) {
        $L = ['item' => $i['item'], 'qty' => AppJs::fmtN($i['ea']), 'vol' => AppJs::fmtN($i['vol']), 'foc_note' => $focNote($i, null), 'calc_note' => '', 'rate' => null, 'gst' => null, 'amount' => null];
        if ($priced) {
            $r = appLineRate($i, $prices);
            if (!$r) { $missing = true; $L['rate'] = $L['gst'] = $L['amount'] = '—'; }
            else {
                if ($r['list']) $anyList = true;
                $pd = $i['paid'] !== null ? $i['paid'] : $i['ea'];
                $erate = appDlpOf($r['rate'], $r['gst']); $amt = $erate * $pd; $tot += $amt;
                $L['rate'] = AppJs::money2($erate) . ($r['list'] ? '*' : ''); $L['gst'] = AppJs::fmtN($r['gst']) . '%'; $L['amount'] = AppJs::money2($amt);
                if ($i['foc'] > 0 && $i['paid'] !== null) $L['calc_note'] = appFocCalcNote($i['paid'], $i['ea'], $r['rate'], $r['gst']);
            }
        }
        $lines[] = $L;
    }
    $items = ['lines' => $lines, 'total' => ['qty' => AppJs::fmtN($o['total_ea']), 'vol' => AppJs::fmtN($o['total_vol']), 'amount' => $priced ? ($missing ? '—' : AppJs::money2($tot)) : null],
              'note' => $priced && $anyList ? '* Current list price set by Rohan Energy. It is fixed on the order when it is approved' . ($adminKind ? ', unless you change the rate with Edit.' : '; the Superadmin may change it before then.') : null];
    // reviewItemsTable (the order waits for this user's decision)
    $review = null;
    if ($o['status'] === 'pending' && AppJs::truthy($o['can_decide'] ?? false)) {
        $lines = []; $tot = 0.0; $anyList = false; $missing = false;
        foreach ($o['items'] as $i) {
            [$foc0, $paid] = appRvLine($i);
            $r = $priced ? appLineRate($i, $prices) : null;
            $L = ['item' => $i['item'], 'calc_note' => $r ? appFocCalcNote($paid, $paid + $foc0, $r['rate'], $r['gst']) : '', 'ordered' => AppJs::fmtN($paid), 'foc' => AppJs::fmtN($foc0),
                  'total' => AppJs::fmtN($paid + $foc0), 'vol' => AppJs::fmtN($i['vol']), 'rate_after_foc' => null, 'gst' => null, 'amount' => null];
            if ($priced) {
                if (!$r) { $missing = true; $L['rate_after_foc'] = $L['gst'] = $L['amount'] = '—'; }
                else {
                    if ($r['list']) $anyList = true;
                    $dlp = appDlpOf($r['rate'], $r['gst']); $tot += $dlp * $paid;
                    $L['rate_after_foc'] = AppJs::money2($dlp * $paid / ($paid + $foc0)) . ($r['list'] ? '*' : ''); $L['gst'] = AppJs::fmtN($r['gst']) . '%'; $L['amount'] = AppJs::money2($dlp * $paid);
                }
            }
            $lines[] = $L;
        }
        $notes = [];
        if ($rohanAdmin) $notes[] = 'To change the FOC of a line, use Edit order & rates — it has a FOC column.';
        if ($priced && $anyList) $notes[] = '* Current list price set by Rohan Energy. It is fixed on the order when it is approved.';
        $review = ['lines' => $lines, 'total' => ['total' => AppJs::fmtN($o['total_ea']), 'vol' => AppJs::fmtN($o['total_vol']), 'amount' => $priced ? ($missing ? '—' : AppJs::money2($tot)) : null], 'notes' => $notes];
    }
    return ['priced' => $priced, 'items' => $items, 'review' => $review];
}

/**
 * The Rohan Energy Super Admin correcting someone else's pending order: what the web's Edit form shows as it is typed (FOC column; for an order HPCL placed
 * also rate / final rate / GST %), and what its Save would refuse. Nothing is saved. Body: id, open (the form as it opens) or sap_code + items
 * [{item, qty, foc: text | null (follows the FOC list), rate, gst, final, sync: 'rate' | 'gst' | 'final' | 'blur' | null}].
 */
function appCorrectQuote(PDO $pdo, array $me, array $body, int $id): void {
    $o = ordLoad($pdo, $me, $id);
    if (!$o) ordFail(404, 'Order not found.');
    if (empty($o['can']['correct'])) ordFail(409, $o['status'] !== 'pending' ? 'This order can no longer be edited because it is ' . $o['status'] . '.' : 'You cannot correct this order.');
    $O = appJsonTypes($o);
    $rateMode = $O['doc_type'] === 'invoice';
    $vme = $me; $vme['zone'] = $o['zone']; $vme['zones'] = [$o['zone']]; $vme['ros'] = []; $vme['focEdit'] = true;
    if ($rateMode) { $vme['byHpcl'] = true; $vme['rates'] = true; }
    $products = appProducts($pdo);
    $per = fn(string $n): int => (int)(($products[$n]['per_carton'] ?? 0) ?: 1);
    $lit = fn(string $n): int => (int)(($products[$n]['litres'] ?? 0) ?: (ORD_L_PER_EA ?: 20));
    $unit = fn(string $n): string => $per($n) > 1 ? 'cartons' : 'EA';
    $prices = appJsonTypes(ordPrices($pdo));
    $rules = ordFocRules($pdo);
    $stockOn = ordStockEnabled($pdo);
    $stock = [];
    foreach (ordStock($pdo, $id) as $s) $stock[$s['item']] = $s['ea'];
    $minAll = ordMinOrder($pdo);
    $minFor = fn(string $n): int => $rateMode || $n === '' ? 0 : (int)(($per($n) > 1 ? $minAll['ctn'] : $minAll['ea']) ?: 0);
    $listPrice = function (string $n) use ($prices): array {
        foreach ($prices as $p) if ($p['item'] === $n) return AppJs::truthy($p['rate']) ? ['rate' => AppJs::str($p['rate']), 'gst' => AppJs::str($p['gst'])] : ['rate' => '', 'gst' => '18'];
        return ['rate' => '', 'gst' => '18'];
    };
    $str = fn($v): ?string => $v === null ? null : (is_scalar($v) ? (string)$v : '');
    $digits = fn($v): string => preg_replace('/\D+/', '', (string)$v);   // the quantity / FOC boxes take digits only

    // the lines as the form holds them (texts)
    $in = [];
    $open = !empty($body['open']);
    if ($open) {
        foreach ($O['items'] as $i) {
            $r = $rateMode ? appLineRate($i, $prices) : null;
            [$foc0, $paid] = appRvLine($i);
            $pc = $per($i['item']);
            $in[] = ['item' => $i['item'], 'qty' => AppJs::numStr($pc > 1 ? $paid / $pc : $paid), 'foc' => (string)$foc0, 'manual' => $foc0 !== appFocFor($rules, $i['item'], $paid),
                     'rate' => $r ? AppJs::numStr($r['rate']) : '', 'gst' => $r ? AppJs::str($r['gst']) : '', 'final' => null, 'sync' => null, 'gst0' => null];
        }
        $sap = (string)$o['sap_code'];
    } else {
        $raw = is_array($body['items'] ?? null) ? array_values($body['items']) : [];
        foreach (array_slice($raw, 0, 50) as $it) {
            if (!is_array($it)) continue;
            $name = ordStr($it['item'] ?? '', 80);
            $manual = array_key_exists('foc', $it) && $it['foc'] !== null;
            $L = ['item' => $name, 'qty' => $digits($it['qty'] ?? ''), 'foc' => $manual ? $digits($it['foc']) : null, 'manual' => $manual,
                  'rate' => $str($it['rate'] ?? null), 'gst' => $str($it['gst'] ?? null), 'final' => $str($it['final'] ?? null), 'sync' => (string)($it['sync'] ?? ''),
                  'gst0' => $str($it['gst0'] ?? null)];   // gst0: the GST % box as the rows were last drawn (the web's FOC note uses it until they are drawn again)
            if ($rateMode && $L['rate'] === null && $L['gst'] === null) { $lp = $listPrice($name); $L['rate'] = $lp['rate']; $L['gst'] = $lp['gst']; }   // tryAdd: a new line starts at the list price
            $in[] = $L;
        }
        $sap = ordStr($body['sap_code'] ?? '', 12);
    }

    // updateTotals / rateLink, line by line
    $lines = []; $T = ['ea' => 0, 'foc' => 0, 'vol' => 0, 'amt' => 0.0, 'gst' => 0.0];
    foreach ($in as $k => $L) {
        $name = $L['item']; $pc = $per($name);
        $rateT = (string)($L['rate'] ?? ''); $gstT = (string)($L['gst'] ?? ''); $finT = $L['final'];
        if ($rateMode) {
            $gv = AppJs::parseFloat($gstT); $gg = is_nan($gv) ? 18.0 : $gv;
            if ($L['sync'] === 'final') { $d = AppJs::parseFloat((string)$finT); $rateT = $d > 0 ? appRate4($d, $gg) : ''; }
            elseif ($L['sync'] === 'rate' || $L['sync'] === 'gst') { $x = AppJs::parseFloat($rateT); $finT = $x > 0 ? AppJs::numStr(appDlpOf($x, $gg)) : ''; }
            elseif ($L['sync'] === 'blur') { if (AppJs::parseFloat($rateT) > 0) $finT = AppJs::numStr(appDlpOf($rateT, $gg)); }
            if ($finT === null) $finT = AppJs::parseFloat($rateT) > 0 ? AppJs::numStr(appDlpOf($rateT, $gstT)) : '';   // renderItemRows
        } else { $rateT = ''; $gstT = ''; $finT = ''; }
        $nq = AppJs::parseInt($L['qty']);
        $n = $nq > 0 ? $nq * $pc : $nq;
        $focT = $L['foc'];
        if ($pc > 1) $focT = '0';   // the 1X5L has no FOC (its box is disabled)
        elseif (!$L['manual'] && !$open) $focT = (string)($nq > 0 ? appFocFor($rules, $name, $nq) : 0);   // the FOC follows the FOC list until it is typed in
        $fv = AppJs::parseInt((string)$focT);
        $fc = $n > 0 && $pc === 1 ? ($fv >= 0 ? $fv : 0) : 0;
        $tot = $n > 0 ? $n + $fc : 0;
        $lpr = $lit($name);
        if ($n > 0) { $T['ea'] += $tot; $T['foc'] += $fc; $T['vol'] += $tot * $lpr; }
        $av = $stockOn ? ($stock[$name] ?? null) : null;
        $over = $av !== null && $tot > $av ? 'Only ' . AppJs::fmtN($av) . ' EA available' . ($fc > 0 ? ' (' . AppJs::fmtN($n) . ' ordered + ' . AppJs::fmtN($fc) . ' FOC)' : '') . '.' : '';
        $lp = $listPrice($name);
        $gst0 = $L['gst0'] ?? $gstT;
        $g0 = $rateMode && $gst0 !== '' ? AppJs::parseFloat($gst0) : AppJs::parseFloat($lp['gst']);
        $r0 = AppJs::parseFloat($rateMode ? $rateT : (AppJs::parseFloat($lp['rate']) > 0 ? $lp['rate'] : ''));
        $focNote = $fc > 0 ? '+ ' . AppJs::fmtN($fc) . ' EA FOC (free of cost) = ' . AppJs::fmtN($tot) . ' EA' : '';
        $calc = $fc > 0 && $r0 > 0 ? appFocCalcNote($n, $tot, $r0, is_nan($g0) ? NAN : $g0) : '';
        $r = $r0;
        $gx0 = $rateMode ? AppJs::parseFloat($gstT) : NAN;
        $gg2 = $rateMode && !is_nan($gx0) ? $gx0 : (is_nan($g0) ? 18.0 : $g0);
        $dl = $r > 0 ? appDlpOf($r, $gg2) : 0.0;
        $a = ($n > 0 && $r > 0) ? ($rateMode ? $n * $r * (1 + $gg2 / 100) : $n * $dl) : 0.0;
        $T['amt'] += $a;
        $gx = $rateMode && $n > 0 && $r > 0 ? $n * $r * $gg2 / 100 : 0.0;
        $T['gst'] += $gx;
        $q = AppJs::parseInt($L['qty']); $q = is_nan($q) ? 0 : $q; $mn = $minFor($name);
        $ctn = $pc > 1 && $nq > 0 ? '= ' . AppJs::fmtN($nq * $pc) . ' cans (' . AppJs::fmtN($nq * $pc * $lpr) . ' L)' : '';
        // what Save sends for this line (saveForm's payload)
        $save = ['item' => $name, 'ea' => $L['qty'] === '' ? null : AppJs::json(AppJs::number($L['qty']) * $pc), 'foc' => ($focT === '' || $focT === null) ? null : AppJs::json(AppJs::number((string)$focT))];
        if ($rateMode) { $save['rate'] = $rateT === '' ? null : AppJs::json(AppJs::number($rateT)); $save['gst'] = $gstT === '' ? null : AppJs::json(AppJs::number($gstT)); }
        $lines[] = [
            'item' => $name, 'unit' => $unit($name), 'per_carton' => $pc, 'qty' => $L['qty'], 'foc' => (string)$focT, 'manual' => (bool)$L['manual'], 'foc_editable' => $pc === 1,
            'rate' => $rateT, 'gst' => $gstT, 'final' => (string)$finT, 'gst0' => $rateMode ? $gst0 : '',
            'vol' => $n > 0 ? AppJs::fmtN($tot * $lpr) : '—', 'list_rate' => $rateMode ? null : ($r > 0 ? AppJs::money2($dl) : '—'),
            'amount' => $a ? AppJs::money2($a) : '—', 'gst_amount' => $rateMode ? ($gx ? AppJs::money2($gx) : '—') : null,
            'foc_note' => $focNote, 'calc_note' => $calc, 'ctn_note' => $ctn,
            'available' => $stockOn ? ($av === null ? 'Available: no limit' : 'Available: ' . AppJs::fmtN($av) . ' EA') : '',
            'over_error' => $over, 'min_error' => $mn > 0 && $q > 0 && $q < $mn ? 'Minimum ' . AppJs::fmtN($mn) . ' ' . $unit($name) . ' for each item.' : '',
            'save' => $save,
        ];
    }

    // the outlet of the SAP code (ordCheck, inside the order's zone)
    $outlet = null; $sapErr = null;
    if ($sap !== '') {
        [$hd, $he] = ordCheck($pdo, ['date' => substr((string)$o['order_date'], 0, 10), 'sap_code' => $sap, 'id' => $id, 'items' => []], $vme, false);
        if (isset($he['sap_code'])) $sapErr = str_replace('not your zone (', 'not the order\'s zone (', $he['sap_code']);
        elseif ($hd) $outlet = ['sap_code' => $sap, 'zone' => $hd['zone'], 'state' => $hd['state'], 'ro' => $hd['ro'], 'outlet' => $hd['outlet'], 'district' => $hd['district'],
                                'sales_area' => (string)$hd['sales_area'], 'address' => $hd['detail']['outlet_address'], 'phone' => $hd['detail']['outlet_phone'],
                                'pincode' => $hd['detail']['outlet_pincode'], 'gstin' => $hd['detail']['outlet_gstin']];
    }

    // saveForm's quick checks, then the server's own (a pending order stays pending: checked like a submission)
    $err = [];
    if ($sap === '') $err['sap_code'] = 'Enter the SAP code';
    elseif (!$outlet) $err['sap_code'] = 'Enter a valid SAP code from your zone — the outlet details must fill in first';
    $payload = array_map(fn($l) => $l['save'], $lines);
    foreach ($payload as $k => $it) {
        if (!(is_int($it['ea']) || is_float($it['ea'])) || !($it['ea'] >= 1)) $err["item_$k"] = 'Enter a quantity greater than 0';
        else { $av = $stockOn ? ($stock[$it['item']] ?? null) : null; if ($av !== null && $it['ea'] > $av) $err["item_$k"] = 'Only ' . AppJs::fmtN($av) . ' EA of this product is available.'; }
        if (!((is_int($it['foc']) || is_float($it['foc'])) && AppJs::isInt((float)$it['foc']) && $it['foc'] >= 0)) $err["foc_$k"] = 'Enter the FOC (0 or more)';
        if ($rateMode) {
            if (!(is_int($it['rate']) || is_float($it['rate'])) || !($it['rate'] > 0)) $err["rate_$k"] = 'Enter the rate';
            if ($it['gst'] === null || !($it['gst'] >= 0 && $it['gst'] <= 100)) $err["gst_$k"] = 'Enter the GST %';
        }
    }
    if (!$payload) $err['items'] = 'Add at least one item before saving';
    elseif (!$rateMode) {
        $low = false;
        foreach ($payload as $k => $it) {
            $pc = $per($it['item']); $nn = (is_int($it['ea']) || is_float($it['ea'])) && $it['ea'] >= 1 ? $it['ea'] / $pc : 0; $mn = $minFor($it['item']);
            if ($mn > 0 && $nn >= 1 && $nn < $mn) { $low = true; $err["item_$k"] ??= 'Minimum ' . AppJs::fmtN($mn) . ' ' . $unit($it['item']) . ' for each item' . ($pc > 1 ? ' (' . AppJs::fmtN($mn * $pc) . ' cans)' : '') . ' — this line has ' . AppJs::fmtN($nn) . '.'; }
        }
        if ($low) $err['items'] = 'Each item must have at least its minimum quantity — the minimum is per item, not the order\'s total.';
    }
    if (!$err) {
        [$data, $se] = ordCheck($pdo, ['date' => substr((string)$o['order_date'], 0, 10), 'sap_code' => $sap, 'id' => $id, 'items' => $payload], $vme, true);
        $err = $se;
        if (!$err && !$rateMode && !ordHasApprover($o['zone'], [$data['ro']], [(string)$data['sales_area']]))
            $err['sap_code'] = 'No HPCL officer is mapped to the ' . $data['ro'] . ' region (' . $o['zone'] . '), so this order cannot be moved there.';
    }

    $used = array_column($lines, 'item');
    ordOut(['quote' => [
        'mode' => 'correct', 'rates' => $rateMode, 'stock_on' => $stockOn,
        'order' => ['id' => $id, 'ref' => $o['ref'], 'zone' => $o['zone'], 'doc_type' => $O['doc_type'], 'order_date' => $o['order_date'], 'remarks' => (string)($o['remarks'] ?? ''), 'updated_at' => $o['updated_at'] ?? null],
        'sap_code' => $sap, 'outlet' => $outlet, 'sap_error' => $sapErr,
        'lines' => $lines,
        'totals' => ['ea' => AppJs::fmtN($T['ea']) . ' EA', 'foc' => AppJs::fmtN($T['foc']), 'vol' => AppJs::fmtN($T['vol']) . ' L', 'amount' => AppJs::money2($T['amt']), 'gst' => $rateMode ? AppJs::money2($T['gst']) : null],
        'free_items' => array_values(array_filter(array_keys($products), fn($n) => !in_array($n, $used, true))),
        'errors' => (object)$err, 'can_save' => !$err,
        'banner' => $rateMode
            ? 'This order was placed by HPCL and is waiting for your confirmation. You can correct the quantity, the rate (₹ per EA, before GST) or the final rate (incl. GST), and the GST % of each item - the GST amount and the total incl. GST follow — the change is recorded in the order history. Then go back and approve it' . (ordPerms($pdo)['auto_invoice'] ? ' to generate the Sales Order and the Tax Invoice' : ' to generate the Sales Order (you or a Rohan Energy officer then upload the Tax Invoice)') . '.'
            : 'This order is waiting for approval. You can change it until it is approved or rejected — the change is recorded in the status history. You can also change the FOC (free of cost EA) of each item; it applies to this order only.',
    ]]);
}

/* ── Tax Invoice corrections (openInvoiceEdit / saveInvoiceEdit) ── */
const APP_IE_GROUPS = [
    ['e-Invoice', [['irn', 'IRN', 'text'], ['ack_no', 'Ack No.', 'text'], ['ack_date', 'Ack Date', 'date']]],
    ['Invoice details', [['inv_date', 'Invoice date', 'date'], ['challan_no', 'Challan No', 'text'], ['terms_payment', 'Mode/Terms of Payment', 'text'], ['other_ref', 'Other Reference', 'text'],
        ['order_no', 'Order No.', 'text'], ['order_date', 'Order date', 'date'], ['despatch_doc_no', 'Despatch Doc No', 'text'], ['despatch_doc_date', 'Despatch doc date', 'date'],
        ['despatch_through', 'Despatch Through', 'text'], ['destination', 'Destination', 'text'], ['bl_no', 'Bill of Lading/LR-RR No.', 'text'], ['vehicle_no', 'Motor Vehicle No.', 'text'], ['terms_delivery', 'Terms of Delivery', 'area']]],
    ['Consignee (ship to)', [['consignee_name', 'Name', 'text'], ['consignee_gstin', 'GSTIN', 'gstin'], ['consignee_state', 'State', 'text'], ['consignee_addr', 'Address', 'area']]],
    ['Buyer (bill to)', [['buyer_name', 'Name', 'text'], ['buyer_gstin', 'GSTIN', 'gstin'], ['buyer_state', 'State', 'text'], ['buyer_addr', 'Address', 'area']]],
];
/** The order as the web's Edit Tax Invoice form gets it (action=get), JSON types; fails with the form's messages when there is nothing to edit. */
function appInvoiceOrder(PDO $pdo, array $me, int $id): array {
    $o = $id ? ordLoad($pdo, $me, $id) : null;
    if (!$o) ordFail(404, 'Order not found.');
    if ($o['status'] === 'approved' && $o['created_by'] !== ORD_HIST_USER) { ordHealStages($pdo, $id); ordFinalizeSO($pdo, $id); $o = ordLoad($pdo, $me, $id); }
    if (empty($o['can']['edit_invoice'])) {
        if (!$o['tax_inv'] || $o['status'] !== 'approved' || $o['invoice_mode'] === 'manual') ordFail(409, 'This order has no generated Tax Invoice to edit.');
        if ($o['delivery_stage'] === 'delivered') ordFail(409, 'This order is completed (delivery confirmed), so its Tax Invoice can no longer be edited.');
        ordFail(403, 'Only the Super Admin or a Rohan Energy officer can edit the Tax Invoice.');
    }
    return appJsonTypes($o);
}
/** GET: the form, every field with the value it shows (the correction, else the generated value) */
function appInvoiceForm(PDO $pdo, array $me): void {
    require_once __DIR__ . '/app-docs.php';
    $o = appInvoiceOrder($pdo, $me, (int)($_GET['id'] ?? 0));
    $D = AppDocs::invDefaultsOf($o);
    $E = is_array($o['invoice_edits'] ?? null) ? $o['invoice_edits'] : [];
    $val = fn(string $k) => array_key_exists($k, $E) ? $E[$k] : $D[$k];
    $groups = [];
    foreach (APP_IE_GROUPS as [$title, $fs]) {
        $fields = [];
        foreach ($fs as [$k, $label, $type]) { $v = $val($k); $fields[] = ['key' => $k, 'label' => $label, 'type' => $type, 'value' => $v === null ? '' : AppJs::str($v)]; }
        $groups[] = ['title' => $title, 'fields' => $fields];
    }
    $prices = appJsonTypes(ordPrices($pdo));
    $items = [];
    foreach ($o['items'] as $i) {
        $base = appLineRate($i, $prices) ?? ['rate' => '', 'gst' => 18];
        $ed = (array)(($E['items'] ?? [])[$i['item']] ?? []);
        $items[] = ['item' => $i['item'], 'label' => $i['item'] . ' — ' . AppJs::fmtN($i['ea']) . ' EA',
                    'rate' => AppJs::str(($ed['rate'] ?? null) !== null ? $ed['rate'] : $base['rate']), 'gst' => AppJs::str(($ed['gst'] ?? null) !== null ? $ed['gst'] : $base['gst'])];
    }
    ordOut(['form' => [
        'id' => $o['id'], 'title' => 'Edit Tax Invoice ' . AppJs::or($o['invoice_no'] ?? null, $o['ref']),
        'note' => 'Change what is printed on the invoice. The invoice number, the quantities and the order itself do not change, and the Sales Order is not affected. Leave a field as it is to keep the generated value.'
                  . (AppJs::truthy($o['direct'] ?? false) ? ' For HP DEF orders the Buyer is the same as the Consignee — change both if needed.' : ''),
        'groups' => $groups, 'items' => $items, 'edited' => AppJs::truthy($o['invoice_edits'] ?? null),
    ]]);
}
/** saveInvoiceEdit: from every field as the form shows it, the corrections the web sends (fields that differ from the generated value; rates / GST % that differ from the order's) */
function appInvoiceEdits(PDO $pdo, array $me, array $body): array {
    require_once __DIR__ . '/app-docs.php';
    $o = appInvoiceOrder($pdo, $me, (int)($body['id'] ?? 0));
    $D = AppDocs::invDefaultsOf($o);
    $form = is_array($body['form'] ?? null) ? $body['form'] : [];
    $fields = is_array($form['fields'] ?? null) ? $form['fields'] : [];
    $edits = [];
    foreach (APP_IE_GROUPS as [, $fs]) foreach ($fs as [$k]) {
        if (!array_key_exists($k, $fields) || !is_scalar($fields[$k])) continue;
        $v = AppJs::trim((string)$fields[$k]);
        if (substr($k, -5) === 'gstin') $v = AppJs::upper($v);
        if ($v !== AppJs::trim(AppJs::str(AppJs::or($D[$k] ?? null, '')))) $edits[$k] = $v;
    }
    $its = [];
    $want = is_array($form['items'] ?? null) ? $form['items'] : [];
    $prices = appJsonTypes(ordPrices($pdo));
    foreach ($o['items'] as $i) {
        $w = $want[$i['item']] ?? null;
        if (!is_array($w)) continue;
        $base = appLineRate($i, $prices) ?? [];
        foreach (['rate', 'gst'] as $f) {
            if (!array_key_exists($f, $w) || !is_scalar($w[$f])) continue;
            $v = AppJs::trim((string)$w[$f]);
            $b = array_key_exists($f, $base) ? appNum($base[$f]) : NAN;
            $n = AppJs::number($v);
            if ($v === '' || is_nan($n) || is_nan($b) || $n !== $b) $its[$i['item']][$f] = $v;   // an empty rate / GST is sent too, so the server can say it is required
        }
    }
    if ($its) $edits['items'] = $its;
    return $edits;
}

/* ── FOC page (focSkuCard / focCalc / focCells / focSave / focTemplate) ── */
function appNum0($v): ?float { if ($v === '' || $v === null) return null; $n = appNum($v); return is_finite($n) ? $n : null; }
function appWholeN($v): ?float { $n = appNum0($v); return $n !== null && AppJs::isInt($n) ? $n : null; }
function appFocCells(?float $p, ?float $f, ?float $d, int $lpe): array {
    if ($p === null || $p < 1 || $f === null || $f < 0) return ['—', '—', '—', '—', '—'];
    $units = $p + $f;
    $out = [AppJs::toFixed($f / $p * 100, 2) . '%', '—', '—', '—', AppJs::fmtN($units)];
    if ($d !== null) { $after = $d * $p / $units; $out[1] = AppJs::fmtN(AppJs::round($after)); $out[2] = AppJs::toFixed($after / $lpe, 2); $out[3] = AppJs::fmtN(AppJs::round($p * $d)); }
    return $out;
}
function appFocProduct(PDO $pdo, $pid): array {
    $prods = ordProducts($pdo);
    if (!is_numeric($pid) || !isset($prods[(int)$pid])) ordFail(404, 'This SKU no longer exists.');
    return $prods[(int)$pid];
}
/** The card of one SKU from its texts {mrp_type, mrp, gst, dlp, rows: [{p, f}]}: every figure as the web shows it, and what Save would refuse / send */
function appFocCard(array $p, array $body): array {
    $s = fn($k) => is_scalar($body[$k] ?? null) ? (string)$body[$k] : '';
    $lpe = (int)($p['litres'] ?: (ORD_L_PER_EA ?: 20));
    $dv = appNum0($s('dlp')); $dlp = $dv !== null && $dv > 0 ? $dv : null;
    $mrp = $s('mrp') !== '' && appNum0($s('mrp')) !== null ? AppJs::money2(appNum0($s('mrp'))) : '—';
    $rows = []; $all = is_array($body['rows'] ?? null) ? array_values($body['rows']) : [];
    foreach (array_slice($all, 0, 500) as $r) {
        $pt = is_array($r) && is_scalar($r['p'] ?? null) ? (string)$r['p'] : ''; $ft = is_array($r) && is_scalar($r['f'] ?? null) ? (string)$r['f'] : '';
        $rows[] = ['p' => $pt, 'f' => $ft, 'cells' => appFocCells(appWholeN($pt), appWholeN($ft), $dlp, $lpe)];
    }
    // focSave: empty rows are dropped, then every cell is checked
    $keep = array_values(array_filter($rows, fn($r) => $r['p'] !== '' || $r['f'] !== ''));
    $bad = [];
    foreach ($keep as $i => $r) {
        if (appWholeN($r['p']) === null || appWholeN($r['p']) < 1) $bad['p' . $i] = 'Whole number, 1 or more.';
        if (appWholeN($r['f']) === null || appWholeN($r['f']) < 0) $bad['f' . $i] = 'Whole number, 0 or more.';
    }
    $seen = [];
    foreach ($keep as $i => $r) { $n = appWholeN($r['p']); if ($n !== null) { $key = AppJs::numStr($n); if (isset($seen[$key])) $bad['p' . $i] = 'This Purchase Qty is already in the list.'; $seen[$key] = $i; } }
    return [
        'pid' => $p['pid'], 'name' => $p['name'], 'brand' => $p['brand_name'], 'litres' => $lpe,
        'draft' => ['mrp_type' => $s('mrp_type') === 'Non-MRP' ? 'Non-MRP' : 'MRP', 'mrp' => $s('mrp'), 'gst' => $s('gst'), 'dlp' => $s('dlp')],
        'mrp' => $mrp, 'dlp' => $dlp !== null ? AppJs::money2($dlp) : '—', 'gst' => $s('gst') !== '' ? $s('gst') . '%' : '—',
        'rows' => $rows,
        'save_rows' => array_map(fn($r) => ['p' => $r['p'], 'f' => $r['f']], $keep), 'errors' => (object)$bad,
        'error' => $bad ? 'Please fix the highlighted cells (hover a cell for the reason).' : null,
        'save' => $bad ? null : ['pid' => $p['pid'], 'gst' => $s('gst'), 'dlp' => $s('dlp'), 'mrp' => $s('mrp'), 'mrp_type' => $s('mrp_type') === 'Non-MRP' ? 'Non-MRP' : 'MRP',
                                 'rows' => array_map(fn($r) => ['purchase' => AppJs::json(AppJs::number($r['p'])), 'free' => AppJs::json(AppJs::number($r['f']))], $keep)],
    ];
}
/** POST {pid, mrp_type, mrp, gst, dlp, rows: [{p, f}]} (the texts of the card as it is being edited) */
function appFocView(PDO $pdo, array $me, array $body): void {
    if (!ordMayEditFoc($pdo, $me)) ordFail(403, 'You do not have permission to change the FOC list.');
    ordOut(['foc' => appFocCard(appFocProduct($pdo, $body['pid'] ?? null), $body)]);
}
/** GET: the FOC page: one card per SKU that has a FOC list (the 1X5L has none), with the saved values (focDraftsFromMeta) */
function appFocPage(PDO $pdo, array $me): void {
    // everybody who has the FOC page may view it (UPDATE 33+): `edit` says whether this user may also change it (Rohan Super Admin / Admin always, Rohan Zone / Regional Officers by Permissions)
    $info = appJsonTypes(ordFocInfo($pdo));
    $prices = appJsonTypes(ordPrices($pdo));
    $rules = appJsonTypes(ordFocRules($pdo));
    $cards = [];
    foreach (ordProducts($pdo) as $p) {
        if ($p['foc'] === false) continue;
        $i = $info[$p['pid']] ?? [];
        $pr = []; foreach ($prices as $x) if ($x['pid'] === $p['pid']) { $pr = $x; break; }
        $draft = ['dlp' => ($i['dlp'] ?? null) !== null ? AppJs::str($i['dlp']) : '', 'gst' => ($pr['rate'] ?? null) > 0 && ($pr['gst'] ?? null) !== null ? AppJs::str($pr['gst']) : '18',
                  'mrp' => ($i['mrp'] ?? null) !== null ? AppJs::str($i['mrp']) : '', 'mrp_type' => AppJs::or($i['mrp_type'] ?? null, 'MRP'),
                  'rows' => array_values(array_map(fn($r) => ['p' => AppJs::str($r['min_qty']), 'f' => AppJs::str($r['foc_qty'])], array_filter($rules, fn($r) => $r['pid'] === $p['pid'])))];
        $cards[] = appFocCard($p, $draft);
    }
    ordOut(['cards' => $cards, 'edit' => ordMayEditFoc($pdo, $me)]);
}
/** POST {pid, dlp, rows}: the "New order formula sheet" filled with the SKU's list as it is on screen (focTemplate). Sends the .xlsx. */
function appFocTemplate(PDO $pdo, array $me, array $body): void {
    if (!ordMayEditFoc($pdo, $me)) ordFail(403, 'You do not have permission to change the FOC list.');
    require_once __DIR__ . '/app-report.php';
    $p = appFocProduct($pdo, $body['pid'] ?? null);
    $lpe = (int)($p['litres'] ?: (ORD_L_PER_EA ?: 20));
    $dv = appNum0(is_scalar($body['dlp'] ?? null) ? (string)$body['dlp'] : ''); $dlp = $dv !== null && $dv > 0 ? $dv : null;
    $aoa = [['Sr. No.', '', 'Quantity', 'FOC', 'Total Quantity', 'Quantity in Litre', 'Rate (per EA)', 'Amount'], [1, '', 2, 3, 4, 5, 6, 7], [], ['', '', '', 'As per Price List', '2+3', 'Column 4*SKU', 'As per Price List', '4*6'], [], []];
    $i = 0;
    foreach ((is_array($body['rows'] ?? null) ? array_values($body['rows']) : []) as $r) {
        $pt = is_array($r) && is_scalar($r['p'] ?? null) ? (string)$r['p'] : ''; $ft = is_array($r) && is_scalar($r['f'] ?? null) ? (string)$r['f'] : '';
        if (appWholeN($pt) === null || appWholeN($ft) === null) continue;
        $row = 7 + $i; $q = AppJs::number($pt); $f = AppJs::number($ft);
        $aoa[] = [$i + 1, $p['name'], $q, $f, ['f' => "C$row+D$row", 'v' => $q + $f], ['f' => "E$row*$lpe", 'v' => ($q + $f) * $lpe],
                  $dlp !== null ? ['f' => AppJs::numStr($dlp) . "*C$row/E$row", 'v' => $dlp * $q / ($q + $f)] : '', $dlp !== null ? ['f' => "E$row*G$row", 'v' => $dlp * $q] : ''];
        $i++;
    }
    $bytes = AppRoReport::book(['FOC' => [$aoa, [8, 26, 10, 18, 14, 16, 16, 12]]]);
    $name = 'FOC list - ' . AppJs::trim(preg_replace('/[^A-Za-z0-9 _-]+/', ' ', $p['name'])) . '.xlsx';
    header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    header('Content-Disposition: attachment; filename="' . str_replace('"', '', $name) . '"');
    header('Content-Length: ' . strlen($bytes));
    header('Cache-Control: private, no-store');
    echo $bytes;
    exit;
}
/** GET: the SAP Numbers page's "Sheet format" workbook (orders.js sapTemplate): the columns the upload expects, one example row and the notes. Editors only (as the web's button). */
function appSapTemplate(PDO $pdo, array $me): void {
    if (empty(ordSapAccess($me)['edit'])) ordFail(403, 'You cannot change the SAP list.');
    require_once __DIR__ . '/app-report.php';
    $head = ['SAP_CODE', 'NAME', 'REGIONAL_OFFICE_NAME', 'SALES_AREA_NAME', 'STATE_NAME', 'DISTRICT_NM', 'ADD_LN_1', 'ADD_LN_2', 'ADD_LN_3', 'ADD_LN_4', 'ADD_LN_5', 'TELE_NUM', 'PINCODE', 'GST_NUMBER', 'PAN_NUM'];
    $ex = ['41044372', 'Example Fuels (replace this row)', 'INDORE RET RO', 'INDORE-1 RETAIL SA', 'Madhya Pradesh', 'Indore', 'Plot 12, Example Road', 'Near Example Chowk', '', '', '', '9876543210', '452001', '23ABCDE1234F1Z5', 'ABCDE1234F'];
    $notes = [['How to fill the sheet'], [''], ['One row per outlet. Keep the column headings in row 1 exactly as they are.'],
              ["SAP_CODE, NAME and REGIONAL_OFFICE_NAME are required. The region must be spelled as in the client's zone list (for example INDORE RET RO)."],
              ['SAP_CODE: 6 to 12 digits. PINCODE: 6 digits. GST_NUMBER: 15 characters. PAN_NUM: 10 characters. TELE_NUM: digits.'],
              ['ADD_LN_1 to ADD_LN_5 are joined into the address. Leave unused columns empty. "NA" or "-" counts as empty.'],
              ['Delete the example row before uploading. The upload shows what is new / changed before anything is saved.']];
    $bytes = AppRoReport::book(['SAP numbers' => [[$head, $ex], [12, 32, 24, 24, 18, 16, 26, 26, 16, 16, 16, 14, 10, 18, 12]], 'How to fill' => [$notes, [120]]]);
    header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    header('Content-Disposition: attachment; filename="SAP numbers - sheet format.xlsx"');
    header('Content-Length: ' . strlen($bytes));
    header('Cache-Control: private, no-store');
    echo $bytes;
    exit;
}
/** POST multipart file: the rows of an FOC list upload (focReadSheet), or 422 with the web's message */
function appFocRead(array $me): void {
    if (!ordMayEditFoc(ordDB(), $me)) ordFail(403, 'You do not have permission to change the FOC list.');
    $f = $_FILES['file'] ?? null;
    if (!$f || !is_array($f) || ($f['error'] ?? 1) !== UPLOAD_ERR_OK || !is_uploaded_file($f['tmp_name'])) ordFail(422, 'Choose the Excel file to upload.');
    require_once __DIR__ . '/app-sheet.php';
    try { $rows = AppSheet::focRows((string)file_get_contents($f['tmp_name']), (string)$f['name']); }
    catch (AppSheetError $e) { ordFail(422, $e->getMessage()); }
    ordOut(['rows' => $rows, 'message' => count($rows) . ' rows loaded from ' . $f['name'] . ' - check them, then press Save']);
}

/* ── Set prices (openPrices, the Inventory page's ratesCard, savePrices) ── */
function appMaySetPrices(PDO $pdo, array $me): bool {
    if ($me['kind'] === 'hpcl') return (bool)ordPerms($pdo)['hpcl_edit_rates'];
    return $me['kind'] === 'rohan' || ordAdminPlaces($me);
}
/** GET: every product with the DLP and GST % its boxes show, and who changed them last */
function appPricesForm(PDO $pdo, array $me): void {
    if (!appMaySetPrices($pdo, $me)) ordFail(403, $me['kind'] === 'hpcl' ? 'The Super Admin has not allowed HPCL officers to change the product rates.' : 'Only Rohan Energy officers can set the prices.');
    $prices = appJsonTypes(ordPrices($pdo));
    $products = appProducts($pdo);
    $rows = []; $last = null;
    foreach ($prices as $p) {
        $c = (int)(($products[$p['item']]['per_carton'] ?? 0) ?: 1);
        $rows[] = ['pid' => $p['pid'], 'item' => $p['item'], 'dlp' => $p['rate'] === null ? '' : AppJs::numStr(appDlpOf($p['rate'], $p['gst_set'] ? $p['gst'] : 18)),
                   'gst' => $p['gst_set'] ? AppJs::str($p['gst']) : '', 'per_can' => $c > 1 ? 'per can · 1 carton = ' . $c . ' cans' : null];
        if ($last === null && AppJs::truthy($p['by'])) $last = ['by' => $p['by'], 'at' => $p['at']];
    }
    ordOut(['prices' => $rows, 'last' => $last, 'hpcl_may_edit' => (bool)ordPerms($pdo)['hpcl_edit_rates']]);
}
/** savePrices: the DLP typed (incl. GST) is stored as the rate before GST (DLP / (1 + GST %), 2 decimals); anything else goes as typed for the server to refuse */
function appPriceRate($dlp, $gst): string {
    $dlp = AppJs::trim(is_scalar($dlp) ? (string)$dlp : ''); $gst = AppJs::trim(is_scalar($gst) ? (string)$gst : '');
    $d = AppJs::parseFloat($dlp); $g = AppJs::parseFloat($gst);
    return ($dlp !== '' && $d > 0 && $gst !== '' && $g >= 0 && $g <= 100) ? appRate4($d, $g) : $dlp;
}

/** GET ea / ctn (as typed): the Inventory page's hints under the minimum boxes and saveMinOrder's own check */
function appMinHint(array $me): void {
    if ($me['kind'] !== 'admin' || !empty($me['hsuper'])) ordFail(403, 'Only the super admin can change the minimum order quantity.');
    $lpe = ORD_L_PER_EA ?: 20;
    $out = [];
    foreach (['ea', 'ctn'] as $k) {
        $raw = AppJs::trim((string)($_GET[$k] ?? ''));
        $n = AppJs::parseInt($raw);
        $hint = $k === 'ea' ? ($n > 0 ? AppJs::fmtN($n * $lpe) . ' litres' : 'No minimum set')
                            : ($n > 0 ? AppJs::fmtN($n) . ' cartons = ' . AppJs::fmtN($n * 4) . ' cans = ' . AppJs::fmtN($n * 20) . ' litres' : 'No minimum set');
        $bad = $raw !== '' && !(preg_match('/^[0-9]+$/', $raw) && AppJs::number($raw) <= ORD_MAX_EA);
        $out[$k] = ['hint' => $hint, 'error' => $bad ? 'Enter a whole number between 0 and ' . AppJs::fmtN(ORD_MAX_EA) . '.' : null, 'value' => $bad ? null : ($raw === '' ? 0 : AppJs::json(AppJs::number($raw)))];
    }
    ordOut($out);
}

/* ── Bulk order upload ── */
/** A file sent with action=bulk: its rows as the web reads them (bulkRead) go into the body; a refused file ends here with the web's message. Returns whether a file was read. */
function appBulkFile(array &$body): bool {
    $f = $_FILES['file'] ?? null;
    if (!$f) return false;
    if (!is_array($f) || ($f['error'] ?? 1) !== UPLOAD_ERR_OK || !is_uploaded_file($f['tmp_name'])) ordFail(422, 'Choose the bulk order Excel file to upload.');
    require_once __DIR__ . '/app-sheet.php';
    try { $body['rows'] = AppSheet::bulkRows((string)file_get_contents($f['tmp_name']), (string)$f['name'], ORD_BULK_MAX); }
    catch (AppSheetError $e) { ordFail(422, $e->getMessage()); }
    return true;
}
/**
 * client_ref on a bulk create (mode draft / submit): the first request's answer is kept, and the same client_ref sent again (a double tap, or a retry after the
 * connection dropped) gets that answer back instead of creating the orders a second time. The web does not send it: nothing changes for it.
 */
function appBulkRef(PDO $pdo, array $me, array $body): void {
    $ref = is_scalar($body['client_ref'] ?? null) ? (string)$body['client_ref'] : '';
    if ($ref === '' || ($body['mode'] ?? 'preview') === 'preview') return;
    if (!preg_match('/^[A-Za-z0-9_-]{8,64}$/', $ref)) ordFail(400, 'client_ref is not valid.');
    $pdo->exec("CREATE TABLE IF NOT EXISTS `portal_bulk_refs` (`username` VARCHAR(100) NOT NULL, `ref` VARCHAR(64) NOT NULL, `result` MEDIUMTEXT NULL,
                `created_at` DATETIME NOT NULL, PRIMARY KEY (`username`, `ref`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    $user = (string)$me['username'];
    $ins = $pdo->prepare("INSERT IGNORE INTO `portal_bulk_refs` (username, ref, result, created_at) VALUES (?, ?, NULL, NOW())");
    $ins->execute([$user, $ref]);
    if ($ins->rowCount() === 0) {   // seen before
        $st = $pdo->prepare("SELECT result FROM `portal_bulk_refs` WHERE username = ? AND ref = ?");
        $st->execute([$user, $ref]);
        $res = $st->fetchColumn();
        if (!is_string($res) || $res === '') ordFail(409, 'This upload is still being created. Wait a moment, then look in your orders before uploading it again.');
        $j = json_decode($res, true);
        if (!is_array($j)) ordFail(409, 'This upload was already created. Look in your orders.');
        $j['replayed'] = true;
        ordOut(array_diff_key($j, ['ok' => 1]));
    }
    // keep the answer (or free the client_ref when the upload was refused, so it can be sent again)
    ob_start();
    register_shutdown_function(function () use ($pdo, $user, $ref) {
        $out = ob_get_contents();
        try {
            if (http_response_code() === 200 && is_string($out) && $out !== '') $pdo->prepare("UPDATE `portal_bulk_refs` SET result = ? WHERE username = ? AND ref = ?")->execute([$out, $user, $ref]);
            else $pdo->prepare("DELETE FROM `portal_bulk_refs` WHERE username = ? AND ref = ? AND result IS NULL")->execute([$user, $ref]);
        } catch (Throwable $e) { error_log('orders.php bulk client_ref: ' . $e->getMessage()); }
    });
}
/** The bulk answer as the web's preview / result shows it (renderBulkPreview / renderBulkDone / bulkItems / bulkNotes): display texts added for the app. */
function appBulkView(PDO $pdo, array $res, ?array $rows): array {
    $prods = appProducts($pdo);
    $ea = 0; $vol = 0;
    foreach ($res['orders'] as &$o) {
        $ea += (int)$o['total_ea']; $vol += (int)$o['total_vol'];
        $o['items_text'] = array_map(function ($i) use ($prods) {
            $per = (int)(($prods[$i['item']]['per_carton'] ?? 0) ?: 1);
            return $i['item'] . ' × ' . AppJs::fmtN($i['ea']) . ($per > 1 ? ' (' . AppJs::fmtN($i['ea'] / $per) . ' cartons)' : '');
        }, $o['items']);
        $n = [];
        if (AppJs::truthy($o['foc'] ?? 0)) $n[] = ['text' => 'Includes ' . AppJs::fmtN($o['foc']) . ' FOC', 'warn' => false];
        foreach ($o['foc_differs'] ?? [] as $d) $n[] = ['text' => 'Sheet FOC ' . AppJs::str($d['sheet']) . ' for ' . $d['item'] . ' is not used: the FOC list gives ' . AppJs::fmtN($d['foc']), 'warn' => true];
        if (!empty($o['below_min'])) $n[] = ['text' => $o['min_msg'] . ' It stays a draft.', 'warn' => true];
        if (!empty($o['name_differs'])) $n[] = ['text' => 'Sheet name “' . $o['sheet_name'] . '” differs from the outlet — check the SAP code', 'warn' => true];
        if (!empty($o['existing_ref'])) $n[] = ['text' => 'You already have ' . $o['existing_ref'] . ' for this outlet and date', 'warn' => true];
        $o['notes_text'] = $n;
        $o['qty_text'] = AppJs::fmtN($o['total_ea']); $o['vol_text'] = AppJs::fmtN($o['total_vol']);
    }
    unset($o);
    $res['sum'] = ['orders' => count($res['orders']), 'ea' => AppJs::fmtN($ea), 'vol' => AppJs::fmtN($vol), 'small' => count(array_filter($res['orders'], fn($o) => !empty($o['below_min'])))];
    if ($rows !== null) $res['rows'] = $rows;
    return $res;
}
