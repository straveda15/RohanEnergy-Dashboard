// The web's Data Entry and Admin tabs (index.html), driven in WebKit by webrun, read back for entry_compare.py. Nothing is saved.
//   args.page 'entry' (a Data Entry account): the form's choices, the state -> zone / regions behaviour (entrySyncZone), the suggestions, the queued
//     entry's editor, and each upload file (args.files, made here with SheetJS) read by entryProcessFile: the rows, the duplicate marks, the message.
//   args.page 'admin' (the Rohan Energy Super Admin): the "Add single entry" choices after ref_lists (fillAdminForm / syncZoneFromState), the inline
//     editor's choices (editCellHtml), the bulk bar, the targets' and the user manager's lists, the columns, and the "All entries" table for each
//     filter case (args.cases).
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 30000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(20); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  const norm = s => s == null ? null : s.replace(/\s+/g, ' ').trim();
  const b64 = u8 => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
  const unb64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
  const nl = Number.prototype.toLocaleString;
  Number.prototype.toLocaleString = function (l, o) { return nl.call(this, l === undefined ? 'en-IN' : l, o); };
  await waitFor(() => typeof currentUser !== 'undefined' && currentUser && msState['ms-month']);
  await reloadSalesNow();
  for (let i = 0; i < 3 && typeof XLSX === 'undefined'; i++) await new Promise(ok => { const sc = document.createElement('script'); sc.src = 'https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js'; sc.onload = ok; sc.onerror = ok; document.head.appendChild(sc); });
  if (typeof XLSX === 'undefined') throw new Error('SheetJS could not be loaded (internet?)');
  let toastMsg = null;
  window.showToast = (m, t) => { toastMsg = { m, t: t || '' }; };
  const opts = id => [...$(id).options].filter(o => o.value !== '').map(o => o.value);
  const optsOf = html => { const t = document.createElement('table'); t.innerHTML = '<tbody><tr>' + html + '</tr></tbody>'; return [...t.querySelectorAll('option')].map(o => o.value); };
  const lists = () => ({ outlets: opts('dl-outlets'), districts: opts('dl-districts'), sales_areas: opts('dl-salesareas'), ro_codes: opts('dl-rocodes') });
  const out = { page: args.page };

  if (args.page === 'entry') {
    showTab('entry');
    out.form = { states: opts('e-state'), zones: opts('e-zone'), ros: opts('e-ro'), items: opts('e-item') };
    out.sync = [];
    for (const st of out.form.states.concat([''])) {
      $('e-state').value = st; $('e-zone').value = ''; entrySyncZone();
      out.sync.push({ state: st, zone: $('e-zone').value, ros: opts('e-ro') });
    }
    out.lists = lists();
    entryQueue = [{ date: '2026-07-01', outlet: 'X', district: '', state: 'Bihar', ro: 'PATNA RET RO', zone: 'East Central Zone', item: 'HP DEF - 1X20L', ea: 1, vol: 20 }];
    startQueueEdit(0);
    out.queue_edit = { states: opts('eq-state'), zones: opts('eq-zone'), ros: opts('eq-ro'), items: opts('eq-item') };
    cancelQueueEdit(); entryQueue = []; renderEntryQueue();
    const make = f => {
      if (f.raw) return unb64(f.raw);
      const wb = XLSX.utils.book_new();
      for (const [name, rows] of f.sheets) {
        const aoa = rows.map(r => r.map(c => (c && typeof c === 'object' && c.d) ? new Date(c.d + 'T00:00:00Z') : c));
        const ws = XLSX.utils.aoa_to_sheet(aoa, { cellDates: false, UTC: true });
        if (f.fmt) for (const [ref, z] of Object.entries(f.fmt)) if (ws[ref]) ws[ref].z = z;
        XLSX.utils.book_append_sheet(wb, ws, name);
      }
      return new Uint8Array(XLSX.write(wb, { type: 'array', bookType: f.csv ? 'csv' : 'xlsx' }));
    };
    // index.html never declares editingUploadIdx (renderEntryUploadPreview then fails with "Can't find variable" and the web shows "File error: ..."):
    // declared here as the code means it (let editingUploadIdx = -1), the fix proposed for the web; the app works that way.
    window.editingUploadIdx = -1;
    out.files = [];
    for (const f of args.files) {
      const bytes = make(f);
      toastMsg = null; entryUploadData = []; renderEntryUploadPreview();
      entryProcessFile(new File([bytes], f.name));
      await waitFor(() => toastMsg);
      const r = { name: f.name, b64: b64(bytes), toast: toastMsg };
      if (toastMsg.t !== 'er') { r.rows = entryUploadData.map(d => Object.assign({}, d)); r.dup = entryUploadData.map(d => !!checkDuplicate(d)); r.preview = $('entry-upload-count').textContent; }
      out.files.push(r);
    }
    entryUploadData = []; renderEntryUploadPreview();
    return out;
  }

  // ── admin ──
  showTab('admin');
  await loadRefLists(); fillAdminForm();
  out.form = { states: opts('a-state'), zones: opts('a-zone'), ros: opts('a-ro'), items: opts('a-item') };
  out.sync = [];
  for (const st of out.form.states.concat([''])) {
    $('a-state').value = st; syncZoneFromState();
    out.sync.push({ state: st, zone: $('a-zone').value, ros: opts('a-ro') });
  }
  out.lists = lists();
  // the inline editor's choices for some rows (the row's own value is added when it is not in the list)
  out.edit = [];
  const pick = [0, 1, Math.floor(salesData.length / 2), salesData.length - 1].filter(i => i >= 0 && i < salesData.length);
  const odd = Object.assign({}, salesData[0] || {}, { state: 'Nowhere State', ro: 'NO SUCH RO', zone: 'Odd Zone', item: 'ODD ITEM', orderStatus: 'Odd', paymentStatus: undefined });
  for (const d of pick.map(i => salesData[i]).concat([odd])) {
    const e = {};
    for (const k of ['state', 'ro', 'zone', 'item', 'orderStatus', 'paymentStatus']) e[k] = optsOf(editCellHtml(d, k));
    out.edit.push({ row: { state: d.state ?? null, ro: d.ro ?? null, zone: d.zone ?? null, item: d.item ?? null }, opts: e });
  }
  out.bulk = { fields: [...$('bulk-field').options].map(o => ({ value: o.value, label: o.textContent })), values: [...$('bulk-value').options].map(o => o.value) };
  out.scope = {};
  for (const s of ['zone', 'state', 'ro']) { $('tgt-scope').value = s; onTgtScopeChange(); out.scope[s] = [...$('tgt-value').options].map(o => o.value); }
  out.new_roles = [...$('new-user-role').options].map(o => ({ value: o.value, label: o.textContent }));
  out.roles = ['superadmin', 'cluster', 'zone', 'state', 'ro', 'entry'].map(r => ({ value: r, label: ROLE_LBL[r] || r }));
  out.cols = COL_DEFS.map(c => ({ key: c.key, label: c.label }));
  // the "All entries" table for each filter case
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
    applyFilters();
  }
  out.tables = [];
  for (const c of args.cases) {
    setF(c); renderAdminTable();
    const head = [...$('admin-thead').querySelectorAll('th')].map(th => norm(th.textContent));
    const rows = [...$('admin-tbody').querySelectorAll('tr')].map(tr => {
      const d = salesData[+tr.dataset.idx], tds = [...tr.children];
      return { id: d.id ?? null, notes: d.notes ?? null, cells: tds.slice(1, -1).map(td => norm(td.textContent)) };
    });
    out.tables.push({ f: c, count: $('admin-count').textContent, month: $('admin-month-label').textContent, head: head.slice(1, -1), rows });
  }
  return out;
}
