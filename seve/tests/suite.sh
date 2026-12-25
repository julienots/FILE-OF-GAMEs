#!/bin/bash
# suite.sh dossier : tous les contrôles sans image, quatre à la fois. Affiche les bilans et ce qui a raté.
cd "$(dirname "$0")"; export D=$1; mkdir -p $D
printf '%s\n' "relecture" "economie" "tactile" "parcours noix,brume" "parcours couronnes,nuit" "parcours floraison,cercle" "parcours escargot" "test_son" "brume 3 clairiere" "faux 300" | \
 xargs -P4 -I{} sh -c './g.sh 170 {} > "$D/$(echo {} | tr " ," "__")" 2>&1'
for f in $D/*; do echo "$(basename $f) : $(grep -hE "BILAN|FAUX|TACTILE|RELECTURE|test_son :" $f || tail -n1 $f | cut -c1-80)"; grep -hE "RAT|raté  |SCRIPT ERROR" $f | grep -v " 0 rat" | sort | uniq -c | head -5; done
