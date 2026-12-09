// The web's Dashboard and Raw Data (index.html + dash-reports.js), driven in WebKit by webrun, for a list of filter cases (args.cases):
// for each case the filters are set as restoreFilters sets them, applyFilters() draws the page, and what it shows is read back: the filter choices,
// the figure cards, month-over-month changes, target bars, the six charts (Chart.js data), the heatmap, top outlets, the Raw Data table (several sorts,
// "show more"), outlet details, the two CSV files, the Executive Summary document and the Excel reports (dlReport; XLSX.writeFile captured).
// A case may hide columns (args.cases[i].hide): the page then works as for a user with those column permissions (rows without those fields).
// Nothing is saved. Numbers the page writes with toLocaleString() use 'en-IN' (an Indian browser), as the server does.
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 30000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(20); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  const txt = el => el ? el.textContent : null;
  const norm = s => s == null ? null : s.replace(/\s+/g, ' ').trim();
  // the browser's language for toLocaleString(): Indian
  const nl = Number.prototype.toLocaleString;
  Number.prototype.toLocaleString = function (l, o) { return nl.call(this, l === undefined ? 'en-IN' : l, o); };
  await waitFor(() => typeof salesData !== 'undefined' && salesData.length && msState['ms-month']);
  await loadTargets();
  // the page loads SheetJS 0.18.5 and Chart.js from a CDN: load again if that failed (the same files)
  for (let i = 0; i < 3 && typeof XLSX === 'undefined'; i++) await new Promise(ok => { const sc = document.createElement('script'); sc.src = 'https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js'; sc.onload = ok; sc.onerror = ok; document.head.appendChild(sc); });
  if (typeof XLSX === 'undefined') throw new Error('SheetJS could not be loaded (internet?)');
  if (typeof Chart === 'undefined') throw new Error('Chart.js could not be loaded (internet?)');
  _ctrDone = true;   // the count-up shows the final numbers straight away
  const orig = salesData.map(d => Object.assign({}, d));
  const origUser = Object.assign({}, currentUser);
  // downloads: CSV (a Blob link), Excel (XLSX.writeFile), the Executive Summary (window.open + document.write)
  let blob = null, xl = null, toastMsg = null, execHtml = null;
  URL.createObjectURL = b => { blob = b; return 'blob:x'; };
  HTMLAnchorElement.prototype.click = function () {};
  XLSX.writeFile = (wb, name) => { xl = { name, b64: XLSX.write(wb, { type: 'base64', bookType: 'xlsx' }) }; };
  window.showToast = (m, t) => { toastMsg = { m, t }; };
  window.open = () => ({ document: { write: h => { execHtml = h; }, close() {} } });
  window.print = () => {};

  function setF(f) {
    const ok = (id, vals) => (vals || []).filter(v => msState[id] && msState[id].options.some(o => o.value === v));
    msSetSelected('ms-zone', []); msSetSelected('ms-state', []); msSetSelected('ms-ro', []); rebuildStates(); rebuildROs();
    msSetSelected('ms-month', ok('ms-month', f.m));
    msSetSelected('ms-zone', ok('ms-zone', f.z)); rebuildStates();
    msSetSelected('ms-state', ok('ms-state', f.s)); rebuildROs();
    msSetSelected('ms-ro', ok('ms-ro', f.r));
    msSetSelected('ms-item', ok('ms-item', f.i));
    if (msState['ms-orderstatus']) msSetSelected('ms-orderstatus', ok('ms-orderstatus', f.os));
    if (msState['ms-paymentstatus']) msSetSelected('ms-paymentstatus', ok('ms-paymentstatus', f.ps));
    $('f-search').value = f.q || '';
    _sortCol = 'date'; _sortDir = -1;
    applyFilters();
  }
  const opts = id => msState[id] ? msState[id].options.map(o => ({ value: o.value, label: o.label })) : null;
  const sel = id => msState[id] ? msGetSelected(id).slice() : [];
  const tableRows = tb => [...tb.querySelectorAll('tr')].map(tr => [...tr.children].map(td => norm(td.textContent)));
  function rawState() {
    const rows = tableRows($('raw-tbody'));
    let more = null;
    const last = $('raw-tbody').lastElementChild;
    if (last && last.querySelector('button')) { more = norm(last.querySelector('span').textContent); rows.pop(); }
    return { head: [...$('raw-thead').querySelectorAll('th')].map(th => norm(th.textContent.replace(/[▲▼]/g, ''))), arrow: [...$('raw-thead').querySelectorAll('th')].map(th => /▲/.test(th.textContent) ? 1 : /▼/.test(th.textContent) ? -1 : 0),
      rows, more, count: txt($('raw-count')), month: txt($('raw-month-lbl')), dash_count: txt($('dash-raw-count')), dash_rows: $('dash-raw-tbody').children.length };
  }
  async function report(key, arg) {
    xl = null; toastMsg = null;
    dlReport(key, arg || null, null);
    await waitFor(() => xl || (toastMsg && toastMsg.t === 'er'), 20000);
    return xl ? { name: xl.name, b64: xl.b64 } : { error: toastMsg.m };
  }
  async function csv(fn) { blob = null; fn(); await waitFor(() => blob); return { text: await blob.text(), name: null }; }

  const out = [];
  let hidden = null;
  for (const c of args.cases) {
    // a case with hidden columns: the rows lose those fields and the user has them in hidden_cols (as the server sends them)
    const hideKey = JSON.stringify(c.hide || []);
    if (hideKey !== hidden) {
      hidden = hideKey;
      salesData = orig.map(d => { const r = Object.assign({}, d); (c.hide || []).forEach(k => { delete r[k]; }); return r; });
      currentUser = Object.assign({}, origUser, { hidden_cols: c.hide || [] });
      populateFilters();
    }
    setF(c.f);
    const r = { id: c.id };
    r.filters = { months: opts('ms-month'), zones: opts('ms-zone'), states: opts('ms-state'), ros: opts('ms-ro'), items: opts('ms-item'),
      order_status: msState['ms-orderstatus'] ? opts('ms-orderstatus') : null, payment_status: msState['ms-paymentstatus'] ? opts('ms-paymentstatus') : null,
      selected: { m: sel('ms-month'), z: sel('ms-zone'), s: sel('ms-state'), r: sel('ms-ro'), i: sel('ms-item'), os: sel('ms-orderstatus'), ps: sel('ms-paymentstatus') } };
    r.metrics = [...$('metrics-row').querySelectorAll('.mc')].map(m => ({ label: norm(m.querySelector('.lbl').textContent), value: norm(txt(m.querySelector('.val'))), sub: norm(txt(m.querySelector('.sub'))) }));
    const ta = $('trend-alerts');
    r.mom = ta.style.display === 'none' ? null : { head: norm(ta.querySelector('span').textContent), alerts: [...ta.querySelectorAll('div[style*="min-width:140px"]')].map(a => norm(a.textContent)) };
    const tb = $('target-bars');
    r.targets = tb.style.display === 'none' ? null : [...tb.querySelectorAll(':scope > div[style*="margin-bottom:8px"]')].map(d => ({ text: norm(d.firstElementChild.textContent), width: d.querySelector('div[style*="height:100%"]').style.width }));
    const ch = k => charts[k] ? charts[k].data : null;
    const D = ch('daily'), S = ch('state'), P = ch('product'), PD = ch('product-daily'), RO = ch('ro'), T = ch('trend');
    const pTip = charts['product'] ? charts['product'].options.plugins.tooltip.callbacks.label : null;
    r.charts = {
      cumulative: { labels: D.labels, series: D.datasets.map(s => ({ label: s.label === undefined ? null : s.label, color: s.borderColor === undefined ? null : s.borderColor, data: s.data })) },
      state: { labels: S.labels, data: S.datasets[0].data, colors: S.datasets[0].backgroundColor },
      product: { labels: P.labels, data: P.datasets[0].data, colors: P.datasets[0].backgroundColor, tips: P.labels.map((l, i) => pTip({ label: l, raw: P.datasets[0].data[i] })) },
      product_daily: { labels: PD.labels, series: PD.datasets.map(s => ({ label: s.label, color: s.borderColor, data: s.data })) },
      ro: { labels: RO.labels, data: RO.datasets[0].data },
      trend: { labels: T.labels, data: T.datasets[0].data },
    };
    const hw = $('heatmap-wrap').querySelector('table');
    r.heatmap = hw ? { head: [...hw.rows[0].cells].map(c => norm(c.textContent)), rows: [...hw.rows].slice(1).map(tr => ({ cells: [...tr.cells].map(td => norm(td.textContent)), bg: [...tr.cells].slice(1, -1).map(td => td.style.background), title: [...tr.cells].slice(1, -1).map(td => td.title) })) } : null;
    r.top = { count: txt($('tbl-count')), rows: tableRows($('tbl-outlets')) };
    r.raw = [rawState()];
    for (const s of (c.sorts || [])) {
      if (s.col) toggleSort(s.col);
      if (s.more) rawShowMore(s.more);
      r.raw.push(rawState());
    }
    _rawLimit = RAW_PAGE; _sortCol = 'date'; _sortDir = -1; renderRawTable();
    r.dives = [];
    for (const name of (c.dives || [])) {
      $('od-title').textContent = ''; showOutletDive(name);
      r.dives.push($('od-title').textContent === name ? { title: txt($('od-title')), meta: norm($('od-meta').textContent), cards: [...$('od-summary').children].map(x => norm(x.textContent)),
        months: [...$('od-months').firstElementChild.children].map(x => ({ text: norm(x.textContent), width: x.querySelector('div[style*="height:100%"]').style.width })), rows: tableRows($('od-tbody')) } : null);
      $('outlet-dive-modal').classList.remove('show');
    }
    if (c.csv) { r.dash_csv = await csv(exportDashboardCSV); r.raw_csv = await csv(exportRawDataCSV); }
    if (c.exec) { execHtml = null; exportExecutivePDF(); const dp = new DOMParser().parseFromString(execHtml, 'text/html'); dp.querySelectorAll('script').forEach(s => s.remove()); r.exec = { title: dp.title, text: norm(dp.body.textContent), styles: [...dp.querySelectorAll('[style]')].map(e => e.getAttribute('style')) }; }
    r.reports = {};
    for (const [key, arg] of (c.reports || [])) r.reports[key + (arg ? ':' + arg : '')] = await report(key, arg);
    out.push(r);
  }
  // the server's Executive Summary HTML, read the same way (DOMParser in this page)
  if (args.execParse) out.push({ id: '_parsed', list: args.execParse.map(h => { const dp = new DOMParser().parseFromString(h, 'text/html'); return { title: dp.title, text: norm(dp.body.textContent), styles: [...dp.querySelectorAll('[style]')].map(e => e.getAttribute('style')) }; }) });
  salesData = orig; currentUser = origUser;
  return out;
}
