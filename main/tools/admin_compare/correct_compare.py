#!/usr/bin/env python3
"""correct_compare: the Super Admin's "Edit order & rates" form, web against server (macOS, local dev portal only).
The web's own form (orders.js, in WebKit via webrun) is typed into, action by action; the same actions go through orders.php?action=quote the way the app
sends them (texts + which box was typed in), and every figure, box, note and error the web shows must equal the server's. Also the Save: the web's own checks
or the exact request it sends.
Makes a few pending orders placed by the outlet login (HPCL orders: rate mode) and uses the pending Rohan orders of the dev data (FOC mode).
usage: correct_compare.py [--seed N] [--cases N] [--keep]   exit code 0 = identical"""
import argparse, copy, json, os, random, subprocess, sys, tempfile
SA_PASS = os.environ.get('SA_PASS', 'Admin#12345')   # superadmin's dev password: the kit's, unless SA_PASS says otherwise (docs/TEST-ACCOUNTS.md)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import BASE, session, call, webrun

ap = argparse.ArgumentParser(); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--cases', type=int, default=24); ap.add_argument('--keep', action='store_true')
ap.add_argument('--stock', action='store_true', help='switch stock limits on (random quantities) and change the minimums for the run; put back afterwards')
A = ap.parse_args()
rnd = random.Random(A.seed)

adm, csrf = session('superadmin', SA_PASS, 'rohan')
meta = call(adm, {'action': 'meta'})[1]
items = meta['items']
prods = {p['name']: p for p in meta['products']}
mn = meta['min_order']

# HPCL orders waiting for the Super Admin (rate mode): placed by the outlet login, 2 to 3 lines each
out, ocsrf = session('41000048', 'Fixture#2026', 'sap')
made = []
for k in range(4):
    lines = rnd.sample([i for i in items if prods[i]['per_carton'] == 1], 1) + rnd.sample([i for i in items if prods[i]['per_carton'] > 1], 1)
    body = {'id': 0, 'sap_code': '41000048', 'remarks': f'admin_compare {A.seed}-{k}', 'submit': True,
            'items': [{'item': i, 'ea': (max(mn['ea'], rnd.choice([20, 33, 54, 100, 120, 250])) if prods[i]['per_carton'] == 1 else 4 * max(mn['ctn'], rnd.choice([5, 10, 13])))} for i in lines]}
    st, j = call(out, {'action': 'save'}, body, ocsrf)
    if st != 200: print('could not place an HPCL order:', st, j); sys.exit(2)
    made.append(j['order']['id'])
saved = None
if A.stock:
    saved = {'stock': meta['stock'], 'enabled': meta['stock_enabled'], 'min': meta['min_order']}
    call(adm, {'action': 'set_min_order'}, {'min_ea': rnd.choice([0, 20, 50]), 'min_ctn': rnd.choice([0, 5, 15])}, csrf)
    st, j = call(adm, {'action': 'set_stock'}, {'enabled': True, 'stock': [{'item': i, 'ea': rnd.choice(['', '0', '50', '150', '400', '2000'])} for i in items]}, csrf)
    if st != 200: print('set_stock', st, j); sys.exit(2)
    meta = call(adm, {'action': 'meta'})[1]; mn = meta['min_order']
def put_back():
    if saved is None: return
    call(adm, {'action': 'set_min_order'}, {'min_ea': saved['min']['ea'], 'min_ctn': saved['min']['ctn']}, csrf)
    call(adm, {'action': 'set_stock'}, {'enabled': True, 'stock': [{'item': x['item'], 'ea': '' if x['total'] is None else str(x['total'])} for x in saved['stock']]}, csrf)
    call(adm, {'action': 'set_stock'}, {'enabled': saved['enabled'], 'stock': []}, csrf)
import atexit; atexit.register(put_back)

pend = [o for o in call(adm, {'action': 'list', 'status': 'pending', 'limit': 200})[1]['orders'] if o['can'].get('correct')]
targets = made + [o['id'] for o in pend if o['doc_type'] == 'so'][:8]

def gen_actions(oid):
    o = call(adm, {'action': 'get', 'id': oid})[1]['order']
    n = len(o['items']); rate = o['doc_type'] == 'invoice'; acts = []
    for _ in range(rnd.randint(4, 12)):
        kinds = ['qty', 'qty', 'foc', 'remove', 'add'] + (['rate', 'final', 'gst', 'blur', 'final', 'rate'] if rate else [])
        t = rnd.choice(kinds); row = rnd.randrange(max(1, n))
        if t == 'qty': acts.append({'t': t, 'row': row, 'v': rnd.choice(['', '0', '1', '5', '13', '20', '33', '54', '99', '100', '101', '250', '1200', '7'])})
        elif t == 'foc': acts.append({'t': t, 'row': row, 'v': rnd.choice(['', '0', '3', '6', '14', '25', '007'])})
        elif t == 'rate': acts.append({'t': t, 'row': row, 'v': rnd.choice(['1400', '1400.5', '', '0', 'abc', '12e2', ' 99 ', '372.88', '1399.99', '0.004', '-5'])})
        elif t == 'final': acts.append({'t': t, 'row': row, 'v': rnd.choice(['1652', '1652.4999', '', '440', '0', '1e3', '519.99', '1652.005'])})
        elif t == 'gst': acts.append({'t': t, 'row': row, 'v': rnd.choice(['18', '5', '', '28.5', '101', 'x', '0', '12'])})
        elif t == 'blur': acts.append({'t': t, 'row': row})
        elif t == 'remove':
            if n > 1: acts.append({'t': t, 'row': row}); n -= 1
        elif t == 'add':
            acts.append({'t': t, 'item': rnd.choice(items), 'v': rnd.choice(['5', '20', '33', '60', '100', '13'])}); n += 1
    return acts

cases = [{'id': oid, 'actions': gen_actions(oid)} for oid in targets][:A.cases]
work = tempfile.mkdtemp(prefix='correct_compare_')
web = webrun('superadmin', SA_PASS, 'rohan', 'web_correct.js', {'cases': cases}, work)

# the app's way: texts of the form, sent to quote with the box typed in; the boxes the server works out are taken from its answer
LINE_KEYS = ['qty', 'foc', 'rate', 'final', 'gst', 'vol', 'amount', 'gst_amount', 'list_rate', 'foc_note', 'calc_note', 'over_error', 'min_error', 'ctn_note', 'available', 'manual']
bad = 0; checked = 0
def q(oid, sap, lines):
    st, j = call(adm, {'action': 'quote'}, {'id': oid, 'sap_code': sap, 'items': [{k: L[k] for k in ('item', 'qty', 'foc', 'rate', 'gst', 'final', 'sync', 'gst0')} for L in lines]}, csrf)
    if st != 200: raise RuntimeError(f'quote {st} {j}')
    return j['quote']
def adopt(lines, Q):
    for L, S in zip(lines, Q['lines']):
        L['qty'] = S['qty']; L['rate'] = S['rate']; L['final'] = S['final']; L['gst'] = S['gst']; L['sync'] = None
        if not L['manual']: L['foc'] = None
        L['_shown_foc'] = S['foc']
def redraw(lines):   # renderItemRows: the final rates are drawn again from the rates, the GST % noted
    for L in lines: L['final'] = None; L['gst0'] = L['gst']
def cmp(cid, step, w, Q):
    global bad, checked
    rows = w['rows']
    if len(rows) != len(Q['lines']): bad += 1; print(cid, step, 'line count', len(rows), len(Q['lines'])); return
    for k, (a, b) in enumerate(zip(rows, Q['lines'])):
        if a['item'] != b['item']: bad += 1; print(cid, step, k, 'item', a['item'], b['item']); continue
        for key in LINE_KEYS:
            wa = a[key]; sb = b[key]
            if key == 'rate' and not Q['rates']: continue
            if key in ('final', 'gst') and not Q['rates']: continue
            if key == 'gst_amount' and not Q['rates']: continue
            if key == 'list_rate' and Q['rates']: continue
            if key == 'available' and not Q['stock_on']: sb = sb or ''
            checked += 1
            if wa != sb: bad += 1; print(f'{cid} step {step} line {k} {key}: web {wa!r} server {sb!r}')
    for key in ('ea', 'foc', 'vol', 'amount', 'gst'):
        if key == 'gst' and not Q['rates']: continue
        checked += 1
        if w['totals'][key] != Q['totals'][key]: bad += 1; print(f'{cid} step {step} total {key}: web {w["totals"][key]!r} server {Q["totals"][key]!r}')
    checked += 1
    if sorted(w['free']) != sorted(Q['free_items']): bad += 1; print(cid, step, 'free items', w['free'], Q['free_items'])

for c, w in zip(cases, web):
    cid = f"order {c['id']}"
    if w.get('error'): bad += 1; print(cid, 'web error', w['error']); continue
    st, j = call(adm, {'action': 'quote'}, {'id': c['id'], 'open': True}, csrf)
    Q = j['quote']; sap = Q['sap_code']
    lines = [{'item': S['item'], 'qty': S['qty'], 'foc': S['foc'] if S['manual'] else None, 'manual': S['manual'], 'rate': S['rate'], 'gst': S['gst'], 'final': S['final'], 'sync': None, 'gst0': S['gst']} for S in Q['lines']]
    w0 = w['open']
    for k, S in enumerate(Q['lines']): S['manual'] = lines[k]['manual']
    cmp(cid, 'open', w0, Q)
    for step, (a, ws, ok) in enumerate(zip(c['actions'], w['snaps'], w['added'])):
        if ok:
            t = a['t']
            if t in ('qty', 'foc', 'rate', 'final', 'gst'):
                L = lines[a['row']]; L[t] = a['v']
                if t == 'foc': L['manual'] = True
                if t in ('rate', 'final', 'gst'): L['sync'] = t
            elif t == 'blur': lines[a['row']]['sync'] = 'blur'
            elif t == 'remove': del lines[a['row']]; redraw(lines)
            elif t == 'add': lines.append({'item': a['item'], 'qty': a['v'], 'foc': None, 'manual': False, 'rate': None, 'gst': None, 'final': None, 'sync': None, 'gst0': None}); redraw(lines)
        Q = q(c['id'], sap, lines)
        if ok and a['t'] == 'add': lines[-1]['gst0'] = Q['lines'][-1]['gst']
        adopt(lines, Q)
        for k, S in enumerate(Q['lines']): S['manual'] = lines[k]['manual']
        cmp(cid, step + 1, ws, Q)
    # Save
    errs = {k: v for k, v in Q['errors'].items()}
    checked += 1
    if w['save'] is not None:
        sent = [S['save'] for S in Q['lines']]
        if errs: bad += 1; print(cid, 'save: the web sends it, the server would refuse', errs)
        if w['save']['items'] != sent: bad += 1; print(cid, 'save items: web', w['save']['items'], 'server', sent)
        if w['save']['sap_code'] != sap: bad += 1; print(cid, 'save sap', w['save']['sap_code'], sap)
    else:
        quick = {k: v for k, v in errs.items()}
        if w['errors'] != quick: bad += 1; print(cid, 'save errors: web', w['errors'], 'server', quick)

# put back: the HPCL orders made for this run are rejected (pending orders cannot be deleted)
if not A.keep:
    for oid in made:
        o = call(adm, {'action': 'get', 'id': oid})[1]['order']
        call(adm, {'action': 'reject'}, {'id': oid, 'comment': 'admin_compare test order', 'seen_updated_at': o.get('updated_at') or ''}, csrf)
print(f'{len(cases)} forms, {sum(len(c["actions"]) for c in cases)} actions, {checked} values compared, differences {bad}')
sys.exit(1 if bad else 0)
