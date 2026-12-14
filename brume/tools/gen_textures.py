"""Generates tileable procedural textures for BRUME (water normals, foam, terrain detail, wood, icon)."""
import numpy as np, zlib, struct, os, sys
OUT = sys.argv[1]
rng = np.random.default_rng(7)

def png(path, arr):
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    if arr.ndim == 2: arr = arr[..., None]
    h, w, c = arr.shape
    ct = {1: 0, 3: 2, 4: 6}[c]
    raw = b''.join(b'\x00' + arr[y].tobytes() for y in range(h))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, ct, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

def spectrum_noise(n, slope, lo=1, hi=None, aniso=None):
    fx = np.fft.fftfreq(n) * n
    kx, ky = np.meshgrid(fx, fx)
    k = np.sqrt(kx**2 + ky**2)
    k[0, 0] = 1
    amp = k ** (-slope)
    amp[k < lo] = 0
    if hi: amp *= np.exp(-(k / hi) ** 2)
    if aniso is not None:
        ang = np.arctan2(ky, kx)
        amp *= 0.35 + np.abs(np.cos(ang - aniso)) ** 2
    ph = rng.uniform(0, 2 * np.pi, (n, n))
    f = amp * np.exp(1j * ph)
    h = np.real(np.fft.ifft2(f))
    h -= h.min(); h /= h.max()
    return h

def normal_map(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return (n * 0.5 + 0.5) * 255

N = 512
png(f'{OUT}/water_normal_a.png', normal_map(spectrum_noise(N, 1.9, 2, 90, 0.3), 9.0))
png(f'{OUT}/water_normal_b.png', normal_map(spectrum_noise(N, 1.6, 3, 140, 1.4), 6.0))
# foam: cellular-ish bubbly pattern from thresholded multi-octave noise
f1 = spectrum_noise(N, 1.2, 4, 160)
f2 = spectrum_noise(N, 0.9, 16, 220)
foam = np.clip((f1 * 0.65 + f2 * 0.5 - 0.35) * 2.2, 0, 1) ** 0.8
png(f'{OUT}/foam.png', foam * 255)
# terrain detail (grey, tileable) + its normal
t = spectrum_noise(N, 1.4, 2, 200)
png(f'{OUT}/rock_detail.png', t * 255)
png(f'{OUT}/rock_normal.png', normal_map(t, 14.0))
g = spectrum_noise(N, 0.8, 8, 240)
png(f'{OUT}/grass_detail.png', g * 255)
# wood grain (planks along U) tileable 256
W = 256
y = np.arange(W)[:, None]; x = np.arange(W)[None, :]
warp = spectrum_noise(W, 1.8, 1, 30) * 6
grain = 0.5 + 0.5 * np.sin((y + warp * 4) * 2 * np.pi * 9 / W + spectrum_noise(W, 1.5, 1, 40) * 3)
fine = spectrum_noise(W, 0.6, 30, 120)
wood = 0.55 + 0.25 * grain + 0.2 * fine
png(f'{OUT}/wood.png', np.stack([wood * 255] * 3, -1))
print('textures ok')
# clouds: soft billowy tileable
c = spectrum_noise(512, 1.75, 1, 120)
c2 = spectrum_noise(512, 1.3, 4, 200)
cl = np.clip(c * 0.8 + c2 * 0.35 - 0.1, 0, 1)
png(f'{OUT}/clouds.png', cl * 255)
# app icon 192: lighthouse beam over dark sea
S = 512
yy, xx = np.mgrid[0:S, 0:S] / S
sky = np.stack([0.05 + 0.25 * yy, 0.08 + 0.3 * yy, 0.12 + 0.32 * yy], -1)
sea = (yy > 0.68)
img = sky.copy()
img[sea] = np.stack([0.02 + 0.05 * yy, 0.07 + 0.08 * yy, 0.09 + 0.08 * yy], -1)[sea]
# beam cone from lamp at (0.62, 0.36)
lx, ly = 0.62, 0.36
ang = np.arctan2(yy - ly, xx - lx)
d = np.hypot(xx - lx, yy - ly)
beam = np.exp(-((ang - 3.0) ** 2) / 0.02) * np.exp(-d * 1.5) * (xx < lx)
glow = np.exp(-(d / 0.05) ** 2) * 1.4 + np.exp(-(d / 0.15) ** 2) * 0.35
img += (beam[..., None] * 0.9 + glow[..., None]) * np.array([1.0, 0.82, 0.5])
# tower
tower = (np.abs(xx - lx) < 0.035 + (yy - 0.4) * 0.05) & (yy > 0.4) & (yy < 0.7)
img[tower] = np.array([0.85, 0.82, 0.76]) * (0.6 + 0.4 * (((yy[tower] * 14).astype(int) % 2)))[:, None] + np.array([0.0, -0.3, -0.3]) * (((yy[tower] * 14).astype(int) % 2) == 0)[:, None]
# island
isl = (yy > 0.66 - 0.06 * np.exp(-((xx - 0.6) / 0.2) ** 2)) & (yy < 0.71) & (np.abs(xx - 0.6) < 0.32)
img[isl] = np.array([0.06, 0.07, 0.07])
# boat silhouette
boat = (np.abs(yy - 0.79) < 0.012 + 0.0 * xx) & (np.abs(xx - 0.3) < 0.09 - (yy - 0.78) * 2)
img[boat] = np.array([0.03, 0.03, 0.03])
img = np.clip(img, 0, 1)
png(f'{OUT}/../icon.png', img * 255)
print('extra ok')
# soft spray/smoke particle (RGBA, round, wispy)
P = 128
yy, xx = np.mgrid[0:P, 0:P] / (P - 1) * 2 - 1
r = np.sqrt(xx**2 + yy**2)
n = spectrum_noise(P, 1.2, 2, 40)
a = np.clip(1 - r, 0, 1) ** 1.6 * (0.55 + 0.45 * n)
rgba = np.stack([np.full_like(a, 255), np.full_like(a, 255), np.full_like(a, 255), a * 255], -1)
png(f'{OUT}/spray.png', rgba)
print('spray ok')
