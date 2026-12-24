"""Noyau du décor : champs de distance, primitives explicites, UV à l'échelle du monde, occlusion cuite, cache.
Repère Blender (z en haut, avant = -y). L'export passe en y en haut (avant = +z)."""
import os
os.environ.setdefault("OMP_NUM_THREADS", "2")
import math, json, sys
import numpy as np, bpy
from scipy.ndimage import map_coordinates, zoom, label
from scipy.spatial import cKDTree, ConvexHull, HalfspaceIntersection
from skimage.measure import marching_cubes
from mathutils.bvhtree import BVHTree
from mathutils import Vector

CACHE = os.environ.get("DECOR_CACHE", "/tmp/thor_decor_cache"); os.makedirs(CACHE, exist_ok=True)
A = lambda *a: np.array(a, float)
# couches de matière
DALLE, MUR, ROCHE, LISSE, ECORCE, BOIS, PLANCHES, BARDEAUX, FER, BRULE, FIBRE, OR, OS, CHAIR, NEIGE, OBSI, BOUE, GRAVIER, FEUILLES, MOUSSE, PAVES, CENDRE, GLACE, SABLE = range(24)
PER = [3, 3, 4, 3, 2.5, 2.5, 2.5, 2.5, 2, 3, 2, 2, 2.5, 2, 4, 3, 3, 3, 2.5, 3, 3, 4, 4, 3]  # mètres par répétition
F32 = np.float32

# ---------------------------------------------------------------- bruit
_vol = {}
def _volume(s):
    if s not in _vol:
        r = np.random.default_rng(1000 + s); g = r.random((32, 32, 32)) * 2 - 1; g = np.pad(g, 4, mode="wrap")
        z = zoom(g, 4, order=3, mode="nearest", grid_mode=True); z = z[16:16 + 128, 16:16 + 128, 16:16 + 128]; _vol[s] = (z / np.abs(z).max() * 1.35).astype(F32)
    return _vol[s]
def bruit(X, Y, Z, f=1.0, s=0):
    X, Y, Z = np.broadcast_arrays(X, Y, Z); q = s % 7
    c = np.stack([(X * f + 3.7 * s) * 4 % 128, (Y * f + 7.1 * s) * 4 % 128, (Z * f + 1.3 * s) * 4 % 128]).astype(F32)
    return map_coordinates(_volume(q), c.reshape(3, -1), order=1, mode="grid-wrap").reshape(X.shape)
def fbm(X, Y, Z, f=1.0, s=0, o=3, g=.5):
    t = 0; a = 1
    for i in range(o): t = t + a * bruit(X, Y, Z, f * 2 ** i, s + i); a *= g
    return t
_cel = {}
def cellule(X, Y, Z, f=1.0, s=0):
    """Facettes : F2-F1 de Worley, périodique ; 0 aux arêtes."""
    q = s % 3
    if q not in _cel:
        r = np.random.default_rng(50 + q); P = r.random((8 ** 3, 3)) * 8; t = cKDTree(P, boxsize=8)
        g = np.stack(np.meshgrid(*[np.arange(96) / 12] * 3, indexing="ij"), -1).reshape(-1, 3); d, _ = t.query(g, k=2); _cel[q] = (d[:, 1] - d[:, 0]).reshape(96, 96, 96).astype(F32)
    X, Y, Z = np.broadcast_arrays(X, Y, Z)
    c = np.stack([(X * f + 1.9 * s) * 12 % 96, (Y * f + 2.3 * s) * 12 % 96, (Z * f + .7 * s) * 12 % 96]).astype(F32)
    return map_coordinates(_cel[q], c.reshape(3, -1), order=1, mode="grid-wrap").reshape(X.shape)
def B1(x, s=0, f=1.0): return bruit(np.asarray(x, float), 0.37, .71, f, s)

# ---------------------------------------------------------------- rotations
def rot(axe, a):
    a = math.radians(a); c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axe], float)
def euler(x=0, y=0, z=0): return rot("z", z) @ rot("y", y) @ rot("x", x)
def nor(v): v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def repere(t, haut=(0, 0, 1)):
    t = nor(t); h = np.asarray(haut, float); h = h if abs(t @ h) < .97 else A(1, 0, 0); a = nor(np.cross(h, t)); return a, nor(np.cross(t, a)), t

# ---------------------------------------------------------------- formes (X, Y, Z tableaux)
def loc(X, Y, Z, c, R=None):
    x, y, z = X - c[0], Y - c[1], Z - c[2]
    if R is None: return x, y, z
    return tuple(R[0, i] * x + R[1, i] * y + R[2, i] * z for i in range(3))
def s_boule(c, r): return lambda X, Y, Z: np.sqrt((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2) - r
def s_ell(c, r, R=None):
    def f(X, Y, Z):
        x, y, z = loc(X, Y, Z, c, R); k0 = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2); k1 = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2); return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    return f
def s_boite(c, d, R=None, r=0.0):
    def f(X, Y, Z):
        x, y, z = loc(X, Y, Z, c, R); a = np.abs(x) - d[0] / 2 + r; b = np.abs(y) - d[1] / 2 + r; e = np.abs(z) - d[2] / 2 + r
        return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2 + np.maximum(e, 0) ** 2) + np.minimum(np.maximum(np.maximum(a, b), e), 0) - r
    return f
def s_cap(a, b, ra, rb=None, plat=None):
    """Cône arrondi a-b ; plat = (axe, facteur) aplatit la section."""
    a, b = np.asarray(a, float), np.asarray(b, float); rb = ra if rb is None else rb; ab = b - a; L = ab @ ab + 1e-9
    def f(X, Y, Z):
        x, y, z = X - a[0], Y - a[1], Z - a[2]; t = np.clip((x * ab[0] + y * ab[1] + z * ab[2]) / L, 0, 1); x, y, z = x - t * ab[0], y - t * ab[1], z - t * ab[2]
        if plat is not None:
            n, k = plat; e = x * n[0] + y * n[1] + z * n[2]; g = (1 / k - 1) * e; x, y, z = x + g * n[0], y + g * n[1], z + g * n[2]
            return (np.sqrt(x * x + y * y + z * z) - (ra + (rb - ra) * t)) * min(1, k * 1.3)
        return np.sqrt(x * x + y * y + z * z) - (ra + (rb - ra) * t)
    return f
def s_cyl(c, r, h, R=None, r2=None):
    def f(X, Y, Z):
        x, y, z = loc(X, Y, Z, c, R); rr = r if r2 is None else r + (r2 - r) * np.clip(z / h + .5, 0, 1); a = np.sqrt(x * x + y * y) - rr; b = np.abs(z) - h / 2
        return np.minimum(np.maximum(a, b), 0) + np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2)
    return f
def s_tore(c, R0, r, R=None):
    def f(X, Y, Z): x, y, z = loc(X, Y, Z, c, R); return np.sqrt((np.sqrt(x * x + y * y) - R0) ** 2 + z * z) - r
    return f
def s_plan(p, n): n = nor(n); return lambda X, Y, Z: (X - p[0]) * n[0] + (Y - p[1]) * n[1] + (Z - p[2]) * n[2]
def bornes_cap(a, b, r): a, b = np.asarray(a, float), np.asarray(b, float); return np.minimum(a, b) - r, np.maximum(a, b) + r

class Champ:
    """Grille de distances signées avec matière par voxel."""
    def __init__(s, bas, haut, pas, mat=ROCHE):
        s.o = np.asarray(bas, float); s.pas = pas; s.n = np.ceil((np.asarray(haut, float) - s.o) / pas).astype(int) + 1
        s.v = np.full(s.n, 9.0, F32); s.m = np.full(s.n, mat, np.uint8)
    def zone(s, bas=None, haut=None):
        i = np.zeros(3, int) if bas is None else np.clip(np.floor((np.asarray(bas) - s.o) / s.pas).astype(int), 0, s.n); j = s.n if haut is None else np.clip(np.ceil((np.asarray(haut) - s.o) / s.pas).astype(int) + 1, 0, s.n)
        sl = tuple(slice(a, max(a, b)) for a, b in zip(i, j)); ax = [(np.arange(q.start, q.stop) * s.pas + s.o[k]).astype(F32) for k, q in enumerate(sl)]
        return sl, (ax[0][:, None, None], ax[1][None, :, None], ax[2][None, None, :])
    def plus(s, f, bas=None, haut=None, k=0.0, mat=None):
        sl, X = s.zone(bas, haut); w = s.v[sl]
        if not w.size: return s
        b = np.broadcast_to(f(*X), w.shape).astype(F32)
        if mat is not None: s.m[sl] = np.where(b < w, mat, s.m[sl])
        if k: h = np.clip(.5 + .5 * (w - b) / k, 0, 1); s.v[sl] = w + (b - w) * h - k * h * (1 - h)
        else: s.v[sl] = np.minimum(w, b)
        return s
    def cap(s, a, b, ra, rb=None, k=0.0, mat=None, plat=None):
        m = max(ra, rb or ra) + max(k * 1.5, .1) + s.pas * 2; lo, hi = bornes_cap(a, b, m); return s.plus(s_cap(a, b, ra, rb, plat), lo, hi, k, mat)
    def ell(s, c, r, R=None, k=0.0, mat=None): m = max(r) + max(k * 1.5, .1) + s.pas * 2; return s.plus(s_ell(c, r, R), A(*c) - m, A(*c) + m, k, mat)
    def chaine(s, P, R, k=0.0, mat=None, plat=None):
        for i in range(len(P) - 1): s.cap(P[i], P[i + 1], R[i], R[i + 1], k, mat, plat)
        return s
    def moins(s, f, bas=None, haut=None, k=0.0, mat=None):
        sl, X = s.zone(bas, haut); w = s.v[sl]
        if not w.size: return s
        b = -np.broadcast_to(f(*X), w.shape).astype(F32)
        if mat is not None: s.m[sl] = np.where((b > w - s.pas * 1.5) & (w < s.pas), mat, s.m[sl])
        if k: h = np.clip(.5 - .5 * (w - b) / k, 0, 1); s.v[sl] = w + (b - w) * h + k * h * (1 - h)
        else: s.v[sl] = np.maximum(w, b)
        return s
    def creuse(s, a, b, ra, rb=None, k=0.0, mat=None): m = max(ra, rb or ra) + k * 1.5 + s.pas * 3; lo, hi = bornes_cap(a, b, m); return s.moins(s_cap(a, b, ra, rb), lo, hi, k, mat)
    def et(s, f, k=0.0, mat=None): return s.moins(lambda X, Y, Z: -f(X, Y, Z), None, None, k, mat)
    def bosse(s, f, bas=None, haut=None): sl, X = s.zone(bas, haut); s.v[sl] += np.broadcast_to(f(*X), s.v[sl].shape).astype(F32); return s
    def peint(s, f, mat, bas=None, haut=None): sl, X = s.zone(bas, haut); s.m[sl] = np.where(np.broadcast_to(f(*X), s.m[sl].shape), mat, s.m[sl]); return s
    def maille(s, cible, garde=.02, angle=50, us=1.0, sans_bas=None):
        s.v[0], s.v[-1] = 1, 1; s.v[:, 0], s.v[:, -1] = 1, 1; s.v[:, :, 0], s.v[:, :, -1] = 1, 1
        l, n = label(s.v < 0)
        if n > 1: c = np.bincount(l.ravel()); c[0] = 0; petit = c < c.max() * garde; petit[0] = False; s.v[petit[l]] = s.pas * .5
        p, t, _, _ = marching_cubes(s.v, 0.0, spacing=(s.pas,) * 3); p = p + s.o
        if (np.cross(p[t[:, 0]], p[t[:, 1]]) * p[t[:, 2]]).sum() < 0: t = t[:, ::-1]
        p, t = allege(p, t, cible, sans_bas); c = p[t].mean(1); n = nor(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]))
        i = np.clip(np.round((c - n * s.pas * .7 - s.o) / s.pas).astype(int), 0, s.n - 1); return Piece(p, t, s.m[i[:, 0], i[:, 1], i[:, 2]], angle=angle, us=us)

def allege(p, t, cible, sans_bas=None):
    if sans_bas is not None:  # retire les faces enterrées, jamais vues
        c = p[t].mean(1); t = t[c[:, 2] > sans_bas]; u, i = np.unique(t, return_inverse=True); p = p[u]; t = i.reshape(-1, 3)
    if len(t) <= cible: return p, t
    m = bpy.data.meshes.new("m"); m.from_pydata(p.tolist(), [], t.tolist()); o = bpy.data.objects.new("o", m); bpy.context.scene.collection.objects.link(o)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = cible / len(t) * .998; d.use_collapse_triangulate = True
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); e = ev.to_mesh(); e.calc_loop_triangles()
    q = np.empty(len(e.vertices) * 3); e.vertices.foreach_get("co", q); i = np.empty(len(e.loop_triangles) * 3, np.int32); e.loop_triangles.foreach_get("vertices", i)
    ev.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(m); return q.reshape(-1, 3), i.reshape(-1, 3).astype(int)

# ---------------------------------------------------------------- morceaux de maillage
class Piece:
    def __init__(s, V, F, c, uv=None, angle=35, us=1.0, per=None):
        s.V = np.asarray(V, float).reshape(-1, 3); s.F = np.asarray(F, int).reshape(-1, 3); s.c = np.broadcast_to(np.asarray(c, int), (len(s.F),)).copy(); s.uv = uv; s.angle = angle; s.us = us; s.per = per; s.dec = np.zeros(3); s.ao = 0.0
    def bouge(s, R=None, t=(0, 0, 0), e=1.0):
        s.V = s.V * e
        if R is not None: s.V = s.V @ np.asarray(R).T
        s.V = s.V + np.asarray(t, float); return s
    def copie(s): import copy; return copy.deepcopy(s)
    def vire(s, f):
        """Supprime les faces dont le centre vérifie f(c, n)."""
        c = s.V[s.F].mean(1); n = nor(np.cross(s.V[s.F[:, 1]] - s.V[s.F[:, 0]], s.V[s.F[:, 2]] - s.V[s.F[:, 0]])); k = ~f(c, n); s.F = s.F[k]; s.c = s.c[k]
        if s.uv is not None: s.uv = s.uv[k]
        return s
def fonds(p, z=.02): return p.vire(lambda c, n: (c[:, 2] < z) & (n[:, 2] < -.6))

def bloc(c, d, R=None, seed=0, couche=LISSE, eclats=4, usure=.10, biais=2.0, dec=True, us=1.0, trapeze=0.0):
    """Pierre taillée usée : intersection de demi-espaces légèrement faussés, arêtes et coins cassés."""
    r = np.random.default_rng(int(seed + 17) & 0xffffffff); d = np.asarray(d, float); h = d / 2; H = []; m = d.min()
    for i in range(3):
        for sg in (-1, 1):
            n = np.zeros(3); n[i] = sg; n += r.normal(0, math.radians(biais), 3) * (np.arange(3) != i)
            if trapeze and i == 0: n[2] += trapeze
            n /= np.linalg.norm(n); H.append([*n, -h[i] * r.uniform(.965, 1.0)])
    for k in range(eclats):  # arêtes puis coins
        q = r.choice([-1, 1], 3).astype(float)
        if r.random() < .6: q[r.integers(3)] *= .0
        q *= r.uniform(.5, 1.3, 3)
        if np.abs(q).sum() < .4: continue
        n = q / np.linalg.norm(q); s = np.abs(n * h).sum(); H.append([*n, -(s - m * usure * r.uniform(.5, 2.4))])
    try: P = HalfspaceIntersection(np.array(H), np.zeros(3)).intersections
    except Exception: P = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * h
    P = P[np.isfinite(P).all(1)]; q = []
    for p in P:
        if all(np.linalg.norm(p - o) > m * .035 for o in q): q.append(p)
    P = np.array(q); hu = ConvexHull(P); T = hu.simplices.copy(); n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); s = (n * hu.equations[:, :3]).sum(1) < 0; T[s] = T[s][:, ::-1]
    o = Piece(P, T, couche, angle=28, us=us); o.dec = r.random(3) * 7 if dec else np.zeros(3); o.bouge(R, c); return o

def eclat(c, r0, seed=0, couche=ROCHE, n=9, plat=(1, 1, 1), R=None, us=1.0):
    r = np.random.default_rng(int(seed + 91) & 0xffffffff); N = nor(r.normal(size=(n, 3))); H = [[*q, -r.uniform(.6, 1.0)] for q in N] + [[*q, -1.0] for q in np.concatenate([np.eye(3), -np.eye(3)])]
    P = HalfspaceIntersection(np.array(H), np.zeros(3)).intersections; q = []
    for p in P:
        if all(np.linalg.norm(p - o) > .14 for o in q): q.append(p)
    P = np.array(q) * r0 * np.asarray(plat); hu = ConvexHull(P); T = hu.simplices.copy(); m = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); s = (m * hu.equations[:, :3]).sum(1) < 0; T[s] = T[s][:, ::-1]
    o = Piece(P, T, couche, angle=30, us=us); o.dec = r.random(3) * 7; return o.bouge(euler(*r.uniform(0, 360, 3)) if R is None else R, c)

def tube(P, R, n=6, couche=ECORCE, bosse=.12, fin="pointe", debut="ouvert", seed=0, angle=60, plat=None, haut=(0, 0, 1), us=1.0, per=None, casse=1.0, tors=0.0):
    """Tube le long de P ; UV cylindriques, tours entiers dès que la circonférence le permet."""
    r = np.random.default_rng(int(seed + 5) & 0xffffffff); P = np.asarray(P, float); k = len(P); R = np.broadcast_to(np.asarray(R, float), (k,)); T = nor(np.gradient(P, axis=0)); a, b, _ = repere(T[0], haut); V = []; per = per or PER[couche]
    g = 1 + r.normal(0, bosse, n)
    for i in range(k):
        if i:
            w = np.cross(T[i - 1], T[i]); s = np.linalg.norm(w)
            if s > 1e-6: w /= s; an = math.atan2(s, T[i - 1] @ T[i]); a = a * math.cos(an) + np.cross(w, a) * math.sin(an) + w * (w @ a) * (1 - math.cos(an))
            a = nor(a - T[i] * (a @ T[i])); b = np.cross(T[i], a)
        th = np.arange(n) / n * 2 * np.pi + tors * i; q = R[i] * g * (1 + r.normal(0, bosse * .6, n)); g = 1 + (g - 1) * .8 + r.normal(0, bosse * .4, n)
        e = np.ones(2) if plat is None else np.asarray(plat); V.append(P[i] + (np.cos(th) * q * e[0])[:, None] * a + (np.sin(th) * q * e[1])[:, None] * b)
    V = np.array(V); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]) / per + r.random(); circ = 2 * np.pi * R.mean() / per; tr = max(1, round(circ)) if circ > .6 else circ; F, UV = [], []; u0 = r.random()
    if fin == "casse": V[-1] += T[-1] * (r.random(n)[:, None] * 2.2 - .4) * R[-1] * casse
    if debut == "casse": V[0] -= T[0] * (r.random(n)[:, None] * 2.2 - .4) * R[0] * casse
    fp = fin == "pointe"; W = V[:-1].reshape(-1, 3) if fp else V.reshape(-1, 3); kk = k - 1 if fp else k; idx = lambda i, j: i * n + j % n
    for i in range(kk - 1):
        for j in range(n):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; uv = [(u0 + y / n * tr, L[x]) for x, y in q]; v = [idx(*x) for x in q]
            if (i + j) % 2: F += [[v[0], v[1], v[2]], [v[0], v[2], v[3]]]; UV += [[uv[0], uv[1], uv[2]], [uv[0], uv[2], uv[3]]]
            else: F += [[v[0], v[1], v[3]], [v[1], v[2], v[3]]]; UV += [[uv[0], uv[1], uv[3]], [uv[1], uv[2], uv[3]]]
    W = list(W)
    def ferme(i, sens, pt):
        W.append(pt); z = len(W) - 1
        for j in range(n):
            v = [idx(i, j), idx(i, j + 1), z]; uv = [(u0 + j / n * tr, L[i]), (u0 + (j + 1) / n * tr, L[i]), (u0 + (j + .5) / n * tr, L[i] + sens * R[i] / per)]
            F.append(v if sens > 0 else v[::-1]); UV.append(uv if sens > 0 else uv[::-1])
    if fp: ferme(kk - 1, 1, P[-1])
    elif fin != "ouvert": ferme(k - 1, 1, P[-1] + T[-1] * R[-1] * (.15 if fin == "plat" else (.45 if fin == "rond" else -.25)))
    if debut != "ouvert": ferme(0, -1, P[0] - T[0] * R[0] * (.15 if debut == "plat" else (.45 if debut == "rond" else (1.0 if debut == "pointe" else -.25))))
    return Piece(np.array(W), F, couche, np.array(UV), angle, us, per)

def planche(a, b, larg, ep, haut=(0, 0, 1), couche=BOIS, seg=2, casse=(0, 0), seed=0, voile=.02, us=1.0, courbe=None, effile=(1, 1), jeu=.05):
    """Pièce de bois sciée : largeur le long de a x haut, bouts en esquilles, fil dans le sens de la longueur."""
    r = np.random.default_rng(int(seed + 3) & 0xffffffff); a, b = np.asarray(a, float), np.asarray(b, float); t = nor(b - a); h = np.asarray(haut, float); h = nor(h - t * (h @ t)) if abs(t @ nor(h)) < .98 else repere(t)[0]; w = np.cross(t, h); L = np.linalg.norm(b - a); per = PER[couche]; V = []; off = r.random(2) * 5
    for i in range(seg + 1):
        x = i / seg; c = a + (b - a) * x + h * r.normal(0, voile) * (0 < i < seg) + w * r.normal(0, voile) * (0 < i < seg)
        if courbe is not None: c = c + np.asarray(courbe) * 4 * x * (1 - x)
        e = effile[0] + (effile[1] - effile[0]) * x; q = []
        for sw, sh in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = c + w * sw * larg / 2 * e * (1 + r.normal(0, jeu)) + h * sh * ep / 2 * e * (1 + r.normal(0, jeu))
            if i == 0 and casse[0]: p -= t * r.uniform(-.3, 1) * casse[0]
            if i == seg and casse[1]: p += t * r.uniform(-.3, 1) * casse[1]
            q.append(p)
        V += q
    V = np.array(V); F, UV = [], []; ec = [larg, ep, larg, ep]; u = np.concatenate([[0], np.cumsum(ec)]) / per + off[0]; lz = lambda i: ((V[i] - a) @ t) / per + off[1]
    for i in range(seg):
        for j in range(4):
            q = [i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j]; uv = [(u[j], lz(q[0])), (u[j + 1], lz(q[1])), (u[j + 1], lz(q[2])), (u[j], lz(q[3]))]; F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]; UV += [[uv[0], uv[1], uv[2]], [uv[0], uv[2], uv[3]]]
    k = seg * 4; uc = lambda i: ((V[i] @ w) / per + off[0], (V[i] @ h) / per + off[1])
    for f in ([0, 2, 1], [0, 3, 2], [k, k + 1, k + 2], [k, k + 2, k + 3]): F.append(f); UV.append([uc(i) for i in f])
    return Piece(V, F, couche, np.array(UV), 30, us, per)

def ruban(P, N, larg, haut, couche=LISSE, enf=.03, us=.5, creux=None, ferme=False):
    """Relief gravé : bande à crête posée sur une surface (P points, N normales)."""
    P, N = np.asarray(P, float), nor(N); k = len(P); T = nor(np.roll(P, -1, 0) - np.roll(P, 1, 0)) if ferme else nor(np.gradient(P, axis=0)); W = nor(np.cross(N, T)); L = np.broadcast_to(larg, (k,)); H = np.broadcast_to(haut, (k,)); V = np.concatenate([P - W * L[:, None] / 2 - N * enf, P + N * H[:, None], P + W * L[:, None] / 2 - N * enf]); F = []
    for i in range(k if ferme else k - 1):
        j = (i + 1) % k
        for c in (0, 1): a, b = c * k, (c + 1) * k; F += [[a + i, b + i, b + j], [a + i, b + j, a + j]]
    p = Piece(V, F, couche, angle=30, us=us); p.ao = .42; n = np.cross(p.V[p.F[:, 1]] - p.V[p.F[:, 0]], p.V[p.F[:, 2]] - p.V[p.F[:, 0]]); g = np.concatenate([[N[f[0] % k]] for f in p.F])
    if (n * g).sum() < 0: p.F = p.F[:, ::-1]
    return p

def tour(prof, n=16, couche=FER, seed=0, bosse=.0, c=(0, 0, 0), R=None, angle=35, us=1.0, arc=(0, 360), per=None):
    """Révolution d'un profil [(rayon, z)] autour de z."""
    r = np.random.default_rng(int(seed) & 0xffffffff); prof = np.asarray(prof, float); k = len(prof); plein = arc[1] - arc[0] >= 360; m = n if plein else n + 1; th = np.radians(arc[0] + (arc[1] - arc[0]) * np.arange(m) / n); g = 1 + r.normal(0, bosse, (k, m)); per = per or PER[couche]
    V = np.stack([prof[:, 0, None] * np.cos(th) * g, prof[:, 0, None] * np.sin(th) * g, np.repeat(prof[:, 1, None], m, 1) + r.normal(0, bosse * .3, (k, m))], -1).reshape(-1, 3); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))]) / per; circ = 2 * np.pi * prof[:, 0].max() / per; tr = max(1, round(circ)); F, UV = [], []
    for i in range(k - 1):
        for j in range(n):
            q = [i * m + j, i * m + (j + 1) % m, i * m + m + (j + 1) % m, i * m + m + j]; uv = [(j / n * tr, L[i]), ((j + 1) / n * tr, L[i]), ((j + 1) / n * tr, L[i + 1]), (j / n * tr, L[i + 1])]
            for f in ((0, 1, 2), (0, 2, 3)):
                t = [q[x] for x in f]
                if len({tuple(np.round(V[x], 5)) for x in t}) == 3: F.append(t); UV.append([uv[x] for x in f])
    p = Piece(V, F, couche, np.array(UV), angle, us, per); return p.bouge(R, c)

# ---------------------------------------------------------------- finition
def normales(V, F, angle):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); u = nor(n); cf = np.repeat(np.arange(len(F)), 3); cv = F.reshape(-1); o = np.argsort(cv, kind="stable"); s = np.bincount(cv, minlength=len(V)); st = np.concatenate([[0], np.cumsum(s)[:-1]])
    rep = s[cv]; I = np.repeat(np.arange(len(cv)), rep); dec = np.arange(len(I)) - np.repeat(np.concatenate([[0], np.cumsum(rep)[:-1]]), rep); J = o[np.repeat(st[cv], rep) + dec]
    ok = (u[cf[I]] * u[cf[J]]).sum(1) > np.cos(np.radians(np.asarray(angle)[cf[I]])); N = np.zeros((len(cv), 3))
    # pondération par l'angle au sommet et l'aire
    P = V[F]; e1 = nor(np.roll(P, -1, 1) - P); e2 = nor(np.roll(P, 1, 1) - P); an = np.arccos(np.clip((e1 * e2).sum(-1), -1, 1)).reshape(-1); w = an * np.sqrt(np.linalg.norm(n, axis=1))[cf]
    np.add.at(N, I[ok], (u[cf[J]] * w[J][:, None])[ok]); return nor(N).reshape(-1, 3, 3)

def projete(V, F, c, per, dec):
    n = nor(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); m = n.copy()
    for _ in range(3):  # lisse le choix de l'axe pour garder de grandes plages sans couture
        S = np.zeros_like(V); np.add.at(S, F.reshape(-1), np.repeat(m, 3, 0)); m = nor(S[F].sum(1) + m)
    a = np.abs(m); ax = np.argmax(a * [1.0, 1.02, .92], 1); g = np.abs(n[np.arange(len(n)), ax]); ax = np.where(g < .2, np.argmax(np.abs(n), 1), ax); P = V[F] + dec; uv = np.zeros((len(F), 3, 2)); s = np.sign(m[np.arange(len(m)), ax]); s[s == 0] = 1
    for i, (p, q) in enumerate(((1, 2), (0, 2), (0, 1))):
        k = ax == i; sg = (s if i == 0 else (-s if i == 1 else s))[k][:, None]; uv[k, :, 0] = P[k][:, :, p] * sg; uv[k, :, 1] = P[k][:, :, q]
    return uv / per[:, None, None]

def occlusion(V, F, N, sol=True, portee=None, n=44):
    b = BVHTree.FromPolygons(V.tolist(), F.tolist(), all_triangles=True); D = portee or float(np.clip(np.ptp(V, 0).max() * .3, .5, 7)); i = np.arange(n) + .5; ph = np.pi * (1 + 5 ** .5) * i; z = np.sqrt(1 - i / n); H = np.stack([np.cos(ph) * np.sqrt(i / n), np.sin(ph) * np.sqrt(i / n), z], -1); out = np.zeros(len(V)); eps = max(.004, D * .003)
    for k in range(len(V)):
        a, c, t = repere(N[k]); W = H[:, :1] * a + H[:, 1:2] * c + H[:, 2:] * t; p = V[k] + N[k] * eps; o = 0.0; P = Vector(p)
        for w in W:
            h = b.ray_cast(P, Vector(w), D)[3]
            if sol and w[2] < -.02:
                g = max(p[2], .01) / -w[2]
                if h is None or g < h: h = g if g < D else h
            if h is not None: o += (1 - h / D) ** .7
        out[k] = 1 - o / n
    return np.clip(out, 0, 1)

def finit(nom, pieces, sol=True, us=.5, col=(), pv=0, metal=False, brise="", portee=None, budget=None, ao_min=.12, mousse=True):
    """Assemble, déplie, cuit et range l'élément dans le cache."""
    V, F, C, UV, AN, US, AO = [], [], [], [], [], [], []; k = 0
    for p in pieces:
        if not len(p.F): continue
        ar = np.linalg.norm(np.cross(p.V[p.F[:, 1]] - p.V[p.F[:, 0]], p.V[p.F[:, 2]] - p.V[p.F[:, 0]]), axis=1); g = ar > 1e-8; f = p.F[g]; c = p.c[g]
        per = np.full(len(f), p.per, float) if p.per else np.array(PER, float)[c]
        uv = projete(p.V, f, c, per, p.dec) if p.uv is None else np.asarray(p.uv)[g]
        ut = np.unique(f); q, inv = np.unique(np.round(p.V[ut], 4), axis=0, return_inverse=True); f = inv.reshape(-1)[np.searchsorted(ut, f)]; ok = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2]); V.append(q); F.append(f[ok] + k); C.append(c[ok]); UV.append(uv[ok]); AN.append(np.full(ok.sum(), p.angle, float)); US.append(np.full(len(q), p.us)); AO.append(np.full(len(q), p.ao)); k += len(q)
    V, F, C, UV, AN, US = map(np.concatenate, (V, F, C, UV, AN, US)); N = normales(V, F, AN); Nv = np.zeros_like(V); np.add.at(Nv, F.reshape(-1), N.reshape(-1, 3)); Nv = nor(Nv)
    ao = occlusion(V, F, Nv, sol, portee); ao = np.maximum(np.clip(ao ** 1.15 * 1.05, ao_min, 1), np.concatenate(AO))
    b = np.clip(.42 + .55 * fbm(V[:, 0], V[:, 1], V[:, 2], .45, 3) + .35 * np.clip(Nv[:, 2], -.6, 1) + (.35 * np.exp(-np.clip(V[:, 2], 0, 99) / 1.2) if sol else 0), 0, 1) * us * US
    col = [dict(t=x["t"], c=[round(float(v), 3) for v in x["c"]], d=[round(float(v), 3) for v in x["d"]], ry=round(float(x.get("ry", 0)), 2)) for x in col]
    np.savez_compressed(f"{CACHE}/{nom}.npz", V=V.astype(F32), F=F.astype(np.int32), N=N.astype(F32), UV=UV.astype(F32), C=C.astype(np.uint8), R=ao.astype(F32), B=np.clip(b, 0, 1).astype(F32))
    d = np.ptp(V, 0); json.dump(dict(tris=len(F), taille=[round(float(d[0]), 2), round(float(d[2]), 2), round(float(d[1]), 2)], col=col, pv=pv, metal=metal, brise=brise), open(f"{CACHE}/{nom}.json", "w")); a, bb = V.min(0), V.max(0)
    print(f"{nom:22s} {len(F):5d}{'/' + str(budget) if budget else ''}{' !!' if budget and len(F) > budget else ''} dim {d.round(1)} bas {a.round(1)} col {len(col)} ao {ao.mean():.2f}", flush=True)

# collisions, données en repère Blender, écrites en repère Godot
def cb(c, d, rz=0): return dict(t="boite", c=[c[0], c[2], -c[1]], d=[d[0], d[2], d[1]], ry=rz)
def cc(c, r, h): return dict(t="cyl", c=[c[0], c[2], -c[1]], d=[r, h], ry=0)

GENS = {}
def element(f): GENS[f.__name__] = f; return f
def lance(args):
    import time
    for n, f in GENS.items():
        if args and not any(n == a or (a.endswith("*") and n.startswith(a[:-1])) for a in args): continue
        t = time.time(); f(); print(f"   {n} {time.time() - t:.1f} s", flush=True)
