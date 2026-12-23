"""Procedural fleet for BRUME: Le Goeland, Le Dogue, La Vigie.

Same pipeline as tools/build_skiff.py: every mesh and every texture is generated from nothing in
Blender (bpy as a Python module), the procedural materials are baked with Cycles into two PBR
texture sets (base / normal / ORM, 2048, webp) and the boat is exported to models/fleet/<id>.glb.

    .../python tools/build_fleet.py goeland            # full build (bake 2048)
    FLEET_QUICK=1 .../python tools/build_fleet.py dogue  # tiny bake, fast check
    FLEET_PREVIEW=/dir .../python tools/build_fleet.py vigie   # Cycles previews of the procedural
                                                                # materials, no bake / export
    FLEET_CLAY=1 with FLEET_PREVIEW: plain clay material (geometry check)
    FLEET_BEAUTY=/dir: Cycles renders of the baked result after export

Hull envelope: each outer skin is exactly the skiff envelope of scripts/boat.gd scaled by
(sx, sy, sz) in boat space (half_width_s(z) = sx * half_width(z / sz), keel_y_s(z) =
sy * keel_y(z / sz), sheer_y_s(z) = sy * sheer_y(z / sz), same section curve), so buoyancy, the
water cut-out mask and the hull foam still match. Plating, strakes and fenders protrude <= 4 cm.

Coordinates: geometry is authored in Godot boat space (+Y up, +Z bow, -X starboard) and converted
to Blender with (x, y, z) -> (x, -z, y); the glTF exporter converts back.

Nodes exported (all transforms are pure translations except WheelSpin):
  Hull         static (set A material <Boat>Hull)
  Fittings     static (set B material <Boat>Fittings)
  Glass        static, untextured transparent glazing
  HelmStand    empty at the helmsman's feet, facing +Z
  WheelSpin    wheel, origin = hub (HelmStand + (0, 1.18, 0.46)), rotated -0.5 rad about X,
               spin axis local Z, grips at radius 0.22
  Prop         origin on the shaft, spins about local Z
  Rudder       origin on the stock axis, turns about local Y
  Gun          (dogue, vigie) yaw axis, local Y; child GunBarrel (trunnion, pitch about local X);
               child Muzzle (empty at the barrel tip)
  LanternLight, Exhaust, Searchlight (empties)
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

BOATS = {
    "goeland": dict(scale=(1.1, 1.1, 1.35), label="Goeland"),
    "dogue": dict(scale=(1.35, 1.3, 1.6), label="Dogue"),
    "vigie": dict(scale=(1.6, 1.45, 2.0), label="Vigie"),
}
BOAT = os.environ.get("FLEET_BOAT", "")
for a in sys.argv[1:]:
    if a in BOATS:
        BOAT = a
if BOAT not in BOATS:
    raise SystemExit("usage: build_fleet.py goeland|dogue|vigie")
CFG = BOATS[BOAT]
SX, SY, SZ = CFG["scale"]
LABEL = CFG["label"]

OUT_DIR = os.environ.get("FLEET_OUT", os.path.join(ROOT, "models", "fleet"))
OUT = os.path.join(OUT_DIR, BOAT + ".glb")
QUICK = os.environ.get("FLEET_QUICK", "") != ""
PREVIEW = os.environ.get("FLEET_PREVIEW", "")
CLAY = os.environ.get("FLEET_CLAY", "") != ""
BEAUTY = os.environ.get("FLEET_BEAUTY", "")
TEX_A = 256 if QUICK else int(os.environ.get("FLEET_TEX_A", "2048"))
TEX_B = 256 if QUICK else int(os.environ.get("FLEET_TEX_B", "2048"))
WORK = os.environ.get("FLEET_WORK", os.path.join("/tmp", "fleet_build", BOAT))
os.makedirs(WORK, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)

rng = random.Random(11)
T0 = time.time()


def log(*a):
    print("[%s %6.1fs]" % (BOAT, time.time() - T0), *a, flush=True)


# ---------------------------------------------------------------- hull envelope (boat.gd, scaled)
def smoothstep(a, b, x):
    s = min(max((x - a) / (b - a), 0.0), 1.0)
    return s * s * (3.0 - 2.0 * s)


def _hw0(z):
    if z > 0.2:
        t = min(max((z - 0.2) / 2.5, 0.0), 1.0)
        return 0.95 * max(1.0 - t * t, 0.0) ** 0.6
    t2 = min(max((0.2 - z) / 2.7, 0.0), 1.0)
    return 0.95 - 0.2 * t2 * t2


def _keel0(z):
    return -0.55 + 0.62 * smoothstep(1.3, 2.65, z) + 0.1 * smoothstep(-1.5, -2.45, z)


def _sheer0(z):
    b = smoothstep(0.4, 2.65, z)
    return 0.5 + 0.2 * b * b + 0.04 * smoothstep(-1.6, -2.45, z)


def half_width(z):
    return SX * _hw0(z / SZ)


def keel_y(z):
    return SY * _keel0(z / SZ)


def sheer_y(z):
    return SY * _sheer0(z / SZ)


STERN_Z = -2.45 * SZ
BOW_Z = 2.65 * SZ


def env(z, t):
    w = half_width(z)
    k = keel_y(z)
    s = sheer_y(z)
    a = t * math.pi * 0.5
    return np.array([w * math.sin(a), k + (s - k) * (1.0 - math.cos(a)) ** 1.15, z])


def env_normal(z, t):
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


def outward_h(z):
    n = env_normal(z, 1.0)
    h = np.array([n[0], 0.0, n[2]])
    return h / max(np.linalg.norm(h), 1e-6)


# ---------------------------------------------------------------- mesh building
def g2b(p):
    return (float(p[0]), float(-p[2]), float(p[1]))


def bvec(p):
    return Vector(g2b(p))


C_G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def godot_xform(origin, basis_cols=None):
    m = Matrix.Identity(4)
    if basis_cols is not None:
        for c in range(3):
            for r in range(3):
                m[r][c] = basis_cols[c][r]
    for r in range(3):
        m[r][3] = origin[r]
    return C_G2B @ m @ C_G2B.inverted()


def nrm(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


class MB:
    """Collects faces in Godot space with per-corner UV / grain coordinates."""

    def __init__(self, uvw=1.0):
        self.v = []
        self.f = []
        self.uv = []
        self.gp = []
        self.pid = []
        self.mat = []
        self.mir = []
        self.w = []
        self.uvw = uvw

    def vert(self, p):
        self.v.append(np.asarray(p, dtype=float))
        return len(self.v) - 1

    def face(self, idx, uvs, gps, pid=0.5, mat=0, expect=None, mirror=0, w=None):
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
        self.w.append(self.uvw if w is None else w)

    def to_object(self, name, mats, smart_uv=False):
        me = bpy.data.meshes.new(name)
        me.from_pydata([g2b(p) for p in self.v], [], self.f)
        me.update()
        assert len(me.polygons) == len(self.f), name
        me.uv_layers.new(name="UVMap")
        me.attributes.new("gpos", "FLOAT_VECTOR", "CORNER")
        uvd = []
        gpd = []
        for fi, poly in enumerate(me.polygons):
            for k in range(poly.loop_total):
                uvd.extend(self.uv[fi][k])
                gpd.extend(self.gp[fi][k])
        me.uv_layers["UVMap"].data.foreach_set("uv", uvd)
        me.attributes["gpos"].data.foreach_set("vector", gpd)
        me.attributes.new("pid", "FLOAT", "FACE").data.foreach_set("value", self.pid)
        me.attributes.new("mirror", "INT", "FACE").data.foreach_set("value", self.mir)
        me.attributes.new("uvw", "FLOAT", "FACE").data.foreach_set("value", self.w)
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
          mat=0, mirror=0, scale_fn=None, mat_fn=None, gofs=None, start_u=0.0, w=None):
    """Sweep a 2D profile [(a, d)] along path; frames[i] = (A, D) unit axes (Godot space)."""
    pid = rng.random() if pid is None else pid
    gofs = rand_off() if gofs is None else gofs
    path = [np.asarray(p, float) for p in path]
    npth = len(path)
    npr = len(profile)
    us = [start_u]
    for i in range(1, npth):
        us.append(us[-1] + float(np.linalg.norm(path[i] - path[i - 1])))
    if closed_path:
        us_close = us[-1] + float(np.linalg.norm(path[0] - path[-1]))
    vs = [0.0]
    prof_c = list(profile) + ([profile[0]] if closed_prof else [])
    for k in range(1, len(prof_c)):
        vs.append(vs[-1] + math.dist(prof_c[k], prof_c[k - 1]))
    ring = []
    centers = []
    ca = sum(p[0] for p in profile) / npr
    cd = sum(p[1] for p in profile) / npr
    for i in range(npth):
        A, D = frames[i]
        sc = scale_fn(i) if scale_fn else (1.0, 1.0)
        r = []
        for (a, d) in profile:
            r.append(mb.vert(path[i] + A * a * sc[0] + D * d * sc[1]))
        ring.append(r)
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
            mb.face(idx, uvs, gps, pid, m, expect, mirror, w)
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
            uvs = [(ca, cd), (pa[0], pa[1]), (pb[0], pb[1])]
            uvs = [(x + 10.0 * ci, y) for (x, y) in uvs]
            gps = [tuple(np.array([0.0, ca, cd]) + gofs), tuple(np.array([0.0, pa[0], pa[1]]) + gofs),
                   tuple(np.array([0.0, pb[0], pb[1]]) + gofs)]
            m = mat_fn(i, k) if mat_fn else mat
            mb.face(idx, uvs, gps, pid, m, expect, mirror, w)


def lathe(mb, origin, axis, profile, segs, pid=None, mat=0, mirror=0, mats=None, gofs=None, ref=None,
          phase=0.0, w=None, arc=None):
    """Revolve [(r, h)] around axis through origin. mats[k] = material of profile segment k."""
    pid = rng.random() if pid is None else pid
    gofs = rand_off() * np.array([1, 0.2, 0.2]) if gofs is None else gofs
    axis = nrm(axis)
    if ref is None:
        ref = np.array([1.0, 0, 0]) if abs(axis[0]) < 0.9 else np.array([0, 1.0, 0])
    ref = np.asarray(ref, float)
    e1 = nrm(ref - axis * np.dot(ref, axis))
    e2 = np.cross(axis, e1)
    origin = np.asarray(origin, float)
    rmax = max(p[0] for p in profile) + 1e-4
    vs = [0.0]
    for k in range(1, len(profile)):
        vs.append(vs[-1] + math.dist(profile[k], profile[k - 1]))
    full = arc is None
    span = 2 * math.pi if full else arc
    nring = segs if full else segs + 1
    rings = []
    for (r, h) in profile:
        if r < 1e-6:
            rings.append([mb.vert(origin + axis * h)] * nring)
        else:
            rr = []
            for j in range(nring):
                a = phase + span * j / segs
                rr.append(mb.vert(origin + axis * h + (e1 * math.cos(a) + e2 * math.sin(a)) * r))
            rings.append(rr)
    circ = span * rmax
    for k in range(len(profile) - 1):
        for j in range(segs):
            j2 = (j + 1) % nring
            idx = [rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]]
            u0 = circ * j / segs
            u1 = circ * (j + 1) / segs
            uvs = [(u0, vs[k]), (u1, vs[k]), (u1, vs[k + 1]), (u0, vs[k + 1])]
            a0 = phase + span * j / segs
            a1 = phase + span * (j + 1) / segs
            (r0, h0), (r1, h1) = profile[k], profile[k + 1]
            gps = [(h0, r0 * math.cos(a0), r0 * math.sin(a0)), (h0, r0 * math.cos(a1), r0 * math.sin(a1)),
                   (h1, r1 * math.cos(a1), r1 * math.sin(a1)), (h1, r1 * math.cos(a0), r1 * math.sin(a0))]
            gps = [tuple(np.array(g) + gofs) for g in gps]
            keep = []
            for q in range(4):
                if idx[q] not in [idx[w_] for w_ in keep]:
                    keep.append(q)
            if len(keep) < 3:
                continue
            fc = sum((mb.v[idx[q]] for q in keep), np.zeros(3)) / len(keep)
            rad = fc - origin - axis * np.dot(fc - origin, axis)
            rad = rad / max(np.linalg.norm(rad), 1e-9)
            outward = rad * (h1 - h0) - axis * (r1 - r0)
            m = mats[k] if mats else mat
            mb.face([idx[q] for q in keep], [uvs[q] for q in keep], [gps[q] for q in keep], pid, m, outward,
                    mirror, w)


def ptf_frames(path, up=(0.0, 1.0, 0.0)):
    """Parallel-transport frames (A, D) along a polyline, D starting near 'up'."""
    path = [np.asarray(p, float) for p in path]
    n = len(path)
    tang = []
    for i in range(n):
        t = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
        tang.append(nrm(t))
    up = np.asarray(up, float)
    d = up - tang[0] * np.dot(up, tang[0])
    if np.linalg.norm(d) < 1e-4:
        d = np.array([1.0, 0, 0]) - tang[0] * tang[0][0]
    d = nrm(d)
    frames = []
    for i in range(n):
        if i > 0:
            d = d - tang[i] * np.dot(d, tang[i])
            d = nrm(d)
        a = np.cross(d, tang[i])
        frames.append((nrm(a), d))
    return frames


def circle(r, k, rx=None):
    rx = r if rx is None else rx
    return [(rx * math.cos(2 * math.pi * i / k), r * math.sin(2 * math.pi * i / k)) for i in range(k)]


def tube(mb, path, r, k=8, mat=0, caps=(True, True), up=(0, 1, 0), mirror=0, w=None, closed=False, pid=None):
    path = [np.asarray(p, float) for p in path]
    fr = ptf_frames(path, up)
    sweep(mb, path, fr, circle(r, k), closed_path=closed, caps=caps, mat=mat, mirror=mirror, w=w, pid=pid)


def chaikin(pts, it=2):
    pts = [np.asarray(p, float) for p in pts]
    for _ in range(it):
        nw = [pts[0]]
        for a_, b_ in zip(pts[:-1], pts[1:]):
            nw += [a_ * 0.75 + b_ * 0.25, a_ * 0.25 + b_ * 0.75]
        nw.append(pts[-1])
        pts = nw
    return pts


def rrect(hw, hh, r, k=3):
    """Rounded rectangle profile (half width hw along a, half height hh along d)."""
    out = []
    for (cx, cy, a0) in ((hw - r, hh - r, 0.0), (-hw + r, hh - r, 0.5 * math.pi), (-hw + r, -hh + r, math.pi),
                         (hw - r, -hh + r, 1.5 * math.pi)):
        for j in range(k + 1):
            a = a0 + 0.5 * math.pi * j / k
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def cube_uv(bm):
    # name must match MB's "UVMap" or the layer is dropped when objects are joined
    uvl = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for lp in f.loops:
            co = lp.vert.co
            if ax == 0:
                lp[uvl].uv = (co.y, co.z)
            elif ax == 1:
                lp[uvl].uv = (co.x, co.z)
            else:
                lp[uvl].uv = (co.x, co.y)


def bm_to_object(bm, name, mats, mat_fn=None, gofs=None, local_to_godot=None, pid=None, mirror=0,
                 smart_uv=False, drop_fn=None, uvw=1.0, mat=None):
    """bmesh authored in a local (length=x, width=y, thickness=z) frame -> object in Blender space."""
    gofs = rand_off() if gofs is None else gofs
    pid = rng.random() if pid is None else pid
    bm.normal_update()
    if not smart_uv:
        cube_uv(bm)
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
        bm.normal_update()
        dead = [f for f in bm.faces if drop_fn(f)]
        bmesh.ops.delete(bm, geom=dead, context="FACES")
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], quad_method="BEAUTY",
                          ngon_method="BEAUTY")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    if mat is not None:
        me.polygons.foreach_set("material_index", [mat] * len(me.polygons))
    elif mat_fn is not None:
        idx = [mat_fn(p) for p in me.polygons]
        me.polygons.foreach_set("material_index", idx)
    me.attributes.new("pid", "FLOAT", "FACE").data.foreach_set("value", [pid] * len(me.polygons))
    me.attributes.new("mirror", "INT", "FACE").data.foreach_set("value", [mirror] * len(me.polygons))
    me.attributes.new("uvw", "FLOAT", "FACE").data.foreach_set("value", [uvw] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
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
    x = nrm(xdir)
    y = np.asarray(ydir, float)
    y = nrm(y - x * np.dot(x, y))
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


def weight_islands(ob):
    """Scale each UV island by its 'uvw' weight (after average_islands_scale)."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uvl = bm.loops.layers.uv.active
    wl = bm.faces.layers.float.get("uvw")
    if wl is None:
        bm.free()
        return
    bm.faces.ensure_lookup_table()
    parent = list(range(len(bm.faces)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for e in bm.edges:
        lf = e.link_loops
        if len(lf) != 2:
            continue
        l1, l2 = lf
        # same island if the UVs of both edge ends match
        a1, b1 = l1[uvl].uv, l1.link_loop_next[uvl].uv
        a2, b2 = l2.link_loop_next[uvl].uv, l2[uvl].uv
        if (a1 - a2).length < 1e-5 and (b1 - b2).length < 1e-5:
            ra, rb = find(l1.face.index), find(l2.face.index)
            if ra != rb:
                parent[ra] = rb
    groups = {}
    for f in bm.faces:
        groups.setdefault(find(f.index), []).append(f)
    for fs in groups.values():
        w = sum(max(f[wl], 0.0) for f in fs) / len(fs)
        if w <= 0.0:
            w = 1.0
        if abs(w - 1.0) < 1e-3:
            continue
        uvs = [lp[uvl].uv.copy() for f in fs for lp in f.loops]
        c = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
        for f in fs:
            for lp in f.loops:
                lp[uvl].uv = c + (lp[uvl].uv - c) * w
    bm.to_mesh(ob.data)
    bm.free()


def pack_uvs(ob, margin):
    select_only([ob])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    weight_islands(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="AXIS_ALIGNED", scale=True, margin_method="FRACTION",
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
    bpy.ops.object.modifier_apply(modifier=md.name)


def text_mesh(body, size, name="txt", extrude=0.0, font_path=None, spacing=1.0, bold=False):
    """Text as a mesh in local XY (x right, y up), centred, z = extrude. Returns (verts, faces)."""
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = extrude
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.space_character = spacing
    cu.resolution_u = 3
    if font_path:
        try:
            cu.font = bpy.data.fonts.load(font_path)
        except Exception:
            pass
    if bold:
        cu.offset = size * 0.018
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    verts = [tuple(v.co) for v in bm.verts]
    bm.verts.index_update()
    faces = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    return verts, faces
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



# ---------------------------------------------------------------- fleet materials
def sheer_node(nb, gz):
    b = nb.ss(0.4 * SZ, 2.65 * SZ, gz)
    s = nb.math("ADD", nb.math("MULTIPLY", nb.math("MULTIPLY", b, b), 0.2), 0.5)
    s = nb.math("ADD", s, nb.math("MULTIPLY", nb.ss(-1.6 * SZ, -2.45 * SZ, gz), 0.04))
    return nb.math("MULTIPLY", s, SY)


def band(nb, x, lo, hi, soft=0.002):
    return nb.math("MULTIPLY", nb.ss(lo - soft, lo, x), nb.math("SUBTRACT", 1.0, nb.ss(hi, hi + soft, x)))


def line_dist(nb, x, spacing, offset=0.0):
    """distance of x to the nearest multiple of spacing (+offset)"""
    q = nb.math("DIVIDE", nb.math("SUBTRACT", x, offset), spacing)
    return nb.math("MULTIPLY", nb.math("ABSOLUTE", nb.math("SUBTRACT", q, nb.math("ROUND", q))), spacing)


def rust_color(nb, n):
    return nb.ramp(n, [(0.0, (0.035, 0.014, 0.006)), (0.45, (0.16, 0.05, 0.014)), (0.75, (0.3, 0.1, 0.025)),
                       (1.0, (0.42, 0.17, 0.05))])


WL = -0.04  # waterline (boat.gd floats the bigger hulls a little higher)


def mat_steel(name, base, hull=False, rust=0.6, butt=None, scuppers=(), gloss=0.42, chip_amt=1.0,
              boot=(0.012, 0.012, 0.013), bottom=(0.16, 0.03, 0.02), frames=0.0, salt=0.5, streak_top=None):
    """Painted steel: fade, weld butts, frame dents, rust streaks, chips to primer / bare metal,
    salt, grime; hull=True adds boot-top, antifouling and fouling below the waterline."""
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    edge, bevn = edge_mask(nb, 0.006, 7.0)
    ao = ao_mask(nb, 0.12)
    fade = nb.noise(nb.scale(pos, (0.9, 0.9, 1.6)), 1.0, 4.0)
    blotch = nb.noise(nb.scale(pos, (5, 5, 5)), 1.0, 5.0, 0.6)
    lighter = _mul_col(nb, nb.mixc(0.0, base, base), (1.35, 1.33, 1.3))
    darker = _mul_col(nb, nb.mixc(0.0, base, base), (0.7, 0.7, 0.68))
    col = nb.mixc(nb.ss(0.3, 0.75, fade), darker, lighter)
    col = nb.mixc(nb.math("MULTIPLY", nb.ss(0.55, 0.8, blotch), 0.35), col, darker)
    rough = nb.math("ADD", gloss, nb.math("MULTIPLY", fade, 0.18))
    h = nb.math("MULTIPLY", nb.noise(nb.scale(pos, (260, 260, 260)), 1.0, 2.0), 0.08)  # orange peel
    if frames > 0:
        # "hungry horse": plating dished between the transverse frames
        fr = nb.math("COSINE", nb.math("MULTIPLY", gz, 2 * math.pi / frames))
        h = nb.math("ADD", h, nb.math("MULTIPLY", fr, 1.6))
    if butt is not None:
        bandi = nb.math("FLOOR", nb.math("DIVIDE", nb.math("ADD", gy, 2.0), 0.42))
        offs = nb.math("MULTIPLY", nb.math("FRACT", nb.math("MULTIPLY", bandi, 0.618)), butt)
        d = line_dist(nb, gz, butt, offs)
        bead = nb.math("SUBTRACT", 1.0, nb.ss(0.003, 0.0075, d))
        ripple = nb.noise(nb.scale(pos, (6, 6, 260)), 1.0, 1.0)
        heat = nb.math("SUBTRACT", 1.0, nb.ss(0.006, 0.035, d))
        col = nb.mixc(nb.math("MULTIPLY", heat, 0.25), col, darker)
        col = nb.mixc(nb.math("MULTIPLY", bead, 0.3), col, lighter)
        h = nb.math("ADD", h, nb.math("MULTIPLY", bead, nb.math("ADD", 2.0, nb.math("MULTIPLY", ripple, 0.8))))
        weld_rust = nb.math("MULTIPLY", heat, nb.ss(0.55, 0.75, nb.noise(nb.scale(pos, (20, 20, 4)), 1.0, 4.0)))
    else:
        weld_rust = None
    # grime in crevices
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.7), col, (0.02, 0.02, 0.017))
    # rust streaks running down from the sheer, scuppers, welds
    sh = sheer_node(nb, gz) if streak_top is None else streak_top
    dsh = nb.math("SUBTRACT", sh, gy)
    sn1 = nb.noise(nb.scale(pos, (55, 55, 0.9)), 1.0, 5.0, 0.6)
    sn2 = nb.noise(nb.scale(pos, (160, 160, 1.2)), 1.0, 3.0)
    run = nb.math("SUBTRACT", 1.0, nb.ss(0.02, nb.math("MULTIPLY_ADD", sn2, 0.9, 0.2), dsh))
    streak = nb.math("MULTIPLY", nb.ss(0.55, 0.72, sn1), run)
    streak = nb.math("MULTIPLY", streak, nb.ss(0.2, 0.6, sn2))
    for (z0, y0, wdt) in scuppers:
        jitter = nb.math("MULTIPLY", nb.math("SUBTRACT", sn2, 0.5), 0.05)
        dz = nb.math("ADD", nb.math("ABSOLUTE", nb.math("SUBTRACT", gz, z0)), jitter)
        below = nb.math("SUBTRACT", y0, gy)
        sm = nb.math("MULTIPLY", nb.ss(wdt, wdt * 0.25, dz),
                     nb.math("MULTIPLY", nb.ss(-0.01, 0.02, below), nb.math("SUBTRACT", 1.0, nb.ss(0.1, 1.1, below))))
        sm = nb.math("MULTIPLY", sm, nb.ss(0.25, 0.6, sn1))
        streak = nb.math("MAXIMUM", streak, sm)
    if weld_rust is not None:
        streak = nb.math("MAXIMUM", streak, nb.math("MULTIPLY", weld_rust, 0.7))
    streak = nb.math("MULTIPLY", streak, rust)
    rc = rust_color(nb, nb.noise(nb.scale(pos, (30, 30, 8)), 1.0, 4.0))
    col = nb.mixc(nb.math("MULTIPLY", streak, 0.92), col, rc)
    rough = nb.mixf(streak, rough, 0.8)
    # salt crust
    saltn = nb.noise(nb.scale(pos, (9, 9, 2.0)), 1.0, 5.0, 0.6)
    sal = nb.math("MULTIPLY", nb.ss(0.6, 0.82, saltn), salt)
    if hull:
        sal = nb.math("MULTIPLY", sal, nb.math("SUBTRACT", 1.0, nb.ss(0.1, 0.6, nb.math("SUBTRACT", gy, WL))))
    col = nb.mixc(nb.math("MULTIPLY", sal, 0.3), col, (0.42, 0.43, 0.42))
    # chips: primer red oxide, deep ones bare rusty steel
    chip_n = nb.noise(nb.scale(pos, (32, 32, 32)), 1.0, 6.0, 0.68)
    chip = nb.ss(0.86, 0.95, nb.math("ADD", nb.math("MULTIPLY", edge, 0.85), nb.math("MULTIPLY", chip_n, 0.55)))
    chip = nb.math("MULTIPLY", chip, chip_amt)
    deep = nb.ss(0.62, 0.72, chip_n)
    bare = nb.mixc(deep, (0.2, 0.055, 0.03), rc)
    col = nb.mixc(chip, col, bare)
    rough = nb.mixf(chip, rough, 0.75)
    h = nb.math("SUBTRACT", h, nb.math("MULTIPLY", chip, 0.6))
    h = nb.math("ADD", h, nb.math("MULTIPLY", nb.math("MULTIPLY", streak, sn2), 0.25))
    if hull:
        y = nb.math("SUBTRACT", gy, WL)
        bt = band(nb, y, -0.03, 0.11, 0.003)
        col = nb.mixc(bt, col, nb.mixc(nb.math("MULTIPLY", fade, 0.5), boot, (0.035, 0.035, 0.034)))
        af = nb.math("SUBTRACT", 1.0, nb.ss(-0.033, -0.027, y))
        afc = nb.mixc(nb.ss(0.3, 0.8, blotch), bottom, _mul_col(nb, nb.mixc(0.0, bottom, bottom), (0.6, 0.6, 0.6)))
        slime = nb.math("MULTIPLY", band(nb, y, -0.35, -0.03, 0.12), nb.ss(0.35, 0.7, nb.noise(nb.scale(pos, (6, 6, 14)), 1.0, 4.0)))
        afc = nb.mixc(nb.math("MULTIPLY", slime, 0.75), afc, (0.05, 0.06, 0.025))
        col = nb.mixc(af, col, afc)
        rough = nb.mixf(af, nb.mixf(bt, rough, 0.38), 0.82)
        # tide line scum
        tl = nb.math("MULTIPLY", band(nb, y, 0.1, 0.22, 0.05), nb.ss(0.5, 0.75, saltn))
        col = nb.mixc(nb.math("MULTIPLY", tl, 0.18), col, (0.3, 0.3, 0.27))
    nrmo = bump(nb, h, 0.35, 0.0015, bevn)
    return finish_mat(m, nb, col, rough, nb.math("MULTIPLY", chip, nb.math("SUBTRACT", 1.0, deep)), nrmo)


def mat_deck_steel(name, base, walk=(0.0,), plate=(1.4, 0.9), gloss=0.7):
    """Non-skid deck paint over welded plates, worn walkways, rust in corners."""
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    edge, bevn = edge_mask(nb, 0.005, 6.0)
    ao = ao_mask(nb, 0.15)
    fade = nb.noise(nb.scale(pos, (1.3, 1.3, 1.3)), 1.0, 4.0)
    col = nb.mixc(nb.ss(0.3, 0.75, fade), _mul_col(nb, nb.mixc(0.0, base, base), (0.78, 0.78, 0.78)),
                  _mul_col(nb, nb.mixc(0.0, base, base), (1.25, 1.25, 1.22)))
    grit = nb.noise(nb.scale(pos, (420, 420, 420)), 1.0, 1.0)
    h = nb.math("MULTIPLY", grit, 1.0)
    # walkways: worn smooth and lighter
    ax = nb.math("ABSOLUTE", gx)
    wk = None
    for wx in walk:
        wb = nb.ss(0.32, 0.0, nb.math("ABSOLUTE", nb.math("SUBTRACT", ax, wx)))
        wk = wb if wk is None else nb.math("MAXIMUM", wk, wb)
    wn = nb.noise(nb.scale(pos, (6, 6, 6)), 1.0, 5.0, 0.6)
    wk = nb.math("MULTIPLY", wk, nb.ss(0.3, 0.7, wn))
    col = nb.mixc(nb.math("MULTIPLY", wk, 0.45), col, (0.2, 0.2, 0.19))
    h = nb.math("MULTIPLY", h, nb.math("SUBTRACT", 1.0, nb.math("MULTIPLY", wk, 0.7)))
    rough = nb.mixf(wk, gloss, 0.5)
    # welded plate seams
    d = nb.math("MINIMUM", line_dist(nb, gz, plate[0], 0.31), line_dist(nb, ax, plate[1], 0.0))
    bead = nb.math("SUBTRACT", 1.0, nb.ss(0.003, 0.007, d))
    h = nb.math("ADD", h, nb.math("MULTIPLY", bead, 2.5))
    col = nb.mixc(nb.math("MULTIPLY", bead, 0.3), col, _mul_col(nb, nb.mixc(0.0, base, base), (0.7, 0.7, 0.7)))
    # rust + grime in corners and along welds
    rn = nb.noise(nb.scale(pos, (14, 14, 14)), 1.0, 5.0, 0.6)
    crev = nb.math("SUBTRACT", 1.0, ao)
    rmask = nb.ss(0.45, 0.85, nb.math("ADD", nb.math("MULTIPLY", crev, 1.2), nb.math("MULTIPLY", rn, 0.5)))
    rmask = nb.math("MAXIMUM", rmask, nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, nb.ss(0.004, 0.03, d)),
                                                    nb.ss(0.62, 0.8, rn)))
    rc = rust_color(nb, nb.noise(nb.scale(pos, (25, 25, 25)), 1.0, 4.0))
    col = nb.mixc(nb.math("MULTIPLY", crev, 0.75), col, (0.02, 0.02, 0.018))
    col = nb.mixc(nb.math("MULTIPLY", rmask, 0.8), col, rc)
    rough = nb.mixf(rmask, rough, 0.9)
    # standing water stains / oil
    oil = nb.ss(0.68, 0.8, nb.noise(nb.scale(pos, (2.5, 2.5, 2.5)), 1.0, 3.0))
    col = nb.mixc(nb.math("MULTIPLY", oil, 0.4), col, (0.03, 0.03, 0.03))
    rough = nb.mixf(nb.math("MULTIPLY", oil, 0.7), rough, 0.25)
    chip = nb.ss(0.85, 0.95, nb.math("ADD", nb.math("MULTIPLY", edge, 0.9), nb.math("MULTIPLY", rn, 0.4)))
    col = nb.mixc(chip, col, (0.25, 0.25, 0.25))
    nrmo = bump(nb, h, 0.32, 0.0012, bevn)
    return finish_mat(m, nb, col, rough, nb.math("MULTIPLY", chip, 0.8), nrmo)


def mat_varnish(name, light=(0.22, 0.062, 0.026), dark=(0.065, 0.016, 0.006), seams=None, gloss=0.12,
                wear=0.6, ring_scale=38.0):
    """Varnished mahogany."""
    m, nb = new_mat(name)
    gp = gpos(nb)
    pos = nb.geom().outputs["Position"]
    rings, fib, broad, pores = wood(nb, gp, ring_scale, 190.0)
    col = wood_color(nb, rings, fib, broad, light, dark, pidf(nb))
    edge, bevn = edge_mask(nb, 0.005, 6.0)
    ao = ao_mask(nb, 0.08)
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.75), col, (0.03, 0.012, 0.006))
    wn = nb.noise(nb.scale(pos, (2.5, 2.5, 2.5)), 1.0, 4.0)
    worn = nb.ss(0.55, 0.92, nb.math("ADD", nb.math("MULTIPLY", edge, 0.8),
                                      nb.math("MULTIPLY", nb.noise(nb.scale(pos, (30, 30, 30)), 1.0, 5.0), 0.45)))
    worn = nb.math("MULTIPLY", worn, wear)
    grey = _mul_col(nb, col, (1.45, 1.35, 1.25))
    col = nb.mixc(nb.math("MULTIPLY", worn, 0.7), col, grey)
    spots = nb.math("MULTIPLY", nb.ss(0.62, 0.8, wn), wear)
    col = nb.mixc(nb.math("MULTIPLY", spots, 0.2), col, (0.2, 0.12, 0.08))
    rough = nb.math("ADD", gloss, nb.math("MULTIPLY", fib, 0.05))
    rough = nb.mixf(nb.math("MAXIMUM", worn, nb.math("MULTIPLY", spots, 0.6)), rough, 0.55)
    h = nb.math("ADD", nb.math("MULTIPLY", fib, 0.25), nb.math("MULTIPLY", rings, 0.1))
    h = nb.math("ADD", h, nb.math("MULTIPLY", pores, 0.1))
    if seams is not None:
        spacing, off = seams
        y = nb.math("ABSOLUTE", nb.sepxyz(gp)[1])
        q = nb.math("DIVIDE", nb.math("SUBTRACT", y, off), spacing)
        dist = nb.math("MULTIPLY", nb.math("ABSOLUTE", nb.math("SUBTRACT", q, nb.math("ROUND", q))), spacing)
        seam = nb.math("SUBTRACT", 1.0, nb.ss(0.0009, 0.0022, dist))
        plank_r = nb.node("ShaderNodeTexWhiteNoise", {0: nb.comb(nb.math("ROUND", q), 3.0, 1.0)},
                          noise_dimensions="3D").outputs["Value"]
        col = _mul_col(nb, col, nb.math("MULTIPLY_ADD", plank_r, 0.3, 0.85))
        col = nb.mixc(seam, col, (0.01, 0.006, 0.004))
        h = nb.math("SUBTRACT", h, nb.math("MULTIPLY", seam, 0.5))
    nrmo = bump(nb, h, 0.12, 0.0012, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrmo)


def mat_wood_hull(name, light=(0.22, 0.062, 0.026), dark=(0.065, 0.016, 0.006)):
    """Carvel mahogany topsides (varnished), white boot stripe, antifouling."""
    m, nb = new_mat(name)
    gp = gpos(nb)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    rings, fib, broad, pores = wood(nb, gp, 36.0, 190.0)
    y_ = nb.math("ABSOLUTE", nb.sepxyz(gp)[1])
    q = nb.math("DIVIDE", y_, 0.105)
    plank_r = nb.node("ShaderNodeTexWhiteNoise", {0: nb.comb(nb.math("FLOOR", q), 7.0, 1.0)},
                      noise_dimensions="3D").outputs["Value"]
    col = wood_color(nb, rings, fib, broad, light, dark)
    col = _mul_col(nb, col, nb.math("MULTIPLY_ADD", plank_r, 0.35, 0.82))
    dist = nb.math("MULTIPLY", nb.math("ABSOLUTE", nb.math("SUBTRACT", q, nb.math("ROUND", q))), 0.105)
    seam = nb.math("SUBTRACT", 1.0, nb.ss(0.0007, 0.0018, dist))
    col = nb.mixc(nb.math("MULTIPLY", seam, 0.8), col, (0.012, 0.005, 0.003))
    edge, bevn = edge_mask(nb, 0.005, 6.0)
    # deep gloss with faint water spots and a weathered band near the waterline
    wn = nb.noise(nb.scale(pos, (3, 3, 3)), 1.0, 4.0)
    y = nb.math("SUBTRACT", gy, WL)
    near = nb.math("SUBTRACT", 1.0, nb.ss(0.1, 0.4, y))
    col = nb.mixc(nb.math("MULTIPLY", near, nb.math("MULTIPLY", nb.ss(0.45, 0.75, wn), 0.4)), col,
                  _mul_col(nb, col, (1.4, 1.3, 1.2)))
    rough = nb.math("ADD", 0.07, nb.math("MULTIPLY", nb.ss(0.5, 0.8, wn), 0.12))
    stripe = band(nb, y, 0.035, 0.085, 0.0015)
    col = nb.mixc(stripe, col, (0.78, 0.77, 0.72))
    af = nb.math("SUBTRACT", 1.0, nb.ss(0.03, 0.033, y))
    afc = nb.mixc(nb.ss(0.3, 0.8, nb.noise(nb.scale(pos, (5, 5, 5)), 1.0, 5.0)), (0.2, 0.025, 0.018), (0.12, 0.02, 0.015))
    slime = nb.math("MULTIPLY", band(nb, y, -0.3, 0.02, 0.1), nb.ss(0.4, 0.7, nb.noise(nb.scale(pos, (6, 6, 14)), 1.0, 4.0)))
    afc = nb.mixc(nb.math("MULTIPLY", slime, 0.6), afc, (0.05, 0.055, 0.025))
    col = nb.mixc(af, col, afc)
    rough = nb.mixf(af, nb.mixf(stripe, rough, 0.25), 0.8)
    h = nb.math("ADD", nb.math("MULTIPLY", fib, 0.15), nb.math("MULTIPLY", pores, 0.05))
    h = nb.math("SUBTRACT", h, nb.math("MULTIPLY", seam, 0.6))
    nrmo = bump(nb, h, 0.1, 0.0012, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrmo)


def mat_cream(name, base=(0.72, 0.64, 0.47), gloss=0.42, seams=None):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    edge, bevn = edge_mask(nb, 0.005, 6.0)
    ao = ao_mask(nb, 0.1)
    fade = nb.noise(nb.scale(pos, (2, 2, 2)), 1.0, 4.0)
    col = nb.mixc(nb.math("MULTIPLY", fade, 0.6), base, _mul_col(nb, nb.mixc(0.0, base, base), (0.86, 0.82, 0.72)))
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.8), col, (0.12, 0.1, 0.07))
    dirt = nb.ss(0.6, 0.85, nb.noise(nb.scale(pos, (7, 7, 7)), 1.0, 6.0, 0.6))
    col = nb.mixc(nb.math("MULTIPLY", dirt, 0.25), col, (0.3, 0.26, 0.18))
    weave = nb.math("MULTIPLY", nb.math("SINE", nb.math("MULTIPLY", gx, 1800.0)), nb.math("SINE", nb.math("MULTIPLY", gz, 1800.0)))
    h = nb.math("ADD", nb.math("MULTIPLY", weave, 0.15), nb.math("MULTIPLY", nb.noise(nb.scale(pos, (200, 200, 200)), 1.0, 2.0), 0.2))
    if seams is not None:
        d = line_dist(nb, nb.math("ABSOLUTE", gx), seams, 0.0)
        s = nb.math("SUBTRACT", 1.0, nb.ss(0.0008, 0.002, d))
        col = nb.mixc(nb.math("MULTIPLY", s, 0.5), col, (0.25, 0.2, 0.13))
        h = nb.math("SUBTRACT", h, s)
    chip = nb.ss(0.88, 0.96, nb.math("ADD", nb.math("MULTIPLY", edge, 0.9),
                                       nb.math("MULTIPLY", nb.noise(nb.scale(pos, (30, 30, 30)), 1.0, 5.0), 0.45)))
    col = nb.mixc(chip, col, (0.2, 0.12, 0.07))
    rough = nb.mixf(dirt, nb.math("ADD", gloss, nb.math("MULTIPLY", fade, 0.1)), 0.7)
    nrmo = bump(nb, h, 0.15, 0.001, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrmo)


def mat_teak(name="teak"):
    m, nb = new_mat(name)
    gp = gpos(nb)
    pos = nb.geom().outputs["Position"]
    rings, fib, broad, pores = wood(nb, gp, 34.0, 150.0)
    col = wood_color(nb, rings, fib, broad, (0.3, 0.25, 0.17), (0.09, 0.07, 0.045), pidf(nb))
    edge, bevn = edge_mask(nb, 0.005, 6.0)
    ao = ao_mask(nb, 0.06)
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.85), col, (0.03, 0.025, 0.02))
    dirt_n = nb.noise(nb.scale(pos, (5, 5, 5)), 1.0, 5.0)
    col = nb.mixc(nb.math("MULTIPLY", nb.ss(0.5, 0.8, dirt_n), 0.4), col, (0.08, 0.065, 0.045))
    col = nb.mixc(nb.math("MULTIPLY", edge, 0.5), col, (0.38, 0.34, 0.27))
    rough = nb.math("ADD", 0.66, nb.math("MULTIPLY", fib, 0.18))
    h = nb.math("ADD", nb.math("MULTIPLY", rings, 0.7), nb.math("MULTIPLY", fib, 0.6))
    h = nb.math("ADD", h, nb.math("MULTIPLY", pores, 0.15))
    nrmo = bump(nb, h, 0.5, 0.002, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrmo)


def mat_chrome(name="chrome"):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    edge, bevn = edge_mask(nb, 0.003, 6.0)
    ao = ao_mask(nb, 0.03)
    n1 = nb.noise(nb.scale(pos, (18, 18, 18)), 1.0, 5.0)
    pit = nb.ss(0.7, 0.85, nb.noise(nb.scale(pos, (90, 90, 90)), 1.0, 3.0))
    crev = nb.math("SUBTRACT", 1.0, ao)
    col = nb.mixc(nb.math("MULTIPLY", n1, 0.3), (0.78, 0.79, 0.8), (0.6, 0.61, 0.62))
    tarn = nb.math("MULTIPLY", nb.ss(0.3, 0.8, nb.math("ADD", crev, nb.math("MULTIPLY", pit, 0.5))), 0.8)
    col = nb.mixc(tarn, col, (0.12, 0.1, 0.08))
    rough = nb.math("ADD", 0.06, nb.math("MULTIPLY", nb.ss(0.5, 0.8, n1), 0.12))
    rough = nb.mixf(tarn, rough, 0.6)
    metal = nb.math("SUBTRACT", 1.0, nb.math("MULTIPLY", tarn, 0.6))
    nrmo = bump(nb, nb.math("MULTIPLY", pit, 0.3), 0.15, 0.0005, bevn)
    return finish_mat(m, nb, col, rough, metal, nrmo)


def mat_gunmetal(name="gunmetal", base=(0.035, 0.038, 0.042)):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    edge, bevn = edge_mask(nb, 0.004, 8.0)
    ao = ao_mask(nb, 0.05)
    n1 = nb.noise(nb.scale(pos, (25, 25, 25)), 1.0, 5.0)
    col = nb.mixc(nb.math("MULTIPLY", n1, 0.5), base, (0.06, 0.062, 0.065))
    worn = nb.ss(0.5, 0.9, nb.math("ADD", nb.math("MULTIPLY", edge, 0.9), nb.math("MULTIPLY", n1, 0.3)))
    col = nb.mixc(worn, col, (0.38, 0.38, 0.37))
    rn = nb.noise(nb.scale(pos, (12, 12, 12)), 1.0, 5.0, 0.6)
    rust = nb.math("MULTIPLY", nb.ss(0.4, 0.8, nb.math("ADD", nb.math("SUBTRACT", 1.0, ao), nb.math("MULTIPLY", rn, 0.6))), 0.85)
    col = nb.mixc(rust, col, rust_color(nb, rn))
    rough = nb.mixf(worn, nb.math("ADD", 0.38, nb.math("MULTIPLY", n1, 0.15)), 0.22)
    rough = nb.mixf(rust, rough, 0.85)
    metal = nb.math("SUBTRACT", 0.85, nb.math("MULTIPLY", rust, 0.8))
    nrmo = bump(nb, nb.math("ADD", nb.math("MULTIPLY", rust, rn), nb.math("MULTIPLY", n1, 0.1)), 0.3, 0.001, bevn)
    return finish_mat(m, nb, col, rough, metal, nrmo)


def mat_leather(name="leather", base=(0.16, 0.022, 0.018), pleat=0.075):
    m, nb = new_mat(name)
    gp = gpos(nb)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    edge, bevn = edge_mask(nb, 0.008, 4.0)
    ao = ao_mask(nb, 0.06)
    pl = nb.math("ABSOLUTE", nb.math("SINE", nb.math("MULTIPLY", gx, math.pi / pleat)))
    pl = nb.math("POWER", pl, 0.35)
    grain = nb.noise(nb.scale(pos, (300, 300, 300)), 1.0, 3.0)
    col = nb.mixc(nb.math("MULTIPLY", grain, 0.3), base, _mul_col(nb, nb.mixc(0.0, base, base), (0.7, 0.7, 0.7)))
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, pl), 0.7), col, _mul_col(nb, nb.mixc(0.0, base, base), (0.45, 0.45, 0.45)))
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.7), col, (0.02, 0.01, 0.008))
    worn = nb.math("MULTIPLY", edge, nb.ss(0.4, 0.8, nb.noise(nb.scale(pos, (20, 20, 20)), 1.0, 4.0)))
    col = nb.mixc(nb.math("MULTIPLY", worn, 0.6), col, _mul_col(nb, nb.mixc(0.0, base, base), (1.8, 1.6, 1.5)))
    rough = nb.math("ADD", 0.38, nb.math("MULTIPLY", grain, 0.15))
    rough = nb.mixf(worn, rough, 0.6)
    h = nb.math("ADD", nb.math("MULTIPLY", pl, 1.0), nb.math("MULTIPLY", grain, 0.08))
    nrmo = bump(nb, h, 0.4, 0.006, bevn)
    return finish_mat(m, nb, col, rough, 0.0, nrmo)


def mat_lifering(name="lifering"):
    """Orange/white quarters (gpos.x = angle around the ring for lathe/sweep u)"""
    m, nb = new_mat(name)
    gp = gpos(nb)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    u = nb.sepxyz(gp)[0]
    q = nb.math("FRACT", nb.math("DIVIDE", u, 0.5))
    stripe = nb.ss(0.48, 0.5, q)
    col = nb.mixc(stripe, (0.75, 0.12, 0.015), (0.75, 0.74, 0.7))
    dirt = nb.ss(0.5, 0.85, nb.noise(nb.scale(pos, (12, 12, 12)), 1.0, 5.0))
    col = nb.mixc(nb.math("MULTIPLY", dirt, 0.4), col, (0.25, 0.2, 0.14))
    edge, bevn = edge_mask(nb, 0.004, 4.0)
    nrmo = bump(nb, nb.noise(nb.scale(pos, (90, 90, 90)), 1.0, 3.0), 0.1, 0.001, bevn)
    return finish_mat(m, nb, col, nb.math("ADD", 0.5, nb.math("MULTIPLY", dirt, 0.3)), 0.0, nrmo)


def mat_lens(name, c):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    edge, bevn = edge_mask(nb, 0.002, 4.0)
    n1 = nb.noise(nb.scale(pos, (400, 400, 400)), 1.0, 1.0)
    fres = nb.math("ABSOLUTE", nb.math("SINE", nb.math("MULTIPLY", nb.sepxyz(pos)[2], 900.0)))
    col = nb.mixc(nb.math("MULTIPLY", fres, 0.3), c, _mul_col(nb, nb.mixc(0.0, c, c), (0.6, 0.6, 0.6)))
    nrmo = bump(nb, nb.math("ADD", fres, nb.math("MULTIPLY", n1, 0.1)), 0.1, 0.0005, bevn)
    return finish_mat(m, nb, col, 0.08, 0.0, nrmo)


def mat_canvas(name, base=(0.16, 0.17, 0.12)):
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    gx, gy, gz = godot_pos(nb)
    edge, bevn = edge_mask(nb, 0.006, 4.0)
    ao = ao_mask(nb, 0.08)
    weave = nb.math("MULTIPLY", nb.math("SINE", nb.math("MULTIPLY", nb.sepxyz(pos)[0], 1500.0)),
                    nb.math("SINE", nb.math("MULTIPLY", nb.sepxyz(pos)[1], 1500.0)))
    fade = nb.noise(nb.scale(pos, (4, 4, 4)), 1.0, 5.0)
    col = nb.mixc(nb.math("MULTIPLY", fade, 0.6), base, _mul_col(nb, nb.mixc(0.0, base, base), (1.4, 1.4, 1.3)))
    col = nb.mixc(nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, ao), 0.7), col, (0.02, 0.02, 0.015))
    nrmo = bump(nb, nb.math("ADD", nb.math("MULTIPLY", weave, 0.3), nb.math("MULTIPLY", fade, 0.5)), 0.3, 0.002, bevn)
    return finish_mat(m, nb, col, 0.85, 0.0, nrmo)


def mat_stencil(name, base=(0.72, 0.72, 0.68), gold=False):
    """Painted letters / gold leaf, worn."""
    m, nb = new_mat(name)
    pos = nb.geom().outputs["Position"]
    n1 = nb.noise(nb.scale(pos, (45, 45, 45)), 1.0, 6.0, 0.65)
    n2 = nb.noise(nb.scale(pos, (6, 6, 2)), 1.0, 4.0)
    edge, bevn = edge_mask(nb, 0.002, 4.0)
    if gold:
        col = nb.mixc(nb.math("MULTIPLY", n2, 0.5), (0.85, 0.6, 0.25), (0.6, 0.38, 0.12))
        chip = nb.ss(0.75, 0.85, n1)
        col = nb.mixc(nb.math("MULTIPLY", chip, 0.7), col, (0.2, 0.06, 0.03))
        return finish_mat(m, nb, col, nb.math("ADD", 0.18, nb.math("MULTIPLY", chip, 0.4)),
                          nb.math("SUBTRACT", 1.0, chip), bump(nb, chip, 0.1, 0.0005, bevn))
    chip = nb.ss(0.7, 0.8, n1)
    col = nb.mixc(nb.math("MULTIPLY", n2, 0.35), base, _mul_col(nb, nb.mixc(0.0, base, base), (0.75, 0.74, 0.7)))
    streak = nb.math("MULTIPLY", nb.ss(0.6, 0.8, nb.noise(nb.scale(pos, (40, 40, 1.2)), 1.0, 4.0)), 0.6)
    col = nb.mixc(streak, col, (0.25, 0.1, 0.03))
    col = nb.mixc(chip, col, (0.05, 0.05, 0.05))
    return finish_mat(m, nb, col, nb.math("ADD", 0.45, nb.math("MULTIPLY", chip, 0.3)), 0.0,
                      bump(nb, nb.math("SUBTRACT", 0.0, chip), 0.15, 0.0005, bevn))


# ================================================================ scene + materials
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.unit_settings.scale_length = 1.0

log("materials")
if BOAT == "goeland":
    MA = {
        "hull": mat_wood_hull("A_hull"),
        "mahog": mat_varnish("A_mahog", seams=(0.1, 0.0)),
        "mahog_plain": mat_varnish("A_mahog_plain", (0.2, 0.055, 0.022), (0.055, 0.013, 0.005)),
        "deck": mat_cream("A_deck", (0.70, 0.62, 0.45), 0.38, seams=0.11),
        "cabin": mat_cream("A_cabin", (0.74, 0.67, 0.5), 0.3),
        "teak": mat_teak("A_teak"),
        "inner": mat_varnish("A_inner", (0.2, 0.065, 0.03), (0.06, 0.017, 0.007), seams=(0.09, 0.0), wear=0.9),
        "gold": mat_stencil("A_gold", gold=True),
        "dark": mat_simple("A_dark", (0.03, 0.025, 0.02), 0.7, 0.0, 0.2, 0.2, 20.0),
    }
    MB_ = {
        "chrome": mat_chrome("B_chrome"),
        "bronze": mat_bronze("B_bronze"),
        "leather": mat_leather("B_leather"),
        "leather_w": mat_leather("B_leather_w", (0.62, 0.56, 0.44), 0.09),
        "wood": mat_varnish("B_wood", (0.22, 0.065, 0.027), (0.065, 0.017, 0.007)),
        "rubber": mat_rubber(),
        "rope": mat_rope(),
        "black": mat_paint_metal("B_black", (0.02, 0.02, 0.02), chip_col=(0.4, 0.4, 0.4), gloss=0.35),
        "lens_r": mat_lens("B_lens_r", (0.6, 0.02, 0.01)),
        "lens_g": mat_lens("B_lens_g", (0.02, 0.45, 0.08)),
        "lens_w": mat_lens("B_lens_w", (0.8, 0.78, 0.7)),
        "gauge": mat_simple("B_gauge", (0.75, 0.72, 0.62), 0.2, 0.0, 0.05, 0.05, 10.0),
        "steel": mat_simple("B_steel", (0.5, 0.5, 0.5), 0.35, 1.0, 0.2, 0.2, 60.0, (0.15, 0.07, 0.03)),
        "fender": mat_fender(),
        "leg": mat_paint_metal("B_leg", (0.028, 0.03, 0.033), scum=0.0, gloss=0.38),
    }
elif BOAT == "dogue":
    GREEN = (0.03, 0.04, 0.03)
    MA = {
        "hull": mat_steel("A_hull", GREEN, hull=True, butt=2.05, frames=0.5, rust=0.8,
                          scuppers=[(z, sheer_y(z) - 0.47, 0.08) for z in (-3.0, -1.6, 0.2, 1.8)] +
                                   [(4.0, sheer_y(4.0) - 0.1, 0.05)]),
        "bulwark": mat_steel("A_bulwark", (0.06, 0.07, 0.058), rust=0.7, frames=0.0, salt=0.3),
        "deck": mat_deck_steel("A_deck", (0.05, 0.052, 0.05), walk=(0.0, 0.65)),
        "white": mat_stencil("A_white", (0.62, 0.62, 0.58)),
        "dark": mat_simple("A_dark", (0.02, 0.02, 0.02), 0.7, 0.0, 0.2, 0.2, 20.0),
    }
    MB_ = {
        "paint": mat_steel("B_paint", GREEN, rust=0.7, salt=0.3, streak_top=None),
        "grey": mat_steel("B_grey", (0.1, 0.105, 0.1), rust=0.5, salt=0.2),
        "gun": mat_gunmetal("B_gun"),
        "steel": mat_simple("B_steel", (0.45, 0.45, 0.44), 0.4, 1.0, 0.25, 0.25, 60.0, (0.2, 0.08, 0.03)),
        "rubber": mat_rubber(),
        "fender": mat_paint_metal("B_fender", (0.018, 0.018, 0.018), chip_col=(0.06, 0.06, 0.06), gloss=0.7),
        "rope": mat_rope(),
        "black": mat_paint_metal("B_black", (0.02, 0.02, 0.02), chip_col=(0.3, 0.12, 0.05), gloss=0.45),
        "bronze": mat_bronze("B_bronze"),
        "lens_r": mat_lens("B_lens_r", (0.6, 0.02, 0.01)),
        "lens_g": mat_lens("B_lens_g", (0.02, 0.45, 0.08)),
        "lens_w": mat_lens("B_lens_w", (0.8, 0.78, 0.7)),
        "lifering": mat_lifering(),
        "canvas": mat_canvas("B_canvas"),
        "wood": mat_varnish("B_wood", (0.22, 0.12, 0.06), (0.07, 0.035, 0.015), wear=1.0, gloss=0.4),
        "gauge": mat_simple("B_gauge", (0.75, 0.72, 0.62), 0.2, 0.0, 0.05, 0.05, 10.0),
        "red": mat_paint_metal("B_red", (0.4, 0.02, 0.015), chip_col=(0.3, 0.3, 0.3), gloss=0.35),
        "jerry": mat_paint_metal("B_jerry", (0.06, 0.08, 0.04), chip_col=(0.25, 0.12, 0.05), gloss=0.5),
    }
else:
    NAVY = (0.075, 0.085, 0.1)
    MA = {
        "hull": mat_steel("A_hull", NAVY, hull=True, butt=2.4, frames=0.55, rust=0.55,
                          scuppers=[(z, sheer_y(z) - 0.52, 0.08) for z in (-4.0, -2.6, -0.6, 1.2, 2.8)] +
                                   [(4.55, sheer_y(4.55) - 0.12, 0.06)],
                          bottom=(0.18, 0.03, 0.022)),
        "bulwark": mat_steel("A_bulwark", (0.11, 0.12, 0.135), rust=0.55, salt=0.3),
        "deck": mat_deck_steel("A_deck", (0.04, 0.042, 0.045), walk=(0.0, 0.85)),
        "white": mat_stencil("A_white", (0.7, 0.7, 0.67)),
        "dark": mat_simple("A_dark", (0.02, 0.02, 0.02), 0.7, 0.0, 0.2, 0.2, 20.0),
    }
    MB_ = {
        "paint": mat_steel("B_paint", NAVY, rust=0.5, salt=0.3),
        "light": mat_steel("B_light", (0.14, 0.15, 0.165), rust=0.45, salt=0.2),
        "gun": mat_gunmetal("B_gun"),
        "steel": mat_simple("B_steel", (0.45, 0.45, 0.44), 0.4, 1.0, 0.25, 0.25, 60.0, (0.2, 0.08, 0.03)),
        "rubber": mat_rubber(),
        "rope": mat_rope(),
        "black": mat_paint_metal("B_black", (0.02, 0.02, 0.02), chip_col=(0.3, 0.12, 0.05), gloss=0.45),
        "bronze": mat_bronze("B_bronze"),
        "brass": mat_bronze("B_brass", (0.6, 0.45, 0.18)),
        "lens_r": mat_lens("B_lens_r", (0.6, 0.02, 0.01)),
        "lens_g": mat_lens("B_lens_g", (0.02, 0.45, 0.08)),
        "lens_w": mat_lens("B_lens_w", (0.8, 0.78, 0.7)),
        "lifering": mat_lifering(),
        "wood": mat_varnish("B_wood", (0.3, 0.13, 0.06), (0.09, 0.04, 0.015), wear=0.8, gloss=0.25),
        "gauge": mat_simple("B_gauge", (0.75, 0.72, 0.62), 0.2, 0.0, 0.05, 0.05, 10.0),
        "red": mat_paint_metal("B_red", (0.4, 0.02, 0.015), chip_col=(0.3, 0.3, 0.3), gloss=0.35),
        "white": mat_paint_metal("B_white", (0.6, 0.6, 0.57), chip_col=(0.2, 0.2, 0.2), gloss=0.4),
        "flag": None,
        "canvas": mat_canvas("B_canvas", (0.5, 0.48, 0.42)),
    }
    # tricolour ensign
    fm, fnb = new_mat("B_flag")
    gpx = fnb.sepxyz(gpos(fnb))[0]
    fcol = fnb.mixc(fnb.ss(0.333, 0.336, gpx), (0.02, 0.05, 0.3), (0.75, 0.75, 0.72))
    fcol = fnb.mixc(fnb.ss(0.666, 0.669, gpx), fcol, (0.65, 0.03, 0.03))
    fpos = fnb.geom().outputs["Position"]
    fcol = fnb.mixc(fnb.math("MULTIPLY", fnb.ss(0.5, 0.9, fnb.noise(fnb.scale(fpos, (8, 8, 8)), 1.0, 4.0)), 0.3),
                    fcol, (0.15, 0.13, 0.1))
    ebev = fnb.node("ShaderNodeBevel", {"Radius": 0.001}, samples=4)
    MB_["flag"] = finish_mat(fm, fnb, fcol, 0.8, 0.0, ebev.outputs[0])

if CLAY:
    for d in (MA, MB_):
        for k in d:
            cm, cnb = new_mat("clay_" + k)
            g = cnb.node("ShaderNodeBevel", {"Radius": 0.003}, samples=4)
            d[k] = finish_mat(cm, cnb, cnb.mixc(0.0, (0.5, 0.5, 0.5), (0.5, 0.5, 0.5)), 0.5, 0.0, g.outputs[0])

A_MATS = list(MA.values())
B_MATS = list(MB_.values())
AI = {k: i for i, k in enumerate(MA)}
BI = {k: i for i, k in enumerate(MB_)}

glass_mat = bpy.data.materials.new("Glass")
glass_mat.use_nodes = True
_gp = glass_mat.node_tree.nodes.get("Principled BSDF")
_gp.inputs["Base Color"].default_value = (0.05, 0.07, 0.07, 1.0)
_gp.inputs["Roughness"].default_value = 0.04
_gp.inputs["Alpha"].default_value = 0.28
try:
    glass_mat.surface_render_method = "BLENDED"
except Exception:
    pass

parts_a = []
parts_b = []
PART = {"Fittings": 0, "WheelSpin": 1, "Prop": 2, "Rudder": 3, "Gun": 4, "GunBarrel": 5, "Radar": 6, "Harpoon": 7}
PIVOT = {}      # part name -> Godot position of its node origin
EMPTIES = {}    # empty name -> (Godot position, parent part or None)
GLASS = MB()


def tag(ob, part="Fittings"):
    a = ob.data.attributes.new("part", "INT", "FACE")
    a.data.foreach_set("value", [PART[part]] * len(ob.data.polygons))
    parts_b.append(ob)
    return ob


def boxA(name, center, size, xdir=(1, 0, 0), ydir=(0, 1, 0), mat="mahog", bevel=0.006, mirror=0, uvw=1.0,
         taper=None):
    bm = box_bm(size[0], size[1], size[2], bevel)
    if taper:
        taper(bm)
    ob = bm_to_object(bm, name, A_MATS, local_to_godot=frame_m(center, xdir, ydir), mat=AI[mat], mirror=mirror,
                      uvw=uvw)
    parts_a.append(ob)
    return ob


def boxB(name, center, size, xdir=(1, 0, 0), ydir=(0, 1, 0), mat="steel", bevel=0.004, part="Fittings",
         mirror=0, uvw=1.0, taper=None):
    bm = box_bm(size[0], size[1], size[2], bevel)
    if taper:
        taper(bm)
    ob = bm_to_object(bm, name, B_MATS, local_to_godot=frame_m(center, xdir, ydir), mat=BI[mat], mirror=mirror,
                      uvw=uvw)
    return tag(ob, part)


def slabA(name, poly, thick, M, mat, bevel=0.005, mirror=0, uvw=1.0, drop_fn=None, crown=None):
    bm = slab_bm(poly, thick, bevel, 1, crown)
    ob = bm_to_object(bm, name, A_MATS, local_to_godot=M, mat=AI[mat], mirror=mirror, uvw=uvw, drop_fn=drop_fn)
    parts_a.append(ob)
    return ob


def slabB(name, poly, thick, M, mat, bevel=0.004, part="Fittings", mirror=0, uvw=1.0, crown=None):
    bm = slab_bm(poly, thick, bevel, 1, crown)
    ob = bm_to_object(bm, name, B_MATS, local_to_godot=M, mat=BI[mat], mirror=mirror, uvw=uvw)
    return tag(ob, part)


# ================================================================ hull (shared)
N_BOW = 16
ZS = list(np.linspace(STERN_Z, 1.55 * SZ, {"goeland": 26, "dogue": 28, "vigie": 24}[BOAT]))
for i in range(1, N_BOW + 1):
    v = i / float(N_BOW)
    ZS.append(1.55 * SZ + (BOW_Z - 1.55 * SZ) * (1.0 - (1.0 - v) ** 2.2))


def skin_columns(L, beads, z, ncol, bead_w, bead_h):
    """[(sn, off)] across the girth with raised weld beads at the girth fractions 'beads'."""
    marks0 = [0.0] + [m for b in beads for m in (b, b)] + [1.0]
    fade = 1.0 - smoothstep(BOW_Z - 0.35 * SZ, BOW_Z - 0.02, z)
    marks = [0.0]
    for b in beads:
        marks += [b - bead_w / L, b + bead_w / L]
    marks.append(1.0)
    cols = []
    nseg = len(beads) + 1
    for s in range(nseg):
        a, b_ = marks[2 * s], marks[2 * s + 1]
        n = max(2, int(round(ncol * (marks0[2 * s + 1] - marks0[2 * s]))))
        for k in range(n):
            cols.append((a + (b_ - a) * k / n, 0.0))
        if s < len(beads):
            bc = beads[s]
            hw_ = bead_w / L
            cols += [(bc - hw_, 0.0), (bc - hw_ * 0.45, bead_h * 0.75 * fade), (bc, bead_h * fade),
                     (bc + hw_ * 0.45, bead_h * 0.75 * fade)]
    cols.append((1.0, 0.0))
    return cols


def build_skin(mb, mat, beads=(), ncol=24, bead_w=0.012, bead_h=0.0055, split_y=WL - 0.06):
    L_mid = section(0.0).L
    template = skin_columns(L_mid, beads, 0.0, ncol, bead_w, bead_h)
    ncols = len(template)
    grid = []
    for z in ZS:
        sec = section(z)
        cols = skin_columns(sec.L, beads, z, ncol, bead_w, bead_h)
        assert len(cols) == ncols
        grid.append([(sec.point(sn, off), sn, off, sec.normal(sn)) for (sn, off) in cols])
    # column index at the waterline amidships: faces below get their own (lower density) UV island
    im = min(range(len(ZS)), key=lambda i: abs(ZS[i]))
    c_split = max(1, min(range(ncols), key=lambda c: abs(grid[im][c][0][1] - split_y)))
    U = np.zeros((len(ZS), ncols))
    V = np.zeros((len(ZS), ncols))
    for i in range(len(ZS)):
        for c in range(ncols):
            if i > 0:
                U[i][c] = U[i - 1][c] + np.linalg.norm(grid[i][c][0] - grid[i - 1][c][0])
            if c > 0:
                V[i][c] = V[i][c - 1] + np.linalg.norm(grid[i][c][0] - grid[i][c - 1][0])
    vid = [[mb.vert(grid[i][c][0]) for c in range(ncols)] for i in range(len(ZS))]
    for i in range(len(ZS) - 1):
        for c in range(ncols - 1):
            idx = [vid[i][c], vid[i][c + 1], vid[i + 1][c + 1], vid[i + 1][c]]
            expect = grid[i][c][3] + grid[i + 1][c + 1][3]
            low = c < c_split
            du = 0.0 if not low else 60.0
            uvs = [(U[i][c] + du, V[i][c]), (U[i][c + 1] + du, V[i][c + 1]), (U[i + 1][c + 1] + du, V[i + 1][c + 1]),
                   (U[i + 1][c] + du, V[i + 1][c])]
            gps = [(U[ii][cc] + 3.0, V[ii][cc], grid[ii][cc][2]) for (ii, cc) in ((i, c), (i, c + 1), (i + 1, c + 1), (i + 1, c))]
            mb.face(idx, uvs, gps, 0.37, mat, expect, mirror=1, w=0.5 if low else 1.0)
    return c_split


def build_inner(mb, mat, y_bot_fn, z0, z1, off, ncol=6, w=1.0, top_off=0.0):
    """Inner face of topsides / bulwark from y_bot_fn(z) up to the sheer (offset 'off' < 0)."""
    zz = [z0] + [z for z in ZS if z0 < z < z1] + [z1]
    grid = []
    for z in zz:
        sec = section(z)
        yb = y_bot_fn(z)
        s0 = sec.s_at_y(yb)
        if s0 is None:
            s0 = 0.0
        s1 = 1.0 - top_off / sec.L
        grid.append([(sec.point(s0 + (s1 - s0) * k / ncol, off), sec.normal(s0 + (s1 - s0) * k / ncol))
                     for k in range(ncol + 1)])
    U = [0.0]
    for i in range(1, len(zz)):
        U.append(U[-1] + np.linalg.norm(grid[i][ncol][0] - grid[i - 1][ncol][0]))
    vid = [[mb.vert(p) for (p, n) in row] for row in grid]
    for i in range(len(zz) - 1):
        for k in range(ncol):
            idx = [vid[i][k], vid[i][k + 1], vid[i + 1][k + 1], vid[i + 1][k]]
            expect = -(grid[i][k][1] + grid[i + 1][k + 1][1])
            vv = [float(grid[i][k][0][1]), float(grid[i][k + 1][0][1])]
            uvs = [(U[i], vv[0]), (U[i], vv[1]), (U[i + 1], vv[1]), (U[i + 1], vv[0])]
            gps = [(U[i] + 9.0, vv[0], 0.1), (U[i] + 9.0, vv[1], 0.1), (U[i + 1] + 9.0, vv[1], 0.1), (U[i + 1] + 9.0, vv[0], 0.1)]
            mb.face(idx, uvs, gps, 0.6, mat, expect, mirror=1, w=w)


def sheer_path(z0, z1, sn_off=0.0, off=0.0, extra=()):
    zz = [z0] + [z for z in ZS if z0 < z < z1] + [z1]
    pts, frames = [], []
    for z in zz:
        sec = section(z)
        sn = 1.0 - sn_off / sec.L
        pts.append(sec.point(sn, off))
        n = sec.normal(sn)
        up = sec.point(min(sn + 0.01, 1.0)) - sec.point(sn - 0.01)
        up = nrm(up - n * np.dot(up, n))
        frames.append((up, n))
    return pts, frames


def deck_slab(mb, zs, top_fn, edge_fn, thick, mat, ncol=8, camber=0.0, w=1.0, gofs=(0.0, 0.0, 0.0), bottom=True):
    """Half deck (x >= 0, mirrored) between centreline and edge_fn(z), top at top_fn(z) + camber."""
    T, B = [], []
    for z in zs:
        e = edge_fn(z)
        rt, rb = [], []
        for k in range(ncol + 1):
            x = e * k / ncol
            y = top_fn(z) + camber * (1.0 - (x / max(e, 1e-4)) ** 2)
            rt.append(mb.vert((x, y, z)))
            rb.append(mb.vert((x, y - thick, z)))
        T.append(rt)
        B.append(rb)
    go = np.asarray(gofs)

    def gp(i):
        return tuple(np.array([mb.v[i][2], mb.v[i][0], mb.v[i][1] * 0.0]) + go)

    def uv(i):
        return (mb.v[i][0], mb.v[i][2])
    n = len(zs)
    for i in range(n - 1):
        for k in range(ncol):
            for G, sgn in (((T, 1.0), (B, -1.0)) if bottom else ((T, 1.0),)):
                idx = [G[i][k], G[i][k + 1], G[i + 1][k + 1], G[i + 1][k]]
                mb.face(idx, [uv(j) for j in idx], [gp(j) for j in idx], 0.5, mat, np.array([0, sgn, 0]), 1,
                        w if sgn > 0 else 0.2)
        idx = [T[i][ncol], B[i][ncol], B[i + 1][ncol], T[i + 1][ncol]]
        out = np.array([1.0, 0.0, 0.0])
        mb.face(idx, [(mb.v[j][2], mb.v[j][1]) for j in idx], [gp(j) for j in idx], 0.5, mat, out, 1, 0.3)
    for i, sgn in ((0, -1.0), (n - 1, 1.0)):
        for k in range(ncol):
            idx = [T[i][k], T[i][k + 1], B[i][k + 1], B[i][k]]
            mb.face(idx, [(mb.v[j][0], mb.v[j][1]) for j in idx], [gp(j) for j in idx], 0.5, mat,
                    np.array([0, 0, sgn]), 1, 0.5)


def transom_outline(off=0.006, top_extra=0.0, crown=0.03):
    sec = section(STERN_Z)
    half = []
    for k in range(25):
        p = sec.point(k / 24.0, off)
        half.append((p[0], p[1]))
    ts = sheer_y(STERN_Z) + top_extra
    half[-1] = (half[-1][0], ts)
    top = []
    for k in range(1, 9):
        x = half[-1][0] * (1 - k / 8.0)
        top.append((x, ts + crown * (1 - (x / half[-1][0]) ** 2)))
    outline = half + top
    full = outline + [(-x, y) for (x, y) in reversed(outline[1:-1])]
    clean = []
    for p in full:
        if not clean or math.dist(p, clean[-1]) > 0.002:
            clean.append(p)
    if math.dist(clean[0], clean[-1]) < 0.002:
        clean.pop()
    return clean


def build_transom(mat_out, mat_in, thick=0.03, off=0.006, uvw=1.0, set_b=False):
    poly = transom_outline(off)
    bm = slab_bm(poly, thick, 0.006, 1)
    M = Matrix(((-1, 0, 0, 0), (0, 1, 0, 0), (0, 0, -1, STERN_Z - off + thick), (0, 0, 0, 1)))
    ob = bm_to_object(bm, "transom", A_MATS, local_to_godot=M, uvw=uvw,
                      mat_fn=lambda p: AI[mat_out] if p.normal.y > 0.5 else AI[mat_in])
    parts_a.append(ob)


def build_bow_cap(mb, mat, protrude=0.035, w=1.0):
    """Closes the blunt end of the envelope at BOW_Z with a rounded stem cap."""
    sec = section(BOW_Z)
    ys = np.linspace(keel_y(BOW_Z) + 0.002, sheer_y(BOW_Z), 14)
    rows = []
    prof = []
    for y in ys:
        sn = sec.s_at_y(y) or 0.0
        p = sec.point(sn)
        prof.append((p[0], y))
    k = 7
    for (hx, y) in prof:
        row = []
        for j in range(k + 1):
            a = math.pi * j / k  # 0 -> +x side, pi -> -x side
            x = hx * math.cos(a)
            z = BOW_Z + min(protrude, hx * 0.6 + 0.004) * math.sin(a) ** 0.7
            row.append(mb.vert((x, y, z)))
        rows.append(row)
    for i in range(len(rows) - 1):
        for j in range(k):
            idx = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
            uvs = [(j * 0.05, ys[i]), ((j + 1) * 0.05, ys[i]), ((j + 1) * 0.05, ys[i + 1]), (j * 0.05, ys[i + 1])]
            gps = [(ys[i] + 20, j * 0.05, 0), (ys[i] + 20, (j + 1) * 0.05, 0), (ys[i + 1] + 20, (j + 1) * 0.05, 0), (ys[i + 1] + 20, j * 0.05, 0)]
            mb.face(idx, uvs, gps, 0.2, mat, np.array([0, 0, 1.0]), 0, w)


def bow_top_plate(mat, y_top, set_b=False, protrude=0.035, back=0.1, thick=0.02):
    """Stem-head plate closing the top of the bow cap between the sheer strakes."""
    sec = section(BOW_Z)
    hx = sec.point(1.0)[0]
    pts = []
    for j in range(9):
        a = math.pi * j / 8
        pts.append((hx * math.cos(a) * 1.02, BOW_Z + min(protrude, hx * 0.6 + 0.004) * math.sin(a) ** 0.7 + 0.004))
    xb = half_width(BOW_Z - back) * 0.98
    pts += [(-xb, BOW_Z - back), (xb, BOW_Z - back)]
    poly = [(x, -z) for (x, z) in pts]
    bm = slab_bm(poly, thick, 0.004)
    M = Matrix(((1, 0, 0, 0), (0, 0, 1, y_top - thick), (0, -1, 0, 0), (0, 0, 0, 1)))
    if set_b:
        tag(bm_to_object(bm, "stemhead", B_MATS, local_to_godot=M, mat=mat))
    else:
        parts_a.append(bm_to_object(bm, "stemhead", A_MATS, local_to_godot=M, mat=mat))


def keel_line(z0, z1, n=30):
    pts = []
    for z in np.linspace(z0, z1, n):
        pts.append(np.array([0.0, keel_y(z), z]))
    return pts


def build_keel_stem(mb, mat, width=0.022, depth=0.035, stem_w=0.02, w=0.6):
    """Bar keel along the bottom, round forefoot, stem bar up the bow."""
    kp = keel_line(STERN_Z + 0.02, BOW_Z - 0.02, 34)
    top = np.array([0.0, sheer_y(BOW_Z) + 0.01, BOW_Z + 0.004])
    cz = BOW_Z + 0.004
    kb = keel_y(BOW_Z)
    for y in np.linspace(kb + 0.03, top[1], 8):
        kp.append(np.array([0.0, y, cz]))
    kp = chaikin(kp, 1)
    frames = []
    for i in range(len(kp)):
        t = nrm(kp[min(i + 1, len(kp) - 1)] - kp[max(i - 1, 0)])
        out = np.array([0.0, -t[2], t[1]])
        frames.append((np.array([1.0, 0, 0]), out))
    prof = [(-1.0, -0.6), (-1.0, 0.5), (-0.7, 0.9), (0.0, 1.0), (0.7, 0.9), (1.0, 0.5), (1.0, -0.6)]
    prof = [(a * width * 0.5, d * depth) for (a, d) in prof]
    sweep(mb, kp, frames, prof, caps=(True, True), mat=mat, w=w)


# ================================================================ components (shared)
WHEEL_TILT = -0.5


def wheel_frame(hub):
    M = frame_m(hub, np.array([1.0, 0, 0]), np.array([0.0, math.cos(WHEEL_TILT), math.sin(WHEEL_TILT)]))
    return np.array(M)


def build_wheel(hub, style):
    """Ship's wheel at hub (Godot), grips (rim) at radius 0.22, spokes, hub; part WheelSpin."""
    Wn = wheel_frame(hub)
    wX, wY, wZ = Wn[:3, 0], Wn[:3, 1], Wn[:3, 2]

    def wl(p):
        return (Wn @ np.array([p[0], p[1], p[2], 1.0]))[:3]
    mb = MB(uvw=1.6)
    R = 0.22
    if style == "classic":
        rim_m, spoke_m, hub_m, n_sp, rr = BI["wood"], BI["wood"], BI["brass"], 8, (0.019, 0.024)
    elif style == "destroyer":
        rim_m, spoke_m, hub_m, n_sp, rr = BI["black"], BI["steel"], BI["black"], 6, (0.016, 0.016)
    else:
        rim_m, spoke_m, hub_m, n_sp, rr = BI["wood"], BI["chrome"], BI["chrome"], 3, (0.015, 0.017)
    path, frames = [], []
    for k in range(40):
        a = 2 * math.pi * k / 40
        rad = np.array([math.cos(a), math.sin(a), 0.0])
        path.append(wl(rad * R))
        frames.append((wX * rad[0] + wY * rad[1], wZ))
    rimp = [(rr[0] * math.cos(2 * math.pi * k / 8 + 0.3), rr[1] * math.sin(2 * math.pi * k / 8 + 0.3)) for k in range(8)]
    sweep(mb, path, frames, rimp, closed_path=True, mat=rim_m)
    for k in range(n_sp):
        a = 2 * math.pi * k / n_sp + (math.pi / 2 if n_sp == 3 else 0.0)
        d = wX * math.cos(a) + wY * math.sin(a)
        if style == "classic":
            prof = [(0.0, 0.04), (0.012, 0.045), (0.016, 0.065), (0.009, 0.2), (0.011, 0.24),
                    (0.017, 0.258), (0.012, 0.28), (0.018, 0.305), (0.013, 0.325), (0.0, 0.336)]
            lathe(mb, hub, d, prof, 6, mat=spoke_m, ref=wZ)
        elif style == "destroyer":
            lathe(mb, hub, d, [(0.0, 0.03), (0.011, 0.035), (0.009, 0.215), (0.0, 0.216)], 8, mat=spoke_m, ref=wZ)
            # knob handle outside the rim
            lathe(mb, hub, d, [(0.0, 0.228), (0.012, 0.232), (0.016, 0.26), (0.018, 0.29), (0.012, 0.3), (0.0, 0.302)],
                  8, mat=BI["black"], ref=wZ)
        else:
            # dished chrome spoke: flat bar from the hub up to the rim
            p0 = hub + d * 0.03 + wZ * 0.035
            p1 = hub + d * 0.215
            pth = [p0 + (p1 - p0) * t for t in np.linspace(0, 1, 6)]
            fr = [(nrm(np.cross(wZ, d)), wZ)] * 6
            sweep(mb, pth, fr, rrect(0.014, 0.004, 0.003, 2), caps=(True, True), mat=spoke_m)
    if style == "classic":
        lathe(mb, hub, wZ, [(0.0, -0.06), (0.022, -0.06), (0.03, -0.05), (0.034, -0.04), (0.05, -0.034),
                            (0.056, -0.012), (0.054, 0.02), (0.042, 0.04), (0.024, 0.05), (0.024, 0.08)], 16, mat=hub_m)
    elif style == "destroyer":
        lathe(mb, hub, wZ, [(0.0, -0.045), (0.03, -0.045), (0.042, -0.03), (0.045, 0.01), (0.035, 0.03),
                            (0.022, 0.04), (0.022, 0.08)], 14, mat=hub_m)
    else:
        lathe(mb, hub, wZ, [(0.0, -0.02), (0.03, -0.02), (0.04, -0.005), (0.045, 0.02), (0.04, 0.04),
                            (0.022, 0.05), (0.022, 0.08)], 16, mat=hub_m)
        lathe(mb, hub + wZ * -0.02, wZ, [(0.0, -0.012), (0.022, -0.01), (0.03, 0.0)], 12, mat=BI["black"])
    tag(mb.to_object("WheelSpin", B_MATS), "WheelSpin")
    PIVOT["WheelSpin"] = (hub, Wn)


def console_profile(hub, floor_y, front_z, top_y=None, aft=0.08):
    """(z, y) outline of a helm console whose sloped face carries the wheel shaft."""
    AX = np.array([0.0, math.sin(-WHEEL_TILT), math.cos(-WHEEL_TILT)])
    FACE_P = hub + AX * 0.15
    fd = np.array([0.0, AX[2], -AX[1]])
    f_top = FACE_P + fd * 0.11
    f_bot = FACE_P - fd * 0.34
    if top_y is None:
        top_y = f_top[1] + 0.02
    prof = [(f_bot[2] - aft, floor_y), (front_z, floor_y), (front_z, top_y), (f_top[2] + 0.06, f_top[1] + 0.035),
            (f_top[2], f_top[1]), (f_bot[2], f_bot[1]), (f_bot[2] - aft, f_bot[1] - 0.06)]
    return prof, AX, FACE_P, fd, f_top, f_bot


def helm_shaft(mb, hub, AX, mat):
    lathe(mb, hub, AX, [(0.0, 0.075), (0.017, 0.075), (0.017, 0.14), (0.046, 0.142), (0.052, 0.148), (0.052, 0.153)],
          12, mat=mat)


def gauge(mb, c, n, r=0.035, bezel="chrome"):
    n = nrm(n)
    lathe(mb, c, n, [(0.0, 0.0), (r + 0.006, 0.0), (r + 0.007, 0.006), (r + 0.004, 0.012), (r, 0.01)], 14, mat=BI[bezel])
    lathe(mb, c, n, [(r, 0.01), (r * 0.8, 0.0085), (0.0, 0.008)], 14, mat=BI["gauge"])
    lathe(mb, c + n * 0.009, n, [(0.0, 0.0), (r * 0.95, 0.0), (r * 0.6, 0.005), (0.0, 0.006)], 14, mat=BI["lens_w"])


def build_prop(pp, radius, blades, mat, hub_r=None, hub_len=None):
    mb = MB(uvw=0.5)
    hub_r = hub_r or radius * 0.24
    hub_len = hub_len or radius * 0.75
    lathe(mb, pp, (0, 0, 1), [(0.0, hub_len * 0.25), (hub_r * 0.85, hub_len * 0.25), (hub_r, 0.0),
                              (hub_r, -hub_len * 0.35), (hub_r * 0.82, -hub_len * 0.7), (hub_r * 0.5, -hub_len * 0.9),
                              (0.0, -hub_len)], 14, mat=mat, ref=np.array([0, 1.0, 0]))
    pitch = radius * 2.0 * 1.1
    r0 = hub_r * 0.95
    for b in range(blades):
        phi0 = 2 * math.pi * b / blades
        nr, nc = 8, 7
        tops, bots = [], []
        for i in range(nr):
            r = r0 + (radius - r0) * (i / (nr - 1))
            q = (r - r0) / (radius - r0)
            chord = (radius * 0.95 / blades * 2.2) * max(1 - q ** 2.4, 0.0) ** 0.5 + radius * 0.12 * (1 - q) + radius * 0.07
            beta = math.atan(pitch / (2 * math.pi * r))
            skew = 0.35 * q * q
            rowt, rowb = [], []
            for j in range(nc):
                c = -1 + 2 * j / (nc - 1)
                arc = c * chord * 0.5
                phi = phi0 + skew + arc * math.cos(beta) / r
                z = -hub_len * 0.3 - arc * math.sin(beta)
                th = (radius * 0.06 * (1 - 0.75 * q)) * math.sqrt(max(1 - c * c, 0.0)) * 0.5
                et = np.array([-math.sin(phi), math.cos(phi), 0.0])
                nn = et * math.sin(beta) + np.array([0, 0, 1.0]) * math.cos(beta)
                p = pp + np.array([r * math.cos(phi), r * math.sin(phi), z])
                if abs(c) < 1 and i < nr - 1:
                    rowt.append(mb.vert(p + nn * th))
                    rowb.append(mb.vert(p - nn * th))
                else:
                    v = mb.vert(p)
                    rowt.append(v)
                    rowb.append(v)
            tops.append(rowt)
            bots.append(rowb)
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
                    fc = sum((mb.v[q_] for q_ in keep), np.zeros(3)) / len(keep)
                    rr_ = fc - pp
                    phi = math.atan2(rr_[1], rr_[0])
                    et = np.array([-math.sin(phi), math.cos(phi), 0.0])
                    beta = math.atan(pitch / (2 * math.pi * max(math.hypot(rr_[0], rr_[1]), 1e-3)))
                    nn = et * math.sin(beta) + np.array([0, 0, 1.0]) * math.cos(beta)
                    uvs = [(jj * 0.02 + (0.3 if sg < 0 else 0.0) + b, ii * 0.02) for (ii, jj) in
                           ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
                    seen, uk = [], []
                    for q_, uv_ in zip(idx, uvs):
                        if q_ not in seen:
                            seen.append(q_)
                            uk.append(uv_)
                    gps = [tuple(mb.v[q_] - pp) for q_ in keep]
                    mb.face(keep, uk, gps, 0.3, mat, nn * sg)
    tag(mb.to_object("Prop", B_MATS), "Prop")
    PIVOT["Prop"] = (np.asarray(pp, float), None)


def build_shaft(mb, pp, hub_len, exit_z, strut_z, shaft_r, mat_shaft, mat_strut, legs=2):
    """Shaft from the prop hub forward/up into the hull at exit_z; V strut at strut_z."""
    y_exit = keel_y(exit_z) + 0.02
    p_exit = np.array([pp[0], y_exit, exit_z])
    p_hub = np.array(pp) + np.array([0.0, 0.0, hub_len * 0.25])
    tube(mb, [p_hub, p_exit], shaft_r, 10, mat_shaft, caps=(False, False), w=0.4)
    # shaft log fairing at the hull
    d = nrm(p_exit - p_hub)
    lathe(mb, p_exit - d * 0.12, d, [(0.0, -0.06), (shaft_r * 1.6, -0.03), (shaft_r * 2.2, 0.06), (shaft_r * 2.6, 0.16),
                                     (shaft_r * 2.4, 0.2)], 10, mat=mat_strut, w=0.4)
    t = (strut_z - p_hub[2]) / (p_exit[2] - p_hub[2])
    pc = p_hub + (p_exit - p_hub) * t
    lathe(mb, pc - d * 0.07, d, [(0.0, -0.01), (shaft_r * 2.0, 0.0), (shaft_r * 2.4, 0.02), (shaft_r * 2.4, 0.12),
                                 (shaft_r * 2.0, 0.14), (0.0, 0.15)], 10, mat=mat_strut, w=0.4)
    for sgn in ((-1, 1) if legs == 2 else (0,)):
        top = np.array([pc[0] + sgn * 0.16 * SX, 0.0, pc[2]])
        # find the hull bottom height at that x
        sec = section(pc[2])
        ys = [sec.point(s)[1] for s in np.linspace(0, 1, 200)]
        xs = [sec.point(s)[0] for s in np.linspace(0, 1, 200)]
        top[1] = float(np.interp(abs(top[0]), xs, ys)) + 0.02
        pth = [pc + np.array([sgn * 0.02, 0.0, 0.0]), top]
        fr = [(np.array([0, 0, 1.0]), nrm(np.cross(np.array([0, 0, 1.0]), pth[1] - pth[0])))] * 2
        foil_p = [(0.045 * math.cos(2 * math.pi * k / 10), 0.011 * math.sin(2 * math.pi * k / 10)) for k in range(10)]
        sweep(mb, pth, fr, foil_p, caps=(False, False), mat=mat_strut, w=0.4)


def build_rudder(rp, chord, height, thick, mat, part="Rudder"):
    """Balanced spade rudder; rp = point on the stock axis at the hull bottom."""
    mb = MB(uvw=0.45)
    rp = np.asarray(rp, float)
    # stock up into the hull
    lathe(mb, rp + np.array([0, -0.06, 0]), (0, 1, 0), [(0.0, 0.0), (thick * 0.45, 0.0), (thick * 0.45, 0.22),
                                                       (0.0, 0.221)], 10, mat=mat)
    lathe(mb, rp + np.array([0, -0.02, 0]), (0, 1, 0), [(0.0, -0.02), (thick * 1.2, -0.02), (thick * 1.2, 0.0),
                                                       (0.0, 0.001)], 12, mat=mat)
    rings = []
    ny = 7
    for i in range(ny):
        t = i / (ny - 1)
        y = rp[1] - 0.04 - height * t
        c = chord * (1.0 - 0.18 * t)
        zf = rp[2] + c * 0.24 - 0.03 * t
        zb = rp[2] - c * 0.76 + 0.02 * t
        ring = []
        for k in range(14):
            a = 2 * math.pi * k / 14
            u = 0.5 - 0.5 * math.cos(a)
            th = thick * 2.4 * math.sqrt(max(u, 0.0)) * (1 - u) ** 1.1 * 0.55 + 0.0015
            x = th * (1 if math.sin(a) >= 0 else -1)
            ring.append((x, y, zf - (zf - zb) * u))
        rings.append(ring)
    vid = [[mb.vert(np.array(p) + np.array([rp[0], 0, 0])) for p in r] for r in rings]
    cen = [np.mean([np.array(p) for p in r], axis=0) + np.array([rp[0], 0, 0]) for r in rings]
    for i in range(ny - 1):
        for k in range(14):
            k2 = (k + 1) % 14
            idx = [vid[i][k], vid[i][k2], vid[i + 1][k2], vid[i + 1][k]]
            fc = sum((mb.v[q] for q in idx), np.zeros(3)) / 4
            uvs = [(k * 0.04, i * 0.08), ((k + 1) * 0.04, i * 0.08), ((k + 1) * 0.04, (i + 1) * 0.08), (k * 0.04, (i + 1) * 0.08)]
            gps = [tuple(mb.v[q] - rp) for q in idx]
            mb.face(idx, uvs, gps, 0.4, mat, fc - (cen[i] + cen[i + 1]) * 0.5)
    for i, sgn in ((0, 1.0), (ny - 1, -1.0)):
        c = mb.vert(cen[i])
        for k in range(14):
            k2 = (k + 1) % 14
            idx = [c, vid[i][k], vid[i][k2]]
            mb.face(idx, [(0.5, 0.5), (0.5 + k * 0.01, 0.6), (0.5 + k2 * 0.01, 0.6)], [tuple(mb.v[q] - rp) for q in idx],
                    0.4, mat, np.array([0, sgn, 0]))
    tag(mb.to_object(part, B_MATS), part)
    PIVOT[part] = (rp, None)


def horn_cleat(mb, o, along, up, length=0.15, mat=None, r=0.0085):
    along = nrm(along)
    up = nrm(up)
    side = np.cross(up, along)
    pth, fr = [], []
    for k in range(9):
        u = (k / 8.0 - 0.5) * length
        h = length * 0.21 - 0.5 * (2 * u / length) ** 2 * length * 0.08
        pth.append(o + along * u + up * h)
        tt = nrm(along + up * (-(2 * u / length) * 0.16))
        fr.append((side, nrm(up - tt * np.dot(up, tt))))

    def sc(i):
        f = 1.0 - 0.45 * abs(i / 8.0 - 0.5) * 2
        return (f, f)
    sweep(mb, pth, fr, circle(r * length / 0.15, 8), caps=(True, True), mat=mat, scale_fn=sc)
    for sgn in (-1, 1):
        lathe(mb, o + along * sgn * length * 0.2, up, [(0.0, -0.002), (0.016 * length / 0.15, -0.002),
                                                     (0.016 * length / 0.15, 0.004), (0.009 * length / 0.15, 0.01),
                                                     (0.008 * length / 0.15, length * 0.19), (0.0, length * 0.2)], 8, mat=mat)


def bollard_pair(mb, base, along, r=0.05, h=0.2, gap=0.26, mat=None, plate=True):
    along = nrm(along)
    side = np.cross(np.array([0, 1.0, 0]), along)
    if plate:
        bm = box_bm(gap + r * 3.0, r * 2.8, 0.02, 0.006)
        ob = bm_to_object(bm, "bplate", B_MATS, local_to_godot=frame_m(base + np.array([0, 0.01, 0]), along, side),
                          mat=mat, uvw=0.8)
        tag(ob)
    for sgn in (-1, 1):
        c = base + along * sgn * gap * 0.5
        lathe(mb, c, (0, 1, 0), [(0.0, 0.0), (r * 1.25, 0.0), (r, 0.05), (r * 0.94, h * 0.78),
                                 (r * 1.35, h * 0.88), (r * 1.3, h), (0.0, h + 0.004)], 10, mat=mat)


def mushroom_vent(mb, base, r=0.06, h=0.22, mat=None):
    lathe(mb, base, (0, 1, 0), [(0.0, 0.0), (r * 1.6, 0.0), (r * 0.62, 0.02), (r * 0.6, h * 0.72),
                                (r * 1.5, h * 0.78), (r * 1.55, h * 0.86), (r * 1.2, h * 0.97), (0.0, h)], 12, mat=mat)


def life_ring(pos, normal, R=0.3, r=0.055, holder=None):
    mb = MB(uvw=0.8)
    n = nrm(normal)
    ref = np.array([0, 1.0, 0]) if abs(n[1]) < 0.9 else np.array([1.0, 0, 0])
    e1 = nrm(ref - n * np.dot(ref, n))
    e2 = np.cross(n, e1)
    path, frames = [], []
    for k in range(20):
        a = 2 * math.pi * k / 20
        rad = e1 * math.cos(a) + e2 * math.sin(a)
        path.append(pos + rad * R)
        frames.append((rad, n))
    prof = [(r * 1.05 * math.cos(2 * math.pi * k / 7), r * 0.85 * math.sin(2 * math.pi * k / 7)) for k in range(7)]
    sweep(mb, path, frames, prof, closed_path=True, mat=BI["lifering"], gofs=np.zeros(3))
    # grab line in 4 festoons
    for q in range(4):
        pts = []
        for k in range(5):
            a = 2 * math.pi * (q + k / 4.0) / 4
            rad = e1 * math.cos(a) + e2 * math.sin(a)
            sag = math.sin(math.pi * k / 4.0) * 0.035
            pts.append(pos + rad * (R + r * 1.0 + sag) + n * r * 0.2)
        tube(mb, pts, 0.006, 5, BI["rope"], caps=(True, True), up=n)
    return mb


def rope_coil(mb, cc, R=0.14, turns=4.0, rope_r=0.011, seg=13, mat=None, tail=None):
    pts = []
    nseg = int(turns * seg)
    for k in range(nseg + 1):
        a = 2 * math.pi * k / seg
        lap = k / float(seg)
        rr = R - 0.005 * lap + 0.007 * math.sin(a * 2 + lap)
        yy = rope_r + 0.004 * math.sin(a + 0.7 * lap) + (rope_r * 1.2 if lap > turns - 1 else 0.0) * smoothstep(turns - 1, turns - 0.4, lap)
        pts.append(cc + np.array([math.cos(a) * rr * 1.06, yy, math.sin(a) * rr * 0.94]))
    if tail is not None:
        last = pts[-1]
        for f in np.linspace(0.1, 1.0, 8):
            pts.append(last + (tail - last) * f + np.array([0, 0.05 * math.sin(math.pi * f), 0]))
    tube(mb, pts, rope_r, 5, mat, caps=(True, True))


def fender(mb, top, bot, r=0.07, mat=None, rope_to=None):
    ax = top - bot
    ln = np.linalg.norm(ax)
    ax = ax / ln
    prof = [(0.0, -0.005), (r * 0.33, -0.004), (r * 0.68, r * 0.18), (r * 0.88, r * 0.53), (r, r * 1.05), (r * 1.01, ln * 0.5),
            (r, ln - r * 1.05), (r * 0.88, ln - r * 0.53), (r * 0.68, ln - r * 0.18), (r * 0.33, ln + 0.004), (0.0, ln + 0.005)]
    lathe(mb, bot, ax, prof, 14, mat=mat)
    lathe(mb, top + ax * 0.005, ax, [(0.0, 0.0), (0.012, 0.0), (0.01, 0.022), (0.0, 0.024)], 8, mat=mat)
    if rope_to is not None:
        pts = chaikin([top + ax * 0.02] + list(rope_to), 2)
        tube(mb, pts, 0.005, 6, BI["rope"])


def searchlight(mb, base, aim=(0, 0, 1), r=0.11, mat=None, lens="lens_w"):
    """Pedestal + yoke + drum; returns the lens centre."""
    aim = nrm(aim)
    lathe(mb, base, (0, 1, 0), [(0.0, 0.0), (0.07, 0.0), (0.07, 0.015), (0.03, 0.03), (0.028, 0.14), (0.05, 0.15),
                                (0.05, 0.165), (0.0, 0.166)], 12, mat=mat)
    c = base + np.array([0, 0.165 + r + 0.03, 0])
    side = nrm(np.cross(np.array([0, 1.0, 0]), aim))
    for sgn in (-1, 1):
        pth = [base + np.array([0, 0.165, 0]) + side * sgn * 0.04, base + np.array([0, 0.18, 0]) + side * sgn * (r + 0.025),
               c + side * sgn * (r + 0.025)]
        tube(mb, pth, 0.012, 6, mat, caps=(True, True))
        lathe(mb, c + side * sgn * (r + 0.03), side * sgn, [(0.0, -0.02), (0.022, -0.02), (0.022, 0.0), (0.0, 0.001)], 10, mat=mat)
    lathe(mb, c - aim * r * 1.1, aim, [(0.0, -0.02), (r * 0.5, -0.02), (r * 0.85, 0.02), (r, 0.12), (r, r * 2.0),
                                       (r * 1.08, r * 2.0), (r * 1.08, r * 2.0 + 0.03), (r * 0.98, r * 2.0 + 0.032)], 16, mat=mat)
    lathe(mb, c - aim * r * 1.1, aim, [(r * 0.98, r * 2.0 + 0.032), (r * 0.6, r * 2.0 + 0.04), (0.0, r * 2.0 + 0.042)], 16,
          mat=BI[lens])
    # handle at the back
    tube(mb, [c - aim * r * 1.1 + np.array([0, 0.03, 0]), c - aim * (r * 1.1 + 0.1) + np.array([0, 0.03, 0]),
              c - aim * (r * 1.1 + 0.13) - np.array([0, 0.03, 0])], 0.008, 6, BI["black"])
    return c + aim * (r * 0.95)


def nav_light(mb, pos, facing, lens, housing):
    f = nrm(facing)
    side = nrm(np.cross(np.array([0, 1.0, 0]), f))
    bm = box_bm(0.1, 0.11, 0.08, 0.008)
    ob = bm_to_object(bm, "navbox", B_MATS, local_to_godot=frame_m(pos, side, np.array([0, 1.0, 0])), mat=BI[housing])
    tag(ob)
    lathe(mb, pos + f * 0.035, f, [(0.0, 0.0), (0.035, 0.0), (0.038, 0.01), (0.03, 0.022), (0.0, 0.026)], 10, mat=BI[lens])


def stanchion_rail(mb, pts_rail, posts, r_rail=0.019, r_post=0.016, mat=None, post_base=True):
    tube(mb, chaikin(pts_rail, 1), r_rail, 7, mat)
    for (top, bot) in posts:
        tube(mb, [bot, top], r_post, 6, mat, caps=(False, False))
        if post_base:
            lathe(mb, bot, (0, 1, 0), [(r_post * 2.6, 0.0), (r_post * 2.3, 0.012), (r_post * 1.2, 0.06)], 7, mat=mat)


def jerrycan(center, yaw, mat):
    xd = np.array([math.cos(yaw), 0, math.sin(yaw)])
    bm = box_bm(0.34, 0.47, 0.165, 0.02)
    for v in bm.verts:
        # X-pattern press
        if abs(v.co.z) > 0.07 and abs(v.co.x) < 0.12 and abs(v.co.y) < 0.18:
            v.co.z *= 0.95
    ob = bm_to_object(bm, "jerry", B_MATS, local_to_godot=frame_m(center + np.array([0, 0.235, 0]), xd, np.array([0, 1.0, 0])),
                      mat=BI[mat])
    tag(ob)
    mb = MB()
    top = center + np.array([0, 0.47, 0])
    for k in range(3):
        o = top + xd * (-0.1 + 0.06 * k)
        tube(mb, [o + np.array([0, -0.005, -0.03]), o + np.array([0, 0.03, -0.03]), o + np.array([0, 0.03, 0.03]),
                  o + np.array([0, -0.005, 0.03])], 0.009, 6, BI[mat])
    lathe(mb, top + xd * 0.12 + np.array([0, -0.02, 0]), (0.5, 1, 0), [(0.0, 0.0), (0.025, 0.0), (0.025, 0.04), (0.0, 0.041)],
          10, mat=BI["black"])
    tag(mb.to_object("jerry_h", B_MATS))


def bolts_line(mb, p0, p1, n, normal, r=0.008, mat=None):
    for k in range(n):
        c = p0 + (p1 - p0) * (k + 0.5) / n
        lathe(mb, c, normal, [(r, 0.0), (r * 0.75, r * 0.55), (0.0, r * 0.7)], 5, mat=mat)


def windlass_anchor(base_z, mat_body, mat_metal, chain_end):
    """Small capstan windlass on the foredeck, chain to the bow roller, anchor hung on the roller."""
    mb = MB()
    dy = DECK_TOP(base_z)
    base = np.array([0.0, dy, base_z])
    bm = box_bm(0.34, 0.24, 0.16, 0.02)
    tag(bm_to_object(bm, "windlass", B_MATS, local_to_godot=frame_m(base + np.array([0, 0.08, 0]), (1, 0, 0), (0, 1, 0)),
                     mat=BI[mat_body]))
    lathe(mb, base + np.array([0, 0.16, 0]), (0, 1, 0), [(0.0, 0.0), (0.09, 0.0), (0.07, 0.02), (0.06, 0.1), (0.085, 0.12),
                                                         (0.085, 0.14), (0.0, 0.145)], 14, mat=BI[mat_metal])
    lathe(mb, base + np.array([0.17, 0.08, 0]), (1, 0, 0), [(0.0, 0.0), (0.07, 0.0), (0.07, 0.05), (0.03, 0.06), (0.0, 0.061)],
          12, mat=BI[mat_metal])
    # chain: links along a sagging line
    start = base + np.array([0.18, 0.1, 0.0])
    end = np.asarray(chain_end, float)
    n = int(np.linalg.norm(end - start) / 0.065)
    for k in range(n):
        t = (k + 0.5) / n
        c = start + (end - start) * t + np.array([0, -0.04 * math.sin(math.pi * t), 0])
        d = nrm(end - start)
        rot = (k % 2) * math.pi / 2
        side = nrm(np.cross(d, np.array([0, 1.0, 0])))
        up = np.cross(side, d)
        nn = side * math.cos(rot) + up * math.sin(rot)
        e1 = d
        e2 = np.cross(nn, e1)
        pth, fr = [], []
        for j in range(6):
            a = 2 * math.pi * j / 6
            pth.append(c + e1 * math.cos(a) * 0.03 + e2 * math.sin(a) * 0.016)
            rad = nrm(e1 * math.cos(a) / 0.03 + e2 * math.sin(a) / 0.016)
            fr.append((rad, nn))
        sweep(mb, pth, fr, circle(0.006, 4), closed_path=True, mat=BI[mat_metal])
    tag(mb.to_object("windlass_parts", B_MATS))
    return end


def anchor(mb, crown, shank_dir, flukes_dir, size, mat):
    """Stockless (Hall) anchor: shank + crown + two flukes."""
    sd = nrm(shank_dir)
    fd = nrm(flukes_dir)
    side = nrm(np.cross(sd, fd))
    top = crown + sd * size
    bm = box_bm(size, size * 0.12, size * 0.08, 0.008)
    ob = bm_to_object(bm, "shank", B_MATS, local_to_godot=frame_m((crown + top) * 0.5, sd, side), mat=mat)
    tag(ob)
    lathe(mb, top, sd, [(0.0, -0.01), (size * 0.09, -0.01), (size * 0.1, size * 0.05), (size * 0.06, size * 0.12),
                        (0.0, size * 0.13)], 10, mat=mat)
    for sgn in (-1, 1):
        bm = box_bm(size * 0.55, size * 0.3, size * 0.06, 0.008)
        for v in bm.verts:
            t = (v.co.x + size * 0.275) / (size * 0.55)
            v.co.y *= 1.0 - 0.6 * t
        d = nrm(sd * 0.75 + side * sgn * 0.35 + fd * 0.55)
        ob = bm_to_object(bm, "fluke", B_MATS, local_to_godot=frame_m(crown + d * size * 0.27, d, fd), mat=mat)
        tag(ob)
    bm = box_bm(size * 0.5, size * 0.2, size * 0.18, 0.01)
    tag(bm_to_object(bm, "crown", B_MATS, local_to_godot=frame_m(crown, side, sd), mat=mat))


# ================================================================ steel hulls (dogue, vigie)
def steel_hull(bul, camber, beads, rub=None, fender_band=False):
    global DECK_Y, DECK_TOP, DECK_EDGE
    T_B = 0.008

    def DECK_Y(z):
        return sheer_y(z) - bul

    def DECK_EDGE(z):
        x = hull_x_at_y(z, DECK_Y(z), -T_B)
        return max((x or 0.02) - 0.002, 0.02)

    def DECK_TOP(z, x=0.0):
        e = DECK_EDGE(z)
        return DECK_Y(z) + camber * (1.0 - min((x / e) ** 2, 1.0))

    log("steel hull skin")
    mb = MB()
    build_skin(mb, AI["hull"], beads=beads, ncol=26)
    build_bow_cap(mb, AI["hull"])
    build_keel_stem(mb, AI["hull"], width=0.03, depth=0.038, w=0.6)
    parts_a.append(mb.to_object("skin", A_MATS))

    mb = MB()
    zb0, zb1 = STERN_Z + 0.02, BOW_Z - 0.012
    build_inner(mb, AI["bulwark"], lambda z: DECK_Y(z) - 0.03, zb0, zb1, -T_B, ncol=4)
    zs = [zb0] + [z for z in ZS if zb0 < z < zb1] + [zb1]
    deck_slab(mb, zs, DECK_Y, DECK_EDGE, 0.035, AI["deck"], ncol=7, camber=camber, w=0.85, bottom=False)
    # cap rail on the bulwark top
    pts, frames = [], []
    for z in [STERN_Z + 0.002] + [z for z in ZS if STERN_Z + 0.002 < z < BOW_Z - 0.005] + [BOW_Z - 0.005]:
        pts.append(env(z, 1.0))
        frames.append((outward_h(z), np.array([0.0, 1.0, 0.0])))
    cap = [(-T_B - 0.062, -0.012), (-T_B - 0.062, 0.006), (-T_B - 0.055, 0.013), (0.006, 0.013), (0.013, 0.006),
           (0.013, -0.012), (0.004, -0.016)]
    sweep(mb, pts, frames, cap, caps=(True, True), mat=AI["bulwark"], mirror=1, w=0.8)
    parts_a.append(mb.to_object("bulwark", A_MATS))
    # breasthook plate closing the bow between the bulwarks, and the transom
    yb = DECK_Y(BOW_Z - 0.03)
    xw = (hull_x_at_y(BOW_Z - 0.03, sheer_y(BOW_Z - 0.03), -T_B) or 0.1)
    slabA("breast", [(-xw, yb), (xw, yb), (xw, sheer_y(BOW_Z) + 0.005), (-xw, sheer_y(BOW_Z) + 0.005)], 0.02,
          Matrix(((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, BOW_Z - 0.045), (0, 0, 0, 1))), "bulwark", 0.004)
    bow_top_plate(AI["bulwark"], sheer_y(BOW_Z) + 0.013, protrude=0.035, back=0.12, thick=0.025)
    build_transom("hull", "bulwark", thick=0.03, off=0.006)
    # transom cap rail
    ts = sheer_y(STERN_Z)
    xh = half_width(STERN_Z)
    pth = [np.array([x, ts + 0.03 * (1 - (x / (xh + 0.01)) ** 2) + 0.004, STERN_Z + 0.012]) for x in np.linspace(-xh - 0.004, xh + 0.004, 13)]
    fr = [(np.array([0, 0, -1.0]), np.array([0, 1.0, 0]))] * len(pth)
    mb = MB()
    sweep(mb, pth, fr, [(-0.045, -0.012), (-0.045, 0.008), (-0.038, 0.014), (0.014, 0.014), (0.02, 0.008), (0.02, -0.012)],
          caps=(True, True), mat=AI["bulwark"], w=0.8)
    if rub is not None:
        # steel half-round rubbing strake
        pts, frames = sheer_path(STERN_Z + 0.02, BOW_Z - 0.05, sn_off=rub)
        prof = [(-0.018, 0.0), (-0.016, 0.008), (-0.009, 0.015), (0.0, 0.018), (0.009, 0.015), (0.016, 0.008), (0.018, 0.0)]
        sweep(mb, pts, frames, prof, closed_prof=False, caps=(True, True), mat=AI["bulwark"], mirror=1, w=0.6)
    parts_a.append(mb.to_object("transom_cap", A_MATS))
    if fender_band:
        mb = MB(uvw=0.6)
        pts, frames = sheer_path(STERN_Z + 0.03, BOW_Z - 0.03, sn_off=0.085)
        prof = [(-0.06, 0.0), (-0.058, 0.016), (-0.05, 0.028), (-0.03, 0.036), (0.0, 0.038), (0.03, 0.036), (0.05, 0.028),
                (0.058, 0.016), (0.06, 0.0)]
        sweep(mb, pts, frames, prof, closed_prof=False, caps=(True, True), mat=BI["fender"], mirror=1)
        # across the transom
        sec = section(STERN_Z)
        sn0 = 1.0 - 0.085 / sec.L
        p0 = sec.point(sn0, 0.006)
        pth = [np.array([x, p0[1], STERN_Z - 0.006]) for x in np.linspace(p0[0], -p0[0], 11)]
        fr = [(np.array([0, 1.0, 0]), np.array([0, 0, -1.0]))] * len(pth)
        sweep(mb, pth, fr, prof, closed_prof=False, caps=(True, True), mat=BI["fender"])
        tag(mb.to_object("fender_band", B_MATS))
    return T_B


def hull_text(body, size, z_center, y_center, mat, side_both=True, depth=0.004, spacing=1.1):
    """Painted letters laid on the hull skin (both sides, reading correctly), set A."""
    verts, faces = text_mesh(body, size, spacing=spacing)
    mb = MB(uvw=1.0)
    for sgn in ((1, -1) if side_both else (1,)):
        base = len(mb.v)
        for (lx, ly, lz) in verts:
            # port side (+x) reads bow->right when seen from outside: local x points -z
            z = z_center - lx * sgn
            y = y_center + ly
            sec = section(z)
            sn = sec.s_at_y(y) or 0.5
            p = sec.point(sn, depth)
            p[0] *= sgn
            mb.vert(p)
        for f in faces:
            idx = [base + i for i in f]
            pts = [mb.v[i] for i in idx]
            uvs = [(verts[i][0] + (3.0 if sgn < 0 else 0.0), verts[i][1]) for i in f]
            gps = [(verts[i][0], verts[i][1], 0.0) for i in f]
            mb.face(idx, uvs, gps, 0.5, mat, np.array([sgn * 1.0, 0, 0]))
    parts_a.append(mb.to_object("letters", A_MATS))


def transom_text(body, size, y_center, mat, setname="A", depth=0.004, spacing=1.05):
    verts, faces = text_mesh(body, size, spacing=spacing)
    mb = MB()
    z = STERN_Z - 0.006 - depth
    for (lx, ly, lz) in verts:
        mb.vert((-lx, y_center + ly, z))
    for f in faces:
        mb.face(f, [(verts[i][0], verts[i][1]) for i in f], [(verts[i][0], verts[i][1], 0.0) for i in f], 0.5,
                mat, np.array([0, 0, -1.0]))
    if setname == "A":
        parts_a.append(mb.to_object("tletters", A_MATS))
    else:
        tag(mb.to_object("tletters", B_MATS))


# ================================================================ LE DOGUE
def build_dogue():
    T_B = steel_hull(0.5, 0.04, beads=(0.42, 0.7), fender_band=True)
    HZ = -0.9
    HY = DECK_TOP(HZ)
    HS = np.array([0.0, HY, HZ])
    HUB = HS + np.array([0.0, 1.18, 0.46])
    EMPTIES["HelmStand"] = (HS, None)
    log("dogue deck gear")
    # ---- console (steel) with instruments
    front_z = HUB[2] + 0.5
    prof, AX, FACE_P, fd, f_top, f_bot = console_profile(HUB, HY - 0.01, front_z)
    slabB("console", [(z, y) for (z, y) in prof], 0.62,
          Matrix(((0, 0, 1, -0.31), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1))), "grey", 0.012, uvw=1.3)
    mb = MB(uvw=1.4)
    helm_shaft(mb, HUB, AX, BI["steel"])
    top_y = prof[2][1]
    tz = (front_z + f_top[2] + 0.06) * 0.5
    ty = (top_y + f_top[1] + 0.035) * 0.5
    tn = nrm(np.array([0.0, 1.0, 0.0]))
    # compass binnacle
    lathe(mb, np.array([0.0, ty, tz]), (0, 1, 0), [(0.0, 0.0), (0.085, 0.0), (0.088, 0.01), (0.08, 0.04), (0.072, 0.045)],
          16, mat=BI["black"])
    lathe(mb, np.array([0.0, ty, tz]), (0, 1, 0), [(0.072, 0.045), (0.066, 0.065), (0.048, 0.085), (0.024, 0.095), (0.0, 0.098)],
          16, mat=BI["lens_w"])
    for sx_ in (-0.2, 0.2):
        gauge(mb, FACE_P + np.array([sx_, 0.0, 0.0]) + fd * 0.02 - AX * 0.002, -AX, 0.04, "black")
    gauge(mb, FACE_P + np.array([0.2, 0.0, 0.0]) - fd * 0.2 - AX * 0.002, -AX, 0.03, "black")
    gauge(mb, FACE_P + np.array([-0.2, 0.0, 0.0]) - fd * 0.2 - AX * 0.002, -AX, 0.03, "black")
    # throttle / gear levers on the starboard side
    tb = np.array([-0.31, HUB[1] - 0.12, HUB[2] + 0.25])
    lathe(mb, tb, (-1, 0, 0), [(0.0, 0.0), (0.06, 0.0), (0.06, 0.03), (0.045, 0.04), (0.0, 0.041)], 12, mat=BI["black"])
    for k, dz in enumerate((-0.02, 0.025)):
        d = nrm(np.array([-0.1, 0.95, -0.35 + 0.2 * k]))
        o = tb + np.array([-0.035, 0, dz])
        lathe(mb, o, d, [(0.0, 0.0), (0.009, 0.0), (0.007, 0.16), (0.0, 0.161)], 8, mat=BI["steel"])
        lathe(mb, o + d * 0.16, d, [(0.0, -0.01), (0.018, -0.006), (0.022, 0.012), (0.016, 0.03), (0.0, 0.034)], 10,
              mat=BI["red"] if k == 0 else BI["black"])
    tag(mb.to_object("console_parts", B_MATS))
    # radio box on the console top, port side
    boxB("radio", np.array([0.2, top_y + 0.06, front_z - 0.12]), (0.2, 0.11, 0.18), mat="black", bevel=0.01)
    # ---- roof on four posts
    zf_post = front_z + 0.16
    za_post = HZ - 0.85
    roof_y = HY + 2.12
    PX = 0.86
    mb = MB(uvw=0.8)
    for (px, pz) in ((PX, zf_post), (-PX, zf_post), (PX, za_post), (-PX, za_post)):
        y0 = DECK_TOP(pz, px)
        boxB("post", np.array([px, (y0 + roof_y) * 0.5, pz]), (0.07, roof_y - y0 + 0.02, 0.07), mat="paint", bevel=0.01)
        boxB("postfoot", np.array([px, y0 + 0.01, pz]), (0.16, 0.02, 0.16), mat="paint", bevel=0.004)
    # roof plate with a raised lip
    rz0, rz1 = za_post - 0.12, zf_post + 0.12
    rx = PX + 0.11
    poly = rrect(rx, (rz1 - rz0) * 0.5, 0.08, 3)
    slabB("roof", poly, 0.035, Matrix(((1, 0, 0, 0), (0, 0, 1, roof_y), (0, -1, 0, (rz0 + rz1) * 0.5), (0, 0, 0, 1))),
          "paint", 0.008, crown=lambda x, y: 0.03 * (1 - (x / rx) ** 2))
    lip_pts = []
    for (a, d) in poly + [poly[0]]:
        lip_pts.append(np.array([a, roof_y + 0.036 + 0.03 * (1 - (a / rx) ** 2), (rz0 + rz1) * 0.5 - d]))
    tube(mb, lip_pts, 0.014, 6, BI["paint"], caps=(False, False))
    # beams under the roof
    for pz in (zf_post, za_post):
        boxB("beam", np.array([0.0, roof_y - 0.04, pz]), (2 * PX + 0.07, 0.08, 0.06), mat="paint", bevel=0.008)
    for px in (PX, -PX):
        boxB("rail", np.array([px, roof_y - 0.04, (zf_post + za_post) * 0.5]), (0.06, 0.08, zf_post - za_post), mat="paint", bevel=0.008)
    # grab rail under the roof (handhold) along both sides
    for px in (0.55, -0.55):
        pth = [np.array([px, roof_y - 0.01, za_post + 0.15]), np.array([px, roof_y - 0.08, za_post + 0.2]),
               np.array([px, roof_y - 0.08, zf_post - 0.2]), np.array([px, roof_y - 0.01, zf_post - 0.15])]
        tube(mb, pth, 0.014, 6, BI["steel"])
    # low windscreen: steel frame + 3 panes
    ws_z = zf_post - 0.04
    ws_b = HY + 1.12
    ws_t = HY + 1.52
    lean = 0.12
    for px in (-PX, -0.29, 0.29, PX):
        pth = [np.array([px * 0.98, ws_b, ws_z]), np.array([px * 0.98, ws_t, ws_z - lean])]
        tube(mb, pth, 0.016, 6, BI["paint"], caps=(True, True))
    for yy, zz in ((ws_b, ws_z), (ws_t, ws_z - lean)):
        tube(mb, [np.array([-PX, yy, zz]), np.array([PX, yy, zz])], 0.018, 6, BI["paint"], caps=(True, True))
    for (xa, xb) in ((-PX + 0.02, -0.3), (-0.28, 0.28), (0.3, PX - 0.02)):
        q = [np.array([xa, ws_b + 0.01, ws_z - 0.003]), np.array([xb, ws_b + 0.01, ws_z - 0.003]),
             np.array([xb, ws_t - 0.01, ws_z - lean + 0.003]), np.array([xa, ws_t - 0.01, ws_z - lean + 0.003])]
        ids = [GLASS.vert(p) for p in q]
        GLASS.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0, 0)] * 4, 0.5, 0, np.array([0, 0.3, 1.0]))
        ids = [GLASS.vert(p - np.array([0, 0, 0.004])) for p in q]
        GLASS.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0, 0)] * 4, 0.5, 0, np.array([0, -0.3, -1.0]))
    # guard rails between the posts (waist height) on both sides and across the front
    for sgn in (1, -1):
        for hh in (0.55, 1.0):
            tube(mb, [np.array([sgn * PX, HY + hh, za_post]), np.array([sgn * PX, HY + hh, zf_post])], 0.016, 6, BI["steel"],
                 caps=(False, False))
    for side in (1, -1):
        tube(mb, [np.array([side * PX, HY + 0.6, zf_post]), np.array([side * 0.33, HY + 0.6, zf_post])], 0.016, 6, BI["steel"],
             caps=(False, True))
    # searchlight on the roof front, mast with masthead light, horn and whip aft
    sl = searchlight(mb, np.array([0.45, roof_y + 0.05, rz1 - 0.2]), (0, 0, 1), 0.1, BI["black"])
    EMPTIES["Searchlight"] = (sl, None)
    mz = za_post + 0.05
    mtop = roof_y + 0.95
    lathe(mb, np.array([0.0, roof_y + 0.04, mz]), (0, 1, 0), [(0.0, 0.0), (0.06, 0.0), (0.06, 0.02), (0.035, 0.04), (0.03, 0.3),
                                                               (0.022, mtop - roof_y - 0.1), (0.0, mtop - roof_y - 0.09)], 10, mat=BI["paint"])
    tube(mb, [np.array([-0.32, mtop - 0.25, mz]), np.array([0.32, mtop - 0.25, mz])], 0.014, 6, BI["paint"])
    lathe(mb, np.array([0.0, mtop - 0.05, mz]), (0, 1, 0), [(0.0, -0.06), (0.04, -0.06), (0.045, -0.04), (0.045, 0.0),
                                                           (0.05, 0.005), (0.05, 0.015), (0.0, 0.016)], 12, mat=BI["black"])
    lathe(mb, np.array([0.0, mtop - 0.2, mz]), (0, 1, 0), [(0.035, 0.08), (0.042, 0.1), (0.042, 0.13), (0.034, 0.15)], 12,
          mat=BI["lens_w"])
    EMPTIES["LanternLight"] = (np.array([0.0, mtop - 0.08, mz]), None)
    for sgn, lens in ((1, "lens_r"), (-1, "lens_g")):
        nav_light(mb, np.array([sgn * 0.3, mtop - 0.19, mz + 0.02]), (sgn * 0.6, 0, 0.8), lens, "black")
    tube(mb, [np.array([0.3, mtop - 0.24, mz]), np.array([0.32, mtop + 0.9, mz - 0.05])], 0.006, 5, BI["black"])
    lathe(mb, np.array([-0.25, mtop - 0.2, mz + 0.02]), (0, 0, 1), [(0.0, -0.08), (0.025, -0.08), (0.03, 0.05), (0.08, 0.13),
                                                                    (0.075, 0.14), (0.0, 0.1)], 12, mat=BI["steel"])
    # exhaust stack behind the wheelhouse
    ex = np.array([0.62, DECK_TOP(za_post - 0.32, 0.62), za_post - 0.32])
    sh_top = roof_y + 0.5
    lathe(mb, ex, (0, 1, 0), [(0.0, 0.0), (0.13, 0.0), (0.13, 0.015), (0.085, 0.03), (0.08, 0.12), (0.075, sh_top - ex[1] - 0.25)],
          12, mat=BI["paint"])
    lathe(mb, ex, (0, 1, 0), [(0.075, sh_top - ex[1] - 0.25), (0.085, sh_top - ex[1] - 0.24), (0.085, sh_top - ex[1] - 0.22),
                              (0.075, sh_top - ex[1] - 0.21), (0.075, sh_top - ex[1]), (0.062, sh_top - ex[1]),
                              (0.062, sh_top - ex[1] - 0.15)], 12, mat=BI["black"])
    flap_c = np.array([ex[0], sh_top + 0.012, ex[2]])
    boxB("flap", flap_c + np.array([0, 0.02, 0.03]), (0.16, 0.012, 0.15), xdir=(1, 0, 0), ydir=(0, 0.95, -0.3), mat="black", bevel=0.003)
    for k in range(3):
        tube(mb, [np.array([PX - 0.03, ex[1] + 0.5 + k * 0.55, za_post]), np.array([ex[0] + 0.07, ex[1] + 0.5 + k * 0.55, ex[2] + 0.06])],
             0.012, 6, BI["steel"])
    EMPTIES["Exhaust"] = (np.array([ex[0], sh_top + 0.02, ex[2]]), None)
    tag(mb.to_object("wheelhouse_parts", B_MATS))
    # life ring on the aft port post, fire extinguisher on the starboard post
    lr = life_ring(np.array([PX + 0.075, HY + 1.25, za_post]), (1, 0, 0), 0.27, 0.05)
    lathe(lr, np.array([PX + 0.04, HY + 1.5, za_post]), (1, 0, 0), [(0.0, 0.0), (0.018, 0.0), (0.018, 0.05), (0.0, 0.051)], 8,
          mat=BI["steel"])
    lathe(lr, np.array([-PX - 0.09, HY + 0.85, za_post]), (0, 1, 0), [(0.0, 0.0), (0.07, 0.0), (0.075, 0.02), (0.075, 0.4),
                                                                       (0.06, 0.44), (0.025, 0.47), (0.02, 0.52), (0.0, 0.53)], 12, mat=BI["red"])
    tube(lr, [np.array([-PX - 0.09, HY + 1.37, za_post]), np.array([-PX - 0.15, HY + 1.38, za_post]),
              np.array([-PX - 0.17, HY + 1.2, za_post + 0.05])], 0.008, 6, BI["black"])
    tag(lr.to_object("lifering", B_MATS))
    # ---- harpoon gun on its pedestal (bow)
    build_harpoon_gun(2.75)
    # ---- foredeck: windlass, anchor, bitts, vents, rail
    mb = MB()
    end = np.array([0.0, sheer_y(BOW_Z) + 0.06, BOW_Z - 0.12])
    windlass_anchor(3.55, "grey", "steel", end)
    # bow roller
    lathe(mb, end + np.array([-0.06, 0.0, 0.0]), (1, 0, 0), [(0.0, 0.0), (0.045, 0.0), (0.045, 0.12), (0.0, 0.121)], 12, mat=BI["steel"])
    for sgn in (-1, 1):
        boxB("rollerbr", end + np.array([sgn * 0.075, -0.02, -0.04]), (0.012, 0.12, 0.26), mat="paint", bevel=0.003)
    anchor(mb, end + np.array([0.0, -0.04, 0.1]), (0, 0.25, -1), (0, -1, 0.1), 0.38, BI["black"])
    for sgn in (1, -1):
        bollard_pair(mb, np.array([sgn * 0.42, DECK_TOP(3.15, 0.42), 3.15]), (0, 0, 1), 0.045, 0.19, 0.22, BI["black"])
        bollard_pair(mb, np.array([sgn * 0.78, DECK_TOP(-3.45, 0.78), -3.45]), (0, 0, 1), 0.05, 0.2, 0.24, BI["black"])
        bollard_pair(mb, np.array([sgn * 1.0, DECK_TOP(0.9, 1.0), 0.9]), (0, 0, 1), 0.04, 0.16, 0.2, BI["black"])
        mushroom_vent(mb, np.array([sgn * 0.5, DECK_TOP(1.7, 0.5), 1.7]), 0.055, 0.26, BI["paint"])
    # forward guard rail on stanchions (pulpit around the gun)
    zr0 = 0.55
    rail_h = 0.42
    zz = [z for z in np.linspace(zr0, BOW_Z - 0.2, 12)]
    rail = []
    posts = []
    for z in zz:
        xi = (hull_x_at_y(z, sheer_y(z), -T_B) or 0.1) - 0.03
        rail.append(np.array([xi, sheer_y(z) + 0.013 + rail_h, z]))
    tipz = BOW_Z - 0.08
    ring = [np.array([r[0], r[1], r[2]]) for r in rail]
    rpath = [np.array([-p[0], p[1], p[2]]) for p in reversed(ring)] + [np.array([0.0, sheer_y(tipz) + 0.013 + rail_h, tipz])] + ring
    for z in np.linspace(zr0, BOW_Z - 0.3, 7):
        xi = (hull_x_at_y(z, sheer_y(z), -T_B) or 0.1) - 0.03
        for sgn in (1, -1):
            posts.append((np.array([sgn * xi, sheer_y(z) + 0.013 + rail_h, z]), np.array([sgn * xi, sheer_y(z) + 0.013, z])))
    stanchion_rail(mb, rpath, posts, 0.018, 0.015, BI["steel"])
    mid = [p + np.array([0, -rail_h * 0.5, 0]) for p in rpath]
    tube(mb, chaikin(mid, 2), 0.011, 6, BI["steel"])
    # ---- aft deck: engine hatch, towing bitt, crate, jerrycans, rope
    hz0, hz1 = -3.3, -2.25
    hy = DECK_TOP(-2.8)
    boxB("hatch", np.array([0.0, hy + 0.045, (hz0 + hz1) * 0.5]), (1.0, 0.09, hz1 - hz0), mat="paint", bevel=0.012, uvw=1.0)
    boxB("hatchlid", np.array([0.0, hy + 0.1, (hz0 + hz1) * 0.5]), (0.94, 0.025, hz1 - hz0 - 0.06), mat="paint", bevel=0.01)
    for sgn in (1, -1):
        for zz_ in (hz0 + 0.2, hz1 - 0.2):
            lathe(mb, np.array([sgn * 0.47, hy + 0.08, zz_]), (sgn, 0, 0), [(0.0, 0.0), (0.02, 0.0), (0.02, 0.03), (0.0, 0.031)], 8, mat=BI["steel"])
            tube(mb, [np.array([sgn * 0.5, hy + 0.08, zz_]), np.array([sgn * 0.5, hy + 0.12, zz_]),
                      np.array([sgn * 0.43, hy + 0.125, zz_])], 0.009, 6, BI["steel"])
    for zz_ in (hz0 + 0.3, hz1 - 0.3):
        tube(mb, [np.array([-0.1, hy + 0.11, zz_]), np.array([-0.1, hy + 0.15, zz_]), np.array([0.1, hy + 0.15, zz_]),
                  np.array([0.1, hy + 0.11, zz_])], 0.01, 6, BI["steel"])
    rope_coil(mb, np.array([0.18, hy + 0.11, -2.75]), 0.16, 4.0, 0.012, mat=BI["rope"])
    tb = np.array([0.0, DECK_TOP(-3.62), -3.62])
    for sgn in (1, -1):
        lathe(mb, tb + np.array([sgn * 0.16, 0, 0]), (0, 1, 0), [(0.0, 0.0), (0.075, 0.0), (0.07, 0.03), (0.06, 0.05), (0.058, 0.3),
                                                                  (0.075, 0.32), (0.075, 0.35), (0.0, 0.352)], 12, mat=BI["black"])
    tube(mb, [tb + np.array([-0.26, 0.24, 0]), tb + np.array([0.26, 0.24, 0])], 0.03, 10, BI["black"])
    # harpoon crate
    cb = np.array([0.7, DECK_TOP(-1.95, 0.7), -2.05])
    boxB("crate", cb + np.array([0, 0.15, 0]), (0.3, 0.3, 0.95), mat="wood", bevel=0.008, uvw=1.2)
    for zz_ in (-0.38, 0.0, 0.38):
        boxB("crateband", cb + np.array([0, 0.15, zz_]), (0.31, 0.31, 0.03), mat="steel", bevel=0.003)
    jerrycan(np.array([-0.62, DECK_TOP(-2.4, 0.62), -2.4]), 0.1, "jerry")
    jerrycan(np.array([-0.62, DECK_TOP(-2.0, 0.62), -2.02]), -0.05, "jerry")
    # mooring line from the port quarter bitt, coiled on deck
    rope_coil(mb, np.array([0.55, DECK_TOP(-3.0, 0.55) + 0.005, -3.05]), 0.15, 3.5, 0.011, mat=BI["rope"],
              tail=np.array([0.78, DECK_TOP(-3.45, 0.78) + 0.17, -3.45]))
    tag(mb.to_object("deck_gear", B_MATS))
    # transom name
    transom_text("LE DOGUE", 0.13, sheer_y(STERN_Z) - 0.25, AI["white"], spacing=1.25)
    hull_text("D-12", 0.3, 3.2, sheer_y(3.2) - 0.32, AI["white"], spacing=1.1)
    # ---- inboard drive
    pp = np.array([0.0, keel_y(-3.17) - 0.05 - 0.24, -3.17])
    build_prop(pp, 0.24, 4, BI["bronze"])
    mb = MB()
    build_shaft(mb, pp, 0.24 * 0.75, -1.9, -2.92, 0.028, BI["steel"], BI["black"])
    tag(mb.to_object("shaft", B_MATS))
    build_rudder(np.array([0.0, keel_y(-3.62), -3.62]), 0.38, 0.56, 0.06, BI["black"])
    build_wheel(HUB, "destroyer")


def build_harpoon_gun(gz):
    """Pedestal harpoon cannon: static pedestal, Gun (yaw), GunBarrel (pitch), Harpoon, Muzzle."""
    dy = DECK_TOP(gz)
    GP = np.array([0.0, dy + 0.78, gz])
    mb = MB(uvw=1.2)
    lathe(mb, np.array([0.0, dy, gz]), (0, 1, 0), [(0.0, 0.0), (0.3, 0.0), (0.3, 0.025), (0.27, 0.035), (0.16, 0.06), (0.13, 0.12),
                                                     (0.11, 0.6), (0.13, 0.66), (0.17, 0.7), (0.17, 0.76), (0.0, 0.761)], 18,
          mat=BI["grey"])
    for k in range(8):
        a = 2 * math.pi * k / 8
        lathe(mb, np.array([0.24 * math.cos(a), dy + 0.025, gz + 0.24 * math.sin(a)]), (0, 1, 0),
              [(0.0, 0.0), (0.02, 0.0), (0.02, 0.012), (0.012, 0.02), (0.0, 0.022)], 6, mat=BI["steel"])
    for k in range(4):
        a = 2 * math.pi * k / 4 + math.pi / 4
        d = np.array([math.cos(a), 0, math.sin(a)])
        poly = [(0.12, 0.06), (0.27, 0.035), (0.27, 0.06), (0.13, 0.32)]
        bm = slab_bm(poly, 0.014, 0.003)
        M = frame_m(np.array([0.0, dy, gz]) - np.cross(d, np.array([0, 1.0, 0])) * 0.007, d, np.array([0, 1.0, 0]))
        tag(bm_to_object(bm, "gusset", B_MATS, local_to_godot=M, mat=BI["grey"]))
    tag(mb.to_object("pedestal", B_MATS))
    # --- Gun (yaw): turntable + yoke cheeks + seat bracket
    mb = MB(uvw=1.3)
    lathe(mb, GP, (0, 1, 0), [(0.0, -0.005), (0.19, -0.005), (0.2, 0.01), (0.2, 0.035), (0.17, 0.045), (0.0, 0.046)], 18, mat=BI["gun"])
    TP = GP + np.array([0.0, 0.22, -0.02])
    for sgn in (1, -1):
        poly = [(-0.13, 0.04), (0.13, 0.04), (0.08, 0.27), (0.0, 0.29), (-0.07, 0.27)]
        bm = slab_bm(poly, 0.022, 0.005)
        M = Matrix(((0, 0, 1, sgn * 0.13 - 0.011), (0, 1, 0, GP[1]), (1, 0, 0, GP[2] - 0.02), (0, 0, 0, 1)))
        ob = bm_to_object(bm, "cheek", B_MATS, local_to_godot=M, mat=BI["gun"])
        tag(ob, "Gun")
        lathe(mb, TP + np.array([sgn * 0.142, 0, 0]), (sgn, 0, 0), [(0.0, 0.0), (0.04, 0.0), (0.045, 0.012), (0.035, 0.03), (0.0, 0.031)],
              12, mat=BI["gun"])
    tag(mb.to_object("Gun", B_MATS), "Gun")
    PIVOT["Gun"] = (GP, None)
    # --- GunBarrel (pitch about X at the trunnion)
    mb = MB(uvw=1.5)
    L = 0.72
    lathe(mb, TP + np.array([0, 0, -0.36]), (0, 0, 1),
          [(0.0, -0.02), (0.05, -0.02), (0.075, 0.0), (0.085, 0.03), (0.085, 0.16), (0.074, 0.18), (0.068, 0.2),
           (0.066, L * 0.7), (0.06, L * 0.95), (0.06, L + 0.2), (0.072, L + 0.22), (0.074, L + 0.28), (0.064, L + 0.3),
           (0.045, L + 0.3), (0.045, L + 0.1)], 18, mat=BI["gun"], ref=np.array([0, 1.0, 0]))
    lathe(mb, TP, (1, 0, 0), [(0.0, -0.14), (0.03, -0.14), (0.03, 0.14), (0.0, 0.141)], 10, mat=BI["steel"])
    # breech handle (aiming tiller) going aft and down, with a grip
    b0 = TP + np.array([0, -0.03, -0.36])
    pth = [b0, b0 + np.array([0, -0.06, -0.25]), b0 + np.array([0, -0.14, -0.55])]
    tube(mb, chaikin(pth, 2), 0.018, 8, BI["gun"])
    lathe(mb, b0 + np.array([0, -0.14, -0.55]), (0, -0.4, -1), [(0.0, -0.02), (0.024, -0.02), (0.026, 0.12), (0.022, 0.15), (0.0, 0.152)],
          10, mat=BI["rubber"])
    # cross handles
    hb = b0 + np.array([0, -0.1, -0.42])
    tube(mb, [hb + np.array([-0.22, 0, 0]), hb + np.array([0.22, 0, 0])], 0.014, 8, BI["gun"])
    for sgn in (1, -1):
        lathe(mb, hb + np.array([sgn * 0.22, 0, 0]), (sgn, 0, 0), [(0.0, 0.0), (0.02, 0.0), (0.022, 0.1), (0.018, 0.12), (0.0, 0.121)],
              10, mat=BI["rubber"])
    # firing lanyard ring + sight
    boxB("sight", TP + np.array([0, 0.09, L * 0.65 - 0.36]), (0.008, 0.05, 0.03), mat="gun", bevel=0.002, part="GunBarrel")
    boxB("sightr", TP + np.array([0, 0.1, -0.12]), (0.04, 0.04, 0.008), mat="gun", bevel=0.002, part="GunBarrel")
    tag(mb.to_object("GunBarrel", B_MATS), "GunBarrel")
    PIVOT["GunBarrel"] = (TP, None)
    muzzle_z = TP[2] - 0.36 + L + 0.3
    EMPTIES["Muzzle"] = (np.array([TP[0], TP[1], muzzle_z]), "GunBarrel")
    # --- Harpoon (child of GunBarrel, hidden by the game once fired)
    mb = MB(uvw=1.3)
    hz = muzzle_z - 0.15
    lathe(mb, np.array([TP[0], TP[1], hz]), (0, 0, 1), [(0.0, 0.0), (0.024, 0.0), (0.024, 0.5), (0.03, 0.52), (0.045, 0.58),
                                                         (0.048, 0.66), (0.04, 0.72), (0.0, 0.86)], 12, mat=BI["steel"],
          ref=np.array([0, 1.0, 0]))
    for k in range(4):
        a = 2 * math.pi * k / 4 + math.pi / 4
        d = np.array([math.cos(a), math.sin(a), 0.0])
        root = np.array([TP[0], TP[1], hz + 0.6]) + d * 0.04
        tipb = root + d * 0.07 + np.array([0, 0, -0.17])
        pth = [root, root + d * 0.04 + np.array([0, 0, -0.08]), tipb]
        sweep(mb, pth, [(nrm(np.cross(d, np.array([0, 0, 1.0]))), d)] * 3, rrect(0.012, 0.004, 0.002, 1),
              caps=(True, True), mat=BI["steel"], scale_fn=lambda i: (1.0 - 0.3 * i, 1.0))
    # shackle ring and the forerunner line slack under the barrel
    ring_c = np.array([TP[0], TP[1] - 0.04, hz + 0.2])
    pth = []
    for k in range(13):
        a = 2 * math.pi * k / 12
        pth.append(ring_c + np.array([0, 0.03 * math.cos(a), 0.03 * math.sin(a)]))
    tube(mb, pth, 0.006, 5, BI["steel"], caps=(False, False))
    tag(mb.to_object("Harpoon", B_MATS), "Harpoon")
    PIVOT["Harpoon"] = (np.array([TP[0], TP[1], hz]), None)


# ================================================================ LA VIGIE
def frame_rect(mb, center, xdir, ydir, w, h, prof_w=0.035, prof_h=0.016, r=0.05, mat=None):
    """Rounded window frame around a w x h opening, on the plane (xdir, ydir), proud along x cross y."""
    xd, yd = nrm(xdir), nrm(ydir)
    zd = np.cross(xd, yd)
    pts = []
    for (cx, cy, a0) in ((w / 2 - r, h / 2 - r, 0.0), (-w / 2 + r, h / 2 - r, 0.5 * math.pi),
                         (-w / 2 + r, -h / 2 + r, math.pi), (w / 2 - r, -h / 2 + r, 1.5 * math.pi)):
        for j in range(4):
            a = a0 + 0.5 * math.pi * j / 3
            pts.append(center + xd * (cx + r * math.cos(a)) + yd * (cy + r * math.sin(a)))
    fr = []
    n = len(pts)
    for i in range(n):
        t = nrm(pts[(i + 1) % n] - pts[i - 1])
        out = nrm(np.cross(t, zd))
        fr.append((out, zd))
    prof = [(0.0, -0.002), (prof_w, -0.002), (prof_w, prof_h * 0.6), (prof_w * 0.7, prof_h), (0.0, prof_h)]
    sweep(mb, pts, fr, prof, closed_path=True, mat=mat)


def glass_quad(c, xdir, ydir, w, h, both=True):
    xd, yd = nrm(xdir), nrm(ydir)
    n = np.cross(xd, yd)
    q = [c - xd * w / 2 - yd * h / 2, c + xd * w / 2 - yd * h / 2, c + xd * w / 2 + yd * h / 2, c - xd * w / 2 + yd * h / 2]
    ids = [GLASS.vert(p) for p in q]
    GLASS.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0, 0)] * 4, 0.5, 0, n)
    if both:
        ids = [GLASS.vert(p - n * 0.004) for p in q]
        GLASS.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0, 0)] * 4, 0.5, 0, -n)


def build_vigie():
    T_B = steel_hull(0.55, 0.05, beads=(0.36, 0.6, 0.8), rub=0.13)
    HZ = -1.0
    HY = DECK_TOP(HZ)
    HS = np.array([0.0, HY, HZ])
    HUB = HS + np.array([0.0, 1.18, 0.46])
    EMPTIES["HelmStand"] = (HS, None)
    log("vigie wheelhouse")
    XW = 1.04          # outer face of the side walls
    TW = 0.035         # armour plate thickness
    ZR = -2.1          # open rear edge
    ZF0 = 0.58         # front wall base (outer face)
    SL = math.radians(14)
    y0 = min(DECK_TOP(z, XW) for z in np.linspace(ZR, ZF0, 12)) - 0.03
    y1 = HY + 2.17     # roof underside
    def zfront(y):
        return ZF0 - (y - y0) * math.tan(SL) - TW
    # ---- side walls with a big open window over the helm
    wa, wb = HY + 1.04, HY + 1.78
    win = (-1.5, -0.42)
    def inner_mat(sgn):
        return lambda p: BI["light"] if p.normal.x * sgn < -0.5 else BI["paint"]
    for sgn in (1, -1):
        M = Matrix(((0, 0, 1, sgn * XW - (TW if sgn > 0 else 0.0)), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
        pieces = [
            [(ZR, y0), (zfront(y0), y0), (zfront(wa), wa), (ZR, wa)],
            [(ZR, wb), (zfront(wb), wb), (zfront(y1), y1), (ZR, y1)],
            [(ZR, wa), (win[0], wa), (win[0], wb), (ZR, wb)],
            [(win[1], wa), (zfront(wa), wa), (zfront(wb), wb), (win[1], wb)],
        ]
        for poly in pieces:
            bm = slab_bm(poly, TW, 0.006)
            tag(bm_to_object(bm, "wall", B_MATS, local_to_godot=M, mat_fn=inner_mat(sgn), uvw=1.1))
    # ---- sloped front wall with three glazed windows
    c_, s_ = math.cos(SL), math.sin(SL)
    vtop = (y1 - y0) / c_
    Mf = frame_m(np.array([0.0, y0, ZF0 - TW]), (1, 0, 0), (0, c_, -s_))
    va, vb = (HY + 1.3 - y0) / c_, (HY + 1.8 - y0) / c_
    wins = [(-0.9, -0.33), (-0.27, 0.27), (0.33, 0.9)]
    pieces = [[(-XW, 0.0), (XW, 0.0), (XW, va), (-XW, va)], [(-XW, vb), (XW, vb), (XW, vtop), (-XW, vtop)]]
    edges = [-XW] + [v for w_ in wins for v in w_] + [XW]
    for k in range(0, len(edges), 2):
        pieces.append([(edges[k], va), (edges[k + 1], va), (edges[k + 1], vb), (edges[k], vb)])
    for poly in pieces:
        bm = slab_bm(poly, TW, 0.006)
        tag(bm_to_object(bm, "fwall", B_MATS, local_to_godot=Mf, uvw=1.1,
                         mat_fn=lambda p: BI["light"] if p.normal.y > 0.5 else BI["paint"]))
    MfN = np.array(Mf)
    fx, fy, fz = MfN[:3, 0], MfN[:3, 1], MfN[:3, 2]
    fo = MfN[:3, 3]
    mb = MB(uvw=1.1)
    for (ua, ub) in wins:
        c = fo + fx * (ua + ub) * 0.5 + fy * (va + vb) * 0.5 + fz * TW
        frame_rect(mb, c, fx, fy, ub - ua, vb - va, 0.03, 0.014, 0.04, BI["black"])
        glass_quad(c - fz * TW * 0.5, fx, fy, ub - ua + 0.01, vb - va + 0.01)
        # wiper
        tube(mb, [c - fy * (vb - va) * 0.45 + fz * 0.02, c + fy * (vb - va) * 0.25 + fx * 0.08 + fz * 0.02], 0.005, 5, BI["black"])
    for sgn in (1, -1):
        cw = np.array([sgn * (XW + 0.001), (wa + wb) * 0.5, (win[0] + win[1]) * 0.5])
        frame_rect(mb, cw, (0, 0, -sgn), (0, 1, 0), win[1] - win[0], wb - wa, 0.03, 0.014, 0.05, BI["black"])
        # bolt rows along the plate edges
        bolts_line(mb, np.array([sgn * (XW + 0.001), y0 + 0.08, ZR + 0.03]), np.array([sgn * (XW + 0.001), y0 + 0.08, zfront(y0) - 0.05]),
                   8, (sgn, 0, 0), 0.01, BI["paint"])
        bolts_line(mb, np.array([sgn * (XW + 0.001), y1 - 0.06, ZR + 0.03]), np.array([sgn * (XW + 0.001), y1 - 0.06, zfront(y1) - 0.05]),
                   7, (sgn, 0, 0), 0.01, BI["paint"])
    bolts_line(mb, fo + fz * TW + fy * 0.08 - fx * (XW - 0.05), fo + fz * TW + fy * 0.08 + fx * (XW - 0.05), 11, fz, 0.01, BI["paint"])
    # ---- roof with visor, rain gutter
    rz0, rz1 = ZR - 0.08, zfront(y1) + TW + 0.2
    rx = XW + 0.06
    poly = rrect(rx, (rz1 - rz0) * 0.5, 0.07, 3)
    slabB("roof", poly, 0.05, Matrix(((1, 0, 0, 0), (0, 0, 1, y1), (0, -1, 0, (rz0 + rz1) * 0.5), (0, 0, 0, 1))), "paint", 0.012,
          crown=lambda x, y: 0.035 * (1 - (x / rx) ** 2), uvw=0.9)
    ry = y1 + 0.05
    lip = [np.array([a, ry + 0.035 * (1 - (a / rx) ** 2), (rz0 + rz1) * 0.5 - d]) for (a, d) in poly + [poly[0]]]
    tube(mb, lip, 0.013, 6, BI["paint"], caps=(False, False))
    # rear header beam + inner frames
    boxB("header", np.array([0.0, y1 - 0.05, ZR + 0.04]), (2 * XW, 0.1, 0.08), mat="light", bevel=0.01)
    for sgn in (1, -1):
        boxB("rearpost", np.array([sgn * (XW - 0.044), (y0 + y1) * 0.5 + 0.003, ZR + 0.034]), (0.1, y1 - y0 + 0.006, 0.08), mat="paint", bevel=0.01)
        # grab handle at the opening
        tube(mb, [np.array([sgn * (XW - 0.12), HY + 0.9, ZR + 0.1]), np.array([sgn * (XW - 0.16), HY + 0.92, ZR + 0.1]),
                  np.array([sgn * (XW - 0.16), HY + 1.5, ZR + 0.1]), np.array([sgn * (XW - 0.12), HY + 1.52, ZR + 0.1])],
             0.013, 6, BI["steel"])
    # ---- console
    front_z = HUB[2] + 0.5
    prof, AX, FACE_P, fd, f_top, f_bot = console_profile(HUB, HY - 0.01, front_z)
    slabB("console", [(z, y) for (z, y) in prof], 0.7, Matrix(((0, 0, 1, -0.35), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1))),
          "light", 0.012, uvw=1.3)
    helm_shaft(mb, HUB, AX, BI["brass"])
    top_y = prof[2][1]
    tz = (front_z + f_top[2] + 0.06) * 0.5
    ty = (top_y + f_top[1] + 0.035) * 0.5
    lathe(mb, np.array([0.0, ty, tz]), (0, 1, 0), [(0.0, 0.0), (0.09, 0.0), (0.095, 0.012), (0.085, 0.05), (0.075, 0.055)], 16,
          mat=BI["brass"])
    lathe(mb, np.array([0.0, ty, tz]), (0, 1, 0), [(0.075, 0.055), (0.07, 0.075), (0.05, 0.095), (0.025, 0.105), (0.0, 0.108)], 16,
          mat=BI["lens_w"])
    for k, gx_ in enumerate((-0.24, 0.24)):
        gauge(mb, FACE_P + np.array([gx_, 0.0, 0.0]) + fd * 0.02 - AX * 0.002, -AX, 0.042, "brass")
        gauge(mb, FACE_P + np.array([gx_, 0.0, 0.0]) - fd * 0.19 - AX * 0.002, -AX, 0.032, "brass")
    tb = np.array([-0.35, HUB[1] - 0.12, HUB[2] + 0.25])
    lathe(mb, tb, (-1, 0, 0), [(0.0, 0.0), (0.06, 0.0), (0.06, 0.03), (0.045, 0.04), (0.0, 0.041)], 12, mat=BI["black"])
    for k, dz in enumerate((-0.02, 0.025)):
        d = nrm(np.array([-0.1, 0.95, -0.35 + 0.2 * k]))
        o = tb + np.array([-0.035, 0, dz])
        lathe(mb, o, d, [(0.0, 0.0), (0.009, 0.0), (0.007, 0.16), (0.0, 0.161)], 8, mat=BI["steel"])
        lathe(mb, o + d * 0.16, d, [(0.0, -0.01), (0.018, -0.006), (0.022, 0.012), (0.016, 0.03), (0.0, 0.034)], 10,
              mat=BI["red"] if k == 0 else BI["black"])
    # engine telegraph on the port side of the console
    tg = np.array([0.5, HY, front_z - 0.15])
    lathe(mb, tg, (0, 1, 0), [(0.0, 0.0), (0.1, 0.0), (0.09, 0.03), (0.06, 0.06), (0.05, 0.9), (0.06, 0.95), (0.0, 0.96)], 12,
          mat=BI["brass"])
    lathe(mb, tg + np.array([0, 1.06, 0]), (0, 0, 1), [(0.0, -0.06), (0.11, -0.06), (0.12, -0.04), (0.12, 0.04), (0.11, 0.06),
                                                       (0.0, 0.06)], 16, mat=BI["brass"])
    lathe(mb, tg + np.array([0, 1.06, -0.061]), (0, 0, -1), [(0.0, 0.0), (0.1, 0.0), (0.0, 0.002)], 16, mat=BI["gauge"])
    tube(mb, [tg + np.array([0, 1.06, -0.08]), tg + np.array([0.0, 1.2, -0.12])], 0.01, 6, BI["brass"])
    # chart table + radio, voice pipe
    boxB("chart", np.array([0.72, HY + 0.85, -1.75]), (0.55, 0.04, 0.6), mat="wood", bevel=0.008)
    boxB("chartleg", np.array([0.72, HY + 0.42, -1.75]), (0.5, 0.82, 0.5), mat="light", bevel=0.01)
    boxB("radio", np.array([-0.82, HY + 1.35, -1.4]), (0.3, 0.2, 0.36), mat="black", bevel=0.012)
    boxB("radiosh", np.array([-0.82, HY + 1.235, -1.4]), (0.36, 0.03, 0.42), mat="light", bevel=0.006)
    for k in range(3):
        gauge(mb, np.array([-0.665, HY + 1.37, -1.48 + 0.1 * k]), (1, 0, 0), 0.02, "steel")
    tube(mb, [np.array([-0.9, HY + 0.2, -0.3]), np.array([-0.9, HY + 1.4, -0.3]), np.array([-0.85, HY + 1.55, -0.3]),
              np.array([-0.75, HY + 1.58, -0.3])], 0.035, 10, BI["brass"])
    lathe(mb, np.array([-0.75, HY + 1.58, -0.3]), (1, 0, 0), [(0.035, 0.0), (0.06, 0.03), (0.062, 0.06), (0.0, 0.062)], 10,
          mat=BI["brass"])
    lathe(mb, np.array([-0.85, HY + 0.3, ZR + 0.25]), (0, 1, 0), [(0.0, 0.0), (0.07, 0.0), (0.075, 0.02), (0.075, 0.4), (0.06, 0.44),
                                                                  (0.025, 0.47), (0.02, 0.52), (0.0, 0.53)], 12, mat=BI["red"])
    # ---- roof gear: mast, radar platform, masthead light, searchlight, liferaft, nav lights
    mz = -1.35
    mbase = np.array([0.0, ry + 0.03, mz])
    mtop = ry + 2.15
    lathe(mb, mbase, (0, 1, 0), [(0.0, 0.0), (0.1, 0.0), (0.1, 0.02), (0.06, 0.04), (0.055, 1.0), (0.04, mtop - mbase[1] - 0.12),
                                 (0.0, mtop - mbase[1] - 0.11)], 12, mat=BI["light"])
    for sgn in (1, -1):
        tube(mb, [np.array([sgn * 0.75, ry + 0.02, mz - 0.45]), np.array([sgn * 0.05, ry + 1.0, mz - 0.02])], 0.022, 8, BI["light"])
    plat_y = ry + 1.02
    slabB("platform", rrect(0.32, 0.36, 0.06, 2), 0.03, Matrix(((1, 0, 0, 0), (0, 0, 1, plat_y), (0, -1, 0, mz + 0.12), (0, 0, 0, 1))),
          "light", 0.006)
    rail_pts = [np.array([a, plat_y + 0.42, mz + 0.12 - d]) for (a, d) in rrect(0.31, 0.35, 0.06, 2)]
    tube(mb, rail_pts + [rail_pts[0]], 0.012, 6, BI["light"], caps=(False, False))
    for (a, d) in rrect(0.31, 0.35, 0.06, 2)[::3]:
        tube(mb, [np.array([a, plat_y + 0.03, mz + 0.12 - d]), np.array([a, plat_y + 0.42, mz + 0.12 - d])], 0.01, 5, BI["light"],
             caps=(False, False))
    rp = np.array([0.0, plat_y + 0.03, mz + 0.3])
    lathe(mb, rp, (0, 1, 0), [(0.0, 0.0), (0.12, 0.0), (0.12, 0.12), (0.09, 0.15), (0.05, 0.16), (0.0, 0.161)], 12, mat=BI["white"])
    radar_o = rp + np.array([0, 0.16, 0])
    # Radar (spins about local Y)
    rmb = MB(uvw=0.9)
    lathe(rmb, radar_o, (0, 1, 0), [(0.0, 0.0), (0.04, 0.0), (0.04, 0.05), (0.0, 0.051)], 10, mat=BI["white"])
    tag(rmb.to_object("Radar", B_MATS), "Radar")
    bm = box_bm(1.1, 0.1, 0.13, 0.03)
    tag(bm_to_object(bm, "scanner", B_MATS, local_to_godot=frame_m(radar_o + np.array([0, 0.1, 0.02]), (1, 0, 0), (0, 1, 0)),
                     mat=BI["white"]), "Radar")
    PIVOT["Radar"] = (radar_o, None)
    tube(mb, [np.array([-0.5, mtop - 0.45, mz]), np.array([0.5, mtop - 0.45, mz])], 0.02, 8, BI["light"])
    for sgn in (1, -1):
        lathe(mb, np.array([sgn * 0.45, mtop - 0.43, mz]), (0, 1, 0), [(0.0, 0.0), (0.03, 0.0), (0.034, 0.02), (0.034, 0.07),
                                                                    (0.03, 0.09), (0.0, 0.1)], 10, mat=BI["lens_r"] if sgn > 0 else BI["lens_g"])
        tube(mb, [np.array([sgn * 0.3, mtop - 0.43, mz]), np.array([sgn * 0.31, mtop + 1.0, mz])], 0.006, 5, BI["black"])
    lathe(mb, np.array([0.0, mtop - 0.12, mz]), (0, 1, 0), [(0.0, -0.02), (0.045, -0.02), (0.05, 0.0), (0.05, 0.01), (0.04, 0.02)],
          12, mat=BI["black"])
    lathe(mb, np.array([0.0, mtop - 0.12, mz]), (0, 1, 0), [(0.04, 0.02), (0.046, 0.06), (0.046, 0.1), (0.04, 0.12)], 12, mat=BI["lens_w"])
    lathe(mb, np.array([0.0, mtop - 0.12, mz]), (0, 1, 0), [(0.04, 0.12), (0.055, 0.125), (0.05, 0.14), (0.0, 0.16)], 12, mat=BI["black"])
    EMPTIES["LanternLight"] = (np.array([0.0, mtop - 0.04, mz]), None)
    sl = searchlight(mb, np.array([-0.55, ry + 0.02, rz1 - 0.3]), (0, 0, 1), 0.12, BI["light"])
    EMPTIES["Searchlight"] = (sl, None)
    lathe(mb, np.array([0.55, ry + 0.02, rz1 - 0.25]), (0, 1, 0), [(0.0, 0.0), (0.05, 0.0), (0.03, 0.05), (0.03, 0.15), (0.0, 0.16)],
          8, mat=BI["light"])
    lathe(mb, np.array([0.55, ry + 0.16, rz1 - 0.3]), (0, 0, 1), [(0.0, -0.08), (0.025, -0.08), (0.03, 0.04), (0.085, 0.14),
                                                                   (0.08, 0.15), (0.0, 0.11)], 12, mat=BI["steel"])
    # liferaft canister in a cradle on the roof aft
    lr_c = np.array([0.0, ry + 0.24, ZR + 0.2])
    lathe(mb, lr_c - np.array([0.42, 0, 0]), (1, 0, 0), [(0.0, 0.0), (0.16, 0.0), (0.2, 0.04), (0.2, 0.4), (0.205, 0.42),
                                                         (0.205, 0.44), (0.2, 0.46), (0.2, 0.8), (0.16, 0.84), (0.0, 0.84)], 16,
          mat=BI["white"])
    for xx in (-0.3, 0.3):
        lathe(mb, lr_c + np.array([xx, 0, 0]), (1, 0, 0), [(0.204, -0.02), (0.212, -0.02), (0.212, 0.02), (0.204, 0.02)], 16,
              mat=BI["black"])
        boxB("cradle", np.array([xx, ry + 0.06, ZR + 0.2]), (0.06, 0.1, 0.42), mat="light", bevel=0.01)
    for sgn, lens in ((1, "lens_r"), (-1, "lens_g")):
        nav_light(mb, np.array([sgn * (XW + 0.06), y1 - 0.25, zfront(y1 - 0.25) - 0.25]), (0, 0, 1), lens, "black")
        boxB("navscreen", np.array([sgn * (XW + 0.06), y1 - 0.25, zfront(y1 - 0.25) - 0.4]), (0.012, 0.16, 0.36), mat="black",
             bevel=0.003)
    # life rings on the wheelhouse sides
    for sgn in (1, -1):
        lrb = life_ring(np.array([sgn * (XW + 0.06), HY + 1.2, ZR + 0.33]), (sgn, 0, 0), 0.26, 0.05)
        lathe(lrb, np.array([sgn * (XW + 0.01), HY + 1.46, ZR + 0.33]), (sgn, 0, 0), [(0.0, 0.0), (0.018, 0.0), (0.018, 0.06),
                                                                                    (0.0, 0.061)], 8, mat=BI["steel"])
        tag(lrb.to_object("lifering", B_MATS))
    # ---- funnel aft of the wheelhouse
    fz = -2.75
    fy0 = DECK_TOP(fz) - 0.02
    fy1 = HY + 1.75
    pth = [np.array([0.0, fy0 + (fy1 - fy0) * t, fz - 0.2 * t]) for t in (0.0, 0.3, 0.6, 0.84, 0.86, 1.0)]
    fr = [(np.array([1.0, 0, 0]), np.array([0, 0, 1.0]))] * 6
    prof = [(0.2 * math.cos(2 * math.pi * k / 16), 0.3 * math.sin(2 * math.pi * k / 16) - 0.06 * math.cos(2 * math.pi * k / 16) ** 2)
            for k in range(16)]
    sweep(mb, pth, fr, prof, caps=(False, True), mat_fn=lambda i, k: BI["black"] if i >= 4 else BI["paint"],
          scale_fn=lambda i: [(1.06, 1.06), (1.0, 1.0), (0.97, 0.97), (0.95, 0.95), (0.97, 0.97), (0.96, 0.96)][i])
    lip_pts = [pth[-1] + np.array([a, 0.0, d]) * 0.95 for (a, d) in prof]
    tube(mb, lip_pts + [lip_pts[0]], 0.018, 6, BI["black"], caps=(False, False))
    EMPTIES["Exhaust"] = (pth[-1] + np.array([0, 0.1, 0]), None)
    for k in range(2):
        tube(mb, [pth[-1] + np.array([0.18 - 0.36 * k, -0.02, 0.18]), pth[-1] + np.array([0.18 - 0.36 * k, 0.2, 0.2])], 0.03, 8,
             BI["black"], caps=(False, True))
    # ---- deck gun turret forward
    build_deck_gun(2.95)
    # ---- foredeck gear
    end = np.array([0.0, sheer_y(BOW_Z) + 0.06, BOW_Z - 0.14])
    windlass_anchor(4.45, "light", "steel", end)
    lathe(mb, end + np.array([-0.06, 0.0, 0.0]), (1, 0, 0), [(0.0, 0.0), (0.045, 0.0), (0.045, 0.12), (0.0, 0.121)], 12, mat=BI["steel"])
    for sgn in (-1, 1):
        boxB("rollerbr", end + np.array([sgn * 0.075, -0.02, -0.04]), (0.012, 0.12, 0.26), mat="paint", bevel=0.003)
    anchor(mb, end + np.array([0.0, -0.04, 0.1]), (0, 0.25, -1), (0, -1, 0.1), 0.42, BI["black"])
    for sgn in (1, -1):
        bollard_pair(mb, np.array([sgn * 0.5, DECK_TOP(3.95, 0.5), 3.95]), (0, 0, 1), 0.05, 0.2, 0.24, BI["black"])
        bollard_pair(mb, np.array([sgn * 1.0, DECK_TOP(-4.3, 1.0), -4.3]), (0, 0, 1), 0.05, 0.2, 0.24, BI["black"])
        bollard_pair(mb, np.array([sgn * 1.2, DECK_TOP(0.9, 1.2), 0.9]), (0, 0, 1), 0.045, 0.18, 0.22, BI["black"])
        mushroom_vent(mb, np.array([sgn * 0.75, DECK_TOP(1.75, 0.75), 1.75]), 0.06, 0.3, BI["light"])
        mushroom_vent(mb, np.array([sgn * 0.6, DECK_TOP(-3.4, 0.6), -3.4]), 0.06, 0.3, BI["light"])
        # ready-use ammunition lockers behind the gun
        boxB("locker", np.array([sgn * 0.75, DECK_TOP(2.0, 0.75) + 0.22, 2.05]), (0.45, 0.44, 0.6), mat="paint", bevel=0.015)
        for zz_ in (1.85, 2.25):
            lathe(mb, np.array([sgn * 0.75 + 0.0, DECK_TOP(2.0, 0.75) + 0.445, zz_]), (0, 1, 0),
                  [(0.0, 0.0), (0.02, 0.0), (0.02, 0.02), (0.0, 0.021)], 8, mat=BI["steel"])
    # forward hatch
    hz_ = 3.55
    boxB("fhatch", np.array([0.0, DECK_TOP(hz_) + 0.05, hz_]), (0.62, 0.1, 0.62), mat="paint", bevel=0.015)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        lathe(mb, np.array([0.3 * math.cos(a), DECK_TOP(hz_) + 0.09, hz_ + 0.3 * math.sin(a)]), (0, 1, 0),
              [(0.0, 0.0), (0.018, 0.0), (0.018, 0.04), (0.0, 0.041)], 8, mat=BI["steel"])
    # guard rail around the foredeck (on the bulwark cap)
    zr0 = 0.9
    rail_h = 0.42
    ring = []
    for z in np.linspace(zr0, BOW_Z - 0.25, 12):
        xi = (hull_x_at_y(z, sheer_y(z), -T_B) or 0.1) - 0.035
        ring.append(np.array([xi, sheer_y(z) + 0.013 + rail_h, z]))
    tipz = BOW_Z - 0.1
    rpath = [np.array([-p[0], p[1], p[2]]) for p in reversed(ring)] + [np.array([0.0, sheer_y(tipz) + 0.013 + rail_h, tipz])] + ring
    posts = []
    for z in np.linspace(zr0, BOW_Z - 0.35, 8):
        xi = (hull_x_at_y(z, sheer_y(z), -T_B) or 0.1) - 0.035
        for sgn in (1, -1):
            posts.append((np.array([sgn * xi, sheer_y(z) + 0.013 + rail_h, z]), np.array([sgn * xi, sheer_y(z) + 0.013, z])))
    stanchion_rail(mb, rpath, posts, 0.018, 0.015, BI["steel"])
    tube(mb, [p + np.array([0, -rail_h * 0.5, 0]) for p in rpath], 0.009, 6, BI["steel"])
    # ---- stern: depth-charge rails, ensign staff, coiled lines
    for sgn in (1, -1):
        xr = sgn * 0.5
        for zz_ in np.linspace(-4.55, -3.75, 2):
            pass
        y = DECK_TOP(-4.15, 0.5)
        boxB("dcrail", np.array([xr, y + 0.06, -4.15]), (0.5, 0.06, 0.95), mat="paint", bevel=0.01)
        for j in range(3):
            zc = -4.5 + j * 0.33
            lathe(mb, np.array([xr - 0.24, y + 0.09 + 0.19, zc]), (1, 0, 0),
                  [(0.0, 0.0), (0.17, 0.0), (0.195, 0.025), (0.195, 0.455), (0.17, 0.48), (0.0, 0.48)], 8,
                  mat=BI["black"])
        tube(mb, [np.array([xr - 0.3, y + 0.3, -4.68]), np.array([xr + 0.3, y + 0.3, -4.68])], 0.015, 6, BI["steel"])
        for xx in (xr - 0.28, xr + 0.28):
            tube(mb, [np.array([xx, y + 0.09, -4.68]), np.array([xx, y + 0.3, -4.68])], 0.015, 6, BI["steel"])
    # staff far enough forward that the flag (trailing aft) stays inside the hull envelope
    st = np.array([0.0, DECK_TOP(-4.2), -4.2])
    lathe(mb, st, (0, 1, 0), [(0.0, 0.0), (0.06, 0.0), (0.05, 0.03), (0.025, 0.06), (0.02, 1.35), (0.03, 1.37), (0.0, 1.39)], 10,
          mat=BI["wood"])
    # flag
    fmb = MB()
    nu, nv = 8, 4
    fw, fh = 0.57, 0.38
    grid_ = []
    for i in range(nu + 1):
        u = i / nu
        row = []
        for j in range(nv + 1):
            v = j / nv
            p = st + np.array([0.06 * math.sin(u * 5.0) * u + 0.02 * u, 1.33 - fh + fh * v - 0.06 * u * u, -0.03 - fw * u * 0.97])
            row.append(fmb.vert(p))
        grid_.append(row)
    for i in range(nu):
        for j in range(nv):
            idx = [grid_[i][j], grid_[i + 1][j], grid_[i + 1][j + 1], grid_[i][j + 1]]
            uvs = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
            gps = [(uv[0], uv[1], 0.0) for uv in uvs]
            fmb.face(idx, uvs, gps, 0.5, BI["flag"], np.array([1.0, 0, 0]))
            bidx = [fmb.vert(fmb.v[q] + np.array([-0.003, 0, 0])) for q in idx]
            fmb.face(list(reversed(bidx)), [(u_ + 2.0, v_) for (u_, v_) in reversed(uvs)], list(reversed(gps)), 0.5, BI["flag"],
                     np.array([-1.0, 0, 0]))
    # the back face uses the mirrored u, so the colours read hoist-blue on both sides
    tag(fmb.to_object("flag", B_MATS))
    rope_coil(mb, np.array([0.75, DECK_TOP(-3.8, 0.75) + 0.005, -3.85]), 0.16, 3.5, 0.012, mat=BI["rope"],
              tail=np.array([1.0, DECK_TOP(-4.3, 1.0) + 0.17, -4.3]))
    rope_coil(mb, np.array([-0.75, DECK_TOP(-3.8, 0.75) + 0.005, -3.85]), 0.16, 3.5, 0.012, mat=BI["rope"],
              tail=np.array([-1.0, DECK_TOP(-4.3, 1.0) + 0.17, -4.3]))
    tag(mb.to_object("vigie_gear", B_MATS))
    hull_text("V-07", 0.44, 3.9, sheer_y(3.9) - 0.36, AI["white"], spacing=1.12)
    transom_text("VIGIE", 0.15, sheer_y(STERN_Z) - 0.26, AI["white"], spacing=1.35)
    # ---- drive
    pp = np.array([0.0, keel_y(-4.0) - 0.06 - 0.28, -4.0])
    build_prop(pp, 0.28, 4, BI["bronze"])
    mb = MB()
    build_shaft(mb, pp, 0.28 * 0.75, -2.5, -3.72, 0.032, BI["steel"], BI["black"])
    tag(mb.to_object("shaft", B_MATS))
    build_rudder(np.array([0.0, keel_y(-4.5), -4.5]), 0.45, 0.64, 0.07, BI["black"])
    build_wheel(HUB, "classic")


def build_deck_gun(gz):
    """Shielded deck gun: static pedestal, Gun (yaw: turntable, shield, cradle), GunBarrel, Muzzle."""
    dy = DECK_TOP(gz)
    GP = np.array([0.0, dy + 0.42, gz])
    mb = MB(uvw=1.1)
    lathe(mb, np.array([0.0, dy, gz]), (0, 1, 0), [(0.0, 0.0), (0.42, 0.0), (0.42, 0.03), (0.38, 0.04), (0.33, 0.07), (0.32, 0.36),
                                                     (0.36, 0.38), (0.36, 0.41), (0.0, 0.411)], 20, mat=BI["paint"])
    for k in range(8):
        a = 2 * math.pi * k / 8
        lathe(mb, np.array([0.39 * math.cos(a), dy + 0.03, gz + 0.39 * math.sin(a)]), (0, 1, 0),
              [(0.0, 0.0), (0.018, 0.0), (0.018, 0.012), (0.0, 0.02)], 6, mat=BI["steel"])
    tag(mb.to_object("gunbase", B_MATS))
    # --- Gun (yaw)
    mb = MB(uvw=1.2)
    lathe(mb, GP, (0, 1, 0), [(0.0, -0.005), (0.4, -0.005), (0.4, 0.04), (0.0, 0.041)], 20, mat=BI["paint"])
    # shield: sloped front with a slot for the barrel, angled cheeks, open back
    SLs = math.radians(28)
    c_, s_ = math.cos(SLs), math.sin(SLs)
    zf = gz + 0.5
    Mfs = frame_m(np.array([0.0, GP[1] + 0.04, zf]), (1, 0, 0), (0, c_, -s_))
    H = 0.82
    slot = (-0.11, 0.11, 0.2, 0.62)
    pieces = [[(-0.55, 0.0), (0.55, 0.0), (0.55, slot[2]), (-0.55, slot[2])],
              [(-0.55, slot[3]), (0.55, slot[3]), (0.5, H), (-0.5, H)],
              [(-0.55, slot[2]), (slot[0], slot[2]), (slot[0], slot[3]), (-0.55, slot[3])],
              [(slot[1], slot[2]), (0.55, slot[2]), (0.55, slot[3]), (slot[1], slot[3])]]
    for poly in pieces:
        bm = slab_bm(poly, 0.03, 0.006)
        tag(bm_to_object(bm, "shield", B_MATS, local_to_godot=Mfs, mat=BI["paint"], uvw=1.2), "Gun")
    MfsN = np.array(Mfs)
    sx_, sy_, sz_ = MfsN[:3, 0], MfsN[:3, 1], MfsN[:3, 2]
    so = MfsN[:3, 3]
    for sgn in (1, -1):
        # side cheek plates, angled outward-aft
        a0 = so + sx_ * sgn * 0.55
        a1 = so + sx_ * sgn * 0.5 + sy_ * H
        back = np.array([sgn * 0.12, 0.0, -0.62])
        poly3 = [a0, a0 + back, a1 + back * 0.55 + np.array([0, -0.1, 0]), a1]
        n_ = nrm(np.cross(poly3[1] - poly3[0], poly3[3] - poly3[0]))
        loc_x = nrm(poly3[1] - poly3[0])
        loc_y = nrm(np.cross(n_, loc_x))
        poly2 = [(float(np.dot(p - a0, loc_x)), float(np.dot(p - a0, loc_y))) for p in poly3]
        bm = slab_bm(poly2, 0.025, 0.005)
        tag(bm_to_object(bm, "cheekplate", B_MATS, local_to_godot=frame_m(a0 - n_ * 0.0125 * sgn, loc_x, loc_y), mat=BI["paint"]), "Gun")
        bolts_line(mb, so + sx_ * sgn * 0.5 + sy_ * 0.06 + sz_ * 0.03, so + sx_ * sgn * 0.47 + sy_ * (H - 0.06) + sz_ * 0.03, 5, sz_,
                   0.01, BI["paint"])
    bolts_line(mb, so - sx_ * 0.48 + sy_ * 0.05 + sz_ * 0.03, so + sx_ * 0.48 + sy_ * 0.05 + sz_ * 0.03, 7, sz_, 0.01, BI["paint"])
    TP = GP + np.array([0.0, 0.42, 0.02])
    # cradle cheeks + trunnion bearings
    for sgn in (1, -1):
        poly = [(-0.28, 0.0), (0.26, 0.0), (0.16, 0.48), (-0.08, 0.5), (-0.24, 0.3)]
        bm = slab_bm(poly, 0.025, 0.006)
        M = Matrix(((0, 0, 1, sgn * 0.15 - 0.0125), (0, 1, 0, GP[1] + 0.04), (1, 0, 0, GP[2]), (0, 0, 0, 1)))
        tag(bm_to_object(bm, "cradle", B_MATS, local_to_godot=M, mat=BI["gun"]), "Gun")
        lathe(mb, TP + np.array([sgn * 0.16, 0, 0]), (sgn, 0, 0), [(0.0, 0.0), (0.05, 0.0), (0.055, 0.015), (0.045, 0.04), (0.0, 0.041)],
              12, mat=BI["gun"])
    # elevation and training handwheels, gunner's shoulder pads, seat
    for sgn, hy in ((1, 0.28), (-1, 0.22)):
        hw_c = GP + np.array([sgn * 0.3, hy, -0.18])
        lathe(mb, hw_c - np.array([sgn * 0.12, 0, 0]), (sgn, 0, 0), [(0.0, 0.0), (0.018, 0.0), (0.018, 0.12), (0.0, 0.121)], 8,
              mat=BI["gun"])
        pth = [hw_c + np.array([0, 0.12 * math.cos(2 * math.pi * k / 16), 0.12 * math.sin(2 * math.pi * k / 16)]) for k in range(16)]
        tube(mb, pth, 0.011, 6, BI["gun"], closed=True, caps=(False, False))
        for k in range(3):
            a = 2 * math.pi * k / 3
            tube(mb, [hw_c, hw_c + np.array([0, 0.115 * math.cos(a), 0.115 * math.sin(a)])], 0.007, 5, BI["gun"])
        lathe(mb, hw_c + np.array([0, 0.1, 0.06]), (sgn, 0, 0), [(0.0, 0.0), (0.014, 0.0), (0.016, 0.07), (0.0, 0.072)], 8, mat=BI["black"])
        tube(mb, [GP + np.array([sgn * 0.25, 0.04, -0.3]), GP + np.array([sgn * 0.36, 0.25, -0.42])], 0.02, 6, BI["gun"])
        lathe(mb, GP + np.array([sgn * 0.36, 0.25, -0.42]), (0, 1, 0), [(0.0, 0.0), (0.12, 0.0), (0.12, 0.04), (0.0, 0.05)], 12,
              mat=BI["black"])
    tag(mb.to_object("Gun", B_MATS), "Gun")
    PIVOT["Gun"] = (GP, None)
    # --- GunBarrel
    mb = MB(uvw=1.4)
    Lb = 1.6
    lathe(mb, TP + np.array([0, 0, -0.1]), (0, 0, 1),
          [(0.0, 0.0), (0.075, 0.0), (0.075, 0.2), (0.062, 0.22), (0.058, 0.3), (0.05, 0.32), (0.048, Lb * 0.5),
           (0.042, Lb - 0.05), (0.046, Lb - 0.04), (0.046, Lb - 0.02), (0.04, Lb)], 16, mat=BI["gun"], ref=np.array([0, 1.0, 0]))
    # muzzle brake: drum with side ports
    mzb = TP + np.array([0, 0, Lb - 0.1])
    lathe(mb, mzb, (0, 0, 1), [(0.0, 0.0), (0.06, 0.0), (0.065, 0.01), (0.065, 0.06), (0.06, 0.065), (0.06, 0.1), (0.065, 0.105),
                               (0.065, 0.15), (0.058, 0.16), (0.03, 0.16), (0.03, 0.14)], 14, mat=BI["gun"], ref=np.array([0, 1.0, 0]))
    # breech block + recoil cylinders
    boxB("breech", TP + np.array([0, 0.0, -0.32]), (0.2, 0.2, 0.36), mat="gun", bevel=0.015, part="GunBarrel")
    boxB("breechlever", TP + np.array([0.12, 0.05, -0.38]), (0.03, 0.03, 0.24), mat="gun", bevel=0.005, part="GunBarrel")
    for sgn in (1, -1):
        lathe(mb, TP + np.array([sgn * 0.06, -0.1, -0.35]), (0, 0, 1), [(0.0, 0.0), (0.035, 0.0), (0.035, 0.75), (0.028, 0.78),
                                                                       (0.0, 0.781)], 10, mat=BI["gun"], ref=np.array([0, 1.0, 0]))
    lathe(mb, TP, (1, 0, 0), [(0.0, -0.17), (0.035, -0.17), (0.035, 0.17), (0.0, 0.171)], 10, mat=BI["steel"])
    # sight arm
    boxB("sightarm", TP + np.array([-0.16, 0.12, 0.05]), (0.025, 0.025, 0.3), mat="gun", bevel=0.004, part="GunBarrel")
    lathe(mb, TP + np.array([-0.16, 0.12, 0.2]), (0, 0, 1), [(0.0, -0.02), (0.025, -0.02), (0.025, 0.02), (0.0, 0.021)], 8,
          mat=BI["black"])
    tag(mb.to_object("GunBarrel", B_MATS), "GunBarrel")
    PIVOT["GunBarrel"] = (TP, None)
    EMPTIES["Muzzle"] = (TP + np.array([0, 0, Lb - 0.1 + 0.16]), "GunBarrel")


# ================================================================ LE GOELAND
def build_goeland():
    global DECK_TOP
    SOLE = -0.2
    HS = np.array([-0.42, SOLE, -0.2])
    HUB = HS + np.array([0.0, 1.18, 0.46])
    EMPTIES["HelmStand"] = (HS, None)
    Z_BH = 0.8          # cuddy bulkhead / windscreen
    Z_AFT = -2.75       # aft deck front edge
    CB = 0.12           # covering board width
    def x_out(z):
        return half_width(z)
    def deck_edge(z):
        return max(x_out(z) - CB + 0.002, 0.02)
    def deck_top(z, x=0.0, camber=0.035):
        e = deck_edge(z)
        return sheer_y(z) + 0.018 + camber * (1.0 - min((x / e) ** 2, 1.0))
    DECK_TOP = deck_top
    log("goeland hull")
    mb = MB()
    build_skin(mb, AI["hull"], beads=(), ncol=26)
    build_bow_cap(mb, AI["hull"], protrude=0.028)
    build_keel_stem(mb, AI["hull"], width=0.03, depth=0.026, w=0.6)
    parts_a.append(mb.to_object("skin", A_MATS))
    mb = MB()
    build_inner(mb, AI["inner"], lambda z: SOLE - 0.02, STERN_Z + 0.035, Z_BH + 0.02, -0.022, ncol=5, w=0.8)
    build_inner(mb, AI["inner"], lambda z: -0.07, Z_BH + 0.02, BOW_Z - 0.05, -0.022, ncol=4, w=0.25)
    # covering boards (varnished mahogany) along the sheer
    pts, frames = [], []
    for z in [STERN_Z + 0.002] + [z for z in ZS if STERN_Z + 0.002 < z < BOW_Z - 0.004] + [BOW_Z - 0.004]:
        p = env(z, 1.0)
        pts.append(p)
        frames.append((outward_h(z), np.array([0.0, 1.0, 0.0])))
    cbp = [(-CB, -0.012), (-CB, 0.018), (0.0, 0.018), (0.006, 0.014), (0.008, 0.004), (0.008, -0.012)]
    sweep(mb, pts, frames, cbp, caps=(True, True), mat=AI["mahog"], mirror=1, w=1.0,
          gofs=np.array([0.0, 0.05, 0.1]))
    # cockpit coaming on the inner edge of the side decks
    pts2, fr2 = [], []
    for z in [Z_AFT] + [z for z in ZS if Z_AFT < z < Z_BH] + [Z_BH]:
        pts2.append(env(z, 1.0))
        fr2.append((outward_h(z), np.array([0.0, 1.0, 0.0])))
    sweep(mb, pts2, fr2, [(-CB - 0.02, -0.05), (-CB - 0.02, 0.06), (-CB - 0.012, 0.068), (-CB, 0.068), (-CB, -0.05)],
          closed_prof=False, caps=(True, True), mat=AI["mahog"], mirror=1)
    # foredeck and aft deck (cream, mirrored halves)
    zf = [Z_BH] + [z for z in ZS if Z_BH < z < BOW_Z - 0.02] + [BOW_Z - 0.02]
    deck_slab(mb, zf, lambda z: sheer_y(z) + 0.018, deck_edge, 0.025, AI["deck"], ncol=7, camber=0.035, w=0.9)
    za = [STERN_Z + 0.01] + [z for z in ZS if STERN_Z + 0.01 < z < Z_AFT] + [Z_AFT]
    deck_slab(mb, za, lambda z: sheer_y(z) + 0.018, deck_edge, 0.025, AI["deck"], ncol=6, camber=0.025, w=0.9)
    parts_a.append(mb.to_object("inner_decks", A_MATS))
    # king plank (foredeck) and aft deck king plank
    for (z0_, z1_) in ((2.42, BOW_Z - 0.03), (STERN_Z + 0.01, Z_AFT)):
        zz = np.linspace(z0_, z1_, 10)
        pth = [np.array([0.0, deck_top(z, 0.0, 0.035 if z0_ > 0 else 0.025) + 0.002, z]) for z in zz]
        fr = [(np.array([1.0, 0, 0]), np.array([0, 1.0, 0]))] * len(pth)
        mb = MB()
        sweep(mb, pth, fr, [(-0.05, -0.006), (-0.05, 0.0), (-0.046, 0.003), (0.046, 0.003), (0.05, 0.0), (0.05, -0.006)],
              caps=(True, True), mat=AI["mahog_plain"])
        parts_a.append(mb.to_object("kingplank", A_MATS))
    bow_top_plate(BI["chrome"], sheer_y(BOW_Z) + 0.024, set_b=True, protrude=0.028, back=0.14, thick=0.012)
    # transom (mahogany) + its covering board
    build_transom("mahog_plain", "mahog_plain", thick=0.035, off=0.006)
    ts = sheer_y(STERN_Z)
    xh = x_out(STERN_Z)
    pth = [np.array([x, ts + 0.03 * (1 - (x / (xh + 0.01)) ** 2) + 0.02, STERN_Z + 0.03]) for x in np.linspace(-xh - 0.006, xh + 0.006, 15)]
    fr = [(np.array([0, 0, -1.0]), np.array([0, 1.0, 0]))] * len(pth)
    mb = MB()
    sweep(mb, pth, fr, [(-0.09, -0.016), (-0.09, 0.0), (0.03, 0.0), (0.038, -0.006), (0.04, -0.016)], caps=(True, True),
          mat=AI["mahog"])
    parts_a.append(mb.to_object("transomcap", A_MATS))
    transom_text("GOELAND", 0.12, ts - 0.2, AI["gold"], spacing=1.3)
    # ---- cockpit sole (teak slats)
    log("goeland cockpit")
    def inner_x(z, y):
        x = hull_x_at_y(z, y, -0.024)
        return x if x is not None else 0.0
    SL_W, SL_T, GAP = 0.085, 0.02, 0.012
    for i in range(12):
        xc = (i + 0.5) * (SL_W + GAP)
        zin = [z for z in np.arange(Z_AFT - 0.05, Z_BH + 0.01, 0.01) if inner_x(z, SOLE - SL_T) > xc + SL_W / 2 + 0.005]
        if not zin:
            continue
        za_, zb_ = min(zin), max(zin)
        boxA("slat", np.array([xc, SOLE - SL_T / 2, (za_ + zb_) * 0.5]), (zb_ - za_, SL_W, SL_T), xdir=(0, 0, 1), ydir=(1, 0, 0),
             mat="teak", bevel=0.003, mirror=1, uvw=0.8)
    # ---- cuddy bulkhead (+ trunk aft face) with the companionway to port
    Y_CT = 0.95
    wt0 = deck_edge(Z_BH) - 0.13
    def wt(z):
        return min(wt0, x_out(z) - 0.3)
    CW = (0.1, 0.6)
    ys = np.linspace(SOLE - 0.02, deck_top(Z_BH, 0.95, 0.0) - 0.03, 8)
    for sgn in (-1, 1):
        inner = [(sgn * (inner_x(Z_BH, y) - 0.004), y) for y in ys]
        yd = deck_top(Z_BH, wt0, 0.035)
        if sgn < 0:
            poly = [(CW[0], SOLE - 0.02)] + inner + [(sgn * wt0, ys[-1]), (sgn * wt0, Y_CT), (CW[0], Y_CT)]
        else:
            poly = [(CW[1], SOLE - 0.02)] + inner + [(sgn * wt0, ys[-1]), (sgn * wt0, Y_CT), (CW[1], Y_CT)]
        if sgn > 0:
            poly = list(reversed(poly))
        slabA("bulkhead", poly, 0.025, Matrix(((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, Z_BH - 0.012), (0, 0, 0, 1))), "mahog", 0.005,
              uvw=1.1)
    boxA("sill", np.array([(CW[0] + CW[1]) * 0.5, SOLE + 0.09, Z_BH]), (CW[1] - CW[0], 0.22, 0.025), mat="mahog", bevel=0.005)
    boxA("lintel", np.array([(CW[0] + CW[1]) * 0.5, Y_CT - 0.025, Z_BH]), (CW[1] - CW[0], 0.05, 0.025), mat="mahog", bevel=0.005)
    # cuddy floor + berths (seen through the companionway)
    boxA("cuddysole", np.array([0.0, -0.06, 1.55]), (0.9, 0.025, 1.4), mat="teak", bevel=0.004, uvw=0.4)
    for sgn in (1, -1):
        boxA("berth", np.array([sgn * 0.42, 0.16, 1.5]), (0.55, 0.12, 1.25), mat="dark", bevel=0.03, uvw=0.3)
    # ---- cabin trunk (varnished sides, cream top with crown)
    plan = []
    zz = list(np.linspace(Z_BH, 2.1, 8))
    for z in zz:
        plan.append(np.array([wt(z), 0.0, z]))
    wf = wt(2.1)
    for k in range(1, 7):
        a = math.pi * 0.5 * k / 6
        plan.append(np.array([wf * math.cos(a), 0.0, 2.1 + 0.32 * math.sin(a)]))
    full = [np.array([-p[0], 0, p[2]]) for p in plan] + [np.array([p[0], 0, p[2]]) for p in reversed(plan[:-1])]
    full = full[::-1]
    # walk from starboard aft, round the front, to port aft
    full = [np.array([-p[0], 0, p[2]]) for p in plan] + [np.array([p[0], 0, p[2]]) for p in reversed(plan[:-1])]
    full = list(reversed(full))
    pth, frs, hs = [], [], []
    for i, p in enumerate(full):
        t = nrm(full[min(i + 1, len(full) - 1)] - full[max(i - 1, 0)])
        out = nrm(np.cross(t, np.array([0, 1.0, 0])))
        if np.dot(out, np.array([p[0], 0, p[2] - 1.4])) < 0:
            out = -out
        yb = deck_top(p[2], p[0]) - 0.01
        pth.append(np.array([p[0], yb, p[2]]))
        frs.append((out, np.array([0, 1.0, 0])))
        hs.append(Y_CT - yb)
    mb = MB(uvw=1.1)
    sweep(mb, pth, frs, [(-0.024, 0.0), (0.0, 0.0), (0.0, 1.0), (-0.024, 1.0)], caps=(True, True), mat=AI["mahog"],
          scale_fn=lambda i: (1.0, hs[i]), gofs=np.array([0.0, 0.05, 0.0]))
    parts_a.append(mb.to_object("trunk", A_MATS))
    top_poly = [(p[0] + np.sign(p[0]) * 0.0, p[2]) for p in full]
    top_poly = [(x * 1.03, z) for (x, z) in top_poly]
    slabA("cabintop", [(x, -z) for (x, z) in top_poly], 0.03, Matrix(((1, 0, 0, 0), (0, 0, 1, Y_CT), (0, -1, 0, 0), (0, 0, 0, 1))),
          "cabin", 0.008, crown=lambda x, y: 0.04 * (1 - (x / (wt0 * 1.03)) ** 2))
    # sliding hatch over the companionway
    boxA("hatch", np.array([(CW[0] + CW[1]) * 0.5, Y_CT + 0.075, Z_BH + 0.3]), (CW[1] - CW[0] + 0.06, 0.03, 0.5), mat="mahog", bevel=0.008)
    for sgn in (0, 1):
        boxA("hatchrail", np.array([CW[sgn] + (-0.04 if sgn == 0 else 0.04), Y_CT + 0.055, Z_BH + 0.45]), (0.03, 0.03, 0.85),
             mat="mahog", bevel=0.006)
    # ---- helm console (mahogany pod), seats, engine box
    prof, AX, FACE_P, fd, f_top, f_bot = console_profile(HUB, SOLE - 0.01, Z_BH - 0.012, top_y=Y_CT - 0.005)
    slabA("console", [(z, y) for (z, y) in prof], 0.5, Matrix(((0, 0, 1, HS[0] - 0.25), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1))),
          "mahog", 0.01, uvw=1.3)
    def seat(cx, z0_, z1_, width, top_y, back=True, back_h=0.42, tilt=0.25, base_w=None):
        bw = (width - 0.04) if base_w is None else base_w
        boxA("seatbase", np.array([cx, (SOLE + top_y - 0.09) * 0.5, (z0_ + z1_) * 0.5 + 0.03]), (bw, top_y - 0.09 - SOLE, z1_ - z0_ - 0.08),
             mat="mahog", bevel=0.006, uvw=0.7)
        boxB("cushion", np.array([cx, top_y - 0.05, (z0_ + z1_) * 0.5]), (width, 0.1, z1_ - z0_), mat="leather", bevel=0.035, uvw=1.0)
        if back:
            c = np.array([cx, top_y + back_h * 0.5 - 0.02, z0_ + 0.06])
            boxB("backrest", c, (width, back_h, 0.1), ydir=(0, math.cos(tilt), -math.sin(tilt)), mat="leather", bevel=0.035)
    seat(-0.42, -1.02, -0.58, 0.62, 0.24)
    seat(0.42, -1.02, -0.58, 0.62, 0.24)
    xr = inner_x(-2.5, 0.2) - 0.03
    # the hull narrows towards the sole: size the bench base on the narrowest inner half-width
    xb = min(inner_x(z, SOLE + 0.01) for z in np.linspace(-2.72, -2.25, 6)) - 0.025
    seat(0.0, -2.72, -2.25, 2 * xr, 0.24, back_h=0.36, tilt=0.18, base_w=2 * xb)
    # engine box
    ez0, ez1, ey = -2.05, -1.15, 0.28
    boxA("enginebox", np.array([0.0, (SOLE + ey) * 0.5, (ez0 + ez1) * 0.5]), (0.72, ey - SOLE, ez1 - ez0), mat="mahog", bevel=0.012, uvw=1.1)
    boxA("enginelid", np.array([0.0, ey + 0.015, (ez0 + ez1) * 0.5]), (0.76, 0.03, ez1 - ez0 + 0.04), mat="mahog_plain", bevel=0.01)
    # ---- windscreen (chrome frame, glass) on the cabin top's aft edge
    mb = MB(uvw=1.2)
    wy0 = Y_CT + 0.03
    wh = 0.3
    rake = 0.13
    xs_ = [-wt0 * 0.97, -0.46, 0.46, wt0 * 0.97]
    zbase = [Z_BH + 0.12, Z_BH + 0.06, Z_BH + 0.06, Z_BH + 0.12]
    zbase = [Z_BH + 0.18, Z_BH + 0.06, Z_BH + 0.06, Z_BH + 0.18]
    def yct(x):
        return Y_CT + 0.03 + 0.04 * (1 - (x / (wt0 * 1.03)) ** 2)
    corners_b = [np.array([x, yct(x), z]) for x, z in zip(xs_, zbase)]
    corners_t = [c + np.array([0, wh, -rake]) for c in corners_b]
    for cb_, ct_ in zip(corners_b, corners_t):
        tube(mb, [cb_ - np.array([0, 0.01, 0]), ct_], 0.013, 8, BI["chrome"], caps=(False, True))
    tube(mb, corners_t, 0.014, 8, BI["chrome"], caps=(True, True))
    tube(mb, [c + np.array([0, 0.008, 0]) for c in corners_b], 0.011, 6, BI["chrome"], caps=(True, True))
    for k in range(3):
        a, b = corners_b[k], corners_b[k + 1]
        c_, d_ = corners_t[k + 1], corners_t[k]
        q = [a + (b - a) * 0.01 + np.array([0, 0.01, 0]), b - (b - a) * 0.01 + np.array([0, 0.01, 0]), c_ - (c_ - d_) * 0.01, d_ + (c_ - d_) * 0.01]
        n = nrm(np.cross(q[1] - q[0], q[3] - q[0]))
        if n[2] < 0:
            q = q[::-1]
            n = -n
        ids = [GLASS.vert(p) for p in q]
        GLASS.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0, 0)] * 4, 0.5, 0, n)
        ids = [GLASS.vert(p - n * 0.004) for p in q]
        GLASS.face(ids, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0, 0)] * 4, 0.5, 0, -n)
    # chrome grab rails on the cabin top
    for sgn in (1, -1):
        x = sgn * (wt0 - 0.12)
        z0_, z1_ = 1.15, 1.95
        pth = [np.array([x, yct(x) + 0.004, z0_]), np.array([x, yct(x) + 0.05, z0_ + 0.04]), np.array([x, yct(x) + 0.05, z1_ - 0.04]),
               np.array([x, yct(x) + 0.004, z1_])]
        tube(mb, chaikin(pth, 1), 0.011, 6, BI["chrome"])
        # portholes on the trunk sides
        for zp in (1.25, 1.75):
            xo = wt(zp) + 0.001
            yc = (deck_top(zp, xo) + Y_CT) * 0.5
            lathe(mb, np.array([sgn * xo, yc, zp]), (sgn, 0, 0), [(0.075, 0.0), (0.078, 0.006), (0.07, 0.016), (0.055, 0.017),
                                                                  (0.052, 0.012)], 16, mat=BI["chrome"])
            lathe(mb, np.array([sgn * xo, yc, zp]), (sgn, 0, 0), [(0.052, 0.012), (0.0, 0.008)], 16, mat=BI["lens_w"])
    # ---- console instruments
    helm_shaft(mb, HUB, AX, BI["chrome"])
    for k, gx_ in enumerate((-0.15, 0.15)):
        gauge(mb, FACE_P + np.array([gx_, 0.0, 0.0]) + fd * 0.0 - AX * 0.002, -AX, 0.038, "chrome")
    gauge(mb, FACE_P + np.array([0.0, 0.0, 0.0]) - fd * 0.21 - AX * 0.002, -AX, 0.03, "chrome")
    gauge(mb, FACE_P + np.array([0.16, 0.0, 0.0]) - fd * 0.21 - AX * 0.002, -AX, 0.025, "chrome")
    gauge(mb, FACE_P + np.array([-0.16, 0.0, 0.0]) - fd * 0.21 - AX * 0.002, -AX, 0.025, "chrome")
    tb = np.array([HS[0] - 0.25, HUB[1] - 0.15, HUB[2] + 0.28])
    lathe(mb, tb, (-1, 0, 0), [(0.0, 0.0), (0.05, 0.0), (0.05, 0.025), (0.04, 0.035), (0.0, 0.036)], 12, mat=BI["chrome"])
    d = nrm(np.array([-0.1, 0.95, -0.3]))
    lathe(mb, tb + np.array([-0.03, 0, 0]), d, [(0.0, 0.0), (0.008, 0.0), (0.006, 0.15), (0.0, 0.151)], 8, mat=BI["chrome"])
    lathe(mb, tb + np.array([-0.03, 0, 0]) + d * 0.15, d, [(0.0, -0.01), (0.018, -0.005), (0.02, 0.012), (0.014, 0.03), (0.0, 0.033)],
          10, mat=BI["black"])
    # ---- engine box details: chrome louvres, handles, hinges
    for sgn in (1, -1):
        for k in range(5):
            zc = -1.85 + k * 0.12
            tube(mb, [np.array([sgn * 0.363, 0.0, zc]), np.array([sgn * 0.363, 0.13, zc + 0.0])], 0.009, 6, BI["chrome"])
        tube(mb, [np.array([sgn * 0.2, ey + 0.03, ez0 - 0.02]), np.array([sgn * 0.2, ey + 0.06, ez0 - 0.02]),
                  np.array([sgn * 0.1, ey + 0.06, ez0 - 0.02]), np.array([sgn * 0.1, ey + 0.03, ez0 - 0.02])], 0.007, 6, BI["chrome"])
    for xx in (-0.25, 0.25):
        lathe(mb, np.array([xx - 0.06, ey + 0.032, ez1 + 0.022]), (1, 0, 0), [(0.0, 0.0), (0.012, 0.0), (0.012, 0.12), (0.0, 0.121)],
              8, mat=BI["chrome"])
    # ---- deck hardware: cleats, bow light, stern light pole, exhausts, rub rail, stem band
    horn_cleat(mb, np.array([0.0, deck_top(3.3) + 0.005, 3.3]), (0, 0, 1), (0, 1, 0), 0.15, BI["chrome"])
    for sgn in (1, -1):
        for zc in (-3.0, -0.95, 2.5):
            xc = sgn * (x_out(zc) - CB * 0.5)
            horn_cleat(mb, np.array([xc, sheer_y(zc) + 0.018, zc]), (0, 0, 1), (0, 1, 0), 0.13, BI["chrome"])
    blz = 3.05
    bly = deck_top(blz) + 0.003
    lathe(mb, np.array([0.0, bly, blz]), (0, 1, 0), [(0.0, 0.0), (0.05, 0.0), (0.05, 0.01), (0.025, 0.03), (0.02, 0.09),
                                                    (0.0, 0.091)], 12, mat=BI["chrome"])
    bc = np.array([0.0, bly + 0.13, blz])
    lathe(mb, bc - np.array([0, 0, 0.07]), (0, 0, 1), [(0.0, 0.0), (0.04, 0.0), (0.045, 0.03), (0.04, 0.09), (0.02, 0.13), (0.0, 0.14)],
          12, mat=BI["chrome"])
    for sgn, lens in ((1, "lens_r"), (-1, "lens_g")):
        lathe(mb, bc + np.array([sgn * 0.035, 0, 0.02]), (sgn, 0, 0.35), [(0.0, 0.0), (0.028, 0.0), (0.022, 0.015), (0.0, 0.018)], 10,
              mat=BI[lens])
    slz = -3.05
    sly = deck_top(slz, 0.0, 0.025)
    lathe(mb, np.array([0.0, sly, slz]), (0, 1, 0), [(0.0, 0.0), (0.045, 0.0), (0.045, 0.012), (0.02, 0.03), (0.016, 0.06),
                                                    (0.011, 0.95), (0.0, 0.951)], 10, mat=BI["chrome"])
    ltop = sly + 0.95
    lathe(mb, np.array([0.0, ltop, slz]), (0, 1, 0), [(0.0, -0.005), (0.03, -0.005), (0.034, 0.01), (0.034, 0.02)], 12, mat=BI["chrome"])
    lathe(mb, np.array([0.0, ltop, slz]), (0, 1, 0), [(0.034, 0.02), (0.042, 0.05), (0.042, 0.09), (0.03, 0.12)], 12, mat=BI["lens_w"])
    lathe(mb, np.array([0.0, ltop, slz]), (0, 1, 0), [(0.03, 0.12), (0.036, 0.125), (0.03, 0.14), (0.0, 0.15)], 12, mat=BI["chrome"])
    EMPTIES["LanternLight"] = (np.array([0.0, ltop + 0.07, slz]), None)
    for sgn in (1, -1):
        ex = np.array([sgn * 0.42, 0.16, STERN_Z])
        lathe(mb, ex + np.array([0, 0, 0.03]), (0, 0, -1), [(0.0, 0.0), (0.052, 0.0), (0.052, 0.035), (0.062, 0.045), (0.062, 0.058),
                                                            (0.046, 0.06), (0.046, 0.02), (0.0, 0.02)], 14, mat=BI["chrome"])
    EMPTIES["Exhaust"] = (np.array([0.42, 0.16, STERN_Z - 0.06]), None)
    rope_coil(mb, np.array([0.5, deck_top(-3.2, 0.5, 0.025) + 0.003, -3.12]), 0.11, 3.0, 0.009, mat=BI["rope"],
              tail=np.array([x_out(-3.0) - CB * 0.5, sheer_y(-3.0) + 0.04, -3.0]))
    tag(mb.to_object("goeland_fit", B_MATS))
    # rub rail: varnished strip with a chrome half-round cap, just under the covering board
    mb = MB(uvw=0.7)
    pts, frames = sheer_path(STERN_Z + 0.015, BOW_Z - 0.03, sn_off=0.03)
    sweep(mb, pts, frames, [(-0.02, 0.0), (-0.02, 0.012), (0.02, 0.012), (0.02, 0.0)], closed_prof=False, caps=(True, True),
          mat=BI["wood"], mirror=1)
    pts2 = [p + f[1] * 0.012 for p, f in zip(pts, frames)]
    sweep(mb, pts2, frames, [(-0.009, 0.0), (-0.007, 0.006), (0.0, 0.009), (0.007, 0.006), (0.009, 0.0)], closed_prof=False,
          caps=(True, True), mat=BI["chrome"], mirror=1)
    # stem band (chrome) from the waterline to the deck
    sp = [np.array([0.0, y, BOW_Z + 0.026]) for y in np.linspace(WL - 0.02, sheer_y(BOW_Z) + 0.02, 8)]
    fr = [(np.array([1.0, 0, 0]), np.array([0, 0, 1.0]))] * len(sp)
    sweep(mb, sp, fr, [(-0.009, 0.0), (-0.007, 0.006), (0.0, 0.009), (0.007, 0.006), (0.009, 0.0)], closed_prof=False,
          caps=(True, True), mat=BI["chrome"])
    tag(mb.to_object("rubrail", B_MATS))
    # ---- drive: prop, shaft, strut, rudder (bronze)
    pp = np.array([0.0, keel_y(-2.8) - 0.05 - 0.19, -2.8])
    build_prop(pp, 0.19, 3, BI["bronze"])
    mb = MB()
    build_shaft(mb, pp, 0.19 * 0.75, -1.85, -2.58, 0.022, BI["bronze"], BI["bronze"])
    tag(mb.to_object("shaft", B_MATS))
    build_rudder(np.array([0.0, keel_y(-3.1), -3.1]), 0.28, 0.46, 0.045, BI["bronze"])
    build_wheel(HUB, "launch")


# ================================================================ build the selected boat
DECK_Y = DECK_TOP = DECK_EDGE = None
globals()["build_" + BOAT]()

if os.environ.get("FLEET_STATS"):
    def _tc(o):
        o.data.calc_loop_triangles()
        return len(o.data.loop_triangles)
    agg = {}
    for o in parts_a + parts_b:
        k = ("A:" if o in parts_a else "B:") + o.name.split(".")[0]
        agg[k] = agg.get(k, 0) + _tc(o)
    for k, v in sorted(agg.items(), key=lambda kv: -kv[1])[:40]:
        log("  %-24s %6d" % (k, v))
hull = join(parts_a, "Hull")
fit = join(parts_b, "SetB")
glass_ob = GLASS.to_object("Glass", [glass_mat]) if GLASS.f else None


def tri_count(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


log("tris: hull(half) %d  setB %d" % (tri_count(hull), tri_count(fit)))

# ================================================================ UVs
log("uv pack")
pack_uvs(hull, 0.002)
pack_uvs(fit, 0.0025)
mirror_flagged(hull)
mirror_flagged(fit)
finish_normals(hull, 50)
log("hull tris (full)", tri_count(hull))


# ================================================================ rendering (preview / beauty)
L_B = BOW_Z - STERN_Z
HS_POS = EMPTIES["HelmStand"][0]


def setup_render_scene(dummy=True):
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
    wl_z = np.linspace(STERN_Z, BOW_Z, 160)
    wl_x = np.array([hull_x_at_y(z, WL) or 0.0 for z in wl_z])
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=300, y_segments=300, size=13.0 * SZ)
    dead = []
    for f in bm.faces:
        c = f.calc_center_median()
        gz = -c.y
        if STERN_Z - 0.03 < gz < BOW_Z + 0.03 and abs(c.x) < np.interp(gz, wl_z, wl_x) + 0.01:
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bmesh.ops.translate(bm, vec=Vector((0, 0, WL)), verts=bm.verts)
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
    if dummy and os.environ.get("FLEET_DUMMY", "1") != "0":
        # 1.75 m helmsman stand-in (capsule r 0.2) + arms to the wheel grips
        dm = MB()
        lathe(dm, HS_POS, (0, 1, 0), [(0.0, 0.0), (0.12, 0.0), (0.18, 0.08), (0.2, 0.25), (0.2, 1.4), (0.17, 1.5),
                                      (0.12, 1.55), (0.1, 1.6), (0.11, 1.68), (0.06, 1.74), (0.0, 1.75)], 16, mat=0)
        hub, Wn = PIVOT["WheelSpin"]
        for sgn in (1, -1):
            sh = HS_POS + np.array([sgn * 0.19, 1.42, 0.05])
            grip = (Wn @ np.array([sgn * 0.22 * math.cos(0.5), 0.22 * math.sin(0.5), 0.0, 1.0]))[:3]
            el = (sh + grip) * 0.5 + np.array([sgn * 0.08, -0.12, -0.05])
            tube(dm, [sh, el, grip], 0.045, 8, 0)
        dmat, dnb = new_mat("dummy")
        p = dnb.node("ShaderNodeBsdfPrincipled")
        p.inputs["Base Color"].default_value = (0.6, 0.25, 0.1, 1)
        o = dnb.node("ShaderNodeOutputMaterial")
        dnb.l.new(p.outputs[0], o.inputs["Surface"])
        dm.to_object("dummy", [dmat])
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


k_ = L_B / 5.1
VIEWS = {
    "three_quarter": ((4.4 * k_, 2.4 * k_, 4.7 * k_), (0.0, 0.5, 0.1), 42),
    "side": ((-6.2 * k_, 0.9 * k_, 0.2), (0.0, 0.6, 0.1 * k_), 40),
    "back34": ((-3.9 * k_, 2.3 * k_, -4.5 * k_), (0.0, 0.6, -0.4 * k_), 40),
    "bow": ((1.6 * k_, 1.1 * k_, 4.3 * k_), (0.0, 0.8, 1.9 * k_), 45),
    "top": ((1.3 * k_, 4.2 * k_, -3.2 * k_), (0.0, 0.0, 0.2 * k_), 34),
    "helm": (tuple(HS_POS + np.array([0.3, 1.95, -2.1])), tuple(HS_POS + np.array([0.0, 1.0, 0.4])), 40),
    "helm_side": (tuple(HS_POS + np.array([3.2, 1.4, 0.3])), tuple(HS_POS + np.array([0.0, 1.0, 0.2])), 40),
    "under": ((3.0 * k_, -0.6, -2.6 * k_), (0.0, -0.5, -1.6 * k_), 40),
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
    only = os.environ.get("FLEET_VIEWS", "three_quarter,side,back34,helm").split(",")
    for v in only:
        render_view(co_, v, os.path.join(PREVIEW, "%s_%s.png" % (BOAT, v)), int(os.environ.get("FLEET_W", "960")),
                    int(os.environ.get("FLEET_H", "540")), int(os.environ.get("FLEET_SPP", "16")))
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
        bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=12, use_clear=True, target="IMAGE_TEXTURES")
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
    # lettering sits on the mirrored hull skin (shared UVs): move it away during the AO bake,
    # otherwise each side receives a reversed ghost of the other side's letters
    me = ob.data
    let_idx = {i for i, m in enumerate(me.materials) if m and m.name in ("A_white", "A_gold")}
    let_verts = sorted({v for p in me.polygons if p.material_index in let_idx for v in p.vertices})
    for v in let_verts:
        me.vertices[v].co.z -= 50.0
    ao_img = bake(ob, mats, "ao", ao_size, 8 if QUICK else 160, True)
    for v in let_verts:
        me.vertices[v].co.z += 50.0
    ao_img.scale(size, size)
    ao = px(ao_img)[..., 0]
    ao = np.clip(blur(ao, 1), 0, 1)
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
    normal.name = label + "_normal"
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
ia = bake_set(hull, A_MATS, TEX_A, "hull")
log("bake set B")
ib_ = bake_set(fit, B_MATS, TEX_B, "fittings")
MAT_A = final_material(LABEL + "Hull", *ia)
MAT_B = final_material(LABEL + "Fittings", *ib_)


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
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != PART[part]], context="FACES")
    bm.to_mesh(me)
    bm.free()
    if len(me.polygons) == 0:
        return None
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob


NODES = {}
for part in PART:
    ob = extract(fit, part, part)
    if ob is not None:
        NODES[part] = ob
bpy.data.objects.remove(fit)
for part, ob in NODES.items():
    if part == "Fittings":
        continue
    pos, basis = PIVOT[part]
    M = godot_xform(pos, [basis[:3, 0], basis[:3, 1], basis[:3, 2]] if basis is not None else None)
    ob.data.transform(M.inverted())
    ob.matrix_world = M
for child, par in (("GunBarrel", "Gun"), ("Harpoon", "GunBarrel")):
    if child in NODES and par in NODES:
        NODES[child].parent = NODES[par]
        NODES[child].matrix_parent_inverse = NODES[par].matrix_world.inverted()
for ob in NODES.values():
    finish_normals(ob, 50)
    assign_single(ob, MAT_B)
assign_single(hull, MAT_A)
export_obs = [hull] + list(NODES.values())
if glass_ob is not None:
    finish_normals(glass_ob, 30)
    export_obs.append(glass_ob)
for ob in export_obs:
    for nm_ in ("gpos", "pid", "mirror", "part", "uvw"):
        a = ob.data.attributes.get(nm_)
        if a is not None:
            ob.data.attributes.remove(a)
for name, (pos, par) in EMPTIES.items():
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.1
    scene.collection.objects.link(e)
    e.matrix_world = godot_xform(pos)
    if par is not None and par in NODES:
        e.parent = NODES[par]
        e.matrix_parent_inverse = NODES[par].matrix_world.inverted()
    export_obs.append(e)

total = 0
for ob in export_obs:
    if ob.type == "MESH":
        n = tri_count(ob)
        total += n
        log("tris", ob.name, n)
log("TOTAL TRIS", total)
for name in list(PIVOT.keys()) + list(EMPTIES.keys()):
    p = PIVOT[name][0] if name in PIVOT else EMPTIES[name][0]
    log("NODE %-12s (%.4f, %.4f, %.4f)" % (name, p[0], p[1], p[2]))

# ================================================================ export
log("export", OUT)
select_only(export_obs, hull)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True,
                          export_tangents=True, export_image_format="WEBP" if not QUICK else "AUTO",
                          export_image_quality=90, export_yup=True, export_animations=False,
                          export_extras=False, export_attributes=False, export_vertex_color="NONE")
log("glb size %.1f MB" % (os.path.getsize(OUT) / 1e6))

if BEAUTY:
    log("beauty")
    os.makedirs(BEAUTY, exist_ok=True)
    co_ = setup_render_scene(dummy=False)
    for v in os.environ.get("FLEET_VIEWS", "three_quarter,side,back34,helm").split(","):
        render_view(co_, v, os.path.join(BEAUTY, "%s_%s.png" % (BOAT, v)), 1280, 720, 64)
log("done")
