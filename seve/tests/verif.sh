#!/bin/bash
# Compile chaque script (quatre à la fois) et affiche les erreurs avec leur ligne.
cd "$(dirname "$0")/.."
ls scripts/*.gd scripts/modes/*.gd tests/*.gd | xargs -P4 -I{} sh -c 'timeout 60 godot --headless --check-only --script "{}" 2>&1 | grep -A1 -E "SCRIPT ERROR|Parse Error"' | grep -vE "^--|depended|Identifier not found: (Sauve|Son|Bois)\b|Failed to compile|Could not (resolve|preload)" | sort | uniq -c | grep -v "at: GDScript::reload" | head -${1:-40}
