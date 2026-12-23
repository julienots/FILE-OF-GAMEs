"""Version de jeu d'un personnage : maillage léger, un seul atlas, cuisson pièce par pièce, poids, GLB."""
import bpy, bmesh, numpy as np, math, os, json, struct, time
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from .base import *; from .cloth import *
KEEP_UV = ("suit", "trousers", "boots", "shirt", "waistcoat", "vest", "corsage", "robe", "redingote", "veste", "manteau", "soutane", "skirt", "basque", "pans", "apron", "bib", "skin")

class Low:
    def __init__(s, name, hds, tris, weight, texel=1., ext=.012, uv=None, lining=0, mask=True):
        s.name, s.hds, s.tris, s.weight, s.texel, s.ext, s.lining, s.mask = name, hds, tris, weight, texel, ext, lining, mask
        s.uv = name.split(".")[0] in KEEP_UV if uv is None else uv

def tri(ob): modify(ob, "TRIANGULATE", quad_method="BEAUTY"); return ob
def ntri(ob): return sum(len(p.vertices) - 2 for p in ob.data.polygons)
def decimate(ob, n):
    tri(ob)
    for _ in range(3):
        k = len(ob.data.polygons)
        if k <= n * 1.03: break
        modify(ob, "DECIMATE", ratio=max(.001, n / k), use_collapse_triangulate=True); tri(ob)
    return ob
def clean(ob):
    """Retire miettes isolées et faces dégénérées."""
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges[:]); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS"); bm.to_mesh(ob.data); bm.free(); ob.data.update(); return ob

def hemisphere(n=18):
    i = np.arange(n) + .5; z = .12 + .88 * i / n; a = math.pi * (1 + 5 ** .5) * i; r = np.sqrt(1 - z * z); return np.stack([r * np.cos(a), r * np.sin(a), z], 1)
HS = hemisphere()
def strip_hidden(ob, tree, need=2, rings=1, dist=.6):
    """Retire les faces qu'aucun regard n'atteint (couvertes par une autre épaisseur)."""
    P = ob.data.polygons; k = np.zeros(len(P), bool)
    for i, p in enumerate(P):
        n = p.normal; c = p.center + n * .0025; u = n.orthogonal().normalized(); v = n.cross(u); m = 0
        for h in HS:
            if tree.ray_cast(c, u * h[0] + v * h[1] + n * h[2], dist)[0] is None:
                m += 1
                if m >= need: break
        k[i] = m >= need
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    for _ in range(rings): 
        vs = {v for f in bm.faces if k[f.index] for v in f.verts}; k = np.array([k[f.index] or any(v in vs for v in f.verts) for f in bm.faces])
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not k[f.index]], context="FACES"); bm.to_mesh(ob.data); bm.free(); ob.data.update(); return ob

def lowpoly(b, hd, sk, hr, w, budget=5700):
    """Liste des pièces légères, dépouillées de ce qui est caché."""
    T = w.T; L = [Low("skin", [sk[0]], 1750, "skin", 1., .004, mask=False)]
    L += [Low("eye%d" % i, [o], 60, "head", 2.2, .003, uv=False, mask=False) for i, o in enumerate(sk[1:3])]
    L += [Low("teeth%d" % i, [o], 40, "head" if i == 0 else "jaw", .6, .003, uv=True, mask=False) for i, o in enumerate(sk[3:])]
    nh = {"hair": 460, "beard": 260, "bun": 90}
    L += [Low(o.name.split(".")[0], [o], nh.get(o.name.split(".")[0], 200), "skin" if o.name.startswith("beard") else "head", 1.35, .010, uv=False, mask=False) for o in hr]
    for p in w.pieces: L.append(Low(p.ob.name.split(".")[0], [p.ob] + getattr(p, "extra", []), p.tris, p.weight, .9 if p.ob.name.startswith("boots") else 1., .022 if p.ob.name.split(".")[0] in ("shawl", "coif", "apron", "skirt", "robe", "bonnet") else .013, lining=p.lining if p.weight in ("skirt", "coat") else 0))
    # Étape 1 : copies moyennes, triangulées, arbre commun d'occultation.
    for l in L:
        l.ob = copy(l.hds[0], "low_" + l.name); l.ob.data.materials.clear(); decimate(l.ob, 7000 if l.name == "skin" else min(3600, max(l.tris * 5, 600)))
    # Jupe, tablier et pans bougent (assis, en course) : ils ne cachent durablement que leur propre envers.
    moves = lambda l: l.weight in ("skirt", "coat"); geo = [(verts(l.ob), [tuple(p.vertices) for p in l.ob.data.polygons]) for l in L]
    def occluders(me):
        V, F, n = [], [], 0
        for l, (P, Q) in zip(L, geo):
            if moves(l) and l is not me and not (me and me.name == "skirt" and l.name == "apron"): continue
            V += [tuple(v) for v in P]; F += [tuple(i + n for i in q) for q in Q]; n += len(P)
        return BVHTree.FromPolygons(V, F)
    still = occluders(None)
    long = [verts(l.ob)[:, 2].min() for l in L if l.name in ("skirt", "soutane") and l.weight == "skirt"]
    for l in L:      # sous une jupe longue, la tige des bottes percerait l'étoffe aux genoux : on n'en garde que le bas
        if l.name == "boots" and long and min(long) < .12: cut(l.ob, lambda C: C[:, 2] > .19, 0)
    for l in L:
        if l.name.startswith("eye") or l.name.startswith("teeth"):
            y = verts(l.ob)[:, 1].mean(); cut(l.ob, lambda C: C[:, 1] > y + .004, 0); continue
        k0 = len(l.ob.data.polygons); strip_hidden(l.ob, occluders(l) if moves(l) else still, 2 if l.name != "hair" else 1, 4 if l.name == "skirt" else 1)      # sous le tablier, la jupe garde une large marge
        if l.name == "skin":
            arm = b.W[:, [BI[x + s] for s in ("_l", "_r") for x in ("lowerarm", "hand", "fingers_a", "fingers_b", "thumb")]].sum(1); nb, _ = body_weights(b); C0 = np.array([p.center for p in l.ob.data.polygons]); wa = nb(C0)[:, [BI[x + s] for s in ("_l", "_r") for x in ("upperarm", "lowerarm", "hand", "fingers_a", "fingers_b", "thumb")]].sum(1)
            cut(l.ob, lambda C: (C[:, 2] < T.sh - .16) & (wa < .5), 0)
        l.keep = len(l.ob.data.polygons) / max(1, k0)
    L = [l for l in L if len(l.ob.data.polygons) > 4]
    # Étape 2 : budget. La tête garde sa part ; le reste se partage au prorata de ce qui se voit.
    fixed = [l for l in L if l.name.split("0")[0] in ("skin", "eye", "teeth", "hair", "beard", "bun") or l.name[:3] in ("eye", "tee")]; free = [l for l in L if l not in fixed]
    want = lambda l: l.tris * min(1., .25 + .85 * l.keep) * (1 + (0 if not l.lining else (.35 if l.weight == "skirt" else 1.)))
    rest = budget - sum(min(l.tris, len(l.ob.data.polygons)) for l in fixed); k = min(1.15, rest / max(1, sum(want(l) for l in free)))
    for l in L:
        n = l.tris if l in fixed else int(l.tris * min(1., .25 + .85 * l.keep) * k)
        if l.name == "skin": skin_decimate(l.ob, b, n)
        else: decimate(l.ob, max(12, n))
        clean(l.ob); tri(l.ob); l.ob.data.polygons.foreach_set("use_smooth", [True] * len(l.ob.data.polygons))
    # Allégées, deux étoffes proches se traversent : un peu d'air entre les couches.
    covered = any(l.name in ("coif", "bonnet") for l in L)
    hats = [l for l in L if l.name == "hat"]; shaft = max([verts(l.ob)[:, 2].max() for l in L if l.name == "boots"] or [0])
    for l in L:
        if l.name == "trousers" and shaft > .33:      # jambières rentrées dans la botte
            me = l.ob.data; V = verts(l.ob); N = np.array([v.normal[:] for v in me.vertices]); set_verts(l.ob, V - N * np.where(V[:, 2] < shaft + .01, .014, 0)[:, None]); me.update()
    for l in L:
        d = .004 if l in hats[1:] else dict(scarf=.004, collar=.002, shirt=-.004 if any(x.name == "scarf" for x in L) else 0, band=.003, baldric=.003, coif=.006, bonnet=.006, apron=.010, shawl=.005).get(l.name, -.006 if l.name == "hair" and covered else 0)
        if d: me = l.ob.data; V = verts(l.ob); N = np.array([v.normal[:] for v in me.vertices]); set_verts(l.ob, V + N * d); me.update()
    return L

def skin_decimate(ob, b, n):
    """Le visage garde plus de triangles que le crâne, le cou et les paumes."""
    V = verts(ob); e = b.eye["l"]; d = np.linalg.norm((V - [0, e[1] - .02, e[2] - .03]) * [1, .8, .85], axis=1); g = ob.vertex_groups.new(name="d"); wgt = .12 + .88 * smooth(.055, .13, d)
    for i, x in enumerate(wgt): g.add([i], float(x), "REPLACE")
    for _ in range(4):
        k = len(ob.data.polygons)
        if k <= n * 1.03: break
        modify(ob, "DECIMATE", ratio=n / k, vertex_group="d", vertex_group_factor=2.5, use_collapse_triangulate=True); tri(ob)

# --- Poids ---------------------------------------------------------------------------------------------------------
def body_weights(b):
    F = [b.faces[i] for i in b.body_faces]; T = [(f[0], f[i], f[i + 1]) for f in F for i in range(1, len(f) - 1)]; tree = BVHTree.FromPolygons([tuple(v) for v in b.V], T); T = np.array(T)
    def f(P):
        out = np.zeros((len(P), len(BONES)))
        for i, p in enumerate(P):
            q, _, k, _ = tree.find_nearest(Vector(p)); A, B_, C = b.V[T[k]]; M = np.stack([B_ - A, C - A], 1); uv, *_ = np.linalg.lstsq(M, np.array(q) - A, rcond=None); u, v = np.clip(uv, 0, 1); out[i] = b.W[T[k][0]] * max(0, 1 - u - v) + b.W[T[k][1]] * u + b.W[T[k][2]] * v
        return out / out.sum(1, keepdims=True)
    return f, tree
def one(n, bone): W = np.zeros((n, len(BONES))); W[:, BI[bone]] = 1; return W
def weights(b, T, near, ob, kind):
    P = verts(ob); n = len(P)
    if kind in ("head", "jaw"): return one(n, kind)
    if kind in ("skin", "body", "chest"):
        W = near(P)
        if kind != "skin": W[:, BI["head"]] += W[:, BI["jaw"]] + W[:, BI["lids"]]; W[:, BI["jaw"]] = W[:, BI["lids"]] = 0
        if kind == "chest":
            for s in "lr":
                for x in ("upperarm_", "clavicle_"): W[:, BI["spine_03"]] += W[:, BI[x + s]] * .6; W[:, BI[x + s]] *= .4
            W[:, BI["neck_01"]] += W[:, BI["head"]] * .8; W[:, BI["head"]] *= .2
    else:                       # jupes et pans : du bassin aux cuisses puis aux mollets, partagés entre les deux jambes
        x, y, z = P.T; top, hip, knee = T.waist + .01, T.hip, T.knee; W = np.zeros((n, len(BONES)))
        d = smooth(hip + .06, hip - .22, z); lo = smooth(knee + .08, knee - .22, z) * .62; side = smooth(-.13, .13, x); up = smooth(hip + .08, top, z)
        W[:, BI["spine_02"]] = (1 - d) * up * .6; W[:, BI["spine_01"]] = (1 - d) * up * .4; W[:, BI["pelvis"]] = (1 - d) * (1 - up) + d * .22
        for s, q in (("l", side), ("r", 1 - side)): W[:, BI["thigh_" + s]] = d * .78 * q * (1 - lo); W[:, BI["calf_" + s]] = d * .78 * q * lo
    if kind in ("body", "chest"):          # deux passes de lissage le long des arêtes
        e = np.empty(len(ob.data.edges) * 2, int); ob.data.edges.foreach_get("vertices", e); e = e.reshape(-1, 2)
        for _ in range(2):
            S = W.copy(); c = np.ones(n); np.add.at(S, e[:, 0], W[e[:, 1]]); np.add.at(S, e[:, 1], W[e[:, 0]]); np.add.at(c, e[:, 0], 1); np.add.at(c, e[:, 1], 1); W = S / c[:, None]
    return W / W.sum(1, keepdims=True)
def top4(W):
    J = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, J, 1); w[w < .02] = 0; w /= w.sum(1, keepdims=True); return np.where(w > 0, J, 0), w

# --- Atlas ---------------------------------------------------------------------------------------------------------
def pack(b, L, margin=.0045):
    for l in L:
        me = l.ob.data
        while len(me.uv_layers) > 1: me.uv_layers.remove(me.uv_layers[-1])
        if not me.uv_layers: me.uv_layers.new(name="UVMap")
        me.uv_layers[0].name = "UVMap"
        active(l.ob); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT")
        if not l.uv: bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.002, correct_aspect=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        a = me.attributes.new("pid", "INT", "FACE"); a.data.foreach_set("value", [L.index(l)] * len(me.polygons)); l.ob.vertex_groups.clear()
        for x in [x.name for x in me.attributes if x.name in ("flow", "mask", "th", "stubble", "lip", "blush", "brow", "mirror", "iris")]: me.attributes.remove(me.attributes[x])
    active(L[0].ob); obs = [copy(l.ob) for l in L]; active(obs[0]); [o.select_set(True) for o in obs]; bpy.ops.object.join(); J = bpy.context.object; J.name = "joined"; me = J.data
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT")
    # Densité par face : le visage d'abord.
    uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2); pid = np.empty(len(me.polygons), int); me.attributes["pid"].data.foreach_get("value", pid); e = b.eye["l"]
    lp = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lp); V = verts(J); lf = np.repeat(np.arange(len(me.polygons)), [p.loop_total for p in me.polygons])
    # Îlots = composantes par (sommet, uv).
    key = {}; par = list(range(len(me.polygons)))
    def find(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for i, (v, u) in enumerate(zip(lp, np.round(uv, 5))):
        k = (v, u[0], u[1]); f = lf[i]
        if k in key: par[find(f)] = find(key[k])
        else: key[k] = f
    isl = np.array([find(i) for i in range(len(par))])
    for i in np.unique(isl):
        fs = isl == i; ls = fs[lf]; l = L[pid[np.argmax(fs)]]; k = l.texel; c = V[lp[ls]].mean(0)
        if l.name == "skin":
            if abs(c[0]) < .12 and c[2] > e[2] - .16: k = 2.5 if ls.sum() > 300 else 1.3
            else: k = 1.25
        c2 = uv[ls].mean(0); uv[ls] = c2 + (uv[ls] - c2) * k
    me.uv_layers[0].data.foreach_set("uv", uv.ravel()); active(J)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(rotate=True, scale=True, margin=margin, margin_method="FRACTION", shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    tri(J); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); return J

def piece_of(J, i):
    o = copy(J, "bake_%d" % i); bm = bmesh.new(); bm.from_mesh(o.data); k = bm.faces.layers.int["pid"]; bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[k] != i], context="FACES"); bm.to_mesh(o.data); bm.free(); o.data.update(); return o

def bake(J, L, size, ao_samples=12):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.use_denoising = False; sc.render.bake.use_selected_to_active = True; sc.render.bake.margin = 0; sc.render.bake.use_clear = True
    sc.render.bake.normal_g = "POS_Y"; sc.render.bake.normal_space = "TANGENT"; sc.render.bake.use_pass_direct = sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True; sc.render.bake.view_from = "ABOVE_SURFACE"
    if not sc.world: sc.world = bpy.data.worlds.new("w")
    sc.world.light_settings.distance = .22; J.hide_render = True
    for l in L: l.ob.hide_render = True
    out = {k: np.zeros((size, size, 3), np.float32) for k in ("DIFFUSE", "NORMAL", "ROUGHNESS", "AO", "EMIT")}; out["tint"] = np.zeros((size, size), np.float32); cover = np.zeros((size, size), bool)
    m = bpy.data.materials.new("target"); m.use_nodes = True; nd = m.node_tree.nodes.new("ShaderNodeTexImage"); m.node_tree.nodes.active = nd
    for i, l in enumerate(L):
        o = piece_of(J, i); o.data.materials.clear(); o.data.materials.append(m); o.hide_render = False
        for kind, sp in (("DIFFUSE", 3), ("NORMAL", 3), ("ROUGHNESS", 1), ("AO", ao_samples), ("EMIT", 1)):
            im = bpy.data.images.new("b", size, size, alpha=True, float_buffer=True, is_data=True); im.generated_color = (0, 0, 0, 0); nd.image = im; sc.cycles.samples = sp
            active(o); [h.select_set(True) for h in l.hds]; bpy.context.view_layer.objects.active = o
            for h in l.hds: h.hide_render = False
            bpy.ops.object.bake(type=kind, cage_extrusion=l.ext, max_ray_distance=l.ext * 3.2)
            px = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(size, size, 4); c = px[..., 3] > .5
            if kind == "DIFFUSE": mine = c
            out[kind][mine] = px[mine][:, :3]; bpy.data.images.remove(im)
        cover |= mine; t = l.hds[0].data.materials[0]; out["tint"][mine] = t.get("tint", 0.) if l.mask else 0.; drop(o)
    out["cover"] = cover; return out

def dilate(a, cover, n=24):
    """Étend les bords des îlots, puis comble le fond avec la couleur moyenne : mipmaps propres."""
    a = a.copy(); c = cover.copy(); sq = a.ndim == 2; a = a[..., None] if sq else a
    for _ in range(n):
        s = np.zeros_like(a); k = np.zeros(c.shape, np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            r = np.roll(a * c[..., None], (dy, dx), (0, 1)); q = np.roll(c, (dy, dx), (0, 1)); s += r; k += q
        new = (~c) & (k > 0); a[new] = s[new] / k[new][:, None]; c |= new
    a[~c] = a[c].mean(0); return a[..., 0] if sq else a

def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055)
def save(out, path, orm=512):
    from PIL import Image
    c = out["cover"]; g = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)[::-1])
    ao = np.clip(out["AO"][..., 0], 0, 1); al = out["DIFFUSE"] * (1 - .5 * (1 - ao))[..., None]; g(srgb(dilate(al, c))).save(path + "_a.webp", quality=90, method=6)
    n = out["NORMAL"].copy(); bad = n[..., 2] < .5; n[bad] = (.5, .5, 1); g(dilate(n, c)).save(path + "_n.jpg", quality=92, subsampling=0)
    o = np.stack([dilate(ao, c), dilate(out["ROUGHNESS"][..., 0], c), dilate(out["EMIT"][..., 0], c), dilate(out["tint"], c)], -1); Image.merge("RGBA", [x.resize((orm, orm), Image.LANCZOS) for x in g(o).split()]).save(path + "_o.webp", quality=88, method=6, exact=True)

# --- Export GLB ------------------------------------------------------------------------------------------------------
G = lambda v: np.stack([-v[..., 0], v[..., 2], v[..., 1]], -1)
def align(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)
def quat(M):
    from mathutils import Matrix
    q = Matrix(M.tolist()).to_quaternion(); return [q.x, q.y, q.z, q.w]

def arrays(ob, W, lining=None):
    """Sommets dédoublés par (sommet, uv), doublures retournées."""
    me = ob.data; lp = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lp); uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    P, N = verts(ob), normals(ob); k = np.concatenate([lp[:, None].astype(float), np.round(uv, 6)], 1); u, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); vi = lp[ix]; I = inv.reshape(-1, 3)
    p, n, t, w = P[vi], N[vi], uv[ix], W[vi]
    if lining is not None and lining.any():
        J = I[lining]; q, r = np.unique(J, return_inverse=True); r = r.reshape(-1, 3); p = np.concatenate([p, p[q] - n[q] * .002]); I = np.concatenate([I, r[:, ::-1] + len(n)]); n = np.concatenate([n, -n[q]]); t = np.concatenate([t, t[q]]); w = np.concatenate([w, w[q]])
    return p, n, t, w, I

def glb(path, meshes, head, rest, ref_parent=PARENT):
    """meshes : [(nom, p, n, uv, W, I)] ; head : position de chaque os (repère du jeu) ; rest : rotation de repos."""
    buf = bytearray(); views, acc = [], []
    def add(a, ct, ty, target=None, mm=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, **({"target": target} if target else {}))); buf.extend(a.tobytes()); d = dict(bufferView=len(views) - 1, componentType=ct, count=len(a), type=ty)
        if mm: d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        acc.append(d); return len(acc) - 1
    nodes = []; X = {}
    for b in BONES: M = np.eye(4); M[:3, :3] = rest[b]; M[:3, 3] = head[b]; X[b] = M
    for b in BONES:
        L = np.linalg.inv(X[PARENT[b]]) @ X[b] if PARENT[b] else X[b]; d = dict(name=b, translation=[round(float(v), 6) for v in L[:3, 3]]); q = quat(L[:3, :3])
        if abs(q[3]) < .9999999: d["rotation"] = q
        ch = [BI[c] for c in BONES if PARENT[c] == b]
        if ch: d["children"] = ch
        nodes.append(d)
    ib = add(np.stack([np.linalg.inv(X[b]).T for b in BONES]).astype("<f4").reshape(-1, 16), 5126, "MAT4"); ms = []
    for name, p, n, t, W, I in meshes:
        j, w = top4(W); a = dict(POSITION=add(G(p).astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=add(G(n).astype("<f4"), 5126, "VEC3", 34962), TEXCOORD_0=add(np.stack([t[:, 0], 1 - t[:, 1]], 1).astype("<f4"), 5126, "VEC2", 34962), JOINTS_0=add(j.astype("<u2"), 5123, "VEC4", 34962), WEIGHTS_0=add(w.astype("<f4"), 5126, "VEC4", 34962))
        ms.append(dict(name=name, primitives=[dict(attributes=a, indices=add(I.reshape(-1).astype("<u2"), 5123, "SCALAR", 34963))])); nodes.append(dict(name=name, mesh=len(ms) - 1, skin=0))
    nb = len(BONES); js = dict(asset=dict(version="2.0", generator="make_humans.py"), scene=0, scenes=[dict(nodes=[0] + list(range(nb, nb + len(ms))))], nodes=nodes, meshes=ms, skins=[dict(inverseBindMatrices=ib, joints=list(range(nb)), skeleton=0)], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])
    s = json.dumps(js, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4); 
    while len(buf) % 4: buf.append(0)
    with open(path, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(s) + len(buf)) + struct.pack("<II", len(s), 0x4E4F534A) + s + struct.pack("<II", len(buf), 0x004E4942) + buf)

REF = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "skeleton.json")))
def skeleton(b):
    head = {k: G(np.asarray(b.head[k], float)) for k in BONES}; tail = {k: G(np.asarray(b.tail[k], float)) for k in BONES}; rest = {}
    for k in BONES:
        if k not in REF["head"]: continue
        r = np.array(REF["tail"][k]) - REF["head"][k]; rest[k] = align(r, tail[k] - head[k]) if k[:-2] in ("clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf") else np.eye(3)
    for s in "lr":
        for f in ("fingers_a_", "fingers_b_", "thumb_"): rest[f + s] = rest["hand_" + s]
        for k in BONES:
            if k not in REF["head"] and k.endswith("_" + s): rest[k] = rest["hand_" + s]
    return head, rest

def game(b, hd, sk, hr, w, out, name, size=1024):
    t0 = time.time(); L = lowpoly(b, hd, sk, hr, w); t1 = time.time(); J = pack(b, L); t2 = time.time(); maps = bake(J, L, size); save(maps, os.path.join(out, name)); t3 = time.time()
    near, _ = body_weights(b); pid = np.empty(len(J.data.polygons), int); J.data.attributes["pid"].data.foreach_get("value", pid)
    def wts(ob):
        pp = np.empty(len(ob.data.polygons), int); ob.data.attributes["pid"].data.foreach_get("value", pp); vp = np.zeros(len(ob.data.vertices), int)
        for f, p in zip(ob.data.polygons, pp):
            for v in f.vertices: vp[v] = p
        W = np.zeros((len(vp), len(BONES)))
        for i, l in enumerate(L):
            m = vp == i
            if m.any(): W[m] = weights(b, w.T, near, ob, l.weight)[m] if l.weight in ("body", "chest", "skirt", "coat") else (near(verts(ob)[m]) if l.weight == "skin" else one(m.sum(), l.weight))
        return W, pp
    W, pid = wts(J); C = np.array([f.center for f in J.data.polygons]); lin = np.zeros(len(pid), bool)
    for i, l in enumerate(L):
        if l.lining: m = pid == i; z = C[:, 2]; lin |= m & (z < (z[m].min() + (.32 if l.weight == "skirt" else 9.) * np.ptp(z[m])))
    A0 = arrays(J, W, lin); far = copy(J, "far"); far.data.attributes.active_index = 0; decimate(far, 1350); clean(far); tri(far); far.data.polygons.foreach_set("use_smooth", [True] * len(far.data.polygons)); W1, _ = wts(far); C1 = np.array([f.center for f in far.data.polygons]); A1 = arrays(far, W1)
    head, rest = skeleton(b); glb(os.path.join(out, name + ".glb"), [("near", *A0), ("far", *A1)], head, rest)
    leg = lambda h: h["thigh_l"][1] - h["foot_l"][1]; rh = {k: np.array(v) for k, v in REF["head"].items()}; s = leg(head) / leg(rh)
    # Le bassin de l'animation est multiplié par s : décalage restant entre la semelle et le sol.
    lift = float(head["foot_l"][1] - s * rh["foot_l"][1] + (s * (rh["thigh_l"][1] - rh["pelvis"][1]) - (head["thigh_l"][1] - head["pelvis"][1])))
    info = dict(tris=int(len(A0[4])), far=int(len(A1[4])), verts=int(len(A0[0])), scale=round(float(s), 5), lift=round(lift, 5), height=round(float(b.top), 4), eye=[round(float(x), 4) for x in G(np.asarray(b.eye["l"]))], pieces=[l.name for l in L])
    print("%s : %d / %d triangles, léger %.0f s, atlas %.0f s, cuisson %.0f s, couverture %.0f %%" % (name, info["tris"], info["far"], t1 - t0, t2 - t1, t3 - t2, 100 * maps["cover"].mean()), flush=True); return info
