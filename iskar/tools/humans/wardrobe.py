"""Garde-robe rurale et bourgeoise du XIXe siècle. Chaque fonction rend des Piece : maillage haute définition, matière,
part de triangles, mode de poids, doublure éventuelle."""
import bpy, bmesh, numpy as np, math
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from .cloth import *
from . import mats, hair as H

class Piece:
    def __init__(s, ob, tris, weight="body", lining=0., gain=1., rigid=None, outer=True):
        s.ob, s.tris, s.weight, s.lining, s.gain, s.rigid, s.outer = ob, tris, weight, lining, gain, rigid, outer

def bisect(ob, co, no, clear_outer=True):
    bm = bmesh.new(); bm.from_mesh(ob.data); g = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=g, plane_co=co, plane_no=no, clear_outer=clear_outer); bm.to_mesh(ob.data); bm.free(); ob.data.update(); return ob
def shift(ob, d, mask=None):
    V = verts(ob); N = normals(ob); set_verts(ob, V + N * (np.broadcast_to(d, len(V)) * (1 if mask is None else mask))[:, None]); return ob
def setmat(ob, m): ob.data.materials.clear(); ob.data.materials.append(m); return ob
def join(obs):
    active(obs[0]); [o.select_set(True) for o in obs]; bpy.ops.object.join(); return bpy.context.object

class Wardrobe:
    def __init__(s, T, hd, fast=False):
        s.T, s.hd, s.b, s.fast = T, hd, T.b, fast; s.layers = [T.collider]; s.pieces = []
        s.fr = 10 if fast else 17
    def add(s, *a, **k): p = Piece(*a, **k); s.pieces.append(p); return p
    def sim(s, ob, pin, over=None, **k):
        k.setdefault("frames", s.fr)
        return simulate(ob, over if over is not None else s.layers, pin, **k)
    def solid(s, ob):
        """Le vêtement fini devient un obstacle pour les couches suivantes."""
        c = copy(ob, "col"); c.hide_render = True; c.data.materials.clear()
        if len(c.data.polygons) > 9000: modify(c, "DECIMATE", ratio=9000 / len(c.data.polygons))
        s.layers.append(c)
    # --- Bas -------------------------------------------------------------------------------------------------
    def trousers(s, mat, ample=.014, leg=.03, bottom=.075, tris=900, top=None):
        T = s.T; top = top or T.waist
        ob = T.body_part("trousers", lambda C, a, t: (C[:, 2] < top) & (a < .3) & (C[:, 2] > bottom), lambda V, a, t, N: ample + leg * smooth(T.hip, T.knee + .05, V[:, 2]) * (1 - .62 * smooth(T.knee, bottom + .02, V[:, 2])))
        V = verts(ob); s.sim(ob, smooth(top - .06, top - .02, V[:, 2]), shrink=-.05); subdiv(ob); setmat(ob, mat); s.solid(ob); return s.add(ob, tris, "body")
    def boots(s, mat, top=.30, ample=.009, tris=360, heel=.022, sole="17110d"):
        T = s.T; ob = T.body_part("boots", lambda C, a, t: C[:, 2] < top, lambda V, a, t, N: ample + .006 * smooth(.10, top, V[:, 2]), 2)
        V = verts(ob); ball = s.b.head["ball_l"]; an = s.b.head["foot_l"]; ax = np.abs(V[:, 0])
        # Bout arrondi, semelle plate, talon.
        toe = smooth(ball[1] + .02, ball[1] - .05, V[:, 1]); V[:, 2] = np.where(V[:, 2] < .09, V[:, 2] * (1 - .1 * toe) + .006 * toe * smooth(0, .03, V[:, 2]), V[:, 2])
        lo = smooth(.028, .008, V[:, 2]); V[:, 2] = V[:, 2] * (1 - lo) + np.where(V[:, 1] < an[1] - .02, .010 * smooth(an[1] - .02, an[1] - .06, V[:, 1]) * 0, 0) * lo
        w = fnoise(V, 28., 2.) * .0028 * smooth(.05, .09, V[:, 2]) + np.sin(V[:, 2] * 210 + fnoise(V, 14., 1.) * 4) * .0016 * smooth(.07, .10, V[:, 2]) * smooth(.22, .14, V[:, 2])
        set_verts(ob, V); shift(ob, w); V = verts(ob)
        # Trépointe : bourrelet au-dessus de la semelle.
        N = normals(ob); r = .004 * np.exp(-((V[:, 2] - .016) / .006) ** 2); V[:, :2] += N[:, :2] * r[:, None]; set_verts(ob, V)
        setmat(ob, mat); s.solid(ob); return s.add(ob, tris, "body")
    # --- Haut ------------------------------------------------------------------------------------------------
    def shirt(s, mat, ample=.011, sleeve=.013, cut=2., tris=800, bottom=None, collar=True, cuff=.95, neck=0., open_=0.):
        T = s.T; bottom = bottom or T.waist - .06; nz = T.neck - .004 - neck
        def keep(C, a, t):
            k = ((C[:, 2] > bottom) | (a > .3)) & (C[:, 2] < nz) & (t < cut)
            if open_: k &= ~((np.abs(C[:, 0]) < .055 * smooth(nz - open_, nz, C[:, 2])) & (C[:, 1] < s.b.head["neck_01"][1]))
            return k
        ob = T.body_part("shirt", keep, lambda V, a, t, N: ample + sleeve * a * smooth(0, .3, t) * smooth(1.02, .93, t))
        V = verts(ob); t = T.armt(V); arm = np.abs(V[:, 0]) > .27; e = min(cut, 1.) 
        pin = np.maximum(smooth(nz - .03, nz - .008, V[:, 2]) * ~arm, np.where(arm, smooth(e - .07, e - .03, t), 0)); pin = np.maximum(pin, smooth(bottom + .03, bottom + .01, V[:, 2]) * ~arm)
        s.sim(ob, pin, shrink=-.07); subdiv(ob); setmat(ob, mat); s.solid(ob); p = s.add(ob, tris, "body")
        if collar: s.collar(mat, .036, .030)
        return p
    def collar(s, mat, h=.035, fold=.03, gap=.008, open_=.35, tris=130, z0=None, flare=.0):
        """Col rabattu : bande montante puis repli, ouvert devant."""
        T = s.T; z0 = z0 or T.neck - .012; V = T.V[(T.arm < .05)]; B = s.b.V[s.b.group["body"]]
        n = 72; ang = np.linspace(open_, 2 * np.pi - open_, n); rows = [(0, 0), (h * .5, .001), (h, .002 + flare)] + ([(h * .75, .008 + flare), (h * .2, .012 + flare), (h - fold - .012, .016 + flare)] if fold else [])
        cy = s.b.head["neck_01"][1] - .008; Q, F, uv = [], [], []; nk = B[(abs(B[:, 2] - T.neck - .03) < .015) & (np.abs(B[:, 0]) < .12)]; rn = np.abs(nk[:, 0]).max() + .014
        for i, (dz, dr) in enumerate(rows):
            for j, a in enumerate(ang):
                z = z0 + dz + .022 * -math.cos(a) * -1 * -1 * .9 * 1.0 * (1 if True else 0); sl = B[(abs(B[:, 2] - max(z, z0 - .01)) < .016) & (np.abs(B[:, 0]) < .12)] if j % 6 == 0 or j == 0 else sl
                d = np.array([math.sin(a), -math.cos(a)]); r = ((sl[:, :2] - [0, cy]) @ d).max(); r = min(r, rn)
                Q.append((d[0] * (r + gap + dr), cy + d[1] * (r + gap + dr), z)); 
        for i in range(len(rows) - 1):
            for j in range(n - 1): F.append((i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j)); uv.append([(j / n, i / 6), ((j + 1) / n, i / 6), ((j + 1) / n, (i + 1) / 6), (j / n, (i + 1) / 6)])
        ob = new_obj("collar", Q, F, uv); smooth_it(ob, 6, .5); setmat(ob, mat); modify(ob, "SOLIDIFY", thickness=.003, offset=1.); return s.add(ob, tris, "chest")
    def bodice(s, mat, name="waistcoat", ample=.020, neck_v=.0, vw=.075, armhole=.10, bottom=None, tris=520, opening=0., pin_all=False, points=.0, shrink=0., over_arm=False, sleeve=.03, cut=2.):
        """Gilet, corsage ou veste (over_arm = manches). neck_v : profondeur du V ; opening : écart devant."""
        T = s.T; bottom = bottom or T.waist - .045; nz = T.neck - .012
        def keep(C, a, t):
            k = (C[:, 2] < nz) & ((C[:, 2] > bottom - points * np.exp(-((np.abs(C[:, 0]) - .05) / .05) ** 2) * (C[:, 1] < 0)) | (a > .3))
            k &= (t < cut) if over_arm else (a < armhole + .25)
            f = C[:, 1] < s.b.head["neck_01"][1] - .01
            if neck_v: k &= ~(f & (np.abs(C[:, 0]) < vw * np.clip((C[:, 2] - (nz - neck_v)) / neck_v, 0, 1) ** .8))
            if opening: k &= ~(f & (np.abs(C[:, 0]) < opening * (1 + .6 * smooth(nz - .3, bottom, C[:, 2]))))
            return k
        ob = T.body_part(name, keep, lambda V, a, t, N: ample * (1 - .35 * a) + (sleeve * a * smooth(0, .3, t) * (1 - .55 * smooth(.55, 1., t)) if over_arm else 0), 1)
        smooth_it(ob, 4, .5) if not over_arm else None
        V = verts(ob); t = T.armt(V); arm = np.abs(V[:, 0]) > .27
        pin = smooth(nz - .05, nz - .015, V[:, 2]) * ~arm
        if over_arm: pin = np.maximum(pin, np.where(arm, smooth(min(cut, 1.) - .05, min(cut, 1.) - .02, t), 0))
        else: pin = np.maximum(pin, smooth(T.sh - .02, T.sh + .02, V[:, 2]))
        pin = np.maximum(pin, smooth(bottom + .03, bottom + .01, V[:, 2]) * ~arm * (.9 if not opening else .6))
        if opening: pin = np.maximum(pin, .5 * smooth(opening * 1.9, opening * 1.2, np.abs(V[:, 0])) * (V[:, 1] < 0))
        s.sim(ob, pin, shrink=shrink, bend=2.5, frames=s.fr if over_arm else max(12, s.fr // 2)); subdiv(ob, 1); setmat(ob, mat); s.solid(ob); return s.add(ob, tris, "body", lining=.05 if opening else 0)
    def buttons(s, on, col="8a7440", n=6, z0=None, z1=None, x=0., r=.0075, mat=None):
        """Boutons posés par rayon sur le vêtement : seulement en haute définition (cuits dans la texture)."""
        t = bvh(on.ob); m = mat or mats.flat(col, .3); L = []
        for z in np.linspace(z0, z1, n):
            for xx in ([x] if x == 0 else [-x, x]):
                p, no, _, _ = t.ray_cast(Vector((xx, -1, z)), Vector((0, 1, 0)))
                if p is None: continue
                bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1); o = bpy.context.object
                o.matrix_world = Matrix.Translation(p + no * .001) @ no.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Diagonal((r, r, r * .45, 1)); bpy.ops.object.transform_apply(); setmat(o, m); L.append(o)
        on.extra = getattr(on, "extra", []) + L
    def lapels(s, on, mat, top=None, bottom=.0, w=.055, opening=.03, tris=110):
        """Revers : bande de la veste, le long de l'ouverture, retournée vers l'extérieur."""
        T = s.T; top = top or T.neck - .02; bottom = bottom or T.waist + .12; ob = copy(on.ob, "lapel")
        def out(C):
            k = np.clip((C[:, 2] - bottom) / (top - bottom), 0, 1); wid = opening * 1.25 + w * np.sin(np.clip(k, 0, 1) * 2.3) ** .8
            return ~((C[:, 1] < s.b.head["neck_01"][1] - .005) & (C[:, 2] > bottom) & (C[:, 2] < top) & (np.abs(C[:, 0]) < wid) & (np.abs(C[:, 0]) < .13))
        cut(ob, out)
        if len(ob.data.polygons) < 20: drop(ob); return
        fair_edge(ob, 30); smooth_it(ob, 3, .4); shift(ob, .007); modify(ob, "SOLIDIFY", thickness=.004, offset=1.); setmat(ob, mat); return s.add(ob, tris, "body")
    def skirt(s, mat, bottom=.045, flare=.20, pleats=22, depth=.012, tris=1300, top=None, train=.0, weight="skirt", bend=.35, over=.0, mass=.3, name="skirt", opening=0., lining=.12, gap=.010, frames=None):
        T = s.T; top = top or T.waist + .012; ob = T.skirt(name, top, bottom, flare, pleats, depth, gap + over, nth=168, nz=52, opening=opening, train=train); V = verts(ob)
        s.sim(ob, smooth(top - .05, top - .015, V[:, 2]) * 1., bend=bend, mass=mass, frames=frames or int(s.fr * 1.2)); V = verts(ob); V[:, 2] = np.maximum(V[:, 2], .012); set_verts(ob, V)
        smooth_it(ob, 2, .3); subdiv(ob); setmat(ob, mat); s.solid(ob); return s.add(ob, tris, weight, lining=lining)
    def waistband(s, mat, z=None, h=.035, r=.006, tris=90):
        T = s.T; z = z or T.waist; ob = T.skirt("band", z + h / 2, z - h / 2, .0, gap=.0, nth=96, nz=6); V = verts(ob)
        # Les manches frôlent la taille : sans elles, sinon la ceinture s'étire jusqu'au coude.
        arm = KDTree(len(T.V)); [arm.insert(tuple(p), i) for i, p in enumerate(T.V)]; arm.balance(); t = []
        for l in s.layers[1:]:
            F = [tuple(p.vertices) for p in l.data.polygons if T.arm[arm.find(p.center)[1]] < .2]
            if F: t.append(BVHTree.FromPolygons([tuple(v) for v in verts(l)], F))
        c = np.array([0, V[:, 1].mean()])
        for i, v in enumerate(V):
            d = Vector((v[0] - c[0], v[1] - c[1], 0)); lim = d.length + .055; d.normalize(); best = 0
            for k in t:
                p, *_ = k.ray_cast(Vector((c[0], c[1], v[2])) + d * lim, -d)
                if p is not None: best = max(best, (p - Vector((c[0], c[1], v[2]))).length)
            if best: V[i, :2] = c + np.array(d[:2]) * (best + r)
        set_verts(ob, V); smooth_it(ob, 4, .5); setmat(ob, mat); modify(ob, "SOLIDIFY", thickness=.004, offset=1.); return s.add(ob, tris, "body")
    def apron(s, mat, bottom=.24, spread=1.15, tris=360, bib=False, top=None, over=.02, bow=True):
        T = s.T; top = top or T.waist + .008; ob = T.skirt("apron", top, bottom, .19, 9, .008, .02 + over, nth=168, nz=44)
        cut(ob, lambda C: np.abs(np.arctan2(C[:, 0], -(C[:, 1]))) > spread * (.62 + .38 * smooth(top, top - .25, C[:, 2]))); V = verts(ob)
        push_out(ob, bvh(s.layers[-1]), .006); V = verts(ob)
        s.sim(ob, smooth(top - .03, top - .01, V[:, 2]), bend=.4, mass=.22); subdiv(ob); setmat(ob, mat); s.solid(ob); s.add(ob, tris, "skirt", lining=.10)
        if bib:
            o = T.body_part("bib", lambda C, a, t: (C[:, 2] > T.waist - .02) & (C[:, 2] < T.waist + .27) & (np.abs(C[:, 0]) < .115 - .12 * np.clip(C[:, 2] - T.waist - .1, 0, 1)) & (C[:, 1] < -.02) & (a < .3), lambda V, a, t, N: .03, 2)
            push_out(o, bvh(s.layers[-2]), .006); smooth_it(o, 6, .5); push_out(o, bvh(s.layers[-2]), .005); setmat(o, mat); s.add(o, 150, "body"); s.straps(mat, .075, .004, .035)
        s.waistband(mat, top - .008, .034)
        if bow:
            L = []; z = top - .012; t = bvh(s.layers[-2]); p, *_ = t.ray_cast(Vector((0, 1, z)), Vector((0, -1, 0))); y = p.y if p else .12
            for sg in (-1, 1):
                bpy.ops.mesh.primitive_torus_add(major_segments=28, minor_segments=10, major_radius=.034, minor_radius=.011); o = bpy.context.object; Q = verts(o); Q[:, 2] *= 1.9; Q = np.stack([Q[:, 0] * 1.25 + sg * .038, Q[:, 2] * .8 + y + .018, Q[:, 1] * .62 + z - .008 * np.abs(Q[:, 0]) / .03], 1); set_verts(o, Q); L.append(o)
                g = np.linspace(0, 1, 14)
                def back(x_, z_): q, *_ = t.ray_cast(Vector((x_, 1, z_)), Vector((0, -1, 0))); return q.y if q else y
                W = np.array([[(sg * (.012 + .03 * v) + (u - .5) * (.030 + .02 * v), max(back(sg * (.012 + .03 * v) + k_, z - .22 * v) for k_ in (-.02, 0, .02)) + .010 + .003 * math.sin(v * 6 + u * 3), z - .22 * v) for u in np.linspace(0, 1, 6)] for v in g]).reshape(-1, 3)
                L.append(new_obj("tail", W, [(i * 6 + j, i * 6 + j + 1, i * 6 + j + 7, i * 6 + j + 6) for i in range(13) for j in range(5)]))
                modify(L[-1], "SOLIDIFY", thickness=.004, offset=0)
            [o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)) for o in L]; o = join(L); setmat(o, mat); s.add(o, 130, "body")
    def ribbon(s, mat, c, e1, e2, a0, a1, w, off, lim, tris, n=64, name="strap", thick=.004, zmin=None):
        """Bande posée sur les vêtements : rayons vers le centre c dans le plan (e1, e2), de l'angle a0 à a1."""
        T_ = [bvh(l) for l in s.layers[1:]]; c, e1, e2 = Vector(c), Vector(e1).normalized(), Vector(e2).normalized(); nn = e1.cross(e2).normalized(); m = 5; R = np.zeros((n, m)); A = np.linspace(a0, a1, n)
        for i, a in enumerate(A):
            d = e1 * math.cos(a) + e2 * math.sin(a)
            for j in range(m):
                o = c + nn * (w * (j / (m - 1) - .5)); r = 0
                for t in T_:
                    p, *_ = t.ray_cast(o + d * lim, -d, lim)
                    if p is not None: r = max(r, (p - o).length)
                R[i, j] = r
        R[R < .03] = np.nan; q = np.nanmax(R, 1); ok = np.isfinite(q); q = np.interp(A, A[ok], q[ok]); R = np.where(np.isfinite(R), R, q[:, None])
        for _ in range(3): R[1:-1] = np.maximum(R[1:-1], (R[:-2] + R[2:]) / 2)          # corde tendue entre les creux
        for _ in range(2): R[1:-1] = (R[:-2] + 2 * R[1:-1] + R[2:]) / 4
        V = [tuple(c + nn * (w * (j / (m - 1) - .5)) + (e1 * math.cos(a) + e2 * math.sin(a)) * (R[i, j] + off)) for i, a in enumerate(A) for j in range(m)]
        ob = new_obj(name, V, [(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for i in range(n - 1) for j in range(m - 1)])
        if zmin: cut(ob, lambda C: C[:, 2] < zmin, 0)
        N = normals(ob); P = verts(ob)
        if ((P - np.array(c)) * N).sum() < 0: active(ob); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.flip_normals(); bpy.ops.object.mode_set(mode="OBJECT")
        modify(ob, "SOLIDIFY", thickness=thick, offset=1.); setmat(ob, mat); return s.add(ob, tris, "body")
    def straps(s, mat, x=.085, off=.004, w=.035, tris=130, cross=False):
        """Bretelles."""
        T = s.T; z = (T.waist + T.sh) / 2
        for sg in (-1, 1): s.ribbon(mat, (sg * x, s.b.head["spine_03"][1], z), (0, -1, 0), (0, 0, 1), -1.02, math.pi + 1.02, w, off, .45, tris // 2, zmin=T.waist - .015)
    def baldric(s, mat, side=1, w=.055, off=.004, tris=170):
        """Baudrier : de l'épaule à la hanche opposée, tout autour du torse."""
        T = s.T; sh = Vector((side * .10, 0, T.sh + .05)); hp = Vector((-side * .17, 0, T.waist - .03)); c = (sh + hp) / 2; c.y = s.b.head["spine_03"][1]
        return s.ribbon(mat, c, sh - hp, (0, -1, 0), 0, 2 * math.pi, w, off, .30, tris, 96, "baldric")
    def shawl(s, mat, low=.20, arm=.42, ample=.030, tris=520, front=.0):
        """Châle ou pèlerine posé sur les épaules, pointe devant et derrière."""
        T = s.T; nz = T.neck - .02; zb = T.sh - low
        ob = T.body_part("shawl", lambda C, a, t: (C[:, 2] < nz) & (t < arm) & ((C[:, 2] > zb - .26 * np.clip(1 - np.abs(C[:, 0]) / .2, 0, 1)) | (a > .4)) & (C[:, 2] > T.waist - .02) & ~((np.abs(C[:, 0]) < front * smooth(nz - .25, nz, C[:, 2])) & (C[:, 1] < -.02)), lambda V, a, t, N: ample + .015 * smooth(.1, .4, t), 2)
        # Drapé calculé : lissages et repoussages sur toutes les épaisseurs, puis plis qui s'ouvrent vers le bas (une simulation y diverge).
        L = [bvh(l) for l in s.layers[1:]]
        for k in range(14):
            smooth_it(ob, 3, .5)
            for t in L: push_out(ob, t, .007)
        V = verts(ob); N = normals(ob); g = np.arctan2(V[:, 0], -(V[:, 1] - s.b.head["neck_01"][1])); d = np.clip((nz - V[:, 2]) / max(.05, nz - zb), 0, 1.4)
        set_verts(ob, V + N * ((.5 + .5 * np.sin(g * 13 + 2.2 * np.sin(g * 3) + V[:, 2] * 9)) * .011 * smooth(.15, .9, d))[:, None]); smooth_it(ob, 1, .4); setmat(ob, mat); modify(ob, "SOLIDIFY", thickness=.005, offset=1.); s.solid(ob); return s.add(ob, tris, "body")
    def scarf(s, mat, tails=True, tris=300, fat=.020, r=.062):
        T = s.T; z = T.neck - .012; cy = s.b.head["neck_01"][1] - .005; L = []
        for k, (dz, rr, tilt) in enumerate(((0, r, .25), (.018, r - .004, -.12))):
            bpy.ops.mesh.primitive_torus_add(major_segments=72, minor_segments=18, major_radius=1, minor_radius=.33); o = bpy.context.object; V = verts(o); a = np.arctan2(V[:, 0], -V[:, 1])
            R = np.hypot(V[:, 0], V[:, 1]); q = rr + (R - 1) * fat / .33 * 1.0 + .006 * fnoise(V, 2.2, k * 3.); zz = V[:, 2] * fat * 4.2 + .02 * np.sin(a * 2 + k) * tilt - .020 * np.cos(a) * -1 * -1
            V = np.stack([np.sin(a) * q * 1.0, cy - np.cos(a) * q * 1.12, z + dz + zz], 1); set_verts(o, V); shift(o, .0045 * np.sin(np.arctan2(verts(o)[:, 2] - z - dz, R - 1) * 5 + a * 6)); L.append(o)
        if tails:
            for sg, ln in ((.6, .34), (1.4, .26)):
                g = 22; W = []
                t = bvh(s.layers[-1])
                for i in range(g):
                    v = i / (g - 1); zz = z - .01 - ln * v
                    for j in range(9):
                        u = j / 8 - .5; x = .03 * sg + u * (.055 + .03 * v) + .012 * v; p, *_ = t.ray_cast(Vector((x, -1, zz)), Vector((0, 1, 0))); y = (p.y if p else -.12) - .012 - .005 * math.cos(u * 14 + v * 3) - .006 * sg
                        W.append((x, y, zz))
                o = new_obj("tail", W, [(i * 9 + j, i * 9 + j + 1, i * 9 + j + 10, i * 9 + j + 9) for i in range(g - 1) for j in range(8)]); smooth_it(o, 3, .4); modify(o, "SOLIDIFY", thickness=.008, offset=0); L.append(o)
        [o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)) for o in L]; o = join(L); o.name = "scarf"; setmat(o, mat); return s.add(o, tris, "chest")
    # --- Coiffures ---------------------------------------------------------------------------------------------
    def headband(s, z):
        """Demi-axes de la tête (cheveux compris) à la hauteur z."""
        P = np.concatenate([verts(o) for o in s.hair_obs if o.name.startswith("hair")] + [s.hd.V[~s.hd.ears]]); Q = P[abs(P[:, 2] - z) < .012]; y0, y1 = Q[:, 1].min(), Q[:, 1].max(); return np.abs(Q[:, 0]).max(), (y1 - y0) / 2, (y0 + y1) / 2
    def lathe(s, prof, z, n=96, sx=1., sy=1., yoff=0., grow=.006, squash=None):
        a, b, cy = s.headband(z); th = np.arange(n) * 2 * np.pi / n; V, F, uv = [], [], []
        m = max(1e-4, (a + b) / 2)
        for i, (r, dz) in enumerate(prof):
            ra, rb = (a + grow) * min(r, 1) + max(r - 1, 0) * m, (b + grow) * min(r, 1) + max(r - 1, 0) * m
            for t in th:
                x, y, zz = math.sin(t) * ra * sx, cy + yoff - math.cos(t) * rb * sy, z + dz
                if squash: x, y, zz = squash(t, r, x, y, zz)
                V.append((x, y, zz))
        for i in range(len(prof) - 1):
            for j in range(n): k = (j + 1) % n; F.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j)); uv.append([(j / n, i / len(prof)), ((j + 1) / n, i / len(prof)), ((j + 1) / n, (i + 1) / len(prof)), (j / n, (i + 1) / len(prof))])
        ob = new_obj("hat", V, F, uv); return ob
    def hat(s, mat, kind="large", band=None, tris=420, tilt=.0, z=None):
        e = s.b.eye["l"]; z = z or e[2] + .062 * s.b.k; rnd = lambda t, k: math.sin(t * 2 + k) * .5 + math.sin(t * 3 + 2 * k) * .3
        if kind == "large":      # feutre noir à large bord, chasseurs de l'Ordre
            pr = [(2.25, -.004), (2.15, .0), (1.8, .004), (1.4, .004), (1.08, .004), (1., .012), (.99, .04), (.96, .08), (.90, .105), (.75, .118), (.5, .112), (.25, .104), (.02, .1)]
            sq = lambda t, r, x, y, zz: (x, y, zz + max(0, r - 1.05) * (.018 * rnd(t, 1.) - .030 * math.cos(t) ** 2 + .036 * math.sin(t) ** 2))
        elif kind == "paille":
            pr = [(2.0, -.01), (1.9, -.006), (1.5, .002), (1.08, .004), (1., .012), (.98, .05), (.93, .078), (.7, .092), (.35, .096), (.02, .097)]; sq = lambda t, r, x, y, zz: (x, y, zz + max(0, r - 1.05) * (.03 * rnd(t, 2.) - .02))
        elif kind == "melon":    # chapeau rond du veilleur, un peu cabossé
            pr = [(1.55, .006), (1.5, .003), (1.3, .0), (1.06, .002), (1., .012), (1., .05), (.95, .085), (.8, .112), (.55, .128), (.3, .134), (.02, .136)]; sq = lambda t, r, x, y, zz: (x + .004 * rnd(t, 3.), y, zz + max(0, r - 1.05) * (.05 * math.sin(t) ** 2 + .02 * rnd(t, 0.)))
        elif kind == "saturne":  # chapeau d'ecclésiastique
            pr = [(2.05, .0), (1.95, .002), (1.5, .003), (1.08, .003), (1., .010), (.99, .035), (.94, .062), (.8, .08), (.5, .090), (.02, .093)]; sq = lambda t, r, x, y, zz: (x, y, zz + max(0, r - 1.05) * (.05 * math.sin(t) ** 2))
        elif kind == "tricorne":
            pr = [(2.1, .0), (2.0, .0), (1.6, .0), (1.25, .0), (1.06, .002), (1., .012), (.99, .045), (.94, .075), (.8, .092), (.5, .1), (.02, .102)]
            def sq(t, r, x, y, zz):
                k = max(0, r - 1.06); up = (.5 - .5 * math.cos(3 * t)) ** .7; q = min(1, k * 1.0); return (x * (1 - .42 * up * q), y - (y - .0) * 0 + (0 if abs(math.cos(t)) < 1e-9 else 0) - (-math.cos(t)) * .055 * up * q, zz + k * .095 * up - .01 * k)
        elif kind == "casquette":
            pr = [(1.02, -.004), (1.02, .012), (1.22, .03), (1.30, .048), (1.22, .064), (.95, .074), (.6, .080), (.02, .081)]
            def sq(t, r, x, y, zz): return (x + .006 * rnd(t, 1.), y + .012 * max(0, r - 1) * 3 * (-1 if math.cos(t) > 0 else 1) * 0 + .006 * math.cos(t), zz - .018 * smooth(.2, -.9, math.cos(t)) * (r > 1.05) + .008 * rnd(t, 2.) * (r > .5))
        elif kind == "haut":
            pr = [(1.5, .012), (1.45, .006), (1.25, .0), (1.05, .002), (1., .01), (.97, .08), (.99, .15), (1., .165), (.95, .17), (.02, .171)]; sq = lambda t, r, x, y, zz: (x, y, zz + max(0, r - 1.05) * .06 * math.sin(t) ** 2)
        ob = s.lathe(pr, z, squash=sq); subdiv(ob, 1); L = [ob]
        if kind == "casquette":
            a, b, cy = s.headband(z); W = []; 
            for i in range(9):
                v = i / 8
                for j in range(25): t = (j / 24 - .5) * 1.9; W.append((math.sin(t) * (a + .006 + .0 * v), cy - math.cos(t) * (b + .004) - v * .052 * math.cos(t * .82), z + .006 - .020 * v ** 1.5 - .01 * (1 - math.cos(t)) * v))
            v_ = new_obj("visor", W, [(i * 25 + j, i * 25 + j + 1, i * 25 + j + 26, i * 25 + j + 25) for i in range(8) for j in range(24)]); L.append(v_)
        if kind in ("large", "melon", "paille", "saturne", "tricorne", "haut"): pass
        o = L[0] if len(L) == 1 else join(L); setmat(o, mat); modify(o, "SOLIDIFY", thickness=.005, offset=1.); shift(o, .0012 * fnoise(verts(o), 40.)); V = verts(o)
        if tilt: a, b, cy = s.headband(z); V[:, 2] += (V[:, 1] - cy) * tilt; set_verts(o, V)
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); p = s.add(o, tris, "head", rigid="head"); p.hat = z
        if band and kind != "casquette":
            q = s.lathe([(1., .008), (1.0, .03), (.99, .036)], z, grow=.0105); V = verts(q)
            if tilt: V[:, 2] += (V[:, 1] - cy) * tilt; set_verts(q, V)
            modify(q, "SOLIDIFY", thickness=.003, offset=1.); setmat(q, band); s.add(q, 96, "head", rigid="head")
        return p
    def coif(s, mat, tris=420, frill=True, puff=.016, scarf=False):
        """Coiffe de toile à petit volant, ou fichu noué (scarf)."""
        hd = s.hd; V = hd.V; c = hd.c; m = np.clip(hd.scalp * 1.3, 0, 1).copy()
        if scarf: m = np.maximum(m, smooth(c[1] - .055, c[1] - .03, V[:, 1]) * smooth(s.b.chin[2] - .01, s.b.chin[2] + .02, V[:, 2]))
        t = .010 + puff * smooth(.3, .9, m) * (smooth(c[1] - .03, c[1] + .05, V[:, 1]) * .8 + .5)
        bun = [o for o in s.hair_obs if o.name.startswith("bun")]
        if bun:       # le chignon est sous la coiffe : une bosse, pas de volume en plus
            q = verts(bun[0]); bc = q.mean(0); br = np.ptp(q[:, 2]) / 2; t = t + br * 1.25 * np.exp(-np.linalg.norm((V - bc)[:, [0, 2]], axis=1) ** 2 / (br * 1.15) ** 2) * (V[:, 1] > c[1])
            s.hair_obs[:] = [o for o in s.hair_obs if o not in bun]; [drop(o) for o in bun]
        hr = [o for o in s.hair_obs if o.name.startswith("hair")]
        ob = hd.shell("coif", m, t, sub=2, floor=.42 if not scarf else .3)
        for o in hr: push_out(ob, bvh(o), .004)
        smooth_it(ob, 5, .5)
        for o in hr: push_out(ob, bvh(o), .003)
        P = verts(ob); a = np.arctan2(P[:, 0], P[:, 2] - c[2]); shift(ob, .0025 * np.sin(a * 26 + P[:, 1] * 60) * smooth(c[1] + .06, c[1] - .02, P[:, 1]) + .003 * fnoise(P, 30.)); L = [ob]
        if frill:
            bm = bmesh.new(); bm.from_mesh(ob.data); E_ = [e for e in bm.edges if e.is_boundary]; ed = [v.co.copy() for v in {v for e in E_ for v in e.verts} if v.co.y < c[1] + .03]; bm.free()
            if ed:
                ed.sort(key=lambda p: math.atan2(p.x, p.z - c[2] + .02)); n = 150; A = np.array(ed); k = np.linspace(0, len(A) - 1, n); A = np.stack([np.interp(k, np.arange(len(A)), A[:, i]) for i in range(3)], 1)
                for _ in range(6): A[1:-1] = (A[:-2] + A[2:] + 2 * A[1:-1]) / 4
                W = []
                for i in range(7):
                    v = i / 6
                    for j, p in enumerate(A):
                        d = np.array([p[0], 0, p[2] - c[2] - .0]); d /= max(1e-6, np.linalg.norm(d)); W.append(p + d * (.004 + .012 * v + .006 * v * math.sin(j * .95)) + np.array([0, -.020 * v, 0]))
                f = new_obj("frill", W, [(i * n + j, i * n + j + 1, i * n + n + j + 1, i * n + n + j) for i in range(6) for j in range(n - 1)]); modify(f, "SOLIDIFY", thickness=.003, offset=0); L.append(f)
        [o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)) for o in L]; o = L[0] if len(L) == 1 else join(L); setmat(o, mat); p = s.add(o, tris, "head", rigid="head"); p.coif = True; return p
