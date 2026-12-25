#!/bin/bash
# Deux jeux complets au doigt, l'un ouvre un salon, l'autre le rejoint. Courtier MQTT local sur 18830.
cd "$(dirname "$0")/.."; D=$(mktemp -d)
for r in h i; do XDG_DATA_HOME=$D/$r timeout ${MAX:-115} godot --headless --path . res://tests/ligne.tscn -- $r $D > $D/$r.log 2>&1 & sleep 0.5; done; wait
grep -hE "LIGNE|RATE|SCRIPT ERROR" -A2 $D/?.log | grep -vE "^ok|^--"; rm -r $D
