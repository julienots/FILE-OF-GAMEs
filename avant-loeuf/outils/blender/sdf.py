"""Formes implicites en numpy, maillage par marching cubes, allègement par Blender."""
import numpy as np, bpy
from skimage.measure import marching_cubes
V = lambda *a: np.array(a, float)
def sphere(p, c, r): return np.linalg.norm(p - c, axis=-1) - r
def ellipse(p, c, r, rx=0.0):
    q = p - c
    if rx: ca, sa = np.cos(rx), np.sin(rx); q = np.stack([q[..., 0], ca * q[..., 1] + sa * q[..., 2], -sa * q[..., 1] + ca * q[..., 2]], -1)
    k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
    return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -r.min())
def cone(p, a, b, ra, rb):
    ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
def unit(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def grad(f, p, e=4e-4):
    g = np.stack([f(p + d) - f(p - d) for d in np.eye(3) * e], -1); return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)
def projette(f, p, h=0.0, n=4):
    for _ in range(n): p = p - (f(p) - h)[..., None] * grad(f, p) * .9
    return p
def maille(f, bas, haut, pas):
    ax = [np.arange(bas[i], haut[i] + pas, pas) for i in range(3)]; g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v = np.stack([f(t) for t in g]); p, t, _, _ = marching_cubes(v, 0.0, spacing=(pas,) * 3); return p + bas, t[:, ::-1]
def allege(p, t, cible):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = bpy.data.meshes.new("m"); m.from_pydata(p.tolist(), [], t.tolist()); o = bpy.data.objects.new("o", m); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1, cible / len(t)); d.use_symmetry = True; d.symmetry_axis = "X"
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
    q = np.empty(len(e.vertices) * 3); e.vertices.foreach_get("co", q); i = np.empty(len(e.loop_triangles) * 3, int); e.loop_triangles.foreach_get("vertices", i)
    return q.reshape(-1, 3), i.reshape(-1, 3)
def oriente(p, t, f):
    """Triangles tournés vers l'extérieur de la forme."""
    c = p[t].mean(1); n = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); s = (n * grad(f, c)).sum(1) < 0
    t = t.copy(); t[s] = t[s][:, ::-1]; return t
def semis(p, t, rayon, rng, trop=9):
    """Tirage de Poisson sur un maillage ; rayon(points) donne l'espacement local."""
    a = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1) / 2
    r = rayon(p[t].mean(1)); d = a / r ** 2; n = int(d.sum() * trop); k = rng.choice(len(t), n, p=d / d.sum())
    u = np.sqrt(rng.random(n)); v = rng.random(n); q = p[t[k, 0]] * (1 - u)[:, None] + p[t[k, 1]] * (u * (1 - v))[:, None] + p[t[k, 2]] * (u * v)[:, None]
    r = rayon(q); m = r.max(); g = {}; out = []
    for i in range(n):
        c = tuple(np.floor(q[i] / m).astype(int)); ok = True
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for j in g.get((c[0] + dx, c[1] + dy, c[2] + dz), ()):
                        if ((q[i] - q[j]) ** 2).sum() < (r[i] * .95) ** 2: ok = False; break
                    if not ok: break
                if not ok: break
            if not ok: break
        if ok: g.setdefault(c, []).append(i); out.append(i)
    return q[out]
