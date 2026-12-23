"""Relief de l'île : data/relief.bin (513x513 float, pas de 4 m), tex/biomes.png (R neige, G sable, B ville, A distance aux routes)."""
import numpy as np, os
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); n = 513; S = 4.; H = 1024.
g = (np.arange(n) * S) - H; X, Z = np.meshgrid(g, g); rng = np.random.default_rng(11)
def vn(X, Z, s):
    a = np.random.default_rng(s).random((256, 256)); xi, zi = np.floor(X).astype(int), np.floor(Z).astype(int); fx, fz = X - xi, Z - zi; u, v = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fz * fz * fz * (fz * (fz * 6 - 15) + 10); A = lambda i, j: a[(zi + j) & 255, (xi + i) & 255]
    return (A(0, 0) * (1 - u) + A(1, 0) * u) * (1 - v) + (A(0, 1) * (1 - u) + A(1, 1) * u) * v
def fbm(X, Z, f, o=5, s=0, ridge=False):
    r, a, t = 0, .5, 0
    for i in range(o): q = vn(X * f + 17 * i, Z * f - 9 * i, s + i); r = r + a * ((1 - np.abs(2 * q - 1)) ** 2 if ridge else q); t += a; a *= .5; f *= 2.03
    return r / t
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
wx, wz = X + 60 * (fbm(X, Z, .004, 3, 40) - .5), Z + 60 * (fbm(X, Z, .004, 3, 50) - .5)
r = np.hypot(wx * .98, wz) + 90 * (fbm(X, Z, .005, 4, 60) - .5); land = ss(985, 850, r)
h = 5 + 34 * fbm(X, Z, .0035, 5, 1) * ss(250, 500, np.hypot(X, Z)) + 6 * fbm(X, Z, .02, 3, 5)
mt = np.exp(-(((wx + 560) / 330) ** 2 + ((wz + 640) / 300) ** 2)); h += mt * (40 + 210 * fbm(X, Z, .0042, 6, 20, True)); mt2 = np.exp(-(((wx - 420) / 260) ** 2 + ((wz + 640) / 200) ** 2)); h += mt2 * 120 * fbm(X, Z, .005, 5, 25, True)
de = ss(.35, .75, np.exp(-(((wx + 660) / 300) ** 2 + ((wz - 400) / 300) ** 2))); dune = 12 * (1 - np.abs(np.sin(wx * .021 + 2.2 * fbm(X, Z, .008, 3, 33) + wz * .008))) ** 1.5 + 9 * fbm(X, Z, .006, 3, 34); h = h * (1 - de) + (9 + dune) * de
# Terrasses des régions : (x, z, hauteur, rayon plat, rayon raccord)
P = dict(ville=(0, 0, 8, 375, 500), port=(690, 90, 4, 130, 230), usine=(-60, 660, 10, 135, 230), desert=(-660, 380, 14, 90, 170), puits=(-520, -560, 62, 95, 190), morne=(-250, -760, 48, 60, 130))
for x, z, y, a, b in P.values(): k = ss(b, a, np.hypot(X - x, Z - z)); h = h * (1 - k) + y * k
h = h * land - 26 * (1 - land)
q = ss(760, 772, X) * ss(260, 200, np.abs(Z - 90)); h = np.where(ss(1, 0, np.abs(Z - 90) / 230) > 0, h * (1 - q) - 24 * q, h)
def seg(pts):
    d = np.full(X.shape, 1e9); T = np.zeros(X.shape); L = 0
    for (a, b), (c, e) in zip(pts, pts[1:]):
        l = np.hypot(c - a, e - b); t = np.clip(((X - a) * (c - a) + (Z - b) * (e - b)) / l ** 2, 0, 1); q = np.hypot(X - a - t * (c - a), Z - b - t * (e - b)); m = q < d; d = np.where(m, q, d); T = np.where(m, L + t * l, T); L += l
    return d, T, L
ROADS = [[(320, 40), (420, 60), (520, 100), (600, 90), (700, 90)], [(0, 320), (30, 430), (-20, 540), (-60, 600), (-60, 700)], [(-320, 80), (-430, 160), (-500, 270), (-600, 350), (-660, 380)], [(-80, -320), (-140, -430), (-260, -500), (-380, -520), (-520, -560)], [(-260, -500), (-300, -620), (-250, -760)], [(-60, 600), (-240, 610), (-420, 520), (-560, 420), (-660, 380)], [(320, -40), (460, -160), (520, -320), (420, -470), (240, -460), (80, -320)], [(600, 90), (560, 300), (400, 480), (180, 600), (-60, 640)]]
def smooth_pts(p, k=3):
    p = np.array(p, float)
    for _ in range(k): q = [p[0]]; [q.extend([.75 * a + .25 * b, .25 * a + .75 * b]) for a, b in zip(p, p[1:])]; q.append(p[-1]); p = np.array(q)
    return [tuple(x) for x in p]
D = np.full(X.shape, 1e9)
for rd in ROADS:
    pt = smooth_pts(rd); d, T, L = seg(pt); s = np.linspace(0, L, 80); cum = np.concatenate([[0], np.cumsum([np.hypot(c - a, e - b) for (a, b), (c, e) in zip(pt, pt[1:])])]); px, pz = np.interp(s, cum, [p[0] for p in pt]), np.interp(s, cum, [p[1] for p in pt]); hy = h[np.clip(((pz + H) / S).round().astype(int), 0, n - 1), np.clip(((px + H) / S).round().astype(int), 0, n - 1)]
    for _ in range(12): hy[1:-1] = (hy[:-2] + hy[1:-1] * 2 + hy[2:]) / 4
    hy = np.maximum(hy, 2.5); y = np.interp(T, s, hy); k = ss(26, 8, d); h = h * (1 - k) + y * k; D = np.minimum(D, d)
snow = np.clip(ss(48, 80, h + 24 * (fbm(X, Z, .02, 3, 70) - .5)) + ss(150, 90, np.hypot(X + 520, Z + 560)) + ss(130, 80, np.hypot(X + 250, Z + 760)), 0, 1); sand = np.clip(de + ss(3.2, 1.4, h), 0, 1); urb = np.zeros(X.shape)
for k in ("ville", "port", "usine"): x, z, y, a, b = P[k]; urb = np.maximum(urb, ss(a + 6, a - 10, np.hypot(X - x, Z - z)) if k != "ville" else ss(372, 356, np.hypot(X, Z)))
h.astype("<f4").tofile(R + "/data/relief.bin"); Image.fromarray(np.stack([(c * 255).round().astype(np.uint8) for c in (snow, sand, urb, np.clip(D / 32, 0, 1))], -1), "RGBA").save(R + "/tex/biomes.png")
import json; json.dump({"routes": [[[round(a, 1), round(b, 1)] for a, b in smooth_pts(r)] for r in ROADS]}, open(R + "/data/routes.json", "w"))
sh = np.clip(.6 + .05 * (np.roll(h, 1, 1) - h) + .05 * (np.roll(h, 1, 0) - h), 0, 1)[..., None]; c = np.array([[.35, .45, .25]]) * np.ones(h.shape + (3,)); 
for m, k in ((snow, (.9, .93, .97)), (sand, (.8, .68, .45)), (urb, (.42, .42, .45)), (ss(6, 4, D), (.2, .2, .22))): c = c * (1 - m[..., None]) + np.array(k) * m[..., None]
c = c * (.5 + .5 * sh); c[h < 0] = (.06, .13, .2); Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(R + "/tex/carte.png"); print(h.min(), h.max())
