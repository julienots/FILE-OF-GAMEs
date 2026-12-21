"""Assemble les 32 matières scannées en deux planches 8 x 4 (tableaux de textures Godot).
Usage : python pack_surfaces.py DOSSIER_POLYHAVEN DOSSIER_SORTIE
couleur : sRGB, occlusion incluse. relief : R, G = normale (OpenGL), B = rugosité."""
import sys, os, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib.util
src, out = sys.argv[1], sys.argv[2]
code = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fetch_polyhaven.py")).read()
LAYERS = eval(code.split("LAYERS = ")[1].split("]")[0] + "]")
assert len(LAYERS) == 32
def planche(n):
    return np.zeros((4 * n, 8 * n, 3), np.uint8)
A, N = 1024, 512
alb, rel, means = planche(A), planche(N), []
def lin(x): return np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
for i, name in enumerate(LAYERS):
    d = f"{src}/tex/{name}/"
    c = np.asarray(Image.open(d + "diff.jpg").convert("RGB").resize((A, A), Image.LANCZOS), np.float32) / 255
    if os.path.exists(d + "ao.jpg"):
        ao = np.asarray(Image.open(d + "ao.jpg").convert("L").resize((A, A), Image.LANCZOS), np.float32)[..., None] / 255
        c = c * (.35 + .65 * ao)
    n = np.asarray(Image.open(d + "nor.jpg").convert("RGB").resize((N, N), Image.LANCZOS), np.uint8).copy()
    r = np.asarray(Image.open(d + "rough.jpg").convert("L").resize((N, N), Image.LANCZOS), np.uint8)
    n[..., 2] = r
    y, x = divmod(i, 8)
    alb[y * A:(y + 1) * A, x * A:(x + 1) * A] = (np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)
    rel[y * N:(y + 1) * N, x * N:(x + 1) * N] = n
    means.append([round(float(v), 4) for v in lin(c).reshape(-1, 3).mean(0)])
os.makedirs(out, exist_ok=True)
Image.fromarray(alb).save(out + "/couleur.jpg", quality=90, subsampling=0)
Image.fromarray(rel).save(out + "/relief.png")
for i, (n, m) in enumerate(zip(LAYERS, means)): print(i, n, m)
Image.fromarray(alb).resize((1600, 800), Image.LANCZOS).save(out + "/../../../planche.jpg") if False else None
