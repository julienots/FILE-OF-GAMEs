"""Planche de plumes calculée : R détail des barbes, G liseré, B barres et rachis, A découpe. 4 x 2 cases, racine en bas."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
W, H = 512, 1024; rng = np.random.default_rng(5)
def bruit(sx, sy, g=5):
    return (lambda n: (n - n.min()) / (n.max() - n.min()))(gaussian_filter(np.random.default_rng(g).random((H, W)), (sy, sx)))
def plume(prof, angle=1.1, asym=0.0, liseré=.12, effil=.0, duvet=.18, graine=1, dechire=6):
    y, x = np.mgrid[0:H, 0:W]; t = 1 - (y + .5) / H; u = ((x + .5) / W - .5) * 2
    axe = .06 * np.sin(t * 2.2 + graine) * t; u = u - axe + asym * 0
    larg = prof(t); g = larg * (1 + asym * .45); d = larg * (1 - asym * .45); l = np.where(u < 0, g, d); a = np.abs(u) / np.maximum(l, 1e-4)
    # Barbes : lignes obliques qui partent du rachis vers la pointe.
    s = t - np.abs(u) * W / H * angle; r = np.random.default_rng(graine)
    c = r.random(400); f = s * 95; k = np.floor(f).astype(int) % 400; brin = f - np.floor(f); cote = (u > 0).astype(int)
    c2 = r.random(400); val = np.where(cote, c[k], c2[k]); long_ = 1 - .10 * val - .02 * dechire * (r.random(400)[k] > .93)
    det = .5 + .26 * (np.abs(brin - .5) * 2 - .5) * -1 + .16 * (val - .5)
    alpha = np.clip((long_ - a) * 14, 0, 1)
    fin = np.clip((a - .72) / .28, 0, 1) * (brin > .72); alpha = alpha * (1 - fin * .9)
    # Fentes : quelques barbes décrochées.
    for _ in range(dechire // 2):
        p0 = r.uniform(.3, .92); side = r.random() > .5; w = r.uniform(.004, .012)
        alpha = np.where((np.abs(s - p0) < w * np.clip(a * 1.6 - .5, 0, 1)) & ((u > 0) == side), 0, alpha)
    if duvet:
        m = np.clip((duvet - t) / duvet, 0, 1); poil = np.sin(u * 70 + np.sin(t * 60) * 2 + 6 * bruit(3, 14, graine)) * .5 + .5
        alpha = np.maximum(alpha * (1 - m), m * (poil > .45) * np.clip((.5 - np.abs(u)) * 5, 0, 1) * np.clip(t * 14, 0, 1)); det = det * (1 - m) + m * (.25 + .4 * poil)
    lis = np.clip((a - (1 - liseré * 2.2)) / (liseré * 1.6), 0, 1); lis = np.maximum(lis, np.clip((t - .90) / .07, 0, 1) * (larg > 0))
    rach = np.exp(-(np.abs(u) * W / (5.5 - 4 * t)) ** 2) * (t < .95); det = np.clip(det + rach * .38, 0, 1)
    bar = .5 + .5 * np.sin((t + .04 * a) * 44)
    return np.stack([det, lis, bar, alpha], -1)
S = lambda e0, e1, t: (lambda q: q * q * (3 - 2 * q))(np.clip((t - e0) / (e1 - e0), 0, 1))
ronde = lambda t: .92 * S(-.05, .42, t) * np.sqrt(np.clip(1 - np.clip((t - .55) / .43, 0, 1) ** 2.4, 0, 1))
large = lambda t: .97 * S(-.08, .35, t) * np.sqrt(np.clip(1 - np.clip((t - .66) / .32, 0, 1) ** 2.6, 0, 1))
lance = lambda t: .8 * S(-.08, .3, t) * np.clip(1 - np.clip((t - .25) / .74, 0, 1) ** 1.35, 0, 1)
remige = lambda t: .82 * S(-.03, .16, t) * np.sqrt(np.clip(1 - np.clip((t - .78) / .2, 0, 1) ** 2.2, 0, 1))
queue = lambda t: .9 * S(-.03, .3, t) * np.sqrt(np.clip(1 - np.clip((t - .8) / .19, 0, 1) ** 2.4, 0, 1))
def duvet(graine, n=230, ouvre=.9, fin=1.1):
    """Touffe de brins fins et recourbés."""
    im = np.zeros((H, W)); det = np.zeros((H, W)); r = np.random.default_rng(graine)
    for i in range(n):
        x0 = W / 2 + r.normal(0, W * .07); ang = r.normal(0, .42) * ouvre; L = H * r.uniform(.55, .96); c = r.normal(0, .55); v = r.uniform(.3, 1)
        t = np.linspace(0, 1, 700); a = ang + c * t; xx = x0 + np.cumsum(np.sin(a)) * L / 700; yy = H - 4 - np.cumsum(np.cos(a)) * L / 700; w = fin * (3.4 - 2.4 * t)
        for dx in range(-4, 5):
            xi = np.round(xx + dx).astype(int); yi = np.round(yy).astype(int); ok = (xi >= 0) & (xi < W) & (yi >= 0) & (yi < H) & (np.abs(dx) <= w)
            im[yi[ok], xi[ok]] = 1; det[yi[ok], xi[ok]] = v * (.75 + .25 * t[ok])
    im = np.clip(gaussian_filter(im, .8) * 1.5, 0, 1); z = np.zeros_like(im); y = np.mgrid[0:H, 0:W][0] / H
    return np.stack([np.clip(gaussian_filter(det, .7) * 1.05, 0, 1), np.clip(1 - y * 1.6, 0, 1), z + .5, im], -1)
def fond():
    """Sous-plumage opaque, sans raccord."""
    f = np.random.default_rng(9).random((H, W)); a = gaussian_filter(f, (13, 2.2), mode="wrap"); b = gaussian_filter(f, (5, 1.2), mode="wrap"); n = lambda q: (q - q.min()) / np.ptp(q)
    d = .15 + .6 * (n(a) * .6 + n(b) * .4); z = np.zeros_like(d); return np.stack([d, z, z + .5, z + 1], -1)
cases = [plume(ronde, graine=1), plume(ronde, graine=2, dechire=12), plume(lance, angle=1.9, liseré=.3, graine=3, duvet=.1), duvet(4, 420),
         plume(remige, angle=.8, asym=.5, graine=5, duvet=.05, liseré=.08), plume(queue, angle=.9, graine=6, duvet=.08, liseré=.1), duvet(7, 220, .6, 1.3), fond()]
def fait(sortie):
    im = np.concatenate([np.concatenate(cases[:4], 1), np.concatenate(cases[4:], 1)], 0); im = np.clip(im, 0, 1)
    # Bords étirés sous la découpe : pas de liseré sombre dans les niveaux réduits.
    a = im[..., 3:]; rgb = im[..., :3]
    for s in (2, 6, 18):
        w = gaussian_filter(a[..., 0], s) + 1e-4; b = np.stack([gaussian_filter(rgb[..., i] * a[..., 0], s) / w for i in range(3)], -1); rgb = np.where(a > .5, rgb, b) if s == 2 else np.where((a > .5) | (w[..., None] < .02), rgb, rgb)
    im = np.concatenate([rgb, a], -1); Image.fromarray((im * 255).astype("uint8")).resize((1024, 1024), Image.BOX).save(sortie)
    # Relief des barbes
    h = im[..., 0] * im[..., 3]; h = h[::2, ::2]; h = gaussian_filter(h, .6); gy, gx = np.gradient(h); n = np.stack([-gx * 3.2, gy * 3.2, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype("uint8")).save(sortie.replace(".png", "_n.jpg"), quality=88)
if __name__ == "__main__":
    import sys; fait(sys.argv[1])
