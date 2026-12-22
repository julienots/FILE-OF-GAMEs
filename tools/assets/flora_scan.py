"""Outils de make_flora.py : lecture directe des glTF, tri des branches, occlusion par densité, scènes Blender."""
import json, math, os
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from scipy import ndimage

SRC = ALPHA = ""      # réglés par make_flora.py
THREADS = 2


def gltf(name):
    g = json.load(open(f"{SRC}/{name}/{name}.gltf"))
    b = np.memmap(f"{SRC}/{name}/" + g["buffers"][0]["uri"], dtype=np.uint8, mode="r")
    def acc(i):
        a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]
        dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(b[o:o + a["count"] * c * dt().nbytes], dt).reshape(-1, c)
    return g, acc


def prims(name, node):
    """{matière: (P, I, UV)} d'un noeud (indice de maillage ou fin de nom), repère du noeud, y vers le haut."""
    g, acc = gltf(name)
    if isinstance(node, str): nd = next(n for n in g["nodes"] if n["name"].endswith(node))
    else: nd = next(n for n in g["nodes"] if n.get("mesh") == node)
    R = np.eye(3)
    if "rotation" in nd:
        x, y, z, w = nd["rotation"]
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    R = R * np.array(nd.get("scale", [1, 1, 1]))
    out = {}
    for p in g["meshes"][nd["mesh"]]["primitives"]:
        a = p["attributes"]; P = acc(a["POSITION"]).astype(np.float64) @ R.T
        U = acc(a["TEXCOORD_0"]).astype(np.float32).copy() if "TEXCOORD_0" in a else np.zeros((len(P), 2), np.float32)
        out[g["materials"][p["material"]]["name"]] = (P.astype(np.float32), acc(p["indices"]).ravel().astype(np.int64), U)
    return out


def components(P, I):
    _, w = np.unique(np.round(P * 1e4).astype(np.int64), axis=0, return_inverse=True); w = w.ravel()
    J = w[I.reshape(-1, 3)]; k = w.max() + 1
    n, l = connected_components(coo_matrix((np.ones(len(J) * 2), (np.r_[J[:, 0], J[:, 1]], np.r_[J[:, 1], J[:, 2]])), shape=(k, k)), directed=False)
    return n, l[w]


def axis(P, n=40):
    """Axe du tronc : centre par tranche de hauteur."""
    y = P[:, 1]; hs = np.linspace(max(0, y.min()), y.max(), n); out = []
    for h in hs:
        m = np.abs(y - h) < (hs[1] - hs[0])
        out.append(P[m].mean(0)[[0, 2]] if m.sum() > 3 else (out[-1] if out else np.zeros(2)))
    out = ndimage.gaussian_filter1d(np.array(out), 1.5, axis=0)
    return lambda q: np.stack([np.interp(q, hs, out[:, 0]), np.interp(q, hs, out[:, 1])], -1)


def clusters(wood, twig, trunk, ax, reach=.45):
    """Rattache rameaux et aiguilles aux branches maîtresses qui sortent du tronc. Rend [(tri bois, tri feuilles, racine)]."""
    P, I, _ = wood; n, l = components(P, I)
    y = P[:, 1]; r = np.linalg.norm(P[:, [0, 2]] - ax(y), axis=1)
    rmin = np.full(n, 1e9); np.minimum.at(rmin, l, r)
    lab = np.full(n, -1); main = [i for i in range(n) if rmin[i] < reach and i != trunk]
    for i in main: lab[i] = i
    if trunk is not None: lab[trunk] = -2
    for _ in range(12):
        todo = np.where(lab == -1)[0]
        if not len(todo): break
        ok = lab[l] >= 0; kd = cKDTree(P[ok]); src = lab[l][ok]
        m = lab[l] == -1; d, j = kd.query(P[m], workers=THREADS); li = l[m]; best = np.full(n, 1e9); np.minimum.at(best, li, d)
        lim = .06 if _ < 9 else 1e9
        for c in todo:
            if best[c] < lim: q = np.where(li == c)[0]; lab[c] = src[j[q[d[q].argmin()]]]
    wl = lab[l]; ok = wl >= 0; kd = cKDTree(P[ok]); src = wl[ok]
    TW = I.reshape(-1, 3); tw = wl[TW[:, 0]]
    if twig is not None:
        TT = twig[1].reshape(-1, 3); d, j = kd.query(twig[0][TT].mean(1), workers=THREADS); tt = src[j]
    out = []
    for c in main:
        v = np.where(wl == c)[0]; a = P[v[r[v].argmin()]]
        out.append((TW[tw == c].ravel(), TT[tt == c].ravel() if twig is not None else np.zeros(0, np.int64), a))
    return out


class Density:
    """Occlusion approchée : densité de feuillage traversée vers le ciel et vers l'extérieur."""
    def __init__(self, P, w=None, cell=.12, k=1.0):
        self.c = cell; self.lo = P.min(0) - 6 * cell; sh = np.ceil((P.max(0) - self.lo) / cell).astype(int) + 7
        ix = ((P - self.lo) / cell).astype(int)
        g = np.bincount(np.ravel_multi_index(ix.T, sh), weights=w, minlength=int(np.prod(sh))).reshape(sh).astype(np.float32)
        s = np.percentile(g[g > 0], 85); g = np.minimum(g / s, 1.0); self.g = ndimage.gaussian_filter(g, .8); self.k = k
    def ao(self, Q, dirs=None):
        if dirs is None: dirs = [(0, 1, 0), (.7, .7, 0), (-.7, .7, 0), (0, .7, .7), (0, .7, -.7), (1, .15, 0), (-1, .15, 0), (0, .15, 1), (0, .15, -1)]
        out = np.zeros(len(Q))
        for d in np.array(dirs, float):
            d = d / np.linalg.norm(d); s = np.zeros(len(Q))
            for t in range(2, 16): s += ndimage.map_coordinates(self.g, ((Q + d * self.c * t - self.lo) / self.c).T, order=1, mode="constant")
            out += np.exp(-s * .22 * self.k)
        return out / len(dirs)


# ---------------------------------------------------------------- Blender
def reset(samples=24):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.cycles.use_denoising = False; sc.render.film_transparent = True
    sc.render.threads_mode = "FIXED"; sc.render.threads = THREADS; sc.view_settings.view_transform = "Raw"
    sc.cycles.transparent_max_bounces = 64; sc.cycles.max_bounces = 1; sc.cycles.filter_width = 1.0
    sc.render.image_settings.file_format = "OPEN_EXR"; sc.render.image_settings.color_mode = "RGBA"; sc.render.image_settings.color_depth = "16"
    sc.world = bpy.data.worlds.new("w")
    return sc


def material(name, diff, alpha=None, tint=(1, 1, 1)):
    """Émission de la couleur (× occlusion par sommet) ; le noeud « mode » bascule sur la normale en repère caméra."""
    import bpy
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; L = nt.links.new
    o = N("ShaderNodeOutputMaterial"); e = N("ShaderNodeEmission"); at = N("ShaderNodeAttribute"); at.attribute_name = "ao"
    mul = N("ShaderNodeVectorMath"); mul.operation = "MULTIPLY"
    if isinstance(diff, str):
        i = N("ShaderNodeTexImage"); i.image = bpy.data.images.load(diff, check_existing=True); L(i.outputs[0], mul.inputs[0])
    else: mul.inputs[0].default_value = diff
    tn = N("ShaderNodeVectorMath"); tn.operation = "MULTIPLY"; tn.inputs[1].default_value = tint
    L(at.outputs[0], mul.inputs[1]); L(mul.outputs[0], tn.inputs[0])
    geo = N("ShaderNodeNewGeometry"); vt = N("ShaderNodeVectorTransform"); vt.vector_type = "NORMAL"; vt.convert_from = "WORLD"; vt.convert_to = "CAMERA"
    L(geo.outputs["Normal"], vt.inputs[0]); ma = N("ShaderNodeVectorMath"); ma.operation = "MULTIPLY_ADD"; ma.inputs[1].default_value = (.5, .5, -.5); ma.inputs[2].default_value = (.5, .5, .5); L(vt.outputs[0], ma.inputs[0])
    mode = N("ShaderNodeMix"); mode.data_type = "VECTOR"; mode.name = "mode"; mode.inputs[0].default_value = 0
    L(tn.outputs[0], mode.inputs[4]); L(ma.outputs[0], mode.inputs[5]); L(mode.outputs[1], e.inputs[0])
    if alpha:
        a = N("ShaderNodeTexImage"); a.image = bpy.data.images.load(alpha, check_existing=True); a.image.colorspace_settings.name = "Non-Color"
        t = N("ShaderNodeBsdfTransparent"); x = N("ShaderNodeMixShader"); L(a.outputs[0], x.inputs[0]); L(t.outputs[0], x.inputs[1]); L(e.outputs[0], x.inputs[2]); L(x.outputs[0], o.inputs[0])
    else: L(e.outputs[0], o.inputs[0])
    return m


def add(P, I, U, m, ao=None):
    """Maillage en repère Godot (y haut), converti pour Blender."""
    import bpy
    u, inv = np.unique(I, return_inverse=True); v = P[u][:, [0, 2, 1]] * [1, -1, 1]; n = len(I) // 3
    if not n: return None
    me = bpy.data.meshes.new("m"); me.vertices.add(len(v)); me.vertices.foreach_set("co", v.astype(np.float32).ravel())
    me.loops.add(len(I)); me.loops.foreach_set("vertex_index", inv.astype(np.int32).ravel())
    me.polygons.add(n); me.polygons.foreach_set("loop_start", np.arange(0, n * 3, 3, dtype=np.int32)); me.polygons.foreach_set("use_smooth", np.ones(n, bool))
    uv = U[I].astype(np.float32).copy(); uv[:, 1] = 1 - uv[:, 1]; me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.ravel())
    c = np.ones((len(v), 4), np.float32)
    if ao is not None: c[:, :3] = ao[u].reshape(len(u), -1)
    me.color_attributes.new("ao", "FLOAT_COLOR", "POINT").data.foreach_set("color", c.ravel())
    me.update(); me.materials.append(m); o = bpy.data.objects.new("o", me); bpy.context.scene.collection.objects.link(o); return o


def shoot(center, right, up, w, h, px, py, tmp, depth=60.0, clean=0.0):
    """Vue orthographique : rend (couleur linéaire non prémultipliée, alpha, normale caméra [x droite, y haut, z vers l'oeil])."""
    import bpy
    from mathutils import Matrix
    sc = bpy.context.scene; z = np.cross(right, up); B = lambda q: np.array([q[0], -q[2], q[1]])
    eye = B(np.asarray(center) + z * depth / 2); r, u, z = B(np.asarray(right)), B(np.asarray(up)), B(z)
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.sensor_fit = "HORIZONTAL"; c.ortho_scale = w; c.clip_start = .01; c.clip_end = depth
    o = bpy.data.objects.new("c", c); sc.collection.objects.link(o); sc.camera = o
    o.matrix_world = Matrix([[r[0], u[0], z[0], eye[0]], [r[1], u[1], z[1], eye[1]], [r[2], u[2], z[2], eye[2]], [0, 0, 0, 1]])
    sc.render.resolution_x, sc.render.resolution_y = px, py; q = (h / py) / (w / px)
    sc.render.pixel_aspect_x, sc.render.pixel_aspect_y = max(1, 1 / q), max(1, q)
    out = []
    for mode in (0, 1):
        for m in bpy.data.materials:
            if m.node_tree and m.node_tree.nodes.get("mode"): m.node_tree.nodes["mode"].inputs[0].default_value = mode
        sc.render.filepath = f"{tmp}/_v.exr"; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(f"{tmp}/_v.exr"); im.colorspace_settings.name = "Non-Color"; a = np.empty(px * py * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
        out.append(a.reshape(py, px, 4)[::-1].copy())
    bpy.data.objects.remove(o)
    al = out[0][..., 3]; k = np.maximum(al, 1e-3)[..., None]
    if clean:   # brins détachés, rattachés par erreur à cette branche
        l, n = ndimage.label(ndimage.binary_dilation(al > .3, iterations=3)); z = np.bincount(l.ravel(), minlength=n + 1); z[0] = 0
        al = al * (z[l] > clean * z.max())
    return np.clip(out[0][..., :3] / k, 0, 1), al, np.clip(out[1][..., :3] / k, 0, 1)
