// The web's MIS "Upload Excel" (mis.js startUpload / readWorkbook), driven in WebKit by webrun: workbooks are made here with SheetJS (args.files:
// sheets as arrays of rows; a cell {d: 'YYYY-MM-DD'} is a real Excel date, {raw: bytes base64} a file as it is), given to the page's file box, and the
// upload window it opens is read back (summary, sheet line, notes, preview, the choices); then Import is pressed and the request it sends is captured
// (answered with an error: nothing is saved). Returns the files (base64) too, so the server can read the very same bytes.
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 30000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(20); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  const norm = s => s == null ? null : s.replace(/\s+/g, ' ').trim();
  const b64 = u8 => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
  const unb64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
  for (let i = 0; i < 3 && typeof XLSX === 'undefined'; i++) await new Promise(ok => { const sc = document.createElement('script'); sc.src = 'https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js'; sc.onload = ok; sc.onerror = ok; document.head.appendChild(sc); });
  let toastMsg = null, captured = null, confirm = null;
  window.showToast = (m, t) => { toastMsg = { m, t: t || 'ok' }; };
  window.showModal = async o => { confirm = o.body; return true; };
  const realFetch = window.fetch;
  window.fetch = function (url, opt) {
    let b = null;
    if (opt && opt.method === 'POST' && typeof opt.body === 'string') { try { b = JSON.parse(opt.body); } catch (e) {} }
    if (b && b.action) { captured = b; return Promise.resolve(new Response(JSON.stringify({ ok: false, error: 'intercepted' }), { status: 422, headers: { 'Content-Type': 'application/json' } })); }
    return realFetch.apply(this, arguments);
  };
  showTab('mis');
  await waitFor(() => $('mis-up') && $('mis-up').style.display !== 'none' && $('mis-file'));
  const make = f => {
    if (f.raw) return unb64(f.raw);
    const wb = XLSX.utils.book_new();
    for (const [name, rows] of f.sheets) {
      const aoa = rows.map(r => r.map(c => (c && typeof c === 'object' && c.d) ? new Date(c.d + 'T00:00:00Z') : c));
      const ws = XLSX.utils.aoa_to_sheet(aoa, { cellDates: false, UTC: true });
      XLSX.utils.book_append_sheet(wb, ws, name);
    }
    return new Uint8Array(XLSX.write(wb, { type: 'array', bookType: f.csv ? 'csv' : 'xlsx' }));
  };
  const out = [];
  for (const f of args.files) {
    const bytes = make(f);
    toastMsg = null; captured = null; confirm = null;
    const m0 = $('mis-upm'); if (m0) m0.remove();
    const inp = $('mis-file'); const dt = new DataTransfer(); dt.items.add(new File([bytes], f.name)); inp.files = dt.files; inp.dispatchEvent(new Event('change', { bubbles: true }));
    await waitFor(() => $('mis-upm') || (toastMsg && toastMsg.t === 'er'));
    const r = { name: f.name, b64: b64(bytes) };
    const m = $('mis-upm');
    if (!m) { r.error = toastMsg.m; out.push(r); continue; }
    const notes = [...m.querySelectorAll('.mis-note.warn')].map(n => norm(n.textContent));
    r.view = {
      summary: [...m.querySelectorAll('.mis-upsum > div')].map(d => ({ value: norm(d.querySelector('b').textContent), label: norm(d.querySelector('small').textContent) })),
      info: norm(m.querySelectorAll('.mis-upinfo')[0].textContent), notes,
      preview_head: [...m.querySelectorAll('thead th')].map(t => t.textContent), preview: [...m.querySelectorAll('tbody tr')].map(tr => [...tr.children].map(td => td.textContent)),
      modes: [...m.querySelectorAll('input[name="mis-upmode"]')].map(i => ({ value: i.value, checked: i.checked, text: norm(i.parentNode.textContent) })),
      note: norm(m.querySelectorAll('.mis-upinfo')[1].textContent), button: $('mis-upgo').textContent };
    // Import with each choice: the request it sends
    r.sent = {};
    for (const mode of r.view.modes.map(x => x.value)) {
      m.querySelector('input[name="mis-upmode"][value="' + mode + '"]').checked = true;
      captured = null; confirm = null; toastMsg = null;
      $('mis-upgo').click();
      await waitFor(() => captured && toastMsg);
      r.sent[mode] = { body: Object.assign({}, captured, { csrf: undefined }), confirm };
      await sleep(30);
    }
    const mm = $('mis-upm'); if (mm) mm.remove();
    out.push(r);
  }
  window.fetch = realFetch;
  return out;
}
