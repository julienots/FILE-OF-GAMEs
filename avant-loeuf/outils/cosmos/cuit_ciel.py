"""Voie lactée (NASA/SVS, cartes profondes du ciel 2020) et étoiles du Bright Star Catalogue (Yale, domaine public), dans le même repère.
cuit_ciel.py <sources> <sortie> : voie.webp (racine carrée de la lumière) et etoiles.png (une étoile par texel : direction 16 bits, éclat, teinte)."""
import sys, gzip, bpy
from cubes import *
S, O = sys.argv[1] + '/', sys.argv[2] + '/'
i = bpy.data.images.load(S + 'voie.exr'); W, H = i.size; a = np.empty(W * H * 4, np.float32); i.pixels.foreach_get(a); a = a.reshape(H, W, 4)[::-1, :, :3]; print(a.max(), np.percentile(a, [50, 90, 99, 99.9]))
# Repère du jeu : le centre galactique (17 h 46, -29°) devant à gauche (-Z), la Voie lactée en écharpe
def v(ra, de): r, d = np.radians(ra), np.radians(de); return np.array([np.cos(d) * np.sin(r), np.sin(d), np.cos(d) * np.cos(r)])
c, p = v(266.4, -28.9), v(192.86, 27.13); x = np.cross(p, c); A = np.stack([c, p, x], 1)          # base galactique
n = lambda q: q / np.linalg.norm(q); c2 = n(np.array([-.42, -.10, -.90])); p2 = np.array([.50, .82, -.30]); p2 = n(p2 - c2 * (p2 @ c2)); B = np.stack([c2, p2, np.cross(p2, c2)], 1); M = B @ A.T; print(np.linalg.det(M))
d = directions(2048) @ M; e = np.stack([carte(gaussian_filter(a, (1.2, 1.2, 0))[:, ::-1], f) for f in d]); e = np.maximum(reduit(e), 0); k = np.percentile(e.max(-1), 99.7); e = np.clip(e / k, 0, 1) ** .5; print(e.mean(), k); ecrit(e, O + 'voie.webp', 95)
L = []
for l in gzip.open(S + 'bsc5.dat.gz', 'rt', errors='ignore'):
    try: ra = (int(l[75:77]) + int(l[77:79]) / 60 + float(l[79:83]) / 3600) * 15; de = (int(l[84:86]) + int(l[86:88]) / 60 + int(l[88:90]) / 3600) * (-1 if l[83] == '-' else 1); m = float(l[102:107]); bv = float(l[109:114].strip() or .5)
    except ValueError: continue
    L.append((*(M @ v(ra, de)), m, bv))
L = np.array(sorted(L, key=lambda t: t[3])); print(len(L), L[:3])
# Étoiles faibles en plus, serrées le long de la Voie lactée
g = np.random.default_rng(2); q = g.normal(size=(60000, 3)); q /= np.linalg.norm(q, axis=1, keepdims=True); la = np.abs(q @ (M @ p)); q = q[g.random(len(q)) < .16 + .84 * np.exp(-la / .16)][:5200]; X = np.concatenate([q, 6.3 + 1.5 * g.random(len(q))[:, None] ** .6, g.normal(.6, .5, len(q))[:, None]], 1); L = np.concatenate([L, X])[:14336]
o = np.zeros((112, 128, 4), np.float32); o.reshape(-1, 4)[:len(L)] = np.concatenate([L[:, :3], (L[:, 3] + np.clip(L[:, 4], -.4, 1.99) * .1 * 0)[:, None]], 1); T = np.zeros((112 * 128, 5), np.float32); T[:len(L)] = L; T[len(L):, 3] = 99; T.astype(np.float32).tofile('/tmp/claude-0/s/196969274832/scratchpad/agent_cosmos/etoiles.bin'); print(len(L))
