/* distributor.js — Distributors and their Purchase Orders (PO) for HP DEF.
 *  - Distributor login: a small portal of its own (Purchase Orders, Inventory); nothing else of the portal opens for it.
 *  - Rohan Energy Super Admin / Admin: the "Purchase Orders" page, the Distributors box of Users & Zones (profiles), and the Distributor wise inventory on the Inventory page.
 * The server side is distributor.php (orders.php?action=po_*). Loaded after orders.js. */
(function(){
'use strict';
/* the few helpers of orders.js that are used here (orders.js keeps its own inside a closure) */
const $=id=>document.getElementById(id);
const esc=s=>String(s==null?'':s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fmtN=n=>Number(n||0).toLocaleString('en-IN');
const MON=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
function fmtDate(d){if(!d)return'—';const m=/^(\d{4})-(\d{2})-(\d{2})/.exec(d);return m?`${+m[3]} ${MON[+m[2]-1]} ${m[1]}`:esc(d);}
function fmtDT(d){if(!d)return'—';const m=/^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})/.exec(d);return m?`${+m[3]} ${MON[+m[2]-1]} ${m[1]}, ${m[4]}:${m[5]}`:esc(d);}
function today(){const d=new Date();return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');}
function toast(msg,type){if(typeof showToast==='function')showToast(msg,type||'ok');}
function setBadge(tab,n){const b=$('om-badge-'+tab);if(!b)return;b.textContent=n;b.style.display=n>0?'':'none';}
async function parse(r){
  let j=null;
  try{j=await r.json();}catch(e){throw new Error('Unexpected response from the server ('+r.status+').');}
  if(!r.ok||!j||!j.ok){const er=new Error((j&&j.error)||'Request failed.');er.fields=j&&j.fields;er.status=r.status;throw er;}
  return j;
}
function labelCells(root){   // the stacked layout of the tables on a phone (same as orders.js)
  root.querySelectorAll('table.om-cards').forEach(t=>{
    const hs=[...t.querySelectorAll('thead th')].map(th=>th.textContent.trim());
    t.querySelectorAll('tbody tr').forEach(tr=>[...tr.children].forEach((td,i)=>{td.setAttribute('data-label',hs[i]||'');td.innerHTML='<div class="om-v">'+td.innerHTML+'</div>';}));
  });
}
const PO_LBL={pending:'Pending approval',approved:'Approved: upload POD',pod:'POD uploaded: confirm payment',paid:'Paid: upload receipt',completed:'Completed',rejected:'Rejected'};
const PO_ADM={pending:'Pending approval',approved:'Approved: waiting for POD',pod:'POD uploaded: waiting for payment',paid:'Paid: waiting for receipt',completed:'Completed',rejected:'Rejected'};
const rs=n=>'₹'+Number(n||0).toLocaleString('en-IN',{minimumFractionDigits:0,maximumFractionDigits:2});
const P={me:null,meta:null,list:[],filter:'',q:'',dists:[],geo:{},fs:{},tab:null};
const isDist=()=>!!(typeof currentUser!=='undefined'&&currentUser&&currentUser.role==='distributor');
const csrf=()=>typeof _csrf==='string'?_csrf:'';
function poGet(params){return fetch('orders.php?'+new URLSearchParams(Object.assign({},params,{_:Date.now()})),{credentials:'same-origin',cache:'no-store'}).then(parse);}
function poPost(action,data){return fetch('orders.php',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/json'},body:JSON.stringify(Object.assign({},data,{action,csrf:csrf()}))}).then(parse);}
function poForm(action,fields,file){
  const fd=new FormData();fd.append('action',action);fd.append('csrf',csrf());Object.keys(fields).forEach(k=>fd.append(k,fields[k]));fd.append('file',file);
  return fetch('orders.php?action='+action,{method:'POST',credentials:'same-origin',body:fd}).then(parse);
}
const pill=s=>`<span class="om-pill p-po-${esc(s)}">${esc((isDist()?PO_LBL:PO_ADM)[s]||s)}</span>`;
function itemsText(p){return p.items.map(i=>`${esc(i.item.replace(/^HP DEF - /,''))} × ${fmtN(i.ea)}`).join(', ');}

/* ── a small modal of our own (works for the Distributor, who has no #om-overlay) ── */
function modal(html,cls){
  closeM();
  const ov=document.createElement('div');ov.id='po-ov';ov.className='om-overlay show';
  ov.innerHTML=`<div class="om-box ${cls||''}" role="dialog" aria-modal="true">${html}</div>`;
  ov.addEventListener('mousedown',e=>{if(e.target===ov)closeM();});
  document.body.appendChild(ov);return ov;
}
function closeM(){const o=$('po-ov');if(o)o.remove();}
document.addEventListener('keydown',e=>{if(e.key==='Escape')closeM();});
function err(id,msg){const e=$(id);if(e)e.textContent=msg||'';}
function fieldErrs(prefix,fields){Object.keys(fields||{}).forEach(k=>err(prefix+k,fields[k]));}
function busy(btn,on){if(btn)btn.disabled=!!on;}

/* ── Purchase Order list (both sides) ── */
async function loadList(){
  const box=$('po-table');if(box&&!P.list.length)box.innerHTML='<div class="om-empty">Loading…</div>';
  try{const j=await poGet({action:'po_list'});P.list=j.pos||[];if(!isDist())setBadge('purchase',j.pending||0);drawList();}
  catch(e){if(box)box.innerHTML=`<div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;}
}
function drawList(){
  const box=$('po-table');if(!box)return;
  const q=P.q.trim().toLowerCase();
  const rows=P.list.filter(p=>(!P.filter||(P.filter==='open'?['approved','pod','paid'].includes(p.status):p.status===P.filter))&&(!q||(p.po_no+' '+p.dist+' '+p.utr+' '+itemsText(p)).toLowerCase().includes(q)));
  const t=$('po-title');if(t)t.textContent=`Purchase Orders (${rows.length})`;
  if(!rows.length){box.innerHTML=`<div class="om-empty">${P.list.length?'No Purchase Order matches.':(isDist()?'You have not placed a Purchase Order yet. Use “New Purchase Order”.':'No Purchase Order has been placed yet.')}</div>`;return;}
  const adm=!isDist();
  box.innerHTML=`<table class="om-cards"><thead><tr><th>PO</th><th>Date</th>${adm?'<th>Distributor</th>':''}<th>Items</th><th class="om-num">Qty (EA)</th><th class="om-num">Amount</th><th>Status</th><th>Actions</th></tr></thead><tbody>${
    rows.map(p=>`<tr><td class="om-ref">${esc(p.po_no)}</td><td>${fmtDate(p.created_at)}</td>${adm?`<td class="om-out"><b>${esc(p.dist)}</b><div class="om-sub">${esc(p.dist_user)}</div></td>`:''}<td class="om-wrap">${itemsText(p)}</td>
      <td class="om-num">${fmtN(p.ea)}</td><td class="om-num">${rs(p.amount)}</td><td>${pill(p.status)}</td>
      <td><div class="om-acts"><button class="om-btn${(adm&&p.status==='pending')||(!adm&&['approved','pod','paid'].includes(p.status))?' p':''}" data-po="open" data-id="${p.id}">${adm&&p.status==='pending'?'Review':'Open'}</button></div></td></tr>`).join('')}</tbody></table>`;
  if(typeof labelCells==='function')labelCells(box);
}
function listPage(sec,title,extra){
  sec.innerHTML=`<div class="filter-bar"><div class="fg"><label>Status</label><select id="po-st"><option value="">All</option><option value="pending">Pending approval</option><option value="open">In progress (approved, POD, payment, receipt)</option><option value="completed">Completed</option><option value="rejected">Rejected</option></select></div>
    <div class="fg"><label>Search</label><input type="text" class="filter-search" id="po-q" placeholder="PO number, distributor, item, UTR…"></div>${extra||''}</div>
    <div class="tc"><div class="th"><h3 id="po-title">${title}</h3></div><div class="tw" id="po-table"><div class="om-empty">Loading…</div></div></div>`;
  $('po-st').value=P.filter;$('po-q').value=P.q;
  $('po-st').addEventListener('change',e=>{P.filter=e.target.value;drawList();});
  $('po-q').addEventListener('input',e=>{P.q=e.target.value;drawList();});
}

/* ── detail / actions ── */
function docRow(p,kind,label){
  const f=p.files&&p.files[kind];
  return `<div class="po-doc"><span>${label}</span>${f?`<a href="orders.php?action=po_download&id=${p.id}&kind=${kind}" target="_blank" rel="noopener">${esc(f.name)}</a> <span class="om-sub">${fmtDT(f.at)}</span>`:'<span class="om-sub">not uploaded yet</span>'}</div>`;
}
function openPo(id){
  const p=P.list.find(x=>x.id===id);if(!p)return;
  const adm=!isDist(),canRate=adm&&p.status==='pending';
  const lines=p.items.map(i=>`<tr><td><b>${esc(i.item)}</b></td><td class="om-num">${fmtN(i.ea)}</td><td class="om-num">${fmtN(i.litres)}</td>
    <td class="om-num">${canRate?`<input type="number" class="po-rate" data-pid="${i.pid}" data-ea="${i.ea}" value="${i.rate_incl}" min="0" step="0.01" style="width:90px;text-align:right">`:rs(i.rate_incl)}</td><td class="om-num" data-amt="${i.pid}">${rs(i.amount)}</td></tr>`).join('');
  let act='';
  if(adm&&p.status==='pending')act=`<div class="om-blk"><div class="k">Your comment <span class="om-opt">(optional when approving, required when rejecting)</span></div><textarea id="po-cmt" maxlength="500" placeholder="Add a comment…"></textarea><div class="om-field-err" id="po-e-comment"></div></div>
    <div class="om-hint">Approving uses up Rohan Energy's stock of these items. The rate (incl. GST per EA) can be changed before approving.</div>`;
  if(!adm&&p.status==='approved')act=`<div class="om-blk"><div class="k">1. Upload the Proof of Delivery</div><input type="file" id="po-file" accept=".pdf,.xls,.xlsx,.doc,.docx,.csv"><div class="om-field-err" id="po-e-file"></div></div>`;
  if(!adm&&p.status==='pod')act=`<div class="om-blk"><div class="k">2. Confirm the payment <span class="om-opt">(you can still replace the POD below until then)</span></div>
    <div class="om-grid" style="grid-template-columns:repeat(3,1fr)"><div class="field"><label>UTR / transaction id *</label><input type="text" id="po-utr" maxlength="40" autocomplete="off"><div class="om-field-err" id="po-e-utr"></div></div>
    <div class="field"><label>Payment date *</label><input type="date" id="po-pdate" max="${today()}" value="${today()}"><div class="om-field-err" id="po-e-pay_date"></div></div>
    <div class="field"><label>Amount paid (₹) *</label><input type="number" id="po-pamt" min="0" step="0.01" value="${p.amount}"><div class="om-field-err" id="po-e-amount"></div></div></div></div>
    <div class="om-blk"><div class="k">Replace the Proof of Delivery <span class="om-opt">(optional)</span></div><input type="file" id="po-file" accept=".pdf,.xls,.xlsx,.doc,.docx,.csv"><div class="om-field-err" id="po-e-file"></div></div>`;
  if(!adm&&p.status==='paid')act=`<div class="om-blk"><div class="k">3. Upload the payment receipt <span class="om-opt">(completes the Purchase Order)</span></div><input type="file" id="po-file" accept=".pdf,.xls,.xlsx,.doc,.docx,.csv,.jpg,.jpeg,.png"><div class="om-field-err" id="po-e-file"></div></div>`;
  const foot=adm&&p.status==='pending'?`<button class="btn-g" data-po="close">Close</button><button class="om-btn-reject" data-po="decide" data-id="${id}" data-ok="0">✕ Reject</button><button class="btn-s" data-po="decide" data-id="${id}" data-ok="1">✓ Approve</button>`
    :!adm&&p.status==='approved'?`<button class="btn-g" data-po="close">Close</button><button class="btn-p" data-po="upload" data-id="${id}" data-kind="pod">Upload POD</button>`
    :!adm&&p.status==='pod'?`<button class="btn-g" data-po="close">Close</button><button class="btn-g" data-po="upload" data-id="${id}" data-kind="pod">Replace POD only</button><button class="btn-p" data-po="pay" data-id="${id}">Confirm payment</button>`
    :!adm&&p.status==='paid'?`<button class="btn-g" data-po="close">Close</button><button class="btn-p" data-po="upload" data-id="${id}" data-kind="payment">Upload receipt</button>`
    :'<button class="btn-g" data-po="close">Close</button>';
  const pay=p.utr?`<div class="po-doc"><span>Payment</span><span>UTR <b>${esc(p.utr)}</b> · ${fmtDate(p.pay_date)} · ${rs(p.pay_amount)}</span></div>`:'';
  modal(`<h3>${esc(p.po_no)} ${pill(p.status)}</h3>
    <div class="om-msub">${adm?`<b>${esc(p.dist)}</b> · `:''}placed ${fmtDT(p.created_at)}${p.remarks?` · “${esc(p.remarks)}”`:''}</div>
    <div class="tw"><table class="om-cards"><thead><tr><th>Item</th><th class="om-num">Qty (EA)</th><th class="om-num">Litres</th><th class="om-num">Rate incl. GST / EA</th><th class="om-num">Amount</th></tr></thead><tbody>${lines}
      <tr><td><b>Total</b></td><td class="om-num"><b>${fmtN(p.ea)}</b></td><td class="om-num"><b>${fmtN(p.litres)}</b></td><td></td><td class="om-num"><b id="po-total">${rs(p.amount)}</b></td></tr></tbody></table></div>
    ${p.status==='rejected'?`<div class="om-sub rej">Rejected by ${esc(p.decided_by)}${p.review_comment?': '+esc(p.review_comment):''}</div>`:(p.decided_at?`<div class="om-sub">Approved by ${esc(p.decided_by)} · ${fmtDT(p.decided_at)}${p.review_comment?' · “'+esc(p.review_comment)+'”':''}</div>`:'')}
    <div class="po-docs">${docRow(p,'pod','Proof of Delivery')}${pay}${docRow(p,'payment','Payment receipt')}</div>
    ${act}
    ${p.log&&p.log.length?`<details class="po-log"><summary>History (${p.log.length})</summary>${p.log.map(l=>`<div class="om-sub">${fmtDT(l.at)} · ${esc(l.action)} · ${esc(l.by)}${l.note?' · '+esc(l.note):''}</div>`).join('')}</details>`:''}
    <div class="om-foot">${foot}</div>`,'om-po');
  document.querySelectorAll('#po-ov .po-rate').forEach(inp=>inp.addEventListener('input',recalc));
}
function recalc(){
  let tot=0;
  document.querySelectorAll('#po-ov .po-rate').forEach(inp=>{const a=(+inp.value||0)*(+inp.dataset.ea);tot+=a;const c=document.querySelector(`#po-ov [data-amt="${inp.dataset.pid}"]`);if(c)c.textContent=rs(a);});
  const t=$('po-total');if(t)t.textContent=rs(tot);
}
async function doDecide(id,ok,btn){
  const cmt=($('po-cmt')||{}).value||'';
  if(!ok&&!cmt.trim()){err('po-e-comment','Write the reason for rejecting.');return;}
  const rates={};document.querySelectorAll('#po-ov .po-rate').forEach(i=>{rates[i.dataset.pid]=i.value;});
  busy(btn,true);
  try{await poPost('po_decide',{id,approve:ok,comment:cmt.trim(),rates:ok?rates:{}});toast(ok?'Purchase Order approved':'Purchase Order rejected');closeM();loadList();}
  catch(e){toast('Error: '+e.message,'er');busy(btn,false);}
}
async function doUpload(id,kind,btn){
  const f=$('po-file')&&$('po-file').files[0];
  if(!f){err('po-e-file','Choose the file first.');return;}
  const max=(P.meta&&P.meta[kind==='pod'?'pod':'receipt'].max_bytes)||0;
  if(max&&f.size>max){err('po-e-file','The file is too large. The limit is '+(max/1048576).toFixed(1)+' MB.');return;}
  busy(btn,true);
  try{await poForm('po_upload',{id,kind},f);toast(kind==='pod'?'Proof of Delivery uploaded':'Payment receipt uploaded: Purchase Order completed');closeM();await loadList();if(P.tab==='inventory')drawDistInventory();}
  catch(e){err('po-e-file',e.message);toast('Error: '+e.message,'er');busy(btn,false);}
}
async function doPay(id,btn){
  ['utr','pay_date','amount'].forEach(k=>err('po-e-'+k,''));
  busy(btn,true);
  try{await poPost('po_pay',{id,utr:$('po-utr').value,pay_date:$('po-pdate').value,amount:$('po-pamt').value});toast('Payment confirmed: now upload the payment receipt');closeM();await loadList();openPo(id);}
  catch(e){if(e.fields)fieldErrs('po-e-',e.fields);toast('Error: '+e.message,'er');busy(btn,false);}
}
/* ── New Purchase Order (Distributor) ── */
async function newPo(){
  if(!P.meta)P.meta=await poGet({action:'po_meta'});
  const rows=P.meta.products.map(p=>`<tr><td><b>${esc(p.name)}</b><div class="om-sub">${p.rate_incl!=null?rs(p.rate_incl)+' per EA incl. GST':'price not set yet'}</div></td><td class="om-num"><input type="number" class="po-ea" data-pid="${p.pid}" data-rate="${p.rate_incl||0}" min="0" step="1" ${p.rate_incl==null?'disabled':''} style="width:100px;text-align:right" placeholder="0"><div class="om-field-err" id="po-e-ea_${p.pid}"></div></td><td class="om-num" data-line="${p.pid}">—</td></tr>`).join('');
  modal(`<h3>New Purchase Order <span class="om-ref">HP DEF</span></h3><div class="om-msub">Enter the quantity (EA) of each product you want to buy from Rohan Energy. Rohan Energy approves it, then you upload the Proof of Delivery, confirm the payment and upload the receipt.</div>
    <div class="tw"><table class="om-cards"><thead><tr><th>Product</th><th class="om-num">Quantity (EA)</th><th class="om-num">Amount</th></tr></thead><tbody>${rows}<tr><td><b>Total</b></td><td class="om-num"><b id="po-n-ea">0</b></td><td class="om-num"><b id="po-n-amt">₹0</b></td></tr></tbody></table></div>
    <div class="om-field-err" id="po-e-items"></div>
    <div class="om-blk"><div class="k">Remarks <span class="om-opt">(optional)</span></div><textarea id="po-remarks" maxlength="500" placeholder="Delivery address, urgency…"></textarea></div>
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" data-po="create">Place Purchase Order</button></div>`,'om-po');
  document.querySelectorAll('#po-ov .po-ea').forEach(i=>i.addEventListener('input',()=>{
    let ea=0,amt=0;document.querySelectorAll('#po-ov .po-ea').forEach(x=>{const n=Math.max(0,parseInt(x.value,10)||0),a=n*(+x.dataset.rate);ea+=n;amt+=a;const c=document.querySelector(`#po-ov [data-line="${x.dataset.pid}"]`);if(c)c.textContent=n?rs(a):'—';});
    $('po-n-ea').textContent=fmtN(ea);$('po-n-amt').textContent=rs(amt);}));
}
async function createPo(btn){
  document.querySelectorAll('#po-ov .om-field-err').forEach(e=>e.textContent='');
  const items=Array.from(document.querySelectorAll('#po-ov .po-ea')).map(i=>({pid:+i.dataset.pid,ea:i.value.trim()}));
  busy(btn,true);
  try{const j=await poPost('po_create',{items,remarks:($('po-remarks')||{}).value||''});toast('Purchase Order '+j.po.po_no+' placed');closeM();loadList();}
  catch(e){busy(btn,false);if(e.fields)fieldErrs('po-e-',e.fields);toast('Error: '+e.message,'er');}
}

/* ── Inventory ── */
async function inventoryData(){return poGet({action:'po_inventory'});}
function invTable(j,admin){
  const cols=j.items;
  const head=`<tr><th>${admin?'Holder':'Item'}</th>${cols.map(c=>`<th class="om-num">${esc(c.replace(/^HP DEF - /,''))}</th>`).join('')}<th class="om-num">Total (EA)</th></tr>`;
  const r=(label,vals,tot,cls)=>`<tr${cls?` class="${cls}"`:''}><td>${label}</td>${vals.map(v=>`<td class="om-num">${v==null?'<span class="om-sub">no limit</span>':fmtN(v)}</td>`).join('')}<td class="om-num"><b>${tot==null?'—':fmtN(tot)}</b></td></tr>`;
  let body='';
  if(admin){
    const ro=j.rohan||[];const rv=cols.map(c=>{const s=ro.find(x=>x.item===c);return s?s.ea:null;});
    body+=r('<b>Rohan Energy</b> <span class="om-sub">available stock'+(j.stock_enabled?'':' (stock limits are switched off)')+'</span>',rv,rv.every(v=>v!=null)?rv.reduce((a,b)=>a+b,0):null);
    j.rows.forEach(d=>{body+=r(`${esc(d.dist)}`,cols.map(c=>d.by_item[c]||0),d.ea);});
    const dv=cols.map(c=>j.totals[c]||0);
    body+=r('<b>All Distributors</b>',dv,j.total_ea,'po-sum');
    const gv=cols.map((c,i)=>rv[i]==null?null:rv[i]+dv[i]);
    body+=r('<b>Total HP DEF inventory</b> <span class="om-sub">Rohan + Distributors</span>',gv,gv.every(v=>v!=null)?gv.reduce((a,b)=>a+b,0):null,'po-sum');
  }else{
    const d=j.rows[0]||{by_item:{},ea:0};
    body+=r('Your inventory',cols.map(c=>d.by_item[c]||0),d.ea,'po-sum');
  }
  return `<div class="tw"><table class="om-cards"><thead>${head}</thead><tbody>${body}</tbody></table></div>`;
}
async function drawDistInventory(){
  const box=$('po-inv');if(!box)return;
  try{const j=await inventoryData();box.innerHTML=invTable(j,!isDist())+`<div class="om-hint">Units are added to a Distributor's inventory when its Purchase Order is <b>completed</b> (Proof of Delivery uploaded, payment confirmed and payment receipt uploaded).</div>`;}
  catch(e){box.innerHTML=`<div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;}
}
/* the Inventory page of the Super Admin (orders.js drawInventory leaves an empty #po-inv-card for it) */
window.poFillInventory=function(){
  const c=$('po-inv-card');if(!c)return;
  c.innerHTML='<h3>Distributor inventory (HP DEF)</h3><p class="om-psub">Total inventory of HP DEF: Rohan Energy\'s own stock plus what each Distributor holds. Only completed Purchase Orders count for a Distributor.</p><div id="po-inv"><div class="om-empty">Loading…</div></div>';
  drawDistInventory();
};

/* ── Rohan Energy Super Admin: the Purchase Orders page ── */
window.renderPurchase=function(){
  const sec=$('tab-purchase');if(!sec)return;
  P.tab='purchase';listPage(sec,'Purchase Orders');loadList();
};
window.poBadge=function(){poGet({action:'po_meta'}).then(j=>setBadge('purchase',j.pending||0)).catch(()=>{});};
/* ── Distributor profiles: made on the Users & Zones page (Rohan Energy Super Admin and Admin) ──
 * The form is the Regional Officer's: name, username, password, then zone -> region -> the sales areas (SA) the Distributor works in. */
/* the form: pick a Zone from the drop-down -> its regions show as tick boxes -> the districts of the regions ticked show as tick boxes.
 * What is ticked is kept in P.fs[form] (region -> set of districts), so it survives switching to another zone and back: one Distributor can cover regions of several zones. */
function distFields(p,d){
  const f=(id,label,val,extra)=>`<div class="field"><label>${label}</label><input type="text" id="${p}-${id}" value="${esc(val||'')}" autocomplete="off" ${extra||''}><div class="om-field-err" id="${p}-e-${id}"></div></div>`;
  const zs=OM_DIST.zones();
  return `<div class="po-sec">Profile</div><div class="om-grid om-grid4">${f('label','Distributor name *',d&&d.label,'maxlength="150" placeholder="e.g. Sharma Traders"')}${f('user','Username *',d&&d.username,d?'readonly class="ro"':'maxlength="40" placeholder="letters, numbers, _"')}
    <div class="field"><label>${d?'New password <span class="om-sub">(leave empty to keep the current one)</span>':'Password *'}</label>${typeof pwField==='function'?pwField(p+'-password','Min 8 characters','new-password'):`<input type="password" id="${p}-password" autocomplete="new-password">`}<div class="om-field-err" id="${p}-e-password"></div></div>
    ${f('contact','Contact person',d&&d.contact,'maxlength="100"')}${f('phone','Phone',d&&d.phone,'maxlength="20"')}${f('email','E-mail',d&&d.email,'maxlength="150"')}${f('gstin','GSTIN',d&&d.gstin,'maxlength="15"')}${f('address','Address',d&&d.address,'maxlength="400"')}</div>
    <div class="po-sec">Area covered <span class="om-sub">— choose a zone, tick its regions, then its districts. Pick another zone to add more.</span></div>
    <div class="om-grid om-grid4"><div class="field"><label>Zone</label><select id="${p}-zone"><option value="">Select zone…</option>${Object.keys(zs).map(z=>`<option value="${esc(z)}">${esc(z)}</option>`).join('')}</select></div></div>
    <div class="field"><label>Regions *</label><div id="${p}-regs" class="po-dreg"></div><div class="om-field-err" id="${p}-e-regions"></div></div>
    <div class="field"><label>Districts *</label><div id="${p}-dist" class="po-dist"></div><div class="om-field-err" id="${p}-e-districts"></div></div>
    <div class="po-sum" id="${p}-sum"></div>`;
}
const fsOf=p=>P.fs[p]||(P.fs[p]={});
const zoneRos=p=>{const z=($(p+'-zone')||{}).value;return z&&OM_DIST.zones()[z]?OM_DIST.zones()[z].ros:[];};
function distInit(p,d){
  const s={};if(d)d.regions.forEach(r=>{s[r]=new Set((d.districts||{})[r]||[]);});
  P.fs[p]=s;
  const z=d&&d.zones&&d.zones[0],sel=$(p+'-zone');if(sel&&z)sel.value=z;
  distDraw(p);
}
function distDraw(p){
  const s=fsOf(p),ros=zoneRos(p),regs=$(p+'-regs'),dist=$(p+'-dist'),zs=OM_DIST.zones();
  if(regs){
    if(!ros.length)regs.innerHTML='<div class="om-hint">Choose a zone to see its regions.</div>';
    else{const n=ros.filter(r=>r in s).length;
      regs.innerHTML=`<div class="om-distbar"><button type="button" class="om-btn" data-pod="rall">Select all regions</button><button type="button" class="om-btn" data-pod="rnone">Clear</button><span class="om-sub">${n} of ${ros.length} regions ticked</span></div>
        <div class="om-roset">${ros.map(r=>`<label class="om-chk"><input type="checkbox" data-pr value="${esc(r)}"${r in s?' checked':''}> ${esc(OM_DIST.roName(r))}</label>`).join('')}</div>`;}
  }
  if(dist){
    const on=ros.filter(r=>r in s);
    dist.innerHTML=!ros.length?'<div class="om-hint">Choose a zone first.</div>':!on.length?'<div class="om-hint">Tick a region above to see its districts.</div>':on.map(r=>{
      const all=P.geo[r]||{},names=Object.keys(all);
      return `<div class="po-dreg" data-ro="${esc(r)}"><div class="om-distbar"><b>${esc(OM_DIST.roName(r))}</b>${names.length?`<button type="button" class="om-btn" data-pod="all">Select all</button><button type="button" class="om-btn" data-pod="none">Clear</button><span class="om-sub">${names.filter(n=>s[r].has(n)).length} of ${names.length} selected</span>`:''}</div>
        ${names.length?`<div class="om-roset">${names.map(n=>`<label class="om-chk"><input type="checkbox" data-pd value="${esc(n)}"${s[r].has(n)?' checked':''}> ${esc(n)} <span class="om-sub">· ${all[n]} SAP</span></label>`).join('')}</div>`:'<div class="om-hint">No districts are in the SAP list for this region yet.</div>'}</div>`;}).join('');
  }
  const sum=$(p+'-sum');
  if(sum){
    const by={};Object.keys(s).forEach(r=>{const z=Object.keys(zs).find(k=>zs[k].ros.includes(r))||'';(by[z]=by[z]||[]).push(`${OM_DIST.roName(r)} (${s[r].size})`);});
    const zn=Object.keys(by);
    sum.innerHTML=zn.length?`<b>Selected:</b> ${zn.map(z=>`${esc(z)} — ${by[z].map(esc).join(', ')}`).join(' &nbsp;|&nbsp; ')} <span class="om-sub">(number = districts)</span>`:'<span class="om-sub">Nothing selected yet.</span>';
  }
}
document.addEventListener('change',e=>{
  const t=e.target;if(!t||!t.closest)return;
  const m=/^(pdn|pde)-/.exec(t.id||'')||(t.closest('[id^="pdn-"],[id^="pde-"]')&&/^(pdn|pde)-/.exec(t.closest('[id^="pdn-"],[id^="pde-"]').id));
  if(!m)return;const p=m[1],s=fsOf(p);
  if(t.id===p+'-zone'){distDraw(p);return;}
  if(t.dataset.pr!==undefined){if(t.checked)s[t.value]=new Set(Object.keys(P.geo[t.value]||{}));else delete s[t.value];distDraw(p);return;}
  if(t.dataset.pd!==undefined){const g=t.closest('.po-dreg');if(g){const r=g.dataset.ro;if(t.checked)s[r].add(t.value);else s[r].delete(t.value);distDraw(p);}}
});
document.addEventListener('click',e=>{
  const b=e.target.closest&&e.target.closest('[data-pod]');if(!b)return;
  const root=b.closest('[id^="pdn-"],[id^="pde-"]'),pm=root&&/^(pdn|pde)-/.exec(root.id);if(!pm)return;const p=pm[1],s=fsOf(p),k=b.dataset.pod;
  if(k==='rall')zoneRos(p).forEach(r=>{if(!(r in s))s[r]=new Set(Object.keys(P.geo[r]||{}));});
  else if(k==='rnone')zoneRos(p).forEach(r=>{delete s[r];});
  else{const g=b.closest('.po-dreg');if(!g)return;const r=g.dataset.ro;s[r]=k==='all'?new Set(Object.keys(P.geo[r]||{})):new Set();}
  distDraw(p);
});
function readDist(p){
  const g=k=>($(p+'-'+k)||{}).value||'',s=fsOf(p),districts={};
  Object.keys(s).forEach(r=>{districts[r]=Array.from(s[r]);});
  return {label:g('label'),username:g('user'),password:g('password'),contact:g('contact'),phone:g('phone'),email:g('email'),gstin:g('gstin'),address:g('address'),regions:Object.keys(s),districts};
}
function distErrs(p,e){
  ['label','user','password','contact','phone','email','gstin','address','regions','districts'].forEach(k=>err(p+'-e-'+k,''));
  const m=Object.assign({},e.fields||{});if(m.username){m.user=m.username;delete m.username;}
  fieldErrs(p+'-e-',m);
}
window.poRenderDistBox=async function(){
  const box=$('po-dist-box');if(!box)return;
  box.innerHTML='<h3>Distributors</h3><div class="om-empty">Loading…</div>';
  try{P.dists=(await poGet({action:'po_dist_list'})).distributors;P.geo=(await poGet({action:'po_geo'})).geo||{};}
  catch(e){box.innerHTML=`<h3>Distributors</h3><div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;return;}
  const sum=(a,n)=>a.length?`<span title="${esc(a.join(', '))}">${a.length} ${n}${a.length===1?'':'s'}</span>`:'—';
  const list=P.dists.length?`<div class="tw"><table class="om-cards"><thead><tr><th>Distributor</th><th>Username</th><th>Zones</th><th>Regions</th><th>Districts</th><th class="om-num">POs</th><th>Actions</th></tr></thead><tbody>${P.dists.map(d=>{const dn=[].concat(...Object.values(d.districts||{}));return `<tr><td class="om-out"><b>${esc(d.label)}</b><div class="om-sub">${esc(d.contact)} ${esc(d.phone)}</div></td><td>${esc(d.username)}</td>
    <td>${sum(d.zones,'zone')}</td><td>${sum(d.regions.map(OM_DIST.roName),'region')}</td><td>${sum(dn,'district')}</td>
    <td class="om-num">${d.pos}${d.pending?` <span class="om-sub">(${d.pending} pending)</span>`:''}</td>
    <td><div class="om-acts"><button class="om-btn" data-po="dist-edit" data-id="${d.id}">Edit</button><button class="om-btn d" data-po="dist-del" data-id="${d.id}">Delete</button></div></td></tr>`;}).join('')}</tbody></table></div>`:'<div class="om-empty">No Distributor yet.</div>';
  box.innerHTML=`<h3>Add Distributor</h3><p class="om-psub">A Distributor places <b>Purchase Orders</b> for HP DEF with Rohan Energy and uploads the Proof of Delivery and payment papers. It signs in on the “Rohan Energy” tab with this username and password and can only use the Purchase Order pages. Choose its zones, regions and districts below.</p>
    ${distFields('pdn',null)}<div class="om-form-actions"><button class="btn-p" data-po="dist-add">+ Create Distributor</button><span class="om-field-err" id="pdn-err"></span></div>
    <h3 style="margin-top:22px">Distributors (${P.dists.length})</h3>${list}`;
  distInit('pdn',null);
  if(typeof labelCells==='function')labelCells(box);
};
async function addDist(btn){
  err('pdn-err','');distErrs('pdn',{});
  busy(btn,true);
  try{await poPost('po_dist_save',Object.assign(readDist('pdn'),{id:0}));toast('Distributor created');poRenderDistBox();}
  catch(e){busy(btn,false);err('pdn-err',e.message);distErrs('pdn',e);}
}
function editDist(d){
  if(!d)return;P.editing=d;
  modal(`<h3>Edit Distributor <span class="om-ref">${esc(d.username)}</span></h3>${distFields('pde',d)}<div class="om-form-actions"><span class="om-field-err" id="pde-err"></span></div>
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" data-po="dist-save" data-id="${d.id}">Save</button></div>`,'om-po');
  distInit('pde',d);
}
async function saveDist(id,btn){
  err('pde-err','');distErrs('pde',{});busy(btn,true);
  const cur=P.dists.find(x=>x.id===id);
  try{P.dists=(await poPost('po_dist_save',Object.assign(readDist('pde'),{id}))).distributors;toast('Distributor saved');closeM();poRenderDistBox();}
  catch(e){busy(btn,false);err('pde-err',e.message);distErrs('pde',e);}
}
/* Delete: step 1 shows what would go with the Distributor (nothing is deleted yet), step 2 deletes */
async function delDistAsk(id){
  try{
    const r=await poPost('po_dist_delete',{id}),d=r.distributor,st=Object.entries(r.by_status||{}).map(([k,n])=>`${n} ${k}`).join(', ');
    modal(`<h3>Delete Distributor <span class="om-ref">${esc(d.username)}</span>?</h3>
      <div class="om-note warn" style="margin:10px 0"><b>${esc(d.label)}</b></div>
      <ul class="om-bulk-help" style="margin:0 0 10px 18px"><li>The profile and its <b>login</b> are deleted.</li>
        <li>${r.pos?`<b>${r.pos} Purchase Order${r.pos===1?'':'s'}</b> (${esc(st)}) are deleted with it, with ${r.files} uploaded file${r.files===1?'':'s'} (POD and payment receipts).`:'It has no Purchase Orders.'}</li>
        ${r.inventory_ea?`<li>Its inventory of <b>${fmtN(r.inventory_ea)} EA</b> is removed from the Distributor totals.</li>`:''}
        <li><b>This cannot be undone.</b> To keep the history, use Edit instead.</li></ul>
      <div class="om-field-err" id="pdd-err"></div>
      <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" style="background:#e02424;border-color:#e02424" data-po="dist-del-go" data-id="${id}">Yes, delete this Distributor</button></div>`,'om-po');
  }catch(e){toast('Error: '+e.message,'er');}
}
async function delDistGo(id,btn){
  err('pdd-err','');busy(btn,true);
  try{await poPost('po_dist_delete',{id,confirm:1});closeM();toast('Distributor deleted');poRenderDistBox();}
  catch(e){busy(btn,false);err('pdd-err',e.message);}
}

/* ── Distributor: its own small portal ── */
function sections(){return Array.from(document.querySelectorAll('#app > .content'));}
window.distEnter=function(user){
  currentUser=user;
  $('login-screen').style.display='none';$('app').style.display='flex';
  const u=$('tb-user');if(u)u.textContent=user.label;const sub=$('tb-scope-sub');if(sub)sub.textContent='Distributor';
  ['dashboard-tab-btn','rawdata-tab-btn','mis-tab-btn','entry-tab-btn','admin-tab-btn'].forEach(id=>{const b=$(id);if(b)b.style.display='none';});
  const ex=$('export-group');if(ex)ex.style.display='none';
  ['notif-wrap','profile-btn','pwchg-btn'].forEach(id=>{const e=$(id);if(e)e.style.display='none';});   // officer-only buttons (a Distributor has its own Change password)
  const bt=$('login-btn');if(bt){bt.disabled=false;bt.textContent='Sign In →';}
  sections().forEach(s=>{if(!s.classList.contains('dist-sec'))s.style.display='none';});
  const tabs=document.querySelector('#app .tabs'),app=$('app');
  [['dpo','Purchase Orders'],['dinv','My Inventory']].forEach(([id,label])=>{
    const b=document.createElement('button');b.className='tab-btn dist-tab';b.id='dist-tab-'+id;b.textContent=label;b.setAttribute('data-po','tab');b.dataset.tab=id;tabs.appendChild(b);
    const s=document.createElement('div');s.id='dist-'+id;s.className='content dist-sec';s.style.display='none';app.appendChild(s);
  });
  P.meta=null;P.list=[];P.filter='';P.q='';
  poGet({action:'po_meta'}).then(j=>{P.meta=j;P.me=j.me;}).catch(()=>{});
  distShow('dpo');
};
function distShow(tab){
  P.tab=tab;
  document.querySelectorAll('.dist-tab').forEach(b=>b.classList.toggle('active',b.dataset.tab===tab));
  document.querySelectorAll('.dist-sec').forEach(s=>{s.style.display=s.id==='dist-'+tab?'block':'none';});
  const sec=$('dist-'+tab);if(!sec)return;
  if(tab==='dpo'){
    listPage(sec,'Purchase Orders',`<button class="btn-p right" style="margin-left:auto" data-po="new">+ New Purchase Order</button><button class="btn-g" data-po="pw">Change password</button>`);
    loadList();
  }else{
    sec.innerHTML='<div class="as"><h3>My inventory (HP DEF)</h3><p class="om-psub">What you hold from completed Purchase Orders.</p><div id="po-inv"><div class="om-empty">Loading…</div></div></div>';
    drawDistInventory();
  }
}
function pwForm(){
  modal(`<h3>Change password</h3><div class="om-grid" style="grid-template-columns:1fr"><div class="field"><label>Current password</label><input type="password" id="pw-cur" autocomplete="current-password"></div>
    <div class="field"><label>New password <span class="om-opt">(at least 8 characters)</span></label><input type="password" id="pw-new" autocomplete="new-password"></div><div class="om-field-err" id="pw-err"></div></div>
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" data-po="pw-save">Change password</button></div>`,'om-narrow');
}
async function savePw(btn){
  err('pw-err','');busy(btn,true);
  try{await poPost('po_password',{current:$('pw-cur').value,password:$('pw-new').value});toast('Password changed');closeM();}
  catch(e){err('pw-err',e.message);busy(btn,false);}
}
window.distLeave=function(){
  ['notif-wrap','profile-btn','pwchg-btn'].forEach(id=>{const e=$(id);if(e)e.style.display='';});
  document.querySelectorAll('.dist-tab,.dist-sec,#po-ov').forEach(e=>e.remove());
  P.meta=null;P.list=[];P.dists=[];P.tab=null;
};

/* ── one click handler for everything above ── */
document.addEventListener('click',e=>{
  const b=e.target.closest('[data-po]');if(!b)return;
  const a=b.dataset.po,id=+b.dataset.id;
  if(a==='tab')distShow(b.dataset.tab);
  else if(a==='close')closeM();
  else if(a==='open')openPo(id);
  else if(a==='new')newPo().catch(x=>toast('Error: '+x.message,'er'));
  else if(a==='create')createPo(b);
  else if(a==='decide')doDecide(id,b.dataset.ok==='1',b);
  else if(a==='upload')doUpload(id,b.dataset.kind,b);
  else if(a==='pay')doPay(id,b);
  else if(a==='dist-add')addDist(b);
  else if(a==='dist-edit')editDist(P.dists.find(x=>x.id===id));
  else if(a==='dist-save')saveDist(id,b);
  else if(a==='dist-del')delDistAsk(id);
  else if(a==='dist-del-go')delDistGo(id,b);
  else if(a==='pw')pwForm();
  else if(a==='pw-save')savePw(b);
});

/* sign-in / sign-out of a Distributor: the portal's own enterApp / doLogout do not know this kind of account */
const _enter=window.enterApp;
window.enterApp=function(user){if(user&&user.role==='distributor'){distEnter(user);return;}_enter(user);};
const _out=window.doLogout;
window.doLogout=function(){distLeave();_out();};
})();
