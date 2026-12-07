import json,sys
web=json.load(open(sys.argv[1])); srv=json.load(open(sys.argv[2])); bad=0
def same(a,b):
    if isinstance(a,(int,float)) and isinstance(b,(int,float)) and not isinstance(a,bool) and not isinstance(b,bool): return a==b
    if isinstance(a,list) and isinstance(b,list): return len(a)==len(b) and all(same(x,y) for x,y in zip(a,b))
    if isinstance(a,dict) and isinstance(b,dict): return a.keys()==b.keys() and all(same(a[k],b[k]) for k in a)
    return a==b and type(a)==type(b)
for w,s in zip(web,srv):
    for part in ('sheet','sap'):
        a,b=w[part],s[part]
        # an unreadable file: the reasons differ in words, both must be unreadable
        if 'error' in a and 'error' in b and a['error'].startswith('unreadable') and b['error'].startswith('unreadable'): continue
        if not same(a,b):
            bad+=1; print('DIFF',w['file'],part); print('  web',json.dumps(a,ensure_ascii=False)[:600]); print('  srv',json.dumps(b,ensure_ascii=False)[:600])
print('files',len(web),'differences',bad)
sys.exit(1 if bad else 0)
