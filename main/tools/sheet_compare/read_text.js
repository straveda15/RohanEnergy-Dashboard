// Every sheet of each file as the officer import reads it (raw:false, defval:''), with the web's SheetJS:
//   osascript -l JavaScript read_text.js <siteDir> <files.json>
ObjC.import('Foundation');
function read(p){return $.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null).js;}
var G=this;G.window=G;var console={log:function(){}};G.console=console;
function run(argv){(0,eval)(read(argv[0]+'/xlsx.mini.min.js'));var X=G.XLSX;
  return JSON.stringify(JSON.parse(read(argv[1])).map(function(f){var d=$.NSData.dataWithContentsOfFile(f);if(!d||!d.length)return {file:f,error:'missing'};
    try{var wb=X.read(d.base64EncodedStringWithOptions(0).js,{type:'base64'});}catch(e){return {file:f,error:'unreadable'};}
    var s={};wb.SheetNames.forEach(function(n){s[n]=wb.Sheets[n]?X.utils.sheet_to_json(wb.Sheets[n],{header:1,raw:false,defval:''}):null;});
    return {file:f,names:wb.SheetNames,sheets:s};}));}
