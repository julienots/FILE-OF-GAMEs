#!/bin/bash
# Règle l'import des textures des êtres : compression VRAM + mipmaps, normales déclarées comme telles.
cd "$(dirname "$0")/../../../kit/beasts" || exit 1
for n in tisseuse pendu gorge mariee sans_visage grand_noye loques; do
  for k in diff nor orm; do
    f=${n}_$k.png.import
    [ -f "$f" ] || continue
    sed -i 's/^compress\/mode=.*/compress\/mode=2/; s/^mipmaps\/generate=.*/mipmaps\/generate=true/; s/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/' "$f"
    [ $k = nor ] && sed -i 's/^compress\/normal_map=.*/compress\/normal_map=1/' "$f"
  done
done
exit 0
