"""Shared helpers of the admin_compare tools: a cookie session like the web's, JSON calls to orders.php, and webrun (the real web page in WebKit)."""
import http.cookiejar, json, os, subprocess, urllib.parse, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.environ.get('PORTAL_BASE', 'http://127.0.0.1:8100/')

def session(u, p, org):
    """signs in like the web (cookie); returns (opener, csrf)"""
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    j = json.loads(op.open(urllib.request.Request(BASE + 'auth.php', data=json.dumps({'action': 'login', 'username': u, 'password': p, 'org': org}).encode(), headers={'Content-Type': 'application/json'})).read())
    if not j.get('ok'): raise RuntimeError(f'sign-in of {u} failed: {j}')
    return op, j.get('csrf')

def call(op, q, body=None, csrf=None, page='orders.php', raw=False, files=None):
    """GET (body None) or POST JSON (or multipart with files {field: (name, bytes)}); returns (status, json | bytes, headers)"""
    url = BASE + page + '?' + urllib.parse.urlencode(q)
    data = None; h = {}
    if files is not None:
        b = '----admincompare7d1'; parts = []
        for k, v in dict(body or {}, csrf=csrf).items():
            parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode())
        for k, (name, by) in files.items():
            parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{k}"; filename="{name}"\r\nContent-Type: application/octet-stream\r\n\r\n'.encode() + by + b'\r\n')
        data = b''.join(parts) + f'--{b}--\r\n'.encode(); h['Content-Type'] = f'multipart/form-data; boundary={b}'
    elif body is not None:
        data = json.dumps(dict(body, csrf=csrf)).encode(); h['Content-Type'] = 'application/json'
    try:
        r = op.open(urllib.request.Request(url, data=data, headers=h)); st, by, hd = r.status, r.read(), r.headers
    except urllib.error.HTTPError as e:
        st, by, hd = e.code, e.read(), e.headers
    if raw: return st, by, hd
    try: return st, json.loads(by)
    except ValueError: return st, {'_raw': by[:300]}

def webrun_bin():
    """builds webrun (Swift, WebKit) once into .build/"""
    src = os.path.join(HERE, 'webrun.swift'); out = os.path.join(HERE, '.build', 'webrun')
    if not os.path.exists(out) or os.path.getmtime(out) < os.path.getmtime(src):
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run(['swiftc', '-O', '-o', out, src], check=True, capture_output=True)
    return out

def webrun(user, pw, org, script, args, work, timeout=900):
    """runs tools/admin_compare/<script> in the real web page signed in as user; returns main(args)'s result"""
    a = os.path.join(work, script + '.args.json'); o = os.path.join(work, script + '.out.json')
    json.dump(args, open(a, 'w'))
    r = subprocess.run([webrun_bin(), BASE, user, pw, org, os.path.join(HERE, script), a, o, str(timeout)], capture_output=True, text=True)
    if r.returncode: raise RuntimeError(f'webrun {script}: {r.stderr.strip()}')
    return json.load(open(o))
