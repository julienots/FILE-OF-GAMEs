"""Matières du vide : galaxies redressées de face (photos ESA/Hubble), champ ultra-profond, iris, écailles.
cuit_vide.py <sources> <sortie> [noms]"""
import sys
from scipy.ndimage import median_filter, binary_dilation
from scipy.spatial import cKDTree
from cubes import *
S, O = sys.argv[1] + '/gal/', sys.argv[2] + '/'; veut = sys.argv[3:]; tenu = lambda n: not veut or n in veut
def L(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
# nom : fichier, centre (0..1), rayon (fraction de la largeur), axe (degrés, sens de l'image), rapport des axes, niveau du noir
G = {'gal_a': ('heic0602a', .490, .505, .47, 0, 1.0, .045), 'gal_b': ('heic0506a', .383, .478, .36, 60, .92, .050), 'gal_c': ('opo0501a', .478, .472, .46, 13, .72, .035), 'gal_d': ('heic1403a', .487, .487, .46, 40, .90, .10), 'gal_e': ('heic0719a', .322, .428, .36, 0, 1.0, .10)}
if tenu('galaxies'):
    for n, (f, cx, cy, R, a, q, noir) in G.items():
        im = Image.open(S + f + '.jpg'); im.draft('RGB', (2000, 2000)); im = np.asarray(im.convert('RGB')).astype(np.float32) / 255; H, W = im.shape[:2]; g = im.max(-1); pt = np.asarray(Image.fromarray((im * 255).astype(np.uint8)).resize((W // 4, H // 4), Image.BOX)).astype(np.float32) / 255; lis = np.stack([np.asarray(Image.fromarray(median_filter(pt[..., k], 5)).resize((W, H), Image.BICUBIC)) for k in range(3)], -1); m = lis.max(-1); et = binary_dilation((g - m) > .13, iterations=3)
        yy, xx = np.mgrid[0:H, 0:W]; et &= np.hypot(xx - cx * W, yy - cy * H) > .06 * W; im = np.where(et[..., None], lis, im)
        N = 1024; v, u = np.mgrid[0:N, 0:N]; u = (u + .5) / N * 2 - 1; v = (v + .5) / N * 2 - 1; r = np.hypot(u, v); t = np.radians(a); X, Y = u, v * q; x = X * np.cos(t) - Y * np.sin(t); y = X * np.sin(t) + Y * np.cos(t)
        px, py = cx * W + x * R * W, cy * H + y * R * W; hors = np.clip(np.minimum.reduce([px, W - 1 - px, py, H - 1 - py]) / (.14 * W), 0, 1); e = np.stack([map_coordinates(im[..., k], [py, px], order=1, mode='nearest') for k in range(3)], -1)
        # Le cadre de la photo coupe parfois les bras : on complète avec la galaxie tournée d'un demi-tour
        e2 = e[::-1, ::-1]; h2 = hors[::-1, ::-1]; k = L(0, 1, hors)[..., None]; e = e * k + e2 * (1 - k) * L(0, 1, h2)[..., None]
        e = np.clip(e - noir, 0, 1) / (1 - noir); fin = L(1.0, .62, r + .10 * Bruit(4).fbm(np.stack([u * 3, v * 3, u * 0], -1)[None], 4)[0]); e = e * fin[..., None]; c = np.exp(-(r / .10) ** 2)[..., None]; e = np.clip(e * (1 - .10 * c), 0, 1); Image.fromarray((e * 255).astype(np.uint8)).save(O + n + '.webp', quality=95); print(n, W, H, round(float(e.mean()), 3))
if tenu('champ'):
    im = Image.open(S + 'heic0611b.jpg').convert('RGB'); im = np.asarray(im).astype(np.float32) / 255; N = 1024; r = np.random.default_rng(5); d = directions(N); cube = np.zeros((6, N, N, 3), np.float32); a = (np.arange(N) + .5) / N * 2 - 1; b = np.minimum(1, (1 - np.abs(a)) / .03); bord = np.minimum(b[None], b[:, None])[..., None]
    for i in range(6): x, y = r.integers(0, 4000 - 2048, 2); c = im[y:y + 2048, x:x + 2048]; c = np.rot90(c, r.integers(4)); c = (c[::2, ::2] + c[1::2, ::2] + c[::2, 1::2] + c[1::2, 1::2]) / 4; cube[i] = np.clip(c - .075, 0, 1) * 1.15 * bord
    # Nébuleuses lointaines fondues dans le ciel : direction, demi-angle, force
    bru = Bruit(31)
    for f, c, ang, fo, rot in (('heic1509a', (-.75, .32, -.58), 30, .60, .4), ('heic0707a', (.85, -.30, -.42), 40, .50, -.3), ('heic0910h', (.25, .72, .65), 15, .75, .8), ('potw1345a', (.72, .42, .55), 13, .85, .2), ('heic1107a', (-.55, -.42, .72), 14, .9, 0)):
        p = Image.open(S + f + '.jpg'); p.draft('RGB', (1000, 1000)); p = np.asarray(p.convert('RGB')).astype(np.float32) / 255; h, w = p.shape[:2]; c = np.array(c) / np.linalg.norm(c); u = np.cross([0, 1, 0], c); u /= np.linalg.norm(u); v = np.cross(c, u); z = d @ c; t = np.tan(np.radians(ang)); X = (d @ u) / np.maximum(z, .05) / t; Y = (d @ v) / np.maximum(z, .05) / t; X, Y = X * np.cos(rot) - Y * np.sin(rot), X * np.sin(rot) + Y * np.cos(rot); as_ = h / w
        rr = np.hypot(X, Y / min(1, as_ * 1.1)); m = (z > .1) & (rr < 1.2)
        if not m.any(): continue
        q = d[m]; nb = bru.fbm(q[None, None] * 5, 5)[0, 0]; k = L(1.0, .30, rr[m] + .5 * nb) * fo; px = (.5 + .5 * X[m]) * (w - 1); py = (.5 - .5 * Y[m] / as_) * (h - 1); e = np.stack([map_coordinates(p[..., j], [py, px], order=1, mode='constant') for j in range(3)], -1); e = np.clip(e - .10, 0, 1); e = e ** 1.25; o = cube[m]; cube[m] = 1 - (1 - o) * (1 - e * k[:, None])
    ecrit(cube, O + 'champ.webp', 95)
def per(b, u, v, z, fu, fv, n, crete=False, g=.55):
    t = 0; k = 0; a = 1
    for o in range(n):
        A, B = fu * 2 ** o, fv * 2 ** o; x, y = u * A, v * B; i, j = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = x - i, y - j; wx, wy = fx ** 3 * (fx * (fx * 6 - 15) + 10), fy ** 3 * (fy * (fy * 6 - 15) + 10); s = 0
        for p in (0, 1):
            for q in (0, 1): h = b.p[b.p[(i + p) % A % 256] + (j + q) % B % 256 + 0]; h = b.p[h + (o * 37 + z) % 256]; s = s + (b.g[h][..., 0] * (fx - p) + b.g[h][..., 1] * (fy - q)) * (wx if p else 1 - wx) * (wy if q else 1 - wy)
        t = t + a * (1 - 2.6 * np.abs(s) if crete else s * 1.5); k += a; a *= g
    return t / k
E_ = lambda x, a=1, b=99.5: np.clip((x - np.percentile(x, a)) / (np.percentile(x, b) - np.percentile(x, a)), 0, 1)
if tenu('iris'):
    # Polaire : u = angle, v = du bord de la pupille (0) au limbe (1). r fibres, g creux, b grain fin
    W, H = 2048, 512; v, u = np.mgrid[0:H, 0:W]; u = (u + .5) / W; v = (v + .5) / H; b = Bruit(91); w = u + .012 * per(b, u, v, 3, 9, 2, 4) + .004 * per(b, u, v, 5, 40, 3, 3)
    fi = per(b, w % 1, v, 11, 90, 1, 4, True, .6); f2 = per(b, w % 1, v, 23, 34, 2, 4, True); gros = E_(per(b, w % 1, v, 41, 14, 3, 5)); f = E_(.75 * fi + .5 * f2)
    s = np.random.default_rng(8); p = np.stack([s.random(150), .16 + .72 * s.random(150) ** 1.2], -1); q = np.concatenate([p + [i, 0] for i in (-1, 0, 1)]); e = np.array([11.0, 2.4]); d_, k = cKDTree(q * e).query(np.stack([w % 1, v], -1).reshape(-1, 2) * e, k=2); lac = L(.02, .16, (d_[:, 1] - d_[:, 0]).reshape(H, W)); cr = L(.30, .06, d_[:, 0].reshape(H, W)) * lac * L(.42, .62, gros)
    col = np.exp(-((v - .24 - .035 * per(b, u, v * 0, 7, 26, 1, 3)) / .055) ** 2); sil = sum(np.exp(-((v - c - .02 * per(b, u, v * 0, 13 + i, 5, 1, 3)) / .009) ** 2) * L(-.1, .2, per(b, u, v * 0, 50 + i, 4, 1, 2)) for i, c in enumerate((.50, .61, .71, .80)))
    R = np.clip(.18 + .78 * f ** 1.3 + .30 * col - .30 * sil, 0, 1); Gc = np.clip(cr * .9 + .3 * sil, 0, 1); Image.fromarray((np.stack([R, Gc, E_(per(b, u, v, 77, 220, 40, 3))], -1) * 255).astype(np.uint8)).save(O + 'iris.webp', quality=96)
if tenu('ecailles'):
    # Peau du tour de l'oeil : petites écailles bombées, plis. rg pentes, b hauteur
    N = 1024; v, u = np.mgrid[0:N, 0:N]; u = (u + .5) / N; v = (v + .5) / N; b = Bruit(17); s = np.random.default_rng(3); p = s.random((620, 2))
    for _ in range(4): x = s.random((60000, 2)); q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); k = cKDTree(q).query(x)[1] % 620; p = np.stack([np.bincount(k, ((x[:, c] - p[k, c] + .5) % 1 - .5), 620) / np.maximum(np.bincount(k, minlength=620), 1) + p[:, c] for c in (0, 1)], -1) % 1
    q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); w = np.stack([(u + .006 * per(b, u, v, 1, 12, 12, 3)) % 1, (v + .006 * per(b, u, v, 2, 12, 12, 3)) % 1], -1); d_, k = cKDTree(q).query(w.reshape(-1, 2), k=2); e = ((d_[:, 1] ** 2 - d_[:, 0] ** 2) / (2 * np.linalg.norm(q[k[:, 0]] - q[k[:, 1]], axis=1))).reshape(N, N); h = L(0, .013, e) ** .6 * (.75 + .25 * s.random(620)[k[:, 0] % 620].reshape(N, N)) + .10 * per(b, u, v, 9, 30, 30, 4) + .10 * per(b, u, v, 10, 6, 6, 3)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 5; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 5; Image.fromarray((np.stack([np.clip(np.tanh(gx) * .5 + .5, 0, 1), np.clip(np.tanh(gy) * .5 + .5, 0, 1), E_(h, .2, 99.9)], -1) * 255).astype(np.uint8)).save(O + 'ecailles.webp', quality=95)
