"""Planche de quatre volutes éclairées de trois côtés : r lumière de droite, g d'en haut, b de face, a opacité. cuit_fumee.py <sortie>"""
import sys
from cubes import *
O = sys.argv[1] + '/'; n = 128; a = (np.arange(n) + .5) / n * 2 - 1; z, y, x = np.meshgrid(a, -a, a, indexing='ij'); p = np.stack([x, y, z], -1).astype(np.float32); sortie = np.zeros((512, 512, 4))
for k in range(4):
    b = Bruit(60 + k); q = np.stack([s for s in p]); f = np.stack([b.fbm(s * 1.7 + k * 9, 6, .55) for s in q]); r = np.sqrt((p ** 2).sum(-1)); d = np.clip((.62 + 1.05 * f - r) * 5.0, 0, 1) * np.clip((1 - r) * 5, 0, 1); d = d * .16
    T = lambda ax, inv: np.exp(-(np.flip(np.cumsum(np.flip(d, ax), ax), ax) if inv else np.cumsum(d, ax)) * .55)
    # z augmente vers la caméra ; on intègre d'avant en arrière
    dd = d[::-1]; tr = np.exp(-(np.cumsum(dd, 0) - dd)); al = 1 - np.exp(-d.sum(0)); L = []
    for t in (T(2, True), T(1, False), T(0, True)): L.append((tr * (1 - np.exp(-dd)) * t[::-1]).sum(0) / np.maximum(al, 1e-4))
    im = np.stack(L + [al], -1); im = np.asarray(im); from scipy.ndimage import zoom
    im = np.clip(zoom(im, (2, 2, 1), order=1), 0, 1); sortie[k // 2 * 256:k // 2 * 256 + 256, k % 2 * 256:k % 2 * 256 + 256] = im
Image.fromarray((sortie * 255).astype(np.uint8), 'RGBA').save(O + 'fumee.png'); print(sortie.min((0, 1)), sortie.max((0, 1)))
