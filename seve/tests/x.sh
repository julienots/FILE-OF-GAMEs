#!/bin/bash
# Pareil avec image (Xvfb). LxH par la variable TAILLE.
cd "$(dirname "$0")/.."; T=$1; S=$2; shift 2
timeout $T xvfb-run -a -s "-screen 0 2400x1200x24" godot --audio-driver Dummy --path . --resolution ${TAILLE:-1600x720} res://tests/$S.tscn -- "$@" 2>&1 | grep -v -iE "alsa|audio driver|^ *at: (init_|initialize)|^$|Godot Engine|OpenGL API"
