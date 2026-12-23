"""Planche de feuillage calculée : rameaux d'épicéa, bouquets de hêtre, touffes d'herbe, buisson. python3 tools/feuillage.py -> tex/feuillage.png (2048, alpha)
Cases : (0,0) et (0,1024) rameaux 1024 ; (1024,0) bouquet 1024 ; (1024,1024) herbe 512 ; (1536,1024) herbes sèches 512 ; (1024,1536) fougère 512 ; (1536,1536) buisson 512"""
import numpy as np, cv2
R = np.random.default_rng(11); K = 2
def toile(n): return np.zeros((n * K, n * K, 4), np.float32)
def trait(im, a, b, w0, col):
    cv2.line(im, tuple(int(v * 16 * K) for v in a), tuple(int(v * 16 * K) for v in b), (*col, 1.0), max(1, int(round(w0 * K))), cv2.LINE_AA, 4)
def poly(im, p, col): cv2.fillPoly(im, [np.int32(np.array(p) * 16 * K)], (*col, 1.0), cv2.LINE_AA, 4)
def rot(v, a): c, s = np.cos(a), np.sin(a); return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])
def aiguilles(im, a, b, L, dens, base, jeune):
    a, b = np.array(a, float), np.array(b, float); d = b - a; l = np.hypot(*d); d /= l; n = int(l * dens)
    for i in range(n):
        t = i / n; p = a + d * l * t
        for s in (-1, 1):
            an = s * R.uniform(.55, 1.0) * (1 - .35 * t); q = p + rot(d, an) * L * R.uniform(.7, 1.1) * (1 - .3 * t ** 3); k = R.uniform(.55, 1.25); c = np.array(base) * k * (1 - jeune * t) + np.array([.10, .20, .13]) * jeune * t * k; trait(im, p, q, 1.5, c)
    trait(im, a, b, 2.2, (.05, .085, .12))
def epicea(g):
    n = 1024; im = toile(n); ax = lambda t: np.array([512 + 22 * np.sin(t * 3 + g), 1010 - 985 * t]); base = (.035, .088, .050)
    tw = []
    for i in range(34):
        t = .02 + .93 * (i / 34); s = -1 if i % 2 else 1; L = 430 * (1 - t) ** .75 * R.uniform(.8, 1.05) + 40; an = s * R.uniform(.85, 1.08); p = ax(t); tw.append((t, p, an, L))
    for t, p, an, L in tw:
        pt = p; q = 6
        for k in range(q):
            a2 = an * (1 - .10 * k); e = pt + rot(np.array([0, -1.0]), a2) * L / q; aiguilles(im, pt, e, 21, .55, base, .5 if k > 3 else .1)
            if k in (1, 2, 3, 4) and L > 130:
                for s in (-1, 1): f = pt + rot(np.array([0, -1.0]), a2 + s * .75) * L * .26 * (1 - k * .13); aiguilles(im, pt, f, 18, .55, base, .6)
            pt = e
    pv = ax(0)
    for k in range(1, 26): e = ax(k / 25); trait(im, pv, e, 9 * (1 - k / 25) + 2, (.055, .085, .115)); aiguilles(im, pv, e, 22, .4, base, k / 40); pv = e
    return im
def feuille(im, c, an, L, col, gr):
    d = rot(np.array([0, -1.0]), an); n = rot(d, 1.5708); p = []; w = L * .30
    for i in range(9): t = i / 8; p.append(c + d * L * t + n * w * np.sin(np.pi * t ** .85) * gr)
    for i in range(7, 0, -1): t = i / 8; p.append(c + d * L * t - n * w * np.sin(np.pi * t ** .85))
    poly(im, p, col); m = [c + d * L * i / 8 for i in range(9)]; poly(im, [m[0]] + p[1:9] + [m[8]], np.array(col) * .84); trait(im, c, c + d * L * .92, .9, np.array(col) * 1.5)
def bouquet(n, L0, cnt, base, bois=True, rad=.40):
    im = toile(n); c0 = np.array([n / 2, n / 2]); items = []
    for i in range(16 if n < 600 else 22):
        a = i / (16 if n < 600 else 22) * 6.283 + R.uniform(-.2, .2); l = n * rad * R.uniform(.55, 1.0); pt = c0 + R.normal(0, n * .02, 2); an = a
        for k in range(6):
            e = pt + rot(np.array([0, -1.0]), an) * l / 6
            if bois: items.append((R.random() * .5, "b", pt, e, 4.5 * (1 - k / 7)))
            for q in range(cnt // 96 + 1):
                f = pt + (e - pt) * R.random() + R.normal(0, n * (.016 if L0 > 39.9 and n < 600 else .027), 2); items.append((R.random(), "f", f, an + R.uniform(-1.4, 1.4), L0 * R.uniform(.65, 1.15)))
            pt = e; an += R.uniform(-.35, .35)
    items.sort(key=lambda q: q[0])
    for z, ty, *q in items:
        if ty == "b": trait(im, q[0], q[1], q[2], (.05, .07, .09))
        else: k = .42 + .85 * z; h = R.uniform(-.12, .14); feuille(im, q[0], q[1], q[2], np.array([base[0], base[1] * (1 + h * .4), base[2] * (1 + h * 1.6)]) * k * R.uniform(.88, 1.12), R.uniform(.55, 1.0))
    return im
def herbe(cols, cnt, haut, larg, epi=0.0):
    n = 512; im = toile(n); B = []
    for i in range(cnt): B.append((R.random(), R.normal(256, 78), haut * R.uniform(.45, 1.0), R.normal(0, 95), R.uniform(.7, 1.2) * larg, cols[R.integers(len(cols))]))
    for z, x, h, inc, w, c in sorted(B, key=lambda q: q[0]):
        g, dr = [], []
        for k in range(9): t = k / 8; px = x + inc * t ** 1.8; py = 511 - h * t * (1 - .12 * t * abs(inc) / 95); ww = w * (1 - t) ** .7 + .4; g.append((px - ww, py)); dr.append((px + ww, py))
        for k in range(8): t = k / 8; poly(im, [g[k], dr[k], dr[k + 1], g[k + 1]], np.array(c) * (.35 + .85 * t) * (.7 + .5 * z))
        if R.random() < epi:
            for k in range(9): p = np.array(g[8]) + np.array([R.normal(0, 3.5), -k * 4.5 + 6]); poly(im, [p + [-2.6, 0], p + [0, -8], p + [2.6, 0], p + [0, 3]], np.array(c) * 1.35)
    return im
def fougere():
    n = 512; im = toile(n)
    for i in range(11):
        a = np.linspace(-1.35, 1.35, 11)[i] + R.uniform(-.1, .1); pt = np.array([256.0, 505]); an = a * .45; L = 440 * (1 - .22 * abs(a)) * R.uniform(.8, 1)
        for k in range(26):
            e = pt + rot(np.array([0, -1.0]), an) * L / 26; an += a * .035; w = 70 * np.sin(np.pi * min(1, (k + 3) / 28) ** .8) * (1 - k / 30); col = np.array([.035, .16, .075]) * R.uniform(.7, 1.25)
            for s in (-1, 1): q = pt + rot(np.array([0, -1.0]), an + s * 1.15) * w; m = (pt + q) / 2; o = rot(q - pt, 1.57) * .09; poly(im, [pt, m + o, q, m - o], col)
            trait(im, pt, e, 1.6, (.05, .12, .10)); pt = e
    return im
def poser(P, im, x, y):
    n = im.shape[0] // K; a = im[..., 3:4]; q = cv2.resize(np.concatenate([im[..., :3] * a, a], -1), (n, n), interpolation=cv2.INTER_AREA); P[y:y + n, x:x + n] = q
P = np.zeros((2048, 2048, 4), np.float32)
poser(P, epicea(0), 0, 0); poser(P, epicea(2), 0, 1024); poser(P, bouquet(1024, 40, 2500, (.034, .122, .080), True, .44), 1024, 0)
poser(P, herbe([(.045, .20, .115), (.05, .23, .15), (.06, .19, .15), (.10, .27, .26)], 120, 420, 5.0), 1024, 1024); poser(P, herbe([(.12, .33, .40), (.10, .29, .34), (.06, .21, .17)], 95, 480, 3.4, .5), 1536, 1024); poser(P, fougere(), 1024, 1536); poser(P, bouquet(512, 40, 700, (.035, .130, .085), True, .42), 1536, 1536)
a = P[..., 3:4]; c = P[..., :3] / np.maximum(a, 1e-3); ok = (a > .25).astype(np.float32)
f, w = c * ok, ok.copy()  # la couleur déborde sous la transparence : pas de liseré sombre dans les mipmaps
for r in (3, 9, 31, 91):
    b = cv2.blur(f * (ok if r == 3 else 1), (r, r)); bw = cv2.blur(w, (r, r))[..., None] if w.ndim == 2 else cv2.blur(w[..., 0], (r, r))[..., None]; v = w[..., :1] < .5; g = b / np.maximum(bw, 1e-4); f = np.where(v, g * (bw > 1e-3), f); w = np.where(v, (bw > 1e-3).astype(np.float32), w)
out = np.concatenate([np.clip(f, 0, 1) ** (1 / 2.2), np.clip(a, 0, 1)], -1); cv2.imwrite("tex/feuillage.png", (out * 255 + .5).astype(np.uint8))
import sys
if len(sys.argv) > 1: q = out[..., :3] * a + (1 - a) * np.array([.85, .8, .75]); cv2.imwrite(sys.argv[1], cv2.resize((q * 255).astype(np.uint8), (1400, 1400), interpolation=cv2.INTER_AREA))
