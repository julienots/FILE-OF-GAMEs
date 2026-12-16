"""Procedural clinker motor skiff for BRUME ("La Sterne").

Builds every mesh and every texture from nothing in Blender (bpy as a Python module),
bakes the procedural materials with Cycles into two PBR texture sets and exports
models/skiff.glb.

    /path/to/python-with-bpy tools/build_skiff.py            # full build (bake 2048)
    SKIFF_QUICK=1 .../python tools/build_skiff.py             # geometry + tiny bake, fast check
    SKIFF_BEAUTY=/tmp/out.png .../python tools/build_skiff.py # also renders a Cycles beauty shot

Coordinates: all geometry is authored in Godot boat-local space (+Y up, +Z bow,
-X starboard) and converted to Blender space with (x, y, z) -> (x, -z, y); the glTF
exporter converts back, so the hull lands exactly on scripts/boat.gd's envelope.

Nodes exported:
  Hull        static hull, wood, paint, deck, console (material SkiffWood)
  Fittings    static metal, rope, fenders, lantern, oars (material SkiffFittings)
  WheelSpin   wheel, origin = hub, spin axis = local Z (boat.gd wheel/Spin)
  Outboard    engine, origin = steering axis (boat.gd engine_pivot)
    Prop      propeller, origin on the shaft, spins about local Z (boat.gd prop)
"""
import bpy
import bmesh
import math
import os
import random
import sys
import time

import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.environ.get("SKIFF_OUT", os.path.join(ROOT, "models", "skiff.glb"))
QUICK = os.environ.get("SKIFF_QUICK", "") != ""
BEAUTY = os.environ.get("SKIFF_BEAUTY", "")
PREVIEW = os.environ.get("SKIFF_PREVIEW", "")  # directory: render procedural previews, no bake/export
TEX_A = 256 if QUICK else int(os.environ.get("SKIFF_TEX_A", "2048"))
TEX_B = 256 if QUICK else int(os.environ.get("SKIFF_TEX_B", "2048"))
WORK = os.environ.get("SKIFF_WORK", os.path.join("/tmp", "skiff_build"))
os.makedirs(WORK, exist_ok=True)
os.makedirs(os.path.dirname(OUT), exist_ok=True)

rng = random.Random(7)
T0 = time.time()


def log(*a):
    print("[skiff %6.1fs]" % (time.time() - T0), *a, flush=True)


# ---------------------------------------------------------------- hull envelope (boat.gd)
STERN_Z = -2.45
BOW_Z = 2.65


def smoothstep(a, b, x):
    s = min(max((x - a) / (b - a), 0.0), 1.0)
    return s * s * (3.0 - 2.0 * s)


def half_width(z):
    if z > 0.2:
        t = min(max((z - 0.2) / 2.5, 0.0), 1.0)
        return 0.95 * max(1.0 - t * t, 0.0) ** 0.6
    t2 = min(max((0.2 - z) / 2.7, 0.0), 1.0)
    return 0.95 - 0.2 * t2 * t2


def keel_y(z):
    return -0.55 + 0.62 * smoothstep(1.3, 2.65, z) + 0.1 * smoothstep(-1.5, -2.45, z)


def sheer_y(z):
    b = smoothstep(0.4, 2.65, z)
    return 0.5 + 0.2 * b * b + 0.04 * smoothstep(-1.6, -2.45, z)


def env(z, t):
    w = half_width(z)
    k = keel_y(z)
    s = sheer_y(z)
    a = t * math.pi * 0.5
    return np.array([w * math.sin(a), k + (s - k) * (1.0 - math.cos(a)) ** 1.15, z])


def env_normal(z, t):
    """Outward unit normal of the starboard-agnostic (x >= 0) envelope."""
    h = 1e-3
    t0, t1 = max(t - h, 0.0), min(t + h, 1.0)
    z0, z1 = max(z - h, STERN_Z), min(z + h, BOW_Z)
    dpt = (env(z, t1) - env(z, t0)) / (t1 - t0)
    dpz = (env(z1, t) - env(z0, t)) / (z1 - z0)
    n = np.cross(dpt, dpz)
    ln = np.linalg.norm(n)
    if ln < 1e-6:
        n = np.array([0.0, -0.3, 1.0])
        ln = np.linalg.norm(n)
    return n / ln


class Section:
    """Arc-length parametrisation of one hull station."""

    def __init__(self, z):
        self.z = z
        self.tt = np.linspace(0.0, 1.0, 801)
        pts = np.array([env(z, t) for t in self.tt])
        seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        self.S = np.concatenate([[0.0], np.cumsum(seg)])
        self.L = max(self.S[-1], 1e-4)
        self.ys = pts[:, 1]

    def t_of_s(self, sn):
        return float(np.interp(min(max(sn, 0.0), 1.0) * self.L, self.S, self.tt))

    def point(self, sn, off=0.0):
        t = self.t_of_s(sn)
        return env(self.z, t) + env_normal(self.z, t) * off

    def normal(self, sn):
        return env_normal(self.z, self.t_of_s(sn))

    def s_at_y(self, y):
        """Girth fraction where the envelope reaches height y (None if below the keel)."""
        ys = self.ys
        if y < ys[0] or y > ys[-1]:
            return None
        t = float(np.interp(y, ys, self.tt))
        return float(np.interp(t, self.tt, self.S)) / self.L


_sec_cache = {}


def section(z):
    key = round(z, 5)
    if key not in _sec_cache:
        _sec_cache[key] = Section(z)
    return _sec_cache[key]


def hull_x_at_y(z, y, off=0.0):
    sec = section(z)
    sn = sec.s_at_y(y)
    if sn is None:
        return None
    return sec.point(sn, off)[0]


# ---------------------------------------------------------------- mesh building
def g2b(p):
    return (float(p[0]), float(-p[2]), float(p[1]))


def bvec(p):
    return Vector(g2b(p))


C_G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def godot_xform(origin, basis_cols=None):
    """Blender world matrix for a Godot transform (basis columns given in Godot space)."""
    m = Matrix.Identity(4)
    if basis_cols is not None:
        for c in range(3):
            for r in range(3):
                m[r][c] = basis_cols[c][r]
    for r in range(3):
        m[r][3] = origin[r]
    return C_G2B @ m @ C_G2B.inverted()


class MB:
    """Collects faces in Godot space with per-corner UV / grain coordinates."""

    def __init__(self):
        self.v = []
        self.f = []
        self.uv = []
        self.gp = []
        self.pid = []
        self.mat = []
        self.mir = []

    def vert(self, p):
        self.v.append(np.asarray(p, dtype=float))
        return len(self.v) - 1

    def face(self, idx, uvs, gps, pid=0.5, mat=0, expect=None, mirror=0):
        idx = list(idx)
        uvs = list(uvs)
        gps = list(gps)
        if expect is not None:
            pts = [self.v[i] for i in idx]
            n = np.zeros(3)
            for k in range(len(pts)):
                n += np.cross(pts[k], pts[(k + 1) % len(pts)])
            if np.dot(n, expect) < 0.0:
                idx.reverse()
                uvs.reverse()
                gps.reverse()
        self.f.append(idx)
        self.uv.append(uvs)
        self.gp.append(gps)
        self.pid.append(pid)
        self.mat.append(mat)
        self.mir.append(mirror)

    def to_object(self, name, mats, smart_uv=False):
        me = bpy.data.meshes.new(name)
        me.from_pydata([g2b(p) for p in self.v], [], self.f)
        me.update()
        assert len(me.polygons) == len(self.f), name
        uvl = me.uv_layers.new(name="UVMap")
        gpa = me.attributes.new("gpos", "FLOAT_VECTOR", "CORNER")
        uvd = []
        gpd = []
        for fi, poly in enumerate(me.polygons):
            for k in range(poly.loop_total):
                uvd.extend(self.uv[fi][k])
                gpd.extend(self.gp[fi][k])
        # (re-fetch: adding an attribute invalidates earlier layer references)
        me.uv_layers["UVMap"].data.foreach_set("uv", uvd)
        me.attributes["gpos"].data.foreach_set("vector", gpd)
        pa = me.attributes.new("pid", "FLOAT", "FACE")
        pa.data.foreach_set("value", self.pid)
        ma = me.attributes.new("mirror", "INT", "FACE")
        ma.data.foreach_set("value", self.mir)
        for m in mats:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", self.mat)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        if smart_uv:
            smart_project(ob)
        return ob


def rand_off():
    return np.array([rng.uniform(-50, 50), rng.uniform(0.12, 0.35) * rng.choice([-1, 1]), rng.uniform(0.08, 0.3)])


def sweep(mb, path, frames, profile, closed_path=False, closed_prof=True, caps=(False, False), pid=None,
          mat=0, mirror=0, scale_fn=None, mat_fn=None, gofs=None, start_u=0.0):
    """Sweep a 2D profile [(a, d)] along path; frames[i] = (A, D) unit axes (Godot space)."""
    pid = rng.random() if pid is None else pid
    gofs = rand_off() if gofs is None else gofs
    npth = len(path)
    npr = len(profile)
    us = [start_u]
    for i in range(1, npth):
        us.append(us[-1] + float(np.linalg.norm(path[i] - path[i - 1])))
    if closed_path:
        us_close = us[-1] + float(np.linalg.norm(path[0] - path[-1]))
    vs = [0.0]
    prof_c = profile + ([profile[0]] if closed_prof else [])
    for k in range(1, len(prof_c)):
        vs.append(vs[-1] + math.dist(prof_c[k], prof_c[k - 1]))
    ring = []
    centers = []
    for i in range(npth):
        A, D = frames[i]
        sc = scale_fn(i) if scale_fn else (1.0, 1.0)
        r = []
        for (a, d) in profile:
            r.append(mb.vert(path[i] + A * a * sc[0] + D * d * sc[1]))
        ring.append(r)
        ca = sum(p[0] for p in profile) / npr
        cd = sum(p[1] for p in profile) / npr
        centers.append(path[i] + A * ca * sc[0] + D * cd * sc[1])
    segs_p = npth if closed_path else npth - 1
    segs_r = npr if closed_prof else npr - 1
    for i in range(segs_p):
        i2 = (i + 1) % npth
        u0 = us[i]
        u1 = us[i2] if i2 > 0 else us_close
        for k in range(segs_r):
            k2 = (k + 1) % npr
            v0, v1 = vs[k], vs[k + 1]
            idx = [ring[i][k], ring[i][k2], ring[i2][k2], ring[i2][k]]
            fc = sum((mb.v[j] for j in idx), np.zeros(3)) / 4.0
            expect = fc - (centers[i] + centers[i2]) * 0.5
            uvs = [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
            pa, pb = profile[k], profile[k2]
            gps = [tuple(np.array([u0, pa[0], pa[1]]) + gofs), tuple(np.array([u0, pb[0], pb[1]]) + gofs),
                   tuple(np.array([u1, pb[0], pb[1]]) + gofs), tuple(np.array([u1, pa[0], pa[1]]) + gofs)]
            m = mat_fn(i, k) if mat_fn else mat
            mb.face(idx, uvs, gps, pid, m, expect, mirror)
    for ci, on in enumerate(caps):
        if not on or closed_path:
            continue
        i = 0 if ci == 0 else npth - 1
        tdir = path[1] - path[0] if ci == 0 else path[-1] - path[-2]
        tdir = tdir / np.linalg.norm(tdir)
        expect = -tdir if ci == 0 else tdir
        c = mb.vert(centers[i])
        for k in range(npr):
            k2 = (k + 1) % npr
            idx = [c, ring[i][k], ring[i][k2]]
            pa, pb = profile[k], profile[k2]
            ca = sum(p[0] for p in profile) / npr
            cd = sum(p[1] for p in profile) / npr
            uvs = [(ca * 1.0, cd), (pa[0], pa[1]), (pb[0], pb[1])]
            uvs = [(x + 10.0 * ci, y) for (x, y) in uvs]
            gps = [tuple(np.array([0.0, ca, cd]) + gofs), tuple(np.array([0.0, pa[0], pa[1]]) + gofs),
                   tuple(np.array([0.0, pb[0], pb[1]]) + gofs)]
            m = mat_fn(i, k) if mat_fn else mat
            mb.face(idx, uvs, gps, pid, m, expect, mirror)


def lathe(mb, origin, axis, profile, segs, pid=None, mat=0, mirror=0, mats=None, gofs=None, ref=None,
          phase=0.0):
    """Revolve [(r, h)] around axis through origin. mats[k] = material of profile segment k."""
    pid = rng.random() if pid is None else pid
    gofs = rand_off() * np.array([1, 0.2, 0.2]) if gofs is None else gofs
    axis = np.asarray(axis, float)
    axis = axis / np.linalg.norm(axis)
    if ref is None:
        ref = np.array([1.0, 0, 0]) if abs(axis[0]) < 0.9 else np.array([0, 1.0, 0])
    e1 = ref - axis * np.dot(ref, axis)
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(axis, e1)
    origin = np.asarray(origin, float)
    rmax = max(p[0] for p in profile) + 1e-4
    vs = [0.0]
    for k in range(1, len(profile)):
        vs.append(vs[-1] + math.dist(profile[k], profile[k - 1]))
    rings = []
    for (r, h) in profile:
        if r < 1e-6:
            rings.append([mb.vert(origin + axis * h)] * segs)
        else:
            rr = []
            for j in range(segs):
                a = phase + 2 * math.pi * j / segs
                rr.append(mb.vert(origin + axis * h + (e1 * math.cos(a) + e2 * math.sin(a)) * r))
            rings.append(rr)
    circ = 2 * math.pi * rmax
    for k in range(len(profile) - 1):
        for j in range(segs):
            j2 = (j + 1) % segs
            idx = [rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]]
            u0 = circ * j / segs
            u1 = circ * (j + 1) / segs
            uvs = [(u0, vs[k]), (u1, vs[k]), (u1, vs[k + 1]), (u0, vs[k + 1])]
            a0 = phase + 2 * math.pi * j / segs
            a1 = phase + 2 * math.pi * (j + 1) / segs
            (r0, h0), (r1, h1) = profile[k], profile[k + 1]
            gps = [(h0, r0 * math.cos(a0), r0 * math.sin(a0)), (h0, r0 * math.cos(a1), r0 * math.sin(a1)),
                   (h1, r1 * math.cos(a1), r1 * math.sin(a1)), (h1, r1 * math.cos(a0), r1 * math.sin(a0))]
            gps = [tuple(np.array(g) + gofs) for g in gps]
            # drop degenerate corners at poles
            keep = []
            for q in range(4):
                if idx[q] not in [idx[w] for w in keep]:
                    keep.append(q)
            if len(keep) < 3:
                continue
            fc = sum((mb.v[idx[q]] for q in keep), np.zeros(3)) / len(keep)
            rad = fc - origin - axis * np.dot(fc - origin, axis)
            rad = rad / max(np.linalg.norm(rad), 1e-9)
            outward = rad * (h1 - h0) - axis * (r1 - r0)
            m = mats[k] if mats else mat
            mb.face([idx[q] for q in keep], [uvs[q] for q in keep], [gps[q] for q in keep], pid, m, outward, mirror)


def bm_to_object(bm, name, mats, mat_fn=None, gofs=None, local_to_godot=None, pid=None, mirror=0,
                 smart_uv=True, drop_fn=None):
    """bmesh authored in a local (length=x, width=y, thickness=z) frame -> object in Blender space."""
    gofs = rand_off() if gofs is None else gofs
    pid = rng.random() if pid is None else pid
    gl = bm.loops.layers.float_vector.new("gpos")
    for f in bm.faces:
        for lp in f.loops:
            co = lp.vert.co
            lp[gl] = Vector((co.x + gofs[0], co.y + gofs[1], co.z + gofs[2]))
    M = local_to_godot if local_to_godot is not None else Matrix.Identity(4)
    full = C_G2B @ M
    bmesh.ops.transform(bm, matrix=full, verts=bm.verts)
    if full.determinant() < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    if drop_fn is not None:
        dead = [f for f in bm.faces if drop_fn(f)]
        bmesh.ops.delete(bm, geom=dead, context="FACES")
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], quad_method="BEAUTY",
                          ngon_method="BEAUTY")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    if mat_fn is not None:
        idx = [mat_fn(p) for p in me.polygons]
        me.polygons.foreach_set("material_index", idx)
    pa = me.attributes.new("pid", "FLOAT", "FACE")
    pa.data.foreach_set("value", [pid] * len(me.polygons))
    ma = me.attributes.new("mirror", "INT", "FACE")
    ma.data.foreach_set("value", [mirror] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    vg = ob.vertex_groups.new(name="wn")
    vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    if smart_uv:
        smart_project(ob)
    return ob


def slab_bm(poly, thick, bevel=0.004, segs=1, crown=None):
    """Extruded polygon [(x, y)] from z=0 to z=thick, edges bevelled."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, 0.0)) for (x, y) in poly]
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=[f])
    if f.normal.z > 0:
        f.normal_flip()
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    top = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    for v in top:
        v.co.z += thick
        if crown:
            v.co.z += crown(v.co.x, v.co.y)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(40)]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, offset_type="OFFSET", segments=segs, profile=0.5,
                        affect="EDGES", clamp_overlap=True)
    return bm


def box_bm(lx, ly, lz, bevel=0.004, segs=1):
    h = (lx / 2, ly / 2)
    bm = slab_bm([(-h[0], -h[1]), (h[0], -h[1]), (h[0], h[1]), (-h[0], h[1])], lz, bevel, segs)
    bmesh.ops.translate(bm, vec=Vector((0, 0, -lz / 2)), verts=bm.verts)
    return bm


def frame_m(origin, xdir, ydir):
    """Godot-space 4x4 from origin and local x/y axes (z = x cross y)."""
    x = np.asarray(xdir, float)
    x /= np.linalg.norm(x)
    y = np.asarray(ydir, float)
    y = y - x * np.dot(x, y)
    y /= np.linalg.norm(y)
    z = np.cross(x, y)
    m = Matrix.Identity(4)
    for r in range(3):
        m[r][0], m[r][1], m[r][2], m[r][3] = x[r], y[r], z[r], origin[r]
    return m


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def smart_project(ob):
    select_only([ob])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.0, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def join(objs, name):
    select_only(objs)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def pack_uvs(ob, margin):
    select_only([ob])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="ANY", scale=True, margin_method="FRACTION",
                            margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


def mirror_flagged(ob):
    """Duplicate faces flagged 'mirror', mirror them across x (Godot/Blender share x), keep UVs."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    lay = bm.faces.layers.int.get("mirror")
    faces = [f for f in bm.faces if f[lay] == 1]
    d = bmesh.ops.duplicate(bm, geom=faces)
    nv = [g for g in d["geom"] if isinstance(g, bmesh.types.BMVert)]
    nf = [g for g in d["geom"] if isinstance(g, bmesh.types.BMFace)]
    for v in nv:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=nf)
    seam = [v for v in bm.verts if abs(v.co.x) < 1e-5]
    bmesh.ops.remove_doubles(bm, verts=seam, dist=1e-5)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def finish_normals(ob, angle=50):
    me = ob.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=math.radians(angle))
    select_only([ob])
    md = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    md.mode = "FACE_AREA"
    md.keep_sharp = True
    md.weight = 50
    if ob.vertex_groups.get("wn") is not None:
        md.vertex_group = "wn"
    bpy.ops.object.modifier_apply(modifier=md.name)


# ================================================================ materials (procedural)
class NB:
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.n = self.nt.nodes
        self.l = self.nt.links

    def node(self, t, ins=None, **props):
        nd = self.n.new(t)
        for k, v in props.items():
            setattr(nd, k, v)
        if ins:
            for k, v in ins.items():
                sock = nd.inputs[k]
                if isinstance(v, bpy.types.NodeSocket):
                    self.l.new(v, sock)
                else:
                    sock.default_value = v
        return nd

    def math(self, op, a, b=None, c=None, clamp=False):
        ins = {0: a}
        if b is not None:
            ins[1] = b
        if c is not None:
            ins[2] = c
        return self.node("ShaderNodeMath", ins, operation=op, use_clamp=clamp).outputs[0]

    def vmath(self, op, a, b=None, out=0):
        ins = {0: a}
        if b is not None:
            ins[1] = b
        return self.node("ShaderNodeVectorMath", ins, operation=op).outputs[out]

    def mixc(self, fac, a, b):
        nd = self.node("ShaderNodeMix", data_type="RGBA")
        for i, v in ((0, fac), (6, a), (7, b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.l.new(v, nd.inputs[i])
            else:
                nd.inputs[i].default_value = v if i == 0 else (tuple(v) + (1.0,))[:4]
        return nd.outputs[2]

    def mixf(self, fac, a, b):
        nd = self.node("ShaderNodeMix", data_type="FLOAT")
        for i, v in ((0, fac), (2, a), (3, b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.l.new(v, nd.inputs[i])
            else:
                nd.inputs[i].default_value = v
        return nd.outputs[0]

    def noise(self, vec, scale=1.0, detail=2.0, rough=0.5, dist=0.0, out="Factor"):
        return self.node("ShaderNodeTexNoise", {"Vector": vec, "Scale": scale, "Detail": detail,
                                                 "Roughness": rough, "Distortion": dist}).outputs[out]

    def ss(self, a, b, x):
        """smoothstep(a, b, x) (works for a > b)."""
        return self.node("ShaderNodeMapRange", {"Value": x, "From Min": a, "From Max": b, "To Min": 0.0,
                                                 "To Max": 1.0}, interpolation_type="SMOOTHSTEP").outputs[0]

    def scale(self, v, s):
        return self.vmath("MULTIPLY", v, tuple(s))

    def attr(self, name, out):
        return self.node("ShaderNodeAttribute", attribute_name=name, attribute_type="GEOMETRY").outputs[out]

    def geom(self):
        return self.node("ShaderNodeNewGeometry")

    def sepxyz(self, v):
        return self.node("ShaderNodeSeparateXYZ", {0: v}).outputs

    def ramp(self, fac, stops):
        nd = self.node("ShaderNodeValToRGB", {0: fac})
        el = nd.color_ramp.elements
        while len(el) > len(stops):
            el.remove(el[-1])
        while len(el) < len(stops):
            el.new(0.5)
        for e, (p, c) in zip(el, stops):
            e.position = p
            e.color = tuple(c) + (1.0,) if len(c) == 3 else c
        return nd.outputs[0]

    def comb(self, x, y, z):
        return self.node("ShaderNodeCombineXYZ", {0: x, 1: y, 2: z}).outputs[0]


CHANNELS = {}  # material name -> dict(base, rough, metal, principled, out, img)


def new_mat(name):
    m = bpy.data.materials.new(name)
    if not m.node_tree:
        m.use_nodes = True
    for nd in list(m.node_tree.nodes):
        m.node_tree.nodes.remove(nd)
    return m, NB(m)


def finish_mat(m, nb, base, rough, metal, normal):
    p = nb.node("ShaderNodeBsdfPrincipled")
    nb.l.new(base, p.inputs["Base Color"])
    for sock, val in ((p.inputs["Roughness"], rough), (p.inputs["Metallic"], metal)):
        if isinstance(val, bpy.types.NodeSocket):
            nb.l.new(val, sock)
        else:
            sock.default_value = val
    nb.l.new(normal, p.inputs["Normal"])
    out = nb.node("ShaderNodeOutputMaterial")
    nb.l.new(p.outputs[0], out.inputs["Surface"])
    em = nb.node("ShaderNodeEmission")
    img = nb.node("ShaderNodeTexImage")
    CHANNELS[m.name] = dict(base=base, rough=rough, metal=metal, p=p, out=out, em=em, img=img, nb=nb)
    return m


def gpos(nb):
    return nb.attr("gpos", "Vector")


def pidf(nb):
    return nb.attr("pid", "Fac")


def godot_pos(nb):
    """(gx, gy, gz) sockets of the shading point in Godot boat space."""
    s = nb.sepxyz(nb.geom().outputs["Position"])
    gz = nb.math("MULTIPLY", s[1], -1.0)
    return s[0], s[2], gz


def edge_mask(nb, radius=0.006, gain=6.0):
    bev = nb.node("ShaderNodeBevel", {"Radius": radius}, samples=8)
    g = nb.geom()
    d = nb.vmath("DOT_PRODUCT", bev.outputs[0], g.outputs["Normal"], out=1)
    e = nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, d), gain, clamp=True)
    return e, bev.outputs[0]


def ao_mask(nb, dist=0.08):
    ao = nb.node("ShaderNodeAmbientOcclusion", {"Distance": dist}, samples=12)
    return ao.outputs["AO"]


def wood(nb, gp, ring_scale=38.0, fiber_scale=170.0):
    """Returns (rings 0..1 thin latewood lines, fibers 0..1, broad 0..1, pores)."""
    warpc = nb.noise(nb.scale(gp, (0.8, 6.0, 6.0)), 1.0, 2.0, out="Color")
    warp = nb.scale(nb.vmath("SUBTRACT", warpc, (0.5, 0.5, 0.5)), (0.0, 0.02, 0.02))
    p = nb.vmath("ADD", gp, warp)
    wv = nb.node("ShaderNodeTexWave", {"Vector": p, "Scale": ring_scale, "Distortion": 6.0, "Detail": 2.0,
                                       "Detail Scale": 0.025, "Detail Roughness": 0.6},
                 wave_type="RINGS", rings_direction="X", wave_profile="SIN")
    rings = nb.math("POWER", wv.outputs["Factor"], 3.0)
    fib = nb.noise(nb.scale(p, (3.0, fiber_scale, fiber_scale)), 1.0, 3.0, 0.55)
    broad = nb.noise(nb.scale(p, (0.7, 7.0, 7.0)), 1.0, 2.0)
    pores = nb.noise(nb.scale(p, (60.0, 900.0, 900.0)), 1.0, 0.0)
    return rings, fib, broad, pores


def wood_color(nb, rings, fib, broad, light, dark, pid=None):
    g = nb.math("ADD", nb.math("MULTIPLY", rings, 0.85), nb.math("MULTIPLY", fib, 0.4))
    g = nb.math("ADD", g, nb.math("MULTIPLY", nb.math("SUBTRACT", broad, 0.5), 0.7))
    col = nb.ramp(g, [(0.12, light), (0.5, tuple(0.62 * a + 0.38 * b for a, b in zip(light, dark))), (0.9, dark)])
    if pid is not None:
        tint = nb.math("MULTIPLY_ADD", pid, 0.35, 0.82)
        col = _mul_col(nb, col, tint)
    return col


def _mul_col(nb, col, f):
    nd = nb.node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
    nd.inputs[0].default_value = 1.0
    nb.l.new(col, nd.inputs[6])
    if isinstance(f, bpy.types.NodeSocket):
        cmb = nb.node("ShaderNodeCombineColor")
        for i in range(3):
            nb.l.new(f, cmb.inputs[i])
        nb.l.new(cmb.outputs[0], nd.inputs[7])
    else:
        nd.inputs[7].default_value = tuple(f) + (1.0,)
    return nd.outputs[2]


def bump(nb, height, strength, distance, normal=None):
    ins = {"Height": height, "Strength": strength, "Distance": distance}
    if normal is not None:
        ins["Normal"] = normal
    return nb.node("ShaderNodeBump", ins).outputs[0]


# ---- set A
def mat_paint():
    m, nb = new_mat("A_paint")
    gp = gpos(nb)
    gx, gy, gz = godot_pos(nb)
    rings, fib, broad, pores = wood(nb, gp)
    edge, bevn = edge_mask(nb, 0.007, 7.0)
    b = nb.ss(0.4, 2.65, gz)
    sheer = nb.math("ADD", nb.math("MULTIPLY", nb.math("MULTIPLY", b, b), 0.2), 0.5)
    sheer = nb.math("ADD", sheer, nb.math("MULTIPLY", nb.ss(-1.6, -2.45, gz), 0.04))
    dsh = nb.math("SUBTRACT", sheer, gy)
    pos = nb.geom().outputs["Position"]
    navy = (0.011, 0.024, 0.052)
    fade = nb.noise(nb.scale(pos, (1.2, 0.5, 1.2)), 1.0, 3.0)
    col = nb.mixc(nb.math("MULTIPLY", fade, 0.6), navy, (0.03, 0.05, 0.085))
    stripe = nb.math("MULTIPLY", nb.ss(0.047, 0.050, dsh), nb.math("SUBTRACT", 1.0, nb.ss(0.071, 0.074, dsh)))
    col = nb.mixc(stripe, col, (0.62, 0.57, 0.43))
    af = nb.math("SUBTRACT", 1.0, nb.ss(0.008, 0.011, gy))
    afcol = nb.mixc(nb.noise(nb.scale(pos, (3, 3, 3)), 1.0, 4.0), (0.16, 0.028, 0.014), (0.11, 0.03, 0.02))
    col = nb.mixc(af, col, afcol)
    # waterline grime band
    grime_n = nb.noise(nb.scale(pos, (6, 1.5, 10)), 1.0, 4.0)
    band = nb.math("MULTIPLY", nb.ss(-0.06, 0.0, gy), nb.math("SUBTRACT", 1.0, nb.ss(0.02, 0.13, gy)))
    band = nb.math("MULTIPLY", band, nb.ss(0.35, 0.65, grime_n))
    col = nb.mixc(nb.math("MULTIPLY", band, 0.65), col, (0.045, 0.05, 0.03))
    # salt crust streaks
    salt_n = nb.noise(nb.scale(pos, (7, 7, 1.3)), 1.0, 5.0, 0.6)
    salt = nb.math("MULTIPLY", nb.ss(0.0, 0.04, gy), nb.math("SUBTRACT", 1.0, nb.ss(0.08, 0.38, gy)))
    salt = nb.math("MULTIPLY", salt, nb.ss(0.6, 0.8, salt_n))
    col = nb.mixc(nb.math("MULTIPLY", salt, 0.22), col, (0.3, 0.32, 0.32))
    # scuffs near the gunwale (long horizontal scratches)
    scr = nb.noise(nb.scale(pos, (60, 1.5, 60)), 1.0, 3.0, 0.7)
    scuff = nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, nb.ss(0.05, 0.3, dsh)), nb.ss(0.62, 0.7, scr))
    scuff = nb.math("MULTIPLY", scuff, nb.math("SUBTRACT", 1.0, af))
    col = nb.mixc(nb.math("MULTIPLY", scuff, 0.5), col, (0.2, 0.22, 0.25))
    # edge chips: primer then bare grey wood
    chip_n = nb.noise(nb.scale(pos, (40, 40, 40)), 1.0, 6.0, 0.65)
    chip = nb.ss(0.85, 0.95, nb.math("ADD", nb.math("MULTIPLY", edge, 0.9), nb.math("MULTIPLY", chip_n, 0.55)))
    deep = nb.ss(0.6, 0.7, chip_n)
    bare = nb.mixc(deep, (0.32, 0.29, 0.22), (0.17, 0.13, 0.09))
    col = nb.mixc(chip, col, bare)
    rough = nb.mixf(af, nb.math("ADD", 0.36, nb.math("MULTIPLY", fade, 0.15)), 0.82)
    rough = nb.mixf(nb.math("MAXIMUM", salt, chip), rough, 0.8)
    rough = nb.mixf(band, rough, 0.7)
    brush = nb.noise(nb.scale(pos, (12, 0.8, 12)), 1.0, 3.0)
    h = nb.math("ADD", nb.math("MULTIPLY", fib, 0.25), nb.math("MULTIPLY", brush, 0.12))
    h = nb.math("SUBTRACT", h, nb.math("MULTIPLY", chip, 0.35))
    h = nb.math("ADD", h, nb.math("MULTIPLY", nb.math("MULTIPLY", salt, salt_n), 0.2))
    nrm = bump(nb, h, 0.35, 0.002, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrm)


def mat_varnish(name="A_varnish", light=(0.30, 0.175, 0.085), dark=(0.10, 0.05, 0.02), interior=True,
                seams=None):
    m, nb = new_mat(name)
    gp = gpos(nb)
    gx, gy, gz = godot_pos(nb)
    pos = nb.geom().outputs["Position"]
    rings, fib, broad, pores = wood(nb, gp)
    col = wood_color(nb, rings, fib, broad, light, dark, pidf(nb))
    edge, bevn = edge_mask(nb, 0.006, 6.0)
    ao = ao_mask(nb, 0.09)
    dirt = nb.math("SUBTRACT", 1.0, ao)
    col = nb.mixc(nb.math("MULTIPLY", dirt, 0.75), col, (0.05, 0.035, 0.02))
    # weathering: dull grey patches + worn edges
    wn = nb.noise(nb.scale(pos, (2.5, 2.5, 2.5)), 1.0, 4.0)
    weath = nb.ss(0.55, 0.75, wn)
    worn = nb.ss(0.5, 0.9, nb.math("ADD", nb.math("MULTIPLY", edge, 0.8),
                                    nb.math("MULTIPLY", nb.noise(nb.scale(pos, (30, 30, 30)), 1.0, 5.0), 0.45)))
    grey = _mul_col(nb, col, (1.3, 1.27, 1.24))
    col = nb.mixc(nb.math("MULTIPLY", worn, 0.7), col, grey)
    col = nb.mixc(nb.math("MULTIPLY", weath, 0.15), col, (0.17, 0.14, 0.11))
    rough = nb.math("ADD", 0.3, nb.math("MULTIPLY", fib, 0.1))
    rough = nb.mixf(nb.math("MAXIMUM", worn, nb.math("MULTIPLY", weath, 0.6)), rough, 0.68)
    if interior:
        wet = nb.ss(-0.22, -0.46, gy)
        tide_n = nb.noise(nb.scale(pos, (3, 3, 3)), 1.0, 2.0)
        tide_y = nb.math("ADD", gy, nb.math("MULTIPLY", tide_n, 0.05))
        tide = nb.math("SUBTRACT", 1.0, nb.ss(0.0, 0.006, nb.math("ABSOLUTE", nb.math("ADD", tide_y, 0.33))))
        col = nb.mixc(nb.math("MULTIPLY", wet, 0.75), col, _mul_col(nb, col, (0.38, 0.36, 0.33)))
        col = nb.mixc(nb.math("MULTIPLY", tide, 0.35), col, (0.32, 0.3, 0.26))
        rough = nb.mixf(wet, rough, 0.22)
    h = nb.math("ADD", nb.math("MULTIPLY", fib, 0.5), nb.math("MULTIPLY", rings, 0.25))
    h = nb.math("ADD", h, nb.math("MULTIPLY", pores, 0.08))
    if seams is not None:
        spacing, off = seams
        y = nb.math("ABSOLUTE", nb.sepxyz(gp)[1])
        q = nb.math("DIVIDE", nb.math("SUBTRACT", y, off), spacing)
        dist = nb.math("MULTIPLY", nb.math("ABSOLUTE", nb.math("SUBTRACT", q, nb.math("ROUND", q))), spacing)
        seam = nb.math("SUBTRACT", 1.0, nb.ss(0.0012, 0.0028, dist))
        plank_r = nb.node("ShaderNodeTexWhiteNoise", {0: nb.comb(nb.math("ROUND", q), 3.0, 1.0)},
                          noise_dimensions="3D").outputs["Value"]
        col = _mul_col(nb, col, nb.math("MULTIPLY_ADD", plank_r, 0.35, 0.82))
        col = nb.mixc(seam, col, (0.012, 0.011, 0.01))
        rough = nb.mixf(seam, rough, 0.6)
        h = nb.math("SUBTRACT", h, nb.math("MULTIPLY", seam, 0.6))
    nrm = bump(nb, h, 0.22, 0.0015, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrm)


def mat_teak():
    m, nb = new_mat("A_teak")
    gp = gpos(nb)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    rings, fib, broad, pores = wood(nb, gp, 34.0, 150.0)
    col = wood_color(nb, rings, fib, broad, (0.27, 0.24, 0.185), (0.085, 0.07, 0.05), pidf(nb))
    edge, bevn = edge_mask(nb, 0.005, 6.0)
    ao = ao_mask(nb, 0.06)
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.85), col, (0.03, 0.025, 0.02))
    dirt_n = nb.noise(nb.scale(pos, (5, 5, 5)), 1.0, 5.0)
    col = nb.mixc(nb.math("MULTIPLY", nb.ss(0.5, 0.8, dirt_n), 0.45), col, (0.07, 0.06, 0.045))
    col = nb.mixc(nb.math("MULTIPLY", edge, 0.5), col, (0.36, 0.33, 0.27))
    wet = nb.ss(-0.36, -0.5, gy)
    col = nb.mixc(nb.math("MULTIPLY", wet, 0.8), col, _mul_col(nb, col, (0.4, 0.38, 0.35)))
    rough = nb.math("ADD", 0.68, nb.math("MULTIPLY", fib, 0.18))
    rough = nb.mixf(wet, rough, 0.35)
    h = nb.math("ADD", nb.math("MULTIPLY", rings, 0.7), nb.math("MULTIPLY", fib, 0.6))
    h = nb.math("ADD", h, nb.math("MULTIPLY", pores, 0.15))
    nrm = bump(nb, h, 0.5, 0.002, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrm)


# ---- set B
def mat_bronze(name="B_bronze", base=(0.55, 0.33, 0.13)):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    edge, bevn = edge_mask(nb, 0.003, 8.0)
    ao = ao_mask(nb, 0.03)
    n1 = nb.noise(nb.scale(pos, (25, 25, 25)), 1.0, 5.0)
    pat = nb.ss(0.35, 0.75, nb.math("ADD", nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 1.2),
                                     nb.math("MULTIPLY", n1, 0.6)))
    pat = nb.math("MULTIPLY", pat, nb.math("SUBTRACT", 1.0, edge))
    tarn = nb.mixc(n1, base, _mul_col(nb, nb.mixc(0.0, base, base), (0.5, 0.45, 0.4)))
    col = nb.mixc(nb.math("MULTIPLY", pat, 0.85), tarn, (0.1, 0.2, 0.15))
    col = nb.mixc(nb.math("MULTIPLY", edge, 0.6), col, (0.75, 0.5, 0.25))
    metal = nb.math("SUBTRACT", 1.0, nb.math("MULTIPLY", pat, 0.9))
    rough = nb.mixf(pat, nb.math("ADD", 0.28, nb.math("MULTIPLY", n1, 0.25)), 0.8)
    rough = nb.mixf(edge, rough, 0.18)
    nrm = bump(nb, nb.math("MULTIPLY", n1, pat), 0.3, 0.001, bevn)
    return finish_mat(m, nb, col, rough, metal, nrm)


def mat_paint_metal(name, base, band=None, chip_col=(0.5, 0.5, 0.52), gloss=0.3, scum=None):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    gp = gpos(nb)
    edge, bevn = edge_mask(nb, 0.004, 7.0)
    ao = ao_mask(nb, 0.05)
    n1 = nb.noise(nb.scale(pos, (35, 35, 35)), 1.0, 6.0, 0.65)
    fade = nb.noise(nb.scale(pos, (4, 4, 4)), 1.0, 3.0)
    col = nb.mixc(nb.math("MULTIPLY", fade, 0.35), base, _mul_col(nb, nb.mixc(0.0, base, base), (1.25, 1.25, 1.25)))
    hgt = nb.sepxyz(gp)[0]
    if band is not None:
        lo, hi, bcol, pin = band
        bm = nb.math("MULTIPLY", nb.ss(lo - 0.002, lo, hgt), nb.math("SUBTRACT", 1.0, nb.ss(hi, hi + 0.002, hgt)))
        col = nb.mixc(bm, col, bcol)
        for yy in (lo - 0.009, hi + 0.007):
            pm = nb.math("MULTIPLY", nb.ss(yy - 0.0015, yy, hgt), nb.math("SUBTRACT", 1.0, nb.ss(yy + 0.003, yy + 0.0045, hgt)))
            col = nb.mixc(pm, col, pin)
    dirt = nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.8)
    col = nb.mixc(dirt, col, (0.02, 0.02, 0.018))
    chip = nb.ss(0.85, 0.95, nb.math("ADD", nb.math("MULTIPLY", edge, 0.9), nb.math("MULTIPLY", n1, 0.5)))
    col = nb.mixc(chip, col, chip_col)
    rough = nb.mixf(chip, nb.math("ADD", gloss, nb.math("MULTIPLY", fade, 0.15)), 0.35)
    metal = nb.math("MULTIPLY", chip, 1.0)
    if scum is not None:
        gx_, gy_, gz_ = godot_pos(nb)
        sc = nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, nb.ss(scum - 0.05, scum + 0.05, gy_)),
                     nb.ss(0.4, 0.7, nb.noise(nb.scale(pos, (12, 12, 3)), 1.0, 4.0)))
        col = nb.mixc(nb.math("MULTIPLY", sc, 0.6), col, (0.35, 0.36, 0.33))
        rough = nb.mixf(sc, rough, 0.85)
    scr = nb.noise(nb.scale(pos, (90, 90, 5)), 1.0, 2.0)
    h = nb.math("ADD", nb.math("MULTIPLY", nb.ss(0.6, 0.7, scr), -0.2), nb.math("MULTIPLY", chip, -0.4))
    nrm = bump(nb, h, 0.3, 0.001, bevn)
    return finish_mat(m, nb, col, rough, metal, nrm)


def mat_simple(name, base, rough_v, metal_v=0.0, noise_amt=0.15, bump_s=0.2, nscale=40.0, dirt_col=None):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    edge, bevn = edge_mask(nb, 0.003, 6.0)
    ao = ao_mask(nb, 0.04)
    n1 = nb.noise(nb.scale(pos, (nscale,) * 3), 1.0, 5.0)
    col = nb.mixc(nb.math("MULTIPLY", n1, noise_amt * 2), base, _mul_col(nb, nb.mixc(0.0, base, base), (0.6, 0.6, 0.6)))
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.7), col, dirt_col or (0.02, 0.02, 0.02))
    rough = nb.math("ADD", rough_v, nb.math("MULTIPLY", n1, 0.12))
    nrm = bump(nb, n1, bump_s, 0.001, bevn)
    return finish_mat(m, nb, col, rough, metal_v, nrm)


def mat_fender():
    m, nb = new_mat("B_fender")
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    edge, bevn = edge_mask(nb, 0.004, 4.0)
    ao = ao_mask(nb, 0.05)
    n1 = nb.noise(nb.scale(pos, (10, 10, 2)), 1.0, 5.0)
    col = nb.mixc(nb.math("MULTIPLY", nb.ss(0.45, 0.75, n1), 0.6), (0.72, 0.73, 0.71), (0.45, 0.44, 0.38))
    low = nb.math("SUBTRACT", 1.0, nb.ss(0.05, 0.2, gy))
    col = nb.mixc(nb.math("MULTIPLY", low, 0.6), col, (0.3, 0.32, 0.27))
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.8), col, (0.1, 0.1, 0.09))
    rough = nb.math("ADD", 0.4, nb.math("MULTIPLY", n1, 0.2))
    nrm = bump(nb, nb.noise(nb.scale(pos, (80, 80, 80)), 1.0, 3.0), 0.08, 0.001, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrm)


def mat_rope():
    m, nb = new_mat("B_rope")
    gp = gpos(nb)
    s = nb.sepxyz(gp)
    ang = nb.math("ARCTAN2", s[2], s[1])
    ph = nb.math("ADD", nb.math("MULTIPLY", s[0], 2 * math.pi / 0.03), nb.math("MULTIPLY", ang, 3.0))
    strand = nb.math("ADD", 0.5, nb.math("MULTIPLY", nb.math("SINE", ph), 0.5))
    fib = nb.noise(nb.comb(nb.math("MULTIPLY", s[0], 40.0), nb.math("MULTIPLY", ang, 8.0), 0.0), 1.0, 4.0)
    col = nb.ramp(nb.math("ADD", nb.math("MULTIPLY", strand, 0.6), nb.math("MULTIPLY", fib, 0.4)),
                  [(0.1, (0.08, 0.06, 0.035)), (0.9, (0.42, 0.34, 0.2))])
    pos = nb.geom().outputs["Position"]
    dirt = nb.noise(nb.scale(pos, (6, 6, 6)), 1.0, 3.0)
    col = nb.mixc(nb.math("MULTIPLY", nb.ss(0.5, 0.75, dirt), 0.5), col, (0.12, 0.11, 0.08))
    edge, bevn = edge_mask(nb, 0.002, 2.0)
    nrm = bump(nb, nb.math("ADD", strand, nb.math("MULTIPLY", fib, 0.3)), 0.9, 0.002, bevn)
    return finish_mat(m, nb, col, 0.9, 0.0, nrm)


def mat_rubber():
    m, nb = new_mat("B_rubber")
    gp = gpos(nb)
    s = nb.sepxyz(gp)
    ang = nb.math("ARCTAN2", s[2], s[1])
    knurl = nb.math("MULTIPLY", nb.math("SINE", nb.math("MULTIPLY", s[0], 2 * math.pi / 0.006)),
                    nb.math("SINE", nb.math("MULTIPLY", ang, 18.0)))
    pos = nb.geom().outputs["Position"]
    n1 = nb.noise(nb.scale(pos, (30, 30, 30)), 1.0, 4.0)
    col = nb.mixc(nb.math("MULTIPLY", n1, 0.5), (0.018, 0.018, 0.018), (0.05, 0.048, 0.045))
    edge, bevn = edge_mask(nb, 0.003, 4.0)
    nrm = bump(nb, knurl, 0.25, 0.001, bevn)
    return finish_mat(m, nb, col, nb.math("ADD", 0.72, nb.math("MULTIPLY", n1, 0.15)), 0.0, nrm)


# ================================================================ scene setup
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.unit_settings.scale_length = 1.0

log("materials")
MA = {
    "paint": mat_paint(),
    "varnish": mat_varnish(),
    "teak": mat_teak(),
    "deck": mat_varnish("A_deck", (0.32, 0.17, 0.075), (0.11, 0.05, 0.018), False, seams=(0.075, 0.045)),
    "console": mat_varnish("A_console", (0.19, 0.075, 0.035), (0.06, 0.022, 0.01), False, seams=(0.08, 0.0)),
    "outer_wood": mat_varnish("A_outer_wood", (0.26, 0.14, 0.065), (0.09, 0.04, 0.016), False),
}
MB_ = {
    "wood": mat_varnish("B_wood", (0.30, 0.16, 0.07), (0.10, 0.045, 0.018), False),
    "bronze": mat_bronze(),
    "cowl": mat_paint_metal("B_cowl", (0.5, 0.5, 0.47), band=(0.47, 0.53, (0.012, 0.028, 0.06), (0.45, 0.04, 0.02))),
    "leg": mat_paint_metal("B_leg", (0.028, 0.03, 0.033), scum=0.1, gloss=0.38),
    "rubber": mat_rubber(),
    "fender": mat_fender(),
    "rope": mat_rope(),
    "black": mat_paint_metal("B_black", (0.02, 0.02, 0.02), chip_col=(0.12, 0.05, 0.025), gloss=0.45),
    "glass": mat_simple("B_glass", (0.45, 0.42, 0.3), 0.06, 0.0, 0.05, 0.02, 10.0, (0.1, 0.09, 0.06)),
    "steel": mat_simple("B_steel", (0.5, 0.5, 0.5), 0.35, 1.0, 0.2, 0.2, 60.0, (0.15, 0.07, 0.03)),
}
A_MATS = list(MA.values())
B_MATS = list(MB_.values())
AI = {k: i for i, k in enumerate(MA)}
BI = {k: i for i, k in enumerate(MB_)}

# ================================================================ SET A: hull
log("hull skins")
N_STRAKES = 8
W = np.array([1.2, 1.05, 1.0, 1.0, 1.0, 1.0, 1.0, 1.1])
SB = np.concatenate([[0.0], np.cumsum(W) / W.sum()])
T_LAND = 0.015
PT = 0.016
LAP = 0.022
zs = list(np.linspace(STERN_Z, 1.55, 24))
for i in range(1, 15):
    v = i / 14.0
    zs.append(1.55 + (BOW_Z - 1.55) * (1.0 - (1.0 - v) ** 2.2))
ZS = zs


def outer_prof(L, T_LAND=T_LAND):
    pts = []
    for j in range(N_STRAKES):
        s0, s1 = SB[j], SB[j + 1]
        c = s0 + 0.007 / L
        pts.append((s0, 0.0, j))
        pts.append((s0 + 0.0025 / L, 0.6 * T_LAND, j))
        pts.append((c, T_LAND, j))
        m = (c + s1) * 0.5
        pts.append((m, T_LAND * (s1 - m) / (s1 - c), j))
    pts.append((1.0, 0.0, N_STRAKES - 1))
    return pts


def inner_prof(L, T_LAND=T_LAND):
    pts = []
    for j in range(N_STRAKES):
        s0, s1 = SB[j], SB[j + 1]

        def f(s):
            return T_LAND * (s1 - s) / (s1 - s0) - PT
        start = s0 + LAP / L if j > 0 else 0.0
        end = s1 + LAP / L if j < N_STRAKES - 1 else 1.0
        pts.append((start, f(start), j))
        pts.append(((start + end) * 0.5, f((start + end) * 0.5), j))
        if j < N_STRAKES - 1:
            pts.append((end - 0.003 / L, f(end - 0.003 / L), j))
            pts.append((end, f(end) + 0.35 * T_LAND, j))
        else:
            pts.append((1.0, f(1.0), j))
    return pts


def build_skin(mb, inner):
    grid = []
    strake_of = []
    gofs = [rand_off() for _ in range(N_STRAKES)]
    for z in ZS:
        sec = section(z)
        # planks are feathered into the stem rabbet: the laps fade out at the bow
        tl = T_LAND * (1.0 - smoothstep(2.3, 2.64, z))
        prof = inner_prof(sec.L, tl) if inner else outer_prof(sec.L, tl)
        row = []
        for (sn, off, j) in prof:
            row.append((sec.point(sn, off), sn, off, j, sec.normal(sn)))
        grid.append(row)
    ncol = len(grid[0])
    strake_of = [grid[0][c][3] for c in range(ncol)]
    # arc-length coordinates
    U = np.zeros((len(ZS), ncol))
    V = np.zeros((len(ZS), ncol))
    for i in range(len(ZS)):
        for c in range(ncol):
            if i > 0:
                U[i][c] = U[i - 1][c] + np.linalg.norm(grid[i][c][0] - grid[i - 1][c][0])
            if c > 0:
                V[i][c] = V[i][c - 1] + np.linalg.norm(grid[i][c][0] - grid[i][c - 1][0])
    vid = [[mb.vert(grid[i][c][0]) for c in range(ncol)] for i in range(len(ZS))]
    mat = AI["varnish"] if inner else AI["paint"]
    for i in range(len(ZS) - 1):
        for c in range(ncol - 1):
            j = strake_of[c]
            idx = [vid[i][c], vid[i][c + 1], vid[i + 1][c + 1], vid[i + 1][c]]
            expect = grid[i][c][4] + grid[i + 1][c + 1][4]
            if inner:
                expect = -expect
            uvs = [(U[i][c], V[i][c]), (U[i][c + 1], V[i][c + 1]), (U[i + 1][c + 1], V[i + 1][c + 1]),
                   (U[i + 1][c], V[i + 1][c])]
            gps = []
            for (ii, cc) in ((i, c), (i, c + 1), (i + 1, c + 1), (i + 1, c)):
                sec = section(ZS[ii])
                gps.append(tuple(np.array([U[ii][cc], (grid[ii][cc][1] - SB[j]) * sec.L, grid[ii][cc][2]]) + gofs[j]))
            mb.face(idx, uvs, gps, (j * 0.37) % 1.0, mat, expect, mirror=1)


def outward_h(z):
    n = env_normal(z, 1.0)
    h = np.array([n[0], 0.0, n[2]])
    return h / max(np.linalg.norm(h), 1e-6)


parts_a = []
mb = MB()
build_skin(mb, False)
build_skin(mb, True)
parts_a.append(mb.to_object("skins", A_MATS))

log("gunwale, rubbing strake, inwale, riser, ribs")
mb = MB()
# rubbing strake (half round, varnished) along the outside of the sheer strake
zr = [z for z in ZS if z <= 2.62] + [2.645]
path, frames = [], []
for z in zr:
    sec = section(z)
    sn = 1.0 - 0.021 / sec.L
    path.append(sec.point(sn, 0.002))
    n = sec.normal(sn)
    up = sec.point(min(sn + 0.01, 1.0)) - sec.point(sn - 0.01)
    up = up - n * np.dot(up, n)
    up /= np.linalg.norm(up)
    frames.append((up, n))
rub = [(-0.017, 0.0), (-0.015, 0.009), (-0.009, 0.016), (0.0, 0.019), (0.009, 0.016), (0.015, 0.009), (0.017, 0.0)]
sweep(mb, path, frames, rub, closed_prof=False, caps=(True, False), mat=AI["outer_wood"], mirror=1)
# gunwale cap
path, frames = [], []
for z in zr:
    path.append(env(z, 1.0))
    frames.append((outward_h(z), np.array([0.0, 1.0, 0.0])))
cap = [(-0.056, 0.0), (-0.056, 0.015), (-0.05, 0.022), (0.022, 0.022), (0.029, 0.015), (0.029, 0.0)]
sweep(mb, path, frames, cap, caps=(True, False), mat=AI["varnish"], mirror=1)


def inner_strip(y_top, height, depth, z0, z1, mat, off=-PT - 0.002):
    path, frames = [], []
    for z in [z0] + [z for z in ZS if z0 < z < z1] + [z1]:
        sec = section(z)
        sn = sec.s_at_y(y_top - height * 0.5)
        if sn is None:
            continue
        p = sec.point(sn, off)
        n = sec.normal(sn)
        up = np.array([0.0, 1.0, 0.0])
        up = up - n * np.dot(up, n)
        up /= np.linalg.norm(up)
        path.append(p)
        frames.append((up, n))
    h = height * 0.5
    prof = [(-h, 0.0), (-h, -depth + 0.004), (-h + 0.004, -depth), (h - 0.004, -depth), (h, -depth + 0.004), (h, 0.0)]
    sweep(mb, path, frames, prof, closed_prof=False, caps=(True, True), mat=mat, mirror=1)


# inwale follows the sheer: build with per-station y
path, frames = [], []
for z in [z for z in ZS if z <= 2.1]:
    sec = section(z)
    sn = sec.s_at_y(sheer_y(z) - 0.03)
    p = sec.point(sn, -PT - 0.002)
    n = sec.normal(sn)
    up = np.array([0.0, 1.0, 0.0]) - n * n[1]
    up /= np.linalg.norm(up)
    path.append(p)
    frames.append((up, n))
prof = [(-0.026, 0.0), (-0.026, -0.022), (-0.022, -0.026), (0.026, -0.026), (0.026, 0.0)]
sweep(mb, path, frames, prof, closed_prof=False, caps=(True, True), mat=AI["varnish"], mirror=1)
inner_strip(0.178, 0.045, 0.022, -2.425, 1.62, AI["varnish"], -PT - 0.024)

# ribs (steam-bent frames)
RIB_Z = list(np.linspace(-2.05, 1.85, 11))
for zr_ in RIB_Z:
    sec = section(zr_)
    s_top = sec.s_at_y(sheer_y(zr_) - 0.055)
    path, frames = [], []
    for k in range(13):
        sn = 0.04 + (s_top - 0.04) * k / 12.0
        p = sec.point(sn, -PT - 0.003)
        n = sec.normal(sn)
        side = np.array([0.0, 0.0, 1.0]) - n * n[2]
        side /= np.linalg.norm(side)
        path.append(p)
        frames.append((side, n))
    prof = [(-0.017, 0.0), (-0.017, -0.014), (-0.012, -0.02), (0.012, -0.02), (0.017, -0.014), (0.017, 0.0)]
    sweep(mb, path, frames, prof, closed_prof=False, caps=(False, True), mat=AI["varnish"], mirror=1)
parts_a.append(mb.to_object("strips", A_MATS))

log("keel, stem, transom")
mb = MB()
# keel + stem centre-line timber
kp = []
for z in np.linspace(STERN_Z - 0.02, 2.45, 34):
    kp.append(np.array([0.0, keel_y(min(max(z, STERN_Z), BOW_Z)), z]))
corner = np.array([0.0, keel_y(BOW_Z), BOW_Z])
for k in range(1, 7):
    a = (k / 7.0) * math.pi * 0.5
    r = 0.05
    kp.append(corner + np.array([0.0, r - r * math.cos(a), -r + r * math.sin(a)]) * np.array([0, 1, 1]) + np.array([0, 0, 0.0]))
for y in np.linspace(keel_y(BOW_Z) + 0.12, sheer_y(BOW_Z) + 0.05, 6):
    kp.append(np.array([0.0, y, BOW_Z]))
frames = []
for i in range(len(kp)):
    t = kp[min(i + 1, len(kp) - 1)] - kp[max(i - 1, 0)]
    t /= np.linalg.norm(t)
    out = np.array([0.0, -t[2], t[1]])  # rotate tangent by -90 deg in yz: forward->down, up->forward
    frames.append((np.array([1.0, 0, 0]), out))
kprof = [(-0.027, -0.03), (-0.027, 0.02), (-0.02, 0.036), (-0.008, 0.042), (0.008, 0.042), (0.02, 0.036),
         (0.027, 0.02), (0.027, -0.03)]


def kscale(i):
    z = kp[i][2]
    y = kp[i][1]
    if y > keel_y(BOW_Z) + 0.05:
        return (0.85, 0.75)
    return (1.0, 1.0 - 0.25 * smoothstep(2.0, 2.65, z))


sweep(mb, kp, frames, kprof, caps=(True, True), mat=AI["paint"], scale_fn=kscale)
parts_a.append(mb.to_object("keel", A_MATS))

# transom: outline = outer clinker section at the stern, slightly proud
sec = section(STERN_Z)
half = []
for (sn, off, j) in outer_prof(sec.L):
    p = sec.point(sn, max(off, 0.0) + 0.005)
    half.append((p[0], p[1]))
half = [h for h in half if h[1] < sheer_y(STERN_Z) - 0.002]
ts = sheer_y(STERN_Z)
top = []
for k in range(9):
    x = half[-1][0] * (1 - k / 8.0)
    top.append((x, ts + 0.028 * (1 - (x / half[-1][0]) ** 2) + 0.004))
outline = [(x, y) for (x, y) in half] + top[:-1] + [(0.0, top[-1][1])]
full = outline + [(-x, y) for (x, y) in reversed(outline[1:-1])]
# dedupe near points
clean = []
for p in full:
    if not clean or math.dist(p, clean[-1]) > 0.002:
        clean.append(p)
if math.dist(clean[0], clean[-1]) < 0.002:
    clean.pop()
bm = slab_bm(clean, 0.032, 0.005, 1)
M = Matrix.Translation((0, 0, STERN_Z - 0.008)) @ Matrix.Rotation(math.pi, 4, "Y")
# local slab: x,y plane, thickness +z. Rotated about Y by pi: x -> -x, z -> -z; place outer face at STERN_Z-0.008
M = Matrix(((-1, 0, 0, 0), (0, 1, 0, 0), (0, 0, -1, STERN_Z - 0.008 + 0.032), (0, 0, 0, 1)))
parts_a.append(bm_to_object(bm, "transom", A_MATS, local_to_godot=M,
                            mat_fn=lambda p: AI["paint"] if p.normal.y > 0.5 else AI["varnish"],
                            gofs=np.array([3.0, 0.3, 0.2])))
# transom top rail
bm = box_bm(2 * half[-1][0] + 0.03, 0.075, 0.02, 0.005)
rail_y = ts + 0.004 + 0.01
for v in bm.verts:
    xn = v.co.x / (half[-1][0] + 0.015)
    v.co.z += 0.028 * (1 - min(xn * xn, 1.0))
parts_a.append(bm_to_object(bm, "transom_cap", A_MATS, mat_fn=lambda p: AI["varnish"],
                            local_to_godot=Matrix(((1, 0, 0, 0), (0, 0, 1, rail_y), (0, -1, 0, STERN_Z + 0.02), (0, 0, 0, 1)))))
# quarter knees and transom knee
for sgn in (1.0,):
    zk0 = STERN_Z + 0.025
    xin = hull_x_at_y(zk0, ts - 0.02, -PT - 0.028)
    xin2 = hull_x_at_y(-2.12, sheer_y(-2.12) - 0.02, -PT - 0.028)
    poly = [(zk0, xin - 0.24), (zk0, xin), (-2.12, xin2), (-2.2, xin2 - 0.03), (-2.28, xin - 0.1), (-2.36, xin - 0.19)]
    poly = [(x, z) for (z, x) in poly]
    bm = slab_bm(poly, 0.028, 0.004, 1)
    Mk = Matrix(((1, 0, 0, 0), (0, 0, 1, ts - 0.036), (0, 1, 0, 0), (0, 0, 0, 1)))
    ob = bm_to_object(bm, "qknee", A_MATS, local_to_godot=Mk, mat_fn=lambda p: AI["varnish"], mirror=1)
    parts_a.append(ob)
poly = [(STERN_Z + 0.03, keel_y(STERN_Z) + 0.02), (STERN_Z + 0.03, -0.12), (STERN_Z + 0.1, -0.12),
        (-2.1, keel_y(-2.1) + 0.12), (-1.95, keel_y(-1.95) + 0.03)]
bm = slab_bm([(z, y) for (z, y) in poly], 0.045, 0.004)
parts_a.append(bm_to_object(bm, "tknee", A_MATS, mat_fn=lambda p: AI["varnish"],
                            local_to_godot=Matrix(((0, 0, 1, -0.0225), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))))

log("floor, thwarts, sheets, deck, console")
FLOOR_TOP = -0.325
SL_W = 0.112
SL_T = 0.022


def inner_hw(z, y):
    x = hull_x_at_y(z, y, -PT - 0.004)
    return x if x is not None else 0.0


for i in range(9):
    xc = (i - 4) * 0.13
    if xc < 0:
        continue
    zin = [z for z in np.arange(-2.3, 1.95, 0.01) if inner_hw(z, FLOOR_TOP - SL_T) > abs(xc) + SL_W / 2 + 0.01]
    if not zin:
        continue
    za, zb = min(zin), max(zin)
    pieces = [(za, -1.06), (-1.05, zb)] if za < -1.06 else [(za, zb)]
    for (p0, p1) in pieces:
        bm = box_bm(p1 - p0, SL_W, SL_T, 0.004)
        Mf = Matrix(((0, 1, 0, xc), (0, 0, 1, FLOOR_TOP - SL_T / 2), (1, 0, 0, (p0 + p1) / 2), (0, 0, 0, 1)))
        ob = bm_to_object(bm, "slat", A_MATS, local_to_godot=Mf, mat_fn=lambda p: AI["teak"],
                          mirror=1 if xc > 0 else 0, drop_fn=lambda f: f.normal.z < -0.9)
        parts_a.append(ob)
for zr_ in RIB_Z:
    w = inner_hw(zr_, FLOOR_TOP - SL_T - 0.03)
    if w < 0.15:
        continue
    bm = box_bm(2 * w - 0.02, 0.04, 0.035, 0.003)
    parts_a.append(bm_to_object(bm, "bearer", A_MATS, mat_fn=lambda p: AI["teak"],
                                local_to_godot=Matrix(((1, 0, 0, 0), (0, 0, 1, FLOOR_TOP - SL_T - 0.0175), (0, -1, 0, zr_ + 0.045), (0, 0, 0, 1)))))


def thwart(zc, depth, ytop, thick=0.025):
    w = min(inner_hw(zc - depth / 2, ytop - thick), inner_hw(zc + depth / 2, ytop - thick)) - 0.003
    bm = box_bm(2 * w, depth, thick, 0.005)
    return bm_to_object(bm, "thwart", A_MATS, mat_fn=lambda p: AI["varnish"],
                        local_to_godot=Matrix(((1, 0, 0, 0), (0, 0, 1, ytop - thick / 2), (0, -1, 0, zc), (0, 0, 0, 1)))), w


for zt in (1.25, 0.6):
    ob, w = thwart(zt, 0.26, 0.225)
    parts_a.append(ob)
    # hanging knees
    ytop = sheer_y(zt) - 0.06
    pts = [(w - 0.17, 0.225)]
    for k in range(6):
        y = 0.225 + (ytop - 0.225) * k / 5.0
        pts.append((inner_hw(zt, y) - 0.001, y))
    pts += [(inner_hw(zt, ytop) - 0.035, ytop)]
    for k in range(1, 6):
        a = k / 6.0
        pts.append((w - 0.035 - (0.135) * (a ** 1.6) * 1.0 + 0.0, ytop - (ytop - 0.25) * (a ** 0.6)))
    pts = [pts[0]] + pts[1:]
    bm = slab_bm(pts, 0.024, 0.004)
    parts_a.append(bm_to_object(bm, "knee", A_MATS, mat_fn=lambda p: AI["varnish"], mirror=1,
                                local_to_godot=Matrix(((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, zt - 0.012), (0, 0, 0, 1)))))
    # pillar under the thwart
    lmb = MB()
    lathe(lmb, (0, FLOOR_TOP, zt), (0, 1, 0), [(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.02, 0.035), (0.018, 0.25),
                                                (0.022, 0.4), (0.018, 0.5), (0.03, 0.52), (0.03, 0.525), (0.0, 0.526)],
          10, mat=AI["varnish"])
    parts_a.append(lmb.to_object("pillar", A_MATS, smart_uv=True))

# stern sheets: athwartships boards
SH0, SH1 = STERN_Z + 0.04, -1.84
bw = (SH1 - SH0 - 3 * 0.012) / 4
for k in range(4):
    za = SH0 + k * (bw + 0.012)
    ob, w = thwart(za + bw / 2, bw, 0.2, 0.022)
    parts_a.append(ob)

# foredeck
ZD0 = 2.0
dz = [ZD0 + (BOW_Z - 0.006 - ZD0) * (1 - (1 - k / 12.0) ** 1.4) for k in range(13)]
bm = bmesh.new()
rows = []
for z in dz:
    xe = max(half_width(z) - 0.048, 0.004)
    rows.append([bm.verts.new((xe * (k / 4.0 - 1.0) * 1.0, z, 0.0)) for k in range(9)])
for i in range(len(rows) - 1):
    for k in range(8):
        bm.faces.new([rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]])
for i, z in enumerate(dz):
    xe = max(half_width(z) - 0.048, 0.004)
    for v in rows[i]:
        xn = v.co.x / xe
        v.co.z = sheer_y(z) + 0.02 + 0.012 * (1 - xn * xn)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
for f in bm.faces:
    if f.normal.z < 0:
        f.normal_flip()
r = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
for g in r["geom"]:
    if isinstance(g, bmesh.types.BMVert):
        g.co.z -= 0.02
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(40)]
bmesh.ops.bevel(bm, geom=edges, offset=0.004, segments=1, affect="EDGES", clamp_overlap=True)
# local: x=Godot x, y=Godot z, z=Godot y ; grain along y -> gpos needs (length, across, depth)
for v in bm.verts:
    pass
deck_M = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
gl = bm.loops.layers.float_vector.new("gpos")
for f in bm.faces:
    for lp in f.loops:
        co = lp.vert.co
        lp[gl] = Vector((co.y, co.x, co.z))
bmesh.ops.transform(bm, matrix=C_G2B @ deck_M, verts=bm.verts)
bmesh.ops.reverse_faces(bm, faces=bm.faces)  # deck_M has det -1
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
me = bpy.data.meshes.new("deck")
bm.to_mesh(me)
bm.free()
for m_ in A_MATS:
    me.materials.append(m_)
me.polygons.foreach_set("material_index", [AI["deck"]] * len(me.polygons))
me.attributes.new("pid", "FLOAT", "FACE")
me.attributes.new("mirror", "INT", "FACE")
deck_ob = bpy.data.objects.new("deck", me)
scene.collection.objects.link(deck_ob)
deck_ob.vertex_groups.new(name="wn").add(list(range(len(me.vertices))), 1.0, "REPLACE")
smart_project(deck_ob)
parts_a.append(deck_ob)
# deck beam under the aft edge of the deck
w = half_width(ZD0) - 0.05
bm = box_bm(2 * w, 0.045, 0.05, 0.004)
parts_a.append(bm_to_object(bm, "dbeam", A_MATS, mat_fn=lambda p: AI["varnish"],
                            local_to_godot=Matrix(((1, 0, 0, 0), (0, 0, 1, sheer_y(ZD0) - 0.02), (0, -1, 0, ZD0 + 0.02), (0, 0, 0, 1)))))
# lantern post
LZ = 2.3
LPOS = np.array([0.0, sheer_y(LZ) + 0.95, LZ])
y0 = sheer_y(LZ) + 0.02
bm = box_bm(LPOS[1] - y0 + 0.01, 0.045, 0.045, 0.006)
for v in bm.verts:
    t = (v.co.x + (LPOS[1] - y0) / 2) / (LPOS[1] - y0)
    s = 1.0 - 0.25 * t
    v.co.y *= s
    v.co.z *= s
parts_a.append(bm_to_object(bm, "lpost", A_MATS, mat_fn=lambda p: AI["varnish"],
                            local_to_godot=Matrix(((0, 1, 0, 0), (1, 0, 0, (LPOS[1] + y0) / 2 - 0.005), (0, 0, -1, LZ), (0, 0, 0, 1)))))
bm = box_bm(0.12, 0.09, 0.03, 0.006)
parts_a.append(bm_to_object(bm, "lpost_base", A_MATS, mat_fn=lambda p: AI["varnish"],
                            local_to_godot=Matrix(((0, 1, 0, 0), (0, 0, 1, y0 + 0.017), (-1, 0, 0, LZ), (0, 0, 0, 1)))))

# steering console (profile in z/y, extruded across x)
HUB = np.array([0.0, 0.86, -0.4])
AX = np.array([0.0, math.sin(0.5), math.cos(0.5)])
FACE_P = HUB + AX * 0.15
fd = np.array([0.0, AX[2], -AX[1]])  # up the face (y up, z aft)
f_top = FACE_P + fd * 0.115
f_bot = FACE_P - fd * 0.33
prof = [(-0.10, FLOOR_TOP), (0.13, FLOOR_TOP), (0.13, 0.985), (f_top[2], f_top[1]), (f_bot[2], f_bot[1]),
        (-0.10, f_bot[1] - 0.04)]
bm = slab_bm([(z, y) for (z, y) in prof], 0.48, 0.007, 1)
Mc = Matrix(((0, 0, 1, -0.24), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
cgofs = np.array([1.0, 0.0, 0.3])


def console_gp(bm):
    pass


ob = bm_to_object(bm, "console", A_MATS, local_to_godot=Mc, mat_fn=lambda p: AI["console"], gofs=cgofs,
                  drop_fn=lambda f: f.normal.y < -0.9)
# grain along the vertical: rewrite gpos (length = Godot y, across = Godot x)
me = ob.data
ga = me.attributes["gpos"]
co = np.array([me.vertices[l.vertex_index].co[:] for l in me.loops])
gpv = np.stack([co[:, 2] + 7.0, co[:, 0], -co[:, 1] + 0.25], axis=1)
ga.data.foreach_set("vector", gpv.ravel())
parts_a.append(ob)
# console top lid (overhanging board)
lid_len = math.dist((0.13, 0.985), (f_top[2], f_top[1])) + 0.05
mid = ((0.13 + f_top[2]) / 2, (0.985 + f_top[1]) / 2 + 0.011)
ang = math.atan2(f_top[1] - 0.985, f_top[2] - 0.13)
bm = box_bm(lid_len, 0.53, 0.022, 0.005)
xd = np.array([0.0, math.sin(ang), math.cos(ang)])
yd = np.array([1.0, 0.0, 0.0])
Ml = frame_m(np.array([0.0, mid[1], mid[0]]), xd, yd)
parts_a.append(bm_to_object(bm, "lid", A_MATS, local_to_godot=Ml, mat_fn=lambda p: AI["console"]))
# shaft collar on the console face is part of the fittings set

hull = join(parts_a, "Hull")
log("hull tris (half)", sum(len(p.vertices) - 2 for p in hull.data.polygons))

# ================================================================ SET B: fittings
log("fittings")
parts_b = []
PART = {"Fittings": 0, "WheelSpin": 1, "Outboard": 2, "Prop": 3}


def tag(ob, part):
    a = ob.data.attributes.new("part", "INT", "FACE")
    a.data.foreach_set("value", [part] * len(ob.data.polygons))
    parts_b.append(ob)
    return ob


# ---- wheel (built directly at its boat position; separated later)
WHEEL_M = frame_m(HUB, np.array([1.0, 0, 0]), np.array([0.0, math.cos(-0.5), math.sin(-0.5)]))
Wn = np.array(WHEEL_M)


def wl(p):
    """wheel local -> Godot boat"""
    v = Wn @ np.array([p[0], p[1], p[2], 1.0])
    return v[:3]


wX, wY, wZ = Wn[:3, 0], Wn[:3, 1], Wn[:3, 2]
mb = MB()
R = 0.228
path, frames = [], []
for k in range(44):
    a = 2 * math.pi * k / 44
    rad = np.array([math.cos(a), math.sin(a), 0.0])
    path.append(wl(rad * R))
    frames.append((wX * rad[0] + wY * rad[1], wZ))
rimp = []
for k in range(8):
    a = 2 * math.pi * k / 8 + math.pi / 8
    rimp.append((0.017 * math.cos(a), 0.021 * math.sin(a)))
sweep(mb, path, frames, rimp, closed_path=True, mat=BI["wood"])
for k in range(8):
    a = 2 * math.pi * k / 8
    d = wX * math.cos(a) + wY * math.sin(a)
    prof = [(0.0, 0.035), (0.011, 0.04), (0.015, 0.06), (0.011, 0.078), (0.009, 0.2), (0.0105, 0.244),
            (0.016, 0.262), (0.0115, 0.284), (0.0175, 0.308), (0.0125, 0.328), (0.006, 0.336), (0.0, 0.338)]
    lathe(mb, HUB, d, [(r, h) for (r, h) in prof], 8, mat=BI["wood"], ref=wZ)
lathe(mb, HUB, wZ, [(0.0, -0.058), (0.02, -0.058), (0.026, -0.052), (0.03, -0.042), (0.046, -0.036),
                    (0.052, -0.012), (0.05, 0.02), (0.04, 0.04), (0.024, 0.05), (0.024, 0.075)], 14,
      mats=[BI["bronze"], BI["bronze"], BI["bronze"], BI["wood"], BI["wood"], BI["wood"], BI["wood"], BI["wood"], BI["wood"]])
tag(mb.to_object("WheelSpin", B_MATS), PART["WheelSpin"])

# ---- static fittings
mb = MB()
# wheel shaft + flange on the console face
lathe(mb, HUB, AX, [(0.0, 0.07), (0.016, 0.07), (0.016, 0.14), (0.045, 0.142), (0.05, 0.148), (0.05, 0.152)], 12,
      mat=BI["bronze"])
# compass binnacle on the console top
ctop = np.array([0.0, 0.985 + (f_top[1] - 0.985) * (0.13 - 0.0) / (0.13 - f_top[2]) + 0.021, -0.0])
lathe(mb, ctop + np.array([0, 0, 0.0]), (0, 1, 0), [(0.0, 0.0), (0.075, 0.0), (0.078, 0.008), (0.07, 0.03),
                                                     (0.064, 0.034)], 16, mat=BI["bronze"])
lathe(mb, ctop, (0, 1, 0), [(0.064, 0.034), (0.06, 0.05), (0.045, 0.068), (0.022, 0.078), (0.0, 0.081)], 16,
      mat=BI["glass"])
# throttle lever on the starboard (-x) side of the console
tb = np.array([-0.245, 0.72, 0.03])
lathe(mb, tb, (-1, 0, 0), [(0.0, 0.0), (0.045, 0.0), (0.045, 0.02), (0.035, 0.03), (0.0, 0.031)], 12, mat=BI["bronze"])
lv_dir = np.array([-0.15, 0.95, 0.35])
lv_dir /= np.linalg.norm(lv_dir)
lathe(mb, tb + np.array([-0.03, 0, 0]), lv_dir, [(0.0, 0.0), (0.009, 0.0), (0.007, 0.15), (0.0, 0.151)], 8,
      mat=BI["steel"])
lathe(mb, tb + np.array([-0.03, 0, 0]) + lv_dir * 0.15, lv_dir,
      [(0.0, -0.01), (0.016, -0.006), (0.02, 0.012), (0.015, 0.03), (0.0, 0.034)], 10, mat=BI["black"])


def horn_cleat(o, along, up, length=0.15):
    along = np.asarray(along, float)
    up = np.asarray(up, float)
    side = np.cross(up, along)
    pth, fr = [], []
    for k in range(9):
        u = (k / 8.0 - 0.5) * length
        h = 0.032 - 0.5 * (2 * u / length) ** 2 * 0.012
        pth.append(o + along * u + up * h)
        tt = along + up * (-(2 * u / length) * 0.024 / length)
        tt /= np.linalg.norm(tt)
        upp = up - tt * np.dot(up, tt)
        upp /= np.linalg.norm(upp)
        fr.append((side, upp))
    circ = [(math.cos(2 * math.pi * k / 8) * 0.0085, math.sin(2 * math.pi * k / 8) * 0.0085) for k in range(8)]

    def sc(i):
        f = 1.0 - 0.45 * abs(i / 8.0 - 0.5) * 2
        return (f, f)
    sweep(mb, pth, fr, circ, caps=(True, True), mat=BI["bronze"], scale_fn=sc)
    for sgn in (-1, 1):
        lathe(mb, o + along * sgn * 0.03, up, [(0.0, -0.002), (0.016, -0.002), (0.016, 0.004), (0.009, 0.01),
                                               (0.008, 0.028), (0.0, 0.03)], 8, mat=BI["bronze"])


deck_top = lambda z: sheer_y(z) + 0.032
horn_cleat(np.array([0.0, deck_top(2.47), 2.47]), (0, 0, 1), (0, 1, 0), 0.13)
for sgn in (1, -1):
    zc = -2.2
    x = (half_width(zc) - 0.013) * sgn
    horn_cleat(np.array([x, sheer_y(zc) + 0.022, zc]), (0, 0, 1), (0, 1, 0), 0.13)
    # oarlock: socket + horn
    zo = 0.95
    xo = (half_width(zo) - 0.013) * sgn
    yo = sheer_y(zo) + 0.022
    lathe(mb, (xo, yo, zo), (0, 1, 0), [(0.0, -0.001), (0.024, -0.001), (0.024, 0.004), (0.012, 0.01),
                                       (0.011, 0.016), (0.0, 0.017)], 10, mat=BI["bronze"])
    pth, fr = [], []
    for k in range(11):
        a = math.pi * k / 10.0
        pth.append(np.array([xo, yo + 0.055 - 0.036 * math.sin(a), zo + 0.036 * math.cos(a)]))
        tt = np.array([0.0, -math.cos(a), -math.sin(a)])
        fr.append((np.array([1.0, 0, 0]), np.cross(np.array([1.0, 0, 0]), tt)))
    circ = [(math.cos(2 * math.pi * k / 7) * 0.007, math.sin(2 * math.pi * k / 7) * 0.007) for k in range(7)]
    sweep(mb, pth, fr, circ, caps=(True, True), mat=BI["bronze"])
    lathe(mb, (xo, yo, zo), (0, 1, 0), [(0.0, 0.01), (0.0065, 0.01), (0.0065, 0.024), (0.0, 0.025)], 7,
          mat=BI["bronze"])

# fenders hanging on the port (+x) and starboard sides
for sgn in (1, -1):
    zf = 0.35
    ytop, ybot = 0.43, 0.06
    xt = hull_x_at_y(zf, ytop) + 0.024 + 0.066
    xb = hull_x_at_y(zf, ybot) + 0.004 + 0.066
    top = np.array([xt * sgn, ytop, zf])
    bot = np.array([xb * sgn, ybot, zf])
    ax = top - bot
    ln = np.linalg.norm(ax)
    ax /= ln
    prof = [(0.0, -0.005), (0.022, -0.004), (0.045, 0.012), (0.058, 0.035), (0.066, 0.07), (0.067, ln * 0.5),
            (0.066, ln - 0.07), (0.058, ln - 0.035), (0.045, ln - 0.012), (0.022, ln + 0.004), (0.0, ln + 0.005)]
    lathe(mb, bot, ax, prof, 14, mat=BI["fender"])
    lathe(mb, top + ax * 0.005, ax, [(0.0, 0.0), (0.012, 0.0), (0.01, 0.022), (0.0, 0.024)], 8, mat=BI["fender"])
    # lanyard to the gunwale cap: up, over the rubbing strake and cap, down inside
    xc_ = (half_width(zf)) * sgn
    pts = [top + ax * 0.02, np.array([(xt - 0.03) * sgn, sheer_y(zf) - 0.0, zf + 0.01]),
           np.array([(xc_ + 0.03 * sgn), sheer_y(zf) + 0.03, zf + 0.012]),
           np.array([(xc_ - 0.02 * sgn), sheer_y(zf) + 0.03, zf + 0.012]),
           np.array([(xc_ - 0.07 * sgn), sheer_y(zf) - 0.01, zf + 0.008])]
    # smooth with chaikin
    for _ in range(2):
        nw = [pts[0]]
        for a_, b_ in zip(pts[:-1], pts[1:]):
            nw += [a_ * 0.75 + b_ * 0.25, a_ * 0.25 + b_ * 0.75]
        nw.append(pts[-1])
        pts = nw
    fr = []
    for i in range(len(pts)):
        tt = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        tt /= np.linalg.norm(tt)
        a_ = np.cross(tt, np.array([0, 0, 1.0]))
        a_ /= np.linalg.norm(a_)
        fr.append((a_, np.cross(tt, a_)))
    circ = [(math.cos(2 * math.pi * k / 6) * 0.005, math.sin(2 * math.pi * k / 6) * 0.005) for k in range(6)]
    sweep(mb, pts, fr, circ, caps=(True, True), mat=BI["rope"])

# coiled mooring line on the stern sheets (port side) with its tail to the port stern cleat
cc = np.array([0.42, 0.2, -2.1])
pts = []
turns = 4.3
nseg = int(turns * 22)
for k in range(nseg + 1):
    a = 2 * math.pi * k / 22
    lap = k / 22.0
    rr = 0.115 - 0.004 * lap + 0.006 * math.sin(a * 2 + lap)
    yy = 0.0095 + 0.0035 * math.sin(a + 0.7 * lap) + (0.012 if lap > 3 else 0.0) * smoothstep(3.0, 3.6, lap)
    pts.append(cc + np.array([math.cos(a) * rr * 1.06, yy, math.sin(a) * rr * 0.94]))
cl = np.array([(half_width(-2.2) - 0.013), sheer_y(-2.2) + 0.022 + 0.032, -2.2])
last = pts[-1]
tail = [last + (cl - last) * f + np.array([0, 0.06 * math.sin(math.pi * f), 0]) for f in np.linspace(0.08, 0.86, 7)]
tail.append(cl + np.array([0.0, 0.0, 0.07]))
for k in range(1, 8):
    a = 2 * math.pi * k / 7 * 1.3
    tail.append(cl + np.array([0.012 * math.sin(a), 0.006 * math.cos(a) + 0.004, 0.07 - 0.14 * k / 7]))
pts += tail
fr = []
for i in range(len(pts)):
    tt = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
    tt /= np.linalg.norm(tt)
    a_ = np.cross(tt, np.array([0, 1.0, 0]))
    if np.linalg.norm(a_) < 1e-3:
        a_ = np.array([1.0, 0, 0])
    a_ /= np.linalg.norm(a_)
    fr.append((a_, np.cross(tt, a_)))
circ = [(math.cos(2 * math.pi * k / 6) * 0.0095, math.sin(2 * math.pi * k / 6) * 0.0095) for k in range(6)]
sweep(mb, pts, fr, circ, caps=(True, True), mat=BI["rope"], gofs=np.zeros(3))

# lantern head
lp = LPOS
lathe(mb, lp, (0, 1, 0), [(0.0, -0.005), (0.03, -0.005), (0.062, 0.0), (0.066, 0.012), (0.05, 0.024)], 12,
      mat=BI["black"])
lathe(mb, lp, (0, 1, 0), [(0.05, 0.024), (0.058, 0.06), (0.064, 0.11), (0.06, 0.16), (0.048, 0.196)], 12,
      mat=BI["glass"])
lathe(mb, lp, (0, 1, 0), [(0.048, 0.196), (0.072, 0.205), (0.07, 0.218), (0.036, 0.255), (0.022, 0.26),
                          (0.022, 0.29), (0.03, 0.295), (0.0, 0.3)], 12, mat=BI["black"])
for k in range(4):
    a = math.pi / 4 + k * math.pi / 2
    d = np.array([math.cos(a), 0, math.sin(a)])
    pth = [lp + d * 0.058 + np.array([0, 0.02, 0]), lp + d * 0.072 + np.array([0, 0.11, 0]),
           lp + d * 0.06 + np.array([0, 0.2, 0])]
    fr = []
    for i in range(3):
        tt = pth[min(i + 1, 2)] - pth[max(i - 1, 0)]
        tt /= np.linalg.norm(tt)
        fr.append((np.cross(tt, d) / np.linalg.norm(np.cross(tt, d)), d))
    sweep(mb, pth, fr, [(0.004, 0), (0, 0.004), (-0.004, 0), (0, -0.004)], caps=(True, True), mat=BI["black"])
pth, fr = [], []
for k in range(13):
    a = math.pi * k / 12
    pth.append(lp + np.array([0.035 * math.cos(a), 0.3 + 0.04 * math.sin(a), 0.0]))
    tt = np.array([-math.sin(a), math.cos(a), 0.0])
    fr.append((np.array([0, 0, 1.0]), np.cross(tt, np.array([0, 0, 1.0]))))
sweep(mb, pth, fr, [(0.003, 0), (0, 0.003), (-0.003, 0), (0, -0.003)], caps=(True, True), mat=BI["black"])

# oars lying on the floorboards, blades forward
for sgn in (1, -1):
    xo = 0.43 * sgn
    z0, z1 = -1.72, 0.5
    yc = FLOOR_TOP + 0.024
    o = np.array([xo, yc, z0])
    d = np.array([0.0, 0.0, 1.0])
    prof = [(0.0, -0.002), (0.014, 0.0), (0.017, 0.02), (0.016, 0.1), (0.014, 0.12), (0.02, 0.14), (0.021, 0.9),
            (0.024, 0.95), (0.024, 1.05), (0.02, 1.1), (0.018, 1.5), (0.014, 1.6), (0.0, 1.62)]
    lathe(mb, o, d, prof, 8, mat=BI["wood"], ref=np.array([0, 1.0, 0]))
    # blade: flattened lofted plate from z0+1.5 to the tip
    bl = z1 - (z0 + 1.48)
    pth = [o + d * (1.48 + bl * k / 8.0) for k in range(9)]
    fr = [(np.array([1.0, 0, 0]), np.array([0, 1.0, 0]))] * 9
    bprof = [(-1.0, 0.0), (-0.85, 0.5), (0.0, 1.0), (0.85, 0.5), (1.0, 0.0), (0.85, -0.5), (0.0, -1.0), (-0.85, -0.5)]

    def bsc(i):
        t = i / 8.0
        w = 0.016 + 0.06 * min(t / 0.35, 1.0) ** 0.7 - (0.02 * ((t - 0.85) / 0.15) ** 2 if t > 0.85 else 0.0)
        th = 0.012 - 0.006 * t
        return (w, th)
    sweep(mb, pth, fr, bprof, caps=(False, True), mat=BI["wood"], scale_fn=bsc)

# outboard clamp bracket (static on the transom)
TOPC = ts + 0.058
for sgn in (1, -1):
    poly = [(STERN_Z - 0.03, 0.36), (STERN_Z - 0.012, 0.36), (STERN_Z - 0.012, TOPC), (STERN_Z + 0.075, TOPC),
            (STERN_Z + 0.075, TOPC - 0.1), (STERN_Z + 0.095, TOPC - 0.1), (STERN_Z + 0.095, TOPC + 0.02),
            (STERN_Z - 0.03, TOPC + 0.02), (-2.57 + 0.035, 0.6), (-2.57 + 0.035, 0.38)]
    bm = slab_bm([(z, y) for (z, y) in poly], 0.012, 0.0025)
    ob = bm_to_object(bm, "clamp", B_MATS, mat_fn=lambda p: BI["leg"],
                      local_to_godot=Matrix(((0, 0, 1, sgn * 0.065 - 0.006), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1))))
    tag(ob, PART["Fittings"])
    # clamp screw with T handle
    sc_o = np.array([sgn * 0.065, TOPC - 0.07, STERN_Z + 0.085])
    lathe(mb, sc_o, (0, 0, 1), [(0.0, -0.055), (0.007, -0.055), (0.007, 0.03), (0.014, 0.035), (0.014, 0.045),
                                (0.0, 0.046)], 8, mat=BI["steel"])
    pth = [sc_o + np.array([-0.045, 0, 0.04]), sc_o + np.array([0.045, 0, 0.04])]
    lathe(mb, pth[0], (1, 0, 0), [(0.0, 0.0), (0.006, 0.0), (0.006, 0.09), (0.0, 0.0901)], 8, mat=BI["steel"])
    lathe(mb, np.array([sgn * 0.065, TOPC - 0.07, STERN_Z + 0.024]), (0, 0, 1),
          [(0.0, 0.0), (0.022, 0.0), (0.022, 0.012), (0.0, 0.013)], 10, mat=BI["steel"])
tag(mb.to_object("fit_static", B_MATS), PART["Fittings"])

# ---- outboard (engine local -> boat)
EP = np.array([0.0, sheer_y(STERN_Z) - 0.05, STERN_Z - 0.12])


def el(p):
    return EP + np.asarray(p, float)


def squircle(cz, a, b, n=3.2, k=18, cx=0.0):
    out = []
    for i in range(k):
        t = 2 * math.pi * i / k
        c, s = math.cos(t), math.sin(t)
        x = b * math.copysign(abs(c) ** (2 / n), c)
        z = cz + a * math.copysign(abs(s) ** (2 / n), s)
        out.append((cx + x, z))
    return out


def foil(zf, zb, h, k=14):
    """symmetric foil, leading edge at zf (front, +z), trailing at zb"""
    out = []
    for i in range(k):
        t = 2 * math.pi * i / k
        u = 0.5 - 0.5 * math.cos(t)  # 0 at LE, 1 at TE
        th = h * (1.0 - u) ** 0.15 * (u ** 0.5 + 0.0) * 1.25 if u > 0 else 0.0
        th = h * 2.6 * math.sqrt(max(u, 0.0)) * (1 - u) ** 0.9 * 0.55 + (0.002 if u < 1 else 0.0)
        x = th * (1 if math.sin(t) >= 0 else -1)
        z = zf + (zb - zf) * (1 - u) ** 1.0 if False else zf - (zf - zb) * u
        out.append((x, z))
    return out


def loft(mb, rings_y, mat, mats=None, cap_top=True, cap_bot=True, gofs=None):
    """rings_y: list of (y, [(x, z)...]) in engine-local; all rings same count."""
    gofs = rand_off() if gofs is None else gofs
    k = len(rings_y[0][1])
    vid = []
    for (y, ring) in rings_y:
        vid.append([mb.vert(el((x, y, z))) for (x, z) in ring])
    cen = [el((np.mean([p[0] for p in r]), y, np.mean([p[1] for p in r]))) for (y, r) in rings_y]
    vs = [0.0]
    for i in range(1, len(rings_y)):
        vs.append(vs[-1] + abs(rings_y[i][0] - rings_y[i - 1][0]))
    for i in range(len(rings_y) - 1):
        per = 0.0
        for j in range(k):
            j2 = (j + 1) % k
            idx = [vid[i][j], vid[i][j2], vid[i + 1][j2], vid[i + 1][j]]
            fc = sum((mb.v[q] for q in idx), np.zeros(3)) / 4
            expect = fc - (cen[i] + cen[i + 1]) * 0.5
            seg = math.dist(rings_y[i][1][j], rings_y[i][1][j2])
            uvs = [(per, vs[i]), (per + seg, vs[i]), (per + seg, vs[i + 1]), (per, vs[i + 1])]
            per += seg
            gps = []
            for (ii, jj) in ((i, j), (i, j2), (i + 1, j2), (i + 1, j)):
                x, z = rings_y[ii][1][jj]
                gps.append((rings_y[ii][0], x, z))
            m = mats[i] if mats else mat
            mb.face(idx, uvs, gps, 0.5, m, expect)
    for (ci, on) in ((0, cap_bot), (len(rings_y) - 1, cap_top)):
        if not on:
            continue
        y, ring = rings_y[ci]
        c = mb.vert(cen[ci])
        sgn = -1 if ci == 0 else 1
        for j in range(k):
            j2 = (j + 1) % k
            idx = [c, vid[ci][j], vid[ci][j2]]
            uvs = [(0.0, 0.0), (ring[j][0], ring[j][1]), (ring[j2][0], ring[j2][1])]
            gps = [(y, 0.0, 0.0), (y, ring[j][0], ring[j][1]), (y, ring[j2][0], ring[j2][1])]
            m = mats[min(ci, len(mats) - 1)] if mats else mat
            mb.face(idx, uvs, gps, 0.5, m, np.array([0.0, sgn, 0.0]))


mb = MB()
# lower pan + seam + upper cowling
cz, a0, b0 = -0.15, 0.2, 0.15
rings = [
    (0.15, squircle(cz + 0.005, a0 - 0.035, b0 - 0.03)),
    (0.2, squircle(cz, a0 - 0.01, b0 - 0.008)),
    (0.3, squircle(cz, a0, b0)),
    (0.355, squircle(cz, a0, b0)),
    (0.36, squircle(cz, a0 - 0.006, b0 - 0.006)),
    (0.368, squircle(cz, a0 - 0.006, b0 - 0.006)),
    (0.373, squircle(cz, a0 + 0.003, b0 + 0.003)),
    (0.45, squircle(cz, a0 + 0.008, b0 + 0.006)),
    (0.56, squircle(cz, a0 + 0.004, b0 + 0.002)),
    (0.63, squircle(cz + 0.01, a0 - 0.02, b0 - 0.02)),
    (0.67, squircle(cz + 0.02, a0 - 0.055, b0 - 0.05)),
    (0.69, squircle(cz + 0.03, a0 - 0.1, b0 - 0.09)),
]
mats = [BI["leg"]] * 4 + [BI["black"], BI["black"]] + [BI["cowl"]] * 6
loft(mb, rings, None, mats=mats, cap_top=True, cap_bot=True)
# leg (mid-section)
legr = [(-0.6, foil(0.02, -0.16, 0.03)), (-0.48, foil(0.0, -0.18, 0.032)), (-0.3, foil(-0.005, -0.18, 0.033)),
        (0.0, foil(-0.01, -0.2, 0.038)), (0.16, foil(-0.02, -0.25, 0.05))]
loft(mb, legr, BI["leg"], cap_top=False, cap_bot=False)
# cavitation plate
plate = [(0.0, 0.03), (0.05, 0.0), (0.105, -0.07), (0.11, -0.2), (0.1, -0.28), (0.075, -0.33), (0.03, -0.35),
         (-0.03, -0.35), (-0.075, -0.33), (-0.1, -0.28), (-0.11, -0.2), (-0.105, -0.07), (-0.05, 0.0)]
bm = slab_bm(plate, 0.012, 0.004)
obp = bm_to_object(bm, "plate", B_MATS, mat_fn=lambda p: BI["leg"],
                   local_to_godot=Matrix(((1, 0, 0, EP[0]), (0, 0, 1, EP[1] - 0.5), (0, 1, 0, EP[2]), (0, 0, 0, 1))))
tag(obp, PART["Outboard"])
# gearcase torpedo
lathe(mb, el((0, -0.62, 0)), (0, 0, 1), [(0.0, -0.29), (0.032, -0.29), (0.04, -0.26), (0.046, -0.18), (0.047, -0.08),
                                        (0.042, 0.0), (0.03, 0.04), (0.012, 0.058), (0.0, 0.062)], 14,
      mat=BI["leg"], ref=np.array([0, 1.0, 0]))
# skeg
skeg = [(-0.03, -0.62), (-0.24, -0.62), (-0.23, -0.7), (-0.2, -0.795), (-0.17, -0.81), (-0.15, -0.8), (-0.06, -0.66)]
bm = slab_bm(skeg, 0.011, 0.003)
obs = bm_to_object(bm, "skeg", B_MATS, mat_fn=lambda p: BI["leg"],
                   local_to_godot=Matrix(((0, 0, 1, EP[0] - 0.0055), (0, 1, 0, EP[1]), (1, 0, 0, EP[2]), (0, 0, 0, 1))))
tag(obs, PART["Outboard"])
# swivel tube on the steering axis + arms to the leg
lathe(mb, el((0, -0.13, 0)), (0, 1, 0), [(0.0, 0.0), (0.03, 0.0), (0.032, 0.01), (0.032, 0.24), (0.03, 0.25),
                                       (0.0, 0.251)], 12, mat=BI["leg"])
for yy in (-0.08, 0.06):
    bm = box_bm(0.09, 0.05, 0.03, 0.004)
    ob = bm_to_object(bm, "arm", B_MATS, mat_fn=lambda p: BI["leg"],
                      local_to_godot=Matrix(((0, 0, 1, EP[0]), (0, 1, 0, EP[1] + yy), (-1, 0, 0, EP[2] - 0.03), (0, 0, 0, 1))))
    tag(ob, PART["Outboard"])
# tiller arm with twist grip
tst = el((0, 0.3, 0.03))
tdir = np.array([0.0, 0.08, 1.0])
tdir /= np.linalg.norm(tdir)
lathe(mb, tst, tdir, [(0.0, -0.04), (0.03, -0.04), (0.03, 0.0), (0.022, 0.04), (0.02, 0.3), (0.0, 0.301)], 10,
      mat=BI["black"])
lathe(mb, tst + tdir * 0.3, tdir, [(0.0, -0.002), (0.022, 0.0), (0.024, 0.02), (0.024, 0.13), (0.026, 0.14),
                                   (0.02, 0.155), (0.0, 0.157)], 12, mat=BI["rubber"])
# starter handle on the cowling front
lathe(mb, el((0, 0.5, 0.06)), (0, 0, 1), [(0.0, -0.01), (0.012, -0.01), (0.012, 0.02), (0.0, 0.021)], 8,
      mat=BI["black"])
lathe(mb, el((-0.04, 0.5, 0.083)), (1, 0, 0), [(0.0, 0.0), (0.011, 0.0), (0.013, 0.04), (0.011, 0.08), (0.0, 0.081)],
      8, mat=BI["rubber"])
tag(mb.to_object("Outboard", B_MATS), PART["Outboard"])

# ---- propeller (built at the boat position of the shaft)
PP = el((0, -0.62, -0.3))
mb = MB()
lathe(mb, PP, (0, 0, 1), [(0.0, 0.012), (0.03, 0.012), (0.036, 0.0), (0.036, -0.03), (0.03, -0.06),
                          (0.018, -0.08), (0.0, -0.088)], 12, mat=BI["bronze"], ref=np.array([0, 1.0, 0]))
PITCH = 0.24
for b in range(3):
    phi0 = 2 * math.pi * b / 3
    nr, nc = 7, 7
    tops, bots = [], []
    for i in range(nr):
        r = 0.03 + (0.118 - 0.03) * (i / (nr - 1))
        q = (r - 0.03) / 0.088
        chord = 0.085 * max(1 - q ** 2.2, 0.0) ** 0.5 + 0.018 * (1 - q) + 0.012
        beta = math.atan(PITCH / (2 * math.pi * r))
        skew = 0.35 * q * q
        rowt, rowb = [], []
        for j in range(nc):
            c = -1 + 2 * j / (nc - 1)
            arc = c * chord * 0.5
            phi = phi0 + skew + arc * math.cos(beta) / r
            z = -0.04 - arc * math.sin(beta)
            th = (0.007 * (1 - 0.75 * q)) * math.sqrt(max(1 - c * c, 0.0)) * 0.5
            et = np.array([-math.sin(phi), math.cos(phi), 0.0])
            nrm = et * math.sin(beta) + np.array([0, 0, 1.0]) * math.cos(beta)
            p = PP + np.array([r * math.cos(phi), r * math.sin(phi), z])
            rowt.append(mb.vert(p + nrm * th) if (abs(c) < 1 and i < nr - 1) else None)
            rowb.append(mb.vert(p - nrm * th) if (abs(c) < 1 and i < nr - 1) else None)
            if rowt[-1] is None:
                v = mb.vert(p)
                rowt[-1] = v
                rowb[-1] = v
        tops.append(rowt)
        bots.append(rowb)
    gofs = np.zeros(3)
    for grid, sg in ((tops, 1), (bots, -1)):
        for i in range(nr - 1):
            for j in range(nc - 1):
                idx = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
                keep = []
                for q_ in idx:
                    if q_ not in keep:
                        keep.append(q_)
                if len(keep) < 3:
                    continue
                pts_ = [mb.v[q_] for q_ in keep]
                fc = sum(pts_, np.zeros(3)) / len(pts_)
                rr = fc - PP
                phi = math.atan2(rr[1], rr[0])
                et = np.array([-math.sin(phi), math.cos(phi), 0.0])
                r_ = math.hypot(rr[0], rr[1])
                beta = math.atan(PITCH / (2 * math.pi * r_))
                nrm = et * math.sin(beta) + np.array([0, 0, 1.0]) * math.cos(beta)
                uvs = [(j * 0.015 + (0.2 if sg < 0 else 0.0), i * 0.015) for (i, j) in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
                uv_keep = []
                seen = []
                for q_, uv_ in zip(idx, uvs):
                    if q_ not in seen:
                        seen.append(q_)
                        uv_keep.append(uv_)
                gps = [tuple(mb.v[q_] - PP) for q_ in keep]
                mb.face(keep, uv_keep, gps, 0.3, BI["bronze"], nrm * sg)
tag(mb.to_object("Prop", B_MATS), PART["Prop"])

fit = join(parts_b, "SetB")
log("set B tris", sum(len(p.vertices) - 2 for p in fit.data.polygons))

# ================================================================ UVs
log("uv pack")
pack_uvs(hull, 0.0025)
pack_uvs(fit, 0.003)
mirror_flagged(hull)
finish_normals(hull, 50)
log("hull tris (full)", sum(len(p.vertices) - 2 for p in hull.data.polygons))


# ================================================================ rendering (preview / beauty)
def setup_render_scene():
    world = bpy.data.worlds.new("w")
    scene.world = world
    nt = world.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
    except Exception:
        sky.sky_type = "PREETHAM"
    try:
        sky.sun_elevation = math.radians(30)
        sky.sun_rotation = math.radians(200)
    except Exception:
        pass
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.3
    nt.links.new(sky.outputs[0], bg.inputs[0])
    wo = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs[0], wo.inputs[0])
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.2
    sun.angle = math.radians(2.0)
    so = bpy.data.objects.new("sun", sun)
    scene.collection.objects.link(so)
    so.rotation_euler = (math.radians(58), 0, math.radians(150))
    # water plane with the hull's waterline cut out (so the render shows a dry interior)
    wl_z = np.linspace(STERN_Z, BOW_Z, 120)
    wl_x = np.array([hull_x_at_y(z, -0.02) or 0.0 for z in wl_z])
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=260, y_segments=260, size=13.0)
    dead = []
    for f in bm.faces:
        c = f.calc_center_median()
        gz = -c.y
        if STERN_Z - 0.03 < gz < BOW_Z + 0.03 and abs(c.x) < np.interp(gz, wl_z, wl_x) + 0.01:
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bmesh.ops.translate(bm, vec=Vector((0, 0, -0.02)), verts=bm.verts)
    wme = bpy.data.meshes.new("water")
    bm.to_mesh(wme)
    bm.free()
    wp = bpy.data.objects.new("water", wme)
    scene.collection.objects.link(wp)
    wm, wnb = new_mat("water")
    pw = wnb.node("ShaderNodeBsdfPrincipled")
    pw.inputs["Base Color"].default_value = (0.006, 0.02, 0.026, 1)
    pw.inputs["Roughness"].default_value = 0.06
    wv = wnb.noise(wnb.scale(wnb.geom().outputs["Position"], (0.8, 0.8, 0.8)), 1.0, 8.0)
    wnb.l.new(bump(wnb, wv, 0.15, 0.08), pw.inputs["Normal"])
    ow = wnb.node("ShaderNodeOutputMaterial")
    wnb.l.new(pw.outputs[0], ow.inputs["Surface"])
    wp.data.materials.append(wm)
    cam = bpy.data.cameras.new("cam")
    co_ = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(co_)
    scene.camera = co_
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    return co_


VIEWS = {
    # name: (camera pos Godot, target Godot, lens)
    "three_quarter": ((4.4, 2.3, 4.7), (0.0, 0.2, 0.1), 45),
    "stern": ((-1.6, 1.9, -5.0), (0.0, 0.5, -1.6), 40),
    "interior": ((1.2, 3.2, -3.1), (0.0, -0.1, 0.2), 32),
    "side": ((-6.0, 0.6, 0.2), (0.0, 0.2, 0.1), 38),
    "bow": ((2.0, 1.4, 4.6), (0.0, 0.45, 2.0), 50),
    "helm": ((0.9, 1.6, -2.0), (0.0, 0.6, -0.3), 40),
}


def render_view(co_, name, path, w, h, samples):
    pos, tgt, lens = VIEWS[name]
    co_.data.lens = lens
    co_.location = bvec(pos)
    d = bvec(tgt) - co_.location
    co_.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    scene.cycles.samples = samples
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    log("rendered", path)


if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    co_ = setup_render_scene()
    only = os.environ.get("SKIFF_VIEWS", "three_quarter,stern,interior,side,bow,helm").split(",")
    for v in only:
        render_view(co_, v, os.path.join(PREVIEW, v + ".png"), 960, 540, int(os.environ.get("SKIFF_SPP", "24")))
    sys.exit(0)


# ================================================================ bake
def make_img(name, size, noncolor):
    img = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
    return img


def set_target(mats, img):
    for m in mats:
        ch = CHANNELS[m.name]
        ch["img"].image = img
        m.node_tree.nodes.active = ch["img"]


def route(mats, what):
    for m in mats:
        ch = CHANNELS[m.name]
        nb = ch["nb"]
        for lk in list(ch["out"].inputs["Surface"].links):
            nb.l.remove(lk)
        if what == "shader":
            nb.l.new(ch["p"].outputs[0], ch["out"].inputs["Surface"])
            continue
        for lk in list(ch["em"].inputs["Color"].links):
            nb.l.remove(lk)
        src = ch[what]
        if isinstance(src, bpy.types.NodeSocket):
            nb.l.new(src, ch["em"].inputs["Color"])
        else:
            ch["em"].inputs["Color"].default_value = (src, src, src, 1.0)
        ch["em"].inputs["Strength"].default_value = 1.0
        nb.l.new(ch["em"].outputs[0], ch["out"].inputs["Surface"])


def bake(ob, mats, kind, size, samples, noncolor):
    img = make_img("%s_%s" % (ob.name, kind), size, noncolor)
    set_target(mats, img)
    select_only([ob])
    scene.cycles.samples = samples
    t = time.time()
    if kind in ("base", "rough", "metal"):
        route(mats, kind)
        bpy.ops.object.bake(type="EMIT", margin=12, use_clear=True, target="IMAGE_TEXTURES")
    elif kind == "normal":
        route(mats, "shader")
        bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=12, use_clear=True,
                            target="IMAGE_TEXTURES")
    elif kind == "ao":
        route(mats, "shader")
        bpy.ops.object.bake(type="AO", margin=12, use_clear=True, target="IMAGE_TEXTURES")
    log("baked", ob.name, kind, size, "%.1fs" % (time.time() - t))
    return img


def px(img):
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def save_png(arr, name, noncolor):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
    img.pixels.foreach_set(arr.astype(np.float32).ravel())
    path = os.path.join(WORK, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


def blur(a, r):
    if r <= 0:
        return a
    out = a.copy()
    for ax in (0, 1):
        acc = np.zeros_like(out)
        for d in range(-r, r + 1):
            acc += np.roll(out, d, axis=ax)
        out = acc / (2 * r + 1)
    return out


def bake_set(ob, mats, size, label):
    s_lo = 2 if QUICK else 8
    base = px(bake(ob, mats, "base", size, s_lo, False))
    rough = px(bake(ob, mats, "rough", size, s_lo, True))
    metal = px(bake(ob, mats, "metal", size, s_lo, True))
    normal = bake(ob, mats, "normal", size, 4 if QUICK else 24, True)
    ao_size = max(size // 2, 64)
    ao_img = bake(ob, mats, "ao", ao_size, 8 if QUICK else 192, True)
    ao_img.scale(size, size)
    ao = px(ao_img)[..., 0]
    ao = np.clip(blur(ao, 1), 0, 1)
    # darken the albedo with a soft share of the AO (Godot only applies AO maps to ambient light)
    lin = np.where(base[..., :3] <= 0.04045, base[..., :3] / 12.92, ((base[..., :3] + 0.055) / 1.055) ** 2.4)
    lin *= (0.45 + 0.55 * ao)[..., None]
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(np.maximum(lin, 0), 1 / 2.4) - 0.055)
    base[..., :3] = srgb
    base[..., 3] = 1.0
    orm = np.ones_like(base)
    orm[..., 0] = 0.25 + 0.75 * ao
    orm[..., 1] = rough[..., 0]
    orm[..., 2] = metal[..., 0]
    ib = save_png(base, label + "_base", False)
    io = save_png(orm, label + "_orm", True)
    normal.filepath_raw = os.path.join(WORK, label + "_normal.png")
    normal.file_format = "PNG"
    normal.save()
    return ib, io, normal


def final_material(name, ib, io, inm):
    m, nb = new_mat(name)
    p = nb.node("ShaderNodeBsdfPrincipled")
    out = nb.node("ShaderNodeOutputMaterial")
    nb.l.new(p.outputs[0], out.inputs["Surface"])
    tb_ = nb.node("ShaderNodeTexImage", image=ib)
    nb.l.new(tb_.outputs["Color"], p.inputs["Base Color"])
    to = nb.node("ShaderNodeTexImage", image=io)
    sep = nb.node("ShaderNodeSeparateColor", {0: to.outputs["Color"]})
    nb.l.new(sep.outputs[1], p.inputs["Roughness"])
    nb.l.new(sep.outputs[2], p.inputs["Metallic"])
    tn = nb.node("ShaderNodeTexImage", image=inm)
    nm = nb.node("ShaderNodeNormalMap", {"Color": tn.outputs["Color"]})
    nb.l.new(nm.outputs[0], p.inputs["Normal"])
    # glTF occlusion
    grp = bpy.data.node_groups.get("glTF Material Output")
    if grp is None:
        grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        grp.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    g = nb.node("ShaderNodeGroup")
    g.node_tree = grp
    nb.l.new(sep.outputs[0], g.inputs["Occlusion"])
    p.inputs["Specular IOR Level"].default_value = 0.5
    return m


log("bake set A")
ia = bake_set(hull, A_MATS, TEX_A, "skiff_wood")
log("bake set B")
ib_ = bake_set(fit, B_MATS, TEX_B, "skiff_fittings")
MAT_A = final_material("SkiffWood", *ia)
MAT_B = final_material("SkiffFittings", *ib_)


def assign_single(ob, mat):
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    ob.data.polygons.foreach_set("material_index", [0] * len(ob.data.polygons))


# ================================================================ split set B into nodes
log("split fittings")


def extract(src, part, name):
    me = src.data.copy()
    bm = bmesh.new()
    bm.from_mesh(me)
    lay = bm.faces.layers.int.get("part")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != part], context="FACES")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob


wheel_ob = extract(fit, PART["WheelSpin"], "WheelSpin")
out_ob = extract(fit, PART["Outboard"], "Outboard")
prop_ob = extract(fit, PART["Prop"], "Prop")
stat_ob = extract(fit, PART["Fittings"], "Fittings")
bpy.data.objects.remove(fit)

M_wheel = godot_xform(HUB, [Wn[:3, 0], Wn[:3, 1], Wn[:3, 2]])
M_eng = godot_xform(EP)
M_prop = godot_xform(PP)
for ob, M in ((wheel_ob, M_wheel), (out_ob, M_eng), (prop_ob, M_prop)):
    ob.data.transform(M.inverted())
    ob.matrix_world = M
prop_ob.parent = out_ob
prop_ob.matrix_parent_inverse = out_ob.matrix_world.inverted()

for ob in (wheel_ob, out_ob, prop_ob, stat_ob):
    finish_normals(ob, 50)
    assign_single(ob, MAT_B)
assign_single(hull, MAT_A)
for ob in (hull, wheel_ob, out_ob, prop_ob, stat_ob):
    for nm in ("gpos", "pid", "mirror", "part"):
        a = ob.data.attributes.get(nm)
        if a is not None:
            ob.data.attributes.remove(a)

total = 0
for ob in (hull, wheel_ob, out_ob, prop_ob, stat_ob):
    ob.data.calc_loop_triangles()
    n = len(ob.data.loop_triangles)
    total += n
    log("tris", ob.name, n)
log("TOTAL TRIS", total)

# ================================================================ export
log("export", OUT)
select_only([hull, stat_ob, wheel_ob, out_ob, prop_ob], hull)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True,
                          export_tangents=True, export_image_format="WEBP" if not QUICK else "AUTO",
                          export_image_quality=90, export_yup=True, export_animations=False,
                          export_extras=False, export_attributes=False, export_vertex_color="NONE")
log("glb size %.1f MB" % (os.path.getsize(OUT) / 1e6))

# ================================================================ beauty render
if BEAUTY:
    log("beauty")
    co_ = setup_render_scene()
    render_view(co_, "three_quarter", BEAUTY, 1600, 900, 128)
    extra = os.environ.get("SKIFF_BEAUTY_EXTRA", "")
    if extra:
        for v in ("stern", "interior", "bow", "helm"):
            render_view(co_, v, os.path.join(extra, "beauty_" + v + ".png"), 1280, 720, 64)
log("done")
