#!/usr/bin/env python3
"""Test files for sheet_compare: hand-made .xlsx variants (every rule of SheetJS that matters for an upload), CSV variants, plus whatever real files
are given. Writes the files into <outDir> and prints their paths as JSON. Usage: make_corpus.py <outDir> [real files...]"""
import json, os, random, sys, zipfile

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
files = []

CT = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '{sheets}<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/></Types>')
SHEET_CT = '<Override PartName="/xl/worksheets/sheet{n}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
ROOT_RELS = ('<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
             '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>')


def xlsx(name, sheets, sst=None, order=None, wb_rels=None, ct=None, deflate=True, extra=None):
    """sheets: list of sheet XML bodies (inside <worksheet>); order: sheet numbers as listed in workbook.xml (default 1..n)."""
    n = len(sheets)
    order = order or list(range(1, n + 1))
    wb = ('<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
          + ''.join(f'<sheet name="S{i}" sheetId="{i}" r:id="rId{i}"/>' for i in order) + '</sheets></workbook>')
    rels = wb_rels or ('<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                       + ''.join(f'<Relationship Id="rId{i}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet{i}.xml"/>' for i in range(1, n + 1))
                       + '</Relationships>')
    p = os.path.join(out, name)
    with zipfile.ZipFile(p, 'w', zipfile.ZIP_DEFLATED if deflate else zipfile.ZIP_STORED) as z:
        z.writestr('[Content_Types].xml', ct or CT.format(sheets=''.join(SHEET_CT.format(n=i) for i in range(1, n + 1))))
        z.writestr('_rels/.rels', ROOT_RELS)
        z.writestr('xl/workbook.xml', wb)
        z.writestr('xl/_rels/workbook.xml.rels', rels)
        for i, body in enumerate(sheets, 1):
            z.writestr(f'xl/worksheets/sheet{i}.xml', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' + body + '</worksheet>')
        if sst is not None:
            z.writestr('xl/sharedStrings.xml', '<?xml version="1.0" encoding="UTF-8"?><sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="%d" uniqueCount="%d">%s</sst>' % (len(sst), len(sst), ''.join(sst)))
        for k, v in (extra or {}).items():
            z.writestr(k, v)
    files.append(p)


def col(c):
    s = ''
    c += 1
    while c:
        c, r = divmod(c - 1, 26)
        s = chr(65 + r) + s
    return s


HEAD = ['SAP_CODE', 'NAME', 'REGIONAL_OFFICE_NAME', 'SALES_AREA_NAME', 'STATE_NAME', 'DISTRICT_NM', 'ADD_LN_1', 'ADD_LN_2', 'ADD_LN_3', 'ADD_LN_4', 'ADD_LN_5', 'TELE_NUM', 'PINCODE', 'GST_NUMBER', 'PAN_NUM']


def sheet_from(rows, dim=True, start_row=1, shared=True, sst=None):
    """rows of python values -> sheetData; strings shared (sst list filled) or inline."""
    out_rows = []
    for ri, row in enumerate(rows):
        r = start_row + ri
        cells = []
        for ci, v in enumerate(row):
            ref = f'{col(ci)}{r}'
            if v is None:
                continue
            if isinstance(v, bool):
                cells.append(f'<c r="{ref}" t="b"><v>{1 if v else 0}</v></c>')
            elif isinstance(v, (int, float)):
                cells.append(f'<c r="{ref}"><v>{v}</v></c>')
            else:
                t = str(v).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
                if shared:
                    sst.append(f'<si><t xml:space="preserve">{t}</t></si>')
                    cells.append(f'<c r="{ref}" t="s"><v>{len(sst) - 1}</v></c>')
                else:
                    cells.append(f'<c r="{ref}" t="inlineStr"><is><t>{t}</t></is></c>')
        out_rows.append(f'<row r="{r}">{"".join(cells)}</row>')
    w = max((len(r) for r in rows), default=1)
    d = f'<dimension ref="A{start_row}:{col(w - 1)}{start_row + len(rows) - 1}"/>' if dim else ''
    return d + '<sheetData>' + ''.join(out_rows) + '</sheetData>'


R = random.Random(7)
ROS = ['BHOPAL RET RO', 'INDORE RETAIL RO', 'RAIPUR RET RO', 'NOWHERE RO', '']


def sap_row(i):
    sap = R.choice([41000000 + i, str(41000000 + i), f'{41000000 + i}.0', ' 4100%04d ' % i, 'ABC', '', 123, 41000000 + i + 0.5])
    return [sap, R.choice([f'OUTLET {i}', f'M/S “Fuel” {i} & Sons', '', 'राम पंप', '  spaced  name  ']), R.choice(ROS), R.choice(['BHOPAL RETAIL SA', None, 'na']),
            R.choice(['Madhya Pradesh', 'CHATTISGARH', None]), R.choice(['BHOPAL', 'indore', None]), R.choice(['LINE 1', None, 45]), R.choice([None, 'LINE 2']), None, None, R.choice([None, '-']),
            R.choice([9425188747, '0755-2345678', None, 'N/A', True]), R.choice([462021, '462021', '46202', None]), R.choice(['23ABCDE1234F1Z5', 'bad', None]), R.choice(['ABCDE1234F', None])]


# 1. a typical outlet sheet (shared strings), and the same with inline strings, without a dimension, starting lower
rows = [HEAD] + [sap_row(i) for i in range(60)]
sst = []; xlsx('outlets_shared.xlsx', [sheet_from(rows, sst=sst)], sst=sst)
xlsx('outlets_inline.xlsx', [sheet_from(rows, shared=False)], sst=[])
sst = []; xlsx('outlets_nodim.xlsx', [sheet_from(rows, dim=False, sst=sst)], sst=sst)
sst = []; xlsx('outlets_title_rows.xlsx', [sheet_from([['Cluster 2 outlets'], [], [None, 'as on 1 Dec']] + rows, start_row=3, sst=sst)], sst=sst)
sst = []; xlsx('outlets_stored.xlsx', [sheet_from(rows, sst=sst)], sst=sst, deflate=False)
# header variants and duplicates
sst = []; xlsx('headers_variant.xlsx', [sheet_from([['Sap Code', 'name', 'Regional Office Name', 'NAME', 'sap_code'], [41000001, 'A', 'BHOPAL RET RO', 'B', 41000009]], sst=sst)], sst=sst)
sst = []; xlsx('headers_missing.xlsx', [sheet_from([['SAP_CODE', 'OUTLET'], [41000001, 'A']], sst=sst)], sst=sst)
sst = []; xlsx('no_sap_header.xlsx', [sheet_from([['CODE', 'NAME'], [41000001, 'A']], sst=sst)], sst=sst)
sst = []; xlsx('header_only.xlsx', [sheet_from([HEAD, [None, None, 'X']], sst=sst)], sst=sst)
sst = []; xlsx('header_row_11.xlsx', [sheet_from([['x']] * 10 + [HEAD, [41000001, 'A', 'BHOPAL RET RO']], sst=sst)], sst=sst)
# second sheet listed first in the workbook
sst = []; s1 = sheet_from([['first file sheet'], [1]], sst=sst); s2 = sheet_from(rows[:5], sst=sst)
xlsx('sheet_order.xlsx', [s1, s2], sst=sst, order=[2, 1])

# 2. hand-written XML for the special rules
SST = ['<si><t>SAP_CODE</t></si>', '<si><t>NAME</t></si>', '<si><t>REGIONAL_OFFICE_NAME</t></si>',
       '<si><r><t>Rich </t></r><r><rPr><b/></rPr><t xml:space="preserve">text &amp; more</t></r><rPh sb="0" eb="1"><t>PHONETIC</t></rPh></si>',
       '<si><t>caf&#233; &lt;tag&gt; _x000D_line &#x263A;</t></si>', '<si><t/></si>', '<si><t>CDATA <![CDATA[<b>raw</b>]]> end</t></si>', '<si><x:t xmlns:x="a">ns text</x:t></si>']
H = '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c><c r="C1" t="s"><v>2</v></c></row>'
special = ('<dimension ref="A1:F12"/><sheetData>' + H +
           '<row r="2"><c r="A2"><v>41000002</v></c><c r="B2" t="s"><v>3</v></c><c r="C2" t="str"><v>BHOPAL RET RO</v></c></row>'
           '<row r="3"><c r="A3" t="inlineStr"><is><t>41000003</t></is></c><c r="B3" t="s"><v>4</v></c><c r="C3" t="b"><v>1</v></c><c r="D3" t="e"><v>#N/A</v></c></row>'
           '<row r="4"><c r="A4" s="3"><f>1+1</f></c><c r="B4" t="s"><v>5</v></c><c r="C4" t="e"><v>#NULL!</v></c><c r="D4" t="str"><f>"x"</f><v></v></c></row>'
           '<row r="5"><c r="A5"><v>4.1000005E7</v></c><c r="B5" t="s"><v>6</v></c><c r="C5" t="inlineStr"><is><r><t>A</t></r><r><t>B</t></r></is></c><c r="E5" s="2"/></row>'
           '<row r="6"><c><v>41000006</v></c><c t="s"><v>7</v></c><c><v>3.5</v></c></row>'
           '<row><c r="A7"><v>41000007</v></c><c r="B7" t="inlineStr"><is></is></c></row>'
           '<row r="9" spans="1:3"><c r="A9"><v> 41000009 </v></c><c r="B9" t="n"><v></v></c><c r="C9"><v>1e400</v></c></row>'
           '<row r="10"><c r="A10" t="b"><v>0</v></c><c r="B10" t="d"><v>2026-12-01T00:00:00Z</v></c><c r="C10"><v>-0</v></c><c r="D10"><v>0.1</v></c><c r="E10"><v>1E-7</v></c></row>'
           '<row r="11"><c r="A11" t="s"><v>1</v></c><c r="B11" t="str"><v>a &amp; b</v></c><c r="F11"><v>123456789012345678</v></c></row>'
           '<row r="12"/>'
           '</sheetData>')
xlsx('special_cells.xlsx', [special], sst=SST)
xlsx('dim_single_cell.xlsx', ['<dimension ref="A1"/><sheetData>' + H + '<row r="2"><c r="A2"><v>41000002</v></c><c r="B2" t="s"><v>1</v></c><c r="C2" t="s"><v>2</v></c></row></sheetData>'], sst=SST)
xlsx('dim_too_small.xlsx', ['<dimension ref="A1:B2"/><sheetData>' + H + '<row r="2"><c r="A2"><v>41000002</v></c><c r="B2" t="s"><v>1</v></c><c r="C2" t="s"><v>2</v></c></row></sheetData>'], sst=SST)
xlsx('dim_offset.xlsx', ['<dimension ref="B3:D4"/><sheetData><row r="3"><c r="B3" t="s"><v>0</v></c><c r="C3" t="s"><v>1</v></c><c r="D3" t="s"><v>2</v></c></row><row r="4"><c r="B4"><v>41000004</v></c><c r="C4" t="s"><v>3</v></c><c r="D4" t="str"><v>BHOPAL RET RO</v></c></row></sheetData>'], sst=SST)
xlsx('bad_sst_index.xlsx', ['<dimension ref="A1:C2"/><sheetData>' + H + '<row r="2"><c r="A2" t="s"><v>99</v></c></row></sheetData>'], sst=SST)
xlsx('no_sst_file.xlsx', ['<sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>SAP_CODE</t></is></c><c r="B1" t="inlineStr"><is><t>NAME</t></is></c><c r="C1" t="inlineStr"><is><t>REGIONAL_OFFICE_NAME</t></is></c></row><row r="2"><c r="A2"><v>41000002</v></c><c r="B2" t="inlineStr"><is><t>X</t></is></c><c r="C2" t="inlineStr"><is><t>BHOPAL RET RO</t></is></c></row></sheetData>'],
     ct=CT.format(sheets=SHEET_CT.format(n=1)).replace('<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>', ''))
xlsx('prefixed_tags.xlsx', ['<x:dimension ref="A1:C2"/><x:sheetData><x:row r="1"><x:c r="A1" t="s"><x:v>0</x:v></x:c><x:c r="B1" t="s"><x:v>1</x:v></x:c><x:c r="C1" t="s"><x:v>2</x:v></x:c></x:row><x:row r="2"><x:c r="A2"><x:v>41000002</x:v></x:c><x:c r="B2" t="s"><x:v>3</x:v></x:c><x:c r="C2" t="str"><x:v>BHOPAL RET RO</x:v></x:c></x:row></x:sheetData>'], sst=SST)
xlsx('empty_sheet.xlsx', ['<sheetData/>'], sst=[])
xlsx('bad_namespace.xlsx', ['<sheetData/>'], sst=[], ct=CT.format(sheets=SHEET_CT.format(n=1)).replace('package/2006/content-types', 'wrong'))

# 3. not readable at all
for name, data in [('old.xls', b'\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1' + b'\0' * 600), ('truncated.xlsx', open(files[0], 'rb').read()[:900]), ('empty.csv', b''),
                   ('html.xls', b'<html><table><tr><td>SAP_CODE</td></tr></table></html>'), ('image.xlsx', b'\x89PNG\r\n\x1a\n' + b'\0' * 50), ('notes.txt', b'SAP_CODE,NAME\n1,2\n')]:
    p = os.path.join(out, name); open(p, 'wb').write(data); files.append(p)

# 4. CSV variants
def csv(name, text, bom=False, enc='utf-8'):
    p = os.path.join(out, name)
    open(p, 'wb').write((b'\xEF\xBB\xBF' if bom else b'') + text.encode(enc))
    files.append(p)

base = 'SAP_CODE,NAME,REGIONAL_OFFICE_NAME,SALES_AREA_NAME,STATE_NAME,DISTRICT_NM,ADD_LN_1,TELE_NUM,PINCODE,GST_NUMBER,PAN_NUM\n'
csv('plain.csv', base + '41000001,OUTLET ONE,BHOPAL RET RO,BHOPAL RETAIL SA,Madhya Pradesh,BHOPAL,"Plot 7, Sector 3",9425188747,462021,23ABCDE1234F1Z5,ABCDE1234F\n'
    '041000002,"QUOTED ""NAME""",INDORE RETAIL RO,,,indore,line,0755-2345678,"462,021",,\n41000003,=SUM(A1),RAIPUR RET RO\n41000004,="00123",x\n\n,,\n41000005,TRUE,FALSE,1e3,50%,$12,(5),"1,234,567",1,2,3\n')
csv('crlf.csv', base.replace('\n', '\r\n') + '41000001,A,BHOPAL RET RO\r\n41000002,B,BHOPAL RET RO\r\n')
csv('cr_only.csv', base.replace('\n', '\r') + '41000001,A,BHOPAL RET RO\r41000002,B,BHOPAL RET RO')
csv('semicolon.csv', base.replace(',', ';') + '41000001;A;BHOPAL RET RO;x,y;;\n')
csv('tab.tsv.csv', base.replace(',', '\t') + '41000001\tA\tBHOPAL RET RO\n')
csv('sep_line.csv', 'sep=|\r\n' + base.replace(',', '|') + '41000001|A,B|BHOPAL RET RO\n')
csv('utf8_bom.csv', base + '41000001,राम पंप – café,BHOPAL RET RO\n', bom=True)
csv('utf8_nobom.csv', base + '41000001,राम पंप – café,BHOPAL RET RO\n')
csv('multiline_quoted.csv', base + '41000001,"TWO\nLINES",BHOPAL RET RO\n41000002,"a""b,c",BHOPAL RET RO')
csv('dates.csv', base + '41000001,2026-12-01,BHOPAL RET RO,1/12/2026,2026-12-01T10:30,12/31/99,2026-01-01,1/1/2001,2001-05-05,1-2,0\n')
csv('spaces_numbers.csv', base + ' 41000001 ,  ,BHOPAL RET RO, 12 ,0x1A,1_000,Infinity,-0,.5,5.,+3\n')
csv('leading_newline.csv', '\n' + base + '41000001,A,BHOPAL RET RO\n')
csv('id_start.csv', 'ID;NAME\n' + base + '41000001,A,BHOPAL RET RO\n')

for f in sys.argv[2:]:
    files.append(os.path.abspath(f))
print(json.dumps(files))
