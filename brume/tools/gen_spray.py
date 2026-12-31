"""Sea spray sprites (neutral white, straight alpha): python3 tools/gen_spray.py textures/
droplets.png: a torn sheet of thrown water with fine drops, used by the bow, the propeller and the splashes."""
import sys
import numpy as np
from PIL import Image, ImageFilter
N = 256
rng = np.random.default_rng(3)


def noise(beta, seed):
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(N) * N
    k = np.hypot(*np.meshgrid(f, f)); k[0, 0] = 1
    a = k ** (-beta / 2); a[0, 0] = 0
    v = np.real(np.fft.ifft2(np.fft.fft2(r.normal(size=(N, N))) * a))
    return v / v.std()


y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1
r = np.hypot(x, y) + 0.16 * noise(3.0, 1)
body = np.clip(1 - r / 0.8, 0, 1)
torn = np.clip(0.5 + 0.42 * noise(2.3, 2), 0, 1)
alpha = np.clip(body ** 1.1 * torn * 1.15, 0, 1) * 0.62
S = 4
drops = np.zeros((N * S, N * S))
Y, X = np.mgrid[0:N * S, 0:N * S]
for _ in range(420):
    a = rng.random() * 2 * np.pi; d = min(abs(rng.normal(0, 0.42)), 0.92)
    cx, cy = (np.cos(a) * d + 1) * N * S / 2, (np.sin(a) * d + 1) * N * S / 2
    s = rng.choice([1.6, 2.4, 3.6, 5.0], p=[0.5, 0.3, 0.15, 0.05])
    i0, i1, j0, j1 = [int(np.clip(v, 0, N * S)) for v in (cy - 16, cy + 16, cx - 16, cx + 16)]
    e = np.exp(-((X[i0:i1, j0:j1] - cx) ** 2 + (Y[i0:i1, j0:j1] - cy) ** 2) / (2 * s * s))
    drops[i0:i1, j0:j1] = np.maximum(drops[i0:i1, j0:j1], e * rng.uniform(0.35, 0.9))
drops = drops.reshape(N, S, N, S).mean((1, 3)) * 1.5
edge = np.clip((1 - np.hypot(x, y)) / 0.12, 0, 1)
a = np.clip(1 - (1 - alpha) * (1 - np.clip(drops, 0, 1)), 0, 1) * edge
rgba = np.dstack([np.full((N, N, 3), 255.0), a * 255]).astype(np.uint8)
Image.fromarray(rgba, 'RGBA').save(sys.argv[1] + '/droplets.png')
