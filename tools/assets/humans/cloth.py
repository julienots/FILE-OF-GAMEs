"""Atelier de couture : chaque vêtement part de la forme du corps (gaine « tights » de MakeHuman), prend de l'ampleur,
puis tombe par simulation de tissu Blender. Les plis obtenus sont cuits plus tard dans les normales."""
import bpy, bmesh, numpy as np, math
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
from .base import BI, BONES

def smooth(a, b, x): t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def fnoise(P, f, seed=0.):
    return np.array([noise.noise(Vector((p[0] * f + seed, p[1] * f + seed * 1.7, p[2] * f - seed))) for p in P])

def new_obj(name, V, F, uv=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F]); me.update()
    if uv is not None:
        l = me.uv_layers.new(name="UVMap"); l.data.foreach_set("uv", np.concatenate([np.asarray(u) for u in uv]).ravel())
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return ob

def verts(ob):
    a = np.empty(len(ob.data.vertices) * 3); ob.data.vertices.foreach_get("co", a); return a.reshape(-1, 3)
def set_verts(ob, V): ob.data.vertices.foreach_set("co", np.asarray(V, float).ravel()); ob.data.update()
def normals(ob):
    a = np.empty(len(ob.data.vertices) * 3); ob.data.vertices.foreach_get("normal", a); return a.reshape(-1, 3)
def active(ob):
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
def modify(ob, kind, **kw):
    active(ob); m = ob.modifiers.new("m", kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=m.name); return ob
def subdiv(ob, n=1, simple=False):
    return modify(ob, "SUBSURF", levels=n, render_levels=n, subdivision_type="SIMPLE" if simple else "CATMULL_CLARK") if n else ob
def smooth_it(ob, n=5, f=.5): return modify(ob, "SMOOTH", iterations=n, factor=f)
def copy(ob, name=None):
    o = ob.copy(); o.data = ob.data.copy(); bpy.context.scene.collection.objects.link(o)
    if name: o.name = name
    return o
def drop(ob): bpy.data.objects.remove(ob, do_unlink=True)

def cut(ob, pred, fair=20):
    """Retire les faces dont le centre vérifie pred(centres Nx3) -> bool."""
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    C = np.array([f.calc_center_median()[:] for f in bm.faces]); k = pred(C)
    bmesh.ops.delete(bm, geom=[f for f, x in zip(bm.faces, k) if x], context="FACES")
    bm.to_mesh(ob.data); bm.free(); ob.data.update(); return fair_edge(ob, fair)

def fair_edge(ob, n=14):
    """Lisse les bords coupés (encolures, ourlets) : plus de marches d'escalier dues aux facettes."""
    e = np.empty(len(ob.data.edges) * 2, int); ob.data.edges.foreach_get("vertices", e); e = e.reshape(-1, 2); c = {}
    for p in ob.data.polygons:
        for k in p.edge_keys: c[k] = c.get(k, 0) + 1
    B = {}
    for (a, b), k in c.items():
        if k == 1: B.setdefault(a, []).append(b); B.setdefault(b, []).append(a)
    ix = np.array([v for v, x in B.items() if len(x) == 2], int)
    if not len(ix) or not n: return ob
    nb = np.array([B[v] for v in ix]); V = verts(ob)
    for _ in range(n): V[ix] = V[ix] * .4 + .3 * (V[nb[:, 0]] + V[nb[:, 1]])
    set_verts(ob, V); return ob

def bvh(ob):
    return BVHTree.FromPolygons([tuple(v) for v in verts(ob)], [tuple(p.vertices) for p in ob.data.polygons])

def push_out(ob, tree, gap):
    """Repousse les sommets qui touchent ou traversent le corps."""
    V = verts(ob)
    for i, v in enumerate(V):
        p, n, _, d = tree.find_nearest(Vector(v))
        if p is None: continue
        s = (Vector(v) - p).dot(n); g = gap[i] if hasattr(gap, "__len__") else gap
        if s < g and d < .12: V[i] = np.array(p + n * g)
    set_verts(ob, V); return ob

class Tailor:
    def __init__(self, body):
        self.b = body
        f = body.faces_of("helper-tights"); V, F, uv, idx = body.sub(f)
        self.V, self.F, self.uv, self.idx = V, F, uv, idx; W = body.W[idx]
        arm = sum(W[:, BI[x + s]] for s in ("_l", "_r") for x in ("upperarm", "lowerarm", "hand")); self.arm = arm
        self.collider = new_obj("collider", *body.sub(body.body_faces)[:2])
        self.tree = bvh(self.collider); self.z = {}
        h = body.head
        self.waist = h["spine_02"][2]; self.hip = h["thigh_l"][2]; self.neck = h["neck_01"][2]; self.knee = h["calf_l"][2]; self.sh = h["upperarm_l"][2]
        self.H = body.top
    # Paramètres le long des membres
    def armt(self, V):
        o = np.zeros(len(V)); 
        for s, sg in (("l", 1), ("r", -1)):
            a, b, c = self.b.head["upperarm_" + s], self.b.head["lowerarm_" + s], self.b.head["hand_" + s]
            L1, L2 = np.linalg.norm(b - a), np.linalg.norm(c - b)
            t1 = (V - a) @ ((b - a) / L1); t2 = (V - b) @ ((c - b) / L2)
            t = np.where(t2 > 0, L1 + t2, np.minimum(t1, L1)) / (L1 + L2); m = V[:, 0] * sg > 0; o[m] = t[m]
        return o
    def body_part(self, name, keep, ample, sub=1):
        """keep(V, armw, armt) -> bool par face ; ample(V, armw, armt, N) -> épaisseur en mètres."""
        C = np.array([self.V[list(f)].mean(0) for f in self.F]); Ca = np.array([self.arm[list(f)].mean() for f in self.F])
        k = keep(C, Ca, self.armt(C)); fs = [i for i in range(len(self.F)) if k[i]]
        used = sorted({v for i in fs for v in self.F[i]}); m = {v: i for i, v in enumerate(used)}
        ob = new_obj(name, self.V[used], [tuple(m[v] for v in self.F[i]) for i in fs], [self.uv[i] for i in fs])
        N = normals(ob); fair_edge(ob); V = verts(ob); a = self.arm[used]; t = self.armt(V)
        set_verts(ob, V + N * np.broadcast_to(ample(V, a, t, N), len(V))[:, None])
        return subdiv(ob, sub)
    def ring(self, ob, z):
        """Boucle de bord la plus basse d'un vêtement, triée par angle (pour y coudre une jupe)."""
        bm = bmesh.new(); bm.from_mesh(ob.data); e = [x for x in bm.edges if x.is_boundary]
        vs = {v.index: v.co.copy() for x in e for v in x.verts if abs(v.co.z - z) < .06 and abs(v.co.x) < .3}
        bm.free(); c = sum(vs.values(), Vector()) / max(1, len(vs))
        return sorted(vs, key=lambda i: math.atan2(vs[i].x - c.x, -(vs[i].y - c.y))), c
    def hull(self, zs, nth=72):
        """Rayon enveloppe du bassin et des jambes, par angle et hauteur (0 = devant, sens +x)."""
        V = self.V; c = np.array([0, V[(abs(V[:, 2] - self.hip) < .05) & (self.arm < .2)][:, 1].mean()]); R = np.zeros((len(zs), nth))
        L = V[self.arm < .1]
        th = np.arange(nth) * 2 * np.pi / nth; D = np.stack([np.sin(th), -np.cos(th)], 1)
        for i, z in enumerate(zs):
            s = L[abs(L[:, 2] - z) < .035]
            R[i] = ((s[:, :2] - c) @ D.T).max(0) if len(s) else (R[i - 1] if i else .15)
        return c, th, D, R
    def skirt(self, name, top, bottom, flare, pleats=0, depth=.0, gap=.012, nth=144, nz=40, opening=0., power=1.2, train=0.):
        """Jupe, basque ou robe : tube autour des deux jambes, évasé, plis relevés à la ceinture, fermé ou fendu devant."""
        zs = np.linspace(top, bottom, nz); c, th, D, R = self.hull(zs, nth)
        R = np.maximum.accumulate(R, 0); u = (top - zs) / (top - bottom)
        V, F, uv = [], [], []
        full = opening <= 0
        ang = th if full else np.linspace(opening, 2 * np.pi - opening, nth)
        for i in range(nz):
            r = np.interp(ang, np.append(th, 2 * np.pi), np.append(R[i], R[i, 0])) + gap + flare * u[i] ** power
            r = r + depth * smooth(0, .25, u[i]) * np.sin(ang * pleats) + train * u[i] ** 2 * np.clip(-np.cos(ang), 0, 1)
            V += [(c[0] + math.sin(a) * q, c[1] - math.cos(a) * q, zs[i]) for a, q in zip(ang, r)]
        n = nth if full else nth - 1
        for i in range(nz - 1):
            for j in range(n):
                a, b = i * nth + j, i * nth + (j + 1) % nth
                F.append((a, a + nth, b + nth, b)); g = lambda jj, ii: (jj / nth * .98 + .01, 1 - ii / (nz - 1) * .98 - .01)
                uv.append([g(j, i), g(j, i + 1), g(j + 1, i + 1), g(j + 1, i)])
        return new_obj(name, V, F, uv)

def simulate(ob, colliders, pin, frames=45, mass=.25, tension=12., bend=.6, thick=.004, shrink=0., self_col=False, quality=6, wind=None, damp=.0, tries=0):
    """Tissu : pin = poids 0..1 par sommet (1 = cousu)."""
    sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = frames; sc.frame_set(1)
    g = ob.vertex_groups.new(name="pin")
    V0 = verts(ob).copy(); E = np.array([e.vertices[:] for e in ob.data.edges]); l0 = np.linalg.norm(V0[E[:, 0]] - V0[E[:, 1]], axis=1) + 1e-6
    for i, w in enumerate(pin):
        if w > .001: g.add([i], float(w), "REPLACE")
    for c in colliders:
        if not any(m.type == "COLLISION" for m in c.modifiers):
            active(c); c.modifiers.new("col", "COLLISION")
        c.collision.thickness_outer = thick; c.collision.cloth_friction = 8; c.collision.use_culling = True
    active(ob); m = ob.modifiers.new("cloth", "CLOTH"); s = m.settings
    s.quality = quality; s.mass = mass; s.tension_stiffness = s.compression_stiffness = tension; s.shear_stiffness = tension * .5
    s.bending_stiffness = bend; s.vertex_group_mass = "pin"; s.shrink_min = shrink; s.air_damping = 1.5
    s.tension_damping = s.compression_damping = 5; s.bending_damping = .5
    m.collision_settings.distance_min = thick; m.collision_settings.collision_quality = 3
    m.collision_settings.use_self_collision = self_col; m.collision_settings.self_distance_min = .003
    m.point_cache.frame_start = 1; m.point_cache.frame_end = frames
    for f in range(1, frames + 1): sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get(); me = ob.evaluated_get(dg).data
    V = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", V); V = V.reshape(-1, 3).copy()
    ob.modifiers.remove(m); sc.frame_set(1)
    # Garde-fou : un tissu qui explose est repris avec plus de sous-pas et moins de raideur, puis laissé tel que coupé.
    bad = not np.isfinite(V).all() or np.abs(V - V0).max() > .6 or (np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1) - l0).max() > .08
    if bad:
        print("tissu divergent :", ob.name, "essai", tries, "écart %.2f" % np.nanmax(np.abs(V - V0)), flush=True); ob.vertex_groups.remove(ob.vertex_groups["pin"])
        if tries < 2: return simulate(ob, colliders, pin, frames, mass, tension * (.5 if tries == 0 else .3), bend * .5, thick, shrink * .5, False, quality * 2 + 2, wind, damp, tries + 1)
        V = V0
    set_verts(ob, V); return ob
