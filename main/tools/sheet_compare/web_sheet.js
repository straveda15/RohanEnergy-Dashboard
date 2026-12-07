// The WEB's way of reading an upload, without a browser (macOS JavaScriptCore): site/xlsx.mini.min.js (SheetJS) and the reading functions of site/orders.js
// (sapuRead + hdrKey, copied out of orders.js when this runs, so they are always the web's current ones).
//   osascript -l JavaScript web_sheet.js <siteDir> <files.json>      files.json = ["/path/a.xlsx", ...]
// Prints JSON: [{file, sheet: {ref, r0, aoa} | {error}, sap: {rows} | {error}}]   aoa = sheet_to_json(header:1, raw:true, defval:null, blankrows:true) of the first sheet
ObjC.import('Foundation');
function read(p){var s=$.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null);if(!s||(s.isNil&&s.isNil()))throw new Error('cannot read '+p);return s.js;}
function bytes(p){var d=$.NSData.dataWithContentsOfFile(p);var b64=d.base64EncodedStringWithOptions(0).js;return b64;}
var G=this;G.window=G;G.self=G;var console={log:function(){},warn:function(){},error:function(){}};G.console=console;
function cut(src,name){var i=src.search(new RegExp('(async )?function '+name+'\\('));if(i<0)throw new Error(name+' not found');var j=src.indexOf('{',i),d=0,k=j;
  for(;k<src.length;k++){var c=src[k];
    if(c==='{')d++;else if(c==='}'){d--;if(!d)break;}
    else if(c==="'"||c==='"'||c==='`'){var q=c;k++;while(k<src.length&&src[k]!==q){if(src[k]==='\\')k++;k++;}}
    else if(c==='/'&&src[k+1]==='/'){while(k<src.length&&src[k]!=='\n')k++;}
    else if(c==='/'&&src[k+1]==='*'){k=src.indexOf('*/',k+2)+1;}
    else if(c==='/'&&/[(,=:\[!&|?{};+]\s*$/.test(src.slice(Math.max(j,k-20),k))){var cls=false;k++;while(k<src.length&&(src[k]!=='/'||cls)){if(src[k]==='\\')k++;else if(src[k]==='[')cls=true;else if(src[k]===']')cls=false;k++;}}   // a regular expression
  }
  return src.slice(i,k+1);}
function run(argv){
  var site=argv[0],files=JSON.parse(read(argv[1]));
  (0,eval)(read(site+'/xlsx.mini.min.js'));
  var ojs=read(site+'/orders.js');
  var hk=/const hdrKey=[^;]*;/.exec(ojs)[0].replace('const ','var ');
  // the same function made synchronous: its only awaits are loading SheetJS (already loaded) and reading the file
  (0,eval)(hk+'\nvar ensureXlsx=function(){};\n'+cut(ojs,'sapuRead').replace('async function sapuRead','G.sapuRead=function').replace(/await /g,''));
  var X=G.XLSX,out=[];
  files.forEach(function(f){
    var b64=bytes(f),name=f.split('/').pop(),r={file:name};
    try{
      var wb=X.read(b64,{type:'base64'});var ws=wb.Sheets[wb.SheetNames[0]];
      if(!ws||!ws['!ref'])r.sheet={error:'empty'};
      else r.sheet={ref:ws['!ref'],r0:X.utils.decode_range(ws['!ref']).s.r,aoa:X.utils.sheet_to_json(ws,{header:1,raw:true,defval:null,blankrows:true})};
    }catch(e){r.sheet={error:'unreadable: '+e.message};}
    // sapuRead is async: run it and collect the result synchronously (no real awaits inside once XLSX is loaded)
    var bin=atob_(b64),ab=new ArrayBuffer(bin.length),u8=new Uint8Array(ab);for(var i=0;i<bin.length;i++)u8[i]=bin.charCodeAt(i);
    var fake={name:name,size:bin.length,arrayBuffer:function(){return ab;}};
    try{r.sap={rows:G.sapuRead(fake)};}catch(e){r.sap={error:e.message};}
    out.push(r);
  });
  return JSON.stringify(out);
}
var B64="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=";
function atob_(s){s=s.replace(/[^A-Za-z0-9+/=]/g,"");var o=[],i=0;while(i<s.length){var e1=B64.indexOf(s[i++]),e2=B64.indexOf(s[i++]),e3=B64.indexOf(s[i++]),e4=B64.indexOf(s[i++]);o.push(String.fromCharCode((e1<<2)|(e2>>4)));if(e3!=64)o.push(String.fromCharCode(((e2&15)<<4)|(e3>>2)));if(e4!=64)o.push(String.fromCharCode(((e3&3)<<6)|e4));}return o.join('');}
