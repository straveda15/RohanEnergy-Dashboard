// Writes workbooks with the web's own SheetJS (site/xlsx.mini.min.js): osascript -l JavaScript web_write.js <siteDir> <specs.json>
// specs = [{path, aoa, sst: bool}] -> .xlsx files written as the web writes them
ObjC.import('Foundation');
function read(p){return $.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null).js;}
var G=this;G.window=G;var console={log:function(){},warn:function(){},error:function(){}};G.console=console;
function run(argv){
  (0,eval)(read(argv[0]+'/xlsx.mini.min.js'));var X=G.XLSX,n=0;
  JSON.parse(read(argv[1])).forEach(function(s){
    var wb=X.utils.book_new();X.utils.book_append_sheet(wb,X.utils.aoa_to_sheet(s.aoa),'Sheet1');
    var b64=X.write(wb,{bookType:'xlsx',type:'base64',bookSST:!!s.sst,compression:true});
    $.NSData.alloc.initWithBase64EncodedStringOptions(b64,0).writeToFileAtomically(s.path,true);n++;
  });
  return n+' written';
}
