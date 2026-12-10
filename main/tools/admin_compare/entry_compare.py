#!/usr/bin/env python3
"""entry_compare: the Data Entry and Admin tabs, web against server (macOS, local dev portal only).
The web page (WebKit, webrun, web_entry.js) shows the Data Entry tab to a Data Entry account and the Admin tab to the Rohan Energy Super Admin; the server
answers api.php entry_form, entry_read_upload and admin_view (app-entry.php, app-dash.php) for the same accounts. The form's choices, what a chosen state
fills in, the suggestions, the editors' choices, the bulk bar, the targets' and user manager's lists, every upload file's rows / duplicate marks / message,
and the "All entries" table under each filter case must be the same. Nothing is saved.
usage: entry_compare.py   exit 0 = identical"""
import base64, datetime, json, os, re, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import session, call, webrun
ACC = {'fx_entry': ('Fixture#2026', 'rohan'), 'fx_rsuper': ('Fixture#2026', 'rohan')}
work = tempfile.mkdtemp(prefix='entry_compare_')
N = {'checks': 0, 'diff': 0}
def same(what, w, s):
    N['checks'] += 1
    if w == s: return True
    N['diff'] += 1
    if N['diff'] <= 60: print(f'DIFF {what}\n   web    {json.dumps(w, ensure_ascii=False)[:900]}\n   server {json.dumps(s, ensure_ascii=False)[:900]}')
    return False
norm = lambda s: None if s is None else re.sub(r'\s+', ' ', s).strip()
def ser(y, m, d): return (datetime.date(y, m, d) - datetime.date(1899, 12, 30)).days

# ── the upload files (made by the web page with SheetJS) ──
TPL = ['Date (YYYY-MM-DD)', 'Outlet Name', 'RO Code', 'District', 'State', 'Sales Area', 'Regional Office', 'Zone', 'Item Name', 'Volume (EA)', 'Volume (Litres)']
def t(dt, o='EXAMPLE FUELS', code='41086400', st='Madhya Pradesh', zone='Central Zone', item='HP DEF - 1X20L', ea=50, lt=1000):
    return [dt, o, code, 'BHOPAL', st, 'BHOPAL RETAIL SA', 'BHOPAL RET RO', zone, item, ea, lt]
MIS = ['Date', 'Sale Type ( HPCL Retail Outlet /Bazaar', 'Retail Outlet Name / Bazaar Direct Customer', 'SAP Code', 'Location /Address', 'District', 'State', 'Sales Area',
       'Regional Office', 'Zone', 'Item Name', 'Volume in EA', 'Volume in Litres', 'Status as per HPCL', 'Invoice No', 'Invoice Amount', 'Submitted to HPCL',
       'Date of submission via email', 'Submission date on VSS', 'Status', 'Date of TATA payment']
def m(dt, o='MIS OUTLET', ea=10, lt=200, extra=('Delivered', 'INV-1', 12345.5, 'Yes', '2026-07-03', '2026-07-04', 'Paid', '2026-07-09')):
    return [dt, 'HPCL Retail Outlet', o, 41000048, 'Some place', 'INDORE', 'Madhya Pradesh', 'INDORE EAST RETAIL SA', 'INDORE RET RO', 'Central Zone', 'HP DEF - 1X20L', ea, lt] + list(extra)
FILES = []
def add(name, sheets, **kw): FILES.append(dict(name=name, sheets=sheets, **kw))
add('template.csv', [['Sheet1', [TPL, t('2026-07-01'), t('2026-07-02', o='SECOND FUELS', ea=5, lt=None), t('7/15/2026', ea=3, lt='')]]], csv=True)
add('template.xlsx', [['Sheet1', [TPL, t('2026-07-01'), t('7/15/2026'), t('07/05/2026'), t('15/07/2026'), t({'d': '2026-07-20'}), t({'d': '2026-07-21'}), t(' 2026-07-22 ', o='  SPACED  ', code=' 41 ')]]],
    fmt={'A7': 'yyyy-mm-dd'})
add('volumes.xlsx', [['Sheet1', [TPL] + [t('2026-08-0%d' % i, ea=e, lt=l) for i, (e, l) in enumerate([(5, '1,200'), (5, ' 24,000 '), (7, None), (-3, None), ('abc', None), (0, 0), ('12.7', '99.5'),
                                                                                             (None, 'x1y2'), ('1e3', None), (2, -40)], 1)]]])
add('mis-sheet.xlsx', [['Cover', [['MIS MTD July 2026'], ['Date of report', '2026-07-31']]], ['SECONDARY RO_BZR Wise ', [['Rohan Energy'], MIS, m(ser(2026, 7, 1)), m('2026-07-02', extra=()),
                                                                                                                        m('2026-07-03', extra=(None, None, None, None, None, None, None, None)), [], m(None), m('2026-07-04')]]])
add('sales-data.xlsx', [['First', [['nothing', 'here'], ['date?', 'no']]], ['SALES_DATA', [TPL, t('2026-06-01', zone=None), t('2026-06-02', st='Bihar', zone=''), t('2026-06-03', st='Kerala', zone=None)]]])
add('first-sheet.xlsx', [['Report', [['Some title'], [], ['Outlet', 'Date', 'Litres', 'EA', 'Status', 'State'], ['A', '2026-05-01', 100, 5, 'Open', 'Uttar Pradesh'], ['B', '2026-05-02', None, 2, 'x', 'Bihar']]]])
add('no-header.xlsx', [['Sheet1', [['Outlet', 'Volume'], ['A', 10]]]])
add('only-header.xlsx', [['Sheet1', [TPL]]])
add('no-volume.xlsx', [['Sheet1', [TPL, t('2026-07-01', ea=None, lt=None), t('2026-07-02', ea=0, lt='')]]])
add('hole-in-header.xlsx', [['Sheet1', [['Date', None, 'Outlet Name', 'Volume (Litres)'], ['2026-07-01', None, 'A', 100]]]])
add('hole-after.xlsx', [['Sheet1', [['Date', 'Outlet Name', 'Volume (Litres)', 'Item', 'State', 'Zone', 'District', 'Sales Area', 'Regional', 'RO Code', '(EA)', 'Status as per', 'Invoice No', 'Invoice Amount',
                                     'Submitted to HPCL', 'Date of submission via', 'Submission date on VSS', 'Date of TATA', None, 'Status'], ['2026-07-01', 'A', 100, 'I', 'Bihar', '', 'D', 'S', 'R', '1', 5]]]])
add('numbers-head.xlsx', [['Sheet1', [[2026, 'Update date', 'Outlet', 'litres'], [1, '2026-07-05', 'N1', 300], [2, None, 'N2', 300], [3, '   ', 'N3', 1]]]])
add('notes.txt', [['Sheet1', [TPL, t('2026-07-01')]]], csv=True)
add('odd-text.xlsx', [['Sheet1', [TPL, t('2026-07-01', o='ÉLAN «Ünï» 🚚', code='0041'), t('2026-07-02', o='TAB\tOUTLET ')]]])
add('broken.xlsx', [], raw=base64.b64encode(b'PK\x03\x04 not really a zip').decode(), loose=True)

CASES = [{}, {'m': ['2026-07']}, {'m': ['2026-06', '2026-07']}, {'z': ['Central Zone']}, {'s': ['Madhya Pradesh'], 'r': ['INDORE RET RO']}, {'i': ['TATA MOTORS HP GENUINE DEF 20L']},
         {'q': 'petro'}, {'q': 'ZZZ-nothing'}, {'os': ['---']}, {'m': ['2026-04'], 'z': ['East Central Zone']}]

def entry():
    u = 'fx_entry'; pw, org = ACC[u]
    W = webrun(u, pw, org, 'web_entry.js', {'page': 'entry', 'files': FILES}, work, timeout=900)
    op, cs = session(u, pw, org)
    st, S = call(op, {'action': 'entry_form', 'page': 'entry'}, page='api.php')
    f = S['form']
    same('entry form', W['form'], {k: f[k] for k in ('states', 'zones', 'ros', 'items')})
    for x in W['sync']:
        s = x['state']; z = f['state_zone'].get(s, '') if s else ''
        same(f'entry state {s!r}', {'zone': x['zone'], 'ros': x['ros']}, {'zone': z if z in f['zones'] else '', 'ros': f['state_ro'].get(s) or []})
    same('entry suggestions', W['lists'], S['lists'])
    same('entry queue editor', W['queue_edit'], S['queue_edit'])
    for w, spec in zip(W['files'], FILES):
        st, s = call(op, {'action': 'entry_read_upload'}, {'action': 'entry_read_upload', 'name': w['name'], 'data': w['b64']}, cs, page='api.php')
        tag = f"upload {w['name']}"
        if w['toast']['t'] == 'er':
            if spec.get('loose'): same(tag + ' error', w['toast']['m'].split(':')[0], (s.get('error') or '').split(':')[0])
            else: same(tag + ' error', w['toast']['m'], s.get('error'))
            continue
        if not same(tag + ' ok', True, s.get('ok')): print('   ', s); continue
        same(tag + ' message', w['toast']['m'], s['message'])
        same(tag + ' count', w['preview'], f"({len(s['rows'])} rows)")
        same(tag + ' rows', w['rows'], s['rows'])
        same(tag + ' dup', w['dup'], s['dup'])

def admin():
    u = 'fx_rsuper'; pw, org = ACC[u]
    W = webrun(u, pw, org, 'web_entry.js', {'page': 'admin', 'cases': CASES}, work, timeout=1200)
    op, cs = session(u, pw, org)
    st, S = call(op, {'action': 'entry_form', 'page': 'admin'}, page='api.php')
    f = S['form']
    same('admin form', W['form'], {k: f[k] for k in ('states', 'zones', 'ros', 'items')})
    for x in W['sync']:
        s = x['state']; z = (f['state_zone'].get(s) or '') if s else ''
        same(f'admin state {s!r}', {'zone': x['zone'], 'ros': x['ros']}, {'zone': z if z in f['zones'] else '', 'ros': (f['state_ro'].get(s) or []) if s else f['ros']})
    same('admin suggestions', W['lists'], S['lists'])
    E = S['edit']; cur = lambda a, v: a + [v] if v and v not in a else a
    for x in W['edit']:
        r = x['row']
        same(f'editor {r}', x['opts'], {'state': cur(E['states'], r['state']), 'ro': cur(E['ros'], r['ro']), 'zone': cur(E['zones'], r['zone']), 'item': cur(E['items'], r['item']),
                                         'orderStatus': E['order_status'], 'paymentStatus': E['payment_status']})
    same('bulk bar', W['bulk'], S['bulk'])
    same('target scopes', W['scope'], S['scope'])
    same('new user roles', W['new_roles'], S['new_roles'])
    same('roles', W['roles'], S['roles'])
    same('columns', W['cols'], S['cols'])
    for tb in W['tables']:
        fj = json.dumps({k: tb['f'].get(k, []) for k in ('m', 'z', 's', 'r', 'i', 'os', 'ps')} | {'q': tb['f'].get('q', '')})
        st, v = call(op, {'action': 'admin_view', 'f': fj, 'limit': '1000000000'}, page='api.php')
        tag = f"all entries {tb['f']}"
        same(tag + ' count', tb['count'], v['count_text'])
        same(tag + ' month', tb['month'], v['month_label'])
        same(tag + ' head', tb['head'], [c['label'] for c in v['cols']])
        same(tag + ' n', len(tb['rows']), len(v['rows']))
        same(tag + ' ids', [r['id'] for r in tb['rows']], v['ids'])
        bad = [i for i, (a, b) in enumerate(zip(tb['rows'], v['rows'])) if a != {'id': b['id'], 'notes': b['notes'], 'cells': [norm(c) for c in b['cells']]}]
        if bad: same(tag + f' rows ({len(bad)} differ)', tb['rows'][bad[0]], v['rows'][bad[0]])
        else: N['checks'] += 1

entry()
admin()
print(f"{N['checks']} comparisons, {N['diff']} differences")
sys.exit(1 if N['diff'] else 0)
