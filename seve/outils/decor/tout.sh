#!/bin/bash
# Reconstruit tout le décor : tout.sh [arènes...] (deux arènes à la fois), puis place et contrôle ressorts, terriers et départs solo
cd "$(dirname "$0")"; PY=/root/bl/bin/python
$PY plans.py > /dev/null; $PY arbres.py > /dev/null
if [ $# -eq 0 ]; then set -- clairiere automne marais givre chene verger ruines canyon cendres lagon; fi
printf '%s\n' "$@" | xargs -P 2 -I{} $PY construire.py {}
$PY objets.py "$@"; $PY verifie.py "$@"
$PY textures.py
