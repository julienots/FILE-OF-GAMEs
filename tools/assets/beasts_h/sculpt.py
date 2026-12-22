"""Atelier de sculpture procédurale (numpy/scipy) : champs de distance, surface nets creux, bruits, courbes,
veines qui marchent sur la peau, plis, occlusion. Tout est en mètres, repère du jeu (Y haut, avant = -Z)."""
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage, sparse

FAR = .11  # au-delà, les champs saturent (sinon les requêtes lointaines coûtent cher)
WK = 2  # fils au plus (machine partagée)

# --- bruit ---------------------------------------------------------------------------------------
_rng = np.random.default_rng(7)
_NV = 64
_vol = _rng.random((_NV, _NV, _NV)).astype(np.float32)


def noise(P, s, o=0.):
    """Bruit de valeur lissé, -1..1, longueur d'onde s (m)."""
    q = np.asarray(P, np.float32) / s + np.float32([o * 17.13 + 5.2, o * 9.71 + 11.7, o * 23.57 + 3.1])
    i = np.floor(q).astype(np.int32)
    f = q - i
    f = f * f * f * (f * (f * 6 - 15) + 10)
    i &= _NV - 1
    j = (i + 1) & (_NV - 1)
    V = _vol
    x0, y0, z0, x1, y1, z1 = i[:, 0], i[:, 1], i[:, 2], j[:, 0], j[:, 1], j[:, 2]
    fx, fy, fz = f[:, 0], f[:, 1], f[:, 2]
    a = V[x0, y0, z0] * (1 - fx) + V[x1, y0, z0] * fx
    b = V[x0, y1, z0] * (1 - fx) + V[x1, y1, z0] * fx
    c = V[x0, y0, z1] * (1 - fx) + V[x1, y0, z1] * fx
    d = V[x0, y1, z1] * (1 - fx) + V[x1, y1, z1] * fx
    return ((a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz) * 2 - 1


def fbm(P, s, n=4, o=0., g=.5):
    r, a, t = 0., 1., 0.
    for k in range(n):
        r = r + a * noise(P, s / 2.03 ** k, o + k * 3.3)
        t += a
        a *= g
    return r / t


def ridge(P, s, n=3, o=0.):
    """Crêtes fines (0..1) : veinules, craquelures."""
    r, a, t = 0., 1., 0.
    for k in range(n):
        r = r + a * (1 - np.abs(noise(P, s / 2.1 ** k, o + k * 5.1)) * 2).clip(0)
        t += a
        a *= .5
    return r / t


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    t = np.asarray(t)
    if np.ndim(a) and np.shape(a)[-1] == 3 or np.ndim(b) and np.shape(b)[-1] == 3:
        t = t[..., None]
    return a + (np.asarray(b) - np.asarray(a)) * t


def cells(P, s, o=0, k=2):
    """Bruit cellulaire : distances (en s) aux k plus proches germes et indice du premier."""
    P = np.asarray(P)
    lo, hi = P.min(0) - s, P.max(0) + s
    n = np.ceil((hi - lo) / s).astype(int)
    r = np.random.default_rng(100 + int(o))
    G = np.stack(np.meshgrid(*[np.arange(x) for x in n], indexing="ij"), -1).reshape(-1, 3)
    if len(G) > 3e6:
        t0 = cKDTree(P[::50])
        d, _ = t0.query(lo + (G + .5) * s, distance_upper_bound=3 * s, workers=WK)
        G = G[np.isfinite(d)]
    C = lo + (G + r.random(G.shape)) * s
    d, i = cKDTree(C).query(P, k=k, workers=WK)
    return d / s, i[:, 0]


# --- courbes et primitives -------------------------------------------------------------------------
def curve(pts, step=.004, closed=False):
    """Catmull-Rom échantillonnée ; rend points et paramètre 0..1 (abscisse) + paramètre par nœud."""
    p = np.asarray(pts, float)
    if len(p) == 2:
        n = max(2, int(np.linalg.norm(p[1] - p[0]) / step))
        t = np.linspace(0, 1, n)
        return p[0] + (p[1] - p[0]) * t[:, None], t
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out, par = [], []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        n = max(2, int(np.linalg.norm(c - b) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - 3 * c + d - a) * t ** 3))
        par.append((i - 1 + t[:, 0]) / (len(p) - 1))
    out.append(p[-1:])
    par.append([1.])
    return np.vstack(out), np.concatenate(par)


def radii(r, t):
    r = np.asarray(r, float)
    if r.ndim == 0:
        return np.full(len(t), float(r))
    x = np.linspace(0, 1, len(r))
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(x, r)(t) if len(r) > 2 else np.interp(t, x, r)


class Tube:
    """Boyau de rayon variable le long d'une courbe ; flat aplatit selon un axe monde."""
    def __init__(self, pts, r, flat=None, step=.004):
        self.c, self.t = curve(pts, step)
        self.r = radii(r, self.t)
        self.flat = None
        if flat is not None:
            ax, k = np.array(flat[0], float), flat[1]
            self.flat = (ax / np.linalg.norm(ax), k)
        m = self.r.max() * 1.05
        self.lo, self.hi = self.c.min(0) - m, self.c.max(0) + m
        c = self.c
        if self.flat:
            c = self._sq(c)
        self.tree = cKDTree(c)

    def _sq(self, p):
        a, k = self.flat
        return p + np.outer(p @ a, a) * (1 / k - 1)

    def d(self, P):
        q = self._sq(P) if self.flat else P
        d, i = self.tree.query(q, k=4, workers=WK, distance_upper_bound=self.r.max() + FAR)
        b = i >= len(self.r)
        e = np.where(b, .5, d - self.r[np.where(b, 0, i)]).min(1)
        return e * (self.flat[1] if self.flat else 1.)


class Ball:
    def __init__(self, c, r, R=None):
        self.c, self.r = np.array(c, float), np.broadcast_to(np.array(r, float), 3).copy()
        self.R = np.eye(3) if R is None else R
        m = self.r.max()
        self.lo, self.hi = self.c - m, self.c + m

    def d(self, P):
        q = (P - self.c) @ self.R
        k0 = np.linalg.norm(q / self.r, axis=1)
        k1 = np.linalg.norm(q / self.r ** 2, axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


class Solid:
    """Maillage fermé (corps MakeHuman subdivisé) vu comme champ de distance ; grow l'épaissit ou l'amincit."""
    def __init__(self, v, n, grow=0.):
        self.v, self.n, self.grow = v, n, grow
        self.tree = cKDTree(v)
        self.lo, self.hi = v.min(0), v.max(0)

    def d(self, P):
        d, i = self.tree.query(P, k=3, workers=WK, distance_upper_bound=FAR)
        far = i[:, 2] >= len(self.v)
        i[far] = 0
        d[far] = FAR
        q = P[:, None] - self.v[i]
        dn = np.einsum("ijk,ijk->ij", q, self.n[i])
        w = 1 / (d + 1e-5) ** 2
        s = (dn * w).sum(1) / w.sum(1)
        near = d[:, 0] < .03
        g = self.grow(P, i[:, 0]) if callable(self.grow) else self.grow
        return np.where(far, FAR, np.where(near, s, np.sign(s) * d[:, 0]) - g)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


class Field:
    def __init__(self):
        self.ops = []

    def add(self, prim, k=.02):
        self.ops.append((0, prim, k))
        return self

    def cut(self, prim, k=.01):
        self.ops.append((1, prim, k))
        return self

    def __call__(self, P, pad=.12):
        out = np.full(len(P), .5)
        for kind, pr, k in self.ops:
            m = np.all((P > pr.lo - pad) & (P < pr.hi + pad), 1)
            if not m.any():
                continue
            d = pr.d(P[m])
            out[m] = smin(out[m], d, k) if kind == 0 else -smin(-out[m], d, k)
        return out

    def bounds(self):
        a = [o for o in self.ops if o[0] == 0]
        return np.min([o[1].lo for o in a], 0) - .05, np.max([o[1].hi for o in a], 0) + .05


def nets(F, h=.005, B=4):
    """Surface nets creux : blocs actifs seulement. Rend sommets et quads orientés vers l'extérieur."""
    lo, hi = F.bounds()
    H = h * B * 4
    n = np.ceil((hi - lo) / H).astype(int)
    G = np.stack(np.meshgrid(*[np.arange(x) for x in n], indexing="ij"), -1).reshape(-1, 3)
    G = G[np.abs(F(lo + (G + .5) * H)) < max(H * 1.1, FAR * .95)]
    for _ in range(2):   # deux raffinements : on ne garde que les blocs proches de la peau
        H /= 2
        n = n * 2
        G = (G[:, None] * 2 + np.array([[x, y, z] for x in (0, 1) for y in (0, 1) for z in (0, 1)])[None]).reshape(-1, 3)
        G = G[np.abs(F(lo + (G + .5) * H)) < H * 1.0 + .004]
    loc = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij"), -1).reshape(-1, 3)
    D = (n + 2) * B
    lin = lambda q: (q[:, 0].astype(np.int64) * D[1] + q[:, 1]) * D[2] + q[:, 2]
    bl = lambda q: (q[:, 0].astype(np.int64) * (n[1] + 2) + q[:, 1]) * (n[2] + 2) + q[:, 2]
    ev = lambda I: np.concatenate([F(lo + I[i:i + 1000000] * h) for i in range(0, len(I), 1000000)]).astype(np.float32)
    N27 = np.array([[x, y, z] for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if x or y or z])
    have, Is, vs, new = np.unique(bl(G)), [], [], G
    while len(new):
        I = (new[:, None] * B + loc[None]).reshape(-1, 3)
        v = ev(I)
        Is.append(I)
        vs.append(v)
        # Les mélanges lissés gonflent |d| : on complète les blocs voisins de toute surface réellement rencontrée.
        J = I[np.abs(v) < h * 2.2]
        k = np.empty(0, np.int64)
        for o in N27:
            c = (J + o * 2) // B
            k = np.union1d(k, np.unique(bl(c[np.all((c >= 0) & (c < n), 1)])))
        k = np.setdiff1d(k, have)
        have = np.union1d(have, k)
        new = np.stack([k // (n[2] + 2) // (n[1] + 2), k // (n[2] + 2) % (n[1] + 2), k % (n[2] + 2)], 1)
    I, val = np.vstack(Is), np.concatenate(vs)
    L = lin(I)
    o = np.argsort(L)
    L, I, val = L[o], I[o], val[o]

    def find(q):
        k = np.searchsorted(L, q)
        k[k >= len(L)] = 0
        return np.where(L[k] == q, k, -1)
    cor = np.array([[x, y, z] for x in (0, 1) for y in (0, 1) for z in (0, 1)])
    off = (cor[:, 0] * D[1] + cor[:, 1]) * D[2] + cor[:, 2]
    K = np.stack([find(L + x) for x in off], 1)
    ok = (K >= 0).all(1)
    s = np.where(K >= 0, val[K], 0) < 0
    act = ok & s.any(1) & ~s.all(1)
    cid = np.full(len(L), -1, np.int64)
    cid[act] = np.arange(act.sum())
    Ka = K[act]
    va = val[Ka]
    acc = np.zeros((len(Ka), 3))
    cnt = np.zeros(len(Ka))
    for a in range(8):
        for b in range(a + 1, 8):
            if np.abs(cor[a] - cor[b]).sum() != 1:
                continue
            m = (va[:, a] < 0) != (va[:, b] < 0)
            t = va[m, a] / (va[m, a] - va[m, b])
            acc[m] += cor[a] + (cor[b] - cor[a]) * t[:, None]
            cnt[m] += 1
    V = lo + (I[act] + acc / cnt[:, None]) * h
    quads = []
    st = [D[1] * D[2], D[2], 1]
    for ax in range(3):
        nb = find(L + st[ax])
        m = (nb >= 0)
        sg = val < 0
        e = m & (sg != np.where(m, sg[nb], False))
        i = np.nonzero(e)[0]
        u, w = st[(ax + 1) % 3], st[(ax + 2) % 3]
        q = [find(L[i] - x) for x in (0, u, u + w, w)]
        g = np.all([x >= 0 for x in q], 0)
        c4 = np.stack([np.where(x >= 0, cid[x], -1) for x in q], 1)
        g &= (c4 >= 0).all(1)
        c4, ins = c4[g], sg[i][g]
        c4[~ins] = c4[~ins][:, ::-1]
        quads.append(c4)
    Q = np.vstack(quads)
    # On jette les miettes.
    A = sparse.coo_matrix((np.ones(len(Q) * 3), (np.r_[Q[:, 0], Q[:, 1], Q[:, 2]], np.r_[Q[:, 1], Q[:, 2], Q[:, 3]])), (len(V), len(V)))
    nc, lab = sparse.csgraph.connected_components(A, False)
    big = np.bincount(lab) > max(400, len(V) * .004)
    keep = big[lab]
    re = np.cumsum(keep) - 1
    Q = re[Q[keep[Q].all(1)]]
    return V[keep], Q


# --- maillage --------------------------------------------------------------------------------------
def tris(f):
    f = np.asarray(f)
    return f if f.shape[1] == 3 else np.vstack([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])


def normals(v, f):
    t = tris(f)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    r = np.stack([np.bincount(t.ravel(), np.repeat(n[:, k], 3), len(v)) for k in range(3)], 1)
    return r / np.maximum(np.linalg.norm(r, axis=1, keepdims=True), 1e-12)


def lap(f, n):
    t = tris(f)
    i = np.r_[t[:, 0], t[:, 1], t[:, 2]]
    j = np.r_[t[:, 1], t[:, 2], t[:, 0]]
    A = sparse.coo_matrix((np.ones(len(i) * 2, np.float32), (np.r_[i, j], np.r_[j, i])), (n, n)).tocsr()
    A.data[:] = 1
    d = np.asarray(A.sum(1)).ravel()
    return sparse.diags(1 / np.maximum(d, 1)).dot(A).astype(np.float32)


def smooth(v, M, n=4, a=.5, b=-.53):
    v = np.asarray(v, np.float32)
    for _ in range(n):
        v = v + a * (M @ v - v)
        if b:
            v = v + b * (M @ v - v)
    return v


def blur(x, M, n=8):
    for _ in range(n):
        x = .5 * x + .5 * (M @ x)
    return x


def subdiv(v, f, vt, ft, lv=3):
    """Catmull-Clark via Blender ; rend sommets, quads, uv par sommet (un coin au hasard)."""
    import bpy
    from view import mesh
    me = mesh("s", v, f)
    u = me.uv_layers.new(name="u")
    u.data.foreach_set("uv", vt[ft].astype(np.float32).ravel())
    ob = bpy.data.objects.new("s", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("s", "SUBSURF")
    m.levels = lv
    dg = bpy.context.evaluated_depsgraph_get()
    e = ob.evaluated_get(dg).to_mesh()
    n = len(e.vertices)
    V = np.empty(n * 3, np.float32)
    e.vertices.foreach_get("co", V)
    Lp = np.empty(len(e.loops), np.int32)
    e.loops.foreach_get("vertex_index", Lp)
    U = np.empty(len(e.loops) * 2, np.float32)
    e.uv_layers[0].data.foreach_get("uv", U)
    U = U.reshape(-1, 2)
    uv = np.zeros((n, 2), np.float32)
    uv[Lp] = U
    V = V.reshape(-1, 3).astype(float)
    F = Lp.reshape(-1, 4)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return V, F, uv


# --- lignes sur la peau ---------------------------------------------------------------------------
class Lines:
    """Paquet de courbes ; near(P) rend distance / rayon local, rayon, et numéro de courbe."""
    def __init__(self):
        self.p, self.r, self.k = [], [], []

    def add(self, pts, r, step=.004, raw=False):
        if raw:
            c, t = np.asarray(pts), np.linspace(0, 1, len(pts))
        else:
            c, t = curve(pts, step)
        self.p.append(c)
        self.r.append(radii(r, t))
        self.k.append(np.full(len(c), len(self.k)))
        return self

    def near(self, P, far=.2):
        if not self.p:
            return np.full(len(P), 1e3), np.zeros(len(P)), np.zeros(len(P), int)
        p, r, k = np.vstack(self.p), np.concatenate(self.r), np.concatenate(self.k)
        d, i = cKDTree(p).query(P, distance_upper_bound=far, workers=WK)
        b = i >= len(p)
        i[b] = 0
        d[b] = 1e3
        return d, r[i], k[i]


def walk(V, N, tree, start, dirn, length, rng, step=.008, wob=.55, r0=.006, branch=.1, lines=None, depth=0, pull=None, stay=None):
    """Veine qui rampe à la surface depuis start et se ramifie."""
    lines = Lines() if lines is None else lines
    _, i = tree.query(start)
    p, n = V[i], N[i]
    d = np.array(dirn, float)
    path, turn = [p], 0.
    m = int(length / step)
    for s in range(m):
        d = d - n * (d @ n)
        d /= max(np.linalg.norm(d), 1e-9)
        turn = turn * .82 + rng.normal() * wob * .42
        side = np.cross(n, d)
        d = d * np.cos(turn * .5) + side * np.sin(turn * .5)
        if pull is not None:
            d = d + np.array(pull) * .12
        _, i = tree.query(p + d * step)
        p, n = V[i], N[i]
        if stay is not None and not stay(p):
            break
        path.append(p)
        if depth < 3 and rng.random() < branch and s > 3 and s < m - 4:
            sg = rng.choice([-1, 1])
            dd = d * np.cos(.7) + side * np.sin(.7) * sg
            walk(V, N, tree, p, dd, (length - s * step) * rng.uniform(.35, .75), rng, step, wob, r0 * (1 - .6 * s / m) * .7,
                 branch, lines, depth + 1, pull, stay)
    if len(path) > 4:
        q = np.array(path)
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
        lines.add(q[::2] if len(q) > 6 else q, [r0, r0 * .75, r0 * .3], step=.003)
    return lines


# --- occlusion ------------------------------------------------------------------------------------
class Occ:
    """Occlusion multi-échelle à partir du volume occupé."""
    def __init__(self, F, h=.018, extra=None):
        lo, hi = F.bounds()
        lo, hi = lo - .3, hi + .3
        n = np.ceil((hi - lo) / h).astype(int)
        G = np.stack(np.meshgrid(*[np.arange(x) for x in n], indexing="ij"), -1).reshape(-1, 3)
        v = np.concatenate([F(lo + G[i:i + 1000000] * h) for i in range(0, len(G), 1000000)])
        o = ss(h * .7, -h * .7, v).reshape(n).astype(np.float32)
        # l'intérieur lointain (d non évalué) reste occupé : on rebouche.
        o = np.maximum(o, ndimage.binary_fill_holes(o > .5))
        if extra is not None and len(extra):
            q = ((extra - lo) / h).round().astype(int)
            q = q[np.all((q >= 0) & (q < n), 1)]
            o[q[:, 0], q[:, 1], q[:, 2]] = np.maximum(o[q[:, 0], q[:, 1], q[:, 2]], .75)
        y = lo[1] + np.arange(n[1]) * h
        o[:, y < -.02] = np.maximum(o[:, y < -.02], .55)  # le sol
        self.lo, self.h, self.o = lo, h, o

    def at(self, P, N, rs=(.03, .07, .15, .3), gain=1.):
        r = np.ones(len(P))
        for q in rs:
            b = ndimage.gaussian_filter(self.o, q * .55 / self.h)
            x = ((P + N * q * .9 - self.lo) / self.h).T
            r *= 1 - gain * .62 * np.clip(ndimage.map_coordinates(b, x, order=1, mode="nearest") * 1.5, 0, 1)
        return r
