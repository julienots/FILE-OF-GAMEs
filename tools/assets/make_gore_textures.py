"""Chair crue répétable (texture originale, calculée). Les taches de sang sont dans kit/blood.gdshader.
Usage : python make_gore_textures.py JEU/kit/human"""
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates, zoom
from PIL import Image
out = sys.argv[1]; rng = np.random.default_rng(7)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(n, f, o=5, wrap=False):
    r = np.zeros((n, n)); a = 1.
    for _ in range(o):
        g = rng.random((f, f)); m = "grid-wrap" if wrap else "reflect"; y, x = np.mgrid[0:n, 0:n] * f / n; r += a * map_coordinates(g, [y, x], order=3, mode=m); a *= .5; f *= 2
        if f > n // 2: break
    return (r - r.min()) / (r.max() - r.min())
im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
# Chair crue : fibres, gras, membranes ; répétable.
n = 512; y, x = np.mgrid[0:n, 0:n] / n; w = noise(n, 4, 5, True); f = noise(n, 8, 6, True); fib = .5 + .5 * np.sin(2 * np.pi * (x * 14 + 1.6 * w + .6 * f)); fat = sm(.60, .80, noise(n, 5, 5, True)); c = np.array([.30, .030, .028]) * (.55 + .7 * fib[..., None] * .6 + .4 * f[..., None]); c = c * (1 - fat[..., None]) + np.array([.60, .38, .27]) * (.75 + .3 * f[..., None]) * fat[..., None]
g = gf(fib * .5 + f * .7 + fat * .5, 1.5, mode="wrap"); gx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * 9; gy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * 9; Q = np.stack([-gx, gy, np.ones_like(g)], -1); Q /= np.linalg.norm(Q, axis=-1, keepdims=True); im(c ** (1 / 1.6)).save(out + "/flesh_a.jpg", quality=88); im(Q * .5 + .5).save(out + "/flesh_n.jpg", quality=88)
for p, k in (("flesh_a.jpg", 2), ("flesh_n.jpg", 1)):
    q = f"{out}/{p}.import"
    if not os.path.exists(q): open(q, "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\n' % k)
