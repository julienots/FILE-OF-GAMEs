"""Texture de détail de la chair, sans raccord : R papilles, G écailles, B bruit."""
import numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter
N = 256; r = np.random.default_rng(3); y, x = np.mgrid[0:N, 0:N]
def cellules(n, graine, ex=1):
    p = np.random.default_rng(graine).random((n, 2)) * N; d = np.full((2, N, N), 1e9)
    for a, b in p:
        dx = np.abs(x - a); dx = np.minimum(dx, N - dx); dy = np.abs(y - b) * ex; dy = np.minimum(dy, N * ex - dy); q = np.hypot(dx, dy); d[1] = np.where(q < d[0], d[0], np.minimum(d[1], q)); d[0] = np.minimum(d[0], q)
    return d
n = lambda a: (a - a.min()) / np.ptp(a)
d = cellules(420, 1); R = 1 - n(np.clip(d[0], 0, 9)) ; R = gaussian_filter(R, .8, mode="wrap")
# Écailles : rangs décalés comme sur un tarse.
h = 16; v = (y / h); k = np.floor(v).astype(int); u = (x / 32 + .5 * (k % 2)); du = np.abs(u - np.floor(u) - .5) * 2; dv = np.abs(v - k - .5) * 2; G = np.clip((1 - np.maximum(du ** 6, dv ** 5)) * 1.3, 0, 1) * (.8 + .2 * r.random((40, 40))[k % 40, np.floor(u).astype(int) % 8])
B = n(sum(gaussian_filter(r.random((N, N)), s, mode="wrap") * s for s in (1.2, 3, 8, 18)))
Image.fromarray((np.clip(np.stack([R, G, B], -1), 0, 1) * 255).astype("uint8")).save(sys.argv[1])
