"""Véhicules, machines et décors (Blender). Un seul matériau : couleur et occlusion par sommet,
UV = (métal, rugosité), UV2 = (part peinte, lueur). python make_objets.py SORTIE [nom ...]"""
import bpy, bmesh, numpy as np, math, sys, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
lin = lambda h: tuple((c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)))
# matière : couleur, métal, rugosité, peinture, lueur
MAT = {"ambref": ("5a3a08", 0, .3, 0, .06), "vertf": ("0b3a1a", 0, .3, 0, .06), "vertp": ("1d3b2c", .3, .45, 0, 0), "paint": ("ffffff", .35, .30, 1, 0), "glass": ("0b1016", .1, .06, 0, 0), "gom": ("101012", 0, .9, 0, 0), "chrome": ("b8bcc0", 1, .22, 0, 0), "noir": ("17191c", .2, .55, 0, 0), "acier": ("6a6f76", 1, .42, 0, 0), "acierf": ("33373c", 1, .5, 0, 0),
 "phare": ("fff4d8", 0, .3, 0, 1.), "feu": ("ff2a18", 0, .3, 0, .8), "rouge": ("a5261c", .2, .5, 0, 0), "kaki": ("4d5340", .3, .62, 0, 0), "kakif": ("363b2e", .3, .7, 0, 0), "beton": ("8d8a84", 0, .92, 0, 0), "bois": ("4a3626", 0, .9, 0, 0), "rouille": ("6b3a22", .5, .85, 0, 0),
 "ambre": ("ff9a3c", 0, .4, 0, 1.), "bleu": ("5ad0ff", 0, .3, 0, 1.), "blanc": ("d9d9d4", .1, .5, 0, 0), "or": ("d8a23c", .9, .35, 0, 0), "solaire": ("142a5c", .6, .2, 0, 0), "jaune": ("d8a21c", .2, .5, 0, 0), "neige": ("e4e9f0", 0, .8, 0, 0), "ardoise": ("2b2e36", 0, .85, 0, 0), "platre": ("a59a88", 0, .95, 0, 0), "fenetre": ("ffbe6a", 0, .5, 0, .7), "croix": ("c8372a", 0, .6, 0, .35)}
class K:
    def __init__(s): s.p = []
    def obj(s, bm, mat, M=None, bevel=0, seg=2, smooth=True, sub=0):
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o)
        if M is not None: me.transform(M)
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        if bevel: m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = seg; m.limit_method = "ANGLE"; m.angle_limit = .6; bpy.ops.object.modifier_apply(modifier="b")
        if sub: m = o.modifiers.new("s", "SUBSURF"); m.levels = sub; bpy.ops.object.modifier_apply(modifier="s")
        o.data.polygons.foreach_set("use_smooth", [smooth] * len(o.data.polygons)); o.select_set(False); s.p.append((o, mat)); return o
    def box(s, c, d, mat, bevel=.02, rot=(0, 0, 0), taper=None, seg=2):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        if taper:
            for v in bm.verts:
                if v.co.z > 0: v.co.x *= taper[0]; v.co.y *= taper[1]; v.co.y += (taper[2] if len(taper) > 2 else 0)
        from mathutils import Euler
        return s.obj(bm, mat, Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*d, 1)), min(bevel, min(d) * .45), seg)
    def cyl(s, a, b, r, mat, r2=None, n=20, bevel=0., cap=True):
        a, b = Vector(a), Vector(b); bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=cap, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length); return s.obj(bm, mat, Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4(), bevel)
    def ball(s, c, r, mat, sc=(1, 1, 1), n=20): bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=n, v_segments=n * 2 // 3, radius=r); return s.obj(bm, mat, Matrix.Translation(c) @ Matrix.Diagonal((*sc, 1)))
    def torus(s, c, R, r, mat, axis=(0, 0, 1), n=40, k=10):
        bm = bmesh.new(); g = [[bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))) for b in np.arange(k) * 2 * math.pi / k] for a in np.arange(n) * 2 * math.pi / n]
        for i in range(n):
            for j in range(k): bm.faces.new((g[i][j], g[(i + 1) % n][j], g[(i + 1) % n][(j + 1) % k], g[i][(j + 1) % k]))
        return s.obj(bm, mat, Matrix.Translation(c) @ Vector(axis).to_track_quat("Z", "Y").to_matrix().to_4x4())
    def loft(s, st, mat, n=28, e=3.2, caps=True, sub=0):
        """st : (y, demi-largeur, z bas, z haut, exposant, retrait du haut) ; section en superellipse."""
        bm = bmesh.new(); R = []
        for q in st:
            y, w, z0, z1 = q[:4]; ex = q[4] if len(q) > 4 else e; tp = q[5] if len(q) > 5 else 1.; r = []
            for a in np.arange(n) * 2 * math.pi / n:
                c, d = math.cos(a), math.sin(a); x = math.copysign(abs(c) ** (2 / ex), c); z = math.copysign(abs(d) ** (2 / ex), d); x *= 1 + (tp - 1) * (z + 1) / 2; r.append(bm.verts.new((x * w, y, (z0 + z1) / 2 + z * (z1 - z0) / 2)))
            R.append(r)
        for a, b in zip(R, R[1:]):
            for j in range(n): bm.faces.new((a[j], b[j], b[(j + 1) % n], a[(j + 1) % n]))
        if caps: bm.faces.new(R[0]); bm.faces.new(R[-1][::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return s.obj(bm, mat, sub=sub)
    def wheel(s, x, y, r, w, rim="chrome"):
        sg = 1 if x > 0 else -1; s.torus((x, y, r), r - w * .32, w * .34, "gom", (1, 0, 0), 24, 8); s.cyl((x - sg * w * .3, y, r), (x + sg * w * .22, y, r), r * .72, "noir", n=20); s.cyl((x + sg * w * .15, y, r), (x + sg * w * .34, y, r), r * .60, rim, r * .42, 14)
        for i in range(5): a = i * 2 * math.pi / 5; s.box((x + sg * w * .34, y + math.cos(a) * r * .32, r + math.sin(a) * r * .32), (w * .12, r * .5, r * .13), rim, .006, (a, 0, 0))
    def beam(s, a, b, w, mat): 
        a, b = Vector(a), Vector(b); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); return s.obj(bm, mat, Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Diagonal((w, w, (b - a).length, 1)), smooth=False)
    def lattice(s, a, b, w0, w1, n, t, mat):
        a, b = Vector(a), Vector(b); q = (b - a).to_track_quat("Z", "Y"); u, v = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)); L = []
        for i in range(n + 1): k = i / n; w = w0 + (w1 - w0) * k; c = a.lerp(b, k); L.append([c + u * sx * w + v * sy * w for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        for j in range(4): s.beam(L[0][j], L[-1][j], t * 1.4, mat)
        for i in range(n):
            for j in range(4): s.beam(L[i][j], L[i + 1][(j + 1) % 4], t * .7, mat); s.beam(L[i + 1][j], L[i + 1][(j + 1) % 4], t * .7, mat)

def voiture(k):
    k.loft([(-2.25, .62, .42, .66), (-2.18, .80, .32, .74), (-1.9, .88, .26, .84), (-1.2, .92, .24, .92), (-.4, .93, .22, .96), (.6, .93, .22, .97), (1.5, .92, .24, .99), (2.0, .87, .27, .97), (2.2, .80, .36, .88), (2.26, .6, .45, .74)], "paint", e=4.5)
    k.loft([(-1.12, .74, .86, .92, 3, .9), (-.45, .77, .86, 1.36, 3.6, .80), (0, .78, .86, 1.44, 3.8, .78), (.7, .78, .86, 1.43, 3.8, .78), (1.35, .76, .88, 1.24, 3.4, .82), (1.85, .72, .90, .98, 3, .9)], "glass")
    k.loft([(-.42, .56, 1.355, 1.375, 3), (-.1, .62, 1.40, 1.46, 3), (.7, .62, 1.40, 1.455, 3), (1.2, .55, 1.30, 1.33, 3)], "paint", n=20)
    for x in (-1, 1):
        for y in (-1.38, 1.36): k.cyl((x * .72, y, .35), (x * .945, y, .35), .40, "noir", n=24); k.wheel(x * .86, y, .335, .22)
        k.box((x * .60, -2.16, .64), (.34, .12, .11), "phare", .04, (0, 0, x * -.25)); k.box((x * .62, 2.19, .78), (.32, .08, .09), "feu", .03, (0, 0, x * .2)); k.ball((x * 1.0, -.72, .98), .1, "paint", (1.1, .6, .7), 12); k.box((x * .935, .1, .80), (.012, .2, .03), "chrome", .004); k.box((x * .935, 1.0, .80), (.012, .2, .03), "chrome", .004)
    k.box((0, -2.2, .42), (1.1, .1, .16), "noir", .04); k.box((0, 2.2, .45), (1.1, .1, .16), "noir", .04); k.box((0, -2.26, .60), (.5, .03, .05), "chrome", .01)
def camion(k):
    k.loft([(-3.7, .95, .55, 1.5, 6), (-3.62, 1.12, .5, 1.9, 6), (-3.3, 1.18, .5, 2.55, 6, .94), (-2.9, 1.18, .5, 2.72, 7, .94), (-2.1, 1.18, .5, 2.72, 7, .94), (-2.0, 1.1, .6, 2.6, 6)], "paint"); k.box((0, -3.56, 1.98), (1.86, .2, .72), "glass", .06, (-.28, 0, 0)); [k.box((x * 1.15, -2.72, 2.0), (.06, .66, .6), "glass", .03) for x in (-1, 1)]
    k.box((0, .9, 2.0), (2.36, 5.5, 2.3), "kaki", .16, seg=3); [k.box((0, -1.7 + i * .87, 2.02), (2.42, .06, 2.32), "kakif", .02) for i in range(7)]; k.box((0, .3, .72), (1.0, 7., .24), "acierf"); k.box((0, -3.76, .72), (2.2, .16, .3), "acierf", .05)
    for x in (-1, 1): [k.wheel(x * .98, y, .5, .34, "acier") for y in (-2.75, 1.6, 2.75)]; k.box((x * .82, -3.74, 1.05), (.3, .08, .2), "phare", .04); k.box((x * .95, 3.66, .95), (.26, .05, .14), "feu", .02); k.cyl((x * .98, -1.85, 1.0), (x * .98, -1.85, 3.0), .07, "chrome")
    k.box((0, 3.66, 2.1), (.8, .03, .8), "croix", .01)
def bus(k):
    k.loft([(-5.6, 1.0, .5, 2.6, 7), (-5.5, 1.2, .4, 2.95, 8, .96), (-5.0, 1.26, .38, 3.1, 9, .97), (5.0, 1.26, .38, 3.1, 9, .97), (5.5, 1.2, .42, 3.0, 8, .96), (5.6, 1.0, .6, 2.7, 7)], "paint"); k.box((0, -5.56, 2.0), (2.1, .16, 1.3), "glass", .08)
    for x in (-1, 1): [k.box((x * 1.245, -4.2 + i * 1.42, 2.1), (.05, 1.28, .95), "glass", .06) for i in range(7)]; [k.wheel(x * 1.08, y, .5, .3, "acier") for y in (-3.7, 3.3)]; k.box((x * .85, -5.62, .9), (.34, .08, .18), "phare", .04); k.box((x * .9, 5.62, 1.1), (.24, .06, .3), "feu", .03); k.box((x * 1.265, 0, 1.2), (.02, 9.6, .10), "noir", .005)
    k.box((0, 1, 3.2), (1.6, 3., .26), "noir", .1); k.box((0, -5.58, 2.82), (1.5, .06, .2), "ambre", .02)
def container(k):
    k.box((0, 0, 1.3), (2.36, 6., 2.52), "paint", .03); [k.box((x * 1.2, -2.8 + i * .28, 1.3), (.07, .13, 2.3), "paint", .02) for i in range(21) for x in (-1, 1)]; [k.box((x * 1.18, y * 2.98, 1.3), (.16, .16, 2.6), "acierf", .02) for x in (-1, 1) for y in (-1, 1)]; [k.cyl((x, 3.06, .2), (x, 3.06, 2.4), .03, "acier", n=8) for x in (-.8, -.3, .3, .8)]; [k.box((0, y * 2.98, z), (2.4, .16, .16), "acierf", .02) for y in (-1, 1) for z in (.08, 2.54)]
def blinde(k):
    k.loft([(-3.1, .9, .75, 1.15, 5), (-2.9, 1.15, .6, 1.4, 5), (-1.6, 1.32, .5, 1.95, 5, .80), (2.4, 1.32, .5, 2.0, 5, .80), (3.0, 1.2, .65, 1.85, 5, .82), (3.1, 1.0, .8, 1.6, 5)], "kaki"); k.box((0, -2.1, 1.72), (1.4, .1, .24), "glass", .03, (-.75, 0, 0)); k.box((0, -3.1, .95), (1.9, .14, .3), "kakif", .05)
    for x in (-1, 1): [k.wheel(x * 1.12, y, .56, .38, "kakif") for y in (-2.1, -.75, .75, 2.1)]; k.box((x * .8, -3.02, 1.22), (.24, .12, .14), "phare", .03); k.box((x * 1.22, .3, 1.45), (.08, 2.2, .35), "kakif", .03, (0, x * -.18, 0)); k.box((x * 1.27, .9, 1.62), (.03, .4, .22), "croix", .01, (0, x * -.18, 0))
def tourelle(k):
    k.loft([(-.75, .42, .0, .30, 4), (-.55, .62, .0, .46, 4, .8), (.4, .68, .0, .5, 4, .8), (.8, .5, .02, .4, 4, .8)], "kaki"); k.cyl((0, -.5, .28), (0, -2.1, .28), .055, "acierf"); k.cyl((0, -2.0, .28), (0, -2.25, .28), .085, "acierf"); k.box((.4, 0, .5), (.24, .3, .2), "kakif", .04); k.cyl((0, .2, .4), (0, .2, .58), .26, "kakif", .22)
def char(k):
    k.loft([(-3.5, .95, .75, 1.0, 6), (-3.2, 1.15, .5, 1.25, 6), (-2.2, 1.2, .42, 1.5, 7), (3.0, 1.2, .42, 1.5, 7), (3.45, 1.1, .6, 1.4, 6)], "kaki")
    for x in (-1, 1):
        k.loft([(-3.55, .28, .55, .9, 3), (-3.2, .32, .2, 1.12, 4), (-2.5, .32, .02, 1.18, 5), (2.6, .32, .02, 1.18, 5), (3.3, .32, .2, 1.12, 4), (3.6, .28, .55, .9, 3)], "gom", n=20); o = k.p[-1][0]; o.data.transform(Matrix.Translation((x * 1.5, 0, 0)))
        [k.cyl((x * 1.6, -2.35 + i * .78, .40), (x * 1.86, -2.35 + i * .78, .40), .34, "kakif", .30, 18) for i in range(7)]; k.box((x * 1.52, 0, 1.24), (.78, 6.7, .07), "kaki", .03); k.box((x * 1.88, .1, .98), (.05, 5.6, .42), "kakif", .02); [k.box((x * 1.5, -3.3 + i * .24, 1.17), (.62, .06, .04), "noir", .005) for i in range(28)]
        k.box((x * .85, -3.35, 1.15), (.24, .1, .14), "phare", .03)
    [k.box((0, 2.0 + i * .22, 1.52), (1.7, .1, .05), "noir", .01) for i in range(6)]
def tchar(k):
    k.loft([(-1.7, .5, .06, .42, 5), (-1.3, .95, .02, .66, 5, .8), (.2, 1.22, .0, .78, 5, .78), (1.4, 1.15, .02, .74, 5, .8), (1.75, .9, .1, .62, 5)], "kaki"); k.cyl((0, -1.5, .32), (0, -2.0, .32), .19, "kakif"); k.cyl((0, -1.6, .32), (0, -5.3, .34), .095, "kakif", .08); k.cyl((0, -3.3, .33), (0, -3.9, .33), .13, "kakif"); k.cyl((0, -5.1, .34), (0, -5.5, .34), .13, "acierf"); k.cyl((.5, .5, .74), (.5, .5, .95), .3, "kakif", .26); k.cyl((-.55, .3, .74), (-.55, .3, .86), .26, "kakif"); k.cyl((-.8, 1.5, .6), (-.8, 1.7, 2.4), .015, "noir", n=6); [k.box((x * 1.08, .4, .42), (.12, 1.4, .32), "kakif", .04) for x in (-1, 1)]; [k.box((x * 1.15, -.5, .42), (.03, .4, .3), "croix", .01, (0, x * -.2, 0)) for x in (-1, 1)]
def helico(k):
    k.loft([(-3.6, .2, .95, 1.25, 2.4), (-3.3, .62, .6, 1.6, 2.6), (-2.5, .98, .35, 2.05, 3), (-1.2, 1.12, .3, 2.35, 3.4), (.8, 1.1, .35, 2.35, 3.4), (2.0, .72, .8, 2.2, 3), (3.2, .34, 1.4, 2.05, 2.6), (6.2, .17, 1.75, 2.05, 2.4), (6.6, .1, 1.8, 2.0, 2.2)], "kaki"); k.loft([(-3.42, .42, 1.05, 1.58, 2.6), (-2.9, .80, 1.05, 2.0, 3), (-2.0, .98, 1.15, 2.26, 3), (-1.55, .98, 1.3, 2.3, 3)], "glass", n=24)
    k.loft([(-1.0, .5, 2.2, 2.6, 3), (.2, .6, 2.2, 2.85, 3), (1.6, .4, 2.1, 2.6, 3)], "kakif"); k.cyl((0, 0, 2.7), (0, 0, 3.25), .12, "acierf"); k.box((0, 6.3, 2.5), (.09, .7, 1.4), "kaki", .03, (-.4, 0, 0)); k.box((0, 5.6, 1.9), (1.8, .5, .06), "kaki", .02)
    for x in (-1, 1): k.box((x * 1.45, -.2, .95), (1.1, .55, .08), "kakif", .03); k.cyl((x * 1.75, -.9, .8), (x * 1.75, .7, .8), .22, "acierf"); k.cyl((x * .85, -2.2, .06), (x * .85, 1.6, .06), .06, "acierf"); [k.beam((x * .7, y, .5), (x * .85, y, .06), .06, "acierf") for y in (-1.5, 1.)]; k.box((x * 1.11, .0, 1.5), (.03, .9, .8), "glass", .05); k.box((x * .72, 1.9, 1.55), (.03, .5, .4), "croix", .01)
    k.cyl((0, -3.0, .5), (0, -3.9, .42), .06, "acierf"); k.ball((0, -3.0, .5), .18, "acierf"); k.ball((0, 6.65, 1.9), .07, "feu", n=10)
def rotor(k):
    k.cyl((0, 0, -.08), (0, 0, .12), .28, "acierf"); [k.box((math.cos(a) * 2.9, math.sin(a) * 2.9, .05), (5.4, .3, .035), "noir", .01, (.06, 0, a)) for a in (0, math.pi / 2, math.pi, 3 * math.pi / 2)]
def drone(k):
    k.loft([(-.55, .12, .12, .26, 3), (-.35, .30, .02, .34, 3), (.2, .34, .0, .38, 3), (.5, .14, .1, .28, 3)], "blanc", n=20); k.ball((0, -.42, .12), .13, "noir"); k.ball((0, -.52, .11), .055, "feu", n=10)
    for a in (.7, 2.44, 3.84, 5.58): x, y = math.cos(a) * .72, math.sin(a) * .72; k.beam((x * .3, y * .3, .22), (x, y, .24), .06, "noir"); k.torus((x, y, .27), .30, .03, "blanc", n=24, k=6); k.cyl((x, y, .2), (x, y, .3), .06, "noir", n=10); k.box((x, y, .3), (.52, .05, .01), "noir", .002, (0, 0, a))
    k.cyl((0, -.3, -.02), (0, -.75, -.02), .03, "acierf", n=10)
def mirador(k):
    k.lattice((0, 0, 0), (0, 0, 8.4), 1.7, 1.15, 5, .13, "acierf"); k.box((0, 0, 8.5), (3.3, 3.3, .2), "acierf", .03); k.box((0, 0, 9.05), (3.2, 3.2, .9), "bois", .04); k.box((0, 0, 9.1), (2.9, 2.9, .95), "noir", .02); [k.beam((x * 1.5, y * 1.5, 9.4), (x * 1.5, y * 1.5, 11.), .13, "bois") for x in (-1, 1) for y in (-1, 1)]
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=3.0, radius2=.3, depth=1.1); k.obj(bm, "neige", Matrix.Translation((0, 0, 11.5)) @ Matrix.Rotation(math.pi / 4, 4, "Z"), .06, smooth=False); k.cyl((0, -1.6, 10.), (0, -2.1, 9.8), .3, "acierf", .42); k.cyl((0, -2.1, 9.8), (0, -2.14, 9.785), .38, "phare"); [k.beam((1.9, -.35, i * .4), (1.9, .35, i * .4), .05, "acier") for i in range(1, 21)]; [k.beam((1.9, y, 0), (1.9, y, 8.6), .06, "acier") for y in (-.35, .35)]
def relais(k):
    k.cyl((0, 0, 0), (0, 0, 1.6), 5.2, "beton", 4.6, 40, .12); k.cyl((0, 0, 1.6), (0, 0, 2.4), 3.4, "acierf", 3.0, 40, .08); k.lattice((0, 0, 2.2), (0, 0, 34), 2.3, .55, 11, .20, "acier"); k.cyl((0, 0, 2.), (0, 0, 41), .34, "acierf", .1)
    for z, r in ((15, 2.3), (24, 1.7), (32, 1.2)): k.torus((0, 0, z), r, .14, "blanc"); k.torus((0, 0, z - .35), r * .97, .06, "croix")
    for a, z in ((0, 13), (2.1, 18), (4.2, 21.5), (1, 27)): x, y = math.cos(a), math.sin(a); k.cyl((x * 1.6, y * 1.6, z), (x * 2.6, y * 2.6, z), 0.3, "blanc", 1.35, 28); k.cyl((x * 2.0, y * 2.0, z), (x * 3.2, y * 3.2, z), .07, "acierf")
    k.ball((0, 0, 41.2), .45, "croix"); [k.box((math.cos(a) * 4.0, math.sin(a) * 4.0, 2.1), (1.4, 1.0, 1.3), "acierf", .08, (0, 0, a)) for a in np.arange(6) * math.pi / 3]; [k.box((math.cos(a) * 4.72, math.sin(a) * 4.72, 2.1), (.04, .5, .16), "croix", .01, (0, 0, a)) for a in np.arange(6) * math.pi / 3]
def monument(k):
    for i, (R, r, ax) in enumerate(((9, .7, (.3, .1, 1)), (7, .55, (-.5, .6, .7)), (5.2, .42, (.8, -.4, .5)))):
        n = 64; bm = bmesh.new(); g = []
        for a in np.arange(n) * 2 * math.pi / n:
            w = r * (1 + .5 * math.sin(a * 3 + i)); g.append([bm.verts.new((math.cos(a) * (R + dx * w * .5), math.sin(a) * (R + dx * w * .5), dz * w * 1.7)) for dx, dz in ((-1, 0), (0, -1), (1.2, 0), (0, 1))])
        for q in range(n):
            for j in range(4): bm.faces.new((g[q][j], g[(q + 1) % n][j], g[(q + 1) % n][(j + 1) % 4], g[q][(j + 1) % 4]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); k.obj(bm, "acierf", Vector(ax).to_track_quat("Z", "Y").to_matrix().to_4x4(), .05, smooth=False)
        k.torus((0, 0, 0), R - r * .75, .08, "ambre", ax, 64, 6)
    k.ball((0, 0, 0), 1.7, "ambre"); r = np.random.default_rng(2)
    for i in range(26): v = Vector(r.standard_normal(3)).normalized(); k.cyl(v * 1.4, v * r.uniform(2.4, 3.8), .34, "acier", .02, 5)
def grue(k):
    k.lattice((0, 0, 0), (0, 0, 34), 1.1, 1.1, 14, .16, "jaune"); k.box((0, 0, .5), (5, 5, 1.), "beton", .1); k.lattice((0, 9, 35), (0, -30, 35), .8, .5, 16, .12, "jaune"); k.lattice((0, 0, 34), (0, 0, 41), .8, .2, 3, .14, "jaune"); k.beam((0, 0, 41), (0, -20, 35.6), .07, "acierf"); k.beam((0, 0, 41), (0, 8.5, 35.6), .07, "acierf"); k.box((0, 8, 33.6), (1.8, 2.4, 2.2), "beton", .08); k.box((1.6, -1, 33.6), (1.3, 1.6, 1.9), "glass", .1); k.beam((0, -20, 34.4), (0, -20, 15), .05, "noir"); k.box((0, -20, 14.6), (.5, .5, .9), "acierf", .1)
def navire(k):
    k.loft([(-60, .4, 5, 13, 2.2), (-54, 4.5, -1, 12.6, 2.6), (-44, 9, -4, 11.6, 3.4), (-25, 11, -5, 10.6, 5), (40, 11, -5, 10.6, 5), (54, 9.6, -3, 11, 4), (60, 8, 2, 11.2, 4)], "rouge", n=36); k.loft([(-60, .3, 11.4, 13.5, 2.2), (-54, 4.7, 9.0, 13.2, 3.4), (-44, 9.1, 8.6, 12.2, 5), (-25, 11.1, 8.4, 11.0, 8), (40, 11.1, 8.4, 11.0, 8), (54, 9.7, 8.6, 11.4, 6), (60, 8.1, 8.8, 11.6, 6)], "noir", n=28)
    k.box((0, 46, 18), (17, 11, 15), "blanc", .6, taper=(.92, .9)); k.box((0, 44.5, 27), (20, 7, 3), "blanc", .4); k.box((0, 41., 27.2), (18.6, .3, 1.4), "glass", .1); [k.box((0, 40.7, z), (13.6, .2, .8), "glass", .05) for z in (14, 17, 20, 23)]; k.cyl((0, 52, 24), (0, 53, 35), 2.2, "rouge", 1.8, 24); k.lattice((0, 45, 28), (0, 45, 37), .5, .2, 5, .1, "acier"); r = np.random.default_rng(4); C = ["rouille", "solaire", "kaki", "jaune", "rouge", "blanc", "acierf"]
    for i in range(7):
        for j in range(3):
            for h in range(int(r.integers(1, 4))): k.box((-6.6 + j * 6.6, -40 + i * 12, 12.2 + h * 2.65), (6.1, 11.4, 2.55), C[int(r.integers(0, 7))], .06)
def satellite(k):
    k.cyl((0, -3.2, 0), (0, 3.2, 0), 1.9, "or", n=12, bevel=.1); k.cyl((0, -3.2, 0), (0, -5.2, 0), 1.2, "acierf", .7, 16); k.cyl((0, 3.2, 0), (0, 4.4, 0), .5, "blanc", 2.4, 32); k.cyl((0, 3.9, 0), (0, 6., 0), .08, "acierf"); k.torus((0, 0, 0), 2.0, .16, "blanc", (0, 1, 0)); k.torus((0, 1.8, 0), 1.98, .1, "croix", (0, 1, 0))
    for x in (-1, 1):
        k.beam((x * 1.8, 0, 0), (x * 15.5, 0, 0), .2, "acier"); [k.box((x * (4 + i * 3.8), 0, 0), (3.5, 5.6, .10), "solaire", .03) for i in range(4)]; [k.box((x * (4 + i * 3.8), j * 1.4 - 2.1, .06), (3.5, .05, .04), "blanc", .005) for i in range(4) for j in range(4)]
def wagon(k):
    k.box((0, 0, 1.0), (2.7, 9.6, .22), "acierf", .04); k.box((0, 0, 2.4), (2.7, 9.4, 2.7), "bois", .05); [k.box((x * 1.38, -4.4 + i * .8, 2.4), (.08, .1, 2.7), "acierf", .01) for i in range(12) for x in (-1, 1)]; [k.box((x * 1.37, 0, z), (.05, 9.4, .05), "noir", .005) for z in (1.6, 2.1, 2.6, 3.1) for x in (-1, 1)]; k.loft([(-4.85, 1.45, 3.65, 4.15, 2.4), (4.85, 1.45, 3.65, 4.15, 2.4)], "neige", n=20); [k.box((x * 1.40, 0, 2.4), (.08, 2., 2.4), "rouille", .03) for x in (-1, 1)]; [k.box((x * 1.38, y, 3.25), (.06, .9, .4), "noir", .01) for x in (-1, 1) for y in (-3, 3)]
    for y in (-3.3, -2.1, 2.1, 3.3): [k.cyl((x * .72, y, .46), (x * .86, y, .46), .46, "acier", n=22) for x in (-1, 1)]; k.cyl((-.8, y, .46), (.8, y, .46), .08, "acierf")
def loco(k):
    k.cyl((0, -4.6, 2.3), (0, 1.8, 2.3), 1.0, "noir", n=30, bevel=.05); [k.torus((0, y, 2.3), 1.01, .05, "acier", (0, 1, 0)) for y in (-4.5, -3, -1.5, 0, 1.5)]; k.cyl((0, -4.6, 2.3), (0, -4.85, 2.3), .86, "acierf", .7, 28); k.cyl((0, -3.7, 3.1), (0, -3.7, 4.3), .28, "noir", .42, 20); k.ball((0, -1.6, 3.3), .42, "acier"); k.box((0, 3.1, 2.7), (2.6, 2.6, 3.), "noir", .08); k.loft([(1.6, 1.5, 4.1, 4.55, 2.4), (4.7, 1.5, 4.1, 4.55, 2.4)], "neige", n=20); k.box((0, 0, 1.15), (2.4, 9.6, .3), "acierf", .04); k.cyl((0, -4.8, 3.3), (0, -5.05, 3.3), .26, "phare"); k.box((0, -5.2, .7), (2.6, .5, .7), "rouge", .1, taper=(1, .3)); [k.box((x * 1.31, 3., 3.3), (.04, 1., .8), "fenetre", .03) for x in (-1, 1)]
    for x in (-1, 1): [k.torus((x * .95, y, .82), .72, .1, "acierf", (1, 0, 0), 28, 8) for y in (-1.8, 0, 1.8)]; [k.beam((x * .95, y, .82 + math.cos(a) * -.7), (x * .95, y + math.sin(a) * .01, .82 + .7), .07, "acierf") for y in (-1.8, 0, 1.8) for a in (0,)]; k.box((x * 1.08, 0, .7), (.07, 4., .14), "acier", .02); k.cyl((x * 1.05, -4.3, 1.), (x * 1.05, -3., 1.), .34, "noir"); [k.cyl((x * .78, y, .44), (x * .9, y, .44), .42, "acierf") for y in (-3.4, 3.5)]
def maison(k):
    k.box((0, 0, 1.6), (6.4, 8.4, 3.4), "platre", .05); k.box((0, 0, .3), (6.6, 8.6, .7), "beton", .08)
    bm = bmesh.new(); P = [(-3.8, 3.1), (0, 6.6), (3.8, 3.1), (3.5, 2.95), (0, 6.15), (-3.5, 2.95)]; a = [bm.verts.new((x, -4.8, z)) for x, z in P]; b = [bm.verts.new((x, 4.8, z)) for x, z in P]; [bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i])) for i in range(6)]; bm.faces.new(a[::-1][:0] or [a[0], a[5], a[4], a[1]]); bm.faces.new([a[1], a[4], a[3], a[2]]); bm.faces.new([b[0], b[1], b[4], b[5]]); bm.faces.new([b[1], b[2], b[3], b[4]]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); k.obj(bm, "neige", None, .05)
    for y in (-4.18, 4.18): bm = bmesh.new(); bm.faces.new([bm.verts.new((x, y, z)) for x, z in ((-3.2, 3.2), (0, 6.1), (3.2, 3.2))]); k.obj(bm, "bois"); bm = bmesh.new(); bm.faces.new([bm.verts.new((x, y, z)) for x, z in ((3.2, 3.2), (0, 6.1), (-3.2, 3.2))]); k.obj(bm, "bois")
    for y in (-4.22, 4.22):
        for x in (-3.1, -1, 1, 3.1): k.beam((x, y, .5), (x, y, 3.3), .18, "bois")
        k.beam((-3.2, y, 3.2), (3.2, y, 3.2), .2, "bois")
    k.box((0, -4.25, 1.3), (1.1, .12, 2.2), "bois", .03); [k.box((x, -4.24, 1.8), (1., .1, 1.), "fenetre", .02) for x in (-2.05, 2.05)]; [k.box((s * 3.22, y, 1.8), (.1, 1., 1.), "fenetre", .02) for s in (-1, 1) for y in (-2, 1.6)]; [k.box((s * 3.27, y + d, 1.8), (.06, .45, 1.15), "bois", .02) for s in (-1, 1) for y in (-2, 1.6) for d in (-.76, .76)]; k.box((1.7, 1.8, 6.), (.8, .8, 2.2), "beton", .05); k.box((1.7, 1.8, 7.15), (1., 1., .2), "neige", .06)
def baraque(k):
    k.box((0, 0, 1.5), (6, 16, 3.), "bois", .04); k.loft([(-8.5, 3.5, 2.3, 4.7, 2.2), (8.5, 3.5, 2.3, 4.7, 2.2)], "ardoise", n=24); k.loft([(-8.6, 3.0, 3.4, 4.85, 2.2), (8.6, 3.0, 3.4, 4.85, 2.2)], "neige", n=24); [k.box((s * 3.02, -6 + i * 3, 1.8), (.08, 1.1, .7), "noir", .02) for i in range(5) for s in (-1, 1)]; k.box((0, -8.04, 1.2), (1.3, .1, 2.2), "acierf", .03); [k.beam((s * 3.03, -7.9 + i * 2.25, 0), (s * 3.03, -7.9 + i * 2.25, 3.), .14, "acierf") for i in range(8) for s in (-1, 1)]
def etai(k):
    [k.beam((x * 1.9, 0, 0), (x * 1.7, 0, 3.1), .22, "acierf") for x in (-1, 1)]; k.beam((-2.1, 0, 3.2), (2.1, 0, 3.2), .26, "acierf"); [k.beam((x * 1.75, 0, 2.3), (x * .9, 0, 3.1), .14, "rouille") for x in (-1, 1)]; [k.box((x * 1.9, 0, .06), (.5, .5, .12), "rouille", .02) for x in (-1, 1)]; [k.ball((x, -.14, 3.2), .05, "acier", n=8) for x in (-1.5, -.5, .5, 1.5)]
def fusil(k):
    k.box((0, -.08, 0), (.045, .42, .075), "noir", .012); k.cyl((0, -.28, .012), (0, -.62, .012), .013, "acierf", n=10); k.cyl((0, -.28, .0), (0, -.44, .0), .026, "noir", n=10); k.box((0, .22, -.02), (.035, .24, .085), "noir", .015, taper=(1, .9)); k.box((0, -.06, -.11), (.03, .06, .17), "acierf", .008, (.2, 0, 0)); k.box((0, .07, -.075), (.03, .045, .11), "noir", .01, (-.3, 0, 0)); k.box((0, -.05, .062), (.026, .14, .03), "acierf", .006); k.box((0, -.13, .062), (.02, .01, .02), "feu", .002)
def eclat(k):
    r = np.random.default_rng(5); bm = bmesh.new(); [bm.verts.new((x * w, y, z * h)) for y, w, h in ((-.34, .006, .006), (-.1, .07, .022), (.08, .085, .03), (.26, .03, .015)) for x, z in ((-1, r.uniform(-.3, .3)), (0, 1), (1, r.uniform(-.3, .3)), (0, -1))]; bmesh.ops.convex_hull(bm, input=bm.verts[:]); k.obj(bm, "acier", smooth=False)
def lameverre(k):
    bm = bmesh.new(); [bm.verts.new((x * w, y, z * h)) for y, w, h in ((-.95, .003, .003), (-.75, .022, .006), (.0, .036, .010)) for x, z in ((-1, 0), (0, 1), (1, 0), (0, -1))]; bmesh.ops.convex_hull(bm, input=bm.verts[:]); k.obj(bm, "bleu", smooth=False); k.cyl((0, 0, 0), (0, .2, 0), .016, "noir", n=10); k.box((0, .0, 0), (.09, .02, .025), "acierf", .005)
def wagonnet(k): k.loft([(-.9, .45, .5, 1.3, 5, 1.35), (.9, .45, .5, 1.3, 5, 1.35)], "rouille", n=24); [k.cyl((x * .42, y, .2), (x * .52, y, .2), .2, "acierf", n=16) for x in (-1, 1) for y in (-.5, .5)]; k.box((0, 0, .42), (.7, 1.6, .12), "acierf", .02); k.ball((0, 0, 1.2), .5, "ardoise", (1., 1.5, .5), 10)
def lampadaire(k): k.cyl((0, 0, 0), (0, 0, .6), .14, "acierf", .09, 12); k.cyl((0, 0, .5), (0, 0, 6.6), .075, "acierf", .05, 10); [k.cyl(a, b, .045, "acierf", n=8) for a, b in (((0, 0, 6.5), (0, -.5, 7.0)), ((0, -.5, 7.0), (0, -1.5, 7.15)))]; k.box((0, -1.6, 7.12), (.26, .7, .1), "acierf", .04); k.box((0, -1.6, 7.06), (.2, .56, .03), "phare", .01)
def cuve(k): k.cyl((0, 0, 0), (0, 0, 12), 7, "blanc", n=40, bevel=.2); k.ball((0, 0, 12), 7, "blanc", (1, 1, .22), 32); [k.torus((0, 0, z), 7.05, .1, "acier") for z in (3, 6, 9)]; [k.beam((7.2, -.3, z * .5), (7.2, .3, z * .5), .05, "acier") for z in range(1, 25)]; [k.beam((7.2, y, 0), (7.2, y, 12.6), .06, "acier") for y in (-.3, .3)]; k.box((0, -7.0, 7.5), (3., .2, 3.), "croix", .02)
def cheminee(k): k.cyl((0, 0, 0), (0, 0, 46), 3.6, "beton", 2.2, 32); [k.torus((0, 0, z), r, .16, "rouge") for z, r in ((45.6, 2.3), (40, 2.45), (34, 2.6))]; k.cyl((0, 0, 0), (0, 0, 4), 4.6, "beton", 3.8, 32, .1); [k.beam((3.75 - z * .06, 0, z * 2.), (3.65 - z * .06, 0, z * 2. + 1.6), .12, "acier") for z in range(1, 20)]; [k.ball((math.cos(a) * 2.3, math.sin(a) * 2.3, 45.9), .22, "feu", n=8) for a in (0, 2.1, 4.2)]
def halle(k):
    k.box((0, 0, 5), (26, 44, 10), "rouille", .1); [k.box((s * 13.05, -20 + i * 5, 5), (.5, .6, 10), "acierf", .04) for i in range(9) for s in (-1, 1)]; [k.box((s * 13.05, -17.5 + i * 5, 6.6), (.12, 3.6, 2.6), "fenetre" if (i * 3 + s) % 4 else "glass", .04) for i in range(8) for s in (-1, 1)]
    for i in range(6):
        bm = bmesh.new(); y0 = -22 + i * 7.33; P = [(y0, 10), (y0, 13.4), (y0 + 7.33, 10)]; a = [bm.verts.new((-13, *p)) for p in P]; b = [bm.verts.new((13, *p)) for p in P]; bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[j], b[j], b[(j + 1) % 3], a[(j + 1) % 3])) for j in range(3)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); k.obj(bm, "ardoise", smooth=False); k.box((0, y0 - .06, 11.8), (24, .12, 2.4), "glass", .03)
    k.box((0, -22.1, 3.6), (9, .3, 7), "acierf", .05); [k.box((0, -22.3, .8 + j * 1.), (8.6, .08, .1), "acier", .01) for j in range(7)]; k.box((0, -22.3, 8.4), (4, .1, 1.6), "croix", .02)
def banc(k): [k.box((x, 0, .22), (.07, .52, .44), "acierf", .02) for x in (-.72, .72)]; [k.box((0, -.20 + i * .115, .455), (1.8, .095, .045), "bois", .012) for i in range(4)]; [k.box((0, .27 + i * .025, .60 + i * .13), (1.8, .035, .10), "bois", .012, (-.18, 0, 0)) for i in range(3)]; [k.beam((x, .22, .42), (x, .34, .92), .05, "acierf") for x in (-.72, .72)]
def poubelle(k): k.cyl((0, 0, .06), (0, 0, .92), .27, "acierf", .30, 20, .02); [k.box((math.cos(a) * .30, math.sin(a) * .30, .50), (.025, .07, .78), "acier", .008, (0, 0, a)) for a in np.arange(16) * math.pi / 8]; k.torus((0, 0, .94), .29, .03, "acier", n=24, k=8); k.cyl((0, 0, 1.0), (0, 0, 1.08), .31, "acierf", .22, 20, .02); [k.beam((x, 0, .92), (x, 0, 1.02), .03, "acier") for x in (-.27, .27)]
def borne(k): k.cyl((0, 0, 0), (0, 0, .08), .20, "rouge", n=18, bevel=.015); k.cyl((0, 0, .08), (0, 0, .66), .125, "rouge", .115, 18); k.torus((0, 0, .66), .125, .025, "rouge", n=20, k=8); k.ball((0, 0, .68), .12, "rouge", (1, 1, 1.1), 14); k.cyl((0, 0, .80), (0, 0, .87), .035, "acier", n=6); [k.cyl((s * .10, 0, .50), (s * .23, 0, .50), .062, "acier", n=12, bevel=.01) for s in (-1, 1)]; k.cyl((0, -.10, .44), (0, -.24, .44), .085, "acier", n=14, bevel=.01)
def feu_rouge(k): k.cyl((0, 0, 0), (0, 0, .5), .13, "acierf", .10, 14); k.cyl((0, 0, .45), (0, 0, 5.3), .065, "acierf", .05, 10); k.cyl((0, 0, 5.1), (0, -2.6, 5.35), .045, "acierf", .035, 8); k.box((0, -2.6, 4.95), (.30, .24, .95), "noir", .05); [k.cyl((0, -2.72, 5.25 - i * .30), (0, -2.75, 5.25 - i * .30), .10, m, n=16) for i, m in enumerate(("feu", "ambref", "vertf"))]; [k.box((0, -2.80, 5.36 - i * .30), (.24, .16, .02), "noir", .005) for i in range(3)]; k.box((0, -.16, 2.5), (.24, .20, .55), "noir", .04); k.cyl((0, -.27, 2.62), (0, -.29, 2.62), .08, "feu", n=14); k.cyl((0, -.27, 2.38), (0, -.29, 2.38), .08, "vertf", n=14)
def kiosque(k): k.cyl((0, 0, 0), (0, 0, .35), 1.35, "acierf", n=8, bevel=.04); k.cyl((0, 0, .35), (0, 0, 2.6), 1.25, "vertp", n=8, bevel=.03); [k.box((math.cos(a) * 1.16, math.sin(a) * 1.16, 1.7), (.05, .72, 1.1), "fenetre", .02, (0, 0, a)) for a in np.arange(8) * math.pi / 4 + math.pi / 8]; k.cyl((0, 0, 2.6), (0, 0, 2.85), 1.7, "acierf", 1.55, 8, .03); k.ball((0, 0, 2.85), 1.4, "vertp", (1, 1, .42), 16); k.cyl((0, 0, 3.3), (0, 0, 3.9), .10, "or", .02, 8)
def sapin(k):
    k.cyl((0, 0, 0), (0, 0, 2.5), .22, "bois", .16, 8); r = np.random.default_rng(3)
    for i in range(6):
        n = 22; bm = bmesh.new(); z = 1.4 + i * 1.35; R = 2.5 * (1 - i / 6.6); top = bm.verts.new((0, 0, z + 2.1)); ring = [bm.verts.new((math.cos(a) * R * q, math.sin(a) * R * q, z - (.35 if j % 2 else .0) + r.uniform(-.12, .12))) for j, a in enumerate(np.arange(n) * 2 * math.pi / n) for q in ((1.12 if j % 2 else .74),)]; c = bm.verts.new((0, 0, z + .5)); [bm.faces.new((top, ring[j], ring[(j + 1) % n])) for j in range(n)]; [bm.faces.new((c, ring[(j + 1) % n], ring[j])) for j in range(n)]; k.obj(bm, "paint", smooth=False)
ALL = [n for n, f in list(globals().items()) if callable(f) and getattr(f, "__code__", None) and f.__code__.co_varnames[:1] == ("k",) and f.__code__.co_argcount == 1]
def make(n, out):
    bpy.ops.wm.read_factory_settings(use_empty=True); k = K(); globals()[n](k); V, F, NR, C, U, U2 = [], [], [], [], [], []; base = 0
    for o, m in k.p:
        c, me_, ro, pa, em = MAT[m]; me = o.data; me.calc_loop_triangles(); key = {}; col = lin(c)
        for t in me.loop_triangles:
            idx = []
            for li, vi in zip(t.loops, t.vertices):
                no = me.corner_normals[li].vector; q = (vi, round(no.x, 2), round(no.y, 2), round(no.z, 2))
                if q not in key: key[q] = base; base += 1; V.append(me.vertices[vi].co[:]); NR.append(no[:]); C.append(col); U.append((me_, ro)); U2.append((pa, em))
                idx.append(key[q])
            F.append(idx)
    V, NR, C = map(np.array, (V, NR, C)); V[:, :2] *= -1; NR[:, :2] *= -1; sz = np.ptp(V, 0).max(); tr = BVHTree.FromPolygons([Vector(v) for v in V], F); i = np.arange(14) + .5; z = .15 + .85 * i / 14; a = math.pi * (1 + 5 ** .5) * i; rr = np.sqrt(1 - z * z); HS = np.stack([rr * np.cos(a), rr * np.sin(a), z], 1); D = min(3., sz * .35); ao = np.ones(len(V))
    for j in range(len(V)):
        nn = Vector(NR[j]); 
        if nn.length < .1: continue
        u = nn.orthogonal().normalized(); v = nn.cross(u); p = Vector(V[j]) + nn * sz * .002; h = 0
        for q in HS:
            d = u * q[0] + v * q[1] + nn * q[2]; w = tr.ray_cast(p, d, D)[3]; g = (p.z + d.z * D) < 0 and p.z > 0 and d.z < 0
            h += (1 - .6 * w / D) if w is not None else (.45 if g and n not in ("satellite", "monument", "drone", "tourelle", "tchar", "rotor", "fusil", "eclat", "lameverre") else 0)
        ao[j] = max(.22, 1 - h / 14 * 1.05)
    e = np.array(U2)[:, 1] > .1; ao[e] = 1.; me = bpy.data.meshes.new(n); me.from_pydata(V.tolist(), [], F); me.polygons.foreach_set("use_smooth", [True] * len(F)); me.normals_split_custom_set_from_vertices(NR.tolist()); at = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); at.data.foreach_set("color", np.concatenate([C * ao[:, None], ao[:, None]], 1).astype("f").ravel())
    lp = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lp); 
    for nm, A in (("UVMap", U), ("UV2", U2)): l = me.uv_layers.new(name=nm); B = np.array(A, float)[lp]; B[:, 1] = 1 - B[:, 1]; l.data.foreach_set("uv", B.ravel())
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o); o.select_set(True); m = bpy.data.materials.new("m"); me.materials.append(m)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, n + ".glb"), export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_materials="NONE", export_normals=True, export_texcoords=True); print("OBJET", n, len(F), "tri", len(V), "som", flush=True)
if __name__ == "__main__":
    for n in sys.argv[2:] or ALL:
        try: make(n, sys.argv[1])
        except Exception: import traceback; print("ECHEC", n); traceback.print_exc()
