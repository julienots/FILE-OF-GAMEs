#!/bin/bash
# Reconstruit tout le décor : tout.sh [arènes...]
cd "$(dirname "$0")"; PY=/root/bl/bin/python
$PY plans.py > /dev/null; $PY arbres.py > /dev/null
if [ $# -eq 0 ]; then set -- clairiere automne marais givre chene; fi
for a in "$@"; do $PY construire.py $a & done; wait
$PY textures.py
