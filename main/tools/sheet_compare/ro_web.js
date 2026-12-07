// The WEB's RO Report calculations, without a browser: the filter / totals lines of drawRoReport and the whole rrDownload (with SheetJS), cut out of
// site/orders.js when this runs.   osascript -l JavaScript ro_web.js <siteDir> <cases.json>
// cases = [{id, D (orders.php ro_report answer), kind, org, zone, q, only, mode: 'view' | 'xlsx', out (xlsx path)}]
ObjC.import('Foundation');
function read(p){var s=$.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null);return s.js;}
var G=this;G.window=G;var console={log:function(){}};G.console=console;
function cut(src,name){var i=src.search(new RegExp('(async )?function '+name+'\\('));if(i<0)throw new Error(name+' not found');var j=src.indexOf('{',i),d=0,k=j;
  for(;k<src.length;k++){var c=src[k];
    if(c==='{')d++;else if(c==='}'){d--;if(!d)break;}
    else if(c==="'"||c==='"'||c==='`'){var q=c;k++;while(k<src.length&&src[k]!==q){if(src[k]==='\\')k++;k++;}}
    else if(c==='/'&&src[k+1]==='/'){while(k<src.length&&src[k]!=='\n')k++;}
    else if(c==='/'&&src[k+1]==='*'){k=src.indexOf('*/',k+2)+1;}
    else if(c==='/'&&/[(,=:\[!&|?{};+]\s*$/.test(src.slice(Math.max(j,k-20),k))){var cls=false;k++;while(k<src.length&&(src[k]!=='/'||cls)){if(src[k]==='\\')k++;else if(src[k]==='[')cls=true;else if(src[k]===']')cls=false;k++;}}   // a regular expression
  }
  return src.slice(i,k+1);}
function line(src,start){var i=src.indexOf(start);if(i<0)throw new Error(start+' not found');return src.slice(i,src.indexOf('\n',i));}
function run(argv){
  (0,eval)(read(argv[0]+'/xlsx.mini.min.js'));
  var js=read(argv[0]+'/orders.js');
  var lib=[line(js,'const ORG_LBL='),line(js,'const RR_ST='),cut(js,'roName'),cut(js,'rrMatch'),line(js,'const xDate='),line(js,'const xDT='),cut(js,'rrFilters')].join('\n').replace(/^const /gm,'var ');
  var dr=cut(js,'drawRoReport');
  var head=dr.slice(dr.indexOf('const f=rrFilters()'),dr.indexOf('const bar='));
  var tline=line(dr,'const T=g.officers.reduce');
  var rd=cut(js,'rrDownload').replace('async function rrDownload','G.rrDownload=function').replace(/await /g,'');
  (0,eval)('var OM={filters:{}};var toast=function(m){G._toast=m;};var ensureXlsx=function(){};\n'+lib+'\n'+rd+'\n'+
    'G.webView=function(){var D=OM.roRep;'+head+'\nreturn {zones:zones,all:all,noTeam:noTeam.map(function(g){return g.label;}),groups:groups.map(function(g){'+tline+'\nreturn {username:g.username,officers:g.officers.map(function(o){return o.username;}),T:T};})};};');
  var out=[];
  JSON.parse(read(argv[1])).forEach(function(c){
    G.OM=OM;OM.roRep=c.D;OM.kind=c.kind;OM.filters={roreport:{from:'',to:'',month:'',org:c.org||'',zone:c.zone||'',q:c.q||''}};
    var r={id:c.id};
    try{
      if(c.mode==='view')r.view=G.webView();
      else{G._toast=null;var saved=null;
        G.XLSX.writeFile=function(wb,name){saved=name;var b64=G.XLSX.write(wb,{bookType:'xlsx',type:'base64'});$.NSData.alloc.initWithBase64EncodedStringOptions(b64,0).writeToFileAtomically(c.out,true);};
        G.rrDownload(c.only||undefined);r.name=saved;r.toast=G._toast;}
    }catch(e){r.error=e.message;}
    out.push(r);
  });
  return JSON.stringify(out);
}
