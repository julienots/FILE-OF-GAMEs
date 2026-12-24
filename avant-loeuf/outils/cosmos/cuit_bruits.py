"""Cubes de bruit partagés par tous les astres : bruits.webp (r nuage, g crêtes, b grains), craquelures.webp (r grosses fentes, g fines, b matière).
Et bruit_plan.webp, une tuile 2D (r nuage, g crêtes, b cellules). cuit_bruits.py <sortie>"""
import sys
from scipy.spatial import cKDTree
from cubes import *
O = sys.argv[1] + '/'
def norme(x): return x / np.linalg.norm(x, axis=-1, keepdims=True)
def etale(x, a=1, b=99): p, q = np.percentile(x[:, ::7, ::7], [a, b]); return np.clip((x - p) / (q - p), 0, 1)
def cellules(d, n, g):
    r = np.random.default_rng(g); s = norme(r.normal(size=(n, 3)))
    for _ in range(3): x = norme(r.normal(size=(n * 60, 3))); k = cKDTree(s).query(x)[1]; s = norme(np.stack([np.bincount(k, x[:, j], n) for j in range(3)], -1) + s * 1e-3)
    di, k = cKDTree(s).query(d.reshape(-1, 3), k=2, workers=2); a, b = s[k[:, 0]], s[k[:, 1]]
    return ((di[:, 1] ** 2 - di[:, 0] ** 2) / (2 * np.linalg.norm(a - b, axis=1))).reshape(d.shape[:-1]), di[:, 0].reshape(d.shape[:-1])
b = Bruit(41)
d = directions(512); r = etale(b.fbm(d * 2.2, 7, .55)); g = etale(b.fbm(d * 3.1 + .25 * np.stack([b.fbm(d * 3 + i * 9.1, 3) for i in range(3)], -1), 6, .52, True), 2, 99.7); _, c = cellules(norme(d + .02 * np.stack([b.fbm(d * 14 + i * 5.3, 3) for i in range(3)], -1)), 5200, 2)
ecrit(np.stack([r, g, 1 - etale(c)], -1), O + 'bruits.webp', 95)
d = directions(1024); w = np.stack([b.fbm(d * 5 + i * 7.7, 7, .60) for i in range(3)], -1); x = norme(d + .10 * w); e1, _ = cellules(x, 330, 5); x = norme(d + .055 * np.stack([b.fbm(d * 11 + i * 3.9, 6, .62) for i in range(3)], -1)); e2, _ = cellules(x, 2600, 6)
ecrit(np.stack([np.clip(1 - e1 / .045, 0, 1), np.clip(1 - e2 / .018, 0, 1), etale(b.fbm(d * 9, 7, .62))], -1), O + 'craquelures.webp', 95)
# Tuile plane : bruit sur un tore 4D serait plus propre ; ici période imposée au treillis
class Tuile(Bruit):
    def __call__(s, q): return super().__call__(q)
def per(b, u, v, z, f, n, crete=False):
    t = 0; k = 0; a = 1
    for o in range(n):
        F = f * 2 ** o; i = np.stack([u * F, v * F, np.full_like(u, z + o * 3.3)], -1); fl = np.floor(i).astype(int); fr = i - fl; w = fr ** 3 * (fr * (fr * 6 - 15) + 10); s = 0
        for p in (0, 1):
            for q in (0, 1):
                h = b.p[b.p[(fl[..., 0] + p) % F] + ((fl[..., 1] + q) % F) + 256 * 0 + o * 0]; s = s + ((b.g[h][..., 0] * (fr[..., 0] - p) + b.g[h][..., 1] * (fr[..., 1] - q)) * (w[..., 0] if p else 1 - w[..., 0]) * (w[..., 1] if q else 1 - w[..., 1]))
        t = t + a * (1 - 2 * np.abs(s) * 1.4 if crete else s); k += a; a *= .55
    return t / k
n = 512; u, v = np.meshgrid((np.arange(n) + .5) / n, (np.arange(n) + .5) / n); b2 = Bruit(77); r = per(b, u, v, 0, 4, 7); u2 = u + .03 * per(b2, u, v, 0, 4, 4); v2 = v + .03 * per(Bruit(5), u, v, 0, 4, 4); g = per(b2, u2, v2, 0, 5, 6, True)
s = np.random.default_rng(3).random((400, 2)); s3 = np.concatenate([s + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); c = cKDTree(s3).query(np.stack([u2 % 1, v2 % 1], -1).reshape(-1, 2))[0].reshape(n, n)
E = lambda x: np.clip((x - np.percentile(x, 1)) / (np.percentile(x, 99.5) - np.percentile(x, 1)), 0, 1); Image.fromarray((np.stack([E(r), E(g), 1 - E(c)], -1) * 255).astype(np.uint8)).save(O + 'bruit_plan.webp', quality=96)
