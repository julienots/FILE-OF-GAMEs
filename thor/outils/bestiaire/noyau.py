"""Bestiaire de THOR, noyau : maillages, décimation, dépliage, cuisson, peinture en 3D, occlusion.
Repère unique partout : celui de Godot/glTF (y en haut, la créature regarde vers +Z, sa gauche est +X). Mètres."""
import os, math, json, time, numpy as np, numba as nb
from PIL import Image
from scipy import ndimage, sparse
from scipy.spatial import cKDTree
Image.MAX_IMAGE_PIXELS = None
nb.set_num_threads(2)
ICI = os.path.dirname(os.path.abspath(__file__)); THOR = os.path.dirname(os.path.dirname(ICI)); SORTIE = os.environ.get("BETE_SORTIE", THOR) # atelier temporaire : le jeu ne voit jamais un état à moitié écrit
TMP = os.environ.get("BETE_TMP", "/tmp/claude-0/s/447737256512/scratchpad/bete"); PBR = os.environ.get("ISKAR_NPM", "/opt/npm") + "/aframe-enviropacks/package/asset/"
os.environ.setdefault("ISKAR_NPM", "/opt/npm")

# --- petites fonctions ---------------------------------------------------------------------------------------------
def sm(a, b, x): t = np.clip((np.asarray(x, np.float32) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def norm(v): v = np.asarray(v); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def lin(a): a = np.asarray(a, np.float32); return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4).astype(np.float32)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * np.maximum(x, 1e-9) ** (1 / 2.4) - .055).astype(np.float32)
def rgb(h): return lin(np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255)
def lisere(d, l): return np.exp(-(np.asarray(d) / l) ** 2)
def seg(P, a, b):
    """Paramètre le long du segment et distance."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1); return t, np.linalg.norm(P - a - t[..., None] * d, axis=-1)

@nb.njit(parallel=True, fastmath=True, cache=True)
def _bruit(P, f, g, o):
    for a in nb.prange(P.shape[0]):
        q0, q1, q2 = P[a, 0] * f, P[a, 1] * f, P[a, 2] * f; b0, b1, b2 = math.floor(q0), math.floor(q1), math.floor(q2); t0, t1, t2 = q0 - b0, q1 - b1, q2 - b2
        t0 = t0 * t0 * t0 * (t0 * (t0 * 6 - 15) + 10); t1 = t1 * t1 * t1 * (t1 * (t1 * 6 - 15) + 10); t2 = t2 * t2 * t2 * (t2 * (t2 * 6 - 15) + 10); s = 0.
        for c in range(8):
            d0, d1, d2 = c & 1, c >> 1 & 1, c >> 2; h = ((int(b0) + d0) * 374761393 + (int(b1) + d1) * 668265263 + (int(b2) + d2) * 2147483647 + g * 1274126177) & 0xffffffff
            h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff; h = (h ^ (h >> 16)) & 0xffff; s += h / 65535. * (t0 if d0 else 1 - t0) * (t1 if d1 else 1 - t1) * (t2 if d2 else 1 - t2)
        o[a] = s
def bruit(P, f, g=0): q = np.ascontiguousarray(np.asarray(P, np.float32).reshape(-1, 3)); o = np.empty(len(q), np.float32); _bruit(q, float(f), int(g), o); return o.reshape(np.shape(P)[:-1])
def fbm(P, f, n=4, g=0): return sum(bruit(P, f * 2.03 ** i, g + i * 7) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))
@nb.njit(parallel=True, fastmath=True, cache=True)
def _cell(P, f, g, o):
    for a in nb.prange(P.shape[0]):
        q0, q1, q2 = P[a, 0] * f, P[a, 1] * f, P[a, 2] * f; b0, b1, b2 = int(math.floor(q0)), int(math.floor(q1)), int(math.floor(q2)); m1 = 9.; m2 = 9.; ident = 0.
        for i in range(-1, 2):
            for j in range(-1, 2):
                for k in range(-1, 2):
                    h = ((b0 + i) * 374761393 + (b1 + j) * 668265263 + (b2 + k) * 2147483647 + g * 1274126177) & 0xffffffff; h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff; h = ((h ^ (h >> 16)) * 668265263) & 0xffffffff
                    x = b0 + i + (h & 1023) / 1023. - q0; y = b1 + j + (h >> 10 & 1023) / 1023. - q1; z = b2 + k + (h >> 20 & 1023) / 1023. - q2; d = x * x + y * y + z * z
                    if d < m1: m2 = m1; m1 = d; ident = (h >> 5 & 0xffff) / 65535.
                    elif d < m2: m2 = d
        o[a, 0] = math.sqrt(m1); o[a, 1] = math.sqrt(m2); o[a, 2] = ident
def cellules(P, f, g=0):
    """Worley : distance au premier germe, au second, identité de la cellule."""
    q = np.ascontiguousarray(np.asarray(P, np.float32).reshape(-1, 3)); o = np.empty((len(q), 3), np.float32); _cell(q, float(f), int(g), o); return np.moveaxis(o.reshape(np.shape(P)[:-1] + (3,)), -1, 0)
def craquelures(P, f, l, g=0, tors=.35):
    """Réseau de fissures : 1 au creux, 0 ailleurs ; l = largeur relative à la cellule. Largeur irrégulière."""
    Q = P + (np.stack([fbm(P, f * 1.7, 3, g + 31 + i) for i in range(3)], -1) - .5) * (tors * 2 / f); a, b, _ = cellules(Q, f, g); w = l * (.25 + 1.5 * bruit(P, f * .9, g + 5)); return 1 - sm(0, 1, (b - a) / np.maximum(w, 1e-4))

# --- maillages -----------------------------------------------------------------------------------------------------
class Mail:
    def __init__(s, V, T, U=None, **at): s.V, s.T, s.U, s.at = np.asarray(V, np.float64), np.asarray(T, np.int64).reshape(-1, 3), U, at
    def copie(s): return Mail(s.V.copy(), s.T.copy(), None if s.U is None else s.U.copy(), **{k: v.copy() for k, v in s.at.items()})
    def normales(s):
        a, b, c = (s.V[s.T[:, i]] for i in range(3)); n = np.cross(b - a, c - a); N = np.zeros_like(s.V)
        for i in range(3): N += np.stack([np.bincount(s.T[:, i], n[:, k], len(s.V)) for k in range(3)], 1)
        return norm(N)
    def aretes(s): e = np.sort(np.concatenate([s.T[:, [0, 1]], s.T[:, [1, 2]], s.T[:, [2, 0]]]), 1); return np.unique(e, axis=0)
    def lisser(s, n=1, f=.5, w=None):
        e = s.aretes(); N = len(s.V); A = sparse.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (N, N)).tocsr(); d = np.maximum(np.asarray(A.sum(1)).ravel(), 1)[:, None]; w = 1. if w is None else np.asarray(w)[:, None]
        for _ in range(n):
            for k in (f, -f * 1.04): s.V = s.V + w * k * (A @ s.V / d - s.V)
        return s
    def garder(s, m):
        """m : masque de sommets ; garde les triangles entièrement dedans."""
        t = s.T[m[s.T].all(1)]; return Mail(s.V, t, None, **s.at).compact()
    def compact(s): u, i = np.unique(s.T, return_inverse=True); return Mail(s.V[u], i.reshape(-1, 3), None, **{k: v[u] for k, v in s.at.items()})
    def __len__(s): return len(s.T)
def souder(V, T, tol=1e-6):
    k = np.round(V / tol).astype(np.int64); u, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); T = inv.ravel()[T]; g = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2]); return V[ix], T[g]
def unir(L, cles=None):
    o = 0; V, T = [], []; ks = set.union(*[set(m.at) for m in L]) if L else set()
    for m in L: V.append(m.V); T.append(m.T + o); o += len(m.V)
    at = {}
    for k in ks:
        r = next(m.at[k] for m in L if k in m.at); at[k] = np.concatenate([m.at.get(k, np.zeros((len(m.V),) + r.shape[1:], r.dtype)) for m in L])
    return Mail(np.concatenate(V), np.concatenate(T), None, **at)
def composantes(m): e = m.aretes(); n = len(m.V); return sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)

_bpy = None
def bpy_():
    global _bpy
    if _bpy is None:
        import bpy; _bpy = bpy; bpy.ops.wm.read_factory_settings(use_empty=True)
    return _bpy
def B(V): V = np.asarray(V); return np.stack([V[..., 0], -V[..., 2], V[..., 1]], -1)
def G(V): V = np.asarray(V); return np.stack([V[..., 0], V[..., 2], -V[..., 1]], -1)
def vers_bpy(m, nom="m", uv=None):
    bpy = bpy_(); me = bpy.data.meshes.new(nom); n = len(m.T); me.vertices.add(len(m.V)); me.vertices.foreach_set("co", B(m.V).astype(np.float32).ravel()); me.loops.add(n * 3); me.loops.foreach_set("vertex_index", m.T.astype(np.int32).ravel()); me.polygons.add(n); me.polygons.foreach_set("loop_start", np.arange(0, n * 3, 3, dtype=np.int32))
    try: me.polygons.foreach_set("loop_total", np.full(n, 3, np.int32))
    except Exception: pass
    if uv is not None: l = me.uv_layers.new(name="uv"); l.data.foreach_set("uv", np.asarray(uv, np.float32).ravel())
    me.update(calc_edges=True); me.polygons.foreach_set("use_smooth", np.ones(n, bool)); ob = bpy.data.objects.new(nom, me); bpy.context.scene.collection.objects.link(ob); return ob
def de_bpy(ob):
    bpy = bpy_(); dg = bpy.context.evaluated_depsgraph_get(); me = ob.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); V = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", V); T = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get("vertices", T); return Mail(G(V.reshape(-1, 3)), T.reshape(-1, 3))
def decimer(m, n, imp=None, fac=1.):
    """Réduit à n triangles ; imp : importance par sommet (0 normale, 1 préservée)."""
    if len(m.T) <= n: return m.copie()
    bpy = bpy_(); m = Mail(*souder(m.V, m.T)) if imp is None else m; ob = vers_bpy(m)
    if imp is not None:
        g = ob.vertex_groups.new(name="g"); q = np.round((1 - np.clip(imp, 0, 1)) * 20).astype(int)
        for k in range(1, 21): i = np.nonzero(q == k)[0]; g.add(i.tolist(), k / 20, "REPLACE") if len(i) else None
    d = ob.modifiers.new("d", "DECIMATE"); d.ratio = n / len(m.T); d.use_collapse_triangulate = True
    if imp is not None: d.vertex_group = "g"; d.vertex_group_factor = fac
    r = de_bpy(ob); k = len(r.T); lo, hi_ = 0., 1.
    for _ in range(9):
        if abs(k - n) < n * .025: break
        if k > n: hi_ = d.ratio
        else: lo = d.ratio
        v = d.ratio * n / k; d.ratio = v if lo < v < hi_ else (lo + hi_) / 2; r = de_bpy(ob); k = len(r.T)
    bpy.data.objects.remove(ob, do_unlink=True); return nettoyer(r)
def loupe(L):
    """L : [(centre, rayon, grossissement)]. Déformation lisse qui agrandit certaines régions ; renvoie V -> (V gonflé, échelle locale)."""
    def f(V):
        D = np.zeros_like(V); s = np.ones(len(V))
        for c, r, g in L: d = V - np.asarray(c, float); k = np.exp(-(np.linalg.norm(d, axis=1) / r) ** 4) * (g - 1); D += d * k[:, None]; s += k
        return V + D, s
    return f
def decimer_l(m, n, L):
    """Décimation qui garde plus de triangles dans les régions sous la loupe, sans groupe de sommets."""
    f = loupe(L); P, s = f(m.V); q = decimer(Mail(P, m.T), n); d, i = cKDTree(P).query(q.V, k=4, workers=2); w = 1 / (d + 1e-7) ** 2; w /= w.sum(1, keepdims=True); return Mail((w[..., None] * (m.V[i] + (q.V[:, None] - P[i]) / s[i][..., None])).sum(1), q.T)
def nettoyer(m, mini=8):
    """Retire triangles dégénérés, doublons et miettes."""
    V, T = souder(m.V, m.T, 1e-5); _, i = np.unique(np.sort(T, 1), axis=0, return_index=True); m = Mail(V, T[np.sort(i)]); n, c = composantes(m); k = np.bincount(c[m.T[:, 0]], minlength=n); return Mail(m.V, m.T[k[c[m.T[:, 0]]] >= mini]).compact()
def voxel(m, pas, lisse=2):
    """Fusion en un seul volume (remaillage voxel de Blender)."""
    bpy = bpy_(); ob = vers_bpy(m); r = ob.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = pas; o = de_bpy(ob); bpy.data.objects.remove(ob, do_unlink=True); return o.lisser(lisse) if lisse else o
def subdiviser(m, n=1):
    bpy = bpy_(); ob = vers_bpy(m); s = ob.modifiers.new("s", "SUBSURF"); s.levels = n; o = de_bpy(ob); bpy.data.objects.remove(ob, do_unlink=True); return o
def deplier(m, S, marge=4, gros=None):
    """Dépliage xatlas. gros : fonction (V) -> positions gonflées, pour donner plus de texels au visage."""
    import xatlas
    V = gros(m.V) if gros else m.V; a = xatlas.Atlas(); a.add_mesh((V - V.mean(0)).astype(np.float32), m.T.astype(np.uint32)); c = xatlas.ChartOptions(); c.max_iterations = 2; c.max_cost = 4.; c.normal_deviation_weight = 1.2; p = xatlas.PackOptions(); p.resolution = S; p.padding = marge; p.bilinear = True; p.bruteForce = len(m.T) < 9000
    a.generate(c, p); vm, ix, uv = a[0]
    if a.atlas_count > 1: # tout n'a pas tenu : réduire l'échelle
        k = a.texels_per_unit
        for _ in range(12):
            k *= .95; p.texels_per_unit = k; a.generate(c, p)
            if a.atlas_count == 1: break
        vm, ix, uv = a[0]
    ix = ix.astype(np.int64).reshape(-1, 3); uv = np.asarray(uv, np.float64) * [a.width, a.height] / max(a.width, a.height)
    if not np.array_equal(vm[ix].astype(np.int64), m.T): raise RuntimeError("ordre des triangles modifié par xatlas")
    m.U = uv[ix]; print("  dépliage : %d îlots, %dx%d, rempli à %.0f %%" % (a.chart_count, a.width, a.height, 100 * a.utilization if np.isscalar(a.utilization) else 100 * float(np.ravel(a.utilization)[0]))); return m

# --- relevé des texels -----------------------------------------------------------------------------------------------
@nb.njit(cache=True, fastmath=True)
def _raster(U, S, ti, bc):
    for t in range(U.shape[0]):
        x0, y0, x1, y1, x2, y2 = U[t, 0, 0] * S, U[t, 0, 1] * S, U[t, 1, 0] * S, U[t, 1, 1] * S, U[t, 2, 0] * S, U[t, 2, 1] * S; d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-12: continue
        for j in range(max(0, int(min(y0, y1, y2) - 1.5)), min(S, int(max(y0, y1, y2) + 2.5))):
            for i in range(max(0, int(min(x0, x1, x2) - 1.5)), min(S, int(max(x0, x1, x2) + 2.5))):
                px, py = i + .5, j + .5; a = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / d; b = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / d; c = 1 - a - b
                # marge d'environ un demi-texel autour du triangle, le dedans restant prioritaire
                h = min(a, b, c)
                if h < 0:
                    e = max(abs(x1 - x0) + abs(y1 - y0), abs(x2 - x1) + abs(y2 - y1), abs(x0 - x2) + abs(y0 - y2)); 
                    if h * abs(d) / max(e, 1e-9) < -.75 or ti[j, i] >= 0: continue
                    a, b, c = max(a, 0.), max(b, 0.), max(c, 0.); q = a + b + c; a /= q; b /= q; c /= q
                ti[j, i] = t; bc[j, i, 0] = a; bc[j, i, 1] = b; bc[j, i, 2] = c
def relever(m, S, N=None):
    ti = np.full((S, S), -1, np.int32); bc = np.zeros((S, S, 3), np.float32); _raster(np.asarray(m.U, np.float64), S, ti, bc); C = ti >= 0; t = m.T[ti[C]]; w = bc[C][:, :, None]; N = m.normales() if N is None else N
    P = (m.V[t] * w).sum(1).astype(np.float32); Nn = norm((N[t] * w).sum(1)).astype(np.float32); return C, P, Nn, ti[C], bc[C]
def dilater(a, C, n=12):
    i = ndimage.distance_transform_edt(~C, return_distances=False, return_indices=True); return a[i[0], i[1]]

# --- cuisson Cycles haute -> basse définition --------------------------------------------------------------------------
def cycles(ech=1):
    bpy = bpy_(); s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = ech; s.cycles.use_denoising = False; s.render.threads_mode = "FIXED"; s.render.threads = 2; return s
def _im(bpy, nom, S, a=None, flottant=False):
    i = bpy.data.images.new(nom, S, S, alpha=False, float_buffer=True); i.colorspace_settings.name = "Non-Color"; return i
def cuire(bas, S, haut=None, tex=None, quoi=("nor", "ao"), portee=.02, dist=.6, ech_ao=24, Sao=1024, autres=()):
    """bas : maillage déplié ; haut : maillage détaillé (U + textures) ou None. Renvoie dict de tableaux (S,S,k), origine en bas."""
    bpy = bpy_(); s = cycles(1); R = {}; lo = vers_bpy(bas, "bas", bas.U); mt = bpy.data.materials.new("bas"); mt.use_nodes = True; nt = mt.node_tree; no = nt.nodes.new("ShaderNodeTexImage"); nt.nodes.active = no; lo.data.materials.append(mt)
    hi = None
    if haut is not None:
        hi = vers_bpy(haut, "haut", haut.U); mh = bpy.data.materials.new("haut"); mh.use_nodes = True; hn = mh.node_tree; hi.data.materials.append(mh); hn.nodes.clear(); out = hn.nodes.new("ShaderNodeOutputMaterial"); em = hn.nodes.new("ShaderNodeEmission"); bs = hn.nodes.new("ShaderNodeBsdfDiffuse"); ims = {}
        for k, f in (tex or {}).items(): ims[k] = hn.nodes.new("ShaderNodeTexImage"); ims[k].image = bpy.data.images.load(f); ims[k].image.colorspace_settings.name = "Non-Color"
        if "nor" in ims: nm = hn.nodes.new("ShaderNodeNormalMap"); hn.links.new(ims["nor"].outputs[0], nm.inputs["Color"]); hn.links.new(nm.outputs[0], bs.inputs["Normal"])
    ex = [vers_bpy(a, "x%d" % i) for i, a in enumerate(autres)]
    bpy.context.view_layer.update()
    for q in quoi:
        ao = q == "ao"; Q = min(S, Sao) if ao else S; im = _im(bpy, q, Q); no.image = im; s.cycles.samples = ech_ao if ao else 1
        for o in bpy.context.selected_objects: o.select_set(False)
        lo.select_set(True); bpy.context.view_layer.objects.active = lo; sel = hi is not None and not ao
        if sel: hi.select_set(True)
        for o in ex: o.hide_render = not ao
        if hi is not None:
            hi.hide_render = ao
            for l in list(out.inputs[0].links): hn.links.remove(l)
            if q in ("col", "orm"): 
                for l in list(em.inputs[0].links): hn.links.remove(l)
                hn.links.new(ims[q].outputs[0], em.inputs[0]); hn.links.new(em.outputs[0], out.inputs[0])
            else: hn.links.new(bs.outputs[0], out.inputs[0])
        if ao:
            w = s.world or bpy.data.worlds.new("w"); s.world = w; w.light_settings.distance = dist
        b = s.render.bake; b.use_selected_to_active = sel; b.cage_extrusion = portee; b.max_ray_distance = portee * 2.2; b.margin = 6; b.use_clear = True; b.normal_space = "TANGENT"
        bpy.ops.object.bake(type={"nor": "NORMAL", "ao": "AO"}.get(q, "EMIT")); a = np.empty(Q * Q * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(Q, Q, 4)[..., :3]
        if Q != S: a = np.repeat(np.repeat(a, S // Q, 0), S // Q, 1) if S % Q == 0 else a
        if ao: a = ndimage.gaussian_filter(a, (1.2 * S / Q, 1.2 * S / Q, 0)) if S != Q else ndimage.gaussian_filter(a, (.8, .8, 0))
        R[q] = a; bpy.data.images.remove(im)
    for o in [lo] + ([hi] if hi else []) + ex: bpy.data.objects.remove(o, do_unlink=True)
    for i in list(bpy.data.images): bpy.data.images.remove(i)
    for d in list(bpy.data.meshes): bpy.data.meshes.remove(d)
    return R
def attributs(P, haut, cles, k=3):
    """Transporte les attributs par sommet du maillage détaillé vers des points."""
    d, i = cKDTree(haut.V).query(P, k=k, workers=2); w = 1 / (d + 1e-5) ** 2; w /= w.sum(1, keepdims=True); return [np.einsum("ij,ij...->i...", w, haut.at[c][i]).astype(np.float32) for c in cles]

# --- peinture ------------------------------------------------------------------------------------------------------------
_px = {}
def photo(n, canal="col", S=1024):
    """Matière photographique CC0 (ambientCG, Poly Haven) : couleur linéaire, ou relief 0 à 1 ou rugosité."""
    k = (n, canal, S)
    if k not in _px:
        d = PBR + n; f = [x for x in sorted(os.listdir(d)) if x.lower().endswith((".jpg", ".png"))]; t = dict(col=("_color", "_diff", "_col_", "albedo"), h=("displacement", "_disp"), ru=("roughness", "_rough"))[canal]; g = [x for x in f if any(y in x.lower() for y in t)]
        if not g: _px[k] = None; return None
        i = Image.open(d + "/" + g[0]); i = i.convert("RGB") if canal == "col" else i.convert("I") if i.mode.startswith("I") else i.convert("L"); a = np.asarray(i.resize((S, S), Image.LANCZOS) if i.mode != "I" else i.convert("F").resize((S, S)), np.float32); a = a / (65535 if a.max() > 256 else 255); _px[k] = lin(a) if canal == "col" else (a - a.min()) / (np.ptp(a) + 1e-6)
    return _px[k]
def triplan(t, P, N, m):
    w = np.abs(N) ** 4; w /= w.sum(-1, keepdims=True); h, l = t.shape[:2]; o = 0
    for i, (a, b) in enumerate(((2, 1), (0, 2), (0, 1))): x = (P[:, a] / m * l).astype(int) % l; y = (P[:, b] / m * h).astype(int) % h; v = t[y, x]; o = o + v * (w[:, i:i + 1] if v.ndim == 2 else w[:, i])
    return o
_ma = {}
def couche(n, S=1024):
    """Couche n des matières du jeu (tex/mat_col.webp, grille 4x6) : couleur linéaire, rugosité, relief centré."""
    if n not in _ma:
        if "im" not in _ma: _ma["im"] = Image.open(THOR + "/tex/mat_col.webp")
        i = _ma["im"].crop((n % 4 * 1024, n // 4 * 1024, n % 4 * 1024 + 1024, n // 4 * 1024 + 1024)); a = np.asarray(i, np.float32) / 255; l = a[..., :3].mean(-1); h = l - ndimage.gaussian_filter(l, 24, mode="wrap"); _ma[n] = (lin(a[..., :3]), a[..., 3], h / (h.std() * 3 + 1e-6))
    return _ma[n]
class Toile:
    """Surface à peindre : une ligne par texel couvert. al couleur linéaire, h relief en mètres, ru, me, ao, runes, fiss, yeux."""
    def __init__(s, m, S, nor=None, ao=None):
        s.m, s.S = m, S; s.C, s.P, s.N, s.ti, s.bc = relever(m, S); n = len(s.P); s.al = np.full((n, 3), .2, np.float32); s.h = np.zeros(n, np.float32); s.ru = np.full(n, .7, np.float32); s.me = np.zeros(n, np.float32); s.runes = np.zeros(n, np.float32); s.fiss = np.zeros(n, np.float32); s.yeux = np.zeros(n, np.float32); s.nor = None if nor is None else nor[s.C] * 2 - 1; s.ao = np.ones(n, np.float32) if ao is None else ao[s.C][:, 0].copy()
    def prendre(s, a): return a[s.C].copy()
    def sommets(s, v): return (np.asarray(v)[s.m.T[s.ti]] * (s.bc if np.ndim(v) == 1 else s.bc[..., None])).sum(1).astype(np.float32)
    def pose(s, w, coul=None, ru=None, me=None, h=None):
        w = np.clip(w, 0, 1).astype(np.float32); c = rgb(coul) if isinstance(coul, str) else coul
        if c is not None: s.al += w[:, None] * (c - s.al)
        if ru is not None: s.ru += w * (ru - s.ru)
        if me is not None: s.me += w * (me - s.me)
        if h is not None: s.h += w * h
        return s
    def matiere(s, w, n, m=1., teinte=None, sat=1., h=0., ru=None, me=None, etire=None):
        """Matière photographique du jeu projetée ; m mètres par répétition, h relief en mètres, teinte multiplicateur linéaire."""
        w = np.clip(w, 0, 1).astype(np.float32); k = w > .002; P = s.P[k] if etire is None else s.P[k] * etire; c, r, z = couche(n); N = s.N[k]; a = triplan(c, P, N, m); a = a.mean(-1, keepdims=True) * (1 - sat) + a * sat
        if teinte is not None: a = a * np.asarray(teinte, np.float32)
        q = w[k]; s.al[k] += q[:, None] * (a - s.al[k]); s.ru[k] += q * ((triplan(r, P, N, m) if ru is None else ru) - s.ru[k])
        if me is not None: s.me[k] += q * (me - s.me[k])
        if h: s.h[k] += q * triplan(z, P, N, m) * h
        return s
    def courbure(s, r=3):
        """Convexité approchée du relief peint et de la normale cuite : positif sur les arêtes."""
        n = np.zeros((s.S, s.S, 3), np.float32); nn = s.normale(); n[s.C] = nn; n = dilater(n, s.C); dx = ndimage.gaussian_filter1d(n[..., 0], r, 1, order=1); dy = ndimage.gaussian_filter1d(n[..., 1], r, 0, order=1); return ((dx + dy) * r)[s.C]
    def normale(s):
        """Normale tangente finale : cuisson + gradient du relief, à la bonne échelle dans chaque îlot."""
        S = s.S; H = np.zeros((S, S), np.float32); H[s.C] = s.h; H = dilater(H, s.C); gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2; gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) / 2
        e = s.m.V[s.m.T]; u = s.m.U; A3 = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1); a, b = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; A2 = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]); k = np.sqrt(np.maximum(A2, 1e-14) / np.maximum(A3, 1e-14)) * S; k = np.minimum(k, np.median(k) * 4)[s.ti] # texels par mètre
        g = np.stack([-gx[s.C] * k, -gy[s.C] * k, np.ones(len(s.P))], -1); g[:, :2] = np.clip(g[:, :2], -2.5, 2.5); g = norm(g)
        if s.nor is None: return g.astype(np.float32)
        b = norm(s.nor + 1e-6); o = np.stack([b[:, 0] + g[:, 0], b[:, 1] + g[:, 1], np.maximum(b[:, 2], .05) * g[:, 2]], -1); return norm(o).astype(np.float32)
    def ecrire(s, nom, Sc=None, Sn=None, So=None, Sm=None, dos=None):
        d = dos or SORTIE + "/modeles/persos/"; os.makedirs(d, exist_ok=True); S = s.S
        def im(a, T, f, **k):
            a = np.asarray(a, np.float32); z = np.zeros((S, S, 3), np.float32); z[s.C] = a; z = dilater(z, s.C); i = Image.fromarray((np.clip(z, 0, 1)[::-1] * 255 + .5).astype(np.uint8)); T = T or S
            if T != S: i = i.resize((T, T), Image.LANCZOS)
            i.save(d + nom + f, method=5, **k)
        im(srgb(s.al), Sc, "_col.webp", quality=90); im(s.normale() * .5 + .5, Sn, "_nor.webp", quality=92); im(np.stack([s.ao, np.clip(s.ru, .04, 1), s.me], -1), So or S // 2, "_orm.webp", quality=88); im(np.stack([s.runes, s.fiss, s.yeux], -1), Sm or S // 2, "_mas.webp", lossless=True)
        print("  textures %s : %s" % (nom, ", ".join("%s %d Ko" % (f, os.path.getsize(d + nom + "_" + f + ".webp") // 1024) for f in ("col", "nor", "orm", "mas"))))
