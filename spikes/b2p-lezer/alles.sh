#!/usr/bin/env bash
# Draait alle scenario's van de proef achter elkaar en drukt een regel per scenario af.
cd "$(dirname "$0")"; export NODE_PATH=/opt/node22/lib/node_modules
while read -r naam opt; do
  node proef.cjs "$naam" "$opt" >/dev/null 2>&1
  python3 - "$naam" <<'P'
import json,sys
u=json.load(open(f'uit/{sys.argv[1]}.json'))
f=(u.get('frames') or [{}])[0]; h=u.get('inH2') or {}; n=u.get('naHerladen') or {}
l=u.get('logVreemd') or u['log']
sub=[r['status'] for r in l if r['pad'].endswith(('boek.css','vlak.png'))]
ok = n.get('nu') and all(abs(n['nu']['locations'][k]-n['gestuurd']['locations'][k])<1e-9 for k in ('progression','totalProgression')) and n['nu']['href']==n['gestuurd']['href']
print(f"{u['naam']:20} status={u['status'][:40]!r} css={f.get('css')} img={f.get('img')} h2na={h.get('naStappen')} herstel={'gelijk' if ok else n.get('nu') and 'anders'} boekscript={json.dumps(u.get('boekscript'))} sub={sorted(set(sub))} range={sum(1 for r in l if r['range'])} options={sum(1 for r in l if r['m']=='OPTIONS')} cspmeldingen={len(set(c[:60] for c in u['console'] if 'Content Security' in c))}")
P
done <<'S'
a-pleya-csp {}
c-werkend {"build":"build-c"}
d-js-lever {"build":"build-c","js":"lever"}
e-auth-alles {"build":"build-c","auth":"alles"}
g-geen-posities {"build":"build-c","pos":"geen"}
h-zonder-beleid {"build":"build-c","beleid":"0"}
m1-geen-script-blob {"build":"build-m1"}
m2-geen-style-elem {"build":"build-m2"}
m3-base-uri-none {"build":"build-m3"}
m4-geen-style-attr {"build":"build-m4"}
f-vreemd-cors {"build":"build-v","vreemd":true}
f2-vreemd-geen-cors {"build":"build-v","vreemd":true,"cors":false}
f3-vreemd-auth {"build":"build-v","vreemd":true,"auth":"alles"}
S
