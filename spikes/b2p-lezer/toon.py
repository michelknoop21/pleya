import json,sys
u=json.load(open(f'uit/{sys.argv[1]}.json'))
for k in ['status','aantalPosities','start','frames','inH2','boekscript','gaTerug','naHerladen']:
    print(k, json.dumps(u.get(k))[:700])
seen=set()
for c in u['console']:
    c=c[:230]
    if c not in seen: seen.add(c); print('  C:',c)
for naam in ['log','logVreemd']:
    for r in u.get(naam,[]):
        if '/pleya/' in r['pad'] or r['m']=='OPTIONS': print(' ',naam,r['m'],r['pad'].replace('/pleya/v1/ebooks/files/f1/publication/','…/'),r['status'],'auth' if r['auth'] else '-','cookie' if r['cookie'] else '-',r['range'],r['origin'],r['dest'],r['site'])
