"""Tileable ocean detail normal maps from a Tessendorf FFT surface (Phillips spectrum, choppy).

The swell (> ~3 m) is rendered by the Gerstner geometry; these maps carry the wind waves and
ripples below it. Wind blows along +U (the shader samples them in the wind frame).
Choppy displacement sharpens the crests and flattens the troughs like real wind waves; the
displaced surface is resampled onto the regular texture grid by fixed-point inversion.

Usage: python3 tools/gen_ocean_normals.py textures/
"""
import os
import sys
import zlib
import struct
import numpy as np

G = 9.81


def png(path, arr):
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    h, w, c = arr.shape
    raw = b''.join(b'\x00' + arr[y].tobytes() for y in range(h))

    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


def bilinear_wrap(f, x, y):
    """Sample periodic grid f (n x n, f[row=y, col=x]) at fractional pixel coords."""
    n = f.shape[0]
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = x - x0; fy = y - y0
    x0 %= n; y0 %= n
    x1 = (x0 + 1) % n; y1 = (y0 + 1) % n
    return (f[y0, x0] * (1 - fx) * (1 - fy) + f[y0, x1] * fx * (1 - fy)
            + f[y1, x0] * (1 - fx) * fy + f[y1, x1] * fx * fy)


def ocean_normals(n, tile_m, wind, spread, lo_m, hi_m, chop, seed, target_slope):
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n, d=tile_m / n) * 2 * np.pi  # rad/m
    kx, ky = np.meshgrid(f, f)  # kx along columns (U, wind), ky along rows (V)
    k = np.sqrt(kx ** 2 + ky ** 2)
    k[0, 0] = 1e-6
    L = wind * wind / G
    cosw = kx / k
    phil = np.exp(-1.0 / (k * L) ** 2) / k ** 4 * np.abs(cosw) ** (2 * spread)
    phil[cosw < 0] *= 0.25  # little energy running against the wind
    klo = 2 * np.pi / lo_m
    khi = 2 * np.pi / hi_m
    phil *= (1 - np.exp(-(k / klo) ** 4))  # the geometry owns the long waves
    phil *= np.exp(-(k / khi) ** 2)  # no detail below the texel scale
    phil[0, 0] = 0
    H = (rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n))) * np.sqrt(phil * 0.5)
    ifft = lambda s: np.real(np.fft.ifft2(s))
    hx = ifft(1j * kx * H)
    hy = ifft(1j * ky * H)
    Dx = ifft(-1j * kx / k * H)
    Dy = ifft(-1j * ky / k * H)
    Dxx = ifft(kx * kx / k * H)
    Dyy = ifft(ky * ky / k * H)
    Dxy = ifft(kx * ky / k * H)
    # scale so the rms slope matches the target, then choose the chop from the slope field
    s = target_slope / np.sqrt(np.mean(hx ** 2 + hy ** 2))
    hx *= s; hy *= s; Dx *= s; Dy *= s; Dxx *= s; Dyy *= s; Dxy *= s
    lam = chop
    J = (1 + lam * Dxx) * (1 + lam * Dyy) - (lam * Dxy) ** 2
    while J.min() < 0.25:  # keep the displacement a bijection
        lam *= 0.9
        J = (1 + lam * Dxx) * (1 + lam * Dyy) - (lam * Dxy) ** 2
    px = tile_m / n  # metres per pixel
    # surface P(p) = (p.x + lam*Dx, h, p.y + lam*Dy); normal = dP/dy x dP/dx (y up)
    tx = np.stack([1 + lam * Dxx, hx, lam * Dxy], -1)
    ty = np.stack([lam * Dxy, hy, 1 + lam * Dyy], -1)
    nrm = np.cross(ty, tx)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    # resample onto the regular grid: find p with p + lam*D(p) = x (fixed point)
    gx, gy = np.meshgrid(np.arange(n, dtype=np.float64), np.arange(n, dtype=np.float64))
    qx, qy = gx.copy(), gy.copy()
    dxp = lam * Dx / px; dyp = lam * Dy / px
    for _ in range(8):
        qx = gx - bilinear_wrap(dxp, qx, qy)
        qy = gy - bilinear_wrap(dyp, qx, qy)
    out = np.stack([bilinear_wrap(nrm[..., c], qx, qy) for c in range(3)], -1)
    out /= np.linalg.norm(out, axis=-1, keepdims=True)
    # to tangent space (x = U, y = V, z = up) like tools/gen_textures.normal_map: n = (-dh/du, -dh/dv, 1)
    tan = np.stack([out[..., 0], out[..., 2], out[..., 1]], -1)
    print(f'tile {tile_m} m chop {lam:.2f} Jmin {J.min():.2f} rms slope {np.sqrt(np.mean(tan[..., 0]**2 + tan[..., 1]**2)):.3f}')
    return (tan * 0.5 + 0.5) * 255


if __name__ == '__main__':
    out = sys.argv[1]
    N = 512
    # A: wind waves 3 m .. 8 cm, sampled at 0.05 /m (20 m tile)
    png(os.path.join(out, 'water_normal_a.png'),
        ocean_normals(N, 20.0, 9.0, 2.0, 3.5, 0.09, 1.6, 11, 0.21))
    # B: short wind waves / ripples 1 m .. 3 cm, sampled at 0.13 /m (7.7 m tile), more spread
    png(os.path.join(out, 'water_normal_b.png'),
        ocean_normals(N, 7.7, 5.0, 1.0, 1.4, 0.035, 1.3, 23, 0.24))
