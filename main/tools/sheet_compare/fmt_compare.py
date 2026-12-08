#!/usr/bin/env python3
"""fmt_compare: does the server show each cell's text (its number format applied) exactly as the web's SheetJS does?
(AppSheet::rows(raw:false) + app-ssf.php vs sheet_to_json(raw:false); the officer import reads files this way.)
  python3 main/tools/sheet_compare/fmt_compare.py [--random 200] [--seed 1]
macOS only. Exit 0 = every cell the same."""
import argparse, json, os, random, subprocess, sys, tempfile, zipfile
from xml.sax.saxutils import escape, quoteattr
HERE = os.path.dirname(os.path.abspath(__file__)); SITE = os.path.normpath(os.path.join(HERE, '..', '..', 'site'))

FORMATS = ['0', '00000', '#,##0', '#,##0.00', '0.0%', '0.00E+00', '##0.0E+0', '#,##0,', '#,##0,,"M"', '"Rs "#,##0.00', '[$₹-4009] #,##0.00', '#,##0;[Red]-#,##0',
    '0;-0;"zero"', '[>=1000]#,##0;0', '[<0]"neg";0.0', 'dd/mm/yyyy', 'd-mmm-yy', 'mmm d, yyyy h:mm AM/PM', 'hh:mm:ss.00', '[h]:mm', '[mm]:ss', 'yyyy-mm-dd', '@', '0.00_);(0.00)',
    '# ?/?', '# ??/??', '?/?', '0 ?/8', '# ?/16', '000-000-0000', '(###) ###-####', '#,##0.00 "kg"', '\\₹ #,##0', '0.###', '#.##', '.00', '#', '##', '?', '???', '#,###', '###,###.00',
    '00,000.00', 'General', 'General;-General', '0.0,', 'mm:ss', 'ddd dddd mmmm mmmmm', 'yy', '"text"@', '@" units"', '0;0;0;"T:"@', '0.00;(0.00);"-"', '#,##0.000', '0000000000',
    '#,##,##0', '##,##,##0.00', '[$-409]d-mmm-yy;@', '[$-F800]dddd, mmmm dd, yyyy', 'm/d/yyyy h:mm:ss', 'h AM/PM', 'A/P', '0%', '0.00%', '#,##0.00_ ;-#,##0.00 ', '_ * #,##0_ ;_ * -#,##0_ ;_ * "-"_ ;_ @_ ',
    '0.0', '0.000000', '##0.00', '#0', '0#', '00.00', '#,#00', '[Blue]0;[Red]-0', '0E+0', '0.0E-00', '#?.?#', '"$"#,##0', '$#,##0.00', '0-0', '000\\-00\\-0000', '#-#', '0.0 "%"',
    '[s]', 'ss.000', 's', 'e', 'b1yyyy', 'General "x"', '0;;;', ';;;', '""', '0.00;;0', 'yyyy"年"m"月"d"日"', '#,##0.00 ₹', '[$INR] #,##0']
VALUES = [0, -0.0, 1, -1, 5, 12, 0.5, -0.5, 1234.5678, -1234.5678, 9876543210, 919876543210, 1e-5, 0.000123, 1e21, 45296.75, 45000.999999, 60, 59, 61, 2958466, 123456789.123,
    0.1 + 0.2, 2147483648, -2147483649, 1 / 3, 2 / 3, 99.995, 100, 1.005, 0.045, 7.5e-7, 12345678901234567, -0.0001, 3.14159, 1000000, 999999.999, 0.25, 4.125]
TEXTS = ['text', '', ' ', '00123', 'TRUE']

def col(c):
    s = ''; c += 1
    while c: c, r = divmod(c - 1, 26); s = chr(65 + r) + s
    return s

def build(path, cols, rows, R, extra_xf=False):
    """cols: [format string or builtin id]; rows: values (float/bool/str/None). Writes styles with custom ids (some over 392)."""
    custom = {}; xfs = []
    for f in cols:
        if isinstance(f, int): xfs.append(f); continue
        if f not in custom: custom[f] = R.choice([164 + len(custom), 400 + len(custom), 164 + len(custom)])
        xfs.append(custom[f])
    numfmts = ''.join('<numFmt numFmtId="%d" formatCode=%s/>' % (i, quoteattr(f)) for f, i in custom.items())
    xfx = '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' + ''.join('<xf numFmtId="%d" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' % i for i in xfs)
    if extra_xf: xfx += '<xf fontId="0"/>'
    styles = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        + ('<numFmts count="%d">%s</numFmts>' % (len(custom), numfmts) if custom else '')
        + '<fonts count="1"><font/></fonts><fills count="1"><fill/></fills><borders count="1"><border/></borders><cellStyleXfs count="1"><xf numFmtId="0"/></cellStyleXfs>'
        + '<cellXfs count="%d">%s</cellXfs></styleSheet>' % (len(xfs) + 1 + extra_xf, xfx))
    sd = []
    for r, v in enumerate(rows):
        cells = []
        for c in range(len(cols)):
            a = '%s%d' % (col(c), r + 1); s = c + 1 if R.random() < 0.95 else R.choice([0, len(cols) + 1, len(cols) + 7])
            if v is None: continue
            if isinstance(v, bool): cells.append('<c r="%s" s="%d" t="b"><v>%d</v></c>' % (a, s, 1 if v else 0))
            elif isinstance(v, str): cells.append('<c r="%s" s="%d" t="inlineStr"><is><t xml:space="preserve">%s</t></is></c>' % (a, s, escape(v)))
            else: cells.append('<c r="%s" s="%d"><v>%s</v></c>' % (a, s, repr(float(v)) if v != int(v) or abs(v) >= 1e16 else str(int(v)) if str(v) != '-0.0' else '-0'))
        sd.append('<row r="%d">%s</row>' % (r + 1, ''.join(cells)))
    sheet = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>%s</sheetData></worksheet>' % ''.join(sd))
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>')
        z.writestr('_rels/.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>')
        z.writestr('xl/workbook.xml', '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="S" sheetId="1" r:id="rId1"/></sheets></workbook>')
        z.writestr('xl/_rels/workbook.xml.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>')
        z.writestr('xl/styles.xml', styles)
        z.writestr('xl/worksheets/sheet1.xml', sheet)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--random', type=int, default=200); ap.add_argument('--seed', type=int, default=1); a = ap.parse_args()
    if sys.platform != 'darwin': sys.exit('macOS only')
    R = random.Random(a.seed); work = tempfile.mkdtemp(prefix='fmt_compare_'); files = []
    vals = VALUES + [True, False] + TEXTS
    builtin = list(range(0, 82))
    for i in range(0, len(FORMATS), 12):   # every custom format against every value
        p = os.path.join(work, 'f%03d.xlsx' % i); build(p, FORMATS[i:i + 12], vals, R, extra_xf=True); files.append(p)
    for i in range(0, len(builtin), 12):   # every built-in / implied id
        p = os.path.join(work, 'b%03d.xlsx' % i); build(p, builtin[i:i + 12], vals, R); files.append(p)
    for i in range(a.random):              # random numbers in random formats
        fm = [R.choice(FORMATS + builtin) for _ in range(R.randint(1, 8))]
        rows = [R.choice([R.uniform(-1e6, 1e6), R.randint(-10**12, 10**12), R.random(), R.uniform(0, 80000), round(R.uniform(-1000, 1000), R.randint(0, 4)), R.choice(vals)]) for _ in range(R.randint(1, 30))]
        p = os.path.join(work, 'r%04d.xlsx' % i); build(p, fm, rows, R); files.append(p)
    csvv = ['1,234', '"1,234"', '50%', '$5', '(7)', '2026-12-01', '1/2/2026', '1/1/2026', '12/31/99', '2001-03-04', 'TRUE', 'false', '=1+2', '="007"', '0755-2345678', '9876543210',
            '919876543210', '1e5', ' 12 ', '00123', '-0', '0.1', '.5', '5.', 'abc', '', 'NA', '#N/A', '2026-12-01T10:30', '3/4', '1-2-2026', '12345678901234567890']
    for i in range(max(10, a.random // 10)):   # CSV: numbers keep their written text, dates get SheetJS's m/d/yy
        rows = [[R.choice(csvv) for _ in range(R.randint(1, 6))] for _ in range(R.randint(1, 12))]
        p = os.path.join(work, 'c%03d.csv' % i); open(p, 'w', encoding='utf-8').write('\n'.join(','.join(r) for r in rows)); files.append(p)
    fj = os.path.join(work, 'files.json'); json.dump(files, open(fj, 'w'))
    w = subprocess.run(['osascript', '-l', 'JavaScript', os.path.join(HERE, 'read_text.js'), SITE, fj], capture_output=True, text=True)
    s = subprocess.run(['php', os.path.join(HERE, 'server_text.php'), SITE, fj], capture_output=True, text=True)
    if w.returncode or s.returncode or s.stderr.strip(): print('runner failed', w.stderr[-1500:], s.stderr[-1500:]); return 2
    W = json.loads(w.stdout); S = json.loads(s.stdout); bad = 0; cells = 0; shown = 0
    for x, y in zip(W, S):
        if x.get('error') or y.get('error'):
            if x.get('error') != y.get('error'): bad += 1; print(os.path.basename(x['file']), 'web', x.get('error'), 'server', y.get('error'))
            continue
        for n in x['sheets']:
            a_, b_ = x['sheets'][n] or [], (y['sheets'] or {}).get(n) or []
            if len(a_) != len(b_): bad += 1; print(os.path.basename(x['file']), 'rows', len(a_), len(b_)); continue
            for r, (ra, rb) in enumerate(zip(a_, b_)):
                for c, (va, vb) in enumerate(zip(ra, rb)):
                    cells += 1
                    if va != vb:
                        bad += 1
                        if shown < 60: shown += 1; print('%s %s%d web %r server %r' % (os.path.basename(x['file']), col(c), r + 1, va, vb))
                if len(ra) != len(rb): bad += 1; print(os.path.basename(x['file']), 'row', r + 1, 'length', len(ra), len(rb))
    print('files', len(files), 'cells', cells, 'differences', bad); print('files in', work)
    return 1 if bad else 0

if __name__ == '__main__': sys.exit(main())
