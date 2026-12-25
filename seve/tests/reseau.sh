#!/bin/bash
# reseau.sh nom mode "options communes" "role1 opts" "role2 opts" ... : plusieurs jeux à la fois sur cette machine, puis compare leurs résultats.
# Il faut un courtier MQTT local sur le port 18830.
cd "$(dirname "$0")/.."; N=$1; M=$2; O=$3; shift 3; D=$(mktemp -d); C=$(tr -dc A-HJKMNP-Z </dev/urandom | head -c6); i=0
for r in "$@"; do read -ra Q <<< "$r"; set -- "${Q[@]}"; R=$1; shift; XDG_DATA_HOME=$D/$i timeout ${MAX:-110} godot --headless --path . res://tests/reseau.tscn -- $R $C $M $D/$i.json $O "$@" > $D/$i.log 2>&1 & i=$((i+1)); sleep 0.3; done; wait
python3 - $D $i "$N" <<'P'
import json,sys,os,re
d,n,nom=sys.argv[1],int(sys.argv[2]),sys.argv[3]; l=[]
for k in range(n):
    e=[x for x in open(f'{d}/{k}.log',errors='replace') if re.search('SCRIPT ERROR|Parse Error|at: .*\\.gd',x)]
    if e: print(nom,k,'ERREURS',''.join(sorted(set(e))[:6]))
    p=f'{d}/{k}.json'; l.append(json.load(open(p)) if os.path.exists(p) else None)
f=[x for x in l if x and x['score']!=[] and x['recolle']>=0]
ok=len(f)>1 and all((x['gagnant'],x['score'],x['stats'])==(f[0]['gagnant'],f[0]['score'],f[0]['stats']) for x in f)
print(nom,'IDENTIQUES' if ok else 'DIFFERENTS',len(f),'sur',n)
for x in l: print('  ',None if x is None else {k:v for k,v in x.items() if k!='stats'})
P
rm -r $D
