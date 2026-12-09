#!/usr/bin/env python3
"""dash_compare: the Dashboard and Raw Data, web against server (macOS, local dev portal only).
The web page (WebKit, webrun, web_dash.js) draws the dashboard for each filter case; the server answers dash_view, raw_view, outlet_dive, dash_csv,
exec_html and dash_report (+ orders.php dash_pending_xlsx) for the same account and filters. Every figure, label, chart series, table cell, CSV and
Excel cell (value, number format), column width, auto filter and file name must be the same. Hidden-column cases run the server's code on the same rows
(server_dash.php) as the web page with those columns removed. Nothing is saved.
usage: dash_compare.py [--users fx_rsuper,fx_hsuper,...] [--quick]   exit 0 = identical"""
import argparse, base64, html, io, json, os, re, subprocess, sys, tempfile, zipfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import session, call, webrun, HERE
SITE = os.path.normpath(os.path.join(HERE, '..', '..', 'site'))
SA_PASS = os.environ.get('SA_PASS', 'Admin#12345')
ACC = {'fx_rsuper': ('Fixture#2026', 'rohan'), 'fx_hsuper': ('Fixture#2026', 'hpcl'), 'rohan_c1': ('Rohan#12345', 'rohan'), 'hpcl_c1': ('Hpcl#12345', 'hpcl'),
       'fx_rohan_ro': ('Fixture#2026', 'rohan'), '41000048': ('Fixture#2026', 'sap'), 'superadmin': (SA_PASS, 'rohan')}
ap = argparse.ArgumentParser(); ap.add_argument('--users', default='fx_rsuper,fx_hsuper,rohan_c1,hpcl_c1,fx_rohan_ro,41000048'); ap.add_argument('--quick', action='store_true')
A = ap.parse_args()
work = tempfile.mkdtemp(prefix='dash_compare_')
N = {'checks': 0, 'diff': 0}
def same(what, w, s):
    N['checks'] += 1
    if w == s: return True
    N['diff'] += 1
    if N['diff'] <= 80: print(f'DIFF {what}\n   web    {json.dumps(w, ensure_ascii=False)[:700]}\n   server {json.dumps(s, ensure_ascii=False)[:700]}')
    return False
norm = lambda s: None if s is None else re.sub(r'\s+', ' ', s).strip()

# ── an .xlsx read back: sheets -> cells (value, number format of numbers), column widths, auto filter ──
BUILTIN = {0: 'General', 1: '0', 2: '0.00', 3: '#,##0', 4: '#,##0.00', 9: '0%', 10: '0.00%', 11: '0.00E+00', 12: '# ?/?', 13: '# ??/??', 14: 'm/d/yy', 22: 'm/d/yy h:mm', 49: '@'}
STAMP = re.compile(r'^Generated \d\d-[A-Z][a-z]{2}-\d{4} \d\d:\d\d')
def xlsx(b64):
    z = zipfile.ZipFile(io.BytesIO(base64.b64decode(b64)))
    rd = lambda n: z.read(n).decode('utf-8')
    un = lambda s: html.unescape(s)
    sst = [un(''.join(re.findall(r'<t[^>]*>(.*?)</t>', si, re.S))) for si in re.findall(r'<si>(.*?)</si>', rd('xl/sharedStrings.xml'), re.S)] if 'xl/sharedStrings.xml' in z.namelist() else []
    st = rd('xl/styles.xml'); fm = dict(BUILTIN)
    for i, c in re.findall(r'<numFmt numFmtId="(\d+)" formatCode="([^"]*)"', st): fm[int(i)] = un(c)
    xfs = [int(x) for x in re.findall(r'<xf [^>]*numFmtId="(\d+)"', (re.search(r'<cellXfs[^>]*>(.*?)</cellXfs>', st, re.S) or [None, ''])[1])]
    wb = rd('xl/workbook.xml'); rels = rd('xl/_rels/workbook.xml.rels')
    tgt = dict(re.findall(r'<Relationship [^>]*Id="([^"]+)"[^>]*Target="([^"]+)"', rels)); tgt.update({a: b for b, a in re.findall(r'<Relationship [^>]*Target="([^"]+)"[^>]*Id="([^"]+)"', rels)})
    out = []
    for name, rid in re.findall(r'<sheet [^>]*name="([^"]*)"[^>]*r:id="([^"]+)"', wb):
        x = rd('xl/' + tgt[rid].lstrip('/').replace('xl/', ''))
        cells = {}
        for attrs, body in re.findall(r'<c ([^>]*?)(?:/>|>(.*?)</c>)', x, re.S):
            ref = re.search(r'r="([A-Z]+\d+)"', attrs).group(1); t = (re.search(r'\bt="(\w+)"', attrs) or [None, 'n'])[1]; s = int((re.search(r'\bs="(\d+)"', attrs) or [None, 0])[1])
            v = re.search(r'<v>(.*?)</v>', body or '', re.S); v = un(v.group(1)) if v else None
            if t == 's': val = sst[int(v)]
            elif t == 'inlineStr': val = un(''.join(re.findall(r'<t[^>]*>(.*?)</t>', body, re.S)))
            elif t == 'str': val = v if v is not None else ''
            elif t == 'b': val = v == '1'
            elif t == 'e': val = '#ERR'
            else:
                if v is None: continue
                val = float(v)
            if isinstance(val, str): val = STAMP.sub('Generated <stamp>', val)
            cells[ref] = [val, fm.get(xfs[s], '?') if t == 'n' and s < len(xfs) else None] if t == 'n' else [val]
            if t == 'n' and cells[ref][1] == 'General': cells[ref][1] = None
        cols = [(int(a), int(b), round(float(w), 6)) for a, b, w in re.findall(r'<col [^>]*min="(\d+)"[^>]*max="(\d+)"[^>]*width="([^"]+)"', x)]
        af = re.search(r'<autoFilter [^>]*ref="([^"]+)"', x)
        out.append({'name': html.unescape(name), 'cells': cells, 'cols': cols, 'filter': af.group(1) if af else None})
    return out
def same_xlsx(what, w, s):
    if 'error' in w or 'error' in s: return same(what, w.get('error'), s.get('error'))
    same(what + ' file name', w['name'], s['name'])
    W, S = xlsx(w['b64']), xlsx(s['b64'])
    same(what + ' sheets', [x['name'] for x in W], [x['name'] for x in S])
    for a, b in zip(W, S):
        same(f"{what} [{a['name']}] widths", a['cols'], b['cols']); same(f"{what} [{a['name']}] filter", a['filter'], b['filter'])
        if a['cells'] != b['cells']:
            keys = [k for k in sorted(set(a['cells']) | set(b['cells']), key=lambda r: (int(re.sub(r'\D', '', r)), r)) if a['cells'].get(k) != b['cells'].get(k)]
            same(f"{what} [{a['name']}] cells ({len(keys)} differ, first {keys[:3]})", {k: a['cells'].get(k) for k in keys[:6]}, {k: b['cells'].get(k) for k in keys[:6]})
        else: N['checks'] += 1

# ── the web's texts, built from the server's answers ──
def metrics(v): return [{'label': norm(m['label'] + (' ' + m['badge']['text'] if m['badge'] else '')), 'value': m['value'], 'sub': norm(m['sub'] + (' ' + m['vs'] if m['vs'] else ''))} for m in v['metrics']]
def mom(v):
    m = v['mom']
    if m is None: return None
    return {'head': f"Month-over-month changes ({m['count']})", 'alerts': [norm(('▲' if a['dir'] > 0 else '▼' if a['dir'] < 0 else '—') + f" {a['state']} {a['prev']} → {a['cur']} {a['change']}") for a in m['alerts']]}
def targets(v): return None if v['targets'] is None else [{'text': norm(t['scope'] + ' ' + t['text']), 'width': f"{t['pct']}%"} for t in v['targets']]
def heat(v):
    h = v['heatmap']
    rgb = lambda c: f'rgb({int(c[1:3], 16)}, {int(c[3:5], 16)}, {int(c[5:7], 16)})'   # the browser writes a colour as rgb()
    return {'head': ['State'] + [m['label'] for m in h['months']] + ['Total'], 'rows': [{'cells': [r['state']] + [c['text'] for c in r['cells']] + [r['total']], 'bg': [rgb(c['bg']) for c in r['cells']], 'title': [c['title'] for c in r['cells']]} for r in h['rows']]}
def top(v): return {'count': v['top']['count_text'], 'rows': [[norm(x) for x in [str(r['rank']), r['outlet'], r['state'], r['district'], r['ro'], r['sales_area'], r['ea'], r['vol']]] for r in v['top']['rows']]}
def raw_web(r, v):
    dash_rows = r['shown'] + (1 if r['more_text'] else 0)
    return {'head': [c['label'] for c in r['cols']], 'arrow': [(r['dir'] if c['key'] == r['sort'] else 0) for c in r['cols']], 'rows': [[norm(x) for x in row['cells']] for row in r['rows']],
            'more': r['more_text'], 'count': r['count_text'], 'month': r['month_label'], 'dash_count': v['raw_count_text'], 'dash_rows': dash_rows}
def dive_web(d):
    if not d.get('found'): return None
    return {'title': d['title'], 'meta': norm(d['meta']), 'cards': [c['label'] + c['value'] for c in d['cards']], 'months': [{'text': m['label'] + ' ' + m['value'], 'width': f"{m['pct']}%"} for m in d['months']], 'rows': [[norm(x) for x in r] for r in d['rows']]}
def nums(x):   # chart numbers: the web's are JavaScript numbers (whole numbers come back as ints)
    return [None if v is None else (int(v) if isinstance(v, float) and v.is_integer() else v) for v in x]
def charts(c):
    c = json.loads(json.dumps(c))
    for k in ('state', 'product', 'ro', 'trend'): c[k]['data'] = nums(c[k]['data'])
    for k in ('cumulative', 'product_daily'):
        for s in c[k]['series']: s['data'] = nums(s['data'])
    c['ro'].pop('names', None)
    return c

def compare(u, case, w, s, raws, dives, dcsv, rcsv, exec_parsed, reports):
    tag = f"{u} {case['id']} {json.dumps(case['f'], ensure_ascii=False)}"
    f = s['filters']
    if not set(case.get('hide') or []) & {'zone', 'state', 'ro', 'item'}:   # (with those hidden the test page had already seen the full rows: its lists are longer)
     same(tag + ' filters', w['filters'], {k: f[k] for k in ('months', 'zones', 'states', 'ros', 'items', 'order_status', 'payment_status')} | {'selected': {k: f['selected'][k] for k in ('m', 'z', 's', 'r', 'i', 'os', 'ps')}})
    same(tag + ' cards', w['metrics'], metrics(s))
    same(tag + ' month-over-month', w['mom'], mom(s))
    same(tag + ' target bars', w['targets'], targets(s))
    wc = charts(w['charts']); sc = charts(s['charts'])
    for k in wc: same(f'{tag} chart {k}', wc[k], sc[k])
    same(tag + ' heatmap', w['heatmap'], heat(s))
    same(tag + ' top outlets', w['top'], top(s))
    for i, (wr, sr) in enumerate(zip(w['raw'], raws)):
        same(f'{tag} raw table #{i}', wr, raw_web(sr, s))
    for wd, sd in zip(w['dives'], dives): same(f'{tag} outlet details', wd, dive_web(sd))
    if dcsv is not None:
        for nm, wx, sx in (('dashboard csv', w['dash_csv'], dcsv), ('raw csv', w['raw_csv'], rcsv)):
            same(f'{tag} {nm} (BOM)', True, sx[0].startswith('\ufeff')); same(f'{tag} {nm}', wx['text'], sx[0].lstrip('\ufeff'))
    if exec_parsed is not None: same(tag + ' executive summary', w['exec'], exec_parsed)
    for k, wr in w['reports'].items(): same_xlsx(f'{tag} report {k}', wr, reports[k])

ALL_REPORTS = [['mtd', None], ['item', 'HP DEF - 1X20L'], ['item', 'TATA MOTORS HP GENUINE DEF 20L'], ['outlets', None], ['proj', None], ['transit', None], ['delivered', None], ['pending', None],
               ['targets', None], ['mom', None], ['daily', None], ['state', None], ['product', None], ['productDaily', None], ['ro', None], ['trend', None], ['heatmap', None], ['top', None], ['data', None], ['full', None]]
SORTS = [{'col': 'vol'}, {'col': 'vol'}, {'col': 'outlet'}, {'col': 'invoiceAmount'}, {'more': 500}, {'col': 'ea'}, {'col': 'date'}, {'col': 'state'}, {'more': 1e9}]
def raw_params(sorts):
    out = [('date', -1, 300)]; col, d, lim = 'date', -1, 300
    for s in sorts:
        if s.get('col'):
            if s['col'] == col: d = -d
            else: col, d = s['col'], 1
        if s.get('more'): lim = int(min(lim + s['more'], 10**9))
        out.append((col, d, lim))
    return out

def cases_for(u, v0, sup):
    ms = [m['value'] for m in v0['filters']['months']]
    F = [{}, {'m': ms[:1]}, {'m': ms[1:2]}, {'m': ms[2:3]}, {'m': ms[:2]}, {'m': ms[-1:]}, {'z': ['Central Zone']}, {'z': ['Central Zone'], 's': ['Madhya Pradesh']}, {'s': ['Uttar Pradesh'], 'r': ['AGRA RET RO', 'KANPUR RET RO']},
         {'z': ['East Central Zone'], 's': ['Madhya Pradesh']}, {'i': ['HP DEF - 1X20L']}, {'i': ['TATA MOTORS HP GENUINE DEF 20L'], 'm': ms[2:3]}, {'q': 'bhopal'}, {'q': 'zzzz-none'}, {'q': '  Ret '},
         {'m': ms[2:3], 'z': ['Central Zone'], 'q': 'a'}, {'m': ['1999-01']}, {'z': ['North Central Retail'], 'm': ms[1:3], 'i': ['HP DEF - 1X20L', 'TATA MOTORS HP GENUINE DEF 20L']}]
    if sup: F += [{'os': ['Delivered']}, {'ps': ['---']}, {'m': ms[:1], 'os': ['In transit', 'Delivered']}, {'ps': ['Awaiting payment receipt'], 'z': ['Central Zone']}]
    if A.quick: F = F[:4]
    out = []
    for i, f in enumerate(F):
        c = {'id': f'c{i}', 'f': {'m': [], 'z': [], 's': [], 'r': [], 'i': [], 'os': [], 'ps': [], 'q': ''} | f, 'sorts': SORTS if i in (0, 2, 12) else ([{'col': 'outlet'}] if i % 3 == 0 else []),
             'csv': i < 8 or i % 2 == 0, 'exec': True,
             'reports': ALL_REPORTS if i in (0, 2) else ([r for r in ALL_REPORTS if r[0] in ('mtd', 'item', 'full', 'data', 'top', 'proj', 'targets', 'mom', 'heatmap')] if i % 4 == 1 else [['mtd', None], ['data', None]])}
        out.append(c)
    return out

def run_user(u):
    pw, org = ACC[u]
    op, cs = session(u, pw, org)
    def get(q, raw=False):
        st, j, *h = call(op, q, page='api.php', raw=True)
        return st, j, h[0] if h else None
    st, b, h = get({'action': 'dash_view'})
    v0 = json.loads(b); sup = v0['filters']['order_status'] is not None
    cases = cases_for(u, v0, sup)
    S = []
    for c in cases:
        fj = json.dumps(c['f'], ensure_ascii=False)
        v = json.loads(get({'action': 'dash_view', 'f': fj})[1])
        raws = [json.loads(get({'action': 'raw_view', 'f': fj, 'sort': s_, 'dir': d_, 'limit': l_})[1]) for s_, d_, l_ in raw_params(c['sorts'])]
        names = [r['outlet'] for r in v['top']['rows'][:2]] + ['zzz no such outlet']
        c['dives'] = names
        dives = [json.loads(get({'action': 'outlet_dive', 'name': n})[1]) for n in names]
        dcsv = rcsv = None
        if c['csv']:
            dcsv = (get({'action': 'dash_csv', 'kind': 'dashboard', 'f': fj})[1].decode('utf-8'),); rcsv = (get({'action': 'dash_csv', 'kind': 'raw', 'f': fj})[1].decode('utf-8'),)
        ex = json.loads(get({'action': 'exec_html', 'f': fj})[1])['html']
        reps = {}
        for k, a in c['reports']:
            if k == 'pending': st, b, h = call(op, {'action': 'dash_pending_xlsx'}, raw=True)
            else: st, b, h = get({'action': 'dash_report', 'key': k, 'arg': a or '', 'f': fj})
            reps[k + (':' + a if a else '')] = {'name': re.search(r'filename="([^"]*)"', h.get('Content-Disposition', '')).group(1), 'b64': base64.b64encode(b).decode()} if st == 200 else {'error': json.loads(b).get('error')}
        S.append((v, raws, dives, dcsv, rcsv, ex, reps))
    W = webrun(u, pw, org, 'web_dash.js', {'cases': cases, 'execParse': [x[5] for x in S]}, work, timeout=1800)
    parsed = W[-1]['list']
    for c, w, s, ep in zip(cases, W, S, parsed):
        compare(u, c, w, s[0], s[1], s[2], s[3], s[4], ep, s[6])
    return op, v0

def run_hidden():
    """hidden columns: the server's code (server_dash.php) on fx_rsuper's rows without those fields, the web page with the same rows and hidden_cols"""
    pw, org = ACC['fx_rsuper']; op, cs = session('fx_rsuper', pw, org)
    st, j = call(op, {'action': 'sales'}, page='api.php'); st, t = call(op, {'action': 'get_targets'}, page='api.php')
    st, me = call(op, {}, {'action': 'login', 'username': 'fx_rsuper', 'password': pw, 'org': org}, None, page='auth.php')   # the user the web page gets
    me = me['user']
    HIDES = [['invoiceAmount', 'paymentStatus'], ['district', 'roCode', 'salesArea'], ['state'], ['outlet'], ['vol']]
    months = sorted({d['month'] for d in j['data']}, reverse=True)
    cases = []
    for i, hide in enumerate(HIDES):
        for k, f in enumerate([{}, {'m': months[:1]}, {'q': 'bhopal'}]):
            cases.append({'id': f'h{i}{k}', 'hide': hide, 'f': {'m': [], 'z': [], 's': [], 'r': [], 'i': [], 'os': [], 'ps': [], 'q': ''} | f, 'sorts': [{'col': 'outlet'}, {'col': 'vol'}] if k == 0 else [],
                          'csv': True, 'exec': True, 'reports': [['mtd', None], ['data', None], ['full', None], ['top', None]] if k < 2 else [['state', None]]})
    srv = []
    for c in cases:
        data = [{kk: vv for kk, vv in d.items() if kk not in c['hide']} for d in j['data']]
        inp = {'payload': {'data': data, 'orders': j['orders'], 'rev': j['rev']}, 'me': dict(me, hidden_cols=c['hide']), 'targets': t['targets'],
               'cases': [{'id': c['id'], 'f': c['f'], 'raw': raw_params(c['sorts']), 'dives': ['zzz no such outlet'], 'csv': True, 'exec': True, 'reports': c['reports']}]}
        p = os.path.join(work, c['id'] + '.in.json'); json.dump(inp, open(p, 'w'))
        r = subprocess.run(['php', '-d', 'memory_limit=1G', os.path.join(HERE, 'server_dash.php'), SITE, p], capture_output=True, text=True)
        if r.returncode: raise RuntimeError(r.stderr[:2000] + r.stdout[:2000])
        o = json.loads(r.stdout)[0]
        top2 = [x['outlet'] for x in o['view']['top']['rows'][:2]]
        if top2:   # the details of the top outlets too
            inp['cases'][0]['dives'] = top2 + ['zzz no such outlet']; json.dump(inp, open(p, 'w'))
            o = json.loads(subprocess.run(['php', '-d', 'memory_limit=1G', os.path.join(HERE, 'server_dash.php'), SITE, p], capture_output=True, text=True).stdout)[0]
        c['dives'] = inp['cases'][0]['dives']
        srv.append(o)
    W = webrun('fx_rsuper', pw, org, 'web_dash.js', {'cases': cases, 'execParse': [o['exec'] for o in srv]}, work, timeout=1800)
    parsed = W[-1]['list']
    for c, w, o, ep in zip(cases, W, srv, parsed):
        compare('fx_rsuper hide=' + ','.join(c['hide']), c, w, o['view'], o['raw'], o['dives'], o.get('dash_csv'), o.get('raw_csv'), ep, o['reports'])

for u in A.users.split(','):
    if u == 'hidden': run_hidden(); continue
    run_user(u)
    print(f'{u}: {N["checks"]} checks so far, {N["diff"]} differences', flush=True)
if 'hidden' not in A.users.split(',') and not A.quick: run_hidden()
print(f'dash_compare: {N["checks"]} comparisons, {N["diff"]} differences')
sys.exit(1 if N['diff'] else 0)
