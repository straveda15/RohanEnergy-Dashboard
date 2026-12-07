// The web's own "Edit order & rates" form (orders.js renderForm / renderItemRows / updateTotals / rateLink / tryAdd / saveForm), driven in WebKit by webrun.
// For every case: open the form of a pending order, type the actions one by one and record what the form shows after each; then press Save and record
// what it refuses (its own checks) or the request it would send (intercepted: nothing is saved).
async function main(args) {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const waitFor = async (f, ms = 15000) => { const t = Date.now(); while (Date.now() - t < ms) { const v = f(); if (v) return v; await sleep(20); } throw new Error('timeout'); };
  const $ = id => document.getElementById(id);
  let captured = null;
  const realFetch = window.fetch;
  window.fetch = function (url, opt) {
    let b = null;
    if (opt && opt.method === 'POST' && typeof opt.body === 'string') { try { b = JSON.parse(opt.body); } catch (e) {} }
    if (b && b.action === 'save') {
      captured = b;
      return Promise.resolve(new Response(JSON.stringify({ ok: false, error: 'intercepted' }), { status: 422, headers: { 'Content-Type': 'application/json' } }));
    }
    return realFetch.apply(this, arguments);
  };
  const txt = el => el ? el.textContent : null;
  const rowOf = k => document.querySelector(`#om-items-body tr[data-row="${k}"]`);
  function snap() {
    const rows = [...document.querySelectorAll('#om-items-body tr[data-row]')].map(tr => {
      const fh = tr.querySelector('td .om-foc'), q = v => tr.querySelector(v);
      return {
        item: tr.querySelector('td').firstChild.textContent,
        qty: q('.om-qty').value, foc: q('.om-foc-in') ? q('.om-foc-in').value : null,
        rate: q('.om-rate') ? q('.om-rate').value : null, final: q('.om-final') ? q('.om-final').value : null, gst: q('.om-gst') ? q('.om-gst').value : null,
        vol: txt(q('[data-vol]')), amount: txt(q('[data-amt]')), gst_amount: q('[data-gstamt]') ? txt(q('[data-gstamt]')) : null, list_rate: q('[data-rate]') ? txt(q('[data-rate]')) : null,
        foc_note: fh ? fh.childNodes[0].textContent : '', calc_note: fh && fh.querySelector('.om-foc-calc') ? fh.querySelector('.om-foc-calc').textContent : '',
        over_error: txt(q('.om-live-err')) || '', min_error: txt(q('.om-min-err')) || '', ctn_note: q('.om-ctn-note') ? txt(q('.om-ctn-note')) : '',
        available: q('.om-avail') ? txt(q('.om-avail')) : '', manual: tr.dataset.manual === '1',
      };
    });
    return { rows, totals: { ea: txt($('om-tot-ea')), foc: txt($('om-tot-foc')), vol: txt($('om-tot-vol')), amount: txt($('om-tot-amt')), gst: $('om-tot-gst') ? txt($('om-tot-gst')) : null },
             free: $('om-add-item') ? [...$('om-add-item').querySelectorAll('option')].map(o => o.value).filter(Boolean) : [] };
  }
  function type(el, v) { el.value = v; el.dispatchEvent(new Event('input', { bubbles: true })); }
  const out = [];
  for (const c of args.cases) {
    const res = { id: c.id, snaps: [], added: [] };
    try {
      OM.editing = null;
      showTab('approvals');
      await sleep(30);
      const sec = $('tab-approvals'), b = document.createElement('button');
      b.dataset.act = 'edit'; b.dataset.id = c.id; sec.appendChild(b); b.click(); b.remove();
      await waitFor(() => OM.current === 'neworder' && $('om-save') && OM.editing && OM.editing.id === c.id);
      await sleep(30);
      res.open = snap();
      res.sap = $('om-f-sap').value;
      for (const a of c.actions) {
        let ok = true;
        if (a.t === 'qty' || a.t === 'foc' || a.t === 'rate' || a.t === 'final' || a.t === 'gst') {
          const tr = rowOf(a.row), el = tr && tr.querySelector({ qty: '.om-qty', foc: '.om-foc-in', rate: '.om-rate', final: '.om-final', gst: '.om-gst' }[a.t]);
          if (!el || el.disabled) ok = false; else type(el, a.v);
        } else if (a.t === 'blur') {
          const tr = rowOf(a.row), el = tr && tr.querySelector('.om-final');
          if (!el) ok = false; else el.dispatchEvent(new Event('blur'));
        } else if (a.t === 'remove') {
          const tr = rowOf(a.row);
          if (!tr) ok = false; else tr.querySelector('[data-rm]').click();
        } else if (a.t === 'add') {
          const sel = $('om-add-item');
          if (!sel || ![...sel.options].some(o => o.value === a.item)) ok = false;
          else {
            const n0 = document.querySelectorAll('#om-items-body tr[data-row]').length;
            sel.value = a.item; sel.dispatchEvent(new Event('change', { bubbles: true }));
            type($('om-add-ea'), a.v);
            $('om-add-btn').click();
            ok = document.querySelectorAll('#om-items-body tr[data-row]').length > n0;
            if (!ok) { type($('om-add-ea'), ''); sel.value = ''; sel.dispatchEvent(new Event('change', { bubbles: true })); }
          }
        } else if (a.t === 'sap') {
          type($('om-f-sap'), a.v); $('om-f-sap').dispatchEvent(new Event('blur'));
          await sleep(400);
        }
        res.added.push(ok);
        res.snaps.push(snap());
      }
      // Save: the form's own checks, or the request it sends
      captured = null;
      $('om-save').click();
      await sleep(250);
      const errs = {};
      const se = $('om-e-sap_code'), ie = $('om-e-items');
      if (se && se.textContent) errs.sap_code = se.textContent;
      if (ie && ie.textContent) errs.items = ie.textContent;
      document.querySelectorAll('#om-items-body tr[data-row]').forEach(tr => {
        const k = tr.dataset.row;
        tr.querySelectorAll('td').forEach(td => {
          const e = td.querySelector(':scope > .om-field-err:not(.om-live-err):not(.om-min-err)'); if (!e || !e.textContent) return;
          const inp = td.querySelector('input');
          const key = !inp ? null : inp.classList.contains('om-qty') ? 'item' : inp.classList.contains('om-foc-in') ? 'foc' : inp.classList.contains('om-rate') ? 'rate' : inp.classList.contains('om-gst') ? 'gst' : null;
          if (key) errs[key + '_' + k] = e.textContent;
        });
        const g = tr.querySelector('.om-gstp'); if (g && g.parentNode.querySelector(':scope > .om-field-err')) errs['gst_' + k] = g.parentNode.querySelector(':scope > .om-field-err').textContent;
      });
      res.save = captured;
      res.errors = errs;
    } catch (e) { res.error = String(e && e.message || e); }
    out.push(res);
  }
  OM.editing = null;
  window.fetch = realFetch;
  return out;
}
