#!/usr/bin/env python3
"""ro_compare: the RO Report's view (orders.php ro_report&view=1) and Excel (ro_report_xlsx) against the web's own drawRoReport / rrDownload, for several
roles, filters and date ranges, on the local dev portal. macOS only. Exit code 0 = identical."""
import http.cookiejar, json, os, re, subprocess, sys, tempfile, urllib.parse, urllib.request, zipfile
SA_PASS = os.environ.get('SA_PASS', 'Admin#12345')   # superadmin's dev password: the kit's, unless SA_PASS says otherwise (docs/TEST-ACCOUNTS.md)
HERE = os.path.dirname(os.path.abspath(__file__)); SITE = os.path.normpath(os.path.join(HERE, '..', '..', 'site')); BASE = 'http://127.0.0.1:8100/'
USERS = [('superadmin', SA_PASS, 'rohan'), ('rohan_c1', 'Rohan#12345', 'rohan'), ('hpcl_c1', 'Hpcl#12345', 'hpcl'), ('fx_hsuper', 'Fixture#2026', 'hpcl')]

def session(u, p, org):
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    j = json.loads(op.open(urllib.request.Request(BASE + 'auth.php', data=json.dumps({'action': 'login', 'username': u, 'password': p, 'org': org}).encode(), headers={'Content-Type': 'application/json'})).read())
    return op, j

def get(op, q):
    try:
        r = op.open(BASE + 'orders.php?' + urllib.parse.urlencode(q)); return r.status, r.headers, r.read()
    except urllib.error.HTTPError as e: return e.code, e.headers, e.read()

def widths(path):
    z = zipfile.ZipFile(path); out = {}
    wb = z.read('xl/workbook.xml').decode()
    names = re.findall(r'<sheet [^>]*name="([^"]*)"', wb)
    for i, n in enumerate(names, 1):
        x = z.read(f'xl/worksheets/sheet{i}.xml').decode()
        out[n] = [float(w) for w in re.findall(r'<col [^>]*width="([^"]+)"', x)]
    return out

def main():
    work = tempfile.mkdtemp(prefix='ro_compare_'); cases = []; srv = {}; n = 0
    for u, p, org in USERS:
        op, me = session(u, p, org)
        kind = 'admin' if me.get('user', {}).get('role') == 'superadmin' else ('hpcl' if org == 'hpcl' else 'rohan')
        for frm, to in [('', ''), ('2026-12-01', '2026-12-31'), ('2026-12-03', '')]:
            st, _, body = get(op, {'action': 'ro_report', 'from': frm, 'to': to})
            if st != 200: print(u, 'ro_report', st); continue
            D = json.loads(body)
            names = [o['username'] for g in D['groups'] for o in g['officers']][:3]
            zones = json.loads(get(op, {'action': 'ro_report', 'from': frm, 'to': to, 'view': '1'})[2])['view']['zones']
            for f_org in ['', 'rohan', 'hpcl']:
                for zone in [''] + zones[:2]:
                    for q in ['', 'bhopal', 're-ord-0024', 'zzz-none', ' FX ']:
                        n += 1; cid = f'c{n}'
                        st, _, b = get(op, {'action': 'ro_report', 'from': frm, 'to': to, 'view': '1', 'org': f_org, 'zone': zone, 'q': q}); srv[cid + 'v'] = json.loads(b)['view']
                        cases.append({'id': cid + 'v', 'D': D, 'kind': kind, 'org': f_org, 'zone': zone, 'q': q, 'mode': 'view'})
                        if q in ('', 'bhopal', 'zzz-none') and zone in ('',) + tuple(zones[:1]):
                            st, h, b = get(op, {'action': 'ro_report_xlsx', 'from': frm, 'to': to, 'org': f_org, 'zone': zone, 'q': q})
                            path = os.path.join(work, cid + 'x.srv.xlsx')
                            if st == 200: open(path, 'wb').write(b)
                            srv[cid + 'x'] = {'status': st, 'name': (re.search(r'filename="([^"]*)"', h.get('Content-Disposition', '')) or [None, None])[1], 'path': path, 'error': None if st == 200 else json.loads(b).get('error')}
                            cases.append({'id': cid + 'x', 'D': D, 'kind': kind, 'org': f_org, 'zone': zone, 'q': q, 'mode': 'xlsx', 'out': os.path.join(work, cid + 'x.web.xlsx')})
            for only in names:
                n += 1; cid = f'c{n}'
                st, h, b = get(op, {'action': 'ro_report_xlsx', 'from': frm, 'to': to, 'only': only})
                path = os.path.join(work, cid + 'x.srv.xlsx'); open(path, 'wb').write(b)
                srv[cid + 'x'] = {'status': st, 'name': (re.search(r'filename="([^"]*)"', h.get('Content-Disposition', '')) or [None, None])[1], 'path': path, 'error': None}
                cases.append({'id': cid + 'x', 'D': D, 'kind': kind, 'only': only, 'mode': 'xlsx', 'out': os.path.join(work, cid + 'x.web.xlsx')})
    json.dump(cases, open(os.path.join(work, 'cases.json'), 'w'))
    w = subprocess.run(['osascript', '-l', 'JavaScript', os.path.join(HERE, 'ro_web.js'), SITE, os.path.join(work, 'cases.json')], capture_output=True, text=True)
    if w.returncode: print(w.stderr); return 2
    web = {r['id']: r for r in json.loads(w.stdout)}
    files = [c['out'] for c in cases if c['mode'] == 'xlsx' and os.path.exists(c['out'])] + [s['path'] for s in srv.values() if isinstance(s, dict) and s.get('path') and os.path.exists(s['path'])]
    json.dump(files, open(os.path.join(work, 'files.json'), 'w'))
    rd = {x['file']: x for x in json.loads(subprocess.run(['osascript', '-l', 'JavaScript', os.path.join(HERE, 'read_all.js'), SITE, os.path.join(work, 'files.json')], capture_output=True, text=True).stdout)}
    bad = 0; views = xl = 0
    for c in cases:
        cid = c['id']; wv = web[cid]; sv = srv[cid]
        if c['mode'] == 'view':
            views += 1
            got = {'zones': sv['zones'], 'all': sv['cards'], 'noTeam': [g['label'] for g in sv['no_team']],
                   'groups': [{'username': g['username'], 'officers': [o['username'] for o in g['officers']], 'T': {k: v for k, v in g['team_totals'].items() if k != 'done_pct'}} for g in sv['groups']]}
            if wv.get('view') != got: bad += 1; print('VIEW DIFF', cid, c['org'], c['zone'], c['q'], '\n web', json.dumps(wv.get('view'))[:400], '\n srv', json.dumps(got)[:400])
        else:
            xl += 1
            if wv.get('toast'):
                if sv['status'] != 404 or sv['error'] != wv['toast']: bad += 1; print('XLSX nothing DIFF', cid, wv['toast'], sv)
                continue
            if sv['status'] != 200 or sv['name'] != wv.get('name'): bad += 1; print('XLSX name DIFF', cid, wv.get('name'), sv); continue
            a, b = rd.get(c['out']), rd.get(sv['path'])
            if not a or not b or a['names'] != b['names'] or a['sheets'] != b['sheets']:
                bad += 1; print('XLSX cells DIFF', cid)
                for nm in (a or {}).get('names', []):
                    if a['sheets'][nm] != (b or {}).get('sheets', {}).get(nm):
                        for i, (r1, r2) in enumerate(zip(a['sheets'][nm], b['sheets'].get(nm, []))):
                            if r1 != r2: print('  ', nm, 'row', i, '\n   web', r1, '\n   srv', r2); break
                continue
            if widths(c['out']) != widths(sv['path']): bad += 1; print('XLSX widths DIFF', cid)
    print(f'views {views}, Excel files {xl}, differences {bad}; files in {work}')
    return 1 if bad else 0

if __name__ == '__main__': sys.exit(main())
