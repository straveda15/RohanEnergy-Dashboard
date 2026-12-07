// Runs the WEB's own Sales Order / Tax Invoice code (site/jspdf.umd.min.js + qrcode.js + salesorder.js) without a browser, in macOS JavaScriptCore.
//   osascript -l JavaScript web_pdf.js <siteDir> <cases.json> <outDir> <pageUrl> <compress 0|1>
//   cases.json = [{"id": "...", "order": <order as orders.php?action=get returns it>, "docs": ["so", "invoice"]}]   (docs optional: both)
//   pageUrl = the web page's address (document.baseURI): the Tax Invoice's QR code points to invoice.html next to it.
// Writes <outDir>/<id>.<doc>.web.pdf and prints "<id>.<doc>\t<file name>" per document.
ObjC.import('Foundation');
function read(p){var s=$.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null);if(!s||(s.isNil&&s.isNil()))throw new Error('cannot read '+p);return s.js;}
var B64="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=";
function btoa(s){var o="",i=0;while(i<s.length){var a=s.charCodeAt(i++),b=s.charCodeAt(i++),c=s.charCodeAt(i++);var e1=a>>2,e2=((a&3)<<4)|(b>>4),e3=((b&15)<<2)|(c>>6),e4=c&63;if(isNaN(b)){e3=64;e4=64;}else if(isNaN(c))e4=64;o+=B64[e1]+B64[e2]+B64[e3]+B64[e4];}return o;}
function atob(s){s=s.replace(/[^A-Za-z0-9+/=]/g,"");var o="",i=0;while(i<s.length){var e1=B64.indexOf(s[i++]),e2=B64.indexOf(s[i++]),e3=B64.indexOf(s[i++]),e4=B64.indexOf(s[i++]);o+=String.fromCharCode((e1<<2)|(e2>>4));if(e3!=64)o+=String.fromCharCode(((e2&15)<<4)|(e3>>2));if(e4!=64)o+=String.fromCharCode(((e3&3)<<6)|e4);}return o;}
var G=this;G.atob=atob;G.btoa=btoa;G.window=G;G.self=G;
var navigator={userAgent:'jxa'};G.navigator=navigator;
var console={log:function(){},warn:function(){},error:function(){}};G.console=console;
function run(argv){
  var site=argv[0],cases=JSON.parse(read(argv[1])),dir=argv[2],base=argv[3],compress=argv[4]!=='0';
  G.document={baseURI:base};
  G.URL=function(rel,b){this.href=b.replace(/[^\/]*$/,'')+rel;};
  (0,eval)(read(site+'/jspdf.umd.min.js'));
  (0,eval)(read(site+'/qrcode.js'));
  var so=read(site+'/salesorder.js');
  if(!compress)so=so.split('compress:true').join('compress:false');
  (0,eval)(so);
  var names=[];
  cases.forEach(function(c){(c.docs||['so','invoice']).forEach(function(kind){
    var o=JSON.parse(JSON.stringify(c.order)),r;
    try{r=kind==='invoice'?G.OM_SO.makeInvoice(o):G.OM_SO.make(o);}catch(e){names.push(c.id+'.'+kind+'\tERROR '+e.message);return;}
    var d=$.NSData.alloc.initWithBase64EncodedStringOptions(btoa(r.doc.output()),0);
    d.writeToFileAtomically(dir+'/'+c.id+'.'+kind+'.web.pdf',true);names.push(c.id+'.'+kind+'\t'+r.name);
  });});
  return names.join('\n');
}
