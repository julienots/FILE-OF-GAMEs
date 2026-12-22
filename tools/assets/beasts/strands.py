"""Peinture des cartes alpha : mèches, algues, lambeaux, plumes. Racine en haut (v=0), pointe en bas."""
import numpy as np
from sculpt import srgb, ss, fbm, lerp

class Sheet:
    def __init__(s, W, H, base='1a1510'):
        s.W, s.H = W, H; s.rgb = np.tile(srgb(base), (H, W, 1)); s.a = np.zeros((H, W)); s.nx = np.zeros((H, W)); s.r = np.full((H, W), .6)
    def cell(s, u0, u1):
        a, b = int(u0 * s.W), int(u1 * s.W); y, x = np.mgrid[0:s.H, 0:b - a]; return slice(a, b), (x + .5) / (b - a), (y + .5) / s.H
    def strands(s, u0, u1, n, w, cols, seed=0, wave=.05, spread=1., len_=(.6, 1.), clump=.0, taper=1., rough=.4, leaf=0., root=1.):
        """n mèches de largeur w (fraction de la cellule), couleurs tirées dans cols."""
        rng = np.random.RandomState(seed); c, x, v = s.cell(u0, u1); C = [srgb(q) for q in cols]
        for i in range(n):
            x0 = .5 + (rng.rand() - .5) * .80 * spread; L = rng.uniform(*len_); xt = lerp(x0, .5, clump) + rng.normal(0, .06); ph = rng.rand() * 6.28; f = rng.uniform(4, 10); am = wave * rng.uniform(.4, 1.3)
            t = np.clip(v / L, 0, 1); xc = .5 + (x0 - .5) * (root + (1 - root) * np.minimum(1, t * 2.2) ** .7) + (xt - x0) * t ** 1.4 + am * np.sin(v * f + ph) * t; ww = w * rng.uniform(.6, 1.4) * (1 - t ** (2.2 / taper)) * (1 + leaf * np.sin(v * 40 + ph * 3) * .5)
            d = (x - xc) / np.maximum(ww, 1e-5); m = (np.abs(d) < 1) & (v < L); k = lerp(C[rng.randint(len(C))], C[rng.randint(len(C))], rng.rand()) * rng.uniform(.75, 1.2)
            sh = (.55 + .45 * np.sqrt(np.clip(1 - d * d, 0, 1))) * (.62 + .38 * np.minimum(1, v * 3))
            s.rgb[:, c][m] = (k[None, None] * sh[:, :, None])[m]; s.a[:, c][m] = 1; s.nx[:, c][m] = np.clip(d, -1, 1)[m] * .7; s.r[:, c][m] = rough
    def tatter(s, u0, u1, cols, seed=0, rough=.35):
        """Lambeau de peau : bord bas déchiqueté, trous."""
        c, x, v = s.cell(u0, u1); P = np.stack([x.ravel() * 3, v.ravel() * 3 + seed, 0 * x.ravel()], 1); n = fbm(P, 2.2, seed, 4).reshape(x.shape); q = fbm(P * (1, .35, 1), 5, seed + 9, 3).reshape(x.shape)
        lim = .45 + .55 * q + .15 * np.sin(x * 9 + seed); m = (v < lim) & (np.abs(x - .5) < .47 - .28 * v * n) & (n < .66 - .10 * v)
        k = lerp(srgb(cols[0]), srgb(cols[1]), np.clip(n * 1.6 - .3, 0, 1).ravel()).reshape(*x.shape, 3) if False else srgb(cols[0]) + (srgb(cols[1]) - srgb(cols[0])) * np.clip(n * 1.8 - .4, 0, 1)[:, :, None]
        e = ss(lim - .12, lim, v)[:, :, None]; k = k + (srgb(cols[2]) - k) * e * .7
        s.rgb[:, c][m] = k[m]; s.a[:, c][m] = 1; s.nx[:, c][m] = ((q - .5) * 1.4)[m]; s.r[:, c][m] = rough
    def feather(s, u0, u1, col, tip, seed=0, wear=.5, w=.40, sheen='2a3348', rough=.45):
        """Plume : rachis, barbes obliques, bord usé."""
        rng = np.random.RandomState(seed); c, x, v = s.cell(u0, u1); d = (x - .5 - .05 * np.sin(v * 2.2)) * 2; ad = np.abs(d)
        prof = w * 2 * np.clip(np.sin(np.pi * np.clip(v * .90 + .12, 0, 1)) ** .55, 0, 1) * np.where(d > 0, 1., .78); prof = np.where(v < .10, .06 + v * 2.0 * w, prof)
        b = v * 1. - ad * .55; saw = fbm(np.stack([b.ravel() * 34, 0 * b.ravel() + seed + (d.ravel() > 0) * 7, 0 * b.ravel()], 1), 1., seed, 2).reshape(x.shape)
        m = (ad < prof * (1 - wear * .75 * ss(.45, .85, saw) * ss(.15, .7, v))) & ~((saw > .72) & (ad > prof * .22) & (v > .25)); bar = fbm(np.stack([b.ravel() * 120, 0 * b.ravel() + (d.ravel() > 0) * 5, 0 * b.ravel()], 1), 1., seed + 3, 1).reshape(x.shape)
        k = srgb(col) + (srgb(tip) - srgb(col)) * ss(.5, 1, v)[:, :, None]; k = k * (.55 + .8 * bar[:, :, None]) + srgb(sheen) * (ss(.55, .8, bar) * .28)[:, :, None]; ra = ad < .035 * (1.3 - v); k = np.where(ra[:, :, None], srgb('6d6250') * .8, k); m = m | (ra & (v < .97))
        s.rgb[:, c][m] = k[m]; s.a[:, c][m] = 1; s.nx[:, c][m] = (np.sign(d) * .35 + (bar - .5) * .9)[m]; s.r[:, c][m] = rough
    def out(s):
        from sculpt import dilate
        rgb = dilate(s.rgb, s.a > 0, 14); rgb = np.where((s.a > 0)[:, :, None], s.rgb, rgb); n = np.dstack([s.nx, 0 * s.nx, np.sqrt(np.clip(1 - s.nx ** 2, .2, 1))]) * .5 + .5
        return np.dstack([rgb, s.a]), n, np.dstack([np.full(s.a.shape, .9), s.r, 0 * s.r])

def hang(C, p, w, L, d, uv, W, n, sag=(0, -1, 0), seg=3, twist=0.):
    """Pose une carte : racine p, largeur w selon l'axe d, longueur L tirée vers sag."""
    p, d, sag = np.array(p, float), np.array(d, float), np.array(sag, float); d = d / (np.linalg.norm(d) + 1e-9); t = np.linspace(0, 1, seg + 1)[:, None]; c = p + sag / np.linalg.norm(sag) * L * t
    n = np.array(n, float); C.strip(c - d * w / 2, c + d * w / 2, n / (np.linalg.norm(n) + 1e-9), uv, W)

def lay(C, p, n, flow, w, L, uv, W, lift=.25, droop=.0, seg=2):
    """Carte couchée sur la peau : suit 'flow', décolle de 'lift', retombe de 'droop'."""
    n = n / np.linalg.norm(n); f = flow - n * (flow @ n); f = f / (np.linalg.norm(f) + 1e-9); s = np.cross(n, f); pts = [p]; a = lift
    for i in range(seg):
        q = f * np.cos(a) + n * np.sin(a); pts.append(pts[-1] + q * L / seg + np.array((0, -droop * L / seg * (i + 1), 0))); a -= lift * .9 / seg * 1.4
    c = np.array(pts); C.strip(c - s * w / 2, c + s * w / 2, n * .8 + f * .25, uv, W)
