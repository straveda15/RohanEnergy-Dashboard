/* distributor.js — Distributors and their Purchase Orders (PO) for HP DEF and TATA Motors.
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
const isTataPo=p=>p.brand==='tata';
const statusText=p=>isTataPo(p)&&p.status==='approved'?(isDist()?'Approved: upload POD':'Approved: waiting for POD'):((isDist()?PO_LBL:PO_ADM)[p.status]||p.status);
const pill=p=>`<span class="om-pill p-po-${esc(p.status)}">${esc(statusText(p))}</span>`;
const short=n=>String(n).replace(/^HP DEF - /,'');
function itemsText(p){return p.items.map(i=>`${esc(short(i.item))} × ${fmtN(i.ea)}${i.foc>0?` <span class="om-sub">(incl. ${fmtN(i.foc)} FOC)</span>`:''}`).join(', ');}
/* the one thing that can be done with a Purchase Order now, by this user: decide | invoice | pay | receipt | delivery | '' */
function stepOf(p){
  if(p.status==='pending')return isDist()?'':'decide';
  if(p.status==='approved')return isTataPo(p)?'delivery':'invoice';
  if(p.status==='pod')return isDist()?'pay':'';
  if(p.status==='paid')return 'receipt';
  return '';
}
const STEP_KIND={invoice:'pod',delivery:'pod',receipt:'payment'};
const docName=(p,kind)=>kind==='payment'?'payment receipt':(isTataPo(p)?'Proof of Delivery':'invoice');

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
    rows.map(p=>`<tr><td class="om-ref">${esc(p.po_no)}<div class="om-sub">${esc(p.brand_name)}</div></td><td>${fmtDate(p.created_at)}</td>${adm?`<td class="om-out"><b>${esc(p.dist)}</b><div class="om-sub">${esc(p.dist_user)}</div></td>`:''}<td class="om-wrap">${itemsText(p)}</td>
      <td class="om-num">${fmtN(p.ea)}</td><td class="om-num">${fmtN(p.litres)}</td><td class="om-num">${rs(p.amount)}</td><td>${pill(p)}</td>
      <td><div class="om-acts">${rowActs(p)}</div></td></tr>`).join('')}</tbody></table>`;
  if(typeof labelCells==='function')labelCells(box);
}
/* the quick buttons of a row: the step that is due, the uploaded documents, and the Purchase Order itself */
function rowActs(p){
  const st=stepOf(p),btn=(act,cls,label)=>`<button class="om-btn${cls}" data-po="${act}" data-id="${p.id}">${label}</button>`;
  let h='';
  if(st==='invoice')h+=`<button class="om-btn p" data-po="q-upload" data-id="${p.id}" data-kind="pod">Upload invoice</button>`;
  else if(st==='delivery')h+=`<button class="om-btn p" data-po="q-upload" data-id="${p.id}" data-kind="pod">Upload POD</button>`;
  else if(st==='pay')h+=btn('pay-open',' p','✓ Confirm payment');
  else if(st==='receipt')h+=`<button class="om-btn p" data-po="q-upload" data-id="${p.id}" data-kind="payment">Upload receipt</button>`;
  h+=docLink(p,'pod',isTataPo(p)?'POD':'Invoice')+docLink(p,'payment','Receipt');
  return h+(st==='decide'?btn('review',' p','Review')+btn('edit',' e','Edit'):btn('open','','Open'));   // as on a normal order: approving is done in the Review pop-up
}
const docUrl=(p,kind)=>'orders.php?action=po_download&id='+p.id+'&kind='+(kind==='pod'?'invoice':kind);
function docLink(p,kind,label){
  const f=p.files&&p.files[kind];if(!f)return'';
  const view=/\.(pdf|jpe?g|png)$/i.test(f.name);
  return `<a class="om-btn" style="text-decoration:none" href="${docUrl(p,kind)}${view?'&inline=1':''}"${view?' target="_blank" rel="noopener"':''}>${label}</a>`;
}
/* Upload from the row: the file is chosen, shown to be checked, then sent */
function quickUpload(id,kind){
  const p=P.list.find(x=>x.id===id);if(!p)return;
  let inp=$('po-quick-file');if(inp)inp.remove();
  inp=document.createElement('input');inp.type='file';inp.id='po-quick-file';inp.accept='.pdf,.xls,.xlsx,.doc,.docx,.csv,.jpg,.jpeg,.png';inp.style.display='none';
  inp.addEventListener('change',()=>{
    const f=inp.files&&inp.files[0];if(!f)return;
    const bad=fileProblem(f);if(bad){toast(bad,'er');return;}
    const name=docName(p,kind),ends=kind==='payment'||isTataPo(p);
    modal(`<h3>Upload the ${name}?</h3><div class="om-msub"><b>${esc(p.po_no)}</b>${isDist()?'':' · '+esc(p.dist)}</div>
      <div class="om-blk"><div class="k">File</div><div class="v">📎 ${esc(f.name)} <span class="om-sub">${fmtSize(f.size)}</span></div></div>
      ${ends?'<div class="om-note info">ⓘ The Purchase Order is completed with it and the units are added to the Distributor inventory.</div>':''}
      <div class="om-field-err" id="po-e-quick"></div>
      <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" id="po-quick-go" type="button">Upload</button></div>`,'om-narrow');
    $('po-quick-go').addEventListener('click',async e=>{
      const b=e.currentTarget;busy(b,true);err('po-e-quick','');
      try{await sendFile(id,kind,f);closeM();await loadList();}
      catch(x){err('po-e-quick',x.message);busy(b,false);}
    });
  });
  document.body.appendChild(inp);inp.click();
}
function listPage(sec,title,extra){
  P.openId=null;P.editing=false;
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
const PO_EV={placed:'Purchase Order placed',edited:'Purchase Order edited',approved:'Approved',rejected:'Rejected',invoice:'Invoice uploaded',pod:'Invoice uploaded',delivery:'Proof of Delivery uploaded',payment:'Payment confirmed',receipt:'Payment receipt uploaded',completed:'Completed'};
const secOf=()=>isDist()?$('dist-dpo'):$('tab-purchase');
const fmtSize=b=>b>=1048576?(b/1048576).toFixed(1)+' MB':Math.max(1,Math.round(b/1024))+' KB';
const FILE_TXT='PDF, Word, Excel, CSV or an image (JPG, JPEG, PNG)';
function fileBox(p,kind){
  const f=p.files&&p.files[kind];if(!f)return'';
  const url=docUrl(p,kind),view=/\.(pdf|jpe?g|png)$/i.test(f.name);
  return `<div class="om-podfile">📎 <b>${esc(f.name)}</b> <span class="om-sub">${fmtSize(f.size)}</span><span class="om-podlinks">${view?`<a href="${url}&inline=1" target="_blank" rel="noopener">View</a>`:''}<a href="${url}">Download</a></span></div>`;
}
function uploadBox(p,kind,replace){
  const lbl=docName(p,kind),max=(P.meta&&P.meta.receipt&&P.meta.receipt.max_bytes)||0;
  return `<div class="m">${replace?`Wrong file? Upload the correct ${lbl} — it replaces this one until the payment is confirmed.`:`Upload the ${lbl}`} — ${FILE_TXT}${max?' (max '+fmtSize(max)+')':''}.${kind==='payment'||isTataPo(p)?' The Purchase Order is completed with it and the units are added to the Distributor inventory.':''}</div>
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
    if(e.action==='delivery'){body+=fileBox(p,'pod');return `<div class="om-tli ${cls}"><div class="t">${esc(PO_EV.delivery)}</div>${body}</div>`;}
    if(e.action==='invoice'||e.action==='pod'){
      if(i===lastInv){body+=fileBox(p,'pod');if(p.status==='pod')body+=uploadBox(p,'pod',true);}
      else body+=`<div class="c">${esc(e.note||'')} <span class="om-sub">(replaced by a newer invoice)</span></div>`;
    }
    else if(e.action==='receipt')body+=fileBox(p,'payment');
    else if(e.action==='payment')body+=`<div class="c"><span class="om-sub">UTR / transaction id</span> <b>${esc(p.utr||'')}</b> · <span class="om-sub">Date</span> ${fmtDate(p.pay_date)} · <span class="om-sub">Amount paid</span> <b>${rs(p.pay_amount)}</b></div>`;
    else if(e.note)body+=`<div class="c">${esc(e.note)}</div>`;
    return `<div class="om-tli ${cls}"><div class="t">${esc(PO_EV[e.action]||e.action)}</div>${body}</div>`;
  }).join('');
  const up=[],st=p.status,open=st!=='completed'&&st!=='rejected';
  if(st==='pending')up.push(['Approved / Rejected by Rohan Energy','']);
  if(isTataPo(p)){
    if(st==='pending'||st==='approved')up.push(['Proof of Delivery',st==='approved'?uploadBox(p,'pod',false):'']);
  }else{
    if(st==='pending'||st==='approved')up.push(['Invoice',st==='approved'?uploadBox(p,'pod',false):'']);
    if(st==='pending'||st==='approved'||st==='pod')up.push(['Confirm payment',st==='pod'?(adm?'<div class="m">Waiting for the Distributor to confirm the payment.</div>':payBox(p)):'']);
    if(open)up.push(['Payment receipt',st==='paid'?uploadBox(p,'payment',false):'']);
  }
  if(open)up.push(['Completed — units added to the Distributor inventory','']);
  return h+up.map((u,i)=>`<div class="om-tli up${i===0?' next':''}"><div class="t">${esc(u[0])}</div>${u[1]}</div>`).join('');
}
function openPo(id){
  const p=P.list.find(x=>x.id===id),sec=secOf();if(!p||!sec)return;
  P.openId=id;P.editing=false;
  const adm=!isDist(),canRate=adm&&p.status==='pending';
  const kv=(l,v)=>`<div><div class="k">${l}</div><div class="v">${v}</div></div>`;
  const lines=p.items.map(i=>`<tr><td><b>${esc(i.item)}</b></td><td class="om-num">${fmtN(i.paid)}</td>
    <td class="om-num">${fmtN(i.foc)}</td><td class="om-num">${fmtN(i.ea)}</td><td class="om-num">${fmtN(i.litres)}</td>
    <td class="om-num">${rs(i.rate_incl)}</td><td class="om-num">${rs(i.amount)}</td></tr>`).join('');
  let left=`<h3>Purchase Order details</h3><p class="om-psub">${adm?`Placed by the Distributor <b>${esc(p.dist)}</b>.`:'Placed by you.'} It is decided by Rohan Energy.</p>`;
  if(p.status==='rejected')left+=`<div class="om-note err"><b>Rejected by ${esc(p.decided_by||'Rohan Energy')}</b>${p.review_comment?`: “${esc(p.review_comment)}”`:''}</div>`;
  else if(p.status==='pending')left+=`<div class="om-note info">ⓘ This Purchase Order is waiting for approval by Rohan Energy. ${adm?'Use “Review &amp; approve” to decide it; “Edit order &amp; rates” changes the quantity, FOC, rate or items first. ':(isTataPo(p)?'When it is approved, upload the Proof of Delivery: that completes it.':'When it is approved you upload the invoice, confirm the payment (UTR number) and upload the payment receipt.')}</div>`;
  left+=`<div class="om-dl">${kv('PO date',fmtDate(p.created_at))}${kv('Distributor',esc(p.dist))}${kv('Order to','Rohan Energy')}
    ${kv('Product',esc(p.brand_name))}${kv('Total quantity',fmtN(p.ea)+' EA'+(p.foc>0?' (incl. '+fmtN(p.foc)+' FOC)':'')+' · '+fmtN(p.litres)+' L')}${kv('Total amount (incl. GST)',rs(p.amount))}${kv(p.status==='rejected'?'Rejected by':'Approved by',p.decided_by?esc(p.decided_by)+(p.decided_at?' · '+fmtDT(p.decided_at):''):'—')}
    ${p.utr?kv('Payment',`UTR ${esc(p.utr)} · ${fmtDate(p.pay_date)} · ${rs(p.pay_amount)}`):''}</div>
    <div class="tw"><table class="om-cards po-lines"><thead><tr><th>Item</th><th class="om-num">Ordered (EA)</th><th class="om-num">FOC (EA)</th><th class="om-num">Total (EA)</th><th class="om-num">Litres</th><th class="om-num">Rate incl. GST / EA</th><th class="om-num">Amount</th></tr></thead><tbody>${lines}
      <tr><td><b>Total</b></td><td class="om-num"><b>${fmtN(p.paid_ea)}</b></td><td class="om-num"><b>${fmtN(p.foc)}</b></td><td class="om-num"><b>${fmtN(p.ea)}</b></td><td class="om-num"><b>${fmtN(p.litres)}</b></td><td></td><td class="om-num"><b>${rs(p.amount)}</b></td></tr></tbody></table></div>`;
  if(p.remarks)left+=`<div class="om-blk"><div class="k">Remarks</div><div class="om-quote">${esc(p.remarks)}</div></div>`;
  if(canRate)left+=`<div class="om-foot" style="margin-top:8px"><button class="btn-p" data-po="review" data-id="${id}">Review &amp; approve</button><button class="btn-g" data-po="edit" data-id="${id}">Edit order &amp; rates</button></div>`;
  sec.innerHTML=`<div class="om-dh"><button class="btn-g" data-po="back">← Back to Purchase Orders</button><h2>Purchase Order <span class="om-ref">${esc(p.po_no)}</span></h2>${pill(p)}</div>
    <div class="om-dcols"><div class="as">${left}</div>
    <div class="as"><h3>Status history</h3><p class="om-psub">Every step is recorded with user and time, from first to last. Greyed steps are still to come.</p><div class="om-tl">${poTimeline(p)}</div></div></div>`;
  window.scrollTo(0,0);
}
/* live updates: while the Purchase Order list or a Purchase Order page is open it re-checks the server every few seconds (nothing is touched while a pop-up is open or something is being typed) */
const poSig=l=>JSON.stringify(l);
async function poTick(){
  if(document.hidden||P.polling||P.editing)return;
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
/* ── Review: the same pop-up as a normal order (orders.js openReview): the lines as they stand, the comment, and Close / Edit order & rates / Reject / Approve ── */
const money2=n=>Number(n).toLocaleString('en-IN',{minimumFractionDigits:2,maximumFractionDigits:2});
const focCalc=(paid,tot,dlp)=>dlp>0&&tot>0?`<div class="om-foc-calc">DLP ${money2(dlp)} × ${fmtN(paid)} = ${money2(dlp*paid/tot)} after FOC × ${fmtN(tot)} = ${money2(dlp*paid)} (incl. GST)</div>`:'';
function reviewHtml(p){
  const kv=(k,v)=>`<div><div class="k">${k}</div><div class="v">${v||'—'}</div></div>`,d=p.dist_info||{};
  const rows=p.items.map(i=>`<tr><td>${esc(i.item)}${focCalc(i.paid,i.ea,i.rate_incl)}</td>
    <td class="om-num" data-l="Ordered (EA)">${fmtN(i.paid)}</td><td class="om-num" data-l="FOC (EA)">${fmtN(i.foc)}</td><td class="om-num" data-l="Total qty (EA)">${fmtN(i.ea)}</td><td class="om-num" data-l="Volume (L)">${fmtN(i.litres)}</td>
    <td class="om-num" data-l="Rate after FOC (₹/EA, incl. GST)">${money2(i.ea?i.amount/i.ea:0)}</td><td class="om-num" data-l="GST">${fmtN(i.gst)}%</td><td class="om-num" data-l="Amount (₹, incl. GST)">${money2(i.amount)}</td></tr>`).join('');
  return `<h3>Review Purchase Order ${esc(p.po_no)} ${pill(p)}</h3>
    <div class="om-msub">Placed by ${esc(p.dist)} (Distributor) on ${fmtDT(p.created_at)} — on approval the stock of these items is used up</div>
    <div class="om-dl">${kv('Distributor',esc(p.dist))}${kv('Username',esc(p.dist_user))}${kv('Product',esc(p.brand_name))}
      ${kv('Contact / Phone',esc([d.contact,d.phone].filter(Boolean).join(' · ')))}${kv('State',esc(d.state))}${kv('GSTIN',esc(d.gstin))}</div>
    <table class="om-mini om-lines om-rv"><thead><tr><th>Item</th><th class="om-num">Ordered (EA)</th><th class="om-num">FOC (EA)</th><th class="om-num">Total qty (EA)</th><th class="om-num">Volume (L)</th><th class="om-num">Rate after FOC (₹/EA, incl. GST)</th><th class="om-num">GST</th><th class="om-num">Amount (₹, incl. GST)</th></tr></thead><tbody>${rows}
      <tr class="tot"><td>Total</td><td></td><td></td><td class="om-num" data-l="Total qty (EA)">${fmtN(p.ea)}</td><td class="om-num" data-l="Volume (L)">${fmtN(p.litres)}</td><td></td><td></td><td class="om-num" data-l="Amount (₹)">${money2(p.amount)}</td></tr></tbody></table>
    <div class="om-sub om-rv-note">To change the <b>FOC</b> of a line, use <b>Edit order &amp; rates</b> — it has a FOC column.</div>
    ${p.remarks?`<div class="om-blk"><div class="k">Distributor remarks</div><div class="om-quote">${esc(p.remarks)}</div></div>`:''}
    <div class="om-blk"><div class="k">Your comment <span class="om-opt">(required when rejecting)</span></div><textarea id="po-cmt" maxlength="500" placeholder="Add a comment for the Distributor…"></textarea><div class="om-field-err" id="po-e-comment"></div></div>
    <div class="om-foot"><button class="btn-g" data-po="close">Close</button><button class="btn-g" data-po="edit" data-id="${p.id}">✎ Edit order &amp; rates</button><button class="om-btn-reject" data-po="decide" data-id="${p.id}" data-ok="0">✕ Reject</button><button class="btn-s" data-po="decide" data-id="${p.id}" data-ok="1">✓ Approve order</button></div>`;
}
async function openReview(id){
  modal('<div class="om-empty">Loading…</div>');
  try{const j=await poGet({action:'po_list'});P.list=j.pos||[];P.sig=poSig(P.list);}
  catch(e){modal(`<div class="om-empty" style="color:#e02424">${esc(e.message)}</div><div class="om-foot"><button class="btn-g" data-po="close">Close</button></div>`);return;}
  const p=P.list.find(x=>x.id===id);
  if(!p||p.status!=='pending'){closeM();openPo(id);return;}   // nothing to decide any more: show the Purchase Order
  modal(reviewHtml(p));
}
async function doDecide(id,ok,btn){
  const ta=$('po-cmt'),cmt=ta?ta.value.trim():'';
  if(ok){sendDecide(id,true,cmt,btn);return;}
  if(!cmt){if(ta){ta.classList.add('bad');ta.focus();}err('po-e-comment','Please enter a reason for rejecting this Purchase Order.');return;}
  const p=P.list.find(x=>x.id===id);   // rejecting is final: ask once more
  modal(`<h3>Reject Purchase Order ${esc(p?p.po_no:'')}</h3><div class="om-msub">Are you sure you want to reject this Purchase Order? It goes back to the Distributor with your reason: “${esc(cmt)}”.</div>
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="om-btn-reject" id="po-rej-go" type="button">Yes, reject</button></div>`,'om-narrow');
  $('po-rej-go').addEventListener('click',e=>sendDecide(id,false,cmt,e.currentTarget));
}
async function sendDecide(id,ok,comment,btn){
  busy(btn,true);
  try{await poPost('po_decide',{id,approve:ok,comment});closeM();toast(ok?'Purchase Order approved':'Purchase Order rejected');await loadList();if(P.openId)openPo(id);}
  catch(e){toast('Error: '+e.message,'er');busy(btn,false);}
}
/* ── Edit order & rates: the same page as editing a normal order (orders.js renderForm). The figures are the server's (po_edit with preview). ── */
let ED=null;
const rate4=(dlp,gst)=>String(Math.round(Number(dlp)/(1+Number(gst)/100)*1e4)/1e4);
const dlpOf=(rate,gst)=>Math.round(Number(rate)*(1+Number(gst)/100)*100)/100;
const gstOf=v=>{const g=parseFloat(v);return isNaN(g)?18:g;};
async function openEdit(id){
  closeM();
  try{
    const l=await poGet({action:'po_list'});P.list=l.pos||[];P.sig=poSig(P.list);
    if(!P.meta||!P.meta.products)P.meta=await poGet({action:'po_meta'});
  }catch(e){toast('Error: '+e.message,'er');return;}
  const p=P.list.find(x=>x.id===id),sec=secOf();if(!p||!sec)return;
  if(p.status!=='pending'){openPo(id);return;}
  // ea0 / foc0: what was there, so that an untouched FOC stays while the quantity is the same and follows the FOC list when it changes
  ED={id,brand:p.brand,n:0,rows:p.items.map(i=>({pid:i.pid,item:i.item,has_foc:i.has_foc,ea:String(i.paid),ea0:String(i.paid),foc:String(i.foc),foc0:String(i.foc),typed:false,gst:String(i.gst),fin:String(i.rate_incl),rate:rate4(i.rate_incl,i.gst)}))};
  P.openId=id;P.editing=true;
  const d=p.dist_info||{},ro=(l,v,wide)=>`<div class="field${wide?' om-wide':''}"><label>${l}</label><input type="text" class="ro" value="${esc(v||'')}" readonly tabindex="-1"></div>`;
  sec.innerHTML=`<div class="om-note info">ⓘ This Purchase Order was placed by a Distributor and is waiting for your approval. You can correct the quantity, the <b>FOC</b>, the <b>rate (₹ per EA, before GST)</b> or the <b>final rate (incl. GST)</b>, and the GST % of each item - the GST amount and the total incl. GST follow — the change is recorded in the order history. Then go back and approve it.</div>
  <div class="as">
    <h3>Edit Purchase Order ${esc(p.po_no)}</h3><p class="om-psub">Fields marked * are mandatory.</p>
    <div class="om-grid">${ro('PO date',fmtDate(p.created_at))}${ro('Distributor',p.dist)}${ro('Username',p.dist_user)}${ro('Product',p.brand_name)}${ro('Contact',d.contact)}${ro('Phone',d.phone)}${ro('State',d.state)}${ro('GSTIN',d.gstin)}${ro('Address',d.address,true)}</div>
    <div class="divider"></div>
    <div class="st" style="border:none;margin-bottom:0;padding-bottom:0">Order items</div>
    <div class="om-legend"><span class="om-sw"></span><span><b>Blue boxes with a ✎ can be changed</b> — quantity, FOC, rate, final rate and GST %. Grey fields are filled in automatically and cannot be edited.</span></div>
    <div id="po-ed-items"><table class="om-items"><thead><tr><th>Item *</th><th class="om-num" style="width:190px">✎ Quantity (EA) *</th><th class="om-num" style="width:120px">✎ FOC (EA)</th><th class="om-num" style="width:120px">Volume (litres)</th><th class="om-num" style="width:180px">✎ Rate (₹, before GST)</th><th class="om-num" style="width:170px">✎ Final rate (₹, incl. GST) *</th><th class="om-num" style="width:120px">GST (₹)</th><th class="om-num" style="width:170px">Total (₹, incl. GST)</th><th style="width:100px"></th></tr></thead><tbody id="po-ed-body"></tbody></table></div>
    <div class="om-field-err" id="po-e-edit"></div>
    ${p.remarks?`<div class="om-blk"><div class="k">Distributor remarks</div><div class="om-quote">${esc(p.remarks)}</div></div>`:''}
    <div class="om-form-actions"><button class="btn-p" type="button" data-po="ed-save" data-id="${id}">Save changes</button><span class="sp"></span><button class="btn-g" type="button" data-po="back">Cancel</button></div>
  </div>`;
  window.scrollTo(0,0);
  edDraw();
}
function edDraw(){
  const box=(cls,val,label,mode)=>`<input class="om-plain ${cls}" type="text" inputmode="${mode||'decimal'}" autocomplete="off" value="${esc(val)}" placeholder="0" aria-label="${label}">`;
  const rows=ED.rows.map((r,i)=>`<tr data-row="${i}"><td>${esc(r.item)}<div class="om-field-err" data-ederr="${r.pid}"></div></td>
    <td class="om-num" data-l="✎ Quantity (EA)">${box('om-qty',r.ea,'Quantity','numeric')}<div class="om-hint om-foc" data-note></div></td>
    <td class="om-num" data-l="✎ FOC (EA, free of cost)">${r.has_foc?box('om-foc-in',r.foc,'FOC','numeric'):'<input class="om-plain om-foc-in" type="text" value="0" disabled title="The 1X5L has no FOC">'}</td>
    <td class="om-num" data-l="Volume (litres)" data-vol>—</td>
    <td class="om-num" data-l="✎ Rate (₹ per EA, before GST)">${box('om-rate',r.rate,'Rate before GST')}</td>
    <td class="om-num" data-l="✎ Final rate (₹ per EA, incl. GST)">${box('om-final',r.fin,'Final rate incl. GST')}</td>
    <td class="om-num" data-l="GST (₹)"><div data-gstamt>—</div><div class="om-gstp">at <input class="om-gstin om-gst" type="text" inputmode="decimal" autocomplete="off" value="${esc(r.gst)}" placeholder="18" aria-label="GST %"> %</div></td>
    <td class="om-num" data-l="Total (₹, incl. GST)" data-amt>—</td>
    <td class="om-num">${ED.rows.length>1?`<button class="om-btn" type="button" data-po="ed-rm" data-i="${i}">Remove</button>`:''}</td></tr>`).join('');
  const rest=P.meta.products.filter(x=>x.brand===ED.brand&&!ED.rows.some(r=>r.pid===x.pid));
  const add=rest.length?`<tr class="om-addrow"><td><select id="po-ed-add"><option value="">Select item</option>${rest.map(x=>`<option value="${x.pid}">${esc(x.name)}</option>`).join('')}</select></td>
    <td class="om-num"><input class="om-qty" type="text" inputmode="numeric" autocomplete="off" id="po-ed-addea" placeholder="0"><div class="om-field-err" id="po-e-add"></div></td><td></td><td></td><td></td><td></td><td></td><td></td><td class="om-num"><button class="btn-p" type="button" data-po="ed-add">+ Add item</button></td></tr>`:'';
  $('po-ed-body').innerHTML=rows+add+`<tr class="tot"><td>Total</td><td class="om-num" id="po-ed-ea">—</td><td class="om-num" id="po-ed-foc">—</td><td class="om-num" id="po-ed-vol">—</td><td></td><td></td><td class="om-num" id="po-ed-gst">—</td><td class="om-num" id="po-ed-amt">—</td><td></td></tr>`;
  $('po-ed-body').querySelectorAll('tr[data-row] input').forEach(inp=>{
    inp.addEventListener('input',()=>edTyped(inp));
    if(inp.classList.contains('om-final'))inp.addEventListener('blur',()=>{const r=ED.rows[+inp.closest('tr').dataset.row];if(parseFloat(r.rate)>0){r.fin=String(dlpOf(r.rate,gstOf(r.gst)));inp.value=r.fin;}});
  });
  edPreview();
}
function edTyped(inp){
  const tr=inp.closest('tr'),r=ED.rows[+tr.dataset.row],v=inp.value.trim(),put=(sel,x)=>{tr.querySelector(sel).value=x;};
  if(inp.classList.contains('om-qty'))r.ea=v;
  else if(inp.classList.contains('om-foc-in')){r.foc=v;r.typed=true;}
  else if(inp.classList.contains('om-final')){r.fin=v;r.rate=parseFloat(v)>0?rate4(v,gstOf(r.gst)):'';put('.om-rate',r.rate);}
  else{   // the rate before GST or the GST %: the final rate follows
    if(inp.classList.contains('om-rate'))r.rate=v;else r.gst=v;
    r.fin=parseFloat(r.rate)>0?String(dlpOf(r.rate,gstOf(r.gst))):'';put('.om-final',r.fin);
  }
  edPreview();
}
function edAdd(){
  const sel=$('po-ed-add'),q=$('po-ed-addea'),pr=sel&&P.meta.products.find(x=>String(x.pid)===sel.value),ea=q?q.value.trim():'';
  if(!pr){err('po-e-add','Select an item');return;}
  if(!(/^\d+$/.test(ea)&&+ea>0)){err('po-e-add','Enter a quantity greater than 0');return;}
  const incl=pr.rate_incl==null?'':String(pr.rate_incl);
  ED.rows.push({pid:pr.pid,item:pr.name,has_foc:pr.foc,ea,ea0:'',foc:'',foc0:'',typed:false,gst:String(pr.gst),fin:incl,rate:incl?rate4(incl,pr.gst):''});
  edDraw();
}
const edItems=()=>ED.rows.map(r=>({pid:r.pid,ea:r.ea,foc:r.typed?r.foc:(r.ea===r.ea0?r.foc0:''),rate:r.fin,gst:r.gst}));
function edErrors(e){
  document.querySelectorAll('[data-ederr]').forEach(x=>{x.textContent='';});
  if(!e){err('po-e-edit','');return;}
  Object.keys(e.fields||{}).forEach(k=>{const m=/_(\d+)$/.exec(k),c=m&&document.querySelector(`[data-ederr="${m[1]}"]`);if(c)c.textContent=e.fields[k];});
  err('po-e-edit',e.message);
}
function edPreview(){
  const ed=ED,n=++ed.n;clearTimeout(ed.t);
  ['ea','foc','vol','gst','amt'].forEach(k=>{const c=$('po-ed-'+k);if(c)c.textContent='—';});
  ed.t=setTimeout(async()=>{
    if(ed!==ED||!$('po-ed-body')||ed.rows.some(r=>!r.ea))return;
    try{
      const j=await poPost('po_edit',{id:ed.id,preview:1,items:edItems()});
      if(ed!==ED||n!==ed.n||!$('po-ed-body'))return;
      edErrors(null);
      let gsum=0;
      j.lines.forEach(l=>{
        const i=ed.rows.findIndex(r=>r.pid===l.pid),r=ed.rows[i],tr=document.querySelector(`#po-ed-body tr[data-row="${i}"]`);if(!r||!tr)return;
        const g=Math.round(l.amount*100)/100-Math.round(l.amount*100/(100+l.gst)*100)/100;gsum+=g;
        tr.querySelector('[data-vol]').textContent=fmtN(l.litres);tr.querySelector('[data-amt]').textContent=money2(l.amount);tr.querySelector('[data-gstamt]').textContent=money2(g);
        tr.querySelector('[data-note]').innerHTML=l.foc>0?`+ ${fmtN(l.foc)} EA FOC (free of cost) = ${fmtN(l.ea)} EA`+focCalc(l.paid,l.ea,l.rate_incl):'';
        if(!r.typed&&r.has_foc){r.foc=String(l.foc);tr.querySelector('.om-foc-in').value=r.foc;}
      });
      const t=j.totals,set=(k,v)=>{const c=$('po-ed-'+k);if(c)c.textContent=v;};
      set('ea',fmtN(t.ea)+' EA');set('foc',fmtN(t.foc));set('vol',fmtN(t.litres)+' L');set('gst',money2(gsum));set('amt',money2(t.amount));
    }catch(e){if(ed===ED&&n===ed.n)edErrors(e);}
  },300);
}
async function edSave(id,btn){
  busy(btn,true);edErrors(null);
  try{const j=await poPost('po_edit',{id,items:edItems()});toast(`Purchase Order ${j.po.po_no} updated`);backToList();}
  catch(e){edErrors(e);busy(btn,false);}
}
function fileProblem(f){
  const max=(P.meta&&P.meta.receipt&&P.meta.receipt.max_bytes)||0;
  if(max&&f.size>max)return 'The file is too large. The limit is '+(max/1048576).toFixed(1)+' MB.';
  if(!/\.(pdf|xlsx?|docx?|csv|jpe?g|png)$/i.test(f.name))return 'Only '+FILE_TXT+' files can be uploaded.';
  return '';
}
async function sendFile(id,kind,f){
  const j=await poForm('po_upload',{id,kind},f),p=j.po;
  toast(p.status==='completed'?(isTataPo(p)?'Proof of Delivery uploaded: Purchase Order completed':'Payment receipt uploaded: Purchase Order completed'):'Invoice uploaded');
  return p;
}
async function doUpload(id,kind,btn){
  const inp=$('po-file-'+kind),f=inp&&inp.files[0],E='po-e-file-'+kind;
  err(E,'');
  if(!f){err(E,'Choose the file first.');return;}
  const bad=fileProblem(f);if(bad){err(E,bad);return;}
  busy(btn,true);
  try{await sendFile(id,kind,f);await loadList();openPo(id);}
  catch(e){err(E,e.message);toast('Error: '+e.message,'er');busy(btn,false);}
}
async function doPay(id,btn){
  err('po-e-utr','');
  const utr=($('po-utr')||{}).value||'';
  if(!utr.trim()){err('po-e-utr','Enter the UTR id or transaction id.');return;}
  busy(btn,true);
  try{await poPost('po_pay',{id,utr});closeM();toast('Payment confirmed: now upload the payment receipt');const inPage=P.openId===id;await loadList();if(inPage)openPo(id);}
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
  const m=P.meta,me=m.me||{},noPrice=m.products.filter(p=>p.rate_incl==null).map(p=>p.name),names=brandNames(me.brands);
  NP.items=NP.items.filter(x=>m.products.some(p=>p.pid===x.pid));
  const ro=(l,v)=>`<div class="field"><label>${l}</label><div class="po-static">${esc(v||'')}</div></div>`;   // plain text boxes: nothing to click into or type in
  const hp=(me.brands||[]).includes('hp'),tata=(me.brands||[]).includes('tata');
  sec.innerHTML=`<div class="om-note info">ⓘ Your Purchase Order is sent to <b>Rohan Energy</b> for approval.${hp?' <b>HP DEF</b>: once approved, upload the <b>invoice</b>, confirm the <b>payment</b> (UTR number) and upload the <b>payment receipt</b>.':''}${tata?' <b>TATA Motors</b>: once approved, upload the <b>Proof of Delivery</b>.':''}${hp&&tata?' Both on one form are placed as <b>two Purchase Orders</b>.':''} The units are added to your inventory when it is completed.</div>
    ${noPrice.length?`<div class="om-note warn">⚠ The price of ${noPrice.map(esc).join(', ')} has not been set yet, so it cannot be ordered. Please contact Rohan Energy.</div>`:''}
    <div class="as"><div style="display:flex;justify-content:space-between;align-items:flex-start;gap:10px;flex-wrap:wrap"><h3>Create Purchase Order <span class="om-ref">${esc(names)}</span></h3></div>
      <p class="om-psub">The Purchase Order number is generated on save. Fields marked * are mandatory.</p>
      <div class="om-grid">${ro('PO date',fmtDate(today()))}${ro('Distributor',me.label)}${ro('Order to','Rohan Energy')}</div>
      <div class="divider"></div>
      <div class="st" style="border:none;margin-bottom:0;padding-bottom:0">Order items</div>
      <div class="om-legend"><span class="om-sw"></span><span><b>Blue boxes with a ✎ can be changed</b> — the quantity. Grey fields are filled in automatically and cannot be edited. FOC (free of cost) comes on top of the quantity you order and is not billed.</span></div>
      <div id="po-w-items"><div class="tw"><table class="om-items po-items"><thead><tr><th>Item *</th><th class="om-num">✎ Quantity (EA) *</th><th class="om-num">FOC (EA)</th><th class="om-num">Total (EA)</th><th class="om-num">Volume (litres)</th><th class="om-num">Rate (₹ per EA, incl. GST)</th><th class="om-num">Amount (₹, incl. GST)</th><th></th></tr></thead><tbody id="po-items-body"></tbody></table></div>
        <div class="om-field-err" id="po-e-items"></div></div>
      <div class="field om-remarks"><label>Remarks (optional)</label><textarea id="po-remarks" maxlength="500" rows="2" placeholder="Delivery address, urgency, notes for Rohan Energy…">${esc(NP.remarks)}</textarea></div>
      <div class="om-form-actions"><button class="btn-p" id="po-place" type="button">Place Purchase Order →</button><span class="sp"></span><button class="btn-g" id="po-clear" type="button">Clear</button></div></div>`;
  drawNpRows();
  $('po-remarks').addEventListener('input',e=>{NP.remarks=e.target.value;});
  $('po-place').addEventListener('click',e=>askPlace(e.currentTarget));
  $('po-clear').addEventListener('click',()=>{NP.items=[];NP.remarks='';newPage(sec);});
}
const BRAND_NAME={hp:'HP DEF',tata:'TATA Motors'};
const brandNames=b=>(b&&b.length?b:['hp']).map(x=>BRAND_NAME[x]||x).join(' + ');
const npSend=()=>NP.items.map(x=>({pid:x.pid,ea:String(x.ea||'').trim()}));
let npTimer=null,npAsked=0;
/* the figures of the form (FOC, total EA, litres, amount) are the server's: asked shortly after the typing stops */
function npTotals(){
  clearTimeout(npTimer);
  npTimer=setTimeout(async()=>{
    const n=++npAsked;
    try{const q=await poPost('po_quote',{items:npSend()});if(n===npAsked)npFill(q);}catch(e){err('po-e-items',e.message);}
  },250);
}
function npFill(q){
  const by={};q.lines.forEach(l=>{by[l.pid]=l;});
  document.querySelectorAll('#po-items-body tr[data-prow]').forEach(tr=>{
    const x=NP.items[+tr.dataset.prow],l=x&&by[x.pid],set=(k,v)=>{const c=tr.querySelector(`[data-${k}]`);if(c)c.textContent=v;};
    set('pf',l?fmtN(l.foc):'—');set('pe',l?fmtN(l.ea):'—');set('pl',l?fmtN(l.litres):'—');set('pa',l?rs(l.amount):'—');
  });
  const t=q.totals,set=(id,v)=>{const e=$(id);if(e)e.textContent=v;};
  set('po-t-paid',fmtN(t.paid));set('po-t-foc',fmtN(t.foc));set('po-t-ea',fmtN(t.ea));set('po-t-l',fmtN(t.litres));set('po-t-amt',rs(t.amount));
}
function drawNpRows(){
  const body=$('po-items-body');if(!body)return;
  const prods=P.meta.products,used=NP.items.map(x=>x.pid),free=prods.filter(p=>!used.includes(p.pid));
  const rows=NP.items.map((x,i)=>{
    const p=prods.find(y=>y.pid===x.pid);
    return `<tr data-prow="${i}"><td><b>${esc(p.name)}</b></td>
      <td class="om-num" data-l="✎ Quantity (EA)"><input class="om-plain po-qty" type="text" inputmode="numeric" autocomplete="off" value="${esc(x.ea)}" placeholder="0" aria-label="Quantity of ${esc(p.name)}"><div class="om-field-err" id="po-e-ea_${p.pid}"></div></td>
      <td class="om-num" data-l="FOC (EA)" data-pf>—</td><td class="om-num" data-l="Total (EA)" data-pe>—</td>
      <td class="om-num" data-l="Volume (litres)" data-pl>—</td><td class="om-num" data-l="Rate (₹ per EA, incl. GST)">${rs(inclRate(p))}</td>
      <td class="om-num" data-l="Amount (₹, incl. GST)" data-pa>—</td><td class="om-num"><button class="om-btn" type="button" data-po="np-rm" data-i="${i}">Remove</button></td></tr>`;
  }).join('');
  const add=free.length?`<tr class="om-addrow"><td><select id="po-add-item"><option value="">Select item</option>${free.map(p=>`<option value="${p.pid}"${p.rate_incl==null?' disabled':''}>${esc(p.name)}${p.rate_incl==null?' (price not set)':''}</option>`).join('')}</select></td>
      <td class="om-num"><input class="om-qty" type="text" inputmode="numeric" autocomplete="off" id="po-add-ea" placeholder="0"><div class="om-field-err" id="po-e-add"></div></td><td class="om-num">—</td><td class="om-num">—</td><td class="om-num">—</td><td class="om-num">—</td><td class="om-num">—</td>
      <td class="om-num"><button class="btn-p" type="button" id="po-add-btn">+ Add item</button></td></tr>`:'';
  body.innerHTML=rows+add+`<tr class="tot"><td>Total</td><td class="om-num" id="po-t-paid">0</td><td class="om-num" id="po-t-foc">0</td><td class="om-num" id="po-t-ea">0</td><td class="om-num" id="po-t-l">0</td><td></td><td class="om-num" id="po-t-amt">₹0</td><td></td></tr>`;
  body.querySelectorAll('tr[data-prow]').forEach(tr=>{
    const inp=tr.querySelector('.po-qty'),i=+tr.dataset.prow;
    inp.addEventListener('input',()=>{const c=inp.value.replace(/\D+/g,'');if(c!==inp.value)inp.value=c;NP.items[i].ea=c;npTotals();});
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
async function askPlace(btn){
  document.querySelectorAll('#dist-dnew .om-field-err').forEach(e=>e.textContent='');
  if(!NP.items.length){err('po-e-items','Add at least one item.');return;}
  const bad=NP.items.find(x=>!(parseInt(x.ea,10)>0));
  if(bad){err('po-e-ea_'+bad.pid,'Enter a quantity of 1 or more.');return;}
  busy(btn,true);let q;
  try{q=await poPost('po_quote',{items:npSend()});}catch(e){err('po-e-items',e.message);return;}finally{busy(btn,false);}
  const two=new Set(q.lines.map(l=>l.brand)).size>1;
  const rows=q.lines.map(l=>`<tr><td><b>${esc(l.item)}</b></td><td class="om-num">${fmtN(l.paid)}</td><td class="om-num">${fmtN(l.foc)}</td><td class="om-num">${fmtN(l.ea)}</td><td class="om-num">${rs(l.amount)}</td></tr>`).join('');
  const t=q.totals;
  modal(`<h3>Place this Purchase Order?</h3><div class="om-msub">It is sent to <b>Rohan Energy</b> for approval. Please check the items and the total.</div>
    ${two?'<div class="om-note info">ⓘ HP DEF and TATA Motors are placed as <b>two separate Purchase Orders</b>.</div>':''}
    <div class="tw"><table class="om-cards"><thead><tr><th>Item</th><th class="om-num">Ordered (EA)</th><th class="om-num">FOC (EA)</th><th class="om-num">Total (EA)</th><th class="om-num">Amount (incl. GST)</th></tr></thead><tbody>${rows}
    <tr><td><b>Total</b></td><td class="om-num"><b>${fmtN(t.paid)}</b></td><td class="om-num"><b>${fmtN(t.foc)}</b></td><td class="om-num"><b>${fmtN(t.ea)}</b></td><td class="om-num"><b>${rs(t.amount)}</b></td></tr></tbody></table></div>
    ${NP.remarks?`<div class="om-sub" style="margin-top:8px">Remarks: “${esc(NP.remarks)}”</div>`:''}
    <div class="om-foot"><button class="btn-g" data-po="close">Cancel</button><button class="btn-p" data-po="place-go">Yes, place ${two?'both Purchase Orders':'Purchase Order'}</button></div>`,'om-po');
}
async function createPo(btn){
  busy(btn,true);
  try{const j=await poPost('po_create',{items:npSend(),remarks:NP.remarks||''});closeM();toast(j.po2?`Purchase Orders ${j.po.po_no} and ${j.po2.po_no} placed`:'Purchase Order '+j.po.po_no+' placed');NP.items=[];NP.remarks='';distShow('dpo');}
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
    body+=r('<b>Total inventory</b> <span class="om-sub">Rohan + Distributors</span>',gv,gv.every(v=>v!=null)?gv.reduce((a,b)=>a+b,0):null,'po-sum');
  }else{
    const d=j.rows[0]||{by_item:{},ea:0};
    body+=r('Your inventory',cols.map(c=>d.by_item[c]||0),d.ea,'po-sum');
  }
  return `<div class="tw"><table class="om-cards"><thead>${head}</thead><tbody>${body}</tbody></table></div>`;
}
async function drawDistInventory(){
  const box=$('po-inv');if(!box)return;
  try{const j=await inventoryData();box.innerHTML=invTable(j,!isDist())+`<div class="om-hint">Units are added to a Distributor's inventory when its Purchase Order is <b>completed</b> (HP DEF: invoice, payment and payment receipt. TATA Motors: Proof of Delivery).</div>`;}
  catch(e){box.innerHTML=`<div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;}
}
/* the Inventory page of the Super Admin (orders.js drawInventory leaves an empty #po-inv-card for it) */
window.poFillInventory=function(){
  const c=$('po-inv-card');if(!c)return;
  c.innerHTML='<h3>Distributor inventory</h3><p class="om-psub">Rohan Energy\'s own stock plus what each Distributor holds. Only completed Purchase Orders count for a Distributor.</p><div id="po-inv"><div class="om-empty">Loading…</div></div>';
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
/* the form: pick a Zone from the drop-down -> its regions show as tick boxes -> the sales areas of the regions ticked show as tick boxes.
 * What is ticked is kept in P.fs[form] (region -> set of sales areas), so it survives switching to another zone and back: one Distributor can cover regions of several zones. */
const pgChk=(id,l,d)=>`<label class="om-pchk"><input type="checkbox" data-dpg="${id}"${!d||(d.pages||[]).includes(id)?' checked':''}> ${l}</label>`;
const PO_PG=[['dnew','New Purchase'],['dpo','Purchase Orders'],['dinv','My Inventory']];   // the Distributor's own pages
const DATA_PG=[['dashboard','Dashboard'],['rawdata','Raw Data'],['mis','MIS'],['approvals','Pending Approvals'],['allorders','All Orders'],['returns','Returns'],['foc','FOC'],['sap','SAP Numbers'],['roreport','RO Report']];   // the normal portal pages: read only, the data of its own area
const ALL_PG=PO_PG.concat(DATA_PG);
function pagesBlock(p,d){
  return `    <div class="po-sec">Pages this Distributor can see</div>
    <div class="field om-pages" id="${p}-pages"><div class="om-hint" style="margin:0 0 6px">Tick the pages. A page that is not ticked is hidden from the Distributor's menu. Takes effect the next time it opens the portal.</div>
      <div class="po-pgh">Purchase Order pages</div><div class="om-pgrid">${PO_PG.map(([id,l])=>pgChk(id,l,d)).join('')}</div>
      <div class="po-pgh" style="margin-top:10px">Portal pages <span class="om-sub">— view only; they show the data of the regions and sales areas chosen above (like a Regional Officer)</span></div><div class="om-pgrid">${DATA_PG.map(([id,l])=>pgChk(id,l,d)).join('')}</div>
      <div class="om-field-err" id="${p}-e-pages"></div></div>`;
}
function distFields(p,d){
  const f=(id,label,val,extra)=>`<div class="field"><label>${label}</label><input type="text" id="${p}-${id}" value="${esc(val||'')}" autocomplete="off" ${extra||''}><div class="om-field-err" id="${p}-e-${id}"></div></div>`;
  const zs=OM_DIST.zones();
  return `<div class="po-sec">Profile</div><div class="om-grid om-grid4">${f('label','Distributor name *',d&&d.label,'maxlength="150" placeholder="e.g. Sharma Traders"')}${f('user','Username *',d&&d.username,d?'readonly class="ro"':'maxlength="40" placeholder="letters, numbers, _"')}
    <div class="field"><label>${d?'New password <span class="om-sub">(leave empty to keep the current one)</span>':'Password *'}</label>${typeof pwField==='function'?pwField(p+'-password','Min 8 characters','new-password'):`<input type="password" id="${p}-password" autocomplete="new-password">`}<div class="om-field-err" id="${p}-e-password"></div></div>
    ${d?f('phone','Phone number',d.phone,'maxlength="20"')+f('email','E-mail',d.email,'maxlength="150"'):''}</div>
    <div class="po-sec">Products it can order</div>
    <div class="field om-pages" id="${p}-brandbox"><div class="om-pgrid">${['hp','tata'].map(b=>`<label class="om-pchk"><input type="checkbox" data-dbr="${b}"${!d||(d.brands||['hp']).includes(b)?' checked':''}> ${BRAND_NAME[b]}</label>`).join('')}</div><div class="om-field-err" id="${p}-e-brands"></div></div>
    <div class="po-sec">Area covered <span class="om-sub">— choose a zone, tick its regions, then its sales areas, as for a Regional Officer. Pick another zone to add more.</span></div>
    <div class="om-grid om-grid4"><div class="field"><label>Zone</label><select id="${p}-zone"><option value="">Select zone…</option>${Object.keys(zs).map(z=>`<option value="${esc(z)}">${esc(z)}</option>`).join('')}</select></div></div>
    <div class="field"><label>Regions *</label><div id="${p}-regs" class="po-dreg"></div><div class="om-field-err" id="${p}-e-regions"></div></div>
    <div class="field"><label>Sales areas (SA) *</label>${d&&!Object.keys(d.sales_areas||{}).length?'<div class="om-hint">This Distributor was set up with districts and sees every sales area they touch. Tick its sales areas and save.</div>':''}<div id="${p}-dist" class="po-dist"></div><div class="om-field-err" id="${p}-e-sales_areas"></div></div>
    <div class="po-sum" id="${p}-sum"></div>
    ${d?pagesBlock(p,d):''}`;
}
const fsOf=p=>P.fs[p]||(P.fs[p]={});
const zoneRos=p=>{const z=($(p+'-zone')||{}).value;return z&&OM_DIST.zones()[z]?OM_DIST.zones()[z].ros:[];};
function distInit(p,d){
  const s={};if(d)d.regions.forEach(r=>{s[r]=new Set((d.sales_areas||{})[r]||[]);});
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
    dist.innerHTML=!ros.length?'<div class="om-hint">Choose a zone first.</div>':!on.length?'<div class="om-hint">Tick a region above to see its sales areas.</div>':on.map(r=>{
      const all=P.geo[r]||{},names=Object.keys(all);
      return `<div class="po-dreg" data-ro="${esc(r)}"><div class="om-distbar"><b>${esc(OM_DIST.roName(r))}</b>${names.length?`<button type="button" class="om-btn" data-pod="all">Select all</button><button type="button" class="om-btn" data-pod="none">Clear</button><span class="om-sub">${names.filter(n=>s[r].has(n)).length} of ${names.length} selected</span>`:''}</div>
        ${names.length?`<div class="om-roset">${names.map(n=>`<label class="om-chk"><input type="checkbox" data-pd value="${esc(n)}"${s[r].has(n)?' checked':''}> ${esc(n)} <span class="om-sub">· ${all[n]?all[n]+' SAP':'no SAP numbers yet'}</span></label>`).join('')}</div>`:'<div class="om-hint">No sales areas are listed for this region.</div>'}</div>`;}).join('');
  }
  const sum=$(p+'-sum');
  if(sum){
    const by={};Object.keys(s).forEach(r=>{const z=Object.keys(zs).find(k=>zs[k].ros.includes(r))||'';(by[z]=by[z]||[]).push(`${OM_DIST.roName(r)} (${s[r].size})`);});
    const zn=Object.keys(by);
    const saps=Object.keys(s).reduce((t,r)=>t+Array.from(s[r]).reduce((a,n)=>a+((P.geo[r]||{})[n]||0),0),0);
    sum.innerHTML=zn.length?`<b>Selected:</b> ${zn.map(z=>`${esc(z)} — ${by[z].map(esc).join(', ')}`).join(' &nbsp;|&nbsp; ')} <span class="om-sub">(number = sales areas)</span> &nbsp; <b>${fmtN(saps)} SAP numbers</b>`:'<span class="om-sub">Nothing selected yet.</span>';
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
  const g=k=>($(p+'-'+k)||{}).value||'',s=fsOf(p),sales_areas={};
  Object.keys(s).forEach(r=>{sales_areas[r]=Array.from(s[r]);});
  return {label:g('label'),username:g('user'),password:g('password'),phone:g('phone'),email:g('email'),regions:Object.keys(s),sales_areas,brands:[...document.querySelectorAll('#'+p+'-brandbox input[data-dbr]')].filter(x=>x.checked).map(x=>x.dataset.dbr),pages:$(p+'-pages')?[...document.querySelectorAll('#'+p+'-pages input[data-dpg]')].filter(x=>x.checked).map(x=>x.dataset.dpg):undefined};
}
function distErrs(p,e){
  ['label','user','password','phone','email','brands','regions','sales_areas','pages'].forEach(k=>err(p+'-e-'+k,''));
  const m=Object.assign({},e.fields||{});if(m.username){m.user=m.username;delete m.username;}
  fieldErrs(p+'-e-',m);
}
window.poRenderDistBox=async function(){
  const box=$('po-dist-box');if(!box)return;
  box.innerHTML='<h3>Distributors</h3><div class="om-empty">Loading…</div>';
  try{P.dists=(await poGet({action:'po_dist_list'})).distributors;P.geo=(await poGet({action:'po_geo'})).sas||{};}
  catch(e){box.innerHTML=`<h3>Distributors</h3><div class="om-empty" style="color:#e02424">Could not load: ${esc(e.message)}</div>`;return;}
  const sum=(a,n)=>a.length?`<span title="${esc(a.join(', '))}">${a.length} ${n}${a.length===1?'':'s'}</span>`:'—';
  const list=P.dists.length?`<div class="tw"><table class="om-cards"><thead><tr><th>Distributor</th><th>Username</th><th>Products</th><th>Zones</th><th>Regions</th><th>Sales areas</th><th class="om-num">POs</th><th>Actions</th></tr></thead><tbody>${P.dists.map(d=>{const sa=[].concat(...Object.values(d.sales_areas||{}));return `<tr><td class="om-out"><b>${esc(d.label)}</b><div class="om-sub">${[d.phone,d.email].filter(Boolean).map(esc).join(' · ')}</div></td><td>${esc(d.username)}</td>
    <td>${esc(brandNames(d.brands))}</td><td>${sum(d.zones,'zone')}</td><td>${sum(d.regions.map(OM_DIST.roName),'region')}</td><td>${sa.length?sum(sa,'sales area'):'<span class="om-sub">set up by district: Edit and tick sales areas</span>'}</td>
    <td class="om-num">${d.pos}${d.pending?` <span class="om-sub">(${d.pending} pending)</span>`:''}</td>
    <td><div class="om-acts"><button class="om-btn" data-po="dist-edit" data-id="${d.id}">Edit</button><button class="om-btn d" data-po="dist-del" data-id="${d.id}">Delete</button></div></td></tr>`;}).join('')}</tbody></table></div>`:'<div class="om-empty">No Distributor yet.</div>';
  box.innerHTML=`<h3>Add Distributor</h3><p class="om-psub">A Distributor places <b>Purchase Orders</b> (HP DEF, TATA Motors or both) with Rohan Energy. It signs in on the “Rohan Energy” tab with this username and password. Choose its zones, regions and sales areas below: its data pages show only that area. The pages it can see, and its phone number and e-mail, are set later with Edit.</p>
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
    sec.innerHTML='<div class="as"><h3>My inventory</h3><p class="om-psub">What you hold from completed Purchase Orders.</p><div id="po-inv"><div class="om-empty">Loading…</div></div></div>';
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
    <div class="om-dl">${kv('Distributor',esc(pf.label))}${kv('Username',esc(pf.username))}${kv('Products',esc(brandNames(pf.brands)))}${kv('Zone',lst(pf.zones))}${kv('Regions',lst(pf.regions.map(rn)))}${kv('Sales areas',lst(pf.sales_areas||[]))}${kv('Password changed',pf.pass_at?fmtDate(pf.pass_at):'—')}</div>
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
  else if(a==='q-upload')quickUpload(id,b.dataset.kind);
  else if(a==='review')openReview(id);
  else if(a==='edit')openEdit(id);
  else if(a==='ed-rm'){ED.rows.splice(+b.dataset.i,1);edDraw();}
  else if(a==='ed-add')edAdd();
  else if(a==='ed-save')edSave(id,b);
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
