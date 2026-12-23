#!/bin/bash
# Compile chaque script et affiche les erreurs avec leur ligne.
cd "$(dirname "$0")/.."
for f in scripts/*.gd tests/*.gd; do timeout 60 godot --headless --check-only --script "$f" 2>&1 | grep -A1 -E "SCRIPT ERROR|Parse Error" | grep -vE "^--|depended|Identifier not found: (Sauve|Son)\b|Failed to compile" ; done | sort | uniq -c | head -${1:-60}
