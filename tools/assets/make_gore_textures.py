"""Sang et chair (textures originales, calculées) : planche de taches avec transparence et chair crue répétable.
Usage : python make_gore_textures.py JEU/kit/human"""
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates, zoom
from PIL import Image
out = sys.argv[1]; rng = np.random.default_rng(7)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(n, f, o=5, wrap=False):
    r = np.zeros((n, n)); a = 1.
    for _ in range(o):
        g = rng.random((f, f)); m = "grid-wrap" if wrap else "reflect"; y, x = np.mgrid[0:n, 0:n] * f / n; r += a * map_coordinates(g, [y, x], order=3, mode=m); a *= .5; f *= 2
        if f > n // 2: break
    return (r - r.min()) / (r.max() - r.min())
def grid(n): y, x = np.mgrid[0:n, 0:n] / n * 2 - 1; return x, y
def pool(n):
    """Mare : bord festonné, satellites, épaisseur au centre."""
    x, y = grid(n); a = np.arctan2(y, x); r = np.hypot(x, y); w = noise(n, 4, 4); h = .80 - r + (w - .5) * .55
    for _ in range(46):
        t, d, s = rng.random() * 2 * np.pi, rng.uniform(.55, .93), rng.uniform(.008, .035); h = np.maximum(h, (s - np.hypot(x - np.cos(t) * d, y - np.sin(t) * d)) * 2.2)
    return h * sm(1., .93, r) - .5 * sm(.93, 1., r)
def splat(n, k):
    """Éclaboussure : gouttes projetées depuis un point, allongées dans le sens du jet."""
    x, y = grid(n); h = np.full((n, n), -.5); h = np.maximum(h, (.20 - np.hypot(x, y) + (noise(n, 5, 4) - .5) * .30))
    for _ in range(70):
        t, d = rng.random() * 2 * np.pi, rng.uniform(.12, .92) ** .8; s = rng.uniform(.010, .055) * (1.15 - d); c, q = np.cos(t), np.sin(t); u = (x * c + y * q) - d; v = -x * q + y * c; h = np.maximum(h, (s - np.hypot(u / (1 + 3.5 * d), v)) * 1.6)
    return h
def paw(n):
    x, y = grid(n); e = lambda cx, cy, a, b, r=0: 1 - np.hypot(((x - cx) * np.cos(r) + (y - cy) * np.sin(r)) / a, (-(x - cx) * np.sin(r) + (y - cy) * np.cos(r)) / b)
    h = np.maximum.reduce([e(0, .32, .36, .30), e(-.42, -.12, .12, .20, -.4), e(-.16, -.32, .12, .22, -.12), e(.16, -.32, .12, .22, .12), e(.42, -.12, .12, .20, .4)] + [e(cx, cy, .03, .13, r) for cx, cy, r in ((-.56, -.42, -.4), (-.2, -.68, -.1), (.2, -.68, .1), (.56, -.42, .4))]) * .4; return h + (noise(n, 12, 4) - .62) * .35
def run(n):
    x, y = grid(n); h = np.full((n, n), -.5)
    for c, l, s in ((-.45, .5, .05), (-.12, 1.7, .07), (.22, 1.15, .05), (.55, .75, .045)):
        w = c + .05 * np.sin(y * 5 + c * 9); d = s * (1.15 - .4 * (y + 1) / l) - np.abs(x - w); d = np.where(y + 1 > l, (s * 1.25 - np.hypot(x - w, y + 1 - l)), np.maximum(d, s * 1.25 - np.hypot(x - w, y + 1 - l))); h = np.maximum(h, d)
    return h * 2 * sm(-1, -.93, y) - .2 * (1 - sm(-1, -.93, y))
def smear(n):
    x, y = grid(n); s = noise(n, 6, 5); st = gf(rng.random((n, n)), (n / 10, 1.2)); st = (st - st.min()) / np.ptp(st); return (.42 - np.abs(x) - .12 * y * y + (st - .5) * .9 + (s - .5) * .4) * sm(1, .8, np.abs(y)) - .3 * sm(.8, 1, np.abs(y))
def shade(h, dry=0.):
    n = len(h); al = sm(0., .035, h); th = sm(0., .35, h); d = noise(n, 9, 5); rim = np.exp(-(h / .03) ** 2); k = np.clip(.75 - .45 * th + .25 * d - .25 * rim, .15, 1)[..., None]; c = np.array([.36, .012, .014]) * k + np.array([.05, .01, .008]) * (1 - k)
    gy, gx = np.gradient(gf(np.clip(h, 0, .10) * 22 + d * .12, 1.2)); s = 1.2 * n / 256; N = np.stack([-gx * s, gy * s, np.ones_like(h)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True); return np.concatenate([c, al[..., None] * (.93 + .07 * th[..., None])], -1), N * .5 + .5
A, N = np.zeros((1024, 1024, 4)), np.full((1024, 1024, 3), .5); N[..., 2] = 1
def put(x, y, h): a, n = shade(h); s = len(h); A[y:y + s, x:x + s] = a; N[y:y + s, x:x + s] = n
put(0, 0, pool(512)); put(512, 0, pool(512))
for i, f in enumerate((lambda: splat(256, 0), lambda: splat(256, 1), lambda: splat(256, 2), lambda: splat(256, 3), lambda: paw(256), lambda: run(256), lambda: smear(256), lambda: pool(256))): put(256 * (i % 4), 512 + 256 * (i // 4), f())
A[..., :3] = np.where(A[..., 3:] > .02, A[..., :3], np.array([.16, .008, .009])); im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
im(A).save(out + "/blood_a.webp", quality=90, exact=True); im(N).save(out + "/blood_n.jpg", quality=90)
# Chair crue : fibres, gras, membranes ; répétable.
n = 512; y, x = np.mgrid[0:n, 0:n] / n; w = noise(n, 4, 5, True); f = noise(n, 8, 6, True); fib = .5 + .5 * np.sin(2 * np.pi * (x * 14 + 1.6 * w + .6 * f)); fat = sm(.60, .80, noise(n, 5, 5, True)); c = np.array([.30, .030, .028]) * (.55 + .7 * fib[..., None] * .6 + .4 * f[..., None]); c = c * (1 - fat[..., None]) + np.array([.60, .38, .27]) * (.75 + .3 * f[..., None]) * fat[..., None]
g = gf(fib * .5 + f * .7 + fat * .5, 1.5, mode="wrap"); gx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * 9; gy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * 9; Q = np.stack([-gx, gy, np.ones_like(g)], -1); Q /= np.linalg.norm(Q, axis=-1, keepdims=True); im(c ** (1 / 1.6)).save(out + "/flesh_a.jpg", quality=88); im(Q * .5 + .5).save(out + "/flesh_n.jpg", quality=88)
for p, k in (("blood_a.webp", 2), ("blood_n.jpg", 1), ("flesh_a.jpg", 2), ("flesh_n.jpg", 1)):
    q = f"{out}/{p}.import"
    if not os.path.exists(q): open(q, "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\n' % k)
bg = Image.new("RGB", (1024, 1024), (120, 112, 100)); a = im(A).convert("RGBA"); bg.paste(a, (0, 0), a); w = Image.new("RGB", (1536, 1024)); w.paste(bg, (0, 0)); w.paste(Image.open(out + "/flesh_a.jpg"), (1024, 0)); w.paste(Image.open(out + "/blood_n.jpg").resize((512, 512)), (1024, 512))
if len(sys.argv) > 2: w.save(sys.argv[2])
