// The web's Users & Zones, Regional Officers and Outlet Profiles pages, driven in WebKit by webrun (args.mode):
//  zones   - Users & Zones for each filter: cards, groups (closed, then all open), orphans, the Add Regional Officer list, Super Admins, passwords (eye pressed)
//  team    - a Zone Officer's Regional Officers page
//  forms   - the add / edit forms of Zone Officers, Regional Officers and Super Admins: what they show, the options as other choices are made, and what Save sends
//  officer - the officer import: sheets made here with SheetJS, read by the page (impFile), the dry run it asks for, the table, and the logins workbook
//  outlets - Outlet Profiles: the list for each filter / page, the SAP number hint, an uploaded outlet sheet, the login sheet
// Saving requests are intercepted (captured, answered with an error): nothing is changed. Reading requests (and the import's dry run) go to the server.
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 20000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(15); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  const txt = el => el ? el.textContent : null;
  const READS = ['outlet_list', 'outlet_lookup', 'list_users', 'list_sales_areas'];
  let captured = [], pending = 0;
  const realFetch = window.fetch;
  window.fetch = function (url, opt) {
    let b = null;
    if (opt && opt.method === 'POST' && typeof opt.body === 'string') { try { b = JSON.parse(opt.body); } catch (e) {} }
    if (b && b.action && !READS.includes(b.action) && !(b.action === 'import_officers' && b.dry_run)) {
      captured.push(b);
      return Promise.resolve(new Response(JSON.stringify({ ok: false, error: 'intercepted' }), { status: 422, headers: { 'Content-Type': 'application/json' } }));
    }
    if (b && b.action === 'import_officers') captured.push(b);
    pending++;
    return realFetch.apply(this, arguments).finally(() => { pending--; });
  };
  const idle = async () => { await sleep(30); await waitFor(() => pending === 0); await sleep(30); };
  function press(sec, act, data) { const b = document.createElement('button'); b.dataset.act = act; Object.assign(b.dataset, data || {}); sec.appendChild(b); b.click(); b.remove(); }
  const change = (el, v) => { el.value = v; el.dispatchEvent(new Event('change', { bubbles: true })); };
  const opts = sel => sel ? [...sel.options].map(o => ({ value: o.value, text: o.textContent, selected: o.selected })) : null;
  // the texts of a cell, one per top-level piece (a cell's lines)
  const parts = td => { const v = td.querySelector(':scope > .om-v'); return [...(v || td).childNodes].map(n => n.textContent.trim()).filter(Boolean); };   // (labelCells wraps a cell in .om-v)
  const eyes = root => root.querySelectorAll('[data-act="pw-show"],[data-act="out-pw"]').forEach(b => b.click());
  const table = root => {
    const t = root && root.querySelector('table');
    if (!t) return null;
    return [...t.querySelectorAll('tbody tr')].map(tr => [...tr.children].filter(td => !td.querySelector('.om-acts') && !td.querySelector('input[type=checkbox]')).map(parts));
  };
  const b64 = u8 => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
  const unb64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
  const loadXlsx = async () => { if (!window.XLSX) await new Promise((ok, no) => { const s = document.createElement('script'); s.src = 'xlsx.mini.min.js'; s.onload = ok; s.onerror = no; document.head.appendChild(s); }); };
  const setFile = (inp, bytes, name) => { const dt = new DataTransfer(); dt.items.add(new File([bytes], name)); inp.files = dt.files; inp.dispatchEvent(new Event('change', { bubbles: true })); };
  // the zone / state picker: zones with their head box and the boxes under it
  const picker = box => box ? [...box.querySelectorAll('.om-zpz')].map(z => {
    const h = z.querySelector('[data-zp-zone]');
    return { name: z.querySelector('.om-zph b').textContent, zone: txt(z.querySelector('.om-zph .om-sub')) || '', head: h.indeterminate ? 'some' : h.checked ? 'all' : 'none',
      regions: [...z.querySelectorAll('[data-zp-ro]')].map(i => ({ value: i.value, name: i.parentNode.textContent.trim(), on: i.checked })) };
  }) : null;
  const pagesOn = root => { const b = root.querySelector('.om-pages'); return b ? [...b.querySelectorAll('input[data-pg]')].map(i => ({ id: i.dataset.pg, label: i.parentNode.textContent.trim(), on: i.checked })) : null; };
  const saBoxRead = id => { const b = $(id); if (!b) return null; return { hint: txt(b.querySelector('.om-hint')), count: txt(b.querySelector('.om-distcount')), list: [...b.querySelectorAll('.om-distset input')].map(i => ({ value: i.value, on: i.checked })) }; };
  const out = {};

  if (args.mode === 'zones' || args.mode === 'forms') {
    showTab('zones');
    await waitFor(() => $('om-ug-title') && $('tab-zones').querySelector('.om-zc'));
    await idle();
  }

  if (args.mode === 'zones') {
    const sec = $('tab-zones');
    out.cards = [...sec.querySelectorAll('.om-zc')].map(c => ({ zone: c.querySelector('.om-zh b').textContent, count: c.querySelector('.om-count').textContent,
      officers: [...c.querySelectorAll('.om-zrow')].filter(r => r.querySelector('b')).map(r => ({ org_short: r.querySelector('.om-chip').textContent, label: r.querySelector('b').textContent, sub: r.querySelector('.om-sub').textContent })),
      more: [...c.querySelectorAll('.om-zrow')].filter(r => !r.querySelector('b') && !r.classList.contains('warn')).map(r => r.textContent)[0] || '',
      warnings: [...c.querySelectorAll('.om-zrow.warn')].map(r => r.textContent) }));
    const cv = sec.querySelector(':scope > .om-note.warn');
    out.convert = cv ? { title: cv.querySelector('b').textContent, text: cv.textContent } : null;
    const rp = $('om-ra-parent');
    out.parents = rp ? opts(rp).slice(1).map(o => ({ username: o.value, label: o.text })) : null;
    out.parents_empty = rp ? '' : txt($('om-ra-box').querySelector('.om-empty'));
    out.org_filter = opts(sec.querySelector('select[data-uf="org"]'));
    out.zone_filter = opts(sec.querySelector('select[data-uf="zone"]'));
    const st = [...sec.querySelectorAll('.tc')].find(t => /^Super Admins/.test(txt(t.querySelector('h3')) || ''));
    out.super_admins = st ? { title: st.querySelector('h3').textContent, rows: [...st.querySelectorAll('tbody tr')].map(tr => { const td = [...tr.children];
      return { label: td[0].textContent, username: td[1].textContent, type: td[2].textContent, states: td[3].textContent, states_title: td[3].querySelector('[title]') ? td[3].querySelector('[title]').title : null, created_by: td[4].textContent, you: !!td[5].querySelector('.om-sub') }; }) } : null;
    const readGroups = () => [...$('om-ug-list').querySelectorAll(':scope > .om-ug')].map(g => {
      const head = g.querySelector('.om-ugh'), orphan = !head.querySelector('.om-ugt');
      const r = { orphan, open: g.classList.contains('open'), title: head.querySelector('.om-ugi b').textContent, sub: txt(head.querySelector('.om-ugi .om-sub')), n: txt(head.querySelector('.om-ugn')) };
      if (!orphan) { r.username = txt(head.querySelector('.om-ugu')); r.chip = txt(head.querySelector('.om-chip')); r.pw = parts(head.querySelector('.om-ugp')); }
      const body = g.querySelector('.om-ugb');
      r.rows = body ? table(body) : null;
      r.empty = body ? txt(body.querySelector(':scope > .om-empty')) : null;
      return r;
    });
    out.views = [];
    for (const f of args.filters) {
      OM.filters.zones = { org: f.org, zone: f.zone, q: f.q };
      OM.ugOpen = new Set();
      press(sec, 'ug-none');
      const v = { f, title: $('om-ug-title').textContent, summary: [...$('om-ug-sum').querySelectorAll('.om-ugs')].map(s => s.textContent), empty: txt($('om-ug-list').querySelector(':scope > .om-empty')) };
      eyes($('om-ug-list'));
      v.closed = readGroups();
      press(sec, 'ug-all');
      eyes($('om-ug-list'));
      v.opened = readGroups();
      out.views.push(v);
    }
  }

  if (args.mode === 'team') {
    showTab('team');
    await waitFor(() => $('tab-team').querySelector('.tc h3'));
    await idle();
    const sec = $('tab-team');
    eyes(sec);
    out.intro = sec.querySelector('.as .om-psub').textContent;
    out.title = sec.querySelector('.tc h3').textContent;
    out.rows = table(sec.querySelector('.tc'));
    out.empty = txt(sec.querySelector('.tc .om-empty'));
    out.regions = opts($('om-rn-ro')).slice(1).map(o => ({ value: o.value, name: o.text }));
    // a region chosen: its sales areas, none ticked
    out.sa = [];
    for (const r of out.regions.slice(0, 4)) { change($('om-rn-ro'), r.value); out.sa.push({ region: r.value, box: saBoxRead('om-rn-sa') }); }
    // Save with nothing filled / with a region and sales areas: the checks and what is sent
    out.add = [];
    for (const c of args.adds || []) {
      $('om-rn-name').value = c.label; $('om-rn-user').value = c.username; $('om-rn-pass').value = c.password;
      change($('om-rn-ro'), c.ro);
      [...document.querySelectorAll('#om-rn-sa .om-distset input')].forEach(i => { i.checked = c.sales_areas.includes(i.value); });
      captured = [];
      press(sec, 'regional-add');
      await sleep(60);
      out.add.push({ err: txt($('om-rn-err')), sent: captured[0] || null });
    }
  }

  if (args.mode === 'forms') {
    const sec = $('tab-zones'), ov = $('om-overlay');
    out.nu = { orgs: opts($('om-nu-org')), zones: picker($('om-nu-zp')) };
    out.sa_add = $('om-sa-org') ? { types: opts($('om-sa-org')), states: picker($('om-sa-zp')) } : null;
    // Add Regional Officer: the regions of each Zone Officer
    out.ra = [];
    if ($('om-ra-parent')) for (const o of opts($('om-ra-parent')).slice(1)) {
      change($('om-ra-parent'), o.value);
      out.ra.push({ parent: o.value, regions: opts($('om-ra-ro')).slice(1).map(x => ({ value: x.value, name: x.text })) });
    }
    if ($('om-ra-parent')) change($('om-ra-parent'), '');
    out.sas = OM.sas;
    out.zo = [];
    for (const u of args.zo) {
      const r = { username: u };
      press(sec, 'user-edit', { user: u });
      await waitFor(() => ov.classList.contains('show') && $('om-ue-name'));
      r.title = ov.querySelector('h3').textContent;
      r.fields = { label: $('om-ue-name').value, username: $('om-ue-user').value, email: $('om-ue-email').value, mobile: $('om-ue-mobile').value };
      r.orgs = opts($('om-ue-org'));
      r.org_hint = txt($('om-ue-org').parentNode.querySelector('.om-hint'));
      r.zones = picker($('om-ue-zp'));
      r.zones_hint = txt($('om-ue-zp').parentNode.querySelector(':scope > .om-hint'));
      r.pages = pagesOn(ov);
      captured = [];
      ov.querySelector('[data-act="user-edit-save"]').click();
      await sleep(80);
      r.err = txt($('om-ue-err')); r.sent = captured[0] || null;
      ov.classList.remove('show'); ov.innerHTML = '';
      out.zo.push(r);
    }
    out.ro = [];
    for (const u of args.ro) {
      const r = { username: u };
      press(sec, 'user-edit', { user: u });
      await waitFor(() => ov.classList.contains('show') && $('om-re-name'));
      r.title = ov.querySelector('h3').textContent;
      r.fields = { label: $('om-re-name').value, username: $('om-re-user').value, email: $('om-re-email').value, mobile: $('om-re-mobile').value };
      r.orgs = opts($('om-re-org'));
      r.parents = opts($('om-re-parent'));
      r.regions = opts($('om-re-ro'));
      r.sa = saBoxRead('om-re-sa');
      r.pages = pagesOn(ov);
      captured = [];
      ov.querySelector('[data-act="regional-edit-save"]').click();
      await sleep(80);
      r.err = txt($('om-re-err')); r.sent = captured[0] || null;
      // every Zone Officer of each organization: the regions it offers
      if ($('om-re-org')) {
        r.by_org = {};
        for (const o of opts($('om-re-org'))) {
          change($('om-re-org'), o.value);
          const ps = opts($('om-re-parent')).slice(1);
          r.by_org[o.value] = [];
          for (const p of ps) { change($('om-re-parent'), p.value); r.by_org[o.value].push({ username: p.value, label: p.text, regions: opts($('om-re-ro')).slice(1).map(x => ({ value: x.value, name: x.text })) }); }
        }
      }
      ov.classList.remove('show'); ov.innerHTML = '';
      out.ro.push(r);
    }
    out.sa = [];
    for (const u of args.sa) {
      const r = { username: u };
      press(sec, 'sa-edit', { user: u });
      await waitFor(() => ov.classList.contains('show') && $('om-se-name'));
      r.title = ov.querySelector('h3').textContent;
      r.fields = { label: $('om-se-name').value, username: $('om-se-user').value, email: $('om-se-email').value, mobile: $('om-se-mobile').value };
      r.states = picker($('om-se-zp'));
      r.pages = pagesOn(ov);
      captured = [];
      ov.querySelector('[data-act="sa-edit-save"]').click();
      await sleep(80);
      r.err = txt($('om-se-err')); r.sent = captured[0] || null;
      // one state unticked: a list is sent instead of "all states"
      const one = ov.querySelector('#om-se-zp [data-zp-ro]:checked');
      if (one) { one.checked = false; one.dispatchEvent(new Event('change', { bubbles: true })); r.states_one_off = picker($('om-se-zp')); captured = []; ov.querySelector('[data-act="sa-edit-save"]').click(); await sleep(80); r.sent_one_off = captured[0] || null; }
      ov.classList.remove('show'); ov.innerHTML = '';
      out.sa.push(r);
    }
  }

  if (args.mode === 'officer') {
    await loadXlsx();
    showTab('zones');
    await waitFor(() => $('om-imp-box') && $('om-imp-file'));
    await idle();
    let wbOut = null;
    const wf = XLSX.writeFile;
    XLSX.writeFile = (w, name) => { wbOut = { b64: XLSX.write(w, { bookType: 'xlsx', type: 'base64' }), name }; };
    out.books = [];
    for (const bk of args.books) {
      const r = { name: bk.name, cases: [] };
      const wb = XLSX.utils.book_new();
      bk.sheets.forEach(s => XLSX.utils.book_append_sheet(wb, XLSX.utils.aoa_to_sheet(s.aoa), s.name));
      const bytes = new Uint8Array(XLSX.write(wb, { bookType: bk.type || 'xlsx', type: 'array' }));
      r.b64 = b64(bytes);
      press($('tab-zones'), 'imp-reset');
      captured = [];
      setFile($('om-imp-file'), bytes, bk.name + '.' + (bk.type || 'xlsx'));
      await waitFor(() => OM.imp && (OM.imp.err || (OM.imp.sheets.length && !OM.imp.busy && (OM.imp.prev || OM.imp.err))));
      await idle();
      const box = $('om-imp-box');
      const read = () => ({ err: OM.imp.err || null, sheets: JSON.parse(JSON.stringify(OM.imp.sheets)), labels: [...box.querySelectorAll('[data-imp-sheet]')].map(s => s.parentNode.querySelector('label').textContent),
        levels: box.querySelector('[data-imp-sheet]') ? opts(box.querySelector('[data-imp-sheet]')).map(o => ({ value: o.value, label: o.text })) : null,
        orgs: opts($('om-imp-org')), by: opts($('om-imp-by')),
        note: txt(box.querySelector('.om-note')), warn: !!box.querySelector('.om-note.warn'), button: txt(box.querySelector('[data-act="imp-create"]')),
        disabled: box.querySelector('[data-act="imp-create"]') ? box.querySelector('[data-act="imp-create"]').disabled : null,
        table: table(box), sent: captured.filter(b => b.action === 'import_officers').map(b => { const x = Object.assign({}, b); delete x.csrf; delete x.action; return x; }).pop() || null,
        prev: OM.imp.prev ? JSON.parse(JSON.stringify(OM.imp.prev)) : null });
      r.cases.push(Object.assign({ set: null }, read()));
      if (OM.imp.sheets.length) for (const c of bk.cases || []) {
        captured = [];
        const settle = async () => { await sleep(30); await waitFor(() => !OM.imp.busy); await idle(); };   // one change at a time, as a person makes them
        if (c.org && $('om-imp-org')) { change($('om-imp-org'), c.org); await settle(); }
        if (c.by) { change($('om-imp-by'), c.by); await settle(); }
        for (const [i, lv] of (c.levels || []).entries()) { const s = box.querySelector(`[data-imp-sheet="${i}"]`); if (s && lv) { change(s, lv); await settle(); } }
        r.cases.push(Object.assign({ set: c }, read()));
      }
      // the logins workbook of a (pretend) finished import: every row "Will be created" as created, with a password
      if (OM.imp.prev && OM.imp.prev.counts.created) {
        const done = JSON.parse(JSON.stringify(OM.imp.prev));
        done.dry_run = false;
        done.results.forEach((x, i) => { if (x.status === 'created') x.password = 'Pw#' + (1000 + i); });
        OM.imp.done = done;
        wbOut = null;
        press($('tab-zones'), 'imp-dl');
        await waitFor(() => wbOut, 8000);
        r.done = done; r.logins = wbOut;
        OM.imp.done = null;
      }
      out.books.push(r);
    }
    XLSX.writeFile = wf;
    press($('tab-zones'), 'imp-reset');
  }

  if (args.mode === 'outlets') {
    await loadXlsx();
    showTab('outlets');
    await waitFor(() => OM.outlets && OM.outlets.data && $('om-ou-table').querySelector('table,.om-empty'));
    await idle();
    const sec = $('tab-outlets'), st = OM.outlets;
    const readList = () => {
      eyes($('om-ou-table'));
      return { title: $('om-ou-title').textContent, btns: txt($('om-ou-btns')), rows: table($('om-ou-table')), pager: txt($('om-ou-table').querySelector('.om-pager .om-psub')),
        pages: [...$('om-ou-table').querySelectorAll('[data-act="out-page"]')].map(b => ({ p: b.dataset.p, text: b.textContent, disabled: b.disabled, cur: b.classList.contains('on') })),
        empty: txt($('om-ou-table').querySelector(':scope > .om-empty')), regions: opts($('om-ou-ro')), zos: opts($('om-ou-zo')), zo_shown: $('om-ou-fzo').style.display !== 'none',
        page: st.page, total: st.data.total };
    };
    out.lists = [];
    for (const f of args.filters) {
      st.q = f.q; st.ro = f.ro; st.zo = f.zo; st.sel = new Set();
      $('om-ou-q').value = f.q;
      press(sec, 'out-page', { p: String(f.page) });
      await sleep(20); await idle();
      out.lists.push({ f, view: readList() });
    }
    // the login sheet of the last filter
    let wbOut = null;
    const wf = XLSX.writeFile;
    XLSX.writeFile = (w, name) => { wbOut = { b64: XLSX.write(w, { bookType: 'xlsx', type: 'base64' }), name }; };
    out.sheets = [];
    for (const f of args.sheet_filters || []) {
      st.q = f.q; st.ro = f.ro; st.zo = f.zo;
      wbOut = null;
      press(sec, 'out-xlsx');
      await waitFor(() => wbOut, 60000);
      out.sheets.push({ f, wb: wbOut });
    }
    XLSX.writeFile = wf;
    st.q = ''; st.ro = ''; st.zo = '';
    // the SAP number hint (Enter = look up now)
    out.hints = [];
    for (const code of args.codes) {
      const sap = $('om-ou-sap'), nm = $('om-ou-name'), pw = $('om-ou-pass');
      st.touched = {}; nm.value = ''; pw.value = '';
      sap.value = code; sap.dispatchEvent(new Event('input', { bubbles: true }));
      sap.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
      await sleep(20); await idle();
      const h = $('om-ou-hint');
      out.hints.push({ code, typed: sap.value, cls: h.className, text: h.textContent, name: nm.value, password: pw.value });
    }
    // Create with the form filled: the checks and what is sent
    out.adds = [];
    for (const c of args.adds || []) {
      $('om-ou-sap').value = c.sap; $('om-ou-name').value = c.name; $('om-ou-pass').value = c.password;
      captured = [];
      press(sec, 'out-add');
      await sleep(60);
      out.adds.push({ c, err: txt($('om-ou-err')), sent: captured.length ? (({ action, sap_code, label, password }) => ({ action, sap_code, label, password }))(captured[0]) : null });
    }
    // an uploaded outlet sheet
    out.reads = [];
    for (const bk of args.books) {
      const wb = XLSX.utils.book_new();
      bk.sheets.forEach(s => XLSX.utils.book_append_sheet(wb, XLSX.utils.aoa_to_sheet(s.aoa), s.name));
      const bytes = new Uint8Array(XLSX.write(wb, { bookType: bk.type || 'xlsx', type: 'array' }));
      st.imp = null;
      setFile($('om-ou-file'), bytes, bk.name + '.xlsx');
      await waitFor(() => st.imp && (st.imp.err || st.imp.rows.length));
      await sleep(20);
      const box = $('om-ou-imp');
      const ps = box.querySelector('.om-psub');
      out.reads.push({ name: bk.name, b64: b64(bytes), err: st.imp.err || null, text: ps ? ps.innerText : null, button: txt(box.querySelector('[data-act="out-upload"]')),
        rows: st.imp.rows, dup: st.imp.dup, bad: st.imp.bad, sheet: st.imp.sheet || null });
    }
    st.imp = null;
  }
  window.fetch = realFetch;
  return out;
}
