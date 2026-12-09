#!/usr/bin/env python3
"""sheets_compare: reading an uploaded sheet, web against server (macOS, local dev portal only). The web page (WebKit, webrun) makes varied bulk order
and FOC list files with SheetJS and reads them with its own code (bulkRead: the rows it sends; focReadSheet: the rows it lists); the server reads the same
bytes (orders.php bulk with the file, foc_read). Rows and refusal messages must be equal. Includes the server's own bulk order format, filled in.
usage: sheets_compare.py [--seed N] [--n N] [--nfoc N]   exit 0 = identical"""
import argparse, base64, json, os, sys, tempfile
SA_PASS = os.environ.get('SA_PASS', 'Admin#12345')   # superadmin's dev password: the kit's, unless SA_PASS says otherwise (docs/TEST-ACCOUNTS.md)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import session, call, webrun

ap = argparse.ArgumentParser(); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--n', type=int, default=60); ap.add_argument('--nfoc', type=int, default=40)
A = ap.parse_args()
op, csrf = session('superadmin', SA_PASS, 'rohan')
pid = call(op, {'action': 'foc_page'})[1]['cards'][0]['pid']
extra = []
for u, p, org in (('fx_rohan_ro', 'Fixture#2026', 'rohan'), ('superadmin', SA_PASS, 'rohan')):
    o2, _ = session(u, p, org)
    st, by, hd = call(o2, {'action': 'bulk_template'}, raw=True)
    if st == 200: extra.append({'kind': 'bulk', 'name': f'Bulk Order Format ({u}).xlsx', 'b64': base64.b64encode(by).decode()})
work = tempfile.mkdtemp(prefix='sheets_compare_')
web = webrun('superadmin', SA_PASS, 'rohan', 'web_sheets.js', {'seed': A.seed, 'n': A.n, 'nfoc': A.nfoc, 'focPid': pid, 'extra': extra, 'saps': ['41000048', '41000049']}, work)
bad = 0
for w in web:
    by = base64.b64decode(w['b64'])
    if w.get('fail'): bad += 1; print(w['name'], 'web failed:', w['fail']); continue
    if w['kind'] == 'bulk':
        st, j = call(op, {'action': 'bulk'}, {'mode': 'preview'}, csrf, files={'file': (w['name'], by)})
        srv_rows = j.get('rows') if st == 200 else None; srv_err = None if st == 200 else j.get('error')
    else:
        st, j = call(op, {'action': 'foc_read'}, {}, csrf, files={'file': (w['name'], by)})
        srv_rows = j.get('rows') if st == 200 else None; srv_err = None if st == 200 else j.get('error')
    if (w['rows'], w['error']) != (srv_rows, srv_err):
        bad += 1
        print(f"{w['kind']} {w['name']}: web {json.dumps(w['rows'])[:300]} / {w['error']!r}\n   server {json.dumps(srv_rows)[:300]} / {srv_err!r}")
        open(os.path.join(work, w['name']), 'wb').write(by)
print(f'{len(web)} files ({sum(1 for w in web if w["kind"] == "bulk")} bulk, {sum(1 for w in web if w["kind"] == "foc")} FOC), differences {bad}' + (f' (files in {work})' if bad else ''))
sys.exit(1 if bad else 0)
