#!/bin/bash
# run.sh espece : fabrique kit/beasts/<espece>.glb et ses textures (PYLIB : dossier des dépendances, PY : python)
cd "$(dirname "$0")"; PY=${PY:-python3}; mkdir -p ../../../kit/beasts
PYTHONPATH=$PYLIB nice -n 10 $PY $1.py ../../../kit/beasts "${@:2}"
