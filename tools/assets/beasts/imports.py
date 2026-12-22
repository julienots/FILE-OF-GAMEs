"""Écrit les réglages d'import (VRAM compressée, mipmaps) des textures de kit/beasts."""
import glob, os
for p in glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../kit/beasts/*.png')):
    q = p + '.import'
    if os.path.exists(q): continue
    n = p.endswith('_normal.png')
    open(q, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://kit/beasts/%s"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\n' % (os.path.basename(p), 1 if n else 2))
