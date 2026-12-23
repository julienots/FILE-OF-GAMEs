"""Formes implicites (numpy) et maillages : tout le modelé des personnages part d'ici.
Repère Blender : le personnage regarde vers -Y, sa gauche est en +X, Z vers le haut."""
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification as fs

A = lambda *a: np.array(a, float)

def rot(rx=0, ry=0, rz=0):
    x, y, z = np.radians([rx, ry, rz]); cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    return A([cz, -sz, 0], [sz, cz, 0], [0, 0, 1]) @ A([cy, 0, sy], [0, 1, 0], [-sy, 0, cy]) @ A([1, 0, 0], [0, cx, -sx], [0, sx, cx])

# --- primitives : renvoient des fonctions p -> distance
def ell(c, r, R=None):
    c, r = A(*c), A(*np.broadcast_to(r, 3))
    def f(p):
        q = p - c
        if R is not None: q = q @ R
        k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
        return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -r.min())
    return f
def cone(a, b, ra, rb):
    a, b = A(*a), A(*b); ab = b - a; L = ab @ ab
    def f(p):
        t = np.clip(((p - a) @ ab) / L, 0, 1); return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
    return f
def courbe(pts, rs, aplati=None):
    """Chaîne de cônes ronds le long d'une courbe lissée ; aplati=(axe, facteur) écrase la section."""
    P, R = lisse_courbe(pts, rs, 5)
    fs_ = [cone(P[i], P[i + 1], R[i], R[i + 1]) for i in range(len(P) - 1)]
    def f(p):
        return np.minimum.reduce([g(p) for g in fs_])
    if aplati:
        ax, k = aplati; ax = A(*ax) / np.linalg.norm(ax); c0 = A(*pts[0]); M = np.eye(3) + (1 / k - 1) * np.outer(ax, ax)
        return lambda p: f((p - c0) @ M + c0) * k ** .5
    return f
def tore(c, R, r, axe=(0, 0, 1), ez=1.0):
    c = A(*c); axe = A(*axe) / np.linalg.norm(axe)
    def f(p):
        q = p - c; h = q @ axe; d = np.linalg.norm(q - h[..., None] * axe, axis=-1); return np.hypot(d - R, h / ez) * min(1, ez) - r
    return f
def boite(c, h, r, R=None):
    c, h = A(*c), A(*h)
    def f(p):
        q = p - c
        if R is not None: q = q @ R
        q = np.abs(q) - h + r; return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    return f
def cyl(a, b, r, arr=.02, r2=None):
    a, b = A(*a), A(*b); u = b - a; L = np.linalg.norm(u); u = u / L; r2 = r if r2 is None else r2
    def f(p):
        q = p - a; h = q @ u; d = np.linalg.norm(q - h[..., None] * u, axis=-1); rr = r + (r2 - r) * np.clip(h / L, 0, 1)
        x = d - rr + arr; y = np.abs(h - L / 2) - L / 2 + arr
        return np.minimum(np.maximum(x, y), 0) + np.hypot(np.maximum(x, 0), np.maximum(y, 0)) - arr
    return f
def plan(c, n):
    c, n = A(*c), A(*n) / np.linalg.norm(n); return lambda p: (p - c) @ n
# --- opérations
def U(k, *f):
    def g(p):
        d = f[0](p)
        for h in f[1:]:
            e = h(p); t = np.clip(.5 + .5 * (e - d) / k, 0, 1); d = e + (d - e) * t - k * t * (1 - t)
        return d
    return g
def S(k, a, *b):
    def g(p):
        d = a(p)
        for h in b:
            e = -h(p); t = np.clip(.5 - .5 * (e - d) / k, 0, 1); d = e + (d - e) * t + k * t * (1 - t)
        return d
    return g
def I(k, a, b): return S(k, a, lambda p: -b(p))
def gonfle(f, e): return lambda p: f(p) - e
def miroir(f): return lambda p: f(np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1))
def coquille(f, e, region, k=.012):
    """Vêtement : enveloppe de f gonflée de e, limitée à region (négative dedans)."""
    return I(k, gonfle(f, e), region)

def lisse_courbe(pts, rs, n=6):
    P = np.array([list(p) for p in pts], float); R = np.array(rs, float); m = len(P)
    if m == 2: t = np.linspace(0, 1, n); return P[0] + (P[1] - P[0]) * t[:, None], R[0] + (R[1] - R[0]) * t
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); r = np.r_[2 * R[0] - R[1], R, 2 * R[-1] - R[-2]]; op, orr = [], []
    for i in range(1, m):
        for t in np.linspace(0, 1, n, endpoint=False):
            w = .5 * A(-t + 2 * t**2 - t**3, 2 - 5 * t**2 + 3 * t**3, t + 4 * t**2 - 3 * t**3, -t**2 + t**3)
            op.append(w @ Q[i - 1:i + 3]); orr.append(max(w @ r[i - 1:i + 3], .002))
    return np.vstack(op + [P[-1]]), np.r_[orr, R[-1]]

def grad(f, p, e=1.5e-3):
    g = np.stack([f(p + d) - f(p - d) for d in np.eye(3) * e], -1); return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)

FIN = [.60]   # finesse globale des maillages
def mailler(f, bas, haut, cible, pas=None, doux=6e-3):
    """Forme implicite -> maillage allégé, recollé à la surface, normales exactes."""
    bas, haut = A(*bas), A(*haut); cible = max(48, cible * FIN[0])
    if pas is None: pas = max((np.prod(haut - bas) / 420000) ** (1 / 3), .005)
    ax = [np.arange(bas[i], haut[i] + pas, pas) for i in range(3)]; g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32)
    v = np.concatenate([f(t) for t in np.array_split(g, max(1, len(g) // 16))])
    p, t, _, _ = marching_cubes(v, 0.0, spacing=(pas,) * 3, gradient_direction="ascent"); p = p + bas
    p, t = garde_gros(p, t)
    if len(t) > cible:
        p, t = fs.simplify(p.astype(np.float32), t.astype(np.int32), target_count=int(cible), agg=3); p = p.astype(float)
    p, t = garde_gros(p, t)
    for _ in range(3): p = p - np.clip(f(p), -.01, .01)[:, None] * grad(f, p) * .9
    n = grad(f, p, doux); a = p[t]; fn = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])
    if (fn * n[t].mean(1)).sum() < 0: t = t[:, ::-1]
    return p, t.astype(int), n
def garde_gros(p, t):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc
    n, l = cc(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (len(p),) * 2)); c = np.bincount(l[t[:, 0]], minlength=n)
    ok = c[l] >= max(12, c.max() * .01); m = np.cumsum(ok) - 1; return p[ok], m[t[ok[t].all(1)]]
def normales(p, t):
    a = p[t]; fn = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]); n = np.zeros_like(p)
    for i in range(3): np.add.at(n, t[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
def oriente_dehors(p, t):
    a = p[t]; v = (a[:, 0] * np.cross(a[:, 1], a[:, 2])).sum(); return t[:, ::-1] if v < 0 else t
def tube(pts, rs, n=10, seg=5, plat=1.0, haut=(0, 0, 1)):
    """Tube fermé le long d'une courbe ; plat écrase la section dans la direction `haut`."""
    P, R = lisse_courbe(pts, rs, seg); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); h = A(*haut)
    V, k = [], len(P); a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    for i in range(k):
        u = np.cross(T[i], h); u = u / max(np.linalg.norm(u), 1e-6) if np.linalg.norm(u) > .05 else np.cross(T[i], A(1, 0, 0)); u /= np.linalg.norm(u); w = np.cross(u, T[i])
        V.append(P[i] + R[i] * (np.cos(a)[:, None] * u + plat * np.sin(a)[:, None] * w))
    V = np.vstack(V + [P[:1] - T[:1] * R[0] * .5, P[-1:] + T[-1:] * R[-1] * .5]); F = []
    for i in range(k - 1):
        for j in range(n):
            q = (j + 1) % n; F += [(i * n + j, i * n + q, (i + 1) * n + j), (i * n + q, (i + 1) * n + q, (i + 1) * n + j)]
    for j in range(n): q = (j + 1) % n; F += [(k * n, q, j), (k * n + 1, (k - 1) * n + j, (k - 1) * n + q)]
    F = oriente_dehors(V, np.array(F)); return V, F, normales(V, F)
def tour(profil, n=20, c=(0, 0, 0), R=None):
    """Révolution d'un profil [(rayon, z)...] fermé sur l'axe."""
    V, F = [], []; a = np.linspace(0, 2 * np.pi, n, endpoint=False); k = len(profil)
    for r, z in profil: V.append(np.stack([max(r, 1e-4) * np.cos(a), max(r, 1e-4) * np.sin(a), np.full(n, z)], 1))
    V = np.vstack(V)
    for i in range(k - 1):
        for j in range(n): q = (j + 1) % n; F += [(i * n + j, i * n + q, (i + 1) * n + j), (i * n + q, (i + 1) * n + q, (i + 1) * n + j)]
    if R is not None: V = V @ R.T
    V = V + A(*c); F = oriente_dehors(V, np.array(F)); return V, F, normales(V, F)
def bille(c, r, n=16, m=10, front=None):
    """Sphère/ellipsoïde léger en quads. front=(dir, cos) ne garde que la calotte tournée vers dir."""
    r = A(*np.broadcast_to(r, 3)); V = [A(0, 0, 1)]
    for i in range(1, m):
        t = np.pi * i / m
        for j in range(n): a = 2 * np.pi * j / n; V.append(A(np.sin(t) * np.cos(a), np.sin(t) * np.sin(a), np.cos(t)))
    V.append(A(0, 0, -1)); V = np.array(V); F = []
    for j in range(n):
        q = (j + 1) % n; F.append((0, 1 + j, 1 + q)); b = 1 + (m - 2) * n; F.append((len(V) - 1, b + q, b + j))
        for i in range(m - 2): x, y = 1 + i * n, 1 + (i + 1) * n; F += [(x + j, y + j, x + q), (x + q, y + j, y + q)]
    F = np.array(F)
    if front is not None:
        d = A(*front[0]); d /= np.linalg.norm(d); z = d; x = np.cross(A(0, 0, 1), z); x /= np.linalg.norm(x); y = np.cross(z, x); V = V @ np.stack([x, y, z])
        ok = (V @ d) > front[1]; m_ = np.cumsum(ok) - 1; F = m_[F[ok[F].all(1)]]; V = V[ok]
    N = V / r; N /= np.linalg.norm(N, axis=1, keepdims=True); return V * r + A(*c), oriente_dehors(V, F) if front is None else oriente_n(V, F, N), N
def oriente_n(p, t, n):
    a = p[t]; fn = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]); s = (fn * n[t].mean(1)).sum(1) < 0; t = t.copy(); t[s] = t[s][:, ::-1]; return t

# --- peinture
def hexa(h): h = h.lstrip("#"); return A(*[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mel(a, b, t): return a + (b - a) * np.asarray(t)[..., None]
def bruit(p, e, graine=0):
    """Bruit doux 3D (somme de sinus), sans grain."""
    r = np.random.default_rng(graine); s = 0
    for i in range(6): d = r.normal(size=3); d *= e * (.6 + .25 * i) / np.linalg.norm(d); s = s + np.sin(p @ d + r.random() * 6.28) / (1 + .3 * i)
    return s / 3.2
