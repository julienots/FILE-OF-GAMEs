#!/bin/bash
# Fabrique la distribution : quatre personnages a la fois. $1 = sortie, le reste = noms
export BLENDER_USER_RESOURCES=${BLENDER_USER_RESOURCES:-/opt/gd/bres}
O=$1; shift; printf '%s\n' "$@" | xargs -P 4 -I{} sh -c "python3 make_cast.py $O {} > $O/log_{}.txt 2>&1"
