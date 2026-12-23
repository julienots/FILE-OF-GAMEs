"""Peint le crâne de la couleur des racines, sous les mèches : la peau claire ne transparaît plus. usage : cuir_chevelu.py maillage.json albedo.webp hexa
maillage.json : sommets, uv et indices des surfaces 0 (corps) et 1 (mèches) de models/human/iskar.glb"""
import json, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial import cKDTree
d = json.load(open(sys.argv[1])); A = lambda k, n: np.array(d[k]).reshape(-1, n); v, u, t = A("v0", 3), A("u0", 2), A("i0", 3).astype(int); hv, hu = A("v1", 3), A("u1", 2)
meche = (hu[:, 1] < .66) & (hu[:, 0] < .30); print("racines", meche.sum()); D, _ = cKDTree(hv[meche]).query(v)
im = Image.open(sys.argv[2]).convert("RGB"); R = im.size[0]; a = np.asarray(im, np.float32) / 255; top = hv[:, 1].max(); ci = v[t].mean(1); cu = np.clip((u[t].mean(1) * R).astype(int), 0, R - 1); c = a[cu[:, 1], cu[:, 0]]; peau = (c[:, 0] > c[:, 2] * 1.25) & (c[:, 0] > .3)
ok = (ci[:, 1] > top - .30) & peau; m = Image.new("L", (R, R)); dr = ImageDraw.Draw(m); w = np.clip((.040 - D) / .022, 0, 1); n = 0
te = v[(v[:, 1] > top - .22) & (v[:, 1] < top - .06)]; av, ar = te[:, 2].min(), te[:, 2].max(); prof = (v[:, 2] - av) / (ar - av); haut = (top - v[:, 1]); print("tête : profondeur", round(ar - av, 3))
w *= np.clip(np.maximum((prof - .48) / .10, (.050 - haut) / .012), 0, 1) # ni front ni joues : derrière les oreilles, ou tout en haut
for i in np.nonzero(ok)[0]:
    k = w[t[i]].mean()
    if k > .02: dr.polygon([tuple(p) for p in (u[t[i]] * R)], int(255 * k)); n += 1
print("triangles peints", n); m = np.asarray(m.filter(ImageFilter.GaussianBlur(9)), np.float32)[..., None] / 255; rg = np.random.default_rng(3).random((R, R, 1)) * .5 + .75; h = sys.argv[3]; col = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255 * 1.15
b = a * (1 - .93 * m) + col * rg * .93 * m; Image.fromarray((b.clip(0, 1) * 255).astype(np.uint8)).save(sys.argv[2], quality=93)
