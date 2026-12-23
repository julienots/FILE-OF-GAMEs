"""Matières du monde : photos CC0 (Poly Haven / ambientCG) et matières calculées, rangées en bandes de couches 1024 px.
python3 tools/textures_monde.py <dossier asset aframe-enviropacks>  ->  tex/matieres.webp (couleur + rugosité), tex/reliefs.webp (normale xy + occlusion), tex/ciel_*.webp"""
import sys, numpy as np
from PIL import Image, ImageFilter
Image.MAX_IMAGE_PIXELS = None
A = sys.argv[1]; N = 1024; G = np.random.default_rng(5)
def bruit(b, n=N, ex=1.0, ey=1.0):
    "bruit fractal raccordable ; b = pente du spectre"
    f = np.fft.fftfreq(n) * n; r = np.hypot(f[None] * ex, f[:, None] * ey); r[0, 0] = 1
    z = np.fft.ifft2(np.fft.fft2(G.standard_normal((n, n))) * r ** (-b)).real; z -= z.mean(); return z / z.std()
def bande(lo, hi, n=N):
    f = np.fft.fftfreq(n) * n; r = np.hypot(f[None], f[:, None]); z = np.fft.ifft2(np.fft.fft2(G.standard_normal((n, n))) * ((r > lo) & (r < hi))).real; return z / z.std()
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def norm(h, k):
    dx = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; l = np.sqrt(dx * dx + dy * dy + 1); return np.stack([dx / l * .5 + .5, dy / l * .5 + .5], -1)
def flou(h, r): f = np.fft.fftfreq(N) * N; g = np.exp(-(f[None] ** 2 + f[:, None] ** 2) * r * r * 2 / N / N * 9.87 / 2); return np.fft.ifft2(np.fft.fft2(h) * g).real
def occl(h, k=1.0): return np.clip(1 - np.clip(flou(h, 7) - h, 0, 1) * k - np.clip(flou(h, 26) - h, 0, 1) * k * .6, .25, 1)
def lit(p): return np.asarray(Image.open(A + "/" + p).convert("RGB").resize((N, N), Image.LANCZOS), float) / 255
def photo(d, c, n, r, ao=None): x = lit(d + c); m = lit(d + n)[..., :2]; o = lit(d + ao)[..., 0] if ao else np.ones((N, N)); return x, lit(d + r)[..., 0], m, o
def coul(x, sat=1.0, k=1.0, teinte=(1, 1, 1)): g = x.mean(-1, keepdims=True); return np.clip((g + (x - g) * sat) * k * np.array(teinte), 0, 1)
L = []
x, r, m, o = photo("aerial_grass_rock_2k_jpg/aerial_grass_rock_", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg", "ao_2k.jpg"); v = sm(-.03, .05, x[..., 1] - x[..., 0])[..., None]; L.append((coul(x, .95, 1.45, (.95, 1.05, .80)) * (.55 + .45 * v) + x * .1, r, m, o))
x, r, m, o = photo("forrest_ground_03_2k_jpg/forrest_ground_03_", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg", "AO_2k.jpg"); L.append((x, r, m, o))
x, r, m, o = photo("rock_05_2k_jpg/rock_05_", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg", "ao_2k.jpg"); L.append((x, r, m, o))
x, r, m, o = photo("Snow003_2K-JPG/Snow003_2K_", "Color.jpg", "Normal.jpg", "Roughness.jpg"); L.append((x, r, m, o))
x, r, m, o = photo("sandstone_cracks_2k_jpg/sandstone_cracks_", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg", "AO_2k.jpg"); L.append((x, r, m, o))
# 5 bitume : granulats, reprises, fissures (dalle de 5 m)
gr = bande(90, 300); gros = bande(40, 110); us = bruit(1.6); v1 = bruit(1.15); fis = np.abs(bruit(1.7) + .15 * bruit(1.0)); f1 = sm(.030, .008, fis) * sm(.25, .8, bruit(1.9)); tache = sm(.9, 1.9, bruit(1.8))
h = gr * .5 + gros * .4 - f1 * 3; c = .245 + .030 * gr + .014 * gros + .022 * us + .012 * v1; c = c * (1 - .55 * f1) * (1 - .22 * tache); cl = sm(1.4, 2.2, gr)[..., None]
L.append((np.clip(c[..., None] * np.array([1.0, .995, .985]) + cl * .10, 0, 1), np.clip(.80 + .05 * gr - .20 * tache, 0, 1), norm(h, .30), occl(h * .12, 1.2)))
# 6 dallage : dalles de 1 m décalées (tuile de 4 m)
Y, X = np.mgrid[0:N, 0:N] / N * 4; def_ = lambda i, j, s: np.random.default_rng(s).random((8, 8))[i.astype(int) % 8, j.astype(int) % 8]
rg = np.floor(Y); x2 = X + .5 * (rg % 2); co = np.floor(x2) % 4; fx = np.abs(x2 % 1 - .5); fy = np.abs(Y % 1 - .5); e = np.maximum(fx, fy) + .0016 * bruit(1.0); jo = sm(.488, .494, e); ch = sm(.470, .490, e)
t = def_(rg, co, 1); gr = bande(110, 420); us = bruit(1.5); tac = sm(.8, 2.0, bruit(1.9)); c = (.50 + .10 * (t - .5) + .022 * gr + .026 * us) * (1 - .50 * jo) * (1 - .14 * tac); h = -jo * 5 - ch * 1.2 + gr * .22 + (t - .5) * .8 + us * .2; mou = jo * sm(.2, 1.1, bruit(1.4))
c = c[..., None] * np.array([1.0, .975, .935]); c = c * (1 - mou[..., None] * .5) + mou[..., None] * np.array([.09, .11, .05]); L.append((np.clip(c, 0, 1), .80 + .05 * gr * .5 - .1 * tac, norm(h, .5), occl(h * .10, 1.4)))
# 7 brique : 12 x 32 rangs (tuile de 2,6 m)
nr, nc = 32, 12; y = Y / 4 * nr; rg = np.floor(y); x2 = X / 4 * nc + .5 * (rg % 2); co = np.floor(x2) % nc; R = np.random.default_rng(3); T = R.random((nr, nc, 3)); t = T[rg.astype(int) % nr, co.astype(int) % nc]
fx = np.abs(x2 % 1 - .5) * (2.6 / nc); fy = np.abs(y % 1 - .5) * (2.6 / nr); bx = 2.6 / nc / 2 - fx; by = 2.6 / nr / 2 - fy; e = np.minimum(bx, by) + .0012 * bruit(1.1); mo = sm(.0062, .0040, e); ar = sm(.0125, .0055, e); gr = bande(100, 400); us = bruit(1.5)
b = np.array([.50, .245, .175]) + (t[..., :1] - .5) * np.array([.17, .10, .08]) + (t[..., 1:2] > .86) * np.array([-.17, -.07, -.04]) + (gr * .022 + us * .018)[..., None]; mor = (.52 + .03 * gr + .03 * us)[..., None] * np.array([1, .95, .87]); eff = (sm(1.1, 2.0, bruit(1.6)) * .28)[..., None]
c = b * (1 - mo[..., None]) + mor * mo[..., None]; c = c * (1 - eff) + eff * np.array([.66, .60, .54]); h = -mo * 4 - ar * 1.0 + gr * .30 + (t[..., 2] - .5) * 1.0; L.append((np.clip(c, 0, 1), np.clip(.80 + .05 * gr + .08 * mo, 0, 1), norm(h, .55), occl(h * .10, 1.5)))
# 8 pierre de taille : assises inégales (tuile de 3,2 m)
rh = np.cumsum([0, .42, .30, .46, .34, .42, .30, .50, .46]); rh = rh / rh[-1]; yy = Y / 4; k = np.clip(np.searchsorted(rh, yy.ravel(), side="right") - 1, 0, 7).reshape(yy.shape); ha = (rh[k + 1] - rh[k]) * 3.2; vy = (yy - rh[k]) * 3.2
nb = 4; R = np.random.default_rng(8); cuts = np.sort((np.arange(nb)[None] + R.random((8, nb)) * .55) / nb, 1); xx = X / 4; cc = np.zeros(xx.shape, int); dx = np.full(xx.shape, 9.0)
for i in range(nb): d = cuts[k, i]; cc += xx >= d; q = np.abs(xx - d); dx = np.minimum(dx, np.minimum(q, 1 - q) * 3.2)
cc %= nb; t = R.random((8, nb, 2))[k, cc]; e = np.minimum(dx, np.minimum(vy, ha - vy)) + .0015 * bruit(1.1); mo = sm(.0085, .0050, e); ar = sm(.022, .008, e); gr = bande(70, 380); us = bruit(1.4); tr = sm(1.3, 2.1, bande(30, 160))
c = (.60 + .10 * (t[..., 0] - .5) + .020 * gr + .028 * us - .10 * tr) * (1 - .38 * mo); c = c[..., None] * np.stack([np.ones_like(c), .955 - .02 * t[..., 1], .86 - .05 * t[..., 1]], -1); h = -mo * 4 - ar * 1.4 + gr * .3 - tr * .9 + (t[..., 1] - .5) * .8 + us * .3; L.append((np.clip(c, 0, 1), np.clip(.82 + .04 * gr, 0, 1), norm(h, .5), occl(h * .10, 1.4)))
# 9 béton : coffrage, bullage, coulures (tuile de 4 m)
gr = bande(90, 420); us = bruit(1.7); cou = bruit(1.3, ex=1.0, ey=.12); bul = sm(2.4, 3.0, bande(60, 200)); pl = np.maximum(sm(.492, .497, np.abs((X / 2) % 1 - .5)), sm(.494, .4975, np.abs((Y / 1.3333) % 1 - .5))); c = (.55 + .012 * gr + .030 * us + .022 * cou) * (1 - .35 * bul) * (1 - .30 * pl); h = gr * .18 - bul * 2 - pl * 3 + us * .3; L.append((np.clip(c[..., None] * np.array([1, .985, .955]), 0, 1), np.clip(.78 + .03 * gr + .05 * us, 0, 1), norm(h, .4), occl(h * .1, 1.2)))
x, r, m, o = photo("bark_brown_02_2k_jpg/bark_brown_02_", "diff_2k.jpg", "nor_2k.jpg", "rough_2k.jpg", "ao_2k.jpg"); L.append((x, r, m, o))
# 11 gravillon de toiture
gr = bande(60, 170); g2 = bande(150, 420); us = bruit(1.7); c = .40 + .075 * gr + .04 * g2 + .03 * us; h = gr * .9 + g2 * .4; L.append((np.clip(c[..., None] * np.array([1, .98, .94]), 0, 1), np.full((N, N), .92), norm(h, .5), occl(h * .16, 1.4)))
moy = []
C = np.zeros((N * len(L), N, 4), np.uint8); M = np.zeros((N * len(L), N, 3), np.uint8)
for i, (c, r, m, o) in enumerate(L):
    s = slice(i * N, i * N + N); C[s, :, :3] = np.clip(c, 0, 1) * 255; C[s, :, 3] = np.clip(r, .05, 1) * 255; M[s, :, :2] = np.clip(m, 0, 1) * 255; M[s, :, 2] = np.clip(o, 0, 1) * 255; moy.append([round(float(v), 3) for v in (np.clip(c, 0, 1) ** 2.2).mean((0, 1))])
Image.fromarray(C).save("tex/matieres.webp", quality=88, method=4, exact=True); Image.fromarray(M).save("tex/reliefs.webp", quality=90, method=4); print("moyennes linéaires", moy)
