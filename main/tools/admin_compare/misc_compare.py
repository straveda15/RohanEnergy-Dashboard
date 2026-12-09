#!/usr/bin/env python3
"""misc_compare: the web's own pages (WebKit, webrun) against the server's answers to the app (macOS, local dev portal only):
the order page / review figures (get&figures=1) for four roles, the Edit Tax Invoice form (invoice_form, edit_invoice with the whole form),
Set prices (prices_form, set_prices with the DLP), the Inventory page's minimum hints (min_hint), and the FOC page (foc_page, foc_view, foc_template).
Changes made to compare a Save are put back. usage: misc_compare.py [--seed N] [--only figures,invoice,prices,minimum,foc]   exit 0 = identical"""
import argparse, base64, json, os, random, re, subprocess, sys, tempfile
SA_PASS = os.environ.get('SA_PASS', 'Admin#12345')   # superadmin's dev password: the kit's, unless SA_PASS says otherwise (docs/TEST-ACCOUNTS.md)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import HERE, session, call, webrun

ap = argparse.ArgumentParser(); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--only', default='figures,invoice,prices,minimum,foc')
A = ap.parse_args(); rnd = random.Random(A.seed); ONLY = A.only.split(',')
work = tempfile.mkdtemp(prefix='misc_compare_')
bad = 0; n = 0
def diff(where, a, b):
    global bad, n
    n += 1
    if a != b: bad += 1; print(f'{where}: web {a!r}  server {b!r}')
USERS = {'superadmin': (SA_PASS, 'rohan'), 'fx_hsuper': ('Fixture#2026', 'hpcl'), 'fx_rohan_ro': ('Fixture#2026', 'rohan'), '41000048': ('Fixture#2026', 'sap')}
S = {u: session(u, *USERS[u]) for u in USERS}

if 'figures' in ONLY:
    for u in USERS:
        op, csrf = S[u]
        ids = []; review = []
        for st in ('pending', 'approved', 'rejected', ''):
            os_ = call(op, {'action': 'list', 'status': st, 'limit': 40})[1].get('orders', [])
            rnd.shuffle(os_)
            for o in os_[:8]:
                if o['id'] not in ids: ids.append(o['id'])
                if o['can'].get('decide') and len(review) < 6 and o['id'] not in review: review.append(o['id'])
        web = webrun(u, *USERS[u], 'web_misc.js', {'mode': 'figures', 'ids': ids, 'review': review}, work)
        for w in web:
            where = f'{u} order {w["id"]}'
            if w.get('error'): diff(where + ' web error', w['error'], None); continue
            F = call(op, {'action': 'get', 'id': w['id'], 'figures': 1})[1]['order']['figures']
            lines = [x for x in w['items'] if not x['tot']]; tot = [x for x in w['items'] if x['tot']]
            if len(lines) == 1 and lines[0]['item'] == 'No items': lines = []
            diff(where + ' lines', len(lines), len(F['items']['lines']))
            for k, (a, b) in enumerate(zip(lines, F['items']['lines'])):
                want = [b['qty'], b['vol']] + ([b['rate'], b['gst'], b['amount']] if F['priced'] else [])
                diff(f'{where} line {k}', [a['item']] + a['cells'] + [a['foc_note'], a['calc_note']], [b['item']] + want + [b['foc_note'], b['calc_note']])
            if tot:
                t = tot[0]['cells']; T = F['items']['total']
                diff(where + ' total', t, [T['qty'], T['vol']] + (['', '', T['amount']] if F['priced'] else []))
            diff(where + ' note', w['items_note'], F['items']['note'])
            if 'review' in w:
                R = F['review']
                if R is None: diff(where + ' review', 'shown', None); continue
                rl = [x for x in w['review'] if not x['tot']]; rt = [x for x in w['review'] if x['tot']]
                for k, (a, b) in enumerate(zip(rl, R['lines'])):
                    want = [b['ordered'], b['foc'], b['total'], b['vol']] + ([b['rate_after_foc'], b['gst'], b['amount']] if F['priced'] else [])
                    diff(f'{where} review line {k}', [a['item']] + a['cells'] + [a['calc_note']], [b['item']] + want + [b['calc_note']])
                diff(where + ' review lines', len(rl), len(R['lines']))
                if rt: diff(where + ' review total', rt[0]['cells'], ['', '', R['total']['total'], R['total']['vol']] + (['', '', R['total']['amount']] if F['priced'] else []))
                diff(where + ' review notes', w['review_notes'], R['notes'])

if 'invoice' in ONLY:
    for u in ('superadmin', 'fx_rohan_ro'):
        op, csrf = S[u]
        os_ = [o for st in ('approved',) for o in call(op, {'action': 'list', 'status': st, 'limit': 200})[1]['orders'] if o['can'].get('edit_invoice')]
        rnd.shuffle(os_); os_ = os_[:6]
        cases = []
        for o in os_:
            F = call(op, {'action': 'invoice_form', 'id': o['id']})[1]['form']
            keys = [f for g in F['groups'] for f in g['fields']]
            sel = rnd.sample(keys, rnd.randint(1, 6)); sets = {}
            for f in sel:
                if f['type'] == 'date': sets[f['key']] = rnd.choice(['', '2026-12-01', '2027-01-31', f['value']])
                elif f['type'] == 'gstin': sets[f['key']] = rnd.choice(['', '23aagfi9948f1z5', ' 23AAGFI9948F1Z5 ', 'short', f['value']])
                else: sets[f['key']] = rnd.choice(['', 'Test value', '  padded  ', f['value'], 'x' * 30])
            its = []
            for k, it in enumerate(F['items']):
                for fld in ('rate', 'gst'):
                    if rnd.random() < 0.5: its.append({'n': k, 'f': fld, 'v': rnd.choice(['', it[fld], '1400', '1400.555', 'x', '12', ' 18 ', '0'])})
            cases.append({'id': o['id'], 'set': sets, 'items': its})
        web = webrun(u, *USERS[u], 'web_misc.js', {'mode': 'invoice', 'cases': cases}, work)
        for c, w in zip(cases, web):
            where = f'{u} invoice {c["id"]}'
            if w.get('error') or w.get('refused'): diff(where, w.get('error') or w.get('refused'), None); continue
            o = call(op, {'action': 'get', 'id': c['id']})[1]['order']
            F = call(op, {'action': 'invoice_form', 'id': c['id']})[1]['form']
            diff(where + ' title', w['title'], F['title']); diff(where + ' note', w['note'], F['note']); diff(where + ' reset', w['reset'], F['edited'])
            diff(where + ' fields', [(f['key'], f['value']) for f in w['fields']], [(f['key'], f['value']) for g in F['groups'] for f in g['fields']])
            diff(where + ' items', [x['value'] for x in w['items']], [v for it in F['items'] for v in (it['rate'], it['gst'])])
            # Save: what the web's corrections store = what the whole form stores
            orig = o.get('invoice_edits') or {}
            st1, j1 = call(op, {'action': 'edit_invoice'}, {'id': c['id'], 'edits': w['edits']}, csrf)
            a = call(op, {'action': 'get', 'id': c['id']})[1]['order'].get('invoice_edits') if st1 == 200 else (j1.get('error'), j1.get('fields'))
            items = {}
            for x in w['typed']['items']: items.setdefault(F['items'][x['n']]['item'], {})[x['f']] = x['value']
            st2, j2 = call(op, {'action': 'edit_invoice'}, {'id': c['id'], 'form': {'fields': w['typed']['fields'], 'items': items}}, csrf)
            b = call(op, {'action': 'get', 'id': c['id']})[1]['order'].get('invoice_edits') if st2 == 200 else (j2.get('error'), j2.get('fields'))
            diff(where + ' stored corrections', a, b)
            call(op, {'action': 'edit_invoice'}, {'id': c['id'], 'edits': orig}, csrf)

if 'prices' in ONLY:
    for u in ('fx_rohan_ro', 'superadmin'):
        op, csrf = S[u]
        P = call(op, {'action': 'prices_form'})[1]
        cases = [[{'dlp': rnd.choice(['1652', '', '0', '1652.5', 'abc', '1e3', ' 440 ', '-1', '118.0001', '0.01']), 'gst': rnd.choice(['18', '', '5', '28.5', '101', 'x', ' 12 ', '0'])} for _ in P['prices']] for _ in range(8)]
        web = webrun(u, *USERS[u], 'web_misc.js', {'mode': 'prices', 'cases': cases}, work)[0]
        diff(u + ' prices dialog', web['dialog'], [{'item': p['item'], 'dlp': p['dlp'], 'gst': p['gst']} for p in P['prices']])
        if 'card' in web: diff(u + ' prices card', web['card'], [{'item': p['item'], 'dlp': p['dlp'], 'gst': p['gst']} for p in P['prices']])
        typed = web['typed']   # the boxes' values (number boxes: the app's decimal keyboard types only what such a box keeps)
        calc = json.loads(subprocess.run(['php', os.path.join(HERE, 'server_calc.php')], input=json.dumps({'price_rate': [[x['dlp'], x['gst']] for c in typed for x in c]}), capture_output=True, text=True).stdout)['price_rate']
        k = 0
        for c, sent in zip(typed, web['sends']):
            for x, s in zip(c, sent):
                diff(f'{u} price rate {x}', s['rate'], calc[k]); k += 1

if 'minimum' in ONLY:
    op, csrf = S['superadmin']
    cases = [{'which': rnd.choice(['ea', 'ctn']), 'v': rnd.choice(['', '0', '12', '100000', '100001', '1.5', 'abc', ' 7 ', '007', '-3', '15', '99999'])} for _ in range(30)]
    web = webrun('superadmin', *USERS['superadmin'], 'web_misc.js', {'mode': 'minimum', 'cases': cases}, work)
    for w in web:
        h = call(op, {'action': 'min_hint', w['which']: w['actual']})[1][w['which']]
        diff(f'minimum {w["which"]} {w["actual"]!r} hint', w['hint'], h['hint'])
        diff(f'minimum {w["which"]} {w["actual"]!r} error', w['error'], h['error'])
        sent = w['sent'] and w['sent'].get('min_' + w['which'])
        diff(f'minimum {w["which"]} {w["actual"]!r} sent', sent, h['value'] if h['error'] is None else None)

if 'foc' in ONLY:
    op, csrf = S['superadmin']
    page = call(op, {'action': 'foc_page'})[1]['cards']
    cases = {}
    for card in page:
        acts = []; nrows = len(card['rows'])
        for _ in range(rnd.randint(5, 14)):
            t = rnd.choice(['p', 'f', 'p', 'f', 'add', 'del', 'dlp', 'gst', 'mrp', 'type'])
            if t in ('p', 'f'):
                if nrows: acts.append({'t': t, 'i': rnd.randrange(nrows), 'v': rnd.choice(['', '0', '1', '20', '33', '100', '15', '007', '2', '7', '1200', '20'])})   # digits: the web's boxes and the app's take nothing else
            elif t == 'add': acts.append({'t': 'add'}); nrows += 1
            elif t == 'del':
                if nrows: acts.append({'t': 'del', 'i': rnd.randrange(nrows)}); nrows -= 1
            elif t == 'dlp': acts.append({'t': t, 'v': rnd.choice(['1652', '', '0', '1652.75', 'abc', '440', '1e3'])})
            elif t == 'gst': acts.append({'t': t, 'v': rnd.choice(['18', '', '5', '28'])})
            elif t == 'mrp': acts.append({'t': t, 'v': rnd.choice(['1790', '', '0', '1790.5', 'x'])})
            else: acts.append({'t': 'type', 'v': rnd.choice(['MRP', 'Non-MRP'])})
        cases[card['pid']] = acts
    web = webrun('superadmin', *USERS['superadmin'], 'web_misc.js', {'mode': 'foc', 'cases': cases}, work)
    books = []; pairs = []
    def card_cmp(where, wc, C, edit):
        if not edit:
            diff(where + ' summary', wc['sum'], {'MRP / Non-MRP': C['draft']['mrp_type'], 'MRP (Rs/EA)': C['mrp'], 'GST %': C['gst'], 'DLP (Rs/EA, incl. GST)': C['dlp']})
        diff(where + ' rows', len(wc['rows']), len(C['rows']))
        for k, (a, b) in enumerate(zip(wc['rows'], C['rows'])):
            diff(f'{where} row {k}', a['cells'], [C['brand'], C['draft']['mrp_type'], 'EA', f"{C['litres']} Ltr", C['mrp'], C['dlp'], b['p'], b['f']] + b['cells'])
    for w in web:
        pid = w['pid']; where = f'foc {pid}'
        C = next(c for c in page if c['pid'] == pid)
        card_cmp(where + ' view', w['view'], C, False)
        st, by, hd = call(op, {'action': 'foc_template'}, {'pid': pid, 'dlp': C['draft']['dlp'], 'rows': [{'p': r['p'], 'f': r['f']} for r in C['rows']]}, csrf, raw=True)
        pairs.append((where + ' sheet format', w['template'], by, hd)); 
        for s_ in w['steps']:
            V = call(op, {'action': 'foc_view'}, dict(s_['draft'], pid=pid), csrf)[1]['foc']
            card_cmp(where + ' edit', s_['card'], V, True)
        V = call(op, {'action': 'foc_view'}, dict(w['before_save'], pid=pid), csrf)[1]['foc']
        if w['sent'] is not None:
            diff(where + ' save sends', w['sent'], V['save'])
        else:
            diff(where + ' save error', w['after_save']['err'], V['error'])
            diff(where + ' save rows', w['after_rows'], V['save_rows'])
            wb_ = sorted(x for r in w['after_save']['rows'] for x in r['bad'])
            sv = sorted(f"{k[0]}{k[1:]}:{m}" for k, m in V['errors'].items())
            diff(where + ' save cells', wb_, sv)
        st, by, hd = call(op, {'action': 'foc_template'}, {'pid': pid, 'dlp': w['before_save']['dlp'], 'rows': w['before_save']['rows']}, csrf, raw=True)
        pairs.append((where + ' sheet format (edited)', w['template2'], by, hd))
    for where, wt, by, hd in pairs:
        name = (re.search(r'filename="([^"]*)"', hd.get('Content-Disposition', '')) or [None, None])[1]
        diff(where + ' file name', wt['name'], name)
        books += [wt['b64'], base64.b64encode(by).decode()]
    rd = webrun('superadmin', *USERS['superadmin'], 'web_misc.js', {'mode': 'readxlsx', 'books': books}, work)
    for k, (where, *_r) in enumerate(pairs): diff(where + ' cells', rd[2 * k], rd[2 * k + 1])

print(f'{n} comparisons, differences {bad}')
sys.exit(1 if bad else 0)
