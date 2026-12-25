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
const PO_LBL={pending:'Pending approval',approved:'Approved: upload invoice',pod:'Invoice uploaded: confirm payment',paid:'Paid: upload receipt',completed:'Completed',rejected:'Rejected'};
const PO_ADM={pending:'Pending approval',approved:'Approved: waiting for invoice',pod:'Invoice uploaded: waiting for payment',paid:'Paid: waiting for receipt',completed:'Completed',rejected:'Rejected'};
const rs=n=>'₹'+Number(n||0).toLocaleString('en-IN',{minimumFractionDigits:0,maximumFractionDigits:2});
const P={me:null,meta:null,list:[],filter:'',q:'',from:'',to:'',dists:[],geo:{},fs:{},tab:null};
const isDist=()=>!!(typeof currentUser!=='undefined'&&currentUser&&(currentUser.role==='distributor'||currentUser.distributor));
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
  try{const j=await poGet({action:'po_list'});P.list=j.pos||[];P.sig=poSig(P.list);if(!isDist())setBadge('purchase',j.pending||0);if(!P.openId)drawList();}
  catch(e){if(box)box.innerHTML=`<div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;}
}
function inRange(p){const d=String(p.created_at||'').slice(0,10);return (!P.from||d>=P.from)&&(!P.to||d<=P.to);}
function drawMetrics(){
  const box=$('po-metrics');if(!box)return;
  const L=P.list,n=s=>L.filter(p=>s.includes(p.status)),sum=a=>a.reduce((t,p)=>t+(+p.amount||0),0);
  const card=(cls,lbl,val,sub)=>`<div class="mc ${cls}"><div class="lbl">${lbl}</div><div class="val">${val}</div><div class="sub">${sub||'&nbsp;'}</div></div>`;
  const pend=n(['pending']),prog=n(['approved','pod','paid']),done=n(['completed']),rej=n(['rejected']);
  box.innerHTML=card('bl','Purchase Orders',fmtN(L.length),rs(sum(L.filter(p=>p.status!=='rejected')))+' in total')
    +card('am',isDist()?'Waiting for approval':'Pending approval',fmtN(pend.length),rs(sum(pend)))
    +card('bl','In progress',fmtN(prog.length),isDist()?'invoice / payment / receipt':rs(sum(prog)))
    +card('gr','Completed',fmtN(done.length),rs(sum(done)))
    +card('rd','Rejected',fmtN(rej.length),rs(sum(rej)));
}
function drawList(){
  drawMetrics();
  const box=$('po-table');if(!box)return;
  const q=P.q.trim().toLowerCase();
  const rows=P.list.filter(p=>(!P.filter||(P.filter==='open'?['approved','pod','paid'].includes(p.status):p.status===P.filter))&&inRange(p)&&(!q||(p.po_no+' '+p.dist+' '+p.utr+' '+itemsText(p)).toLowerCase().includes(q)));
  const t=$('po-title');if(t)t.textContent=`Purchase Orders (${rows.length}${rows.length!==P.list.length?' of '+P.list.length:''})`;
  if(!rows.length){box.innerHTML=`<div class="om-empty">${P.list.length?'No Purchase Order matches these filters.':(isDist()?'You have not placed a Purchase Order yet. Use the “New Purchase” tab.':'No Purchase Order has been placed yet.')}</div>`;return;}
  const adm=!isDist();
  box.innerHTML=`<table class="om-cards"><thead><tr><th>PO</th><th>Date</th>${adm?'<th>Distributor</th>':''}<th>Items</th><th class="om-num">Qty (EA)</th><th class="om-num">Litres</th><th class="om-num">Amount (incl. GST)</th><th>Status</th><th>Actions</th></tr></thead><tbody>${
    rows.map(p=>`<tr><td class="om-ref">${esc(p.po_no)}</td><td>${fmtDate(p.created_at)}</td>${adm?`<td class="om-out"><b>${esc(p.dist)}</b><div class="om-sub">${esc(p.dist_user)}</div></td>`:''}<td class="om-wrap">${itemsText(p)}</td>
      <td class="om-num">${fmtN(p.ea)}</td><td class="om-num">${fmtN(p.litres)}</td><td class="om-num">${rs(p.amount)}</td><td>${pill(p.status)}</td>
      <td><div class="om-acts"><button class="om-btn${(adm&&['pending','approved'].includes(p.status))||(!adm&&['pod','paid'].includes(p.status))?' p':''}" data-po="open" data-id="${p.id}">${adm&&p.status==='pending'?'Review':adm&&p.status==='approved'?'Upload invoice':(!adm&&['pod','paid'].includes(p.status)?'Continue':'Open')}</button></div></td></tr>`).join('')}</tbody></table>`;
  if(typeof labelCells==='function')labelCells(box);
}
function listPage(sec,title,extra){
  P.openId=null;
  sec.innerHTML=`<div class="metrics" id="po-metrics"></div>
    <div class="filter-bar"><div class="fg"><label>Status</label><select id="po-st"><option value="">All</option><option value="pending">Pending approval</option><option value="open">In progress (approved, invoice, payment, receipt)</option><option value="completed">Completed</option><option value="rejected">Rejected</option></select></div>
    <div class="fg"><label>From</label><input type="date" id="po-from"></div><div class="fg"><label>To</label><input type="date" id="po-to"></div>
    <div class="fg"><label>Search</label><input type="text" class="filter-search" id="po-q" placeholder="PO number, ${isDist()?'':'distributor, '}item, UTR…"></div>
    <button class="btn-g" id="po-reset" type="button">Reset</button>${extra||''}</div>
    <div class="tc"><div class="th"><h3 id="po-title">${title}</h3></div><div class="tw" id="po-table"><div class="om-empty">Loading…</div></div></div>`;
  $('po-st').value=P.filter;$('po-q').value=P.q;$('po-from').value=P.from;$('po-to').value=P.to;
  $('po-st').addEventListener('change',e=>{P.filter=e.target.value;drawList();});
  $('po-q').addEventListener('input',e=>{P.q=e.target.value;drawList();});
  $('po-from').addEventListener('change',e=>{P.from=e.target.value;drawList();});
  $('po-to').addEventListener('change',e=>{P.to=e.target.value;drawList();});
  $('po-reset').addEventListener('click',()=>{P.filter=P.q=P.from=P.to='';$('po-st').value='';$('po-q').value='';$('po-from').value='';$('po-to').value='';drawList();});
}

/* ── detail page: the same layout as an order (details on the left, status history on the right) ── */
const PO_EV={placed:'Purchase Order placed',approved:'Approved',rejected:'Rejected',invoice:'Invoice uploaded',pod:'Invoice uploaded',payment:'Payment confirmed',receipt:'Payment receipt uploaded',completed:'Completed'};
const secOf=()=>isDist()?$('dist-dpo'):$('tab-purchase');
const fmtSize=b=>b>=1048576?(b/1048576).toFixed(1)+' MB':Math.max(1,Math.round(b/1024))+' KB';
const FILE_TXT='PDF, Word, Excel, CSV or an image (JPG, JPEG, PNG)';
function fileBox(p,kind){
  const f=p.files&&p.files[kind];if(!f)return'';
  const url='orders.php?action=po_download&id='+p.id+'&kind='+(kind==='pod'?'invoice':kind),view=/\.(pdf|jpe?g|png)$/i.test(f.name);
  return `<div class="om-podfile">📎 <b>${esc(f.name)}</b> <span class="om-sub">${fmtSize(f.size)}</span><span class="om-podlinks">${view?`<a href="${url}&inline=1" target="_blank" rel="noopener">View</a>`:''}<a href="${url}">Download</a></span></div>`;
}
function uploadBox(p,kind,replace){
  const lbl=kind==='pod'?'invoice':'payment receipt',max=(P.meta&&P.meta.receipt&&P.meta.receipt.max_bytes)||0;
  return `<div class="m">${replace?`Wrong file? Upload the correct ${lbl} — it replaces this one until the payment is confirmed.`:`Upload the ${lbl}`} — ${FILE_TXT}${max?' (max '+fmtSize(max)+')':''}.${kind==='payment'?' The Purchase Order is completed with it and the units are added to the Distributor inventory.':''}</div>
    <div class="om-pod"><input type="file" id="po-file-${kind}" accept=".pdf,.xls,.xlsx,.doc,.docx,.csv,.jpg,.jpeg,.png"><button class="btn-p" data-po="upload" data-id="${p.id}" data-kind="${kind}">${replace?'Replace':'Upload'}</button></div>
    <div class="om-field-err" id="po-e-file-${kind}"></div>`;
}
function payBox(p){
  return `<div class="m">Confirm the payment you made to Rohan Energy with its UTR / transaction id.</div>
    <div class="om-pod"><button class="btn-p" data-po="pay-open" data-id="${p.id}">✓ Confirm payment</button></div>`;
}
/* the pop-up of the payment confirmation: the same as an order's, just the UTR / transaction id */
function askPay(id){
  const p=P.list.find(x=>x.id===id);if(!p)return;
  modal(`<h3>Confirm payment</h3><div class="om-msub">Enter the UTR id or transaction id of the payment. It is recorded in the Purchase Order history.</div>
    <div class="om-blk"><div class="k">Total amount</div><div class="om-paytotal">${rs(p.amount)}</div></div>
    <div class="om-blk"><div class="k">UTR id or transaction id <span class="om-opt">(required)</span></div><input type="text" id="po-utr" maxlength="40" autocomplete="off" placeholder="e.g. 412345678901"><div class="om-field-err" id="po-e-utr"></div></div>
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-s" data-po="pay" data-id="${id}">✓ Confirm payment</button></div>`,'om-narrow');
  const f=$('po-utr');if(f){f.focus();f.addEventListener('keydown',e=>{if(e.key==='Enter')doPay(id,document.querySelector('#po-ov [data-po=pay]'));});}
}
function poTimeline(p){
  const adm=!isDist(),ev=p.log||[],acts=ev.map(e=>e.action),lastInv=Math.max(acts.lastIndexOf('invoice'),acts.lastIndexOf('pod'));
  let h=ev.map((e,i)=>{
    let cls=e.action==='rejected'?'s-rejected':'s-done';
    if(i===ev.length-1&&p.status==='pending')cls='s-pending';
    let body=`<div class="m">${esc(e.by)} · ${fmtDT(e.at)}</div>`;
    if(e.action==='invoice'||e.action==='pod'){
      if(i===lastInv){body+=fileBox(p,'pod');if(!adm&&p.status==='pod')body+=uploadBox(p,'pod',true);}
      else body+=`<div class="c">${esc(e.note||'')} <span class="om-sub">(replaced by a newer invoice)</span></div>`;
    }
    else if(e.action==='receipt')body+=fileBox(p,'payment');
    else if(e.action==='payment')body+=`<div class="c"><span class="om-sub">UTR / transaction id</span> <b>${esc(p.utr||'')}</b> · <span class="om-sub">Date</span> ${fmtDate(p.pay_date)} · <span class="om-sub">Amount paid</span> <b>${rs(p.pay_amount)}</b></div>`;
    else if(e.note)body+=`<div class="c">${esc(e.note)}</div>`;
    return `<div class="om-tli ${cls}"><div class="t">${esc(PO_EV[e.action]||e.action)}</div>${body}</div>`;
  }).join('');
  const up=[],st=p.status;
  if(st==='pending')up.push(['Approved / Rejected by Rohan Energy','']);
  if(st==='pending'||st==='approved')up.push(['Invoice (uploaded by the Distributor)',st==='approved'?(adm?'<div class="m">Waiting for the Distributor to upload the invoice.</div>':uploadBox(p,'pod',false)):'']);
  if(st==='pending'||st==='approved'||st==='pod')up.push(['Confirm payment',st==='pod'?(adm?'<div class="m">Waiting for the Distributor to confirm the payment.</div>':payBox(p)):'']);
  if(st!=='completed'&&st!=='rejected')up.push(['Payment receipt',st==='paid'?(adm?'<div class="m">Waiting for the Distributor to upload the payment receipt.</div>':uploadBox(p,'payment',false)):'']);
  if(st!=='completed'&&st!=='rejected')up.push(['Completed — units added to the Distributor inventory','']);
  return h+up.map((u,i)=>`<div class="om-tli up${i===0?' next':''}"><div class="t">${esc(u[0])}</div>${u[1]}</div>`).join('');
}
function openPo(id){
  const p=P.list.find(x=>x.id===id),sec=secOf();if(!p||!sec)return;
  P.openId=id;
  const adm=!isDist(),canRate=adm&&p.status==='pending';
  const kv=(l,v)=>`<div><div class="k">${l}</div><div class="v">${v}</div></div>`;
  const lines=p.items.map(i=>`<tr><td><b>${esc(i.item)}</b></td><td class="om-num">${fmtN(i.ea)}</td><td class="om-num">${fmtN(i.litres)}</td>
    <td class="om-num">${canRate?`<input type="number" class="po-rate" data-pid="${i.pid}" data-ea="${i.ea}" value="${i.rate_incl}" min="0" step="0.01" style="width:90px;text-align:right">`:rs(i.rate_incl)}</td><td class="om-num" data-amt="${i.pid}">${rs(i.amount)}</td></tr>`).join('');
  let left=`<h3>Purchase Order details</h3><p class="om-psub">${adm?`Placed by the Distributor <b>${esc(p.dist)}</b>.`:'Placed by you.'} It is decided by Rohan Energy.</p>`;
  if(p.status==='rejected')left+=`<div class="om-note err"><b>Rejected by ${esc(p.decided_by||'Rohan Energy')}</b>${p.review_comment?`: “${esc(p.review_comment)}”`:''}</div>`;
  else if(p.status==='pending')left+=`<div class="om-note info">ⓘ This Purchase Order is waiting for approval by Rohan Energy. ${adm?'Approving it uses up the stock of these items; the rate (incl. GST per EA) can be changed before approving. ':'When it is approved you upload the invoice, confirm the payment (UTR number) and upload the payment receipt.'}</div>`;
  left+=`<div class="om-dl">${kv('PO date',fmtDate(p.created_at))}${kv('Distributor',esc(p.dist))}${kv('Order to','Rohan Energy')}
    ${kv('Total quantity',fmtN(p.ea)+' EA · '+fmtN(p.litres)+' L')}${kv('Total amount (incl. GST)',rs(p.amount))}${kv(p.status==='rejected'?'Rejected by':'Approved by',p.decided_by?esc(p.decided_by)+(p.decided_at?' · '+fmtDT(p.decided_at):''):'—')}
    ${p.utr?kv('Payment',`UTR ${esc(p.utr)} · ${fmtDate(p.pay_date)} · ${rs(p.pay_amount)}`):''}</div>
    <div class="tw"><table class="om-cards"><thead><tr><th>Item</th><th class="om-num">Qty (EA)</th><th class="om-num">Litres</th><th class="om-num">Rate incl. GST / EA</th><th class="om-num">Amount</th></tr></thead><tbody>${lines}
      <tr><td><b>Total</b></td><td class="om-num"><b>${fmtN(p.ea)}</b></td><td class="om-num"><b>${fmtN(p.litres)}</b></td><td></td><td class="om-num"><b id="po-total">${rs(p.amount)}</b></td></tr></tbody></table></div>`;
  if(p.remarks)left+=`<div class="om-blk"><div class="k">Remarks</div><div class="om-quote">${esc(p.remarks)}</div></div>`;
  if(canRate)left+=`<div class="om-blk"><div class="k">Your comment <span class="om-opt">(optional when approving, required when rejecting)</span></div><textarea id="po-cmt" maxlength="500" placeholder="Add a comment…"></textarea><div class="om-field-err" id="po-e-comment"></div></div>
    <div class="om-foot"><button class="om-btn-reject" data-po="decide" data-id="${id}" data-ok="0">✕ Reject</button><button class="btn-s" data-po="decide" data-id="${id}" data-ok="1">✓ Approve</button></div>`;
  sec.innerHTML=`<div class="om-dh"><button class="btn-g" data-po="back">← Back to Purchase Orders</button><h2>Purchase Order <span class="om-ref">${esc(p.po_no)}</span></h2>${pill(p.status)}</div>
    <div class="om-dcols"><div class="as">${left}</div>
    <div class="as"><h3>Status history</h3><p class="om-psub">Every step is recorded with user and time, from first to last. Greyed steps are still to come.</p><div class="om-tl">${poTimeline(p)}</div></div></div>`;
  window.scrollTo(0,0);
  sec.querySelectorAll('.po-rate').forEach(inp=>inp.addEventListener('input',recalc));
}
/* live updates: while the Purchase Order list or a Purchase Order page is open it re-checks the server every few seconds (nothing is touched while a pop-up is open or something is being typed) */
const poSig=l=>JSON.stringify(l);
async function poTick(){
  if(document.hidden||P.polling)return;
  const on=isDist()?P.tab==='dpo':P.tab==='purchase';
  if(!on){if(!isDist()&&typeof currentUser!=='undefined'&&currentUser&&window.poBadge&&$('om-badge-purchase'))window.poBadge();return;}
  P.polling=true;
  try{
    const j=await poGet({action:'po_list'}),l=j.pos||[];
    if(poSig(l)===P.sig)return;
    if($('po-ov'))return;
    const sec=P.openId?secOf():null;
    if(sec&&sec.contains(document.activeElement)&&/^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement.tagName))return;
    if(sec&&[...sec.querySelectorAll('input[type=file]')].some(f=>f.files&&f.files.length))return;
    P.sig=poSig(l);P.list=l;if(!isDist())setBadge('purchase',j.pending||0);
    if(P.openId&&P.list.find(x=>x.id===P.openId)){const y=window.scrollY;openPo(P.openId);window.scrollTo(0,y);toast('This Purchase Order was updated');}
    else if(!P.openId)drawList();
  }catch(e){/* the next check retries */}
  finally{P.polling=false;}
}
setInterval(poTick,8000);
document.addEventListener('visibilitychange',()=>{if(!document.hidden)poTick();});
window.addEventListener('focus',poTick);
function backToList(){P.openId=null;if(isDist())distShow('dpo');else window.renderPurchase();}
function recalc(){
  let tot=0;
  document.querySelectorAll('.po-rate').forEach(inp=>{const a=(+inp.value||0)*(+inp.dataset.ea);tot+=a;const c=document.querySelector(`[data-amt="${inp.dataset.pid}"]`);if(c)c.textContent=rs(a);});
  const t=$('po-total');if(t)t.textContent=rs(tot);
}
async function doDecide(id,ok,btn){
  const cmt=($('po-cmt')||{}).value||'';
  if(!ok&&!cmt.trim()){err('po-e-comment','Write the reason for rejecting.');return;}
  const rates={};document.querySelectorAll('.po-rate').forEach(i=>{rates[i.dataset.pid]=i.value;});
  busy(btn,true);
  try{await poPost('po_decide',{id,approve:ok,comment:cmt.trim(),rates:ok?rates:{}});toast(ok?'Purchase Order approved':'Purchase Order rejected');await loadList();openPo(id);}
  catch(e){toast('Error: '+e.message,'er');busy(btn,false);}
}
async function doUpload(id,kind,btn){
  const inp=$('po-file-'+kind),f=inp&&inp.files[0],E='po-e-file-'+kind;
  err(E,'');
  if(!f){err(E,'Choose the file first.');return;}
  const max=(P.meta&&P.meta.receipt&&P.meta.receipt.max_bytes)||0;
  if(max&&f.size>max){err(E,'The file is too large. The limit is '+(max/1048576).toFixed(1)+' MB.');return;}
  if(!/\.(pdf|xlsx?|docx?|csv|jpe?g|png)$/i.test(f.name)){err(E,'Only '+FILE_TXT+' files can be uploaded.');return;}
  busy(btn,true);
  try{await poForm('po_upload',{id,kind},f);toast(kind==='pod'?'Invoice uploaded':'Payment receipt uploaded: Purchase Order completed');await loadList();openPo(id);}
  catch(e){err(E,e.message);toast('Error: '+e.message,'er');busy(btn,false);}
}
async function doPay(id,btn){
  err('po-e-utr','');
  const utr=($('po-utr')||{}).value||'';
  if(!utr.trim()){err('po-e-utr','Enter the UTR id or transaction id.');return;}
  busy(btn,true);
  try{await poPost('po_pay',{id,utr});closeM();toast('Payment confirmed: now upload the payment receipt');await loadList();openPo(id);}
  catch(e){err('po-e-utr',e.message);busy(btn,false);}
}

/* ── New Purchase (Distributor): a page like New Order ── */
const NP={items:[],remarks:''};
const inclRate=p=>p.rate_incl==null?0:+p.rate_incl;
function newPage(sec){
  if(!P.meta||!P.meta.me){
    sec.innerHTML='<div class="om-empty">Loading…</div>';
    poGet({action:'po_meta'}).then(j=>{P.meta=j;P.me=j.me;if(P.tab==='dnew')newPage(sec);}).catch(e=>{sec.innerHTML=`<div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;});
    return;
  }
  const m=P.meta,me=m.me||{},noPrice=m.products.filter(p=>p.rate_incl==null).map(p=>p.name);
  const ro=(l,v)=>`<div class="field"><label>${l}</label><div class="po-static">${esc(v||'')}</div></div>`;   // plain text boxes: nothing to click into or type in
  sec.innerHTML=`<div class="om-note info">ⓘ Your Purchase Order is sent to <b>Rohan Energy</b> for approval. Once approved, you upload the <b>invoice</b>, confirm the <b>payment</b> (UTR number) and upload the <b>payment receipt</b>. The units are added to your inventory when the whole flow is completed.</div>
    ${noPrice.length?`<div class="om-note warn">⚠ The price of ${noPrice.map(esc).join(', ')} has not been set yet, so it cannot be ordered. Please contact Rohan Energy.</div>`:''}
    <div class="as"><div style="display:flex;justify-content:space-between;align-items:flex-start;gap:10px;flex-wrap:wrap"><h3>Create Purchase Order <span class="om-ref">HP DEF</span></h3></div>
      <p class="om-psub">The Purchase Order number is generated on save. Fields marked * are mandatory.</p>
      <div class="om-grid">${ro('PO date',fmtDate(today()))}${ro('Distributor',me.label)}${ro('Order to','Rohan Energy')}</div>
      <div class="divider"></div>
      <div class="st" style="border:none;margin-bottom:0;padding-bottom:0">Order items</div>
      <div class="om-legend"><span class="om-sw"></span><span><b>Blue boxes with a ✎ can be changed</b> — the quantity. Grey fields are filled in automatically and cannot be edited. The rate is the HP DEF rate of the portal.</span></div>
      <div id="po-w-items"><div class="tw"><table class="om-items po-items"><thead><tr><th>Item *</th><th class="om-num">✎ Quantity (EA) *</th><th class="om-num">Volume (litres)</th><th class="om-num">Rate (₹ per EA, incl. GST)</th><th class="om-num">Amount (₹, incl. GST)</th><th></th></tr></thead><tbody id="po-items-body"></tbody></table></div>
        <div class="om-field-err" id="po-e-items"></div></div>
      <div class="field om-remarks"><label>Remarks (optional)</label><textarea id="po-remarks" maxlength="500" rows="2" placeholder="Delivery address, urgency, notes for Rohan Energy…">${esc(NP.remarks)}</textarea></div>
      <div class="om-form-actions"><button class="btn-p" id="po-place" type="button">Place Purchase Order →</button><span class="sp"></span><button class="btn-g" id="po-clear" type="button">Clear</button></div></div>`;
  drawNpRows();
  $('po-remarks').addEventListener('input',e=>{NP.remarks=e.target.value;});
  $('po-place').addEventListener('click',askPlace);
  $('po-clear').addEventListener('click',()=>{NP.items=[];NP.remarks='';newPage(sec);});
}
function npTotals(){
  let ea=0,l=0,amt=0;
  NP.items.forEach(x=>{const p=P.meta.products.find(y=>y.pid===x.pid);if(!p)return;const n=Math.max(0,parseInt(x.ea,10)||0);ea+=n;l+=n*p.litres;amt+=n*inclRate(p);});
  const set=(id,v)=>{const e=$(id);if(e)e.textContent=v;};set('po-t-ea',fmtN(ea));set('po-t-l',fmtN(l));set('po-t-amt',rs(amt));
}
function drawNpRows(){
  const body=$('po-items-body');if(!body)return;
  const prods=P.meta.products,used=NP.items.map(x=>x.pid),free=prods.filter(p=>!used.includes(p.pid));
  const rows=NP.items.map((x,i)=>{
    const p=prods.find(y=>y.pid===x.pid),n=Math.max(0,parseInt(x.ea,10)||0);
    return `<tr data-prow="${i}"><td><b>${esc(p.name)}</b></td>
      <td class="om-num" data-l="✎ Quantity (EA)"><input class="om-plain po-qty" type="text" inputmode="numeric" autocomplete="off" value="${esc(x.ea)}" placeholder="0" aria-label="Quantity of ${esc(p.name)}"><div class="om-field-err" id="po-e-ea_${p.pid}"></div></td>
      <td class="om-num" data-l="Volume (litres)" data-pl>${n?fmtN(n*p.litres):'—'}</td><td class="om-num" data-l="Rate (₹ per EA, incl. GST)">${rs(inclRate(p))}</td>
      <td class="om-num" data-l="Amount (₹, incl. GST)" data-pa>${n?rs(n*inclRate(p)):'—'}</td><td class="om-num"><button class="om-btn" type="button" data-po="np-rm" data-i="${i}">Remove</button></td></tr>`;
  }).join('');
  const add=free.length?`<tr class="om-addrow"><td><select id="po-add-item"><option value="">Select item</option>${free.map(p=>`<option value="${p.pid}"${p.rate_incl==null?' disabled':''}>${esc(p.name)}${p.rate_incl==null?' (price not set)':''}</option>`).join('')}</select></td>
      <td class="om-num"><input class="om-qty" type="text" inputmode="numeric" autocomplete="off" id="po-add-ea" placeholder="0"><div class="om-field-err" id="po-e-add"></div></td><td class="om-num">—</td><td class="om-num">—</td><td class="om-num">—</td>
      <td class="om-num"><button class="btn-p" type="button" id="po-add-btn">+ Add item</button></td></tr>`:'';
  body.innerHTML=rows+add+`<tr class="tot"><td>Total</td><td class="om-num" id="po-t-ea">0</td><td class="om-num" id="po-t-l">0</td><td></td><td class="om-num" id="po-t-amt">₹0</td><td></td></tr>`;
  body.querySelectorAll('tr[data-prow]').forEach(tr=>{
    const inp=tr.querySelector('.po-qty'),i=+tr.dataset.prow;
    inp.addEventListener('input',()=>{
      const c=inp.value.replace(/\D+/g,'');if(c!==inp.value)inp.value=c;
      NP.items[i].ea=c;const p=prods.find(y=>y.pid===NP.items[i].pid),n=parseInt(c,10)||0;
      tr.querySelector('[data-pl]').textContent=n?fmtN(n*p.litres):'—';tr.querySelector('[data-pa]').textContent=n?rs(n*inclRate(p)):'—';npTotals();
    });
  });
  const ab=$('po-add-btn');
  if(ab){
    const go=()=>{
      const pv=$('po-add-item').value,pid=+pv,ea=($('po-add-ea').value||'').replace(/\D+/g,'');err('po-e-add','');
      if(pv===''){err('po-e-add','Select the item first.');return;}   // product id 0 is the 20 L can
      if(!(parseInt(ea,10)>0)){err('po-e-add','Enter a quantity of 1 or more.');return;}
      NP.items.push({pid,ea});drawNpRows();
    };
    ab.addEventListener('click',go);
    $('po-add-ea').addEventListener('keydown',e=>{if(e.key==='Enter'){e.preventDefault();go();}});
  }
  npTotals();
}
function askPlace(){
  document.querySelectorAll('#dist-dnew .om-field-err').forEach(e=>e.textContent='');
  if(!NP.items.length){err('po-e-items','Add at least one item.');return;}
  const bad=NP.items.find(x=>!(parseInt(x.ea,10)>0));
  if(bad){err('po-e-ea_'+bad.pid,'Enter a quantity of 1 or more.');return;}
  let ea=0,l=0,amt=0;
  const rows=NP.items.map(x=>{const p=P.meta.products.find(y=>y.pid===x.pid),n=parseInt(x.ea,10)||0;ea+=n;l+=n*p.litres;amt+=n*inclRate(p);
    return `<tr><td><b>${esc(p.name)}</b></td><td class="om-num">${fmtN(n)}</td><td class="om-num">${fmtN(n*p.litres)}</td><td class="om-num">${rs(n*inclRate(p))}</td></tr>`;}).join('');
  modal(`<h3>Place this Purchase Order?</h3><div class="om-msub">It is sent to <b>Rohan Energy</b> for approval. Please check the items and the total.</div>
    <div class="tw"><table class="om-cards"><thead><tr><th>Item</th><th class="om-num">Qty (EA)</th><th class="om-num">Litres</th><th class="om-num">Amount (incl. GST)</th></tr></thead><tbody>${rows}
    <tr><td><b>Total</b></td><td class="om-num"><b>${fmtN(ea)}</b></td><td class="om-num"><b>${fmtN(l)}</b></td><td class="om-num"><b>${rs(amt)}</b></td></tr></tbody></table></div>
    ${NP.remarks?`<div class="om-sub" style="margin-top:8px">Remarks: “${esc(NP.remarks)}”</div>`:''}
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" data-po="place-go">Yes, place Purchase Order</button></div>`,'om-po');
}
async function createPo(btn){
  const items=NP.items.map(x=>({pid:x.pid,ea:String(x.ea||'').trim()}));
  busy(btn,true);
  try{const j=await poPost('po_create',{items,remarks:NP.remarks||''});closeM();toast('Purchase Order '+j.po.po_no+' placed');NP.items=[];NP.remarks='';distShow('dpo');}
  catch(e){closeM();if(e.fields)fieldErrs('po-e-',e.fields);err('po-e-items',e.message);toast('Error: '+e.message,'er');}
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
  try{const j=await inventoryData();box.innerHTML=invTable(j,!isDist())+`<div class="om-hint">Units are added to a Distributor's inventory when its Purchase Order is <b>completed</b> (invoice uploaded, payment confirmed and payment receipt uploaded).</div>`;}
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
const pgChk=(id,l,d)=>`<label class="om-pchk"><input type="checkbox" data-dpg="${id}"${!d||(d.pages||[]).includes(id)?' checked':''}> ${l}</label>`;
const PO_PG=[['dnew','New Purchase'],['dpo','Purchase Orders'],['dinv','My Inventory']];   // the Distributor's own pages
const DATA_PG=[['dashboard','Dashboard'],['rawdata','Raw Data'],['mis','MIS'],['approvals','Pending Approvals'],['allorders','All Orders'],['returns','Returns'],['foc','FOC'],['sap','SAP Numbers'],['roreport','RO Report']];   // the normal portal pages: read only, the data of its own area
const ALL_PG=PO_PG.concat(DATA_PG);
function pagesBlock(p,d){
  return `    <div class="po-sec">Pages this Distributor can see</div>
    <div class="field om-pages" id="${p}-pages"><div class="om-hint" style="margin:0 0 6px">Tick the pages. A page that is not ticked is hidden from the Distributor's menu. Takes effect the next time it opens the portal.</div>
      <div class="po-pgh">Purchase Order pages</div><div class="om-pgrid">${PO_PG.map(([id,l])=>pgChk(id,l,d)).join('')}</div>
      <div class="po-pgh" style="margin-top:10px">Portal pages <span class="om-sub">— view only; they show the data of the regions and districts chosen above (like a Regional Officer)</span></div><div class="om-pgrid">${DATA_PG.map(([id,l])=>pgChk(id,l,d)).join('')}</div>
      <div class="om-field-err" id="${p}-e-pages"></div></div>`;
}
function distFields(p,d){
  const f=(id,label,val,extra)=>`<div class="field"><label>${label}</label><input type="text" id="${p}-${id}" value="${esc(val||'')}" autocomplete="off" ${extra||''}><div class="om-field-err" id="${p}-e-${id}"></div></div>`;
  const zs=OM_DIST.zones();
  return `<div class="po-sec">Profile</div><div class="om-grid om-grid4">${f('label','Distributor name *',d&&d.label,'maxlength="150" placeholder="e.g. Sharma Traders"')}${f('user','Username *',d&&d.username,d?'readonly class="ro"':'maxlength="40" placeholder="letters, numbers, _"')}
    <div class="field"><label>${d?'New password <span class="om-sub">(leave empty to keep the current one)</span>':'Password *'}</label>${typeof pwField==='function'?pwField(p+'-password','Min 8 characters','new-password'):`<input type="password" id="${p}-password" autocomplete="new-password">`}<div class="om-field-err" id="${p}-e-password"></div></div>
    ${d?f('phone','Phone number',d.phone,'maxlength="20"')+f('email','E-mail',d.email,'maxlength="150"'):''}</div>
    <div class="po-sec">Area covered <span class="om-sub">— choose a zone, tick its regions, then its districts. Pick another zone to add more.</span></div>
    <div class="om-grid om-grid4"><div class="field"><label>Zone</label><select id="${p}-zone"><option value="">Select zone…</option>${Object.keys(zs).map(z=>`<option value="${esc(z)}">${esc(z)}</option>`).join('')}</select></div></div>
    <div class="field"><label>Regions *</label><div id="${p}-regs" class="po-dreg"></div><div class="om-field-err" id="${p}-e-regions"></div></div>
    <div class="field"><label>Districts *</label><div id="${p}-dist" class="po-dist"></div><div class="om-field-err" id="${p}-e-districts"></div></div>
    <div class="po-sum" id="${p}-sum"></div>
    ${d?pagesBlock(p,d):''}`;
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
  return {label:g('label'),username:g('user'),password:g('password'),phone:g('phone'),email:g('email'),regions:Object.keys(s),districts,pages:$(p+'-pages')?[...document.querySelectorAll('#'+p+'-pages input[data-dpg]')].filter(x=>x.checked).map(x=>x.dataset.dpg):undefined};
}
function distErrs(p,e){
  ['label','user','password','phone','email','regions','districts','pages'].forEach(k=>err(p+'-e-'+k,''));
  const m=Object.assign({},e.fields||{});if(m.username){m.user=m.username;delete m.username;}
  fieldErrs(p+'-e-',m);
}
window.poRenderDistBox=async function(){
  const box=$('po-dist-box');if(!box)return;
  box.innerHTML='<h3>Distributors</h3><div class="om-empty">Loading…</div>';
  try{P.dists=(await poGet({action:'po_dist_list'})).distributors;P.geo=(await poGet({action:'po_geo'})).geo||{};}
  catch(e){box.innerHTML=`<h3>Distributors</h3><div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;return;}
  const sum=(a,n)=>a.length?`<span title="${esc(a.join(', '))}">${a.length} ${n}${a.length===1?'':'s'}</span>`:'—';
  const list=P.dists.length?`<div class="tw"><table class="om-cards"><thead><tr><th>Distributor</th><th>Username</th><th>Zones</th><th>Regions</th><th>Districts</th><th class="om-num">POs</th><th>Actions</th></tr></thead><tbody>${P.dists.map(d=>{const dn=[].concat(...Object.values(d.districts||{}));return `<tr><td class="om-out"><b>${esc(d.label)}</b><div class="om-sub">${[d.phone,d.email].filter(Boolean).map(esc).join(' · ')}</div></td><td>${esc(d.username)}</td>
    <td>${sum(d.zones,'zone')}</td><td>${sum(d.regions.map(OM_DIST.roName),'region')}</td><td>${sum(dn,'district')}</td>
    <td class="om-num">${d.pos}${d.pending?` <span class="om-sub">(${d.pending} pending)</span>`:''}</td>
    <td><div class="om-acts"><button class="om-btn" data-po="dist-edit" data-id="${d.id}">Edit</button><button class="om-btn d" data-po="dist-del" data-id="${d.id}">Delete</button></div></td></tr>`;}).join('')}</tbody></table></div>`:'<div class="om-empty">No Distributor yet.</div>';
  box.innerHTML=`<h3>Add Distributor</h3><p class="om-psub">A Distributor places <b>Purchase Orders</b> for HP DEF with Rohan Energy and confirms the payment. It signs in on the “Rohan Energy” tab with this username and password. Choose its zones, regions and districts below: its data pages show only that area. The pages it can see, and its phone number and e-mail, are set later with Edit.</p>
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
        <li>${r.pos?`<b>${r.pos} Purchase Order${r.pos===1?'':'s'}</b> (${esc(st)}) are deleted with it, with ${r.files} uploaded file${r.files===1?'':'s'} (invoice and payment receipts).`:'It has no Purchase Orders.'}</li>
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
const DATA_IDS=['dashboard','rawdata','mis','approvals','allorders','returns','foc','sap','roreport'];
const NOT_FOR_DIST=['admin','entry','neworder','myorders','inventory','purchase','perms','zones','team','outlets'];   // pages of the officers: never open to a Distributor
const DU={on:false,pages:[],land:''};   // the signed-in Distributor: its pages and the Purchase Order page it opens on when it has no Dashboard
window.distEnter=function(user){
  const pages=Array.isArray(user.pages)?user.pages:['dnew','dpo','dinv'];
  document.body.classList.add('is-dist');
  const mine=['dnew','dpo','dinv'].filter(x=>pages.includes(x)),hasData=DATA_IDS.some(x=>pages.includes(x));
  let cu=user;
  if(hasData){
    // the portal pages (Dashboard, Raw Data, MIS, My Orders, SAP Numbers, FOC) are the Regional Officer's pages of Rohan Energy: the server answers them read only, for the Distributor's area
    cu=Object.assign({},user,{role:'zone',org:'rohan',level:'regional',filter:{zone:(user.zones&&user.zones[0])||''},hidden_pages:NOT_FOR_DIST.concat(DATA_IDS.filter(x=>!pages.includes(x))),distributor:true});
    _enter(cu);
    document.querySelectorAll('.om-chip').forEach(e=>e.remove());
  }else{
    currentUser=cu;
    $('login-screen').style.display='none';$('app').style.display='flex';
    ['dashboard-tab-btn','rawdata-tab-btn','mis-tab-btn','entry-tab-btn','admin-tab-btn'].forEach(id=>{const b=$(id);if(b)b.style.display='none';});
    const ex=$('export-group');if(ex)ex.style.display='none';
    const bt=$('login-btn');if(bt){bt.disabled=false;bt.textContent='Sign In →';}
    sections().forEach(s=>{if(!s.classList.contains('dist-sec'))s.style.display='none';});
  }
  const u=$('tb-user');if(u)u.textContent=user.label;const sub=$('tb-scope-sub');if(sub)sub.textContent='Distributor';
  ['notif-wrap','profile-btn','pwchg-btn','sup-btn'].forEach(id=>{const e=$(id);if(e)e.style.display='none';});   // officer-only buttons (a Distributor has its own Change password)
  const host=$('pwchg-btn');
  if(host&&!$('dist-pf-btn')){const pb=document.createElement('button');pb.id='dist-pf-btn';pb.className=host.className;pb.type='button';pb.textContent='Profile';pb.setAttribute('data-po','profile');host.parentNode.insertBefore(pb,host);}
  if(host&&!$('dist-pw-btn')){const nb=document.createElement('button');nb.id='dist-pw-btn';nb.className=host.className;nb.type='button';nb.textContent='Change password';nb.setAttribute('data-po','pw');host.parentNode.insertBefore(nb,host);}
  const tabs=document.querySelector('#app .tabs'),app=$('app');   // the portal pages come first (Dashboard first), then the Purchase Order pages
  [['dnew','New Purchase'],['dpo','Purchase Orders'],['dinv','My Inventory']].forEach(([id,label])=>{
    if(!mine.includes(id))return;
    const b=document.createElement('button');b.className='tab-btn dist-tab';b.id='dist-tab-'+id;b.textContent=label;b.setAttribute('data-po','tab');b.dataset.tab=id;tabs.appendChild(b);
    const s=document.createElement('div');s.id='dist-'+id;s.className='content dist-sec';s.style.display='none';app.appendChild(s);
  });
  P.meta=null;P.list=[];P.filter='';P.q='';P.from='';P.to='';NP.items=[];NP.remarks='';
  poGet({action:'po_meta'}).then(j=>{P.meta=j;P.me=j.me;if(P.tab==='dnew')distShow('dnew');}).catch(()=>{});
  const po1=['dpo','dnew','dinv'].find(x=>mine.includes(x)),data1=DATA_IDS.find(x=>pages.includes(x));
  DU.on=true;DU.pages=pages;DU.land=data1||po1||'';   // opens on the first page of the menu: the Dashboard when it is ticked
  if(data1){if(typeof showTab==='function')showTab(data1);}
  else if(po1)distShow(po1);
};
function distShow(tab){
  P.tab=tab;
  document.querySelectorAll('.dist-tab').forEach(b=>b.classList.toggle('active',b.dataset.tab===tab));
  document.querySelectorAll('.tab-btn:not(.dist-tab)').forEach(b=>b.classList.remove('active'));
  sections().forEach(s=>{s.style.display=s.id==='dist-'+tab?'block':'none';});
  const sf=$('shared-filters');if(sf)sf.style.display='none';
  const sec=$('dist-'+tab);if(!sec)return;
  if(tab==='dnew'){
    newPage(sec);
  }else if(tab==='dpo'){
    listPage(sec,'Purchase Orders',`<button class="btn-p right" style="margin-left:auto" data-po="tab" data-tab="dnew">+ New Purchase</button>`);
    loadList();
  }else{
    sec.innerHTML='<div class="as"><h3>My inventory (HP DEF)</h3><p class="om-psub">What you hold from completed Purchase Orders.</p><div id="po-inv"><div class="om-empty">Loading…</div></div></div>';
    drawDistInventory();
  }
}
/* the Distributor's Profile: its details (read only) and the phone number and e-mail it can add or change */
async function profileForm(){
  let pf;
  try{pf=(await poGet({action:'po_profile'})).profile;}catch(e){toast('Error: '+e.message,'er');return;}
  const kv=(l,v)=>`<div><div class="k">${l}</div><div class="v">${v}</div></div>`;
  const rn=r=>typeof OM_DIST!=='undefined'&&OM_DIST.roName?OM_DIST.roName(r):r;
  const lst=a=>a.length?esc(a.join(', ')):'—';
  modal(`<h3>My profile</h3><div class="om-msub">Your details. You can add or change your phone number and e-mail.</div>
    <div class="om-dl">${kv('Distributor',esc(pf.label))}${kv('Username',esc(pf.username))}${kv('Zone',lst(pf.zones))}${kv('Regions',lst(pf.regions.map(rn)))}${kv('Districts',lst(pf.districts))}${kv('Password changed',pf.pass_at?fmtDate(pf.pass_at):'—')}</div>
    <div class="om-grid" style="grid-template-columns:1fr 1fr;margin-top:10px"><div class="field"><label>Phone number</label><input type="text" id="pf-phone" maxlength="20" autocomplete="off" value="${esc(pf.phone)}"><div class="om-field-err" id="pf-e-phone"></div></div>
    <div class="field"><label>E-mail</label><input type="text" id="pf-email" maxlength="150" autocomplete="off" value="${esc(pf.email)}"><div class="om-field-err" id="pf-e-email"></div></div></div>
    <div class="om-field-err" id="pf-err"></div>
    <div class="om-foot"><button class="btn-g" data-po="close">Close</button><button class="btn-p" data-po="pf-save">Save</button></div>`,'om-narrow');
}
async function saveProfile(btn){
  ['phone','email'].forEach(k=>err('pf-e-'+k,''));err('pf-err','');busy(btn,true);
  try{await poPost('po_profile_save',{phone:$('pf-phone').value,email:$('pf-email').value});toast('Profile saved');closeM();}
  catch(e){if(e.fields)fieldErrs('pf-e-',e.fields);else err('pf-err',e.message);busy(btn,false);}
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
  ['notif-wrap','profile-btn','pwchg-btn','sup-btn'].forEach(id=>{const e=$(id);if(e)e.style.display='';});
  document.querySelectorAll('.dist-tab,.dist-sec,#po-ov,#dist-pw-btn,#dist-pf-btn').forEach(e=>e.remove());
  document.body.classList.remove('is-dist');DU.on=false;DU.pages=[];DU.land='';
  P.meta=null;P.list=[];P.dists=[];P.tab=null;
};

/* ── one click handler for everything above ── */
document.addEventListener('click',e=>{
  const b=e.target.closest('[data-po]');if(!b)return;
  const a=b.dataset.po,id=+b.dataset.id;
  if(a==='tab')distShow(b.dataset.tab);
  else if(a==='close')closeM();
  else if(a==='open')openPo(id);
  else if(a==='back')backToList();
  else if(a==='place-go')createPo(b);
  else if(a==='np-rm'){NP.items.splice(+b.dataset.i,1);drawNpRows();}
  else if(a==='decide')doDecide(id,b.dataset.ok==='1',b);
  else if(a==='upload')doUpload(id,b.dataset.kind,b);
  else if(a==='pay-open')askPay(id);
  else if(a==='pay')doPay(id,b);
  else if(a==='dist-add')addDist(b);
  else if(a==='dist-edit')editDist(P.dists.find(x=>x.id===id));
  else if(a==='dist-save')saveDist(id,b);
  else if(a==='dist-del')delDistAsk(id);
  else if(a==='dist-del-go')delDistGo(id,b);
  else if(a==='pw')pwForm();
  else if(a==='profile')profileForm();
  else if(a==='pf-save')saveProfile(b);
  else if(a==='pw-save')savePw(b);
});

/* sign-in / sign-out of a Distributor: the portal's own enterApp / doLogout do not know this kind of account */
const _show=window.showTab;
window.showTab=function(tab){
  if(DU.on&&DU.land&&tab==='dashboard'&&!DU.pages.includes('dashboard')){   // no Dashboard for this Distributor: it opens on its first page
    if(DATA_IDS.includes(DU.land))tab=DU.land;else{distShow(DU.land);return;}
  }
  document.querySelectorAll('.dist-sec').forEach(s=>{s.style.display='none';});document.querySelectorAll('.dist-tab').forEach(b=>b.classList.remove('active'));P.tab=null;_show(tab);};   // an officer-style page of the Distributor closes the Purchase Order pages
const _enter=window.enterApp;
window.enterApp=function(user){if(user&&user.role==='distributor'){distEnter(user);return;}_enter(user);};
const _out=window.doLogout;
window.doLogout=function(){distLeave();_out();};
})();
