#!/bin/bash
# Images des écrans, deux lots à la fois. menus_img.sh sortie "lot1" "lot2"
cd "$(dirname "$0")/.."
s=$1; shift; k=0
for l in "$@"; do k=$((k+1)); timeout 58 tests/x.sh 55 vue_menus "$s" "$l" > "$s$k.txt" 2>&1 & done; wait
grep -hE "ERROR|res://" "$s"[0-9].txt | sort | uniq -c | head -12
