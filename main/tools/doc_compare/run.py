#!/usr/bin/env python3
"""
doc_compare: is the server's Sales Order / Tax Invoice (site/app-docs.php, used by the app through orders.php?action=doc_pdf) the same PDF the web
draws in the browser (site/salesorder.js + jsPDF)? Run it after ANY change to salesorder.js, jspdf.umd.min.js, qrcode.js or app-docs*.php.

  python3 main/tools/doc_compare/run.py                      # random orders (400) only, no server needed
  python3 main/tools/doc_compare/run.py --real               # + every approved order of the dev server, as the Rohan super admin sees it
  python3 main/tools/doc_compare/run.py --synthetic 2000 --seed 7

macOS only (the web's code runs in JavaScriptCore through osascript). Dev data only: --real refuses any host but 127.0.0.1 / localhost.
Both documents of every case are made by both sides, uncompressed (compared byte for byte, except the creation date and file ID) and compressed
(compared after unpacking the streams); the file names must match too. Exit code 0 = all identical.
"""
import argparse, glob, http.cookiejar, json, os, random, re, subprocess, sys, tempfile, urllib.parse, urllib.request, zlib

HERE = os.path.dirname(os.path.abspath(__file__))
SITE = os.path.normpath(os.path.join(HERE, '..', '..', 'site'))


def synthetic(n, seed):
    """Random orders over every branch of salesorder.js: direct / billed through HPCL, CGST+SGST / IGST, 5 L cartons, several products and GST rates,
    missing rates, older lines (paid null), FOC, corrected Tax Invoices, empty / odd / non-Latin text, brackets, backslashes, tabs, line breaks, huge amounts."""
    R = random.Random(seed)
    base = json.load(open(os.path.join(HERE, 'base_order.json')))
    names = ['M/S SIDDHI FUEL POINT', 'SHRI SAI (HP) SERVICE \\ STATION', 'HARIOM FILLING – STATION’S', 'A', 'KISAN SEVA KENDRA, GRAM PANCHAYAT ROAD NEAR BUS STAND AND OLD MARKET YARD OPPOSITE GOVT HOSPITAL',
             'राम फ्यूल स्टेशन', 'ÉLAN PETRO ÆØÅ ß', 'TAB\tNAME', 'LINE\nBREAK NAME', '0', '', '€uro “Quoted” Fuels ₹']
    addrs = ['VILLAGE KEETKHEDI AMARPUR, TEHSIL BERASIA, BHOPAL', '', 'NH-30, NEAR TOLL PLAZA (KM 112), POST BOX 12\\A, ' + 'VERY LONG ADDRESS SEGMENT ' * 8, 'राजमार्ग 46, भोपाल', 'Plot 7  Sector-3   Raipur', None]
    states = ['Madhya Pradesh', 'Chhattisgarh', 'Uttar Pradesh', 'Bihar', 'Kerala', '', None]
    gstins = ['23ARBPN1897Q2Z5', '22AAACH1118B1ZK', '09ABCDE1234F1Z5', '', 'X9BADGSTIN00000', None, '22']
    products = [('HP DEF - 1X20L', 20), ('HP DEF - 1X5L', 5), ('TATA MOTORS HP GENUINE DEF 20L', 20), ('NEW PRODUCT (TEST) 10L', 10)]
    gsts = [18, 18, 18, 12, 5, 2.5, 28, 18.5, 0.1, None, '18']
    rates = [1400, 1399.99, 440, 1186.44, 0.01, 99999.99, 1234.5678, None, 0, '1400.00']

    def item():
        name, lpe = R.choice(products)
        paid = R.choice([1, 4, 20, 50, 100, 200, 333, 1000, 25000, 123456])
        if name == 'HP DEF - 1X5L' and R.random() < 0.7: paid *= 4
        foc = R.choice([0, 0, 1, 2, 6, 14, R.randint(0, 50)])
        ea = paid + foc
        if R.random() < 0.2: it = {'item': name, 'ea': ea, 'vol': ea * lpe, 'rate': R.choice(rates), 'gst': R.choice(gsts), 'foc': R.choice([foc, 0]), 'paid': None}
        else: it = {'item': name, 'ea': ea, 'vol': ea * lpe, 'rate': R.choice(rates), 'gst': R.choice(gsts), 'foc': foc, 'paid': paid}
        if R.random() < 0.05: it['rate'] = None
        return it

    out = []
    for i in range(n):
        o = json.loads(json.dumps(base))
        o['items'] = [item() for _ in range(R.randint(1, 5) if R.random() < 0.4 else 1)]
        if R.random() < 0.8: o['items'] = [x for x in o['items'] if x['rate'] not in (None, 0)] or o['items']
        o['total_ea'] = sum(x['ea'] for x in o['items']); o['total_vol'] = sum(x['vol'] for x in o['items'])
        o['direct'] = R.choice([True, False, None, False])
        if o['direct'] is None: del o['direct']
        o['outlet'] = R.choice(names); o['outlet_address'] = R.choice(addrs)
        o['outlet_phone'] = R.choice(['9425188747', '', None, '0755-2345678, 9876543210']); o['outlet_pincode'] = R.choice(['463106', '', None])
        o['state'] = R.choice(states); o['outlet_gstin'] = R.choice(gstins); o['outlet_pan'] = R.choice(['ARBPN1897Q', '', None])
        o['invoice_name'] = R.choice(['HINDUSTAN PETROLEUM CORPORATION LIMITED-MP', 'HPCL (CHHATTISGARH) – RAIPUR REGIONAL OFFICE AND DEPOT', '', None])
        o['invoice_address'] = R.choice(['HPCL INDORE REGIONAL OFFICE, NDORE, NDORE', '', None, 'HPCL REGIONAL OFFICE, ' + 'SECOND FLOOR, COMMERCIAL COMPLEX, ' * R.randint(1, 9)])
        o['invoice_state'] = R.choice(states); o['invoice_gstin'] = R.choice(gstins); o['invoice_pan'] = R.choice(['AAACH1118B', '', None])
        o['sap_code'] = R.choice(['41045629', '', None]); o['ro_code'] = R.choice(['41045629', 'RO-7', None])
        o['voucher_no'] = R.choice(['RCSO2/26-27/36', None, 'RCSO2/26-27/123456']); o['invoice_no'] = R.choice(['RETI/26-27/36', None, ''])
        o['order_date'] = R.choice(['2026-12-02', '2027-01-31 10:00:00', '', None, '02/12/2026'])
        o['district'] = R.choice(['BHOPAL', '', None]); o['ref'] = R.choice(['RE-ORD-002440', 'RE-ORD-(X)'])
        o['doc_token'] = R.choice(['3f402aa7b56fb72cfea7b7bec7192d51', None, 'ffffffffffffffffffffffffffffffff'])
        o['invoice_edits'] = None
        if R.random() < 0.4:
            E = {}
            for f, vals in [('inv_date', ['2026-12-05', '']), ('irn', ['a' * 64, 'IRN-123']), ('ack_no', ['112410123456789']), ('ack_date', ['2026-12-06']),
                            ('buyer_gstin', ['22AAACH1118B1ZK', '23AAACH1118B1ZK', '']), ('buyer_name', ['CORRECTED BUYER (P) LTD']), ('consignee_addr', ['NEW ADDRESS ' * 12]),
                            ('terms_delivery', ['Door delivery within 7 days of payment, unloading by buyer. ' * 3]), ('vehicle_no', ['MP04 AB 1234']),
                            ('destination', ['INDORE']), ('other_ref', ['PO 7788']), ('buyer_state', ['Chhattisgarh', 'Delhi'])]:
                if R.random() < 0.4: E[f] = R.choice(vals)
            if R.random() < 0.5:
                E['items'] = {o['items'][0]['item']: {k: v for k, v in [('rate', R.choice([1500, 1186.44, 99.5])), ('gst', R.choice([12, 18, 5]))] if R.random() < 0.7}}
            o['invoice_edits'] = E or None
        out.append({'id': 'syn%04d' % i, 'order': o})
    return out


def real_orders(base, user, password):
    host = urllib.parse.urlparse(base).hostname
    if host not in ('127.0.0.1', 'localhost'):
        sys.exit('--real runs against the local dev server only (got %s)' % host)
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def call(path, body=None):
        req = urllib.request.Request(base + path, data=json.dumps(body).encode() if body else None, headers={'Content-Type': 'application/json'})
        return json.loads(op.open(req).read())
    if not call('auth.php', {'action': 'login', 'username': user, 'password': password, 'org': 'rohan'}).get('ok'): sys.exit('sign-in failed')
    ids, off = [], 0
    while True:
        j = call('orders.php?action=list&status=approved&limit=200&offset=%d' % off)
        ids += [o['id'] for o in j['orders'] if o.get('created_by') != 'historical-import']
        if not j.get('has_more'): break
        off += 200
    return [{'id': 'real%d' % i, 'order': call('orders.php?action=get&id=%d' % i)['order']} for i in ids]


def canon(b, inflate):
    b = re.sub(rb'/CreationDate \(D:[^)]*\)', b'/CreationDate (X)', b)
    b = re.sub(rb'/ID \[ <[0-9A-F]+> <[0-9A-F]+> \]', b'/ID [X]', b)
    if not inflate: return b
    def unpack(m):
        d, data = m.group(1), m.group(2)
        if b'/FlateDecode' in d: data = zlib.decompress(data)
        return re.sub(rb'/Length \d+', b'/Length L', d) + b'stream\n' + data + b'\nendstream'
    b = re.sub(rb'(<<\n(?:/[^\n]*\n)*?>>\n)stream\n(.*?)\nendstream', unpack, b, flags=re.S)
    b = re.sub(rb'xref\n.*?trailer', b'xref X trailer', b, flags=re.S)
    return re.sub(rb'startxref\n\d+', b'startxref X', b)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--synthetic', type=int, default=400)
    ap.add_argument('--seed', type=int, default=20261203)
    ap.add_argument('--real', action='store_true')
    ap.add_argument('--base', default='http://127.0.0.1:8100/')
    ap.add_argument('--user', default='superadmin')
    ap.add_argument('--password', default=os.environ.get('DOC_COMPARE_PASSWORD', os.environ.get('SA_PASS', 'Admin#12345')))
    a = ap.parse_args()
    if sys.platform != 'darwin': sys.exit('macOS only (JavaScriptCore via osascript)')
    cases = synthetic(a.synthetic, a.seed) + (real_orders(a.base, a.user, a.password) if a.real else [])
    page = a.base + 'index.html'
    work = tempfile.mkdtemp(prefix='doc_compare_')
    cj = os.path.join(work, 'cases.json')
    json.dump(cases, open(cj, 'w'), ensure_ascii=False)
    bad = 0
    for compress in ('0', '1'):
        d = os.path.join(work, 'z' + compress); os.mkdir(d)
        w = subprocess.run(['osascript', '-l', 'JavaScript', os.path.join(HERE, 'web_pdf.js'), SITE, cj, d, page, compress], capture_output=True, text=True)
        s = subprocess.run(['php', os.path.join(HERE, 'server_pdf.php'), SITE, cj, d, page, compress], capture_output=True, text=True)
        if w.returncode or s.returncode or s.stderr.strip():
            print('runner failed:', w.stderr[-2000:], s.stderr[-2000:]); return 2
        wn, sn = w.stdout.strip().split('\n'), s.stdout.strip().split('\n')
        if wn != sn:
            bad += 1
            print('file names / errors differ:', [x for x in zip(wn, sn) if x[0] != x[1]][:10])
        same = diff = 0
        for wf in sorted(glob.glob(d + '/*.web.pdf')):
            sf = wf.replace('.web.pdf', '.srv.pdf')
            if os.path.exists(sf) and canon(open(wf, 'rb').read(), compress == '1') == canon(open(sf, 'rb').read(), compress == '1'): same += 1
            else:
                diff += 1
                if diff <= 5: print('DIFFERENT:', wf, sf)
        bad += diff
        print('%s: %d documents identical, %d different' % ('compressed' if compress == '1' else 'uncompressed', same, diff))
    print('cases: %d (%d synthetic%s); files in %s' % (len(cases), a.synthetic, ', real orders included' if a.real else '', work))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
