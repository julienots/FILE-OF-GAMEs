#!/bin/bash
# equilibre.sh parties_par_lot lots adresse [arene] [mode1,mode2,...] : victoires par héros, par arène et par camp, deux lots à la fois.
cd "$(dirname "$0")"; N=$1; L=$2; A=$3; AR=${4:--}; M=${5:-floraison}
T=$(mktemp -d); export N A AR T; R=$RANDOM
for m in ${M//,/ }; do for i in $(seq $L); do echo "$m $((i+R%900))"; done; done | xargs -P${PROCS:-2} -L1 sh -c './g.sh 280 sim $0 $N $A $AR $1 > $T/$0_$1'
for m in ${M//,/ } "*"; do [ "$m" = "*" ] && [ "${M/,/}" = "$M" ] && continue; echo "== ${m/\*/tous}"; cat $T/${m}_* | awk -v tous="$m" '/^SIM/{for(i=2;i<=NF;i++){split($i,q,"=");s[q[1]]+=q[2]};c++} /^H /{v[$2]+=$3;j[$2]+=$4} /^A /{n[$2]+=$3;g[$2]+=$4;d[$2]+=$5} /ERROR/{e[$0]++} /prolongation/{match($0,/"prolongation": [0-9]+/);p+=substr($0,RSTART+16,RLENGTH-16)}
END{for(x in e)print e[x],x; printf "parties %d  gauche %.1f%%  prolongations %d  duree %.0f  ko %.1f\n",s["n"],100*s["gauche"]/s["n"],p,s["duree"]/c,s["ko"]/c; for(h in v)if(j[h])printf "%s %.0f%%(%d)  ",h,100*v[h]/j[h],j[h]; print ""; for(a in n)printf "%s gauche %.0f%% %ds (%d)  ",a,100*g[a]/n[a],d[a]/n[a],n[a]; print ""}'; done
rm -r $T
