// The web's own reading of an uploaded sheet, driven in WebKit by webrun: the bulk order upload (orders.js openBulk / bulkFile / bulkRead, the rows it sends
// are intercepted) and the FOC page's Excel upload (focLoadFile / focReadSheet, the rows it puts in the list). The files are made here with SheetJS
// (random layouts, values, sheet names, CSV) plus the ones given in args (base64); every file goes back to the caller for the server to read.
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 15000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(15); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  if (!window.XLSX) await new Promise((ok, no) => { const s = document.createElement('script'); s.src = 'xlsx.mini.min.js'; s.onload = ok; s.onerror = no; document.head.appendChild(s); });
  let seed = args.seed || 1;
  const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
  const pick = a => a[Math.floor(rnd() * a.length)];
  const b64 = u8 => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
  const unb64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
  let captured = null;
  const realFetch = window.fetch;
  window.fetch = function (url, opt) {
    let b = null;
    if (opt && opt.method === 'POST' && typeof opt.body === 'string') { try { b = JSON.parse(opt.body); } catch (e) {} }
    if (b && b.action === 'bulk') { captured = b; return Promise.resolve(new Response(JSON.stringify({ ok: false, error: 'intercepted' }), { status: 422, headers: { 'Content-Type': 'application/json' } })); }
    return realFetch.apply(this, arguments);
  };

  // ── the files ──
  const files = [];
  const book = (sheets, type) => { const wb = XLSX.utils.book_new(); sheets.forEach(([n, aoa, opt]) => XLSX.utils.book_append_sheet(wb, XLSX.utils.aoa_to_sheet(aoa, opt || {}), n)); return new Uint8Array(XLSX.write(wb, { bookType: type || 'xlsx', type: 'array' })); };
  const csv = aoa => new TextEncoder().encode(XLSX.utils.sheet_to_csv(XLSX.utils.aoa_to_sheet(aoa)));
  const today = new Date(), iso = d => d.toISOString().slice(0, 10);
  const SAPS = args.saps || ['41000048'];
  const bulkVal = {
    date: () => pick([iso(today), today.getDate() + '-' + (today.getMonth() + 1) + '-' + today.getFullYear(), String(today.getDate()).padStart(2, '0') + '/' + String(today.getMonth() + 1).padStart(2, '0') + '/' + String(today.getFullYear()).slice(2),
      Math.floor(today.getTime() / 86400000) + 25569, Math.floor(today.getTime() / 86400000) + 25569 + 0.5, '2026-1-5', '', null, 'tomorrow', 46000, '31.12.2026', true]),
    name: () => pick(['M/S IBRAHIM ALI', 'Some outlet', '', null, '  spaced  ', 12345]),
    pack: () => pick([20, '20', 5, '', null, 'twenty', 20.5]),
    qty: () => pick([54, '54', 100, 0, -3, 1.5, '', null, '1,000', 12, 15, 'abc', true, 1e9]),
    foc: () => pick([3, '3', '', null, 'x', 6]),
    brand: () => pick(['HP DEF', 'TATA HP', 'hp def 5l', 'TATA 5L', '', null, 'Castrol', 'HPDEF', '  Tata Motors HP  ']),
    sap: () => pick(SAPS.map(Number).concat(SAPS, SAPS.map(s => s + ' | ' + 'Outlet name'), ['', null, 'ABC', 41000048.0004, '41000048.0', 99999999]))
  };
  for (let k = 0; k < args.n; k++) {
    const head = pick([['PO Date', 'NAME', 'Pack Size (Ltr)', 'ORDER Qty (EA)', 'FOC Qty', 'Brand', 'SAP_CODE'], ['SAP_CODE', 'Brand', 'ORDER Qty', 'PO Date'], ['Order Date', 'Outlet Name', 'Qty', 'FOC', 'brand', 'sap code', 'Pack size'],
      ['PO Date', 'ORDER Qty', 'Brand'], ['Date', 'Quantity', 'BRAND', 'SAP-CODE', 'Date']]);
    const aoa = [];
    for (let i = 0, n = Math.floor(rnd() * 4); i < n; i++) aoa.push(pick([['Bulk order'], [], ['Made for X', null, 'note'], [null]]));
    aoa.push(head);
    const key = h => String(h).toLowerCase().replace(/[^a-z0-9]/g, '');
    for (let r = 0, n = Math.floor(rnd() * 12); r < n; r++) {
      if (rnd() < 0.12) { aoa.push(pick([[], ['HP DEF'], [null, null], ['Total', null, 500]])); continue; }
      aoa.push(head.map(h => { const kk = key(h); return /date/.test(kk) ? bulkVal.date() : /name/.test(kk) ? bulkVal.name() : /pack/.test(kk) ? bulkVal.pack() : /qty|quantity/.test(kk) && !/foc/.test(kk) ? bulkVal.qty() : /foc/.test(kk) ? bulkVal.foc() : /brand/.test(kk) ? bulkVal.brand() : /sap/.test(kk) ? bulkVal.sap() : null; }));
    }
    const kind = pick(['xlsx', 'xlsx', 'xlsx', 'csv', 'names', 'dates']);
    if (kind === 'csv') files.push({ kind: 'bulk', name: 'bulk' + k + '.csv', bytes: csv(aoa) });
    else if (kind === 'names') files.push({ kind: 'bulk', name: 'bulk' + k + '.xlsx', bytes: book([[pick(['Instructions', 'Sheet1', 'Lists']), [['not this one'], ['SAP_CODE'], [1]]], [pick(['DEF Order', 'def  order 2', 'DEFORDER', 'Orders']), aoa]]) });
    else if (kind === 'dates') files.push({ kind: 'bulk', name: 'bulk' + k + '.xlsx', bytes: book([['DEF Order', aoa.map(r => r.map(c => c === iso(today) ? new Date(today.getFullYear(), today.getMonth(), today.getDate()) : c)), { cellDates: true }]]) });
    else files.push({ kind: 'bulk', name: 'bulk' + k + pick(['.xlsx', '.XLSX', '.xlsx']), bytes: book([[pick(['DEF Order', 'Sheet1']), aoa]]) });
  }
  for (let k = 0; k < args.nfoc; k++) {
    const layout = pick(['formula', 'chart', 'bare', 'bad']);
    let aoa;
    const vals = () => { const out = [], n = Math.floor(rnd() * 8); for (let i = 0; i < n; i++) out.push([pick([20, 33, 54, 100, 200, 54, 1.5, 0, -1, '33']), pick([0, 1, 3, 6, 14, 2.5, -2, '3'])]); return out; };
    if (layout === 'formula') { aoa = [['Sr. No.', '', 'Quantity', 'FOC', 'Total Quantity'], [1, '', 2, 3, 4], [], ['', '', '', 'As per Price List', '2+3']]; vals().forEach(([p, f], i) => aoa.push([i + 1, pick(['HP DEF - 1X20L', '', null]), p, f, typeof p === 'number' && typeof f === 'number' ? p + f : null])); }
    else if (layout === 'chart') { aoa = [['Brand Name', 'Purchase Quantity in EA', 'Free Quantity (in EA)']]; vals().forEach(([p, f]) => aoa.push([pick(['HP DEF', '', null]), p, f])); }
    else if (layout === 'bare') { aoa = [['Qty', 'FOC']]; vals().forEach(r => aoa.push(r)); }
    else aoa = [['Item', 'Count'], [1, 2]];
    const ext = pick(['xlsx', 'xlsx', 'csv', 'txt']);
    files.push({ kind: 'foc', name: 'foc' + k + '.' + ext, bytes: ext === 'csv' || ext === 'txt' ? csv(aoa) : book([['FOC', aoa]]) });
  }
  for (const f of args.extra || []) files.push({ kind: f.kind, name: f.name, bytes: unb64(f.b64) });

  // ── the web reads them ──
  const out = [];
  const setFile = (inp, f) => { const dt = new DataTransfer(); dt.items.add(new File([f.bytes], f.name)); inp.files = dt.files; inp.dispatchEvent(new Event('change', { bubbles: true })); };
  for (const f of files) {
    const r = { kind: f.kind, name: f.name, b64: b64(f.bytes) };
    try {
      if (f.kind === 'bulk') {
        showTab('neworder');
        await waitFor(() => $('tab-neworder').querySelector('[data-act="bulk"]'));
        $('tab-neworder').querySelector('[data-act="bulk"]').click();
        await waitFor(() => $('om-bulk-file'));
        captured = null;
        setFile($('om-bulk-file'), f);
        await waitFor(() => captured || ($('om-bulk-msg') && $('om-bulk-msg').textContent));
        await sleep(20);
        r.rows = captured ? captured.rows : null;
        r.error = captured ? null : $('om-bulk-msg').textContent;
        $('om-overlay').classList.remove('show');
      } else {
        showTab('foc');
        const pid = args.focPid;
        await waitFor(() => document.querySelector(`[data-foc="file"][data-pid="${pid}"]`));
        const card = $('om-foc-' + pid);
        const before = JSON.stringify(OM.focDraft[pid].rows);
        const e0 = $('om-foc-e-' + pid); if (e0) e0.textContent = '';
        setFile(card.querySelector('[data-foc="file"]'), f);
        await waitFor(() => JSON.stringify(OM.focDraft[pid].rows) !== before || ($('om-foc-e-' + pid) && $('om-foc-e-' + pid).textContent) || OM.focDraft[pid].dirty);
        await sleep(20);
        const err = $('om-foc-e-' + pid) ? $('om-foc-e-' + pid).textContent : '';
        r.error = err || null;
        r.rows = err ? null : OM.focDraft[pid].rows.map(x => ({ p: x.p, f: x.f }));
        const rs = document.querySelector(`#om-foc-${pid} [data-act="foc-reset"]`); if (rs) rs.click();
        await sleep(10);
      }
    } catch (e) { r.fail = String(e.message || e); }
    out.push(r);
  }
  window.fetch = realFetch;
  return out;
}
