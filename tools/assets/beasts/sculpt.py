"""Outils de sculpture des bêtes : champs de distance -> maillage dense -> maillage de jeu -> cuisson des textures.
Dépendances : numpy, scipy, numba, scikit-image, xatlas, fast-simplification, pillow (aucun modèle externe)."""
import numpy as np, numba as nb, math, json, struct, time
from numba import njit, prange
nb.set_num_threads(2)
EPS = 1e-9

# ----------------------------------------------------------------------------------------------- bruit
@njit(cache=True, fastmath=True)
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 1274126177 + s * 974711) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffffff) / 16777215.0

@njit(cache=True, fastmath=True)
def _vn(x, y, z, s):
    i = math.floor(x); j = math.floor(y); k = math.floor(z)
    f = x - i; g = y - j; h = z - k
    f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g); h = h * h * (3 - 2 * h)
    i = int(i); j = int(j); k = int(k)
    a = _h(i, j, k, s) * (1 - f) + _h(i + 1, j, k, s) * f
    b = _h(i, j + 1, k, s) * (1 - f) + _h(i + 1, j + 1, k, s) * f
    c = _h(i, j, k + 1, s) * (1 - f) + _h(i + 1, j, k + 1, s) * f
    d = _h(i, j + 1, k + 1, s) * (1 - f) + _h(i + 1, j + 1, k + 1, s) * f
    return (a * (1 - g) + b * g) * (1 - h) + (c * (1 - g) + d * g) * h

@njit(cache=True, fastmath=True, parallel=True)
def noise(P, freq, seed=0, octaves=1, gain=0.5):
    """Bruit de valeur 0..1 (fbm si octaves > 1). freq : scalaire par axe (3)."""
    out = np.empty(len(P), np.float32)
    for q in prange(len(P)):
        a = 1.0; t = 0.0; w = 0.0; fx = freq[0]; fy = freq[1]; fz = freq[2]
        for o in range(octaves):
            t += a * _vn(P[q, 0] * fx + 31.7 * o, P[q, 1] * fy + 17.3 * o, P[q, 2] * fz + 5.1 * o, seed + o)
            w += a; a *= gain; fx *= 2.03; fy *= 2.03; fz *= 2.03
        out[q] = t / w
    return out

def fbm(P, f, seed=0, o=4, gain=.5):
    f = np.array([f, f, f] if np.isscalar(f) else f, float)
    return noise(P.astype(np.float64), f, seed, o, gain)

def ridge(P, f, seed=0, o=3):
    """Veines : crêtes fines là où le bruit croise 0.5."""
    r = np.zeros(len(P), np.float32); a = 1.; w = 0.
    for i in range(o):
        r += a * (1 - np.abs(fbm(P, f * 2 ** i, seed + 7 * i, 1) * 2 - 1)); w += a; a *= .5
    return r / w

@njit(cache=True, fastmath=True, parallel=True)
def lic(P, D, thick, length, steps, seed):
    """Poils / fibres : bruit fin étiré le long du champ de directions D (convolution le long de la mèche)."""
    out = np.empty(len(P), np.float32)
    f = 1.0 / thick
    for q in prange(len(P)):
        s = 0.0; w = 0.0
        # légère ondulation propre à chaque mèche
        wx = (_vn(P[q, 0] * 23, P[q, 1] * 23, P[q, 2] * 23, seed + 5) - .5) * .5
        wy = (_vn(P[q, 0] * 23, P[q, 1] * 23, P[q, 2] * 23, seed + 6) - .5) * .5
        dx = D[q, 0] + wx; dy = D[q, 1] + wy; dz = D[q, 2] + wx * wy
        n = math.sqrt(dx * dx + dy * dy + dz * dz) + 1e-9
        dx /= n; dy /= n; dz /= n
        for i in range(steps):
            u = (i / (steps - 1.0) - .5) * length
            a = 1 - abs(2 * u / length) * .8
            s += a * _vn((P[q, 0] + dx * u) * f, (P[q, 1] + dy * u) * f, (P[q, 2] + dz * u) * f, seed); w += a
        out[q] = s / w
    m = 0.0
    for q in range(len(P)): m += out[q]
    m /= max(len(P), 1); v = 0.0
    for q in range(len(P)): v += (out[q] - m) ** 2
    v = math.sqrt(v / max(len(P), 1)) + 1e-9
    for q in prange(len(P)): out[q] = min(1.0, max(0.0, .5 + .22 * (out[q] - m) / v))
    return out

def ss(a, b, x):
    t = np.clip((x - a) / (b - a + EPS), 0, 1); return t * t * (3 - 2 * t)

def lerp(a, b, t):
    t = np.asarray(t); return a + (b - a) * (t[:, None] if np.ndim(a) and np.shape(a)[-1] == 3 and t.ndim == 1 else t)

def srgb(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
    return c

# ----------------------------------------------------------------------------------------------- primitives
# colonnes : a(3) b(3) ra rb n(3) f k op mat bone  c(3) R  fib(3) t0 t1
NC = 26
class Sculpt:
    def __init__(s):
        s.rows = []; s.mats = []; s.bones = []; s.mirror_bones = {}
        s.cur_k = .03; s.mat = 'skin'; s.bone = 'root'; s.grp = 0; s.ing = False; s.rs = 1.; s.kmul = 1.; s.grow = 0.; s.slim = 1.
    def _id(s, L, n):
        if n not in L: L.append(n)
        return L.index(n)
    def rc(s, a, b, ra, rb, k=None, mat=None, bone=None, n=None, f=1., op=1, t=(0, 1), fib=None):
        """Cône arrondi a->b, aplati d'un facteur f le long de n."""
        a = np.array(a, float); b = np.array(b, float); k = (s.cur_k if k is None else k) * s.rs * s.kmul; ra = ra * s.rs + s.grow; rb = rb * s.rs + s.grow
        if np.allclose(a, b): b = a + np.array([0, 0, 1e-5])
        d = b - a; L = np.linalg.norm(d)
        n = np.array([1., 0, 0] if n is None else n, float); n /= np.linalg.norm(n)
        c = (a + b) / 2; R = L / 2 + max(ra, rb) * max(1, f)
        fb = d / L if fib is None else np.array(fib, float)
        s.rows.append([*a, *b, ra, rb, *n, f, max(k, 1e-5), op, s._id(s.mats, mat or s.mat), s._id(s.bones, bone or s.bone), *c, R, *fb, t[0], t[1], s.grp])
        if not s.ing: s.grp += 1
    def chain(s, pts, rad, **kw):
        n = len(pts) - 1; s.ing = True       # un seul groupe : pas de bourrelets entre segments
        for i in range(n):
            s.rc(pts[i], pts[i + 1], rad[i], rad[i + 1], t=(i / n, (i + 1) / n), **kw)
        s.ing = False; s.grp += 1
    def tube(s, ctrl, rad, seg=12, **kw):
        """Tube lisse par spline de Catmull-Rom ; rad interpolé."""
        P = spline(ctrl, seg); r = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(rad)), rad)
        s.chain(P, r, **kw)
    def mus(s, a, b, r, belly=.42, bend=(0, 0, 0), tend=.22, seg=7, n=None, f=1., mat=None, bone=None, k=None, p=1.25):
        """Muscle fuseau : ventre en 'belly', bouts tendineux de rayon tend*r, courbé de 'bend'."""
        r *= s.slim; a = np.array(a, float); b = np.array(b, float); m = (a + b) / 2 + np.array(bend, float)
        t = np.linspace(0, 1, seg + 1); P = [(1 - u) ** 2 * a + 2 * u * (1 - u) * (2 * m - (a + b) / 2) + u * u * b for u in t]
        w = np.where(t < belly, t / belly, (1 - t) / (1 - belly)); prof = tend + (1 - tend) * np.sin(w * np.pi / 2) ** p
        s.chain(P, r * prof, n=n, f=f, mat=mat, bone=bone, k=k)
    def arr(s): return np.array(s.rows, np.float64)

def spline(ctrl, seg=10):
    C = np.array(ctrl, float); C = np.vstack([2 * C[0] - C[1], C, 2 * C[-1] - C[-2]]); out = []
    for i in range(1, len(C) - 2):
        p0, p1, p2, p3 = C[i - 1:i + 3]
        for u in np.linspace(0, 1, seg, endpoint=False):
            out.append(.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3))
    out.append(C[-2]); return np.array(out)

@njit(cache=True, fastmath=True)
def _rc(r, x, y, z):
    ax = r[0]; ay = r[1]; az = r[2]
    f = r[11]; q = 1.0 / f - 1.0
    px = x - ax; py = y - ay; pz = z - az
    nx = r[8]; ny = r[9]; nz = r[10]
    w = (px * nx + py * ny + pz * nz) * q
    px += nx * w; py += ny * w; pz += nz * w
    bx = r[3] - ax; by = r[4] - ay; bz = r[5] - az
    w = (bx * nx + by * ny + bz * nz) * q
    bx += nx * w; by += ny * w; bz += nz * w
    l2 = bx * bx + by * by + bz * bz
    t = (px * bx + py * by + pz * bz) / l2
    ra = r[6]; rb = r[7]
    # correction de cône : le point le plus proche glisse vers le petit bout
    L = math.sqrt(l2); dr = (ra - rb) / L
    if dr > .95: dr = .95
    if dr < -.95: dr = -.95
    hx = px - bx * t; hy = py - by * t; hz = pz - bz * t
    h = math.sqrt(hx * hx + hy * hy + hz * hz)
    t = t - h * dr / math.sqrt(1 - dr * dr) / L
    t = 0.0 if t < 0 else (1.0 if t > 1 else t)
    gx = px - bx * t; gy = py - by * t; gz = pz - bz * t
    g = math.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9
    d = g - (ra + (rb - ra) * t)
    if f != 1.0:
        c = (gx * nx + gy * ny + gz * nz) / g
        d /= math.sqrt(1.0 + ((1 / f) ** 2 - 1) * c * c)
    return d, t

@njit(cache=True, fastmath=True)
def _field(R, idx, m, x, y, z):
    d = 1e3; i = 0
    while i < m:
        r = R[idx[i]]; k = r[12]; e = 1e3; g = r[25]; sg = r[13]
        while i < m and R[idx[i], 25] == g:
            r = R[idx[i]]; i += 1
            lim = min(e, d + k) if sg > 0 else min(e, k - d) + 1e-6
            if (x - r[16]) ** 2 + (y - r[17]) ** 2 + (z - r[18]) ** 2 > (max(lim, 0.0) + r[19]) ** 2: continue
            u, t = _rc(r, x, y, z)
            e = min(e, u)
        if sg > 0:
            if e < d + k:
                h = k - abs(d - e)
                d = min(d, e) - (h * h / k * .25 if h > 0 else 0)
        else:
            e = -e
            if e > d - k:
                h = k - abs(d - e)
                d = max(d, e) + (h * h / k * .25 if h > 0 else 0)
    return d

@njit(cache=True, fastmath=True, parallel=True)
def _volume(R, lo, res, nx, ny, nz, B):
    vol = np.empty((nx, ny, nz), np.float32)
    bx = (nx + B - 1) // B; by = (ny + B - 1) // B; bz = (nz + B - 1) // B
    n = len(R); half = B * res * .5 * 1.7321
    for b in prange(bx * by * bz):
        i0 = b // (by * bz); j0 = (b // bz) % by; k0 = b % bz
        cx = lo[0] + (i0 + .5) * B * res; cy = lo[1] + (j0 + .5) * B * res; cz = lo[2] + (k0 + .5) * B * res
        idx = np.empty(n, np.int64); m = 0; near = 1e3
        for i in range(n):
            r = R[i]; q = math.sqrt((cx - r[16]) ** 2 + (cy - r[17]) ** 2 + (cz - r[18]) ** 2) - r[19]
            if r[13] > 0 and q < near: near = q
            if q < half + r[12] + .02: idx[m] = i; m += 1
        i1 = min(nx, (i0 + 1) * B); j1 = min(ny, (j0 + 1) * B); k1 = min(nz, (k0 + 1) * B)
        full = m > 0 and near < half + .03
        c = 1.0
        if full:
            c = _field(R, idx, m, cx, cy, cz)
            if abs(c) > half * 2.2: full = False
        if full:
            for i in range(i0 * B, i1):
                for j in range(j0 * B, j1):
                    for k in range(k0 * B, k1):
                        vol[i, j, k] = _field(R, idx, m, lo[0] + i * res, lo[1] + j * res, lo[2] + k * res)
        else:
            vol[i0 * B:i1, j0 * B:j1, k0 * B:k1] = c if c < 0 else min(c, 1.0)
    return vol

@njit(cache=True, fastmath=True, parallel=True)
def _coarse(R, lo, res, nx, ny, nz):
    vol = np.empty((nx, ny, nz), np.float32); idx = np.arange(len(R))
    for i in prange(nx):
        for j in range(ny):
            for k in range(nz): vol[i, j, k] = _field(R, idx, len(R), lo[0] + i * res, lo[1] + j * res, lo[2] + k * res)
    return vol

@njit(cache=True, fastmath=True, parallel=True)
def _attrs(R, P, nm, nbn, tm, tb):
    M = np.zeros((len(P), nm), np.float32); W = np.zeros((len(P), nbn), np.float32)
    F = np.zeros((len(P), 3), np.float32); T = np.zeros(len(P), np.float32)
    for q in prange(len(P)):
        x = P[q, 0]; y = P[q, 1]; z = P[q, 2]; best = 1e3; bi = 0
        D = np.empty(len(R)); 
        for i in range(len(R)):
            r = R[i]; D[i] = 1e3
            if r[13] < 0: continue
            if math.sqrt((x - r[16]) ** 2 + (y - r[17]) ** 2 + (z - r[18]) ** 2) - r[19] > .3: continue
            
            if math.sqrt((x - r[16]) ** 2 + (y - r[17]) ** 2 + (z - r[18]) ** 2) - r[19] > max(best, 0.) + 7 * max(tb, tm): continue
            e, t = _rc(r, x, y, z); D[i] = e
            if e < best: best = e; bi = i; T[q] = r[23] + (r[24] - r[23]) * t
        for i in range(len(R)):
            if D[i] > 100: continue
            u = D[i] - best; r = R[i]
            if u < tm * 6:
                w = math.exp(-u / tm); M[q, int(r[14])] = max(M[q, int(r[14])], w)
                F[q, 0] += w * r[20]; F[q, 1] += w * r[21]; F[q, 2] += w * r[22]
            if u < tb * 7:
                w = math.exp(-u / tb); W[q, int(r[15])] = max(W[q, int(r[15])], w)
        s = 0.0
        for i in range(nm): s += M[q, i]
        for i in range(nm): M[q, i] /= s
        s = 0.0
        for i in range(nbn): s += W[q, i]
        for i in range(nbn): W[q, i] /= s
    return M, W, F, T

def mesh(sc, res, pad=.03, level=0.):
    from skimage.measure import marching_cubes
    R = sc.arr(); shell = getattr(sc, 'shell', None); P = R[R[:, 13] > 0]
    if shell is not None: P = np.vstack([P, shell[0].arr()[:, :NC]]); P = P[P[:, 13] > 0]
    lo = (P[:, 16:19] - P[:, 19:20]).min(0) - pad; hi = (P[:, 16:19] + P[:, 19:20]).max(0) + pad
    n = np.ceil((hi - lo) / res).astype(int) + 1; t = time.time()
    V = _volume(R, lo, res, *n, 16)
    if shell is not None:                # peau percée : min(dedans, max(peau, -trous))
        O = _volume(shell[0].arr(), lo, res, *n, 16); Q = _volume(shell[1].arr(), lo, res, *n, 16); k = shell[2] if len(shell) > 2 else .0
        if k:                            # bords déchiquetés
            i = np.flatnonzero((np.abs(Q) < k * 2.5).ravel() & (np.abs(O) < .1).ravel()); g = np.stack(np.unravel_index(i, Q.shape), 1) * res + lo; Q.ravel()[i] += ((fbm(g, 26, 91, 4) - .5) * 3.2 * k).astype(np.float32)
        O = np.maximum(O, -Q); sc.hide = (O, lo, res); V = np.minimum(V, O)
    v, f, _, _ = marching_cubes(V, level, allow_degenerate=False); v = v * res + lo
    print(f'  volume {tuple(n)} {time.time()-t:.1f}s -> {len(v)} pts', flush=True)
    v, f = biggest(v, f); sc.vol = (V, lo, res)
    return v.astype(np.float64), f.astype(np.int64)

def biggest(v, f, keep=.002):
    """Retire les miettes flottantes."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    n = len(v); e = np.r_[f[:, [0, 1]], f[:, [1, 2]]]
    _, l = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)
    c = np.bincount(l); ok = c[l] > keep * n; m = np.cumsum(ok) - 1
    f = f[ok[f].all(1)]; return v[ok], m[f]

def normals(v, f):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a); N = np.zeros_like(v)
    for i in range(3):
        for j in range(3): N[:, j] += np.bincount(f[:, i], n[:, j], len(v))
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-20)

def smooth(v, f, it=3, lam=.5, X=None):
    """Lissage laplacien de positions ou d'un attribut X."""
    from scipy.sparse import coo_matrix, diags
    n = len(v); e = np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]; e = np.r_[e, e[:, ::-1]]
    A = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr(); A.data[:] = 1
    A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A; X = v if X is None else X
    for _ in range(it): X = X + lam * (A @ X - X)
    return X

class AO:
    """Occlusion : cônes lancés dans un champ de distance grossier (volumes fins + transformée de distance)."""
    def __init__(s, vols, res=.02, pad=.45):
        from scipy.ndimage import map_coordinates, distance_transform_edt
        s.lo = np.min([lo for _, lo, _ in vols], 0) - pad; hi = np.max([lo + np.array(V.shape) * r for V, lo, r in vols], 0) + pad; s.res = res
        n = np.ceil((hi - s.lo) / res).astype(int) + 1; D = np.full(tuple(n), 1., np.float32)
        for V, lo, r in vols:
            i0 = np.maximum(np.floor((lo - s.lo) / res).astype(int), 0); i1 = np.minimum(np.ceil((lo + np.array(V.shape) * r - s.lo) / res).astype(int) + 1, n)
            g = np.meshgrid(*[(np.arange(a, b) * res + s.lo[k] - lo[k]) / r for k, (a, b) in enumerate(zip(i0, i1))], indexing='ij')
            d = map_coordinates(V, g, order=1, mode='constant', cval=1.); q = tuple(slice(a, b) for a, b in zip(i0, i1)); D[q] = np.minimum(D[q], d)
        E = distance_transform_edt(D > 0) * res - res * .5; I = distance_transform_edt(D <= 0) * res - res * .5
        F = np.where(D > 0, E, -I); s.v = np.where(np.abs(D) < res * 1.2, D, F).astype(np.float32)
    def __call__(s, P, N, reach=.3, ground=True):
        from scipy.ndimage import map_coordinates
        rng = np.random.RandomState(3); D = rng.normal(size=(14, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True)
        o = np.zeros(len(P))
        for d in D:
            w = d[None] + N * 1.05; w /= np.linalg.norm(w, axis=1, keepdims=True) + EPS; m = np.ones(len(P))
            for h in (.12, .3, .6, 1.):
                h *= reach; q = P + N * s.res * .4 + w * h
                e = map_coordinates(s.v, ((q - s.lo) / s.res).T, order=1, mode='nearest')
                m = np.minimum(m, np.clip(e / (h * .55), 0, 1))
            o += m
        return (o / len(D)).astype(np.float32)

# ----------------------------------------------------------------------------------------------- maillage de jeu
def simplify(v, f, target, warp=None, N=None):
    """Décimation quadrique ; warp(v) gonfle les zones à garder détaillées. Rend les sommets du maillage dense."""
    import fast_simplification as fs
    from scipy.spatial import cKDTree
    w = v if warp is None else warp(v)
    u = np.unique(f); m = np.zeros(len(v), np.int64); m[u] = np.arange(len(u)); q, g = w[u].astype(np.float32), m[f].astype(np.int32)
    for a in (2, 4, 7, 9, 10, 10):
        n = len(g); q, g = fs.simplify(q, g, target_count=int(target) if a > 2 else max(int(target), n // 6), agg=a)
        if len(g) <= target * 1.03: break
    _, i = cKDTree(w).query(q)
    g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]
    return v[i], g.astype(np.int64), i

def unwrap(v, f, scale=None, cost=3.0, pad=3, res=1024):
    import xatlas
    a = xatlas.Atlas(); a.add_mesh((v if scale is None else scale).astype(np.float32), f.astype(np.uint32))
    c = xatlas.ChartOptions(); c.max_cost = cost; c.normal_deviation_weight = 1.0; c.roundness_weight = .01; c.straightness_weight = 2.; c.normal_seam_weight = 1.; c.texture_seam_weight = 0.; c.fix_winding = True; c.max_iterations = 3
    p = xatlas.PackOptions(); p.padding = pad; p.resolution = res; p.bilinear = True; p.rotate_charts = True
    a.generate(c, p); vm, ff, uv = a[0]
    # l'atlas n'est pas forcément carré : on étire vers [0,1]
    return vm.astype(np.int64), ff.astype(np.int64), uv.astype(np.float64), a.chart_count

def tangents(v, n, uv, f):
    e1 = v[f[:, 1]] - v[f[:, 0]]; e2 = v[f[:, 2]] - v[f[:, 0]]; a = uv[f[:, 1]] - uv[f[:, 0]]; b = uv[f[:, 2]] - uv[f[:, 0]]
    r = a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]; r = np.where(np.abs(r) < 1e-14, 1e-14, r)
    t = (e1 * b[:, 1:2] - e2 * a[:, 1:2]) / r[:, None]; bt = (e2 * a[:, :1] - e1 * b[:, :1]) / r[:, None]
    ar = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True)
    t = t / (np.linalg.norm(t, axis=1, keepdims=True) + EPS) * ar; bt = bt / (np.linalg.norm(bt, axis=1, keepdims=True) + EPS) * ar
    T = np.zeros_like(v); B = np.zeros_like(v)
    for i in range(3):
        for j in range(3): T[:, j] += np.bincount(f[:, i], t[:, j], len(v)); B[:, j] += np.bincount(f[:, i], bt[:, j], len(v))
    T -= n * (T * n).sum(1, keepdims=True); T /= np.linalg.norm(T, axis=1, keepdims=True) + EPS
    # convention glTF/Godot : bitangente = cross(n,t)*w avec V vers le bas (V glTF) => normale verte vers le haut
    w = np.where((np.cross(n, T) * -B).sum(1) < 0, -1., 1.)
    return np.c_[T, w]

@njit(cache=True)
def raster(uv, f, W, H):
    ti = -np.ones((H, W), np.int64); bc = np.zeros((H, W, 3), np.float32)
    for q in range(len(f)):
        x0, y0 = uv[f[q, 0]]; x1, y1 = uv[f[q, 1]]; x2, y2 = uv[f[q, 2]]
        x0 *= W; x1 *= W; x2 *= W; y0 *= H; y1 *= H; y2 *= H
        d = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(d) < 1e-12: continue
        # tolérance : un texel de débord comblé tout de suite
        e = -1.0 / max(1e-6, max(abs(d) ** .5, 1.0)) * 1.2
        for j in range(max(0, int(min(y0, y1, y2)) - 1), min(H, int(max(y0, y1, y2)) + 2)):
            for i in range(max(0, int(min(x0, x1, x2)) - 1), min(W, int(max(x0, x1, x2)) + 2)):
                px = i + .5; py = j + .5
                a = ((y1 - y2) * (px - x2) + (x2 - x1) * (py - y2)) / d
                b = ((y2 - y0) * (px - x2) + (x0 - x2) * (py - y2)) / d
                c = 1 - a - b; m = min(a, b, c)
                if m >= 0 or (m > e and ti[j, i] < 0):
                    if m < 0:
                        a = max(a, 0.); b = max(b, 0.); c = max(c, 0.); s = a + b + c; a /= s; b /= s; c /= s
                    ti[j, i] = q; bc[j, i, 0] = a; bc[j, i, 1] = b; bc[j, i, 2] = c
    return ti, bc

class Texels:
    """Texels couverts : position, normale lisse, base tangente, et échantillonnage du maillage dense."""
    def __init__(s, v, n, tan, uv, f, W, H):
        s.W, s.H = W, H; ti, bc = raster(uv, f, W, H); s.mask = ti >= 0; s.idx = np.flatnonzero(s.mask)
        t = f[ti.ravel()[s.idx]]; b = bc.reshape(-1, 3)[s.idx].astype(float)
        g = lambda X: (X[t] * b[:, :, None]).sum(1)
        s.P = g(v); s.N = g(n); s.N /= np.linalg.norm(s.N, axis=1, keepdims=True) + EPS; T = g(tan)
        s.T = T[:, :3]; s.B = np.cross(s.N, s.T) * np.sign(T[:, 3:]); s.tri = ti.ravel()[s.idx]
    def link(s, v, n, k=4):
        from scipy.spatial import cKDTree
        d, i = cKDTree(v).query(s.P, k=8, workers=2); c = (n[i] * s.N[:, None]).sum(2)
        w = 1 / (d + d[:, :1] * .15 + 1e-4) ** 2 * np.clip(c + .25, .001, 1); s.i, s.w = i, w / w.sum(1, keepdims=True); return s
    def get(s, X):
        X = np.asarray(X, float); return (X[s.i] * s.w[:, :, None]).sum(1) if X.ndim == 2 else (X[s.i] * s.w).sum(1)
    def image(s, X, fill=0.):
        X = np.asarray(X, float); c = 1 if X.ndim == 1 else X.shape[1]; I = np.full((s.H * s.W, c), fill, float); I[s.idx] = X.reshape(-1, c); return I.reshape(s.H, s.W, c)
    def grad_normal(s, h, amp):
        """Relief fin : pente de la hauteur h (mètres*amp) dans l'espace de la texture -> décalage de normale tangente."""
        I = s.image(h)[:, :, 0]; M = s.mask; J = np.where(M, I, 0)
        P = s.image(s.P); out = []
        for ax in (1, 0):
            q = np.roll(J, -1, ax); p = np.roll(J, 1, ax); mq = np.roll(M, -1, ax); mp = np.roll(M, 1, ax)
            d = np.linalg.norm(np.roll(P, -1, ax) - np.roll(P, 1, ax), axis=2)
            ok = M & mq & mp & (d < .06) & (d > 1e-6); g = np.where(ok, (q - p) / np.maximum(d, 1e-4), 0); out.append(g.ravel()[s.idx])
        return -out[0] * amp, out[1] * amp   # x : +U ; y : V vers le haut

def dilate(img, mask, it=12):
    I = img.copy(); M = mask.copy()
    for _ in range(it):
        S = np.zeros_like(I); C = np.zeros(M.shape)
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            m = np.roll(M, d, ax); S += np.roll(I, d, ax) * m[:, :, None]; C += m
        g = (~M) & (C > 0); I[g] = S[g] / C[g][:, None]; M = M | g
    return I

# ----------------------------------------------------------------------------------------------- glb
def write_glb(path, bones, meshes):
    """bones : [(nom, parent|-1, pos absolue)] ; repos sans rotation. meshes : [(nom, dict v n t uv c j w f)]"""
    buf = bytearray(); views = []; acc = []
    def add(a, ct, ty, target=None, mm=False):
        while len(buf) % 4: buf.append(0)
        o = len(buf); buf.extend(a.tobytes()); d = {'buffer': 0, 'byteOffset': o, 'byteLength': a.nbytes}
        if target: d['target'] = target
        views.append(d); A = {'bufferView': len(views) - 1, 'componentType': ct, 'count': len(a), 'type': ty}
        if a.dtype.kind == 'u' and ty == 'VEC4' and ct in (5121, 5123) and mm == 'norm': A['normalized'] = True
        if mm is True: A['min'] = a.min(0).tolist(); A['max'] = a.max(0).tolist()
        acc.append(A); return len(acc) - 1
    nodes = [{'name': n, 'translation': (np.array(p) - (np.array(bones[q][2]) if q >= 0 else 0)).tolist()} for n, q, p in bones]
    for i, (n, q, p) in enumerate(bones):
        if q >= 0: nodes[q].setdefault('children', []).append(i)
    ib = np.zeros((len(bones), 16), np.float32)
    for i, (_, _, p) in enumerate(bones):
        m = np.eye(4); m[3, :3] = -np.array(p); ib[i] = m.ravel()
    ms = []
    for name, m in meshes:
        at = {'POSITION': add(m['v'].astype(np.float32), 5126, 'VEC3', 34962, True), 'NORMAL': add(m['n'].astype(np.float32), 5126, 'VEC3', 34962),
              'TANGENT': add(m['t'].astype(np.float32), 5126, 'VEC4', 34962), 'TEXCOORD_0': add(m['uv'].astype(np.float32), 5126, 'VEC2', 34962),
              'COLOR_0': add((np.clip(m['c'], 0, 1) * 255 + .5).astype(np.uint8), 5121, 'VEC4', 34962, 'norm'),
              'JOINTS_0': add(m['j'].astype(np.uint8), 5121, 'VEC4', 34962), 'WEIGHTS_0': add(m['w'].astype(np.float32), 5126, 'VEC4', 34962)}
        if 'uv2' in m: at['TEXCOORD_1'] = add(m['uv2'].astype(np.float32), 5126, 'VEC2', 34962)
        f = m['f'].astype(np.uint16 if len(m['v']) < 65535 else np.uint32).ravel()
        ms.append({'name': name, 'primitives': [{'attributes': at, 'indices': add(f, 5123 if f.dtype == np.uint16 else 5125, 'SCALAR', 34963)}]})
    ibi = add(ib, 5126, 'MAT4'); top = [i for i, b in enumerate(bones) if b[1] < 0]
    for i, m in enumerate(ms): nodes.append({'name': m['name'], 'mesh': i, 'skin': 0}); top.append(len(nodes) - 1)
    g = {'asset': {'version': '2.0', 'generator': 'thing-in-the-woods beasts'}, 'scene': 0, 'scenes': [{'nodes': top}], 'nodes': nodes, 'meshes': ms,
         'skins': [{'joints': list(range(len(bones))), 'inverseBindMatrices': ibi}], 'buffers': [{'byteLength': len(buf)}], 'bufferViews': views, 'accessors': acc}
    j = json.dumps(g, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    while len(buf) % 4: buf.append(0)
    with open(path, 'wb') as fh:
        fh.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(buf))); fh.write(struct.pack('<II', len(j), 0x4E4F534A)); fh.write(j)
        fh.write(struct.pack('<II', len(buf), 0x004E4942)); fh.write(buf)

def top4(W):
    i = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, i, 1); w[w < .04] = 0; w /= w.sum(1, keepdims=True); 
    if i.shape[1] < 4: i = np.pad(i, ((0, 0), (0, 4 - i.shape[1]))); w = np.pad(w, ((0, 0), (0, 4 - w.shape[1])))
    return i * (w > 0), w
