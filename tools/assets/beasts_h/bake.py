"""Du modèle sculpté au maillage de jeu : décimation, dépliage, cuisson (normales, couleurs, occlusion, rugosité, lueur)
par projection sur la haute définition, poids d'os, écriture GLB."""
import json, struct
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage
import sculpt as S


# --- maillage de jeu --------------------------------------------------------------------------------
def decimate(v, f, count, keep=None, cap=None):
    """keep : importance 0..1 par sommet (garde plus de triangles) ; cap = (masque, part) : part maximale des triangles laissée au masque."""
    import bpy
    from view import mesh
    me = mesh("hi", v, f)
    ob = bpy.data.objects.new("hi", me)
    bpy.context.scene.collection.objects.link(ob)
    if keep is not None:
        # Première passe régulière : la seconde, pondérée, est lente sur un million de faces.
        n0 = len(S.tris(f))
        if n0 > 260000:
            m = ob.modifiers.new("p", "DECIMATE")
            m.ratio = 220000 / n0
            v, f = _eval(ob)
            _, i = cKDTree(np.asarray(me_co(me))).query(v)
            keep = keep[i]
            cap = cap and (cap[0][i], cap[1])
            bpy.data.objects.remove(ob)
            me = mesh("hi", v, f)
            ob = bpy.data.objects.new("hi", me)
            bpy.context.scene.collection.objects.link(ob)
        g = ob.vertex_groups.new(name="k")
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = count / len(S.tris(f))
    m.use_collapse_triangulate = True
    if keep is not None:
        m.vertex_group = "k"
        m.invert_vertex_group = True
        m.vertex_group_factor = 6. if cap is None else 60.
    k = 1.
    for step in range(6):
        if keep is not None:
            q = np.clip(keep * (1 if cap is None else np.where(cap[0] > .5, k, 1)), 0, 1)
            q = np.clip(np.ceil(q * 50) / 50, 0, 1)
            for x in np.unique(q):
                g.add(np.nonzero(q == x)[0].tolist(), float(x), "REPLACE")
        V, F = _eval(ob)
        if cap is None:
            break
        share = (cap[0][cKDTree(v).query(V[F].mean(1))[1]] > .5).mean()
        print("   part du masque %.2f (niveau %.3f)" % (share, k))
        if share < cap[1] * 1.12 or k < .03:
            break
        k *= .45 if share > cap[1] * 1.4 else .7
    bpy.data.objects.remove(ob)
    # Doublons et triangles nuls retirés.
    k = np.sort(F, 1)
    ok = (k[:, 0] != k[:, 1]) & (k[:, 1] != k[:, 2])
    _, i, c = np.unique(k, axis=0, return_index=True, return_counts=True)
    ok &= np.isin(np.arange(len(F)), i[c == 1])
    F = F[ok]
    u, inv = np.unique(F, return_inverse=True)
    return V[u], inv.reshape(-1, 3)


def me_co(me):
    a = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def _eval(ob):
    import bpy
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    e = ob.evaluated_get(dg).to_mesh()
    e.calc_loop_triangles()
    V = me_co(e).astype(float)
    F = np.empty(len(e.loop_triangles) * 3, np.int32)
    e.loop_triangles.foreach_get("vertices", F)
    return V, F.reshape(-1, 3)


def charts(v, f, n, lim=.22, small=10):
    """Découpe en pièces de peau presque planes : croissance par la normale lissée, relaxation, fusion des miettes."""
    import heapq
    nf = len(f)
    c = v[f].mean(1)
    cr = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    ar = np.linalg.norm(cr, axis=1) + 1e-12
    fn = n[f].sum(1)
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    ed = {}
    nb = [[] for _ in range(nf)]
    for i, t in enumerate(f):
        for k in range(3):
            e = (min(t[k], t[(k + 1) % 3]), max(t[k], t[(k + 1) % 3]))
            if e in ed:
                nb[i].append(ed[e])
                nb[ed[e]].append(i)
            else:
                ed[e] = i

    def grow(seeds, means, extend):
        lab = np.full(nf, -1)
        acc = [m.copy() for m in means]
        q = [(0., s, k) for k, s in enumerate(seeds)]
        heapq.heapify(q)
        cur = 0
        while True:
            while q:
                w, i, k = heapq.heappop(q)
                if lab[i] >= 0:
                    continue
                m = acc[k] / np.linalg.norm(acc[k])
                if fn[i] @ m < lim:
                    continue
                lab[i] = k
                if extend:
                    acc[k] = acc[k] + fn[i] * ar[i]
                for j in nb[i]:
                    if lab[j] < 0:
                        x = fn[j] @ m
                        if x > lim:
                            heapq.heappush(q, (w + (1.02 - x) * np.linalg.norm(c[j] - c[i]), j, k))
            free = np.nonzero(lab < 0)[0]
            if not len(free):
                return lab, seeds
            s = free[np.argmax(ar[free])]
            seeds = list(seeds) + [s]
            acc.append(fn[s] * ar[s])
            heapq.heappush(q, (0., s, len(seeds) - 1))
    lab, seeds = grow([], [], True)
    for _ in range(3):
        k = lab.max() + 1
        means = [np.bincount(lab, fn[:, x] * ar, k) for x in range(3)]
        means = np.stack(means, 1)
        cen = np.stack([np.bincount(lab, c[:, x] * ar, k) for x in range(3)], 1) / np.bincount(lab, ar, k)[:, None]
        o = [r for r in range(k) if (lab == r).sum() >= small]
        seeds = []
        for r in o:
            i = np.nonzero(lab == r)[0]
            seeds.append(i[np.argmin(np.linalg.norm(c[i] - cen[r], axis=1))])
        lab, seeds = grow(seeds, [means[r] for r in o], False)
    # Miettes : rattachées au voisin le plus partagé.
    for _ in range(6):
        cnt = np.bincount(lab)
        ch = False
        for i in np.nonzero(cnt[lab] < small)[0]:
            o = [lab[j] for j in nb[i] if lab[j] != lab[i]]
            if o:
                lab[i] = max(set(o), key=lambda x: (o.count(x), cnt[x]))
                ch = True
        if not ch:
            break
    return lab


def unwrap(v, f, dens=None, nbody=None, kind=None, spikes=(), sn=None, margin=.003):
    """Dépliage : pièces de la peau (coutures + ABF), petites pièces partagées par type ; rend uv par coin (repère glTF)."""
    import bpy
    from view import mesh
    body = kind[f[:, 0]] < 0 if kind is not None else np.ones(len(f), bool)
    fb = f[body]
    lab = charts(v[:nbody], fb, sn if sn is not None else S.normals(v[:nbody], fb))
    me = mesh("lo", v[:nbody], fb)
    assert len(me.polygons) == len(fb)
    ob = bpy.data.objects.new("lo", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    me.uv_layers.new(name="u")
    le = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("edge_index", le)
    lf = np.repeat(np.arange(len(fb)), 3)
    lo_, hi_ = np.full(len(me.edges), 10 ** 9), np.full(len(me.edges), -1)
    np.minimum.at(lo_, le, lab[lf])
    np.maximum.at(hi_, le, lab[lf])
    me.edges.foreach_set("use_seam", lo_ != hi_)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.)
    bpy.ops.object.mode_set(mode="OBJECT")
    u = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", u)
    u = u.reshape(-1, 3, 2).astype(float)
    bpy.data.objects.remove(ob)
    U = np.zeros((len(f), 3, 2))
    U[body] = u
    isl = np.zeros(len(f), int)
    isl[body] = lab
    nl = lab.max() + 1
    # Petites pièces : une île par (type, variante), les autres la recopient.
    rep, copy = {}, []
    if len(spikes):
        fi = np.nonzero(~body)[0]
        k0 = 0
        for i, (a, b, kd) in enumerate(spikes):
            ids = fi[k0:k0 + len(b)]
            k0 += len(b)
            key = (kd, len(b), i % 5)
            L = np.linalg.norm(a[-1] - a[0])
            uv = b_uv(a, b)
            U[ids] = uv
            if key in rep and True:
                copy.append((ids, rep[key]))
                isl[ids] = -1
            else:
                rep[key] = ids
                isl[ids] = nl
                nl += 1
    A3 = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
    for r in range(nl):
        m = isl == r
        if not m.any():
            continue
        e1, e2 = U[m][:, 1] - U[m][:, 0], U[m][:, 2] - U[m][:, 0]
        a2 = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum()
        k = np.sqrt(A3[m].sum() / max(a2, 1e-12)) * (np.average(dens[m], weights=A3[m] + 1e-12) if dens is not None else 1)
        c = U[m].mean((0, 1))
        U[m] = (U[m] - c) * k * .2 + c
    keep = isl >= 0
    # Rangement par Blender : chaque île devient un morceau de maillage séparé.
    kf = np.nonzero(keep)[0]
    me = bpy.data.meshes.new("pk")
    vv = np.concatenate([v[f[kf]].reshape(-1, 3)])
    key = isl[kf].repeat(3) * (len(v) + 1) + f[kf].ravel()
    _, i, inv = np.unique(key, return_index=True, return_inverse=True)
    me = mesh("pk", vv[i], inv.reshape(-1, 3))
    ob = bpy.data.objects.new("pk", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    me.uv_layers.new(name="u")
    me.uv_layers[0].data.foreach_set("uv", U[kf].astype(np.float32).ravel())
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    u = np.empty(len(kf) * 6, np.float32)
    me.uv_layers[0].data.foreach_get("uv", u)
    bpy.data.objects.remove(ob)
    U[kf] = u.reshape(-1, 3, 2)
    for ids, src in copy:
        U[ids] = U[src]
    U[..., 1] = 1 - U[..., 1]
    return U, nl


def b_uv(a, b):
    """uv d'un cône : angle en abscisse, hauteur en ordonnée."""
    ax = a[-1] - a[0]
    L = np.linalg.norm(ax)
    ax = ax / L
    r = len(a) - 2
    n = 0
    # nombre de côtés : première couronne = sommets après 0 de même abscisse approchée
    q = (a - a[0]) @ ax
    u0 = a[1] - a[0] - ax * q[1]
    R = np.linalg.norm(u0) + 1e-9
    u0 = u0 / R
    w0 = np.cross(ax, u0)
    p = a - a[0] - np.outer(q, ax)
    ang = np.arctan2(p @ w0, p @ u0)
    uv = np.zeros((len(b), 3, 2))
    for i, t in enumerate(b):
        h = ang[t].copy()
        sp = [k for k in range(3) if t[k] in (0, len(a) - 1)]
        ok = [k for k in range(3) if k not in sp]
        m = h[ok[0]]
        for k in ok[1:]:
            h[k] = m + (h[k] - m + np.pi) % (2 * np.pi) - np.pi
        if min(h[k] for k in ok) < -np.pi + 1e-3 - .001 or np.mean([h[k] for k in ok]) < -np.pi:
            h += 2 * np.pi
        for k in sp:
            h[k] = np.mean([h[x] for x in ok])
        uv[i, :, 0] = h * R
        uv[i, :, 1] = q[t]
    return uv


class Low:
    """Maillage de jeu éclaté par coin (uv), avec normales lissées et tangentes."""
    def __init__(self, v, f, uv, n=None):
        n = S.normals(v, f) if n is None else n
        c = f.ravel()
        q = np.concatenate([c[:, None].astype(np.int64), np.round(uv.reshape(-1, 2) * 16384).astype(np.int64)], 1)
        _, i, inv = np.unique(q, axis=0, return_index=True, return_inverse=True)
        self.src = c[i]
        self.v, self.n, self.uv = v[c[i]], n[c[i]], uv.reshape(-1, 2)[i].astype(float)
        self.f = inv.reshape(-1, 3)
        self.tan()

    def tan(self):
        v, f, u = self.v, self.f, self.uv
        e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]
        d1, d2 = u[f[:, 1]] - u[f[:, 0]], u[f[:, 2]] - u[f[:, 0]]
        det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
        r = np.where(np.abs(det) < 1e-14, 0, 1 / np.where(det == 0, 1, det))[:, None]
        T = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * r
        B = -(e2 * d1[:, :1] - e1 * d2[:, :1]) * r  # +Y de la normale = vers le haut de l'image
        w = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True)
        nz = lambda x: x / np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-12)
        T, B = nz(T) * w, nz(B) * w
        acc = lambda X: np.stack([np.bincount(f.ravel(), np.repeat(X[:, k], 3), len(v)) for k in range(3)], 1)
        T, B = acc(T), acc(B)
        T = T - self.n * (T * self.n).sum(1, keepdims=True)
        bad = np.linalg.norm(T, axis=1) < 1e-9
        T[bad] = np.cross(self.n[bad], [0.3, .8, .5])
        self.t = nz(T)
        self.s = np.where((np.cross(self.n, self.t) * B).sum(1) < 0, -1., 1.)


def raster(low, res):
    """Texel -> triangle et barycentriques."""
    tid = np.full((res, res), -1, np.int32)
    bc = np.zeros((res, res, 3), np.float32)
    U = low.uv[low.f] * res - .5
    for i, t in enumerate(U):
        x0, y0 = np.floor(t.min(0)).astype(int)
        x1, y1 = np.ceil(t.max(0)).astype(int)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, res - 1), min(y1, res - 1)
        if x1 < x0 or y1 < y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a, b, c = t
        det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(det) < 1e-9:
            continue
        w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / det
        w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / det
        w2 = 1 - w0 - w1
        m = (w0 > -.02) & (w1 > -.02) & (w2 > -.02)
        tid[Y[m], X[m]] = i
        bc[Y[m], X[m]] = np.stack([w0[m], w1[m], w2[m]], 1)
    return tid, bc


def bake(low, hv, hn, attrs, paint, detail, res=1024, eps=.0012, bump=1.):
    """hv/hn/attrs : haute définition. detail(P, A) -> hauteur (m). paint(P, N, A, h) -> (rgb sRGB, rugosité, lueur, ao)."""
    tid, bc = raster(low, res)
    yy, xx = np.nonzero(tid >= 0)
    f = low.f[tid[yy, xx]]
    w = bc[yy, xx].astype(float)
    it = lambda a: (a[f] * w[..., None]).sum(1)
    nz = lambda x: x / np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-12)
    P, N, T = it(low.v), it(low.n), it(low.t)
    N = nz(N)
    T = nz(T)
    B = np.cross(low.n, low.t) * low.s[:, None]
    B = nz(it(B))
    d, i = cKDTree(hv).query(P, k=8, workers=S.WK)
    fc = np.einsum("ijk,ik->ij", hn[i], N)
    g = (fc > .15) * fc.clip(0) / (d + 4e-4) ** 2 + 1e-9 / (d + 1e-4)
    g[:, 6:] *= .5
    g /= g.sum(1, keepdims=True)
    Ph = (hv[i] * g[..., None]).sum(1)
    Nh = nz((hn[i] * g[..., None]).sum(1))
    A = (attrs[i] * g[..., None]).sum(1)
    # Relief fin évalué au texel : normale = N - gradient tangentiel de la hauteur.
    h = detail(Ph, A)
    t1 = nz(np.cross(Nh, np.where(np.abs(Nh[:, 1:2]) < .8, [[0, 1, 0]], [[1, 0, 0]])))
    t2 = np.cross(Nh, t1)
    g1 = (detail(Ph + t1 * eps, A) - h) / eps
    g2 = (detail(Ph + t2 * eps, A) - h) / eps
    lim = np.maximum(1, np.hypot(g1, g2) / 1.6)
    Nd = nz(Nh - (t1 * (g1 / lim)[:, None] + t2 * (g2 / lim)[:, None]) * bump)
    M = np.stack([T, B, N], 2)
    nm = nz(np.linalg.solve(M + np.eye(3) * 1e-9, Nd[..., None])[..., 0])
    nm[:, 2] = nm[:, 2].clip(.12)
    nm = nz(nm)
    rgb, ro, gl, ao = paint(Ph, Nd, A, h)
    im = lambda ch: np.zeros((res, res, ch), np.float32)
    D, Nn, O = im(3), im(3), im(3)
    D[yy, xx] = np.clip(rgb, 0, 1)
    Nn[yy, xx] = nm * .5 + .5
    O[yy, xx] = np.stack([np.clip(ao, 0, 1), np.clip(ro, .05, 1), np.clip(gl, 0, 1)], 1)
    k = ndimage.distance_transform_edt(tid < 0, return_distances=False, return_indices=True)
    D, Nn, O = (x[k[0], k[1]] for x in (D, Nn, O))
    return D, Nn, O, (tid >= 0).mean()


def save(path, img):
    from PIL import Image
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(path, optimize=True)


# --- os ----------------------------------------------------------------------------------------------
class Rig:
    """Os sans hiérarchie dans le GLB (poses globales écrites par le jeu), repos = translation pure."""
    def __init__(self):
        self.names, self.pos, self.par, self.seg, self.rad = [], [], [], [], []

    def add(self, name, pos, par=None, to=None, r=.06):
        """to : bout du segment d'influence (défaut : tête du premier enfant)."""
        self.names.append(name)
        self.pos.append(np.array(pos, float))
        self.par.append(self.names.index(par) if par else -1)
        self.seg.append(None if to is None else np.array(to, float))
        self.rad.append(r)
        return self

    def finish(self):
        for i in range(len(self.names)):
            if self.seg[i] is None:
                ch = [j for j, p in enumerate(self.par) if p == i]
                self.seg[i] = self.pos[ch[0]] if ch else self.pos[i]
        return self

    def dist(self, P):
        D = np.empty((len(P), len(self.names)))
        for i, (a, b, r) in enumerate(zip(self.pos, self.seg, self.rad)):
            ab = b - a
            t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
            D[:, i] = np.linalg.norm(P - a - t[:, None] * ab, axis=1) / r
        return D

    def weights(self, v, f, soft=.55, it=3, fix=None):
        """Étiquette dure (os le plus proche, rapporté à l'épaisseur), mélange aux seuls voisins de la chaîne, lissage."""
        D = self.dist(v)
        lab = D.argmin(1)
        if fix is not None:
            lab = np.where(fix >= 0, fix, lab)
        n = len(self.names)
        nb = np.eye(n, dtype=bool)
        for i, p in enumerate(self.par):
            if p >= 0:
                nb[i, p] = nb[p, i] = True
        nb = nb | ((nb.astype(int) @ nb.astype(int)) > 0)
        d0 = D[np.arange(len(v)), lab]
        W = np.clip(1 - (D - d0[:, None]) / (soft + .35 * d0[:, None]), 0, 1) ** 2 * nb[lab]
        if fix is not None:
            m = fix >= 0
            W[m] = 0
            W[m, fix[m]] = 1
        M = S.lap(f, len(v))
        for _ in range(it):
            W2 = .5 * W + .5 * (M @ W)
            if fix is not None:
                W2[fix >= 0] = W[fix >= 0]
            W = W2
        return top4(W)


def top4(W):
    j = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, j, 1)
    w[w < .02] = 0
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    return j, w


# --- GLB ---------------------------------------------------------------------------------------------
def glb(path, rig, meshes):
    """meshes : [(nom, dict(v, n, t(4), uv, f, j, w, c?))]"""
    J = {"asset": {"version": "2.0", "generator": "tools/assets/beasts_h"}, "scene": 0, "buffers": [{}], "bufferViews": [], "accessors": [],
         "meshes": [], "nodes": [], "skins": [], "scenes": [{"nodes": [0]}], "materials": []}
    blob = bytearray()

    def acc(a, typ, ct, target=None, mm=False, norm=False):
        while len(blob) % 4:
            blob.append(0)
        J["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, **({"target": target} if target else {})})
        blob.extend(a.tobytes())
        d = {"bufferView": len(J["bufferViews"]) - 1, "componentType": ct, "count": len(a) if typ != "SCALAR" else a.size, "type": typ}
        if mm:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        if norm:
            d["normalized"] = True
        J["accessors"].append(d)
        return len(J["accessors"]) - 1
    nb = len(rig.names)
    J["nodes"].append({"name": "Bete", "children": [1] + [2 + nb + i for i in range(len(meshes))]})
    J["nodes"].append({"name": "Os", "children": list(range(2, 2 + nb))})
    for n, p in zip(rig.names, rig.pos):
        J["nodes"].append({"name": n, "translation": [float(x) for x in p]})
    ib = np.tile(np.eye(4, dtype=np.float32), (nb, 1, 1))
    ib[:, 3, :3] = -np.array(rig.pos)
    J["skins"].append({"joints": list(range(2, 2 + nb)), "inverseBindMatrices": acc(ib, "MAT4", 5126), "skeleton": 1})
    for k, (name, m) in enumerate(meshes):
        f4 = lambda x: np.ascontiguousarray(x, np.float32)
        at = {"POSITION": acc(f4(m["v"]), "VEC3", 5126, 34962, True), "NORMAL": acc(f4(m["n"]), "VEC3", 5126, 34962),
              "TEXCOORD_0": acc(f4(m["uv"]), "VEC2", 5126, 34962), "TANGENT": acc(f4(m["t"]), "VEC4", 5126, 34962),
              "JOINTS_0": acc(np.ascontiguousarray(m["j"], np.uint16), "VEC4", 5123, 34962),
              "WEIGHTS_0": acc(f4(m["w"]), "VEC4", 5126, 34962)}
        if "c" in m:
            at["COLOR_0"] = acc(f4(m["c"]), "VEC4", 5126, 34962)
        J["materials"].append({"name": name, "doubleSided": False})
        J["meshes"].append({"name": name, "primitives": [{"attributes": at, "indices": acc(np.ascontiguousarray(m["f"], np.uint32).ravel(), "SCALAR", 5125, 34963), "material": k}]})
        J["nodes"].append({"name": name, "mesh": k, "skin": 0})
    while len(blob) % 4:
        blob.append(0)
    J["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(J, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as o:
        o.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
        o.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        o.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


# --- petites pièces basse définition (dents, griffes, épines) ------------------------------------------
def spike(a, b, r, bend=(0, 0, 0), n=6, rings=3, flat=1., tip=.08):
    """Cône courbe, fermé à la base ; rend v, f."""
    a, b, bend = (np.array(x, float) for x in (a, b, bend))
    ax = (b - a) / max(np.linalg.norm(b - a), 1e-9)
    u = np.cross(ax, [0, 1, 0] if abs(ax[1]) < .9 else [1, 0, 0])
    u /= np.linalg.norm(u)
    w = np.cross(ax, u) * flat
    v = [a - ax * r * .3]
    for i in range(rings):
        t = i / rings
        c = a + (b - a) * t + bend * np.sin(t * np.pi / 2) * t
        rr = r * (1 - t ** 1.6 * (1 - tip))
        for k in range(n):
            h = 2 * np.pi * k / n
            v.append(c + (u * np.cos(h) + w * np.sin(h)) * rr)
    v.append(b + bend)
    f = []
    for k in range(n):
        q = (k + 1) % n
        f.append([0, 1 + q, 1 + k])
        for i in range(rings - 1):
            x, y = 1 + i * n, 1 + (i + 1) * n
            f += [[x + k, x + q, y + q], [x + k, y + q, y + k]]
        f.append([1 + (rings - 1) * n + k, 1 + (rings - 1) * n + q, len(v) - 1])
    return np.array(v), np.array(f)[:, ::-1] if _inside(np.array(v), np.array(f)) else np.array(f)


def _inside(v, f):
    t = v[f]
    return np.einsum("ij,ij->i", t[:, 0], np.cross(t[:, 1], t[:, 2])).sum() < 0 if False else \
        (np.einsum("ij,ij->i", (t.mean(1) - v.mean(0)), np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]))).sum() < 0


def merge(parts):
    V, F, n = [], [], 0
    for v, f in parts:
        V.append(v)
        F.append(np.asarray(f) + n)
        n += len(v)
    return np.vstack(V), np.vstack(F)


def dense(v, f, step=.004):
    """Échantillonne finement un petit maillage pour la cuisson (points, normales lissées)."""
    n = S.normals(v, f)
    P, N = [], []
    for t in f:
        a, b, c = v[t]
        k = int(np.clip(max(np.linalg.norm(b - a), np.linalg.norm(c - a)) / step, 1, 24))
        g = np.array([(i, j) for i in range(k + 1) for j in range(k + 1 - i)]) / k
        w = np.stack([1 - g.sum(1), g[:, 0], g[:, 1]], 1)
        P.append(w @ v[t])
        N.append(w @ n[t])
    P, N = np.vstack(P), np.vstack(N)
    return P, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
