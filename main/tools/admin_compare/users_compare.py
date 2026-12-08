#!/usr/bin/env python3
"""users_compare: the Users & Zones, Regional Officers and Outlet Profiles pages, web against server (macOS, local dev portal only).
The web page (WebKit, webrun, web_users.js) shows each page; the server answers users_view, user_form, officer_read / officer_import /
officer_logins_xlsx and outlet_view / outlet_hint / outlet_read / outlet_logins_xlsx for the same people, filters and files. What the web shows
must be what the server says, and what the web's Save would send must be what the app builds from the server's form. Nothing is saved.
usage: users_compare.py [--only zones,team,forms,officer,outlets]   exit 0 = identical"""
import argparse, base64, json, os, re, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from portal import session, call, webrun

ap = argparse.ArgumentParser(); ap.add_argument('--only', default='zones,team,forms,officer,outlets')
A = ap.parse_args(); ONLY = set(A.only.split(','))
ACC = {'fx_rsuper': ('Fixture#2026', 'rohan'), 'fx_hsuper': ('Fixture#2026', 'hpcl'), 'rohan_c1': ('Rohan#12345', 'rohan'), 'hpcl_c1': ('Hpcl#12345', 'hpcl')}
work = tempfile.mkdtemp(prefix='users_compare_')
S = {}
def srv(u):
    if u not in S: S[u] = session(u, *ACC[u])
    return S[u]
def get(u, q):
    st, j = call(srv(u)[0], q, page='auth.php')
    if st != 200: raise RuntimeError(f'{q} as {u}: {st} {j}')
    return j
def post(u, q, body, files=None, raw=False):
    op, cs = srv(u)
    return call(op, q, body, cs, page='auth.php', files=files, raw=raw)
def web(u, args):
    return webrun(u, ACC[u][0], ACC[u][1], 'web_users.js', args, work)

N = {'checks': 0, 'diff': 0}
def same(what, w, s):
    N['checks'] += 1
    if w == s: return True
    N['diff'] += 1
    if N['diff'] <= 60: print(f'DIFF {what}\n   web    {json.dumps(w, ensure_ascii=False)[:600]}\n   server {json.dumps(s, ensure_ascii=False)[:600]}')
    return False

# ── what the web's cells show, built from the server's answer ──
def pw_parts(p, eye=True):
    if p is None: return ['—']
    if not p['recorded']: return ['Not recorded', p['hint']]
    return [p['value'] if eye else '••••••••', p['who'] + (' · ' + p['when'] if p['when'] else '')]
def contact(r): return [x for x in (r['email'], r['mobile']) if x] or ['—']
def ro_row(r):
    return [[r['label']] if r['label'] else [], [r['username']], [r['region_name']] if r['region_name'] else [],
            [r['sales_areas_text'], r['sales_areas_count']] if r['sales_areas'] else ['—'], contact(r), pw_parts(r['password'])]
def head(z): return 'all' if all(x['on'] for x in z['regions']) else 'some' if any(x['on'] for x in z['regions']) else 'none'
def picker(zs): return [{'name': z['name'], 'zone': z['zone'], 'head': head(z), 'regions': z['regions']} for z in zs]
def opt(l, sel=None, first=None):
    val = lambda x: x['value'] if 'value' in x else x['username']
    o = ([{'value': '', 'text': first, 'selected': sel in (None, '') or sel not in [val(x) for x in l]}] if first is not None else [])
    return o + [{'value': val(x), 'text': x.get('label', x.get('name')), 'selected': val(x) == sel} for x in l]
def vt(l): return [{'value': x['value'], 'text': x['text']} for x in l] if l is not None else None
def strip(b):
    if b is None: return None
    b = dict(b); b.pop('csrf', None); return b

# ── Users & Zones ──
FILTERS = [{'org': '', 'zone': '', 'q': ''}, {'org': 'hpcl', 'zone': '', 'q': ''}, {'org': 'rohan', 'zone': '', 'q': ''}, {'org': '', 'zone': 'Central', 'q': ''},
           {'org': '', 'zone': '', 'q': 'bhopal'}, {'org': '', 'zone': '', 'q': 'c1'}, {'org': '', 'zone': '', 'q': 'zzz-nobody'}, {'org': '', 'zone': '', 'q': 'ro'},
           {'org': 'hpcl', 'zone': 'East Central', 'q': ''}, {'org': '', 'zone': '', 'q': '  HPCL  '}, {'org': '', 'zone': '', 'q': '@'}, {'org': '', 'zone': '', 'q': 'retail'}]
def zones(u):
    w = web(u, {'mode': 'zones', 'filters': FILTERS})
    s0 = get(u, {'action': 'users_view', 'page': 'zones'})
    same(f'{u} cards', w['cards'], [{'zone': c['zone'], 'count': c['count'], 'officers': [{'org_short': o['org_short'], 'label': o['label'], 'sub': '· ' + o['zone_line']} for o in c['officers']],
                                     'more': c['more'], 'warnings': c['warnings']} for c in s0['cards']])
    cv = s0['convert']
    same(f'{u} convert', w['convert'], {'title': cv['title'], 'text': cv['title'] + ' — ' + cv['text'][0].lower() + cv['text'][1:] + ' Convert them now' + cv['hint']} if cv else None)
    same(f'{u} add-regional parents', (w['parents'], w['parents_empty'] or ''), ([{'username': p['username'], 'label': p['label']} for p in s0['add_regional']['parents']] if s0['add_regional']['parents'] or not s0['add_regional'].get('empty') else None, s0['add_regional'].get('empty', '')))
    same(f'{u} org filter', vt(w['org_filter']), [{'value': x['value'], 'text': x['label']} for x in s0['filters']['orgs']] if s0['filters']['orgs'] else None)
    same(f'{u} zone filter', vt(w['zone_filter']), [{'value': x['value'], 'text': x['label']} for x in s0['filters']['zones']])
    sa = s0['super_admins']
    same(f'{u} super admins', w['super_admins'], {'title': sa['title'], 'rows': [{'label': x['label'], 'username': x['username'], 'type': x['type'], 'states': x['states'] + (' ' + x['states_more'] if x['states_more'] else ''),
        'states_title': x['states_all'] if x['states_all'] else None, 'created_by': x['created_by'], 'you': x['you']} for x in sa['list']]} if sa else None)
    for v in w['views']:
        f = v['f']; s = get(u, {'action': 'users_view', 'page': 'zones', **f})
        tag = f'{u} {f}'
        same(tag + ' title', v['title'], s['title'])
        same(tag + ' summary', v['summary'], [x['label'] + ' ' + x['text'] for x in s['summary']])
        same(tag + ' empty', v['empty'] or '', s['empty'])
        def groups(opened):
            out = []
            for g in s['groups']:
                z = g['zone_officer']; op = opened or g['open']
                out.append({'orphan': False, 'open': op, 'title': z['label'], 'sub': (z['zone_line']) + ' · ' + z['reg_line'] + (' · ' + ' · '.join(x for x in (z['email'], z['mobile']) if x) if z['email'] or z['mobile'] else ''),
                            'n': z['kids'], 'username': '@' + z['username'], 'chip': z['org_short'], 'pw': pw_parts(z['password']),
                            'rows': ([ro_row(r) for r in g['regionals']] or None) if op else None, 'empty': (g['empty'] or None) if op else None})
            o = s['orphans']
            if o: out.append({'orphan': True, 'open': True, 'title': o['title'], 'sub': o['hint'], 'n': o['count'], 'rows': [ro_row(r) for r in o['regionals']], 'empty': None})
            return out
        same(tag + ' groups (closed)', v['closed'], groups(False))
        same(tag + ' groups (all open)', v['opened'], groups(True))

# ── Regional Officers (a Zone Officer) ──
def team(u):
    s = get(u, {'action': 'users_view', 'page': 'team'})
    f = get(u, {'action': 'user_form', 'form': 'ro'})
    regs = f['regions']
    adds = [{'label': '', 'username': '', 'password': '', 'ro': '', 'sales_areas': []},
            {'label': 'Test Person', 'username': 'cmp_test_ro', 'password': 'short', 'ro': '', 'sales_areas': []},
            {'label': 'Test Person', 'username': 'cmp_test_ro', 'password': 'Longenough1', 'ro': '', 'sales_areas': []}]
    if regs:
        r0 = regs[0]['value']; sas = f['sales_areas'].get(r0, [])
        adds += [{'label': 'Test Person', 'username': 'cmp_test_ro', 'password': 'Longenough1', 'ro': r0, 'sales_areas': []},
                 {'label': '  Test Person ', 'username': ' cmp_test_ro', 'password': 'Longenough1 ', 'ro': r0, 'sales_areas': list(reversed(sas[:3]))}]
    w = web(u, {'mode': 'team', 'adds': adds})
    same(f'{u} team intro', w['intro'], s['intro'])
    same(f'{u} team title', w['title'], s['title'])
    same(f'{u} team rows', w['rows'], [ro_row(r) for r in s['regionals']] if s['regionals'] else None)
    same(f'{u} team empty', w['empty'], None if s['regionals'] else s['empty'])
    same(f'{u} team regions', w['regions'], regs)
    for x in w['sa']:
        l = f['sales_areas'].get(x['region'], [])
        same(f'{u} team sales areas {x["region"]}', x['box'], {'hint': None, 'count': f'0 of {len(l)} selected', 'list': [{'value': d, 'on': False} for d in l]} if l else {'hint': 'No sales areas are listed for this region.', 'count': None, 'list': []})
    for c, x in zip(adds, w['add']):
        label, un, pw = c['label'].strip(), c['username'].strip(), c['password'].strip()
        picked = [d for d in f['sales_areas'].get(c['ro'], []) if d in c['sales_areas']]
        name = next((r['name'] for r in regs if r['value'] == c['ro']), '')
        err = ('Fill in name, username and password.' if not (label and un and pw) else 'The password must be at least 8 characters.' if len(pw) < 8 else 'Choose the region.' if not c['ro']
               else f'Tick at least one sales area of {name}.' if not picked else 'intercepted')
        same(f'{u} team add {c}', (x['err'], strip(x['sent'])), (err, {'action': 'add_regional_officer', 'username': un, 'password': pw, 'label': label, 'ro': c['ro'], 'sales_areas': picked} if err == 'intercepted' else None))

# ── the add / edit forms ──
UN = re.compile(r'^[A-Za-z0-9_]{1,40}$')
def forms(u):
    s = get(u, {'action': 'users_view', 'page': 'zones'})
    zos = [g['zone_officer']['username'] for g in s['groups']]
    ros = [r['username'] for g in s['groups'] for r in g['regionals']] + [r['username'] for r in (s['orphans'] or {}).get('regionals', [])]
    sas = [x['username'] for x in (s['super_admins'] or {}).get('list', [])]
    w = web(u, {'mode': 'forms', 'zo': zos, 'ro': ros, 'sa': sas})
    fz = get(u, {'action': 'user_form', 'form': 'zo'})
    same(f'{u} add ZO orgs', vt(w['nu']['orgs']), [{'value': x['value'], 'text': x['label']} for x in fz['orgs']])
    same(f'{u} add ZO zones', w['nu']['zones'], picker(fz['zones']))
    if s['super_admins']:
        fs = get(u, {'action': 'user_form', 'form': 'sa'})
        same(f'{u} add SA types', vt(w['sa_add']['types']), [{'value': x['value'], 'text': x['label']} for x in fs['types']])
        same(f'{u} add SA states', w['sa_add']['states'], picker(fs['states']))
    else: same(f'{u} add SA (none)', w['sa_add'], None)
    fr = get(u, {'action': 'user_form', 'form': 'ro'})
    same(f'{u} sales areas', w['sas'], fr['sales_areas'])
    same(f'{u} sales areas order', list(w['sas']), list(fr['sales_areas']))
    same(f'{u} add RO parents', [x['parent'] for x in w['ra']], [p['username'] for p in fr['parents']])
    for x, p in zip(w['ra'], fr['parents']): same(f'{u} add RO regions of {p["username"]}', x['regions'], [{'value': r['value'], 'name': r['name']} for r in p['regions']])
    for x in w['zo']:
        f = get(u, {'action': 'user_form', 'form': 'zo', 'username': x['username']}); us = f['user']; tag = f'{u} edit ZO {x["username"]}'
        same(tag + ' title/fields', (x['title'], x['fields']), (f'Edit Zone Officer — {us["username"]}', {'label': us['label'], 'username': us['username'], 'email': us['email'], 'mobile': us['mobile']}))
        same(tag + ' orgs', x['orgs'], opt(f['orgs'], us['org']))
        same(tag + ' hints', (x['org_hint'] or '', x['zones_hint']), (f['org_hint'], f['zones_hint']))
        same(tag + ' zones', x['zones'], picker(f['zones']))
        same(tag + ' pages', x['pages'], f['pages'])
        on = [z for z in f['zones'] if any(r['on'] for r in z['regions'])]
        partial = any(not all(r['on'] for r in z['regions']) for z in on)
        body = {'action': 'update_user_access', 'username': us['username'], 'role': 'zone', 'label': us['label'].strip(), 'org': us['org'], 'email': us['email'].strip(), 'mobile': us['mobile'].strip(), 'sheet_zones': [z['name'] for z in on]}
        if partial or f['send_ros'] == 'always': body['ros'] = [r['value'] for z in on for r in z['regions'] if r['on']]
        if f['pages'] is not None: body['hidden_pages'] = [p['id'] for p in f['pages'] if not p['on']]
        err = 'Enter a name.' if not us['label'].strip() else 'Tick at least one zone (or region).' if not on else None
        same(tag + ' save', (x['err'] or None, strip(x['sent'])), ('intercepted', body) if not err else (err, None))
    for x in w['ro']:
        f = get(u, {'action': 'user_form', 'form': 'ro', 'username': x['username']}); us = f['user']; tag = f'{u} edit RO {x["username"]}'
        same(tag + ' title/fields', (x['title'], x['fields']), (f'Edit Regional Officer — {us["username"]}', {'label': us['label'], 'username': us['username'], 'email': us['email'], 'mobile': us['mobile']}))
        same(tag + ' orgs', x['orgs'], opt(f['orgs'], us['org']) if f['orgs'] else None)
        same(tag + ' parents', x['parents'], opt(f['parents'][us['org']], f['parent'], 'Select Zone Officer…') if f['parents'] else None)
        same(tag + ' regions', x['regions'], opt(f['regions'], us['region'], 'Select region…'))
        ro = us['region']; l = f['sales_areas'].get(ro, []) if ro else []
        box = ({'hint': 'Choose a region to see its sales areas.', 'count': None, 'list': []} if not ro else
               {'hint': 'No sales areas are listed for this region.', 'count': None, 'list': []} if not l else
               {'hint': None, 'count': f'{sum(1 for d in l if d in us["sales_areas"])} of {len(l)} selected', 'list': [{'value': d, 'on': d in us['sales_areas']} for d in l]})
        same(tag + ' sales areas', x['sa'], box)
        same(tag + ' pages', x['pages'], f['pages'])
        sel = ro if ro in [r['value'] for r in f['regions']] else ''
        picked = [d for d in (f['sales_areas'].get(ro, []) if ro else []) if d in us['sales_areas']]
        par = f['parent'] if f['parents'] and f['parent'] in [p['username'] for p in f['parents'][us['org']]] else ''
        err = ('Enter a name.' if not us['label'].strip() else 'Choose the Zone Officer this officer works under.' if f['parents'] and not par else 'Choose the region.' if not sel
               else f'Tick at least one sales area of {next(r["name"] for r in f["regions"] if r["value"] == sel)}.' if not picked else None if UN.match(us['username']) else 'The username can only contain letters, numbers and underscores.')
        body = {'action': 'update_regional_officer', 'username': us['username'], 'label': us['label'].strip(), 'ro': sel, 'sales_areas': picked, 'email': us['email'].strip(), 'mobile': us['mobile'].strip()}
        if f['pages'] is not None: body['hidden_pages'] = [p['id'] for p in f['pages'] if not p['on']]
        if f['parents']: body['parent'] = par
        same(tag + ' save', (x['err'] or None, strip(x['sent'])), ('intercepted', body) if not err else (err, None))
        if f['parents']:
            same(tag + ' parents by org', x['by_org'], {o['value']: [{'username': p['username'], 'label': p['label'], 'regions': [{'value': r['value'], 'name': r['name']} for r in p['regions']]} for p in f['parents'][o['value']]] for o in f['orgs']})
    for x in w['sa']:
        f = get(u, {'action': 'user_form', 'form': 'sa', 'username': x['username']}); us = f['user']; tag = f'{u} edit SA {x["username"]}'
        same(tag + ' title/fields', (x['title'], x['fields']), (f'Edit {"HPCL" if us["org"] == "hpcl" else "Rohan Energy"} Super Admin — {us["username"]}', {'label': us['label'], 'username': us['username'], 'email': us['email'], 'mobile': us['mobile']}))
        same(tag + ' states', x['states'], picker(f['states']))
        same(tag + ' pages', x['pages'], f['pages'])
        def sabody(states):
            vals = [r['value'] for z in states for r in z['regions'] if r['on']]
            b = {'action': 'update_super_admin', 'username': us['username'], 'label': us['label'].strip()}
            if all(r['on'] for z in states for r in z['regions']): b['all_states'] = True
            else: b['states'] = list(dict.fromkeys(vals))
            b.update({'email': us['email'].strip(), 'mobile': us['mobile'].strip()})
            if f['pages'] is not None: b['hidden_pages'] = [p['id'] for p in f['pages'] if not p['on']]
            return b
        same(tag + ' save', strip(x['sent']), sabody(f['states']))
        if x.get('states_one_off') is not None:
            st = json.loads(json.dumps(f['states']))
            v = next(r['value'] for z in st for r in z['regions'] if r['on'])
            for z in st:
                for r in z['regions']:
                    if r['value'] == v: r['on'] = False
            same(tag + ' one state off', x['states_one_off'], picker(st))
            same(tag + ' save one state off', strip(x['sent_one_off']), sabody(st))

# ── officer import ──
def officer_books(u):
    fz = get(u, {'action': 'user_form', 'form': 'zo'})
    regs = [r['value'] for z in fz['zones'] for r in z['regions']]
    fr = get(u, {'action': 'user_form', 'form': 'ro'})
    sa = fr['sales_areas']
    def rtext(r, k):   # the ways the client's sheets write a region
        base = re.sub(r'\s+RET(AIL)?(\s+(RO|REG\w*))?$', '', r, flags=re.I)
        return [r, base.title() + ' Retail', base.upper(), base.lower() + ' ret ro', 'Bhatinda', 'Hisar Retail', 'Nowhere RO', '', base.title()][k % 9]
    rm = [['Regional Managers list'], [], ['S.No', 'Employee Name', 'Designation', 'Email ID', 'Mobile No.', 'BU Code Description']]
    for i, r in enumerate(regs[:14]):
        rm.append([i + 1, ['RAHUL  VERMA', 'Priya Sharma', 'K. S. RAO', "D'SOUZA ANN", 'mc-donald jo'][i % 5] + ('' if i < 5 else f' {i}'), 'Regional Manager', f'cmp.rm{i}@example.com', 9876500000 + i if i % 3 else f'+91 98765 0{i:04d}', rtext(r, i)])
    rm.append(['', '', '', '', '', ''])
    rm.append([99, 'No Email Person', 'RM', '', '', rtext(regs[0], 0)])
    so = [['S.No', 'Employee Name', 'Designation', 'Email', 'Contact', 'Regional Office']]
    for i, r in enumerate(regs[:20]):
        l = sa.get(r, [])
        d = ['Area Sales Manager - Retail, {} S/A', 'Sales Officer - Retail- {} S/A', 'Sales Officer Retail- {} Retail S/A', 'Senior Manager - Retail Sales (COMCOs)', 'Sales Officer - Retail - {}  S/A'][i % 5]
        so.append([i + 1, f'SO PERSON {i}', d.format(l[i % len(l)] if l else 'Unknown'), f'cmp.so{i}@example.com', 9000000000 + i, rtext(r, i + 1)])
    so2 = [['Employee Name', 'E-mail', 'Region', 'Sales Area']]
    for i, r in enumerate(regs[3:12]):
        l = sa.get(r, [])
        so2.append([f'Second Sheet {i}', f'cmp.s2{i}@example.com', r, (l[0].upper() if i % 2 else '  ' + l[-1]) if l else 'nothing'])
    zc = [["Coordinator's Name", 'Email', 'Contact', 'Zone', 'States'], ['Zone Person A', 'cmp.za@example.com', 9111111111, 'EZ', 'Bihar, Jharkhand'], ['Zone Person B', 'cmp.zb@example.com', '', 'NWFZ (Jaipur Zone)', 'Rajasthan'],
          ['Zone Person C', 'cmp.zc@example.com', '', 'All Zones', ''], ['Zone Person D', 'cmp.zd@example.com', '', 'Bhopal, Patna, nowhere', 'MP;Bihar/ UP'], ['Zone Person E', 'cmp.ze@example.com', '', '', ''],
          [], ['Second table', 'x@example.com', '', 'NZ', '']]
    fm = [['Area (Zone)', 'Full Name', 'Email Address', 'Phone'], ['North Central Retail', 'Fulfil Manager', 'cmp.fm@example.com', 9222222222], ['Scz', 'south person', 'cmp.fm2@example.com', '']]
    nohead = [['Name', 'Region'], ['A', 'B']]
    return [{'name': 'RM and SO', 'sheets': [{'name': 'RM', 'aoa': rm}, {'name': 'SO', 'aoa': so}, {'name': 'Notes', 'aoa': nohead}],
             'cases': [{'by': 'region'}, {'org': 'rohan'}, {'levels': ['regional', 'zone']}, {'levels': ['skip', 'regional'], 'by': 'sales_area', 'org': 'hpcl'}]},
            {'name': 'SO with sales areas', 'sheets': [{'name': 'Sales Officers', 'aoa': so2}], 'cases': [{'by': 'region'}]},
            {'name': 'Zonal coordinators', 'sheets': [{'name': 'Zonal Coordinators', 'aoa': zc}, {'name': 'FM', 'aoa': fm}], 'cases': [{'org': 'rohan'}]},
            {'name': 'Nobody', 'sheets': [{'name': 'Sheet1', 'aoa': nohead}], 'cases': []},
            {'name': 'CSV', 'type': 'csv', 'sheets': [{'name': 'Sheet1', 'aoa': so2}], 'cases': []}]

def readxlsx(books):
    return webrun('fx_rsuper', *ACC['fx_rsuper'], 'web_misc.js', {'mode': 'readxlsx', 'books': books}, work)

def officer(u):
    books = officer_books(u)
    w = web(u, {'mode': 'officer', 'books': books})
    wbs = []
    for bk, x in zip(books, w['books']):
        tag = f'{u} import {bk["name"]}'
        by = base64.b64decode(x['b64'])
        st, r = post(u, {'action': 'officer_read'}, {}, files={'file': (bk['name'] + '.' + bk.get('type', 'xlsx'), by)})
        if st != 200: same(tag + ' read', 'ok', (st, r)); continue
        first = x['cases'][0]
        same(tag + ' read error', first['err'], r['error'] or None)
        norm = lambda sh: [{'name': s['name'], 'level': s['level'], 'rows': [dict({'states': []}, **row) for row in s['rows']]} for s in sh]
        same(tag + ' sheets', norm(first['sheets']), norm(r['sheets']))
        if r['error']: continue
        same(tag + ' labels', first['labels'], [s['label'] for s in r['sheets']])
        same(tag + ' levels', first['levels'], r['levels'])
        sheets = json.loads(json.dumps(r['sheets'])); org, by_ = 'hpcl', 'sales_area'
        for c in x['cases']:
            if c['set']:
                if c['set'].get('org') and c['orgs'] is not None: org = c['set']['org']
                if c['set'].get('by'): by_ = c['set']['by']
                for i, lv in enumerate(c['set'].get('levels') or []):
                    if lv and i < len(sheets): sheets[i]['level'] = lv
            t2 = f'{tag} {c["set"]}'
            if c['set'] and not (c['set'].get('by') or c['set'].get('levels') or (c['set'].get('org') and c['orgs'] is not None)):
                same(t2 + ' nothing changed: no request', c['sent'], None); continue
            same(t2 + ' org/by boxes', (c['orgs'] is not None, [o['value'] for o in c['by']] if c['by'] else None), (u != 'fx_hsuper', ['sales_area', 'region']))
            st, j = post(u, {'action': 'officer_import'}, {'dry_run': True, 'org': org, 'areas_by': by_, 'sheets': sheets})
            if st != 200: same(t2 + ' dry run', c['err'], j.get('error')); continue
            rows = [{k: s[k] for k in ('name', 'email', 'mobile', 'level', 'ro', 'zones', 'states', 'sales_area')} for s in j['sent']]
            same(t2 + ' request', c['sent'], {'dry_run': True, 'org': org, 'areas_by': by_, 'rows': rows} if rows else None)
            if not rows: same(t2 + ' nothing to send', c['prev'], None); continue
            same(t2 + ' result', c['prev'], j['result'])
            same(t2 + ' note', (c['note'], c['warn'], c['button'], c['disabled']), (j['note'], j['warn'], j['button'], not j['result']['counts']['created']))
            same(t2 + ' table', c['table'], [[[t['name']] + ([t['email']] if t['email'] else []), [t['role']], [t['region']], [t['parent']], [t['sales_areas']] + ([t['sales_area']] if t['sales_area'] else []), [t['username']],
                                              [t['status_label']] + ([t['note']] if t['note'] else [])] for t in j['table']])
            last = j
        if x.get('done'):
            st, by2, hd = post(u, {'action': 'officer_logins_xlsx'}, {'result': x['done'], 'sent': last['sent']}, raw=True)
            same(tag + ' logins file', (st, hd.get('Content-Disposition')), (200, 'attachment; filename="Officer logins.xlsx"'))
            wbs.append((tag, x['logins']['b64'], base64.b64encode(by2).decode()))
    if wbs:
        rd = readxlsx([b for _, a, c in wbs for b in (a, c)])
        for i, (tag, _, _) in enumerate(wbs): same(tag + ' logins workbook', rd[2 * i], rd[2 * i + 1])

# ── Outlet Profiles ──
def outlets(u):
    s1 = post(u, {'action': 'outlet_view'}, {'page': 1})[1]
    regions = [r['value'] for r in s1['regions'][1:]]
    zos = [z['value'] for z in (s1['zos'] or [])[1:]]
    codes = [r['sap_code'] for r in s1['rows'][:2]]
    F = [{'q': '', 'ro': '', 'zo': '', 'page': 1}, {'q': '', 'ro': '', 'zo': '', 'page': 2}, {'q': '', 'ro': '', 'zo': '', 'page': 3}, {'q': '', 'ro': '', 'zo': '', 'page': max(1, s1['pages'])}, {'q': '', 'ro': '', 'zo': '', 'page': 9999},
         {'q': 'temp outlet 1', 'ro': '', 'zo': '', 'page': 1}, {'q': 'Temp', 'ro': '', 'zo': '', 'page': 2},
         {'q': codes[0] if codes else '4100', 'ro': '', 'zo': '', 'page': 1}, {'q': 'zz-none', 'ro': '', 'zo': '', 'page': 1}, {'q': 'a', 'ro': '', 'zo': '', 'page': 1}]
    for r in regions[:3]: F.append({'q': '', 'ro': r, 'zo': '', 'page': 1})
    for z in zos[:3]: F.append({'q': '', 'ro': '', 'zo': z, 'page': 1})
    sheetF = [{'q': '', 'ro': regions[0] if regions else '', 'zo': ''}, {'q': 'a', 'ro': '', 'zo': ''}]
    hints = codes + ['41000050', '41000048', '41000049', '12345', '99999999', 'abc41000051', '410000501234567']
    names = ['Shri Ram Fuels', '  M/S  KRISHNA  SERVICE ', 'A&B Petro (Co.)', '', 'ÉCOLE Station', 12345]
    big = [['Retail Outlet Details'], ['SAP_CODE', 'NAME', 'REGIONAL_OFFICE_NAME']]
    for i in range(2150):
        sap = 41000000 + i * 7
        big.append([[sap, str(sap), f'{sap}.0', f' {sap} ', 'ABC', 123, ''][i % 7] if i % 11 else sap - 7, names[i % len(names)] if i % 13 else '', 'X RO'])
    big.insert(40, ['', '', ''])
    books = [{'name': 'outlets big', 'sheets': [{'name': 'Retail Outlet Details', 'aoa': big}]},
             {'name': 'second sheet', 'sheets': [{'name': 'Notes', 'aoa': [['hello'], ['world']]}, {'name': 'List', 'aoa': [['Outlet Name', 'S.No', 'SAP No.'], ['Outlet One', 1, 41000050], ['Outlet Two', 2, '41000051']]}]},
             {'name': 'no columns', 'sheets': [{'name': 'Sheet1', 'aoa': [['Name', 'Code'], ['A', 1]]}]},
             {'name': 'no rows', 'sheets': [{'name': 'Sheet1', 'aoa': [['SAP_CODE', 'NAME'], ['abc', 'x'], ['', '']]}]}]
    adds = [{'sap': '', 'name': 'x', 'password': ''}, {'sap': '41000050', 'name': 'x', 'password': 'short'}, {'sap': '41000050', 'name': ' Shop ', 'password': ''}, {'sap': '41000050', 'name': '', 'password': 'Longenough1'}]
    w = web(u, {'mode': 'outlets', 'filters': F, 'sheet_filters': sheetF, 'codes': hints, 'books': books, 'adds': adds})
    for x in w['lists']:
        f = x['f']; v = x['view']; tag = f'{u} outlets {f}'
        st, s = post(u, {'action': 'outlet_view'}, f)
        if st != 200: same(tag, 'ok', (st, s)); continue
        same(tag + ' title', v['title'], s['title'])
        same(tag + ' page', (v['page'], v['total']), (s['page'], s['total']))
        same(tag + ' button', v['btns'] or '', '⬇ Login sheet (Excel)' if s['total'] else '')
        under = lambda c: '' if c == ['No HPCL Zone Officer yet'] else ' '.join(c[:-1])
        web_rows = [[r[0], r[1], r[2], under(r[3]), r[4]] for r in (v['rows'] or [])]
        same(tag + ' rows', web_rows, [[[r['sap_code']], [r['label']] if r['label'] else [], ([r['region']] if r['region'] else ['Not in the SAP list']) + ([r['sales_area']] if r['sales_area'] else []), r['under'],
                                        [r['password']['value'], r['password']['who'] + (' · ' + r['password']['when'] if r['password']['when'] else '')] if r['password'] else ['Not recorded']] for r in s['rows']])
        same(tag + ' pager', v['pager'] or '', s['pager'])
        same(tag + ' empty', v['empty'] or '', s['empty'])
        same(tag + ' regions', vt(v['regions']), [{'value': r['value'], 'text': r['label']} for r in s['regions']])
        same(tag + ' zone officers', vt(v['zos']) if v['zo_shown'] else None, [{'value': z['value'], 'text': z['label']} for z in s['zos']] if s['zos'] is not None else None)
    wbs = []
    for x in w['sheets']:
        st, by, hd = post(u, {'action': 'outlet_logins_xlsx'}, x['f'], raw=True)
        same(f'{u} outlet logins {x["f"]} file', (st, hd.get('Content-Disposition'), x['wb']['name']), (200, 'attachment; filename="Outlet logins.xlsx"', 'Outlet logins.xlsx'))
        wbs.append((f'{u} outlet logins {x["f"]}', x['wb']['b64'], base64.b64encode(by).decode()))
    if wbs:
        rd = readxlsx([b for _, a, c in wbs for b in (a, c)])
        for i, (tag, _, _) in enumerate(wbs): same(tag + ' workbook', rd[2 * i], rd[2 * i + 1])
    for h in w['hints']:
        st, s = post(u, {'action': 'outlet_hint'}, {'sap_code': h['typed']})
        ok = s.get('ok_hint')
        same(f'{u} hint {h["code"]}', (h['cls'], h['text'], h['name'], h['password']), ('om-hint ' + ('ok' if ok else 'bad'), s.get('text'), s.get('name', '') if ok else '', s.get('password', '') if ok else ''))
    for x in w['adds']:
        c = x['c']; sap, label, pw = c['sap'].strip(), c['name'].strip(), c['password'].strip()
        err = 'Enter the SAP number (digits only).' if not re.match(r'^\d{6,12}$', sap) else 'The password must be at least 8 characters.' if pw and len(pw) < 8 else 'intercepted'
        same(f'{u} outlet add {c}', (x['err'], x['sent']), (err, {'action': 'outlet_add', 'sap_code': sap, 'label': label, 'password': pw} if err == 'intercepted' else None))
    for x in w['reads']:
        st, s = post(u, {'action': 'outlet_read'}, {}, files={'file': (x['name'] + '.xlsx', base64.b64decode(x['b64']))})
        tag = f'{u} outlet sheet {x["name"]}'
        if st != 200: same(tag, x['err'], s.get('error')); continue
        same(tag + ' rows', (x['err'], x['sheet'], x['rows'], x['dup'], x['bad']), (None, s['sheet'], s['rows'], s['dup'], s['bad']))
        same(tag + ' text', (x['text'], x['button']), (s['summary'] + '\n' + s['example'] + '\n' + s['blocks'], s['button']))

if 'zones' in ONLY: zones('fx_rsuper'); zones('fx_hsuper')
if 'team' in ONLY: team('rohan_c1'); team('hpcl_c1')
if 'forms' in ONLY: forms('fx_rsuper'); forms('fx_hsuper')
if 'officer' in ONLY: officer('fx_rsuper'); officer('fx_hsuper')
if 'outlets' in ONLY:
    # dev data has few profiles: 110 temporary ones (SAP numbers without a profile) make several pages; they are deleted again at the end
    have = set()
    for pg in range(1, 99):
        st, j = post('fx_rsuper', {'action': 'outlet_view'}, {'page': pg})
        have |= {r['sap_code'] for r in j['rows']}
        if pg >= j['pages']: break
    temp = []
    for pg in range(1, 20):
        st, j = call(srv('fx_rsuper')[0], {'action': 'sap_list', 'page': pg})
        temp += [r['sap_code'] for r in j['rows'] if r['sap_code'] not in have and r['sap_code'] not in temp]
        if len(temp) >= 110 or pg >= j['pages']: break
    temp = temp[:110]
    st, j = post('fx_rsuper', {'action': 'outlet_import'}, {'rows': [{'sap': c, 'name': f'Temp Outlet {i}', 'idx': i} for i, c in enumerate(temp)], 'reset': False})
    print(f'temporary outlet profiles: {j.get("created")} created')
    try:
        outlets('fx_rsuper'); outlets('fx_hsuper'); outlets('hpcl_c1')
    finally:
        st, j = post('fx_rsuper', {'action': 'outlet_delete'}, {'sap_codes': temp})
        print(f'temporary outlet profiles: {j.get("deleted")} deleted')
print(f'{N["checks"]} checks, differences {N["diff"]} (work files in {work})')
sys.exit(1 if N['diff'] else 0)
