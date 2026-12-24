"""Outils communs : cubes de matière sans couture ni pôle, à partir de cartes cylindriques ou de champs calculés.
Repère des astres : x = cos(lat) sin(lon), y = sin(lat), z = cos(lat) cos(lon) ; l'est va vers +X vu de +Z."""
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter
Image.MAX_IMAGE_PIXELS = None

def directions(n):
    """6 x n x n x 3 : directions des texels, ordre OpenGL X+ X- Y+ Y- Z+ Z-."""
    a = (np.arange(n) + .5) / n * 2 - 1; u, v = np.meshgrid(a, a); o = np.ones_like(u)
    f = np.stack([np.stack(t, -1) for t in [(o, -v, -u), (-o, -v, u), (u, o, v), (u, -o, -v), (u, -v, o), (-u, -v, -o)]])
    return (f / np.linalg.norm(f, axis=-1, keepdims=True)).astype(np.float32)

def lonlat(d): return np.arctan2(d[..., 0], d[..., 2]), np.arcsin(np.clip(d[..., 1], -1, 1))

def carte(img, d, lon0=0.0):
    """Lit une carte cylindrique (lon -180..180) dans les directions d."""
    img = img if img.ndim == 3 else img[..., None]; h, w = img.shape[:2]; lo, la = lonlat(d)
    x = ((lo + lon0) / (2 * np.pi) + .5) * w - .5; y = (.5 - la / np.pi) * h - .5
    p = np.concatenate([img[:, -2:], img, img[:, :2]], 1)
    return np.stack([map_coordinates(p[..., c].astype(np.float32), [np.clip(y, 0, h - 1), np.mod(x, w) + 2], order=1, mode='nearest') for c in range(p.shape[2])], -1)

def reduit(f):
    """Moyenne 2 x 2 (sur-échantillonnage)."""
    return (f[:, ::2, ::2] + f[:, 1::2, ::2] + f[:, ::2, 1::2] + f[:, 1::2, 1::2]) / 4

def ecrit(f, chemin, q=93):
    """Faces 0..1 vers une planche 3 x 2, tramée pour casser les bandes. Le rendu Compatibility de Godot charge les faces par paires inversées (X- X+ Y- Y+ Z- Z+), mesuré : on écrit dans cet ordre."""
    n = f.shape[1]; f = f if f.ndim == 4 else f[..., None].repeat(3, -1); r = np.random.default_rng(1)
    b = np.clip(f * 255 + r.random(f.shape[:3] + (1,)) - .5, 0, 255).round().astype(np.uint8); o = np.zeros((2 * n, 3 * n, 3), np.uint8)
    for i in range(6): o[i // 3 * n:i // 3 * n + n, i % 3 * n:i % 3 * n + n] = b[i ^ 1]
    Image.fromarray(o).save(chemin, quality=q, method=6) if chemin.endswith('webp') else Image.fromarray(o).save(chemin)
    print(chemin, o.shape)

def pentes(h, km, force):
    """Carte d'altitude cylindrique (m) -> pentes est et nord, en 0..1 autour de .5. km : rayon de l'astre."""
    H, W = h.shape; la = (.5 - (np.arange(H) + .5) / H) * np.pi; dy = np.pi * km * 1000 / H; dx = 2 * np.pi * km * 1000 / W * np.maximum(np.cos(la), .08)[:, None]
    e = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * dx); n = -np.gradient(h, axis=0) / dy
    return np.stack([e, n], -1) * force

class Bruit:
    """Bruit de gradient 3D périodique, en numpy."""
    def __init__(s, g=0):
        r = np.random.default_rng(g); s.p = np.concatenate([r.permutation(256)] * 3); v = r.normal(size=(256, 3)); s.g = (v / np.linalg.norm(v, axis=1, keepdims=True)).astype(np.float32)
    def __call__(s, q):
        if q.ndim == 4: return np.stack([s(x) for x in q])            # face par face : dix fois moins de mémoire
        q = q.astype(np.float32)
        i = np.floor(q).astype(int); f = (q - i).astype(np.float32); i &= 255; u = f * f * f * (f * (f * 6 - 15) + 10); r = np.float32(0)
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    h = s.p[s.p[s.p[i[..., 0] + a] + i[..., 1] + b] + i[..., 2] + c]; d = f - np.array([a, b, c], np.float32)
                    r = r + (s.g[h] * d).sum(-1) * (u[..., 0] if a else 1 - u[..., 0]) * (u[..., 1] if b else 1 - u[..., 1]) * (u[..., 2] if c else 1 - u[..., 2])
        return r
    def fbm(s, q, n=5, g=.5, crete=False):
        t = 0; a = 1; k = 0
        for o in range(n):
            v = s(q * 2 ** o + o * 17.3); t = t + a * (1 - 2 * np.abs(v) if crete else v); k += a; a *= g
        return t / k
