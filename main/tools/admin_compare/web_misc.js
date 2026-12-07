// The web's own pages, driven in WebKit by webrun (args.mode):
//  figures  - an order's lines on the order page (itemsTable) and in the review (reviewItemsTable)
//  invoice  - the Edit Tax Invoice form (openInvoiceEdit): what it shows, and the corrections its Save sends for typed values
//  prices   - Set prices (openPrices) and the Inventory page's rates card: the boxes, and what Save sends for typed values
//  minimum  - the Inventory page's minimum boxes: hints, own check, what Save sends
//  foc      - the FOC page: every card in view mode, then typing in edit mode, Save's own checks / request, and the "Sheet format" workbook
// Requests that would change something are intercepted (captured, answered with an error): nothing is saved.
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 15000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(20); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  const txt = el => el ? el.textContent : null;
  let captured = [];
  const realFetch = window.fetch;
  window.fetch = function (url, opt) {
    let b = null;
    if (opt && opt.method === 'POST' && typeof opt.body === 'string') { try { b = JSON.parse(opt.body); } catch (e) {} }
    if (b && b.action && !['quote'].includes(b.action)) {
      captured.push(b);
      return Promise.resolve(new Response(JSON.stringify({ ok: false, error: 'intercepted' }), { status: 422, headers: { 'Content-Type': 'application/json' } }));
    }
    return realFetch.apply(this, arguments);
  };
  function type(el, v) { el.value = v; el.dispatchEvent(new Event('input', { bubbles: true })); }
  function press(sec, act, data) { const b = document.createElement('button'); b.dataset.act = act; Object.assign(b.dataset, data || {}); sec.appendChild(b); b.click(); b.remove(); }
  const out = [];
  const rnd = (() => { let s = args.seed || 1; return () => (s = (s * 1103515245 + 12345) % 2147483648) / 2147483648; })();
  const pick = a => a[Math.floor(rnd() * a.length)];

  if (args.mode === 'figures') {
    for (const id of args.ids) {
      const r = { id };
      try {
        showTab(OM.kind === 'rohan' ? 'myorders' : 'allorders');
        await sleep(30);
        const sec = $('tab-' + OM.current);
        OM.detail = null;
        press(sec, 'view', { id: String(id) });
        await waitFor(() => OM.detail && OM.detail.id === id && sec.querySelector('table.om-lines'));
        const t = sec.querySelector('table.om-lines');
        r.items = [...t.querySelectorAll('tbody tr')].map(tr => {
          const td = [...tr.children], f = td[0].querySelector('.om-foc');
          return { item: td[0].firstChild.textContent, cells: td.slice(1).map(x => x.textContent), foc_note: f ? f.childNodes[0].textContent : '', calc_note: f && f.querySelector('.om-foc-calc') ? f.querySelector('.om-foc-calc').textContent : '', tot: tr.classList.contains('tot') };
        });
        const note = t.nextElementSibling;
        r.items_note = note && note.classList.contains('om-sub') ? note.textContent : null;
        OM.detail = null;
        if (args.review.includes(id)) {
          press(sec, 'review', { id: String(id) });
          const rv = await waitFor(() => document.querySelector('#om-overlay.show table.om-rv'));
          r.review = [...rv.querySelectorAll('tbody tr')].map(tr => {
            const td = [...tr.children], c = td[0].querySelector('.om-foc-calc');
            return { item: td[0].firstChild.textContent, cells: td.slice(1).map(x => x.textContent), calc_note: c ? c.textContent : '', tot: tr.classList.contains('tot') };
          });
          r.review_notes = [...document.querySelectorAll('#om-overlay .om-rv ~ .om-sub')].map(e => e.textContent);
          document.querySelector('#om-overlay').classList.remove('show');
        }
      } catch (e) { r.error = String(e.message || e); }
      out.push(r);
    }
  }

  if (args.mode === 'invoice') {
    for (const c of args.cases) {
      const r = { id: c.id };
      try {
        const sec = $('tab-' + (OM.current || 'allorders')) || document.querySelector('.om-section');
        press($('om-overlay'), 'inv-edit', { id: String(c.id) });
        await waitFor(() => document.querySelector('#om-overlay [data-act="inv-edit-save"]') || document.querySelector('#om-overlay .om-empty[style]'));
        const ov = $('om-overlay');
        if (!ov.querySelector('[data-act="inv-edit-save"]')) { r.refused = ov.querySelector('.om-empty').textContent; out.push(r); continue; }
        r.title = ov.querySelector('h3').textContent; r.note = ov.querySelector('.om-msub').textContent;
        r.fields = [...ov.querySelectorAll('[data-ie]')].map(e => ({ key: e.dataset.ie, value: e.value, type: e.tagName === 'TEXTAREA' ? 'area' : e.type }));
        r.items = [...ov.querySelectorAll('[data-ie-item]')].map(e => ({ n: +e.dataset.ieItem, f: e.dataset.f, value: e.value }));
        r.reset = !!ov.querySelector('[data-act="inv-edit-reset"]');
        for (const [k, v] of Object.entries(c.set)) { const e = ov.querySelector(`[data-ie="${k}"]`); if (e) e.value = v; }
        for (const s of c.items) { const e = ov.querySelector(`[data-ie-item="${s.n}"][data-f="${s.f}"]`); if (e) e.value = s.v; }
        r.typed = { fields: Object.fromEntries([...ov.querySelectorAll('[data-ie]')].map(e => [e.dataset.ie, e.value])), items: [...ov.querySelectorAll('[data-ie-item]')].map(e => ({ n: +e.dataset.ieItem, f: e.dataset.f, value: e.value })) };
        captured = [];
        ov.querySelector('[data-act="inv-edit-save"]').click();
        await waitFor(() => captured.length);
        r.edits = captured[0].edits;
        ov.classList.remove('show');
      } catch (e) { r.error = String(e.message || e); }
      out.push(r);
    }
  }

  if (args.mode === 'prices') {
    // the dialog (New Order), then the Inventory card for the Super Admin
    showTab('neworder');
    await waitFor(() => $('tab-neworder').querySelector('[data-act="prices"]'));
    $('tab-neworder').querySelector('[data-act="prices"]').click();
    await waitFor(() => document.querySelector('#om-overlay.show tr[data-pi]'));
    const read = root => [...document.querySelectorAll(root + ' tr[data-pi]')].map(tr => ({ item: tr.dataset.item, dlp: tr.querySelector('.om-p-rate').value, gst: tr.querySelector('.om-p-gst').value }));
    const r = { dialog: read('#om-overlay'), sends: [] };
    for (const c of args.cases) {
      document.querySelectorAll('#om-overlay tr[data-pi]').forEach((tr, k) => { tr.querySelector('.om-p-rate').value = c[k].dlp; tr.querySelector('.om-p-gst').value = c[k].gst; });
      r.typed = (r.typed || []).concat([read('#om-overlay')]);   // what the number boxes hold (the browser blanks what is not a number)
      captured = [];
      document.querySelector('#om-overlay [data-act="prices-save"]').click();
      await waitFor(() => captured.length);
      r.sends.push(captured[0].prices);
    }
    $('om-overlay').classList.remove('show');
    if (OM.kind === 'admin' && !OM.hsuper) {
      showTab('inventory');
      await waitFor(() => document.querySelector('#om-rates-card tr[data-pi]'));
      r.card = read('#om-rates-card');
    }
    out.push(r);
  }

  if (args.mode === 'minimum') {
    showTab('inventory');
    await waitFor(() => $('om-min-ea'));
    for (const c of args.cases) {
      const k = c.which, inp = $(k === 'ea' ? 'om-min-ea' : 'om-min-ctn');
      type(inp, c.v);
      const r = { which: k, v: c.v, actual: inp.value, hint: txt($(k === 'ea' ? 'om-min-lit' : 'om-min-ctn-lit')) };
      captured = [];
      document.querySelector(`#tab-inventory [data-act="${k === 'ea' ? 'min-save' : 'min-save-ctn'}"]`).click();
      await sleep(60);
      r.error = txt($(k === 'ea' ? 'om-e-min_ea' : 'om-e-min_ctn')) || null;
      if (r.error === 'intercepted') r.error = null;
      r.sent = captured.length ? captured[0] : null;
      if (r.sent) { delete r.sent.csrf; delete r.sent.action; }
      out.push(r);
      await sleep(30);
      if (!$('om-min-ea')) await waitFor(() => $('om-min-ea'));
    }
  }

  if (args.mode === 'foc') {
    if (!window.XLSX) await new Promise((ok, no) => { const s = document.createElement('script'); s.src = 'xlsx.mini.min.js'; s.onload = ok; s.onerror = no; document.head.appendChild(s); });
    const wf = XLSX.writeFile;
    let wb = null;
    XLSX.writeFile = (w, name) => { wb = { b64: XLSX.write(w, { bookType: 'xlsx', type: 'base64' }), name }; };
    showTab('foc');
    await waitFor(() => document.querySelector('#om-foc-tabs [data-act="foc-tab"]'));
    const readCard = pid => {
      const card = $('om-foc-' + pid);
      const sum = card.querySelector('.om-foc-sum') ? Object.fromEntries([...card.querySelectorAll('.om-foc-sum > div')].map(d => [d.querySelector('span').textContent, d.querySelector('b').textContent])) : null;
      const rows = [...card.querySelectorAll(`#om-foc-body-${pid} tr[data-i]`)].map(tr => {
        const td = [...tr.children].filter(x => !x.classList.contains('chk') && !x.querySelector('[data-act="foc-row-del"]'));
        const v = x => x.querySelector('input') ? x.querySelector('input').value : x.textContent;
        return { cells: td.map(v), bad: [...tr.querySelectorAll('input.bad')].map(i => i.dataset.foc + tr.dataset.i + ':' + i.title) };
      });
      return { sum, rows, err: txt($('om-foc-e-' + pid)) || null };
    };
    const pids = [...document.querySelectorAll('#om-foc-tabs [data-act="foc-tab"]')].map(b => +b.dataset.pid);
    for (const pid of pids) {
      const r = { pid };
      document.querySelector(`#om-foc-tabs [data-pid="${pid}"]`).click();
      await waitFor(() => $('om-foc-' + pid));
      r.view = readCard(pid);
      // the Sheet format of the saved list
      wb = null;
      document.querySelector(`#om-foc-${pid} [data-act="foc-template"]`).click();
      await waitFor(() => wb, 8000);
      r.template = wb;
      // edit: type, add / remove rows, then Save
      document.querySelector(`#om-foc-${pid} [data-act="foc-edit"]`).click();
      await waitFor(() => document.querySelector(`#om-foc-${pid}.editing`));
      r.steps = [];
      const c = args.cases[pid] || [];
      for (const a of c) {
        const card = $('om-foc-' + pid);
        if (a.t === 'add') document.querySelector(`#om-foc-${pid} [data-act="foc-row-add"]`).click();
        else if (a.t === 'del') { const b = card.querySelector(`[data-act="foc-row-del"][data-i="${a.i}"]`); if (b) b.click(); }
        else if (a.t === 'type') { const s = card.querySelector(`[data-foc="mrp_type"], select[data-foc="type"]`); if (s) { s.value = a.v; s.dispatchEvent(new Event('change', { bubbles: true })); } }
        else { const e = a.t === 'p' || a.t === 'f' ? card.querySelector(`[data-foc="${a.t}"][data-i="${a.i}"]`) : card.querySelector(`[data-foc="${a.t}"]`); if (e) type(e, a.v); }
        await sleep(5);
        const d = OM.focDraft[pid];
        r.steps.push({ card: readCard(pid), draft: { mrp_type: d.mrp_type, mrp: d.mrp, gst: d.gst, dlp: d.dlp, rows: d.rows.map(x => ({ p: x.p, f: x.f })) } });
      }
      // the Sheet format of the list being edited
      wb = null;
      document.querySelector(`#om-foc-${pid} [data-act="foc-template"]`).click();
      await waitFor(() => wb, 8000);
      r.template2 = wb;
      const d0 = OM.focDraft[pid];
      r.before_save = { mrp_type: d0.mrp_type, mrp: d0.mrp, gst: d0.gst, dlp: d0.dlp, rows: d0.rows.map(x => ({ p: x.p, f: x.f })) };
      captured = [];
      document.querySelector(`#om-foc-${pid} [data-act="foc-save"]`).click();
      await sleep(80);
      r.sent = captured.length ? captured[0] : null;
      if (r.sent) { delete r.sent.csrf; delete r.sent.action; }
      r.after_save = readCard(pid);
      r.after_rows = OM.focDraft[pid].rows.map(x => ({ p: x.p, f: x.f }));
      out.push(r);
      // discard
      const rs = document.querySelector(`#om-foc-${pid} [data-act="foc-reset"]`); if (rs) rs.click();
      await sleep(20);
    }
    XLSX.writeFile = wf;
  }
  if (args.mode === 'readxlsx') {   // SheetJS reading workbooks (base64), for comparing two of them
    if (!window.XLSX) await new Promise((ok, no) => { const s = document.createElement('script'); s.src = 'xlsx.mini.min.js'; s.onload = ok; s.onerror = no; document.head.appendChild(s); });
    for (const b64 of args.books) {
      const wb = XLSX.read(b64, { type: 'base64', cellFormula: true });
      out.push(wb.SheetNames.map(n => { const ws = wb.Sheets[n]; const cells = {}; Object.keys(ws).filter(k => k[0] !== '!').sort().forEach(k => { const c = ws[k]; cells[k] = { t: c.t, v: c.v, f: c.f || null }; });
        return { name: n, ref: ws['!ref'] || null, cols: (ws['!cols'] || []).map(c => c && (c.wch != null ? Math.round(c.wch * 1000) / 1000 : c.width)), cells }; }));
    }
  }
  window.fetch = realFetch;
  return out;
}
