<?php
/**
 * order-xlsx.php — the "Bulk order" Excel format, built for the signed-in user (used by orders.php?action=bulk_template).
 *
 *   DEF Order    the sheet that is filled in and uploaded. The user enters PO Date, SAP_CODE, Brand and ORDER Qty; the rest are formulas.
 *   How to fill  short instructions and when / for whom the file was made.
 *   Outlets      (hidden) the SAP codes this user may order for - and no others - with their details.
 *   Lists        (hidden) the products, prices, minimum quantity and FOC lists as they were when the file was downloaded.
 *
 * Nothing in the file is trusted on upload: ordBulk() reads the outlet from the SAP code and works out the FOC again.
 * Only PHP's zlib is needed: the zip / cell helpers of mis-xlsx.php are reused.
 */
require_once __DIR__ . '/mis-xlsx.php';

// The columns of "DEF Order": column => [heading, width, style]. A-S are the client's own headings (BULK_COLS in orders.js), in their order.
// Styles (see ordXlsxStyles): 2 input, 3 input date, 5 calculated, 6 calculated amount, 7 warning
const ORD_XLSX_PAST_DAYS = 365;   // how far back the PO Date dropdown goes for the one user who may choose an earlier date
const ORD_XLSX_COLS = [
    'A' => ['PO Date', 13, 3], 'B' => ['NAME', 34, 5], 'C' => ["Pack Size\n in Ltr", 10, 5], 'D' => ["ORDER Qty\n20 L: cans\n5 L: CARTONS\n(1 carton = 4 cans)", 21, 2], 'E' => ["FOC\n Qty", 8, 5],
    'F' => ["Total Vol. \nin Ltrs", 11, 5], 'G' => ['Rate/Unit Include GST', 13, 6], 'H' => ['Total Amount', 15, 6], 'I' => ['Brand', 34, 2], 'J' => ['SAP_CODE', 40, 2],
    'K' => ['ZONE_NAME', 22, 5], 'L' => ['REGIONAL_OFFICE_NAME', 26, 5], 'M' => ['SALES_AREA_NAME', 24, 5], 'N' => ['STATE_NAME', 16, 5], 'O' => ['DISTRICT_NM', 18, 5],
    'P' => ['RO TELE_NUM', 14, 5], 'Q' => ['HPCL_SALES OFFICER NAME', 24, 5], 'R' => ['CONTACT NUM.', 14, 5], 'S' => ['SALES AREA NAME', 18, 5],
    'T' => ['ADDRESS', 40, 5], 'U' => ['PHONE', 14, 5], 'V' => ['PINCODE', 10, 5], 'W' => ['GSTIN', 18, 5], 'X' => ['PAN', 13, 5],
    'Y' => ['INVOICE TO NAME', 34, 5], 'Z' => ['INVOICE TO ADDRESS', 40, 5], 'AA' => ['INVOICE TO STATE', 16, 5], 'AB' => ['INVOICE TO GSTIN', 18, 5], 'AC' => ['INVOICE TO PAN', 14, 5],
    'AD' => ['CHECK', 34, 7],
];
// hidden helper columns: AE = SAP code of the J cell, AF = its row in "Outlets", AG = number of the product of the I cell in "Lists",
// AH = cans per unit of ORDER Qty (1, or 4 for the 5 L cans, which are ordered in cartons)

function ordXlsxFormula(string $ref, int $style, string $formula): string { return '<c r="' . $ref . '" s="' . $style . '"><f>' . misX($formula) . '</f></c>'; }
function ordXlsxColNo(string $col): int { $n = 0; foreach (str_split($col) as $ch) $n = $n * 26 + ord($ch) - 64; return $n; }
function ordXlsxCol(string $col, int $width, bool $hidden = false): string {
    $n = ordXlsxColNo($col);
    return '<col min="' . $n . '" max="' . $n . '" width="' . $width . '" customWidth="1"' . ($hidden ? ' hidden="1"' : '') . '/>';
}
function ordXlsxSheet(array $rows, string $cols = '', string $views = '', string $after = ''): string {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="' . MIS_NS . '">' . ($views !== '' ? '<sheetViews>' . $views . '</sheetViews>' : '')
        . '<sheetFormatPr defaultRowHeight="15"/>' . ($cols !== '' ? '<cols>' . $cols . '</cols>' : '') . '<sheetData>' . implode('', $rows) . '</sheetData>' . $after . '</worksheet>';
}
/** A plain table [row => [column => value]] (numbers stay numbers, [formula, style] is a formula, everything else is text, null / '' = empty cell). */
function ordXlsxTable(array $table): array {
    ksort($table);
    $rows = [];
    foreach ($table as $r => $line) {
        ksort($line);
        $cells = [];
        foreach ($line as $c => $v) {
            if ($v === null || $v === '') continue;
            if (is_array($v)) { $cells[] = ordXlsxFormula(misColName($c + 1) . ($r + 1), $v[1], $v[0]); continue; }
            $cells[] = misCell(misColName($c + 1) . ($r + 1), null, $v, is_int($v) || is_float($v) ? 'n' : 'i');
        }
        $rows[] = misRow($r + 1, $cells);
    }
    return $rows;
}
function ordXlsxStyles(): string {
    $fill = fn(string $rgb) => '<fill><patternFill patternType="solid"><fgColor rgb="' . $rgb . '"/><bgColor indexed="64"/></patternFill></fill>';
    $xf = fn(int $num, int $font, int $fill, int $border, string $align = '') => '<xf numFmtId="' . $num . '" fontId="' . $font . '" fillId="' . $fill . '" borderId="' . $border . '" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"'
        . ($align !== '' ? ' applyAlignment="1"><alignment ' . $align . '/></xf>' : '/>');
    $side = fn(string $n) => '<' . $n . ' style="thin"><color rgb="FFBFC5D2"/></' . $n . '>';
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="' . MIS_NS . '">'
        . '<numFmts count="1"><numFmt numFmtId="164" formatCode="dd\-mm\-yyyy"/></numFmts>'
        . '<fonts count="3"><font><sz val="11"/><name val="Calibri"/><family val="2"/></font><font><b/><sz val="11"/><name val="Calibri"/><family val="2"/></font><font><sz val="11"/><color rgb="FFB91C1C"/><name val="Calibri"/><family val="2"/></font></fonts>'
        . '<fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>' . $fill('FFD9E1F2') . $fill('FFFFF7D6') . $fill('FFF2F2F2') . '</fills>'
        . '<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border><border>' . $side('left') . $side('right') . $side('top') . $side('bottom') . '<diagonal/></border></borders>'
        . '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        . '<cellXfs count="8">' . $xf(0, 0, 0, 0) . $xf(0, 1, 2, 1, 'wrapText="1" vertical="center"') . $xf(0, 0, 3, 1) . $xf(164, 0, 3, 1) . $xf(0, 1, 0, 0) . $xf(0, 0, 4, 1) . $xf(4, 0, 4, 1) . $xf(0, 2, 4, 1) . '</cellXfs>'
        . '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
        . '<dxfs count="1"><dxf><numFmt numFmtId="165" formatCode="0&quot; ctn&quot;"/></dxf></dxfs></styleSheet>';   // a quantity in cartons shows as "5 ctn"
}

/**
 * The workbook as a string.
 * $outlets  rows of the outlet table (ORD_SAP_COLS), already narrowed to what the user may order for
 * $products [['name','aliases'=>[..],'litres','per' => cans per carton,'price' => DLP incl. GST or null,'min' => EA,'direct' => bool,'foc' => [[min_qty, foc_qty], ..] lowest first]]
 * $nRows    prepared order rows
 * $pastDates may the user choose an earlier PO Date than today (the Rohan Energy super admin only, as on New Order)?
 */
function ordBulkWorkbook(array $outlets, array $products, int $nRows, string $madeFor, string $madeAt, bool $pastDates = false): string {
    // ── Outlets (hidden): A code, B label of the dropdown, C.. details ──
    $ot = [['SAP code', 'Pick', 'Name', 'Zone', 'Region', 'Sales area', 'State', 'District', 'Address', 'Phone', 'Pincode', 'GSTIN', 'PAN', 'Invoice name', 'Invoice address', 'Invoice state', 'Invoice GSTIN', 'Invoice PAN']];
    foreach ($outlets as $o) {
        $s = fn(string $k) => trim((string)($o[$k] ?? ''));
        // "Invoice to" as on the Tax Invoice: name / address / state fall back to the outlet's own
        $ot[] = [$s('sap_code'), $s('sap_code') . ' | ' . $s('outlet_name'), $s('outlet_name'), $s('sheet_zone') ?: $s('zone'), $s('ro'), $s('sales_area'), $s('state'), $s('district'),
                 $s('address'), $s('phone'), $s('pincode'), $s('gstin'), $s('pan'), $s('inv_name') ?: $s('outlet_name'), $s('inv_address') ?: $s('address'), $s('inv_state') ?: $s('state'), $s('inv_gstin'), $s('inv_pan')];
    }
    $oLast = max(2, count($ot));

    // ── Lists (hidden): A:B every accepted spelling of a product, D:I the products, K.. one FOC list (Qty, FOC) per product ──
    $lt = [0 => [0 => 'Brand as typed', 1 => 'Product no.', 3 => 'Product no.', 4 => 'Product', 5 => 'Litres', 6 => 'Rate incl. GST', 7 => 'Minimum EA', 8 => 'Invoice to = outlet', 9 => 'Cans per carton']];
    $a = 1; $focRange = [];
    foreach (array_values($products) as $k => $p) {
        $no = $k + 1;
        foreach ($p['aliases'] as $alias) { $lt[$a][0] = (string)$alias; $lt[$a][1] = $no; $a++; }
        $lt[$no][3] = $no; $lt[$no][4] = (string)$p['name']; $lt[$no][5] = (int)$p['litres']; $lt[$no][6] = $p['price']; $lt[$no][7] = (int)$p['min']; $lt[$no][8] = $p['direct'] ? 1 : 0; $lt[$no][9] = (int)$p['per'];
        $c = 10 + $k * 2;
        $chart = array_merge([[0, 0]], $p['foc']);   // the 0 row: a quantity below the first step gets no FOC
        $lt[0][$c] = 'Qty ' . $no; $lt[0][$c + 1] = 'FOC ' . $no;
        foreach ($chart as $i => [$q, $f]) { $lt[$i + 1][$c] = (int)$q; $lt[$i + 1][$c + 1] = (int)$f; }
        $focRange[] = 'Lists!$' . misColName($c + 1) . '$2:$' . misColName($c + 2) . '$' . (count($chart) + 1);
    }
    $aLast = max(2, $a); $pLast = max(2, count($products) + 1);
    // Lists column AE: the dates the PO Date dropdown offers, newest first. Formulas, so "today" is the day the file is used, not the day it was downloaded.
    $nDates = $pastDates ? ORD_XLSX_PAST_DAYS + 1 : 1;
    $lt[0][30] = 'PO dates';
    for ($i = 0; $i < $nDates; $i++) $lt[$i + 1][30] = [$i ? 'TODAY()-' . $i : 'TODAY()', 3];

    // ── DEF Order ──
    $head = []; $cols = '';
    foreach (ORD_XLSX_COLS as $col => [$title, $width]) { $head[] = misCell($col . '1', 1, $title, 'i'); $cols .= ordXlsxCol($col, $width); }
    foreach (['AE', 'AF', 'AG', 'AH'] as $col) $cols .= ordXlsxCol($col, 8, true);
    $rows = [misRow(1, $head, 'ht="64" customHeight="1"')];
    $out = fn(string $col, int $r) => 'IF($AF' . $r . '="","",INDEX(Outlets!$' . $col . '$2:$' . $col . '$' . $oLast . ',$AF' . $r . ')&"")';
    $prd = fn(string $col, int $r) => 'INDEX(Lists!$' . $col . '$2:$' . $col . '$' . $pLast . ',$AG' . $r . ')';
    for ($r = 2; $r <= $nRows + 1; $r++) {
        $noQty = 'OR($AG' . $r . '="",NOT(ISNUMBER(D' . $r . ')))';
        $foc = $focRange ? 'CHOOSE($AG' . $r . ',' . implode(',', array_map(fn($rg) => 'VLOOKUP(D' . $r . ',' . $rg . ',2,TRUE)', $focRange)) . ')' : '0';
        // "Invoice to": the outlet itself for a product sold straight to it, else the outlet's invoice details
        $inv = fn(string $own, string $other) => 'IF(OR($AF' . $r . '="",$AG' . $r . '=""),"",IF(' . $prd('I', $r) . '=1,' . $out($own, $r) . ',' . $out($other, $r) . '))';
        $f = [
            'B' => $out('C', $r),
            'C' => 'IF($AG' . $r . '="","",' . $prd('F', $r) . ')',
            'E' => 'IF(' . $noQty . ',"",' . $foc . ')',
            'F' => 'IF(' . $noQty . ',"",(D' . $r . '*AH' . $r . '+E' . $r . ')*C' . $r . ')',
            'G' => 'IF($AG' . $r . '="","",IF(' . $prd('G', $r) . '="","",' . $prd('G', $r) . '))',
            'H' => 'IF(OR(NOT(ISNUMBER(D' . $r . ')),NOT(ISNUMBER(G' . $r . '))),"",D' . $r . '*AH' . $r . '*G' . $r . ')',
            'K' => $out('D', $r), 'L' => $out('E', $r), 'M' => $out('F', $r), 'N' => $out('G', $r), 'O' => $out('H', $r),
            'T' => $out('I', $r), 'U' => $out('J', $r), 'V' => $out('K', $r), 'W' => $out('L', $r), 'X' => $out('M', $r),
            'Y' => $inv('C', 'N'), 'Z' => $inv('I', 'O'), 'AA' => $inv('G', 'P'), 'AB' => $inv('L', 'Q'), 'AC' => $inv('M', 'R'),
            'AD' => 'IF(AND(ISNUMBER(A' . $r . '),' . ($pastDates ? 'N(A' . $r . ')>TODAY()' : 'N(A' . $r . ')<>TODAY()') . '),"' . ($pastDates ? 'PO Date is in the future' : 'PO Date must be today') . '",'
                  . 'IF(AND($AE' . $r . '<>"",$AF' . $r . '=""),"SAP code not in your list",IF(AND(I' . $r . '<>"",$AG' . $r . '=""),"Brand not recognised",'
                  . 'IF($AG' . $r . '="","",IF(' . $prd('G', $r) . '="","Price not set",IF(AND(ISNUMBER(D' . $r . '),N(D' . $r . ')*N(AH' . $r . ')<' . $prd('H', $r) . '),"Below minimum of "&IF(AH' . $r . '>1,' . $prd('H', $r) . '/AH' . $r . '&" cartons",' . $prd('H', $r) . '&" EA"),""))))))',
            'AE' => 'TRIM(LEFT(J' . $r . '&"",FIND("|",J' . $r . '&"|")-1))',
            'AF' => 'IF($AE' . $r . '="","",IFERROR(MATCH($AE' . $r . ',Outlets!$A$2:$A$' . $oLast . ',0),""))',
            'AG' => 'IF(I' . $r . '="","",IFERROR(INDEX(Lists!$B$2:$B$' . $aLast . ',MATCH(TRIM(I' . $r . '),Lists!$A$2:$A$' . $aLast . ',0)),""))',
            'AH' => 'IF($AG' . $r . '="","",' . $prd('J', $r) . ')',
        ];
        $cells = [];
        foreach (array_merge(array_keys(ORD_XLSX_COLS), ['AE', 'AF', 'AG', 'AH']) as $col) {
            $style = ORD_XLSX_COLS[$col][2] ?? 5;
            $cells[] = isset($f[$col]) ? ordXlsxFormula($col . $r, $style, $f[$col]) : misCell($col . $r, $style, null, 'e');
        }
        $rows[] = misRow($r, $cells);
    }
    $last = $nRows + 1;
    $dv = fn(string $col, string $attrs, string $formulas) => '<dataValidation ' . $attrs . ' allowBlank="1" sqref="' . $col . '2:' . $col . $last . '">' . $formulas . '</dataValidation>';
    // (conditional formats come before the validations in a worksheet)
    $validations = '<conditionalFormatting sqref="D2:D' . $last . '"><cfRule type="expression" dxfId="0" priority="1"><formula>AND(ISNUMBER($AH2),N($AH2)&gt;1)</formula></cfRule></conditionalFormatting>'
        . '<dataValidations count="4">'
        . $dv('A', 'type="list" showErrorMessage="1" errorTitle="PO Date" error="' . ($pastDates ? 'Pick a date from the list (today or up to a year back).' : 'The PO Date must be today: pick it from the list.') . '"', '<formula1>Lists!$AE$2:$AE$' . ($nDates + 1) . '</formula1>')
        // no error box on SAP_CODE: a code may also be typed or pasted on its own; the CHECK column flags a code that is not in the list
        . $dv('J', 'type="list" showInputMessage="1" promptTitle="SAP code" prompt="Pick an outlet, or type its SAP code."', '<formula1>Outlets!$B$2:$B$' . $oLast . '</formula1>')
        . $dv('I', 'type="list" showErrorMessage="1" errorTitle="Brand" error="Pick a product from the list."', '<formula1>Lists!$E$2:$E$' . $pLast . '</formula1>')
        . $dv('D', 'type="whole" operator="between" showErrorMessage="1" errorTitle="ORDER Qty" error="Enter a whole number of at least 1." showInputMessage="1" promptTitle="ORDER Qty" prompt="20 L: number of cans. 5 L: number of CARTONS (4 cans each)."', '<formula1>1</formula1><formula2>' . ORD_MAX_EA . '</formula2>')
        . '</dataValidations>';
    $views = '<sheetView tabSelected="1" workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/><selection pane="bottomLeft" activeCell="A2" sqref="A2"/></sheetView>';

    $help = [
        'How to fill the bulk order sheet',
        'Fill the yellow cells on "DEF Order": PO Date, ORDER Qty, Brand and SAP_CODE. One row per outlet, date and product.',
        $pastDates ? 'PO Date: pick it from the dropdown: today, or an earlier date up to a year back.' : 'PO Date: pick it from the dropdown. It must be the day you upload the file, as on New Order.',
        'ORDER Qty: for the 20 L products the number of cans; for the 5 L products the number of CARTONS (shown as "ctn"). 1 carton = 4 cans, so 5 cartons = 20 cans.',
        'The grey cells fill themselves. FOC (20 L only) is added on top. Rate is per can; Total Amount is the rate x the cans ordered (FOC is free).',
        'SAP_CODE: pick an outlet from the list, or type / paste its code. Only outlets you may order for are listed.',
        'Look at the CHECK column, then use "Bulk order (Excel)" on the New Order page to upload the file.',
        'Outlets, prices and FOC are as they were when this file was downloaded. The portal checks the order again on upload: download a new file when they change.',
        'Made for ' . $madeFor . ' on ' . $madeAt . ' - ' . number_format(count($outlets)) . ' outlet(s). This file holds outlet details (GSTIN, PAN, phone): do not pass it on.',
    ];
    $helpRows = [];
    foreach ($help as $i => $t) $helpRows[] = misRow($i + 1, [misCell('A' . ($i + 1), $i === 0 ? 4 : 0, $t, 'i')]);

    $sheets = [   // name => [xml, hidden]
        'DEF Order'   => [ordXlsxSheet($rows, $cols, $views, $validations), false],
        'How to fill' => [ordXlsxSheet($helpRows, ordXlsxCol('A', 130)), false],
        'Outlets'     => [ordXlsxSheet(ordXlsxTable($ot)), true],
        'Lists'       => [ordXlsxSheet(ordXlsxTable($lt), ordXlsxCol('AE', 14)), true],
    ];
    $xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    $rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    $type = 'application/vnd.openxmlformats-officedocument.spreadsheetml.';
    $files = []; $list = ''; $rels = ''; $over = ''; $n = 0;
    foreach ($sheets as $name => [$sheet, $hidden]) {
        $n++;
        $files["xl/worksheets/sheet$n.xml"] = $sheet;
        $list .= '<sheet name="' . misX($name) . '" sheetId="' . $n . '"' . ($hidden ? ' state="hidden"' : '') . ' r:id="rId' . $n . '"/>';
        $rels .= '<Relationship Id="rId' . $n . '" Type="' . $rel . '/worksheet" Target="worksheets/sheet' . $n . '.xml"/>';
        $over .= '<Override PartName="/xl/worksheets/sheet' . $n . '.xml" ContentType="' . $type . 'worksheet+xml"/>';
    }
    $files['[Content_Types].xml'] = $xml . '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
        . '<Override PartName="/xl/workbook.xml" ContentType="' . $type . 'sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="' . $type . 'styles+xml"/>' . $over . '</Types>';
    $files['_rels/.rels'] = $xml . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="' . $rel . '/officeDocument" Target="xl/workbook.xml"/></Relationships>';
    $files['xl/workbook.xml'] = $xml . '<workbook xmlns="' . MIS_NS . '" xmlns:r="' . $rel . '"><bookViews><workbookView activeTab="0"/></bookViews><sheets>' . $list . '</sheets><calcPr calcId="191029" fullCalcOnLoad="1"/></workbook>';
    $files['xl/_rels/workbook.xml.rels'] = $xml . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' . $rels . '<Relationship Id="rId' . ($n + 1) . '" Type="' . $rel . '/styles" Target="styles.xml"/></Relationships>';
    $files['xl/styles.xml'] = ordXlsxStyles();
    return misZipWrite($files);
}
