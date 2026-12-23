#!/bin/bash
# equilibre.sh parties_par_lot lots adresse [arene] : cumule les victoires par héros et par arène.
cd "$(dirname "$0")"; N=$1; L=$2; A=$3; AR=${4:--}
T=$(mktemp -d); for i in $(seq $L); do ./g.sh 280 sim floraison $N $A $AR $((i+RANDOM%900)) > $T/$i & done; wait
cat $T/* | awk '/^SIM/{for(i=2;i<=NF;i++){split($i,q,"=");s[q[1]]+=q[2]};c++} /^H /{v[$2]+=$3;j[$2]+=$4} /^A /{n[$2]+=$3;g[$2]+=$4;d[$2]+=$5*$3} /ERROR/{e[$0]++}
END{for(x in e)print e[x],x; printf "parties %d  gauche %.1f%%  fleurs %.0f%%  derniere %.0f%%  duree %.0f  ko %.1f  depots %.1f  vols %.1f\n",s["n"],100*s["gauche"]/s["n"],100*s["fleurs"]/s["n"],100*s["derniere"]/s["n"],s["duree"]/c,s["ko"]/c,s["depots"]/c,s["vols"]/c; for(h in v)printf "%-8s %.1f%% (%d)\n",h,100*v[h]/j[h],j[h]; for(a in n)printf "%-10s gauche %.0f%% duree %.0f (%d)\n",a,100*g[a]/n[a],d[a]/n[a],n[a]}'
rm -r $T
