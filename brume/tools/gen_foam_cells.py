"""Tileable bubble-network foam texture (Worley F2-F1 edges, two scales) -> textures/foam_cells.png
R: fine bubble network, G: coarse cells, B: patch mask (low-frequency, for broken coverage)."""
import numpy as np
from PIL import Image
N = 512
rng = np.random.default_rng(7)

def worley_edges(cells, jitter=0.9):
    pts = (np.arange(cells)[:, None, None] * 0 + 0)  # placeholder
    gx, gy = np.meshgrid(np.arange(cells), np.arange(cells), indexing="ij")
    px = (gx + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter) / cells
    py = (gy + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter) / cells
    u = (np.arange(N) + 0.5) / N
    X, Y = np.meshgrid(u, u, indexing="ij")
    cx = np.floor(X * cells).astype(int)
    cy = np.floor(Y * cells).astype(int)
    f1 = np.full((N, N), 9.0); f2 = np.full((N, N), 9.0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            ix = (cx + dx) % cells; iy = (cy + dy) % cells
            qx = px[ix, iy] + np.floor((cx + dx) / cells) * 0 + (cx + dx - ix) / cells
            qy = py[ix, iy] + (cy + dy - iy) / cells
            d = np.sqrt((X - qx) ** 2 + (Y - qy) ** 2) * cells
            f2 = np.where(d < f1, f1, np.minimum(f2, d))
            f1 = np.minimum(f1, d)
    return f1, f2

def fbm(octaves=5, base=4):
    out = np.zeros((N, N)); amp = 1.0; tot = 0
    for o in range(octaves):
        f = base * 2 ** o
        g = rng.random((f, f))
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
        # make tileable by wrapping: bicubic on a wrapped grid
        gg = np.pad(g, 2, mode="wrap")
        img = Image.fromarray((gg * 255).astype(np.uint8)).resize(((f + 4) * N // f,) * 2, Image.BICUBIC)
        a = np.asarray(img, dtype=float)[2 * N // f: 2 * N // f + N, 2 * N // f: 2 * N // f + N] / 255.0
        out += a * amp; tot += amp; amp *= 0.55
    out /= tot
    return (out - out.min()) / (out.max() - out.min())

f1, f2 = worley_edges(28)
fine = np.clip(1.0 - (f2 - f1) / 0.22, 0, 1) ** 1.6          # thin bright bubble walls
fine = np.maximum(fine, np.clip(1.0 - f1 / 0.18, 0, 1) * 0.0)
g1, g2 = worley_edges(9)
coarse = np.clip(1.0 - (g2 - g1) / 0.35, 0, 1) ** 1.2
n = fbm()
fine = np.clip(fine * (0.55 + 0.6 * n) + coarse * 0.35, 0, 1)
patch = n
img = np.stack([fine, coarse, patch], -1)
Image.fromarray((img * 255).astype(np.uint8), "RGB").save("textures/foam_cells.png")
print("ok", fine.mean(), coarse.mean(), patch.mean())

# Droplet cluster for bow spray and propeller wash (RGBA): a faint mist plus sharp drops of mixed size.
P = 128
yy, xx = np.mgrid[0:P, 0:P] / (P - 1) * 2 - 1
r = np.sqrt(xx ** 2 + yy ** 2)
alpha = np.clip(1 - r, 0, 1) ** 2.2 * 0.22  # mist
drng = np.random.default_rng(11)
for i in range(46):
    ang = drng.random() * 6.283; rad = drng.random() ** 0.7 * 0.78
    cx, cy = np.cos(ang) * rad, np.sin(ang) * rad
    size = (0.02 + drng.random() ** 3 * 0.075) * (1.0 - rad * 0.5)
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / size
    drop = np.clip(1.25 - d, 0, 1) ** 0.7
    alpha = np.maximum(alpha, drop * (0.65 + 0.35 * drng.random()) * (1 - rad * 0.45))
shade = np.clip(0.88 + 0.12 * (-yy), 0, 1)  # drops slightly brighter on top
rgba = np.stack([shade * 255, shade * 255, np.full_like(shade, 255), alpha * 255], -1)
Image.fromarray(rgba.astype(np.uint8), "RGBA").save("textures/droplets.png")
print("droplets ok")
