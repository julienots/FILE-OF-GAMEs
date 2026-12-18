"""Textures for the spruce trees (scripts/conifer.gd).

pine_frond.png (RGBA 512x256): a spruce branch tip seen from above, base on the left (u=0), tip on the
right (u=1), centred on v=0.5. Twigs fork off the central axis, every twig carries dense needles;
alpha = needles (used with alpha scissor). RGB: dark old needles near the axis, fresher lighter green
toward the tips, a little blue-grey bloom.
pine_frond_n.png: matching normal map (needles as small cylinders).
bark.png (RGB 256x512): grey-brown bark with vertical fissures and flaky plates, tileable.

Usage: python3 tools/gen_conifer_tex.py textures/
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

rng = np.random.default_rng(31)
OUT = sys.argv[1]
W, H = 1024, 512  # drawn at 2x, downsampled for clean anti-aliased needles


def needle_strokes(draw, hdraw, x0, y0, x1, y1, density, length, base_col, tip_col, width):
    """Needles along the twig segment (x0,y0)-(x1,y1), radiating forward and sideways."""
    seg = np.array([x1 - x0, y1 - y0], float)
    L = np.linalg.norm(seg)
    if L < 1:
        return
    d = seg / L
    nrm = np.array([-d[1], d[0]])
    n = int(L * density)
    for i in range(n):
        t = rng.uniform(0, 1)
        p = np.array([x0, y0]) + seg * t
        side = 1 if rng.uniform() < 0.5 else -1
        ang = rng.uniform(0.35, 1.15) * side  # forward-leaning
        dirv = d * np.cos(ang) + nrm * np.sin(ang)
        ln = length * rng.uniform(0.7, 1.15) * (0.75 + 0.35 * t)
        q = p + dirv * ln
        k = np.clip(t * 0.6 + rng.uniform(-0.15, 0.25), 0, 1)
        c = tuple(int(base_col[j] * (1 - k) + tip_col[j] * k) for j in range(3))
        draw.line([tuple(p), tuple(q)], fill=c + (255,), width=width)
        hdraw.line([tuple(p), tuple(q)], fill=200, width=width)


def frond():
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    hmap = Image.new('L', (W, H), 0)
    dr = ImageDraw.Draw(img)
    hd = ImageDraw.Draw(hmap)
    old = (22, 44, 26)
    fresh = (70, 104, 52)
    cy = H / 2
    # central axis, slightly wavy
    xs = np.linspace(20, W - 30, 40)
    ys = cy + np.sin(xs * 0.012) * 6
    axis = list(zip(xs, ys))
    # twigs: alternate, longest in the middle of the branch, shorter at base and tip
    twigs = []
    for i in range(16):
        t = (i + 0.5) / 16
        x = 40 + t * (W - 110)
        y = cy + np.sin(x * 0.012) * 6
        side = 1 if i % 2 == 0 else -1
        span = (H * 0.42) * np.sin(np.pi * (0.15 + 0.8 * t)) * rng.uniform(0.8, 1.05)
        ang = np.radians(rng.uniform(38, 55))
        ex = x + np.cos(ang) * span
        ey = y + side * np.sin(ang) * span
        twigs.append((x, y, ex, ey))
        # secondary twigs
        for j in range(2):
            u = rng.uniform(0.3, 0.75)
            sx = x + (ex - x) * u
            sy = y + (ey - y) * u
            sp = span * rng.uniform(0.25, 0.4)
            a2 = ang + np.radians(rng.uniform(25, 40)) * (1 if j == 0 else -1)
            twigs.append((sx, sy, sx + np.cos(a2) * sp, sy + side * np.sin(a2) * sp))
    # needles first (under), axis/twigs drawn faintly on top in brown
    needle_strokes(dr, hd, axis[0][0], axis[0][1], axis[-1][0], axis[-1][1], 0.9, 34, old, fresh, 3)
    for (x0, y0, x1, y1) in twigs:
        needle_strokes(dr, hd, x0, y0, x1, y1, 1.4, 26, old, fresh, 3)
    # fresh tip shoots (lighter)
    for (x0, y0, x1, y1) in twigs[::3]:
        needle_strokes(dr, hd, x1 - (x1 - x0) * 0.2, y1 - (y1 - y0) * 0.2, x1, y1, 1.6, 16, (60, 96, 50), (96, 132, 70), 3)
    for (x0, y0, x1, y1) in twigs:
        dr.line([(x0, y0), (x1, y1)], fill=(64, 46, 30, 255), width=3)
    dr.line(axis, fill=(70, 50, 32, 255), width=6)
    img = img.resize((W // 2, H // 2), Image.LANCZOS)
    hmap = hmap.resize((W // 2, H // 2), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))
    a = np.asarray(img).astype(np.float32)
    # premultiplied-safe colour bleed into transparent texels (no dark fringes when mipmapped)
    rgb = a[..., :3]
    al = a[..., 3:4] / 255.0
    blur = np.asarray(Image.fromarray(rgb.astype(np.uint8)).filter(ImageFilter.GaussianBlur(4)), np.float32)
    wblur = np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4)), np.float32)[..., None] / 255.0
    fill = blur / np.maximum(wblur, 1e-3)
    rgb = rgb * al + np.clip(fill, 0, 255) * (1 - al)
    # slight blue-grey bloom variation
    noise = rng.normal(0, 6, rgb.shape[:2])[..., None]
    rgb = np.clip(rgb + noise * al, 0, 255)
    out = np.concatenate([rgb, a[..., 3:4]], -1).astype(np.uint8)
    Image.fromarray(out, 'RGBA').save(os.path.join(OUT, 'pine_frond.png'))
    h = np.asarray(hmap, np.float32) / 255.0
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 3.0
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3.0
    n = np.stack([-dx, -dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(OUT, 'pine_frond_n.png'))


def bark():
    bw, bh = 256, 512
    f = np.fft.fftfreq(bw)
    g = np.fft.fftfreq(bh)
    kx, ky = np.meshgrid(f * bw, g * bh)
    # vertical fissures: much more energy across (x) than along (y)
    k = np.sqrt((kx * 0.18) ** 2 + (ky * 1.0) ** 2)
    k[0, 0] = 1
    spec = k ** -1.6 * (k > 1.5)
    ph = rng.uniform(0, 2 * np.pi, (bh, bw))
    h = np.real(np.fft.ifft2(spec * np.exp(1j * ph)))
    h = (h - h.min()) / (h.max() - h.min())
    k2 = np.sqrt(kx ** 2 + ky ** 2)
    k2[0, 0] = 1
    plates = np.real(np.fft.ifft2(k2 ** -1.3 * (k2 > 4) * np.exp(1j * rng.uniform(0, 6.3, (bh, bw)))))
    plates = (plates - plates.min()) / (plates.max() - plates.min())
    fiss = np.clip((h - 0.35) * 3.0, 0, 1)
    base = np.array([92, 78, 66], np.float32)
    dark = np.array([34, 28, 24], np.float32)
    lich = np.array([118, 122, 104], np.float32)
    col = dark + (base - dark) * fiss[..., None]
    col = col * (0.8 + 0.4 * plates[..., None])
    col = col + (lich - col) * (np.clip((plates - 0.72) * 4, 0, 1) * fiss)[..., None] * 0.6
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(os.path.join(OUT, 'bark.png'))


frond()
bark()
print('ok')
