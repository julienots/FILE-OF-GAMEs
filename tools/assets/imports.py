"""Écrit les réglages d'import des textures de kit/props et kit/flora (VRAM compressé, mipmaps), avant `godot --import`."""
import glob, os, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
for f in glob.glob(R + "/kit/props/*.jpg") + glob.glob(R + "/kit/flora/*.jpg") + glob.glob(R + "/kit/flora/*.png"):
    normal = 1 if "_nor" in f else 2
    rel = os.path.relpath(f, R)
    open(f + ".import", "w").write(f"""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{rel}"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map={normal}
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=1
process/fix_alpha_border=false
detect_3d/compress_to=0
""")
