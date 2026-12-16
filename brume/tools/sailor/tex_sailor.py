"""Procedural texture authoring for the sailor, in numpy.
Each mesh is rasterised in UV space to get, per texel, the 3D object-space position, normal and
material id. Textures are then computed from those 3D positions (so features such as the beard,
lips or a jacket seam are placed anatomically, independent of the UV layout), and the height field
is turned into a tangent-space normal map. Everything is CC0 / original."""
import numpy as np
from scipy import ndimage


# ------------------------------------------------------------------ rasteriser
def rasterize(tris_uv, tris_p, tris_n, tris_id, res):
    """tris_uv (T,3,2) in [0,1] (Blender convention, v up), tris_p/tris_n (T,3,3), tris_id (T,).
    Returns pos (H,W,3), nrm (H,W,3), mid (H,W) int (-1 = empty)."""
    H = W = res
    pos = np.zeros((H, W, 3), np.float32)
    nrm = np.zeros((H, W, 3), np.float32)
    mid = -np.ones((H, W), np.int32)
    px = tris_uv[..., 0] * W - 0.5
    py = (1.0 - tris_uv[..., 1]) * H - 0.5
    for t in range(len(tris_uv)):
        x0, x1, x2 = px[t]; y0, y1, y2 = py[t]
        xmin = max(int(np.floor(min(x0, x1, x2))), 0); xmax = min(int(np.ceil(max(x0, x1, x2))), W - 1)
        ymin = max(int(np.floor(min(y0, y1, y2))), 0); ymax = min(int(np.ceil(max(y0, y1, y2))), H - 1)
        if xmax < xmin or ymax < ymin:
            continue
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(xmin, xmax + 1), np.arange(ymin, ymax + 1))
        a = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / den
        b = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / den
        c = 1.0 - a - b
        e = -0.02  # slight conservative raster so islands have no holes along edges
        inside = (a >= e) & (b >= e) & (c >= e)
        if not inside.any():
            continue
        yy = gy[inside]; xx = gx[inside]
        w = np.stack([a[inside], b[inside], c[inside]], -1)
        pos[yy, xx] = w @ tris_p[t]
        nrm[yy, xx] = w @ tris_n[t]
        mid[yy, xx] = tris_id[t]
    n = np.linalg.norm(nrm, axis=-1, keepdims=True)
    nrm = nrm / np.maximum(n, 1e-6)
    return pos, nrm, mid


def dilate(img, mask, iters=8):
    """Bleed texel values outside the UV islands (avoids dark seams with mipmaps)."""
    if img.ndim == 2:
        img = img[..., None]
        squeeze = True
    else:
        squeeze = False
    out = img.copy()
    m = mask.copy()
    for _ in range(iters):
        acc = np.zeros_like(out); cnt = np.zeros(m.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(out * m[..., None], dy, 0), dx, 1)
            shm = np.roll(np.roll(m, dy, 0), dx, 1)
            acc += sh; cnt += shm
        grow = (~m) & (cnt > 0)
        out[grow] = acc[grow] / cnt[grow][:, None]
        m = m | grow
    # whatever is still empty takes the mean colour
    if (~m).any():
        out[~m] = out[m].mean(axis=0)
    return out[..., 0] if squeeze else out


# ------------------------------------------------------------------ 3D noise
def _hash(ix, iy, iz):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFF).astype(np.float32) / 65535.0


def vnoise(p):
    """Value noise in [0,1], p (N,3) float."""
    i = np.floor(p).astype(np.int64)
    f = p - i
    u = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1]) * (u[:, 2] if dz else 1 - u[:, 2])
                out = out + w * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return out


def fbm(p, octaves=4, lac=2.03, gain=0.5):
    a = 0.5; s = 0.0; tot = 0.0
    q = p.copy()
    for o in range(octaves):
        s = s + a * vnoise(q + o * 17.17)
        tot += a
        q = q * lac
        a *= gain
    return s / tot


def ridge(p, octaves=3):
    """Sharp crease-like noise (1 at the crease)."""
    a = 0.5; s = 0.0; tot = 0.0; q = p.copy()
    for o in range(octaves):
        n = vnoise(q + o * 9.1) * 2 - 1
        s = s + a * (1 - np.abs(n)) ** 3
        tot += a; q = q * 2.1; a *= 0.5
    return s / tot


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def height_to_normal(h, mask, strength):
    """Tangent-space normal (OpenGL, +Y = +V) from a height map in texel space."""
    hd = dilate(h, mask, 6)
    gy, gx = np.gradient(hd)  # gy: +row = -V
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(nx)
    n = np.stack([nx, ny, nz], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def srgb(c):
    return np.asarray(c, np.float32)
