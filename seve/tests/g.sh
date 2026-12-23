#!/bin/bash
# Lance une scène de test sans écran, coupée après T secondes. g.sh T scene args...
cd "$(dirname "$0")/.."; T=$1; S=$2; shift 2
timeout $T godot --headless res://tests/$S.tscn -- "$@" 2>&1 | grep -v -iE "alsa|audio driver|^ *at: (init_|initialize)|^$|Godot Engine"
