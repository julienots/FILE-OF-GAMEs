"""Atelier : maillages, peinture en 3D dans l'espace uv, cuisson haute -> basse définition, planches, export glb.
D'après l'atelier d'« Iskar » (même auteur), réécrit : normales cuites du modèle sculpté, tangentes écrites, occlusion lancée par texel."""
import os, sys, math, json, struct, numpy as np
os.environ.setdefault("NUMBA_NUM_THREADS", "2")
import numba as nb
from PIL import Image
sys.path.append(os.environ.get("PYLIB", "/tmp/claude-0/s/447737256512/scratchpad/pylib"))
from base import *
Image.MAX_IMAGE_PIXELS = None; PBR = NPM + "/aframe-enviropacks/package/asset/"
def sm(a, b, x): t = np.clip((np.asarray(x, np.float32) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def norm(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def lin(a): a = np.asarray(a, np.float32); return np.where(a <= .04045, a / 12.92, ((np.maximum(a, 0) + .055) / 1.055) ** 2.4).astype(np.float32)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * np.maximum(x, 1e-9) ** (1 / 2.4) - .055)
def rgb(h): return lin([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
_im = {}
def image(f, mode="RGB", size=None, lineaire=True):
    """Image retournée (v vers le haut), en linéaire."""
    k = (f, mode, size, lineaire)
    if k not in _im:
        i = Image.open(f).convert(mode); i = i.resize((size, size), Image.LANCZOS) if size else i; a = np.asarray(i, np.float32)[::-1] / 255
        if lineaire and a.ndim == 3: a = np.concatenate([lin(a[..., :3]), a[..., 3:]], -1)
        _im[k] = a
    return _im[k]
# --- Bruit -------------------------------------------------------------------------------------------------------------
@nb.njit(parallel=True, fastmath=True, cache=True)
def _bruit(P, f, g, o):
    for a in nb.prange(P.shape[0]):
        i = np.empty(3, np.int64); t = np.empty(3)
        for k in range(3): q = P[a, k] * f; b = math.floor(q); i[k] = b; z = q - b; t[k] = z * z * z * (z * (z * 6 - 15) + 10)
        s = 0.
        for c in range(8):
            d0, d1, d2 = c & 1, c >> 1 & 1, c >> 2; h = nb.uint32((i[0] + d0) * 374761393 + (i[1] + d1) * 668265263 + (i[2] + d2) * 2147483647 + g * 1274126177); h = nb.uint32((h ^ (h >> 13)) * 1274126177); h = (h ^ (h >> 16)) & 0xffff
            s += h / 65535. * (t[0] if d0 else 1 - t[0]) * (t[1] if d1 else 1 - t[1]) * (t[2] if d2 else 1 - t[2])
        o[a] = s
def bruit(P, f, g=0): q = np.ascontiguousarray(P, np.float32); o = np.empty(q.size // 3, np.float32); _bruit(q.reshape(-1, 3), float(f), int(g), o); return o.reshape(q.shape[:-1])
def fbm(P, f, n=4, g=0): return sum(bruit(P, f * 2.03 ** i, g + 17 * i) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))
def crete(P, f, n=4, g=0): return sum((1 - 2 * np.abs(bruit(P, f * 2.03 ** i, g + 17 * i) - .5)) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))
# --- Maillage ------------------------------------------------------------------------------------------------------------
class Piece:
    def __init__(s, nom, V, T, UV, W, peint=None, tris=None, R=1024, texel=1., alpha=False, groupe="corps", deux=False):
        s.nom, s.V, s.T, s.UV, s.W = nom, np.array(V, float), np.array(T, int).reshape(-1, 3), np.array(UV, float).reshape(-1, 3, 2), np.array(W, float); s.peint, s.tris, s.R, s.texel, s.alpha, s.groupe, s.deux = peint, tris, R, texel, alpha, groupe, deux; s.d = None; s.N = None; s.dens = None; s.sym = False; s.maitre = None
    def compacte(s):
        u, inv = np.unique(s.T, return_inverse=True); s.T = inv.reshape(-1, 3); s.V, s.W = s.V[u], s.W[u]
        for k in ("N", "d", "dens"):
            if getattr(s, k) is not None: setattr(s, k, getattr(s, k)[u])
        return s
MIROIR = np.array([BI[n[:-1] + {"l": "r", "r": "l"}[n[-1]]] if n[-2:] in ("_l", "_r") else i for i, n in enumerate(BONES)])
def gauche(p): z = (p.V[p.T][..., 0].mean(1) > 0) & (p.V[p.T][..., 0].min(1) > -1e-4); p.T, p.UV = p.T[z], p.UV[z]; p.sym = True; return p.compacte()
def miroir(p):
    """Double une moitié gauche : même image des deux côtés, deux fois plus fine."""
    n = len(p.V); k = len(p.T); p.V = np.concatenate([p.V, p.V * [-1, 1, 1]]); p.T = np.concatenate([p.T, p.T[:, ::-1] + n]); p.UV = np.concatenate([p.UV, p.UV[:, ::-1]]); p.W = np.concatenate([p.W, p.W[:, MIROIR]]); p.N = None if p.N is None else np.concatenate([p.N, p.N * [-1, 1, 1]]); p.demi = k; return p
def poids_un(n, os_): W = np.zeros((n, len(BONES))); W[:, BI[os_]] = 1; return W
def _soude(V): return np.unique(np.round(V, 5), axis=0, return_inverse=True)[1].ravel()
def normales(V, T):
    """Normales lisses, continues par-dessus les coutures."""
    inv = _soude(V); n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N = np.zeros((inv.max() + 1, 3))
    e = [norm(V[T[:, (i + 1) % 3]] - V[T[:, i]]) for i in range(3)]
    for i in range(3): a = np.arccos(np.clip(-(e[i] * e[i - 1]).sum(1), -1, 1)); np.add.at(N, inv[T[:, i]], norm(n) * a[:, None]) # pondérées par l'angle
    return norm(N)[inv]
def subdivise(p, n=1):
    for _ in range(n):
        N = normales(p.V, p.T); T, V, W = p.T, p.V, p.W; e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); inv = inv.ravel(); k = len(T); a, b = V[u[:, 0]], V[u[:, 1]]; m = (a + b) / 2
        pa = m - ((m - a) * N[u[:, 0]]).sum(1, keepdims=True) * N[u[:, 0]]; pb = m - ((m - b) * N[u[:, 1]]).sum(1, keepdims=True) * N[u[:, 1]]; m = m * .25 + (pa + pb) * .375; q = len(V); ab, bc, ca = q + inv[:k], q + inv[k:2 * k], q + inv[2 * k:]; U = p.UV; uab, ubc, uca = (U[:, 0] + U[:, 1]) / 2, (U[:, 1] + U[:, 2]) / 2, (U[:, 2] + U[:, 0]) / 2
        p.T = np.concatenate([np.stack(x, 1) for x in ((T[:, 0], ab, ca), (ab, T[:, 1], bc), (ca, bc, T[:, 2]), (ab, bc, ca))]); p.UV = np.concatenate([np.stack(x, 1) for x in ((U[:, 0], uab, uca), (uab, U[:, 1], ubc), (uca, ubc, U[:, 2]), (uab, ubc, uca))]); p.V = np.concatenate([V, m]); p.W = np.concatenate([W, (W[u[:, 0]] + W[u[:, 1]]) / 2])
        for c in ("d", "dens"):
            z = getattr(p, c)
            if z is not None: setattr(p, c, np.concatenate([z, (z[u[:, 0]] + z[u[:, 1]]) / 2]))
        p.N = None
    return p
def coupe(p, d, jeter=True):
    """Coupe net le long de d = 0 (garde d < 0 si jeter) ; renvoie d aux nouveaux sommets."""
    V, W = list(p.V), list(p.W); D = list(d); m = {}; T, U = [], []
    s = np.asarray(d)[p.T] < 0; plein = s.all(1) | (~s.any(1) & (not jeter)); T0, U0 = p.T[plein], p.UV[plein]
    for t, u, q in zip(p.T[~plein], p.UV[~plein], s[~plein]):
        if not q.any(): continue
        A, B = [], []
        for i in range(3):
            j = (i + 1) % 3; (A if q[i] else B).append((t[i], u[i]))
            if q[i] != q[j]:
                k = (min(t[i], t[j]), max(t[i], t[j])); x = D[t[i]] / (D[t[i]] - D[t[j]])
                if k not in m: m[k] = len(V); V.append(V[t[i]] * (1 - x) + V[t[j]] * x); W.append(W[t[i]] * (1 - x) + W[t[j]] * x); D.append(0.)
                v = (m[k], u[i] * (1 - x) + u[j] * x); A.append(v); B.append(v)
        for L in ((A,) if jeter else (A, B)):
            for k in range(1, len(L) - 1): T.append((L[0][0], L[k][0], L[k + 1][0])); U.append((L[0][1], L[k][1], L[k + 1][1]))
    p.V, p.W = np.array(V), np.array(W); p.N = p.dens = None; p.d = np.array(D); p.T = np.concatenate([T0, np.array(T, int).reshape(-1, 3)]); p.UV = np.concatenate([U0, np.array(U, float).reshape(-1, 3, 2)]); p.compacte(); return p.d
def lisse(V, T, n, f=.5, fixe=None):
    inv = _soude(V); k = inv.max() + 1; e = np.unique(np.sort(np.concatenate([inv[T[:, [0, 1]]], inv[T[:, [1, 2]]], inv[T[:, [2, 0]]]]), 1), axis=0); e = e[e[:, 0] != e[:, 1]]; X = np.zeros((k, 3)); X[inv] = V; c = np.bincount(e.ravel(), minlength=k)[:, None]; w = np.full((k, 1), f)
    if fixe is not None: g = np.zeros(k); g[inv] = fixe; w = f * (1 - g[:, None])
    import scipy.sparse as sp
    A = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (k, k)).tocsr()
    for _ in range(n): X = X + w * (A @ X / np.maximum(c, 1) - X)
    return X[inv]
def mls(V, T, sigma, tours=3, k=160):
    """Lissage par plans moyens locaux, insensible à la densité du maillage : gomme les petits reliefs sans rétrécir."""
    from scipy.spatial import cKDTree
    V = V.copy(); a = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1) / 6; A = np.zeros(len(V)); [np.add.at(A, T[:, i], a) for i in range(3)]; u = np.unique(T)
    for _ in range(tours):
        N = normales(V, T); t = cKDTree(V[u]); d, j = t.query(V[u], k); j = u[j]; w = np.exp(-(d / sigma) ** 2) * A[j] * np.clip((N[j] * N[u][:, None]).sum(-1), 0, 1); w /= np.maximum(w.sum(1, keepdims=True), 1e-12); c = (V[j] * w[..., None]).sum(1); n = norm((N[j] * w[..., None]).sum(1)); V[u] -= ((V[u] - c) * n).sum(1, keepdims=True) * n
    return V
def corps(b, garde, nom="peau", V=None, **k):
    """Partie du corps où garde(V) est vrai à chaque coin."""
    V = b.V if V is None else V; T, U = b.tris(garde=garde(V)); return Piece(nom, V, T, U, b.W, **k).compacte()
def plaque(b, nom, champ, ep=.010, biseau=.006, marge=.05, zone=None, sub=2, bosse=None, lissage=6, pose=.003, forme=None, V=None, **k):
    """Plaque taillée dans la forme du corps : champ(V) < 0, soulevée de ep, bord biseauté."""
    p = corps(b, lambda V: (champ(V) < marge) & (zone(V) if zone else True), nom, V, **k)
    subdivise(p, sub)
    if lissage: p.V = lisse(p.V, p.T, lissage)
    if forme: p.V = forme(p.V)
    d = coupe(p, champ(p.V)); d = coupe(p, d + biseau, False) - biseau; N = normales(p.V, p.T); h = pose + ep * sm(0, biseau, -d) ** .8 + (bosse(p.V) * sm(0, .02, -d) if bosse else 0); p.V = p.V + N * h[:, None]; p.d = d; return p
def bpy_():
    import bpy
    if not getattr(bpy_, "ok", 0): bpy.ops.wm.read_factory_settings(use_empty=True); bpy_.ok = 1
    return bpy
def allege(p, n):
    """Effondrement d'arêtes (Blender) ; uv et poids suivent. p.dens (0 à 1) : zones à préserver."""
    if n is None or len(p.T) <= n: return p
    bpy = bpy_(); me = bpy.data.meshes.new("t"); me.from_pydata(p.V.tolist(), [], p.T.tolist()); uv = me.uv_layers.new(name="u"); uv.data.foreach_set("uv", p.UV.reshape(-1)); ob = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(ob); act = np.nonzero(p.W.max(0) > .004)[0]
    for i in act:
        g = ob.vertex_groups.new(name=str(i))
        for v in np.nonzero(p.W[:, i] > .004)[0]: g.add([int(v)], float(p.W[v, i]), "REPLACE")
    if p.dens is not None:
        g = ob.vertex_groups.new(name="dens")
        for v, x in enumerate(p.dens): g.add([v], float(1 - .97 * x), "REPLACE")
    k = len(p.T)
    for essai in range(3):
        m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1., n / k); m.use_collapse_triangulate = True
        if p.dens is not None: m.vertex_group = "dens"; m.vertex_group_factor = 3.
        bpy.context.view_layer.objects.active = ob; bpy.ops.object.modifier_apply(modifier=m.name); k = len(ob.data.polygons)
        if k <= n * 1.04: break
    e = ob.data; V = np.empty(len(e.vertices) * 3); e.vertices.foreach_get("co", V); T = np.array([tuple(f.vertices) for f in e.polygons if len(f.vertices) == 3]); U = np.empty(len(e.loops) * 2); e.uv_layers[0].data.foreach_get("uv", U); W = np.zeros((len(e.vertices), len(BONES))); gi = {g.index: int(g.name) for g in ob.vertex_groups if g.name != "dens"}
    for v in e.vertices:
        for g in v.groups:
            if g.group in gi: W[v.index, gi[g.group]] = g.weight
    q = Piece(p.nom, V.reshape(-1, 3), T, U.reshape(-1, 3, 2), W / np.maximum(W.sum(1, keepdims=True), 1e-6), p.peint, p.tris, p.R, p.texel, p.alpha, p.groupe, p.deux); q.sym = p.sym; bpy.data.objects.remove(ob, do_unlink=True); bpy.data.meshes.remove(me)
    a = np.linalg.norm(np.cross(q.V[q.T[:, 1]] - q.V[q.T[:, 0]], q.V[q.T[:, 2]] - q.V[q.T[:, 0]]), axis=1); q.T, q.UV = q.T[a > 1e-10], q.UV[a > 1e-10]; return q.compacte()
# --- Formes engendrées ------------------------------------------------------------------------------------------------------
def repere(C, haut=(0, 0, 1)):
    """Repères sans torsion le long d'une ligne."""
    C = np.asarray(C, float); t = norm(np.gradient(C, axis=0)); a = np.asarray(haut, float); a = norm(a - t[0] * (a @ t[0])); A = [a]
    for i in range(1, len(C)): a = A[-1] - t[i] * (A[-1] @ t[i]); A.append(norm(a))
    A = np.array(A); return t, A, np.cross(t, A)
def grille(G, uv0=(0, 0), uv1=(1, 1), ferme=False):
    """Nappe (n, m, 3) -> V, T, UV. ferme : la seconde direction boucle (la couture garde ses deux uv)."""
    n, m = G.shape[:2]; V = G.reshape(-1, 3); i, j = np.meshgrid(np.arange(n - 1), np.arange(m if ferme else m - 1), indexing="ij"); i, j = i.ravel(), j.ravel(); k = m if ferme else m - 1; j2 = (j + 1) % m; a, b, c, d = i * m + j, i * m + j2, (i + 1) * m + j2, (i + 1) * m + j; T = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
    f = lambda i, j: np.stack([uv0[0] + (uv1[0] - uv0[0]) * j / k, uv0[1] + (uv1[1] - uv0[1]) * i / (n - 1)], -1); return V.copy(), T, np.concatenate([np.stack([f(i, j), f(i, j + 1), f(i + 1, j + 1)], 1), np.stack([f(i, j), f(i + 1, j + 1), f(i + 1, j)], 1)])
def tube(C, r, n=10, haut=(0, 0, 1), aplati=1., uv0=(0, 0), uv1=(1, 1), bouts=True, prof=None, tour=0.):
    """Tube le long de C ; r : rayon(s) ; aplati : épaisseur relative ; prof(angle, i) : profil."""
    C = np.asarray(C, float); r = np.broadcast_to(r, (len(C),)).astype(float); t, A, B = repere(C, haut); a = np.arange(n) / n * 2 * np.pi; G = np.empty((len(C), n, 3))
    for i in range(len(C)): q = a + tour * i; k = np.ones(n) if prof is None else np.array([prof(x, i) for x in a]); G[i] = C[i] + r[i] * k[:, None] * (np.cos(q)[:, None] * B[i] + np.sin(q)[:, None] * A[i] * (aplati if np.isscalar(aplati) else aplati[i]))
    V, T, U = grille(G, uv0, uv1, True)
    if bouts:
        for i, s in ((0, 1), (len(C) - 1, -1)):
            k = len(V); V = np.concatenate([V, C[i:i + 1] - s * t[i] * r[i] * .25]); L = i * n; T = np.concatenate([T, np.array([(L + (j + 1) % n, L + j, k) if s > 0 else (L + j, L + (j + 1) % n, k) for j in range(n)])]); y = uv0[1] if i == 0 else uv1[1]; dx = (uv1[0] - uv0[0]) / n; e = (uv1[1] - uv0[1]) * .01 * s; U = np.concatenate([U, np.array([((uv0[0] + (j + 1) * dx, y), (uv0[0] + j * dx, y), (uv0[0] + (j + .5) * dx, y + e)) if s > 0 else ((uv0[0] + j * dx, y), (uv0[0] + (j + 1) * dx, y), (uv0[0] + (j + .5) * dx, y + e)) for j in range(n)])])
    return V, T, U
def oriente(V, T, U, C=None):
    """Remet les triangles dehors (volume signé positif)."""
    c = V.mean(0) if C is None else C; v = np.einsum("ij,ij->i", V[T[:, 0]] - c, np.cross(V[T[:, 1]] - c, V[T[:, 2]] - c)).sum(); return (V, T, U) if v > 0 else (V, T[:, ::-1], U[:, ::-1])
def ensemble(L):
    """Réunit des (V, T, UV, W)."""
    o = 0; T = []
    for v, t, *_ in L: T.append(np.asarray(t) + o); o += len(v)
    return np.concatenate([x[0] for x in L]), np.concatenate(T), np.concatenate([x[2] for x in L]), np.concatenate([x[3] for x in L])
def cr(P, n):
    """Courbe de Catmull-Rom échantillonnée régulièrement."""
    P = np.asarray(P, float); Q = np.concatenate([2 * P[:1] - P[1:2], P, 2 * P[-1:] - P[-2:-1]]); O = []
    for i in range(1, len(Q) - 2):
        for u in np.linspace(0, 1, 24, endpoint=False): O.append(.5 * (2 * Q[i] + (Q[i + 1] - Q[i - 1]) * u + (2 * Q[i - 1] - 5 * Q[i] + 4 * Q[i + 1] - Q[i + 2]) * u * u + (3 * Q[i] - Q[i - 1] - 3 * Q[i + 1] + Q[i + 2]) * u ** 3))
    O.append(P[-1]); O = np.array(O); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(O, axis=0), axis=1))]; x = np.linspace(0, s[-1], n); return np.stack([np.interp(x, s, O[:, k]) for k in range(P.shape[1])], 1)
_arbre = {}
def poids_proches(b, V, k=6, garde=None):
    """Poids du corps lus au plus près."""
    from scipy.spatial import cKDTree
    i = np.arange(b.nb) if garde is None else np.nonzero(garde[:b.nb])[0]; d, j = cKDTree(b.V[i]).query(V, k); w = 1 / (d + 1e-3) ** 2; W = (b.W[i[j]] * w[..., None]).sum(1); return W / W.sum(1, keepdims=True)
# --- Rastérisation -------------------------------------------------------------------------------------------------------------
@nb.njit(cache=True, fastmath=True)
def _raster(T, U, A, R, O, C, marge):
    k = A.shape[1]
    for q in range(T.shape[0]):
        ax, ay, bx, by, cx, cy = U[q, 0, 0] * R - .5, U[q, 0, 1] * R - .5, U[q, 1, 0] * R - .5, U[q, 1, 1] * R - .5, U[q, 2, 0] * R - .5, U[q, 2, 1] * R - .5; de = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(de) < 1e-9: continue
        x0, x1 = max(0, int(math.floor(min(ax, bx, cx) - marge))), min(R - 1, int(math.ceil(max(ax, bx, cx) + marge))); y0, y1 = max(0, int(math.floor(min(ay, by, cy) - marge))), min(R - 1, int(math.ceil(max(ay, by, cy) + marge)))
        ha = abs(de) / max(1e-6, math.hypot(bx - cx, by - cy)); hb = abs(de) / max(1e-6, math.hypot(ax - cx, ay - cy)); hc = abs(de) / max(1e-6, math.hypot(ax - bx, ay - by))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                l0 = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / de; l1 = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / de; l2 = 1 - l0 - l1; m = min(l0 * ha, l1 * hb, l2 * hc)
                if m < -marge: continue
                s = 2 if m >= -.001 else 1
                if C[y, x] >= s: continue
                C[y, x] = s; l0, l1, l2 = max(l0, 0.), max(l1, 0.), max(l2, 0.); z = l0 + l1 + l2
                for i in range(k): O[y, x, i] = (l0 * A[T[q, 0], i] + l1 * A[T[q, 1], i] + l2 * A[T[q, 2], i]) / z
def raster(T, UV, A, R, marge=.75):
    """Attributs par sommet -> image ; C : 2 dans un triangle, 1 en bordure."""
    O = np.zeros((R, R, A.shape[1]), np.float32); C = np.zeros((R, R), np.uint8); _raster(T.astype(np.int64), UV.astype(np.float64), A.astype(np.float64), R, O, C, marge); return O, C
@nb.njit(cache=True)
def _etale(a, c, n):
    H, L, k = a.shape
    for _ in range(n):
        d = c.copy()
        for y in range(H):
            for x in range(L):
                if c[y, x]: continue
                m = 0
                for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                    v, u = y + dy, x + dx
                    if 0 <= v < H and 0 <= u < L and c[v, u]:
                        if m == 0: a[y, x] = a[v, u]
                        else: a[y, x] += a[v, u]
                        m += 1
                if m: a[y, x] /= m; d[y, x] = 1
        c = d
    return a, c
def etale(a, c, n=8): sq = a.ndim == 2; a = np.array(a[..., None] if sq else a, np.float32); a, _ = _etale(a, c.astype(np.uint8), n); return a[..., 0] if sq else a
# --- Peinture ---------------------------------------------------------------------------------------------------------------------
class Toile:
    """Calques peints point par point en 3D : couleur (linéaire), relief (m), rugosité, métal, masque (runes, fissures, yeux), opacité."""
    def __init__(s, p, R=None):
        R = R or p.R; s.R = R; s.piece = p; d = p.d if p.d is not None else np.zeros(len(p.V)); z = slice(None) if p.maitre is None else p.maitre; O, c = raster(p.T[z], p.UV[z], np.concatenate([p.V, normales(p.V, p.T) if p.N is None else p.N, d[:, None]], 1), R); s.C = c > 0; s.P, s.N, s.d = O[..., :3], norm(O[..., 3:6]), O[..., 6]; z = (R, R)
        s.al = np.zeros(z + (3,), np.float32); s.h = np.zeros(z, np.float32); s.ru = np.full(z, .7, np.float32); s.me = np.zeros(z, np.float32); s.ma = np.zeros(z + (3,), np.float32); s.ao = np.ones(z, np.float32); s.op = np.ones(z, np.float32); s.uv = np.stack(np.meshgrid((np.arange(R) + .5) / R, (np.arange(R) + .5) / R), -1).astype(np.float32); s.nt = None
    def pose(s, m, coul=None, ru=None, me=None, h=None, runes=None, yeux=None):
        m = np.clip(m, 0, 1).astype(np.float32); M = m[..., None]
        if coul is not None: s.al = s.al * (1 - M) + (rgb(coul) if isinstance(coul, str) else coul) * M
        if ru is not None: s.ru = s.ru * (1 - m) + ru * m
        if me is not None: s.me = s.me * (1 - m) + me * m
        if h is not None: s.h = s.h + h * m
        if runes is not None: s.ma[..., 0] = np.maximum(s.ma[..., 0], m * runes)
        if yeux is not None: s.ma[..., 2] = np.maximum(s.ma[..., 2], m * yeux)
        return s
    def rainure(s, d, l=.0012, prof=.0012, sombre=.55): k = np.exp(-(d / l) ** 2); s.h -= k * prof; s.al *= (1 - sombre * k)[..., None]; s.ao *= 1 - .6 * k; return s
    def usure(s, d, l=.004, coul="b9bcc2", f=.75, g=5): k = np.exp(-np.abs(d) / (l * .55)) * sm(.44, .66, fbm(s.P, 70., 3, g) + .06) * f; return s.pose(k, coul, .28, 1.)
    def salir(s, f=.35, coul="1c1814", g=9): k = sm(.45, .8, fbm(s.P, 9., 4, g)) * f; s.pose(k, coul); s.ru = np.clip(s.ru + k * .3, 0, 1); s.me *= 1 - .5 * k; return s
    def cavites(s, l=.0025, f=.6):
        """Assombrit les creux du relief, éclaircit les bosses."""
        import cv2
        e = np.linalg.norm(np.roll(s.P, 1, 0) - s.P, axis=-1); e = np.median(e[s.C & (e < .02)]) if s.C.any() else .001; r = max(1., l / max(e, 1e-5)); h = etale(s.h, s.C, 4); q = (h - cv2.GaussianBlur(h, (0, 0), r)) / max(1e-6, l * .25); k = np.clip(-q, 0, 1); s.al *= (1 - f * k)[..., None]; s.ao *= 1 - f * .8 * k; return q
    def finir(s):
        """Relief et peinture -> normale dans l'espace du modèle."""
        P, h, N = etale(s.P, s.C, 3), etale(s.h, s.C, 3), s.N; f = lambda a, x: np.roll(a, -1, x) - np.roll(a, 1, x); Pu, Pv, hu, hv = f(P, 1), f(P, 0), f(h, 1), f(h, 0); d = (N * np.cross(Pu, Pv)).sum(-1); d = np.where(np.abs(d) < 1e-12, 1e-12, d)
        g = (hu[..., None] * np.cross(Pv, N) + hv[..., None] * np.cross(N, Pu)) / d[..., None]; bad = (np.linalg.norm(Pu, axis=-1) > .05) | (np.linalg.norm(Pv, axis=-1) > .05); g[bad] = 0; q = np.linalg.norm(g, axis=-1, keepdims=True); g = g / np.maximum(1, q / 1.7); n = norm(N - g).astype(np.float32)
        if s.nt is not None: n = norm(n + s.nt)
        return dict(al=s.al, nw=n, ru=s.ru, me=s.me, ma=s.ma, ao=s.ao, op=s.op, c=s.C)
def triplan(tex, P, N, m):
    """Matière photographique projetée sur trois axes ; m : mètres par répétition."""
    w = np.abs(N) ** 4; w /= np.maximum(w.sum(-1, keepdims=True), 1e-9); h, l = tex.shape[:2]; o = 0; t3 = tex if tex.ndim == 3 else tex[..., None]
    for i, (a, b) in enumerate(((2, 1), (0, 2), (0, 1))): x = P[..., a] / m % 1 * l; y = P[..., b] / m % 1 * h; x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = (x - x0)[..., None], (y - y0)[..., None]; g = lambda i, j: t3[(y0 + j) % h, (x0 + i) % l]; o = o + (g(0, 0) * (1 - fx) * (1 - fy) + g(1, 0) * fx * (1 - fy) + g(0, 1) * (1 - fx) * fy + g(1, 1) * fx * fy) * w[..., i:i + 1]
    return o if tex.ndim == 3 else o[..., 0]
def photo(n, size=1024):
    d = {"tissu": "Fabric026_2K-JPG/Fabric026_2K_Color.jpg", "metal": "Metal009_2K-JPG/Metal009_2K_Color.jpg", "roche": "rock_05_2k_jpg/rock_05_diff_2k.jpg", "sable": "sandstone_cracks_2k_jpg/sandstone_cracks_diff_2k.jpg", "bois": "Wood027_2K-JPG/Wood027_2K_Color.jpg"}[n]; a = image(PBR + d, "L", size, False); return a / a.mean()
# --- Planche ------------------------------------------------------------------------------------------------------------------------
def ilots(p):
    k = np.round(p.UV.reshape(-1, 2) * 16384).astype(int); _, inv = np.unique(k, axis=0, return_inverse=True); I = inv.ravel().reshape(-1, 3); import scipy.sparse as sp; from scipy.sparse.csgraph import connected_components as cc
    n = I.max() + 1; _, l = cc(sp.coo_matrix((np.ones(len(I) * 2), (np.r_[I[:, 0], I[:, 0]], np.r_[I[:, 1], I[:, 2]])), (n, n)), False); g = l[I[:, 0]]; B = []
    for q in np.unique(g): t = np.nonzero(g == q)[0]; u = p.UV[t].reshape(-1, 2); B.append([list(t), *u.min(0), *u.max(0)])
    e = .002; ch = len(B) < 400
    while ch:
        ch = False; B.sort(key=lambda x: -(x[3] - x[1]) * (x[4] - x[2])); o = []
        for x in B:
            for y in o:
                if x[1] < y[3] + e and x[3] > y[1] - e and x[2] < y[4] + e and x[4] > y[2] - e:
                    a = min(x[1], y[1]), min(x[2], y[2]), max(x[3], y[3]), max(x[4], y[4])
                    if (a[2] - a[0]) * (a[3] - a[1]) < 1.12 * ((x[3] - x[1]) * (x[4] - x[2]) + (y[3] - y[1]) * (y[4] - y[2])): y[0] += x[0]; y[1:] = a; ch = True; break
            else: o.append(x)
        B = o
    return B
def range_(R, S, m):
    """Rangement par rectangles libres maximaux (meilleur petit côté), rotation permise."""
    o = sorted(range(len(R)), key=lambda i: (-max(R[i]), -min(R[i]))); F = np.array([[0, 0, S, S]]); pos = [None] * len(R)
    for i in o:
        best = None
        for rot in (0, 1):
            w, h = (R[i][1] + m, R[i][0] + m) if rot else (R[i][0] + m, R[i][1] + m); ok = (F[:, 2] >= w) & (F[:, 3] >= h)
            if ok.any(): s = np.where(ok, np.minimum(F[:, 2] - w, F[:, 3] - h) * 1e5 + F[:, 1], 9e15); q = int(s.argmin()); best = (s[q], q, rot, w, h) if best is None or s[q] < best[0] else best
        if best is None: return None
        _, q, rot, w, h = best; x, y = F[q, :2]; pos[i] = (int(x), int(y), rot); t = (F[:, 0] < x + w) & (F[:, 0] + F[:, 2] > x) & (F[:, 1] < y + h) & (F[:, 1] + F[:, 3] > y); N = [F[~t]]
        for fx, fy, fw, fh in F[t]:
            if x > fx: N.append([[fx, fy, x - fx, fh]])
            if x + w < fx + fw: N.append([[x + w, fy, fx + fw - x - w, fh]])
            if y > fy: N.append([[fx, fy, fw, y - fy]])
            if y + h < fy + fh: N.append([[fx, y + h, fw, fy + fh - y - h]])
        F = np.concatenate(N); F = np.unique(F[(F[:, 2] > 6) & (F[:, 3] > 6)], axis=0)
        if len(F) > 1: c = (F[None, :, 0] <= F[:, None, 0]) & (F[None, :, 1] <= F[:, None, 1]) & (F[None, :, 0] + F[None, :, 2] >= F[:, None, 0] + F[:, None, 2]) & (F[None, :, 1] + F[None, :, 3] >= F[:, None, 1] + F[:, None, 3]); np.fill_diagonal(c, False); F = F[~c.any(1)]
        if not len(F): F = np.zeros((1, 4), int)
    return pos
CAL = dict(al=3, nw=3, ru=1, me=1, ma=3, ao=1, op=1, c=1)
def planche_uv(L, S, marge=6):
    """Range les îlots de toutes les pièces (surface d'image proportionnelle à la surface réelle × texel²) et rassemble les calques."""
    B = []
    for p in L:
        for t, x0, y0, x1, y1 in ilots(p):
            q = p.T[t]; E1, E2 = p.V[q[:, 1]] - p.V[q[:, 0]], p.V[q[:, 2]] - p.V[q[:, 0]]; u = p.UV[t]; e1, e2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; d = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]; ok = np.abs(d) > 1e-12; ar = np.linalg.norm(np.cross(E1, E2), axis=1)[ok]; g = lambda i: np.sqrt((ar * np.minimum((((E1[ok] * e2[ok][:, 1 - i:2 - i] - E2[ok] * e1[ok][:, 1 - i:2 - i]) / d[ok][:, None]) ** 2).sum(1), 1e4)).sum() / max(ar.sum(), 1e-12)); B.append((p, t, x0, y0, x1, y1, g(0) * p.texel, g(1) * p.texel))
    f = lambda k: [(max(4, math.ceil((b[4] - b[2]) * b[6] * k)), max(4, math.ceil((b[5] - b[3]) * b[7] * k))) for b in B]; lo, hi = 5., 9000.
    for _ in range(20):
        k = (lo + hi) / 2
        if range_(f(k), S, marge): lo = k
        else: hi = k
    R = f(lo); pos = range_(R, S, marge); O = {k: np.zeros((S, S, n), np.float32) for k, n in CAL.items()}; O["ao"][:] = 1; g = marge // 2; import cv2
    for (p, t, x0, y0, x1, y1, k, k2), (w, h), (px, py, rot) in zip(B, R, pos):
        px += g; py += g; W, H = (h, w) if rot else (w, h); i, j = np.meshgrid(np.arange(-g, W + g) + .5, np.arange(-g, H + g) + .5); a, b_ = i / W, j / H; u, v = (1 - b_, a) if rot else (a, b_); xs, ys = x0 + u * (x1 - x0), y0 + v * (y1 - y0); m = p.mat; Rm = m["al"].shape[0]; ech = max(1., (x1 - x0) * Rm / w)
        for q in O:
            s = m[q].astype(np.float32); 
            if ech > 1.3 and q != "c": s = cv2.GaussianBlur(s, (0, 0), ech * .38)
            r = cv2.remap(s, (xs * Rm - .5).astype(np.float32), (ys * Rm - .5).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE); O[q][py - g:py + H + g, px - g:px + W + g] = r[..., None] if r.ndim == 2 else r
        U = p.UV[t]; uu, vv = (U[..., 0] - x0) / (x1 - x0), (U[..., 1] - y0) / (y1 - y0); aa, bb = (vv, 1 - uu) if rot else (uu, vv); p.UV[t] = np.stack([(px + aa * W) / S, (py + bb * H) / S], -1)
    K = np.zeros((S, S), bool)
    for p in L: K |= raster(p.T, p.UV, p.V[:, :1], S, 1.)[1] > 0
    O["k"] = K; O["texels"] = lo; print("  planche %d : %.0f texels/m, remplie à %.0f %%" % (S, lo, 100 * K.mean()), flush=True); return O
# --- Réunion, tangentes, cuisson ----------------------------------------------------------------------------------------------------------
def reunis(L):
    """Pièces -> sommets uniques par (position, uv) : P, N, uv, W, T, indices de pièce."""
    P, N, U, W, I, Q, Z = [], [], [], [], [], [], []; o = 0
    for i, p in enumerate(L):
        n = normales(p.V, p.T) if p.N is None else p.N; k = np.concatenate([p.T.reshape(-1, 1).astype(float), np.round(p.UV.reshape(-1, 2), 6)], 1); _, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); vi = p.T.reshape(-1)[ix]; P.append(p.V[vi]); N.append(n[vi]); U.append(p.UV.reshape(-1, 2)[ix]); W.append(p.W[vi]); I.append(inv.ravel().reshape(-1, 3) + o); Q.append(np.full(len(vi), i)); Z.append(np.arange(len(p.T)) < getattr(p, 'demi', 9e9) if p.maitre is None else p.maitre); o += len(vi)
    return dict(zip("PNUWTQD", [np.concatenate(x) for x in (P, N, U, W, I, Q, Z)]))
def tangentes(M):
    P, U, T, N = M["P"], M["U"], M["T"], M["N"]; e1, e2 = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]; u1, u2 = U[T[:, 1]] - U[T[:, 0]], U[T[:, 2]] - U[T[:, 0]]; d = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]; s = np.sign(d)[:, None]; A = np.abs(d)[:, None] + 1e-14; t = norm((e1 * u2[:, 1:] - e2 * u1[:, 1:]) * s); b = norm((e2 * u1[:, :1] - e1 * u2[:, :1]) * s); ar = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True); X, Y = np.zeros_like(P), np.zeros_like(P)
    for i in range(3): np.add.at(X, T[:, i], t * ar); np.add.at(Y, T[:, i], b * ar)
    X = X - N * (X * N).sum(1, keepdims=True); z = np.linalg.norm(X, axis=1) < 1e-9; X[z] = np.cross(N[z], [.3, .5, .8]); X = norm(X); w = np.where((np.cross(N, X) * Y).sum(1) < 0, -1., 1.); M["G"] = np.concatenate([X, w[:, None]], 1); return M
def scene(L):
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    S = rs.EmbreeScene()
    for V, T in L: TriangleMesh(S, V.astype(np.float32), T.astype(np.int32))
    return S
def occlusion(P, N, S, n=48, dist=.35, biais=.004, graine=3):
    """Part de ciel visible, par point."""
    g = np.random.default_rng(graine); o = np.zeros(len(P), np.float32); poids = 0; a = np.where(np.abs(N[:, 1:2]) > .9, np.array([[1., 0, 0]]), np.array([[0, 1., 0]])); X = norm(np.cross(a, N)); Y = np.cross(N, X); O = (P + N * biais).astype(np.float32); rot = g.random(len(P)) * 2 * np.pi
    for i in range(n):
        r = math.sqrt((i + .5) / n); f = i * 2.399963 + rot; D = (X * (r * np.cos(f))[:, None] + Y * (r * np.sin(f))[:, None] + N * math.sqrt(1 - r * r)).astype(np.float32); q = S.run(O, D.copy(), output=1); h = q["geomID"] >= 0; t = q["tfar"]; o += np.where(h, 1 - np.clip(t / dist, 0, 1), 0)
    return 1 - o / n
def cuire(L, O, S, sc, dist=.35, n=40, aoalb=.30):
    """Planche finale : normales tangentes au maillage léger, occlusion lancée."""
    M = tangentes(reunis(L)); z = M["D"]; A, c = raster(M["T"][z], M["U"][M["T"][z]], np.concatenate([M["P"], M["N"], M["G"]], 1), S, 1.); k = c > 0; P, N, T, w = A[..., :3][k], norm(A[..., 3:6][k]), A[..., 6:9][k], np.sign(A[..., 9][k]); T = norm(T - N * (T * N).sum(1, keepdims=True)); B = np.cross(N, T) * w[:, None]; nw = norm(O["nw"][k]); t = np.stack([(nw * T).sum(1), (nw * B).sum(1), np.maximum((nw * N).sum(1), .12)], 1); t = norm(t); nt = np.zeros((S, S, 3), np.float32); nt[..., 2] = 1; nt[k] = t
    ao = np.ones((S, S), np.float32)
    if sc is not None:
        import cv2
        ao[k] = occlusion(P, N, sc, n, dist); e = etale(ao, k, 6); b = cv2.bilateralFilter(e, 7, .25, 2.5); ao = np.where(k, b, 1)
    O["nt"] = nt; O["ao"] = O["ao"][..., 0] * np.clip(ao, .1, 1); O["al"] = O["al"] * (1 - aoalb * (1 - O["ao"]))[..., None]; O["k"] = k; return M
def fissures(M, L, S, k, f=5.2, graine=77, largeur=.020):
    """Réseau de fissures ramifiées sur tout le corps : 1 au cœur, dégradé jusqu'à 0 au bord (seuil décroissant = fissure qui s'élargit)."""
    z = M["D"]; A, _ = raster(M["T"][z], M["U"][M["T"][z]], M["P"], S, 1.); P = A[k]; q = P + .055 * np.stack([fbm(P, 9., 3, graine + i) - .5 for i in range(3)], -1); from scipy.spatial import cKDTree; r = np.random.default_rng(graine); o = np.zeros(len(P), np.float32)
    for ech, lar, fo in ((.150, largeur, 1.), (.062, largeur * .45, .62), (.027, largeur * .2, .38)):
        lo, hi = P.min(0) - .1, P.max(0) + .1; n = int(np.prod(hi - lo) / ech ** 3); G = lo + r.random((max(n, 8), 3)) * (hi - lo); d, i = cKDTree(G).query(q, 2); w = (d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.linalg.norm(G[i[:, 0]] - G[i[:, 1]], axis=1) + 1e-9); va = sm(.38, .60, fbm(P, 6. / ech * .06, 3, graine + 9 + int(ech * 1000))); v = np.clip(1 - w / lar, 0, 1) ** 1.6 * fo * (va if fo < 1 else .55 + .45 * va); o = np.maximum(o, v)
    im = np.zeros((S, S), np.float32); im[k] = o; return im
def ecrit(O, chemin, S, alpha=False, q=92, mas=True, mref=None):
    import cv2
    im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)[::-1]); k = O["k"]; al = etale(O["al"], k, 10); vide = ~etale(k.astype(np.float32), k, 10).astype(bool); al[vide] = O["al"][k].mean(0)
    if alpha:
        op = O["op"][..., 0] * k; z = op > .35; a2 = etale(np.where(z[..., None], O["al"], 0), z, 16); a2[a2.sum(-1) == 0] = O["al"][z].mean(0) if z.any() else 0; im(np.concatenate([srgb(a2), op[..., None]], -1)).save(chemin + "_col.webp", quality=q, method=6, exact=True)
    else: im(srgb(al)).save(chemin + "_col.webp", quality=q, method=6)
    im(etale(O["nt"], k, 10) * .5 + .5).save(chemin + "_nor.webp", quality=95, method=6)
    if not alpha:
        im(np.stack([etale(x, k, 10) for x in (O["ao"], O["ru"][..., 0], O["me"][..., 0])], -1)).save(chemin + "_orm.webp", quality=q, method=6)
        if mas: im(np.stack([etale(O["ma"][..., i], k, 6) for i in range(3)], -1)).save(chemin + "_mas.webp", quality=95, method=6)
# --- glb -----------------------------------------------------------------------------------------------------------------------------------------
def quat(M):
    t = np.trace(M)
    if t > 0: s = math.sqrt(t + 1) * 2; q = [(M[2, 1] - M[1, 2]) / s, (M[0, 2] - M[2, 0]) / s, (M[1, 0] - M[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(M))); j, k = (i + 1) % 3, (i + 2) % 3; s = math.sqrt(max(1e-12, M[i, i] - M[j, j] - M[k, k] + 1)) * 2; q = [0] * 4; q[i] = s / 4; q[j] = (M[j, i] + M[i, j]) / s; q[k] = (M[k, i] + M[i, k]) / s; q[3] = (M[k, j] - M[j, k]) / s
    return np.array(q)
class Glb:
    def __init__(s): s.b = bytearray(); s.v = []; s.a = []
    def add(s, a, ct, ty, cible=None, mm=False, nz=False):
        while len(s.b) % 4: s.b.append(0)
        s.v.append(dict(buffer=0, byteOffset=len(s.b), byteLength=a.nbytes, **({"target": cible} if cible else {}))); s.b.extend(a.tobytes()); d = dict(bufferView=len(s.v) - 1, componentType=ct, count=len(a), type=ty)
        if mm: d.update(min=np.atleast_1d(a.min(0)).tolist(), max=np.atleast_1d(a.max(0)).tolist())
        if nz: d["normalized"] = True
        s.a.append(d); return len(s.a) - 1
    def maillage(s, M, mat, peau=True):
        W = M["W"]; at = dict(POSITION=s.add(M["P"].astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=s.add(norm(M["N"]).astype("<f4"), 5126, "VEC3", 34962), TANGENT=s.add(np.concatenate([M["G"][:, :3], -M["G"][:, 3:]], 1).astype("<f4") * np.array([1, 1, 1, -1], "<f4"), 5126, "VEC4", 34962), TEXCOORD_0=s.add(np.stack([M["U"][:, 0], 1 - M["U"][:, 1]], 1).astype("<f4"), 5126, "VEC2", 34962))
        if peau: j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); w[w < .01] = 0; j[w == 0] = 0; w /= w.sum(1, keepdims=True); at.update(JOINTS_0=s.add(j.astype("<u1"), 5121, "VEC4", 34962), WEIGHTS_0=s.add(w.astype("<f4"), 5126, "VEC4", 34962))
        big = len(M["P"]) > 65535; return dict(attributes=at, material=mat, indices=s.add(M["T"].reshape(-1).astype("<u4" if big else "<u2"), 5125 if big else 5123, "SCALAR", 34963))
    def ecrit(s, chemin, js):
        js.update(asset=dict(version="2.0", generator="thor/outils"), accessors=s.a, bufferViews=s.v, buffers=[dict(byteLength=len(s.b))]); t = json.dumps(js, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
        while len(s.b) % 4: s.b.append(0)
        with open(chemin, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(s.b)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(s.b), 0x004E4942) + s.b)
