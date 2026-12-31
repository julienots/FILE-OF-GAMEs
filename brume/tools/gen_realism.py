"""Textures of the realism pass: python3 tools/gen_realism.py textures/
sea_a / sea_b : FFT wave normals (40 m and 6 m tiles)   foam_sea : organic foam (R lace, G wind streaks, B patches)
storm_clouds  : R billows, G fine detail                rock_cliff(+_n) : fractured rock"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_ocean_normals import ocean_normals, png

out = sys.argv[1]
rng = np.random.default_rng(42)


def spec_noise(n, beta, lo=1, hi=None, aniso=1.0, seed=0):
    """Periodic gaussian noise with a power spectrum 1/f^beta; aniso > 1 stretches along U."""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    kx, ky = np.meshgrid(f, f)
    k = np.sqrt((kx * aniso) ** 2 + ky ** 2)
    k[0, 0] = 1
    a = k ** (-beta / 2.0)
    a[k < lo] = 0
    if hi:
        a *= np.exp(-(k / hi) ** 2)
    a[0, 0] = 0
    v = np.real(np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * a))
    return v / v.std()


def equalize(v):
    r = np.empty(v.size)
    r[np.argsort(v, axis=None)] = np.linspace(0, 1, v.size)
    return r.reshape(v.shape)


def warp(v, dx, dy):
    n = v.shape[0]
    gx, gy = np.meshgrid(np.arange(n), np.arange(n))
    from gen_ocean_normals import bilinear_wrap
    return bilinear_wrap(v, gx + dx, gy + dy)


def worley(n, cells, r):
    pts = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells)), -1) + r.random((cells, cells, 2))) / cells
    u = (np.arange(n) + 0.5) / n
    X, Y = np.meshgrid(u, u)
    cx = np.floor(X * cells).astype(int); cy = np.floor(Y * cells).astype(int)
    f1 = np.full((n, n), 9.0); f2 = f1.copy()
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ix, iy = cx + ox, cy + oy
            p = pts[iy % cells, ix % cells]
            d = np.hypot(X - p[..., 0] - (ix // cells), Y - p[..., 1] - (iy // cells)) * cells
            f2 = np.where(d < f1, f1, np.minimum(f2, d)); f1 = np.minimum(f1, d)
    return f1, f2


def foam(n=1024):
    r = np.random.default_rng(5)
    v = np.zeros((n, n))
    for cells, w in ((9, 1.0), (21, 0.75), (47, 0.5), (101, 0.3)):
        f1, f2 = worley(n, cells, r)
        # round holes of every size: density rises away from the hole centres, sharper on the thin walls
        v += w * (np.clip(f1, 0, 1) + 0.5 * np.exp(-((f2 - f1) / 0.16) ** 2))
    amp = n / 60.0
    v = warp(v, spec_noise(n, 3.4, 2, 60, seed=1) * amp, spec_noise(n, 3.4, 2, 60, seed=2) * amp)
    v += 0.55 * spec_noise(n, 2.4, 2, seed=3) * v.std()
    lace = equalize(v)
    streak = spec_noise(n, 2.2, 3, 200, aniso=7.0, seed=4)
    streak = warp(streak, spec_noise(n, 3.6, 1, 30, seed=6) * 14, spec_noise(n, 3.6, 1, 30, seed=7) * 14)
    streak = equalize(streak + 0.25 * v / v.std())
    patch = equalize(spec_noise(n, 3.0, 2, 90, seed=8))
    return np.stack([lace, streak, patch], -1) * 255


def clouds(n=1024):
    r = np.random.default_rng(9)
    b = np.zeros((n, n)); w = 1.0
    for cells in (4, 8, 16, 32, 64):
        f1, _ = worley(n, cells, r)
        b += w * (1 - np.clip(f1, 0, 1.1)); w *= 0.5
    b = warp(b, spec_noise(n, 3.4, 1, 40, seed=11) * n / 45, spec_noise(n, 3.4, 1, 40, seed=12) * n / 45)
    b = (b - b.mean()) / b.std() * 0.7 + spec_noise(n, 3.6, 1, seed=13)
    d = spec_noise(n, 2.6, 6, seed=14)
    to = lambda v: np.clip(v / v.std() * 0.2 + 0.5, 0, 1)
    return np.stack([to(b), to(d), to(b + 0.5 * d)], -1) * 255


def rock(n=1024):
    r = np.random.default_rng(17)
    h = 0.9 * spec_noise(n, 3.0, 2, seed=18)
    for cells, w in ((5, 1.3), (11, 0.8), (26, 0.4)):  # fractured blocks: flat facets, deep joints
        f1, f2 = worley(n, cells, r)
        ids = np.clip(f1, 0, 1)
        crack = np.exp(-((f2 - f1) / 0.09) ** 2)
        h += w * (0.7 * ids - 1.3 * crack)
    a = n / 70.0
    h = warp(h, spec_noise(n, 3.2, 2, 120, seed=19) * a, spec_noise(n, 3.2, 2, 120, seed=20) * a * 0.6)
    h += 0.16 * spec_noise(n, 1.7, 20, seed=21)
    h = (h - h.mean()) / h.std()
    alb = np.clip(0.55 + 0.15 * h + 0.06 * spec_noise(n, 2.2, 3, seed=22), 0, 1)
    k = 5.0
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k * 0.5
    nn = np.stack([-gx, -gy, np.ones_like(h)], -1)
    nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
    return np.repeat(alb[..., None], 3, -1) * 255, (nn * 0.5 + 0.5) * 255


png(os.path.join(out, 'sea_a.png'), ocean_normals(1024, 40.0, 11.0, 1.2, 15.0, 0.13, 1.7, 31, 0.21))
png(os.path.join(out, 'sea_b.png'), ocean_normals(512, 6.0, 5.0, 0.7, 1.3, 0.035, 1.4, 33, 0.22))
png(os.path.join(out, 'foam_sea.png'), foam())
png(os.path.join(out, 'storm_clouds.png'), clouds())
a, b = rock()
png(os.path.join(out, 'rock_cliff.png'), a)
# one fetch instead of two in the terrain shader: normal.x, albedo, normal.y
png(os.path.join(out, 'rock_pack.png'), np.stack([b[..., 0], a[..., 0], b[..., 1]], -1))
