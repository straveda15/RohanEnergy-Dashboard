#!/usr/bin/env python3
"""mis_compare: the MIS page's Excel upload, web against server (macOS, local dev portal only).
The web page (WebKit, webrun, web_mis.js) makes each test workbook with SheetJS, reads it through its own upload window and presses Import (the request
is captured, nothing is saved); the server reads the same bytes (mis.php read_upload). The rows, the counts, the texts of the window and the request
the app would send must be the same. Also the real MIS template workbook. usage: mis_compare.py   exit 0 = identical"""
import base64, datetime, json, os, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import session, call, webrun, HERE
SITE = os.path.normpath(os.path.join(HERE, '..', '..', 'site'))
ACC = {'fx_rsuper': ('Fixture#2026', 'rohan'), 'rohan_c1': ('Rohan#12345', 'rohan')}
work = tempfile.mkdtemp(prefix='mis_compare_')
N = {'checks': 0, 'diff': 0}
def same(what, w, s):
    N['checks'] += 1
    if w == s: return True
    N['diff'] += 1
    if N['diff'] <= 60: print(f'DIFF {what}\n   web    {json.dumps(w, ensure_ascii=False)[:900]}\n   server {json.dumps(s, ensure_ascii=False)[:900]}')
    return False
norm = lambda s: None if s is None else ' '.join(s.split())
def ser(y, m, d, frac=0): return (datetime.date(y, m, d) - datetime.date(1899, 12, 30)).days + frac

HEAD = ['Date', 'Sale Type ( HPCL Retail Outlet /Bazaar', 'Retail Outlet Name / Bazaar Direct Customer', 'SAP Code', 'Location /Address', 'District', 'State', 'Sales Area', 'Regional Office', 'Zone', 'Item Name', 'Volume in EA', 'Volume in Litres']
def row(dt, o='TEST OUTLET', sap=41000048, item='HP DEF - 1X20L', ea=10, lt=200, st='Madhya Pradesh'):
    return [dt, 'HPCL Retail Outlet', o, sap, 'Some place', 'BHOPAL', st, 'BHOPAL RETAIL SA', 'BHOPAL RET RO', 'Central Zone', item, ea, lt]
FILES = []
def add(name, sheets, **kw): FILES.append(dict(name=name, sheets=sheets, **kw))
add('standard.xlsx', [['SECONDARY RO_BZR Wise', [HEAD] + [row(ser(2026, 11, d)) for d in range(1, 9)] + [[None] * 13, ['Total', None, None, None, None, None, None, None, None, None, None, 80, 1600]]]])
add('string-dates.xlsx', [['Data', [HEAD] + [row(x) for x in ['31/10/2026', '1.11.2026', '5-Nov-2026', '05 Nov 26', '2026-11-7', '2026-1-2 10:00', '7/11/26', 'Nov 5 2026', '32/13/2026', 'yesterday', ' 3/11/2026 ', '12-December-2026']]]])
add('no-litres.xlsx', [['Sheet1', [HEAD[:12]] + [row(ser(2026, 10, 3), item=i, ea=e)[:12] for i, e in [('HP DEF - 1X5L', 7), ('HP DEF 20 LTR', 3), ('TATA DEF 10LITRES', 2.5), ('PLAIN', 4), ('BIG 500L', 1), ('A 5L B 10 L', 3), (None, 2), ('X 0L', 9)]]]])
add('title-rows.xlsx', [['Report', [['MIS MTD November 2026'], [], ['Rohan Energy'], HEAD] + [row(ser(2026, 11, 2), o=f'OUT {i}', ea=i, lt=i * 20) for i in range(1, 5)]],
                        ['SECONDARY RO_BZR Wise', [['Date', 'Outlet', 'SAP', 'District', 'Item', 'EA'], [ser(2026, 9, 1), 'NAMED SHEET OUTLET', '41000049', 'X', 'HP DEF - 1X20L', 5]]]])
add('numbers-as-text.xlsx', [['Data', [HEAD] + [row(ser(2026, 11, 4), sap='41000048', ea='1,200', lt=' 24,000 '), row(ser(2026, 11, 4), sap='0041', ea='abc', lt=''), row(ser(2026, 11, 4), sap=41000048.5, ea=-3, lt=None),
                                             row(ser(2026, 11, 4, 0.6), ea='0x10', lt='1e3'), row(ser(2026, 11, 4, 0.99999), o=None, sap=None, ea=None, lt=None), row(ser(2026, 11, 4), ea=True, lt=False)]]])
add('missing-cols.xlsx', [['Data', [['Date', 'Outlet', 'SAP Code', 'Item', 'Qty', 'Region']] + [[ser(2026, 8, i), f'O{i}', 41000000 + i, 'HP DEF - 1X20L', i, 'BHOPAL RET RO'] for i in range(1, 6)]]])
add('few-cols.xlsx', [['Data', [['Date', 'Outlet', 'Item'], [ser(2026, 8, 1), 'A', 'B']]]])
add('many-skipped.xlsx', [['Data', [HEAD] + [row(ser(2026, 7, 1))] + [['', 'x', 'y'] for _ in range(11)] + [['Grand Total', None, None, None, None, None, None, None, None, None, None, 9, 9]] + [row(ser(2026, 7, 2))]]])
add('one-skipped.xlsx', [['Data', [HEAD, row(ser(2026, 7, 1)), ['bad', 'x'], row(ser(2026, 7, 3))]]])
add('odd-text.xlsx', [['Data', [HEAD] + [row(ser(2026, 6, 5), o='TAB\tOUTLET\u0007 ', item='HP DEF - 1X20L'), row(ser(2026, 6, 6), o='   ', sap='  '), row(ser(2026, 6, 7), o='ÉLAN «Ünï» 🚚', item='TM DEF 20 LTRS')]]])
add('dates-range.xlsx', [['Data', [HEAD] + [row(x) for x in [29999, 30000, 80000, 80001, 45000.5, 45000.49999, -1]]]])
add('headings-variants.xlsx', [['Sheet A', [['DATE OF SALE', 'Customer Code', 'Customer Name', 'address', 'District Name', 'STATE', 'Sales  Area', 'RO', 'Zone Name', 'Item Description', 'EA', 'Litres']] + [[ser(2026, 5, 1), 41000001, 'C1', 'addr', 'D', 'S', 'SA', 'R', 'Z', 'HP DEF - 1X20L', 3, 60]]],
                                ['Sheet B', [['Sale Type', 'Date', 'SAP', 'Outlet', 'Location', 'District', 'State', 'Sales Area', 'Regional Office', 'Zone', 'Item', 'Volume in EA', 'Volume in L']] + [[None, ser(2026, 5, 2), 1, 'B1', None, None, None, None, None, None, 'x', 1, 2]]]])
add('empty.xlsx', [['Data', [['nothing here']]]])
add('only-headings.xlsx', [['Data', [HEAD]]])
add('data.csv', [['Data', [HEAD] + [row(ser(2026, 11, 1)), row('15/11/2026')]]], csv=True)
add('notes.txt', [['Data', [HEAD, row(ser(2026, 11, 1))]]])
add('broken.xlsx', [], raw=base64.b64encode(b'PK\x03\x04 not really a zip').decode())
tpl = os.path.join(SITE, 'mis-data', 'template.xlsx')
if os.path.exists(tpl): add('MIS template.xlsx', [], raw=base64.b64encode(open(tpl, 'rb').read()).decode())

def run(u):
    pw, org = ACC[u]
    W = webrun(u, pw, org, 'web_mis.js', {'files': FILES}, work, timeout=900)
    op, cs = session(u, pw, org)
    for w in W:
        st, s = call(op, {'action': 'read_upload'}, {}, cs, page='mis.php', files={'file': (w['name'], base64.b64decode(w['b64']))})
        tag = f"{u} {w['name']}"
        if 'error' in w or not s.get('ok'):
            same(tag + ' error', w.get('error'), s.get('error')); continue
        v = s['view']
        same(tag + ' summary', w['view']['summary'], [{'value': norm(x['value']), 'label': x['label']} for x in v['summary']])
        same(tag + ' sheet line', w['view']['info'], norm(v['info']))
        same(tag + ' notes', w['view']['notes'], [norm(x) for x in (v['skipped_note'], v['missing_note']) if x])
        same(tag + ' preview', (w['view']['preview_head'], w['view']['preview']), (v['preview_head'], v['preview']))
        same(tag + ' choices', w['view']['modes'], [{'value': m['value'], 'checked': m['checked'], 'text': norm(m['title'] + ' — ' + m['text'])} for m in v['modes']])
        same(tag + ' note / button', (w['view']['note'], w['view']['button']), (v['note'], v['button']))
        for mode, sent in w['sent'].items():
            same(f'{tag} import request ({mode})', sent['body'], {'action': 'import', 'rows': s['rows'], 'mode': mode, 'name': s['file']})
            same(f'{tag} confirm ({mode})', sent['confirm'], v['replace_confirm'] if mode == 'replace' else None)
    st, s = call(op, {'action': 'read_upload'}, {}, None, page='mis.php', files={'file': ('a.xlsx', b'x')})
    same(f'{u} without the security token', st, 403)

for u in ACC: run(u)
op, cs = session('hpcl_c1', 'Hpcl#12345', 'hpcl')
st, s = call(op, {'action': 'read_upload'}, {}, cs, page='mis.php', files={'file': ('a.xlsx', b'x')})
same('hpcl_c1 may not upload', (st, s.get('error')), (403, 'Only the Super Admin and Rohan Energy officers can edit the MIS.'))
print(f'mis_compare: {N["checks"]} comparisons, {N["diff"]} differences')
sys.exit(1 if N['diff'] else 0)
