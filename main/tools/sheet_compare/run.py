#!/usr/bin/env python3
"""sheet_compare: does the server read an uploaded sheet exactly as the web does? (site/app-sheet.php vs the web's SheetJS + orders.js sapuRead)
Run it after ANY change to app-sheet.php, xlsx.mini.min.js or the reading functions of orders.js.

  python3 main/tools/sheet_compare/run.py                 # hand-made cases + 300 random workbooks and CSV files
  python3 main/tools/sheet_compare/run.py --random 2000 --seed 5 [--real]   (--real: also the bulk-order template the dev portal makes)
  python3 main/tools/sheet_compare/run.py --files a.xlsx b.csv            # also these files (e.g. a real outlet sheet)
macOS only (JavaScriptCore). Exit code 0 = every file read the same way (cells and SAP rows)."""
import argparse, json, os, random, subprocess, sys, tempfile, urllib.request, http.cookiejar
HERE = os.path.dirname(os.path.abspath(__file__)); SITE = os.path.normpath(os.path.join(HERE, '..', '..', 'site'))

def rnd_value(R):
    k = R.random()
    if k < 0.12: return None
    if k < 0.40: return R.choice([41000000 + R.randint(0, 99999), R.randint(-5, 5), R.random() * 1e6, 0.1 + 0.2, 1e21, 123456789012345678, -0.0, 1e-7, 462021, 9425188747])
    if k < 0.45: return R.choice([True, False])
    pool = ['SAP_CODE', 'NAME', 'REGIONAL_OFFICE_NAME', 'BHOPAL RET RO', 'Plot 7, Sector 3', 'a "quoted" text', 'line\nbreak', 'tab\there', '  padded  ', 'राम पंप', 'café – “x”',
            '<b>&amp;</b>', '_x000D_', '0755-2345678', '00123', '1,234', '50%', '$5', '(7)', 'TRUE', 'false', '=1+2', '="007"', 'NA', '-', '', ' ', '2026-12-01', '1/2/2026', 'ID', 'sep=;', '#N/A']
    return R.choice(pool) if R.random() < 0.8 else ''.join(R.choice('abcXYZ019 ,;|"\'-_/\\.%$()') for _ in range(R.randint(1, 12)))

def rnd_aoa(R):
    rows = [['SAP_CODE', 'NAME', 'REGIONAL_OFFICE_NAME', 'ADD_LN_1', 'TELE_NUM', 'PINCODE']] if R.random() < 0.7 else []
    for _ in range(R.randint(0, 25)): rows.append([rnd_value(R) for _ in range(R.randint(0, 9))])
    if R.random() < 0.3: rows = [[None] * R.randint(0, 3)] * R.randint(0, 4) + rows
    return rows or [[None]]

def csv_text(R, aoa):
    sep = R.choice([',', ';', '\t', '|'])
    def cell(v):
        if v is None: return ''
        s = ('TRUE' if v else 'FALSE') if isinstance(v, bool) else (repr(v) if isinstance(v, float) else str(v))
        return '"' + s.replace('"', '""') + '"' if (sep in s or '"' in s or '\n' in s or R.random() < 0.2) else s
    nl = R.choice(['\n', '\r\n', '\r'])
    return (('sep=' + sep + '\r\n') if R.random() < 0.1 else '') + nl.join(sep.join(cell(v) for v in r) for r in aoa) + (nl if R.random() < 0.5 else '')

def bulk_template(base):
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    op.open(urllib.request.Request(base + 'auth.php', data=json.dumps({'action': 'login', 'username': 'rohan_c1', 'password': 'Rohan#12345', 'org': 'rohan'}).encode(), headers={'Content-Type': 'application/json'}))
    return op.open(base + 'orders.php?action=bulk_template').read()

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--random', type=int, default=300); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--real', action='store_true')
    ap.add_argument('--base', default='http://127.0.0.1:8100/'); ap.add_argument('--files', nargs='*', default=[])
    a = ap.parse_args()
    if sys.platform != 'darwin': sys.exit('macOS only')
    work = tempfile.mkdtemp(prefix='sheet_compare_'); R = random.Random(a.seed)
    files = json.loads(subprocess.run([sys.executable, os.path.join(HERE, 'make_corpus.py'), os.path.join(work, 'corpus'), os.path.join(SITE, 'mis-data', 'template.xlsx'), *a.files], capture_output=True, text=True, check=True).stdout)
    specs = []
    for i in range(a.random):
        aoa = rnd_aoa(R)
        specs.append({'path': os.path.join(work, 'r%04d.xlsx' % i), 'aoa': aoa, 'sst': R.random() < 0.5})
        p = os.path.join(work, 'r%04d.csv' % i)
        t = csv_text(R, aoa); open(p, 'wb').write((b'\xef\xbb\xbf' if R.random() < 0.3 else b'') + t.encode('utf-8'))
        files.append(p)
    json.dump(specs, open(os.path.join(work, 'specs.json'), 'w'))
    subprocess.run(['osascript', '-l', 'JavaScript', os.path.join(HERE, 'web_write.js'), SITE, os.path.join(work, 'specs.json')], check=True, capture_output=True)
    files += [s['path'] for s in specs]
    if a.real:
        p = os.path.join(work, 'bulk_template.xlsx'); open(p, 'wb').write(bulk_template(a.base)); files.append(p)
    fj = os.path.join(work, 'files.json'); json.dump(files, open(fj, 'w'))
    w = subprocess.run(['osascript', '-l', 'JavaScript', os.path.join(HERE, 'web_sheet.js'), SITE, fj], capture_output=True, text=True)
    s = subprocess.run(['php', os.path.join(HERE, 'server_sheet.php'), SITE, fj], capture_output=True, text=True)
    if w.returncode or s.returncode or s.stderr.strip(): print('runner failed', w.stderr[-1500:], s.stderr[-1500:]); return 2
    open(os.path.join(work, 'web.json'), 'w').write(w.stdout); open(os.path.join(work, 'srv.json'), 'w').write(s.stdout)
    r = subprocess.run([sys.executable, os.path.join(HERE, 'compare.py'), os.path.join(work, 'web.json'), os.path.join(work, 'srv.json')], capture_output=True, text=True)
    print(r.stdout[-4000:]); print('files in', work); return r.returncode

if __name__ == '__main__': sys.exit(main())
