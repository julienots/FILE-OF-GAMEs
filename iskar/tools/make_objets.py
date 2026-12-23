"""Véhicules, machines et décors (Blender). Un seul matériau : couleur et occlusion par sommet,
UV = (métal, rugosité), UV2 = (part peinte, lueur). python make_objets.py SORTIE [nom ...]"""
import bpy, bmesh, numpy as np, math, sys, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
lin = lambda h: tuple((c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)))
# matière : couleur, métal, rugosité, peinture, lueur
MAT = {"feur": ("6a0a06", 0, .12, 0, .22), "alu": ("a9adb2", .45, .34, 0, 0), "optique": ("c9d3da", .8, .08, 0, .10), "plastique": ("0d0e10", 0, .62, 0, 0), "ambref": ("5a3a08", 0, .3, 0, .06), "vertf": ("0b3a1a", 0, .3, 0, .06), "vertp": ("1d3b2c", .3, .45, 0, 0), "paint": ("ffffff", .35, .30, 1, 0), "glass": ("0b1016", .1, .06, 0, 0), "gom": ("101012", 0, .9, 0, 0), "chrome": ("b8bcc0", 1, .22, 0, 0), "noir": ("17191c", .2, .55, 0, 0), "acier": ("6a6f76", 1, .42, 0, 0), "acierf": ("33373c", 1, .5, 0, 0),
 "phare": ("fff4d8", 0, .3, 0, 1.), "feu": ("ff2a18", 0, .3, 0, .8), "rouge": ("a5261c", .2, .5, 0, 0), "kaki": ("4d5340", .3, .62, 0, 0), "kakif": ("363b2e", .3, .7, 0, 0), "beton": ("8d8a84", 0, .92, 0, 0), "bois": ("4a3626", 0, .9, 0, 0), "rouille": ("6b3a22", .5, .85, 0, 0),
 "planche": ("8c6f4e", 0, .85, 0, 0), "tuile": ("86543f", 0, .82, 0, 0), "pierre": ("8b8272", 0, .92, 0, 0), "volet": ("35566b", 0, .7, 0, 0), "paille": ("a39064", 0, .95, 0, 0), "vertt": ("24562a", .25, .4, 0, 0), "toile": ("b5aa90", 0, .92, 0, 0), "onde": ("2c5f68", 0, .06, 0, 0), "granit": ("9a968d", 0, .55, 0, 0), "terre": ("3a2a1c", 0, .95, 0, 0), "coque": ("e6e4dc", .05, .3, 0, 0), "voilure": ("ece6d6", 0, .8, 0, 0), "ambre": ("ff9a3c", 0, .4, 0, 1.), "bleu": ("5ad0ff", 0, .3, 0, 1.), "blanc": ("d9d9d4", .1, .5, 0, 0), "or": ("d8a23c", .9, .35, 0, 0), "solaire": ("142a5c", .6, .2, 0, 0), "jaune": ("d8a21c", .2, .5, 0, 0), "neige": ("e4e9f0", 0, .8, 0, 0), "ardoise": ("2b2e36", 0, .85, 0, 0), "platre": ("a59a88", 0, .95, 0, 0), "fenetre": ("ffbe6a", 0, .5, 0, .7), "croix": ("c8372a", 0, .6, 0, .35)}
VIF = False  # arêtes vives au-delà de 43° (objets de campagne)
class K:
    def __init__(s): s.p = []
    def obj(s, bm, mat, M=None, bevel=0, seg=2, smooth=True, sub=0):
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o)
        if M is not None: me.transform(M)
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        if bevel: m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = seg; m.limit_method = "ANGLE"; m.angle_limit = .6; bpy.ops.object.modifier_apply(modifier="b")
        if sub: m = o.modifiers.new("s", "SUBSURF"); m.levels = sub; bpy.ops.object.modifier_apply(modifier="s")
        o.data.polygons.foreach_set("use_smooth", [smooth] * len(o.data.polygons)); VIF and smooth and o.data.set_sharp_from_angle(angle=.75); o.select_set(False); s.p.append((o, mat)); return o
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

def _itp(st, y, c): ys = [q[0] for q in st]; return float(np.interp(y, ys, [q[c] for q in st]))
def _arbre(o): return BVHTree.FromPolygons([v.co[:] for v in o.data.vertices], [p.vertices[:] for p in o.data.polygons])
def _nappe(k, tr, A, B, d, mat, off=.005, nu=10, nv=1):
    """Pièce épousant la tôle : grille entre deux lignes A et B, projetée selon d (ou vers l'axe de la voiture si d est une hauteur)."""
    def su(L, t):
        L = [Vector(p) for p in L]; c = [0.]; [c.append(c[-1] + (q - p).length) for p, q in zip(L, L[1:])]; t *= c[-1]
        for i in range(len(L) - 1):
            if t <= c[i + 1] + 1e-9: return L[i].lerp(L[i + 1], (t - c[i]) / max(c[i + 1] - c[i], 1e-9))
        return L[-1]
    bm = bmesh.new(); G = []; moy = Vector()
    for i in range(nu + 1):
        r = []
        for j in range(nv + 1):
            p = su(A, i / nu).lerp(su(B, i / nu), j / nv); v = (Vector((0, p.y, d)) - p).normalized() if isinstance(d, (int, float)) else Vector(d).normalized(); h, n, _, _ = tr.ray_cast(p - v * 1.2, v, 3.)
            if h is None: h, n = p, -v
            if n.dot(v) > 0: n = -n
            moy += n; r.append(bm.verts.new(h + n * off))
        G.append(r)
    for a, b in zip(G, G[1:]):
        for j in range(nv): bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    bm.normal_update()
    if sum((f.normal.dot(moy) for f in bm.faces)) < 0: [f.normal_flip() for f in bm.faces]
    return k.obj(bm, mat)
def _fil(k, tr, L, d, mat, w=.011, off=.003, nu=None, u=None):
    """Joint ou jonc : ruban de largeur w le long de L ; u = sens de la largeur."""
    L = [Vector(p) for p in L]; n = nu or max(2, int(sum((b - a).length for a, b in zip(L, L[1:])) / .10)); A, B = [], []
    for i, p in enumerate(L): t = (L[min(i + 1, len(L) - 1)] - L[max(i - 1, 0)]).normalized(); v = Vector(d).normalized() if not isinstance(d, (int, float)) else (Vector((0, p.y, d)) - p).normalized(); e = (Vector(u) if u else t.cross(v)).normalized() * w / 2; A.append(p + e); B.append(p - e)
    return _nappe(k, tr, A, B, d, mat, off, n, 1 if w < .05 else 4)
def _tour(k, x, y, z, prof, mat, n=26):
    """Révolution autour de l'essieu : prof = (rayon, décalage vers l'extérieur)."""
    sg = 1 if x > 0 else -1; bm = bmesh.new(); G = [[bm.verts.new((x + sg * o, y + r * math.cos(a), z + r * math.sin(a))) for r, o in prof] for a in np.arange(n) * 2 * math.pi / n]
    for i in range(n):
        for j in range(len(prof) - 1): bm.faces.new((G[i][j], G[(i + 1) % n][j], G[(i + 1) % n][j + 1], G[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.normal_update(); f = bm.faces[0] if len(prof) < 5 else max(bm.faces, key=lambda f: (f.calc_center_median() - Vector((x, y, z))).length)
    return k.obj(bm, mat)
def _roue(k, x, y, r, w, br=5):
    sg = 1 if x > 0 else -1; h = w / 2; _tour(k, x, y, r, [(r * .68, -h * .8), (r * .90, -h), (r * .985, -h * .78), (r, 0), (r * .985, h * .78), (r * .90, h), (r * .70, h * .86), (r * .68, h * .6)], "gom", 24)
    _tour(k, x, y, r, [(r * .71, h * .88), (r * .675, h * .92), (r * .64, h * .55), (r * .62, -h * .3)], "alu", 24); k.cyl((x - sg * h * .5, y, r), (x - sg * h * .25, y, r), r * .66, "plastique", n=18); k.cyl((x - sg * h * .1, y, r), (x + sg * h * .05, y, r), r * .46, "acier", n=18); k.box((x + sg * h * .1, y + r * .36, r + r * .1), (w * .3, r * .2, r * .42), "rouge", 0)
    for i in range(br):
        for e in (-.17, .17):
            a = i * 2 * math.pi / br + e; bm = bmesh.new(); q = [(-.055, .10), (.055, .10), (.040, .66), (-.040, .66)]; f = [bm.verts.new((x + sg * (h * (.62 if z < .3 else .74)), y + (z * math.cos(a) - t * math.sin(a)) * r, r + (z * math.sin(a) + t * math.cos(a)) * r)) for t, z in q]; g = [bm.verts.new((v.co.x - sg * h * .35, v.co.y, v.co.z)) for v in f]
            bm.faces.new(f); [bm.faces.new((f[j], g[j], g[(j + 1) % 4], f[(j + 1) % 4])) for j in range(4)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); 
            if bm.faces[0].normal.x * sg < 0: [t.normal_flip() for t in bm.faces]
            k.obj(bm, "alu", smooth=False)
    k.cyl((x + sg * h * .3, y, r), (x + sg * h * .78, y, r), r * .13, "alu", r * .10, 12)
def _auto(k, P):
    C, G = P["caisse"], P["serre"]; ro, (y1, y2), lx = P["roue"], P["ess"], P["lx"]; ca = k.loft(C, "paint", n=48, e=4.6)
    for y in (y1, y2):
        for x in (-1, 1): # passages de roue creusés dans la tôle
            bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=28, radius1=ro + .055, radius2=ro + .055, depth=.60); me = bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("c", me); bpy.context.scene.collection.objects.link(o); o.matrix_world = Matrix.Translation((x * (lx - .06), y, ro)) @ Matrix.Rotation(math.pi / 2, 4, "Y"); bpy.context.view_layer.update(); bpy.context.view_layer.objects.active = ca; m = ca.modifiers.new("b", "BOOLEAN"); m.operation = "DIFFERENCE"; m.object = o; m.solver = "EXACT"; bpy.ops.object.modifier_apply(modifier="b"); bpy.data.objects.remove(o)
            k.cyl((x * (lx - .37), y, ro), (x * (lx - .33), y, ro), ro + .06, "plastique", n=22); _roue(k, x * (lx - .10), y, ro, P.get("larg", .215), P.get("br", 5))
            g = bmesh.new(); N = 18; L = []
            for i in range(N + 1): a = math.radians(-8 + 196 * i / N); L.append([g.verts.new((x * (_itp(C, y, 1) + e - .012), y + math.cos(a) * r, ro + math.sin(a) * r)) for r, e in ((ro + .050, -.05), (ro + .052, .012), (ro + .085, .010), (ro + .10, -.02))])
            for a, b in zip(L, L[1:]): [g.faces.new((a[j], b[j], b[j + 1], a[j + 1])) for j in range(3)]
            bmesh.ops.recalc_face_normals(g, faces=g.faces[:]); g.normal_update()
            if sum(f.normal.x * x for f in g.faces) < 0: [f.normal_flip() for f in g.faces]
            k.obj(g, P.get("aile", "paint"))
    se = k.loft(G, "glass", n=40); T, V = _arbre(ca), _arbre(se); h = lambda y: _itp(C, y, 3); hv = lambda y: _itp(G, y, 3); a0, a1, b0, b1, c1, c0 = P["mont"]; zc = h(0) + .12; xh = P["xh"]; xb = P["xb"]
    # pavillon, montants, joncs
    _nappe(k, V, [(-xh, a1 - .02, 2), (0, a1 - .05, 2), (xh, a1 - .02, 2)], [(-xh, c1 + .02, 2), (0, c1 + .06, 2), (xh, c1 + .02, 2)], (0, 0, -1), "paint", .016, 12, 8)
    for x in (-1, 1):
        A, R = (x * xb, a0, h(a0) + .01), (x * xh, a1, hv(a1) - .02); Cb, Ch = (x * xb, c0, h(c0) + .01), (x * xh, c1, hv(c1) - .03)
        _fil(k, V, [A, R], zc, "paint", .075, .016, 12); _fil(k, V, [R, (x * xh, (a1 + c1) / 2, hv((a1 + c1) / 2) - .02), Ch], zc, "paint", .10, .014, 8, u=(x * .5, 0, 1)); _fil(k, V, [Ch, Cb], zc, "paint", P.get("cu", .17), .016, 12)
        _fil(k, V, [(x * xb, b0, h(b0)), (x * xh, b1, hv(b1) - .06)], zc, "plastique", .085, .012, 8)
        if "dd" in P: _fil(k, V, [(x * xb, P["dd"], h(P["dd"])), (x * xh, P["dd"] - .02, hv(P["dd"]) - .06)], zc, "paint", .10, .014, 8)
        _fil(k, V, [(x * xb, a0 + .12, h(a0) + .035), (x * xb, 0, h(0) + .03), (x * xb, c0 - .1, h(c0) + .03)], (-x, 0, 0), P.get("jonc", "chrome"), .022, .013, 14)
        # portes
        D = (-x, 0, 0); s0 = P["bas"]; d0, d1, d2 = P["portes"]; g = lambda *q: [(x * 1.2, y, z) for y, z in q]
        _fil(k, T, g((d0, h(d0) - .035), (d0 - .03, h(d0) - .3), (d0 - .01, s0 + .06), (d0 + .05, s0)), D, "plastique"); _fil(k, T, g((d1 + .03, h(d1) - .035), (d1, h(d1) - .35), (d1, s0)), D, "plastique"); e = y2 - ro - .12
        if d2: _fil(k, T, g((d2, h(d2) - .035), (d2 - .02, h(d2) - .18), (e + .02, ro + .28), (e, ro + .02), (e - .04, s0)), D, "plastique")
        _fil(k, T, g((d0 + .05, s0), ((d0 + e) / 2, s0), ((e - .04) if d2 else d1, s0)), D, "plastique"); _fil(k, T, g((y1 + ro + .1, s0 - .034), (0, s0 - .034), (y2 - ro - .1, s0 - .034)), D, "plastique", .046, .006)
        for y in ((d1 - .17, d2 - .22) if d2 else (d1 - .17,)): k.box((x * (_itp(C, y, 1) * .965), y, h(y) - .13), (.028, .19, .026), P.get("poi", "chrome"), .010)
        _nappe(k, T, g((y1 + ro + .16, .66 + P["dz"]), (y1 + ro + .24, .66 + P["dz"])), g((y1 + ro + .15, .63 + P["dz"]), (y1 + ro + .23, .63 + P["dz"])), D, "ambref", .006, 2)
        k.box((x * (xb + .13), a0 + .20, h(a0) + .10), (.15, .02, .05), "plastique", .008); k.ball((x * (xb + .24), a0 + .18, h(a0) + .13), .1, "paint", (1.05, .75, .72), 14); k.box((x * (xb + .24), a0 + .255, h(a0) + .13), (.15, .012, .095), "optique", .02)
        # optiques
        f = P["feuav"]; F = (-x * .5, .86, 0); m = lambda L: [(x * a, b, c) for a, b, c in L]; _nappe(k, T, m(f[0]), m(f[1]), F, "plastique", .008, 14, 4); U, W = m(f[0]), m(f[1]); mix = lambda i, t: Vector(U[i]).lerp(Vector(W[i]), t)
        i0, i1 = mix(0, .16).lerp(mix(1, .16), .08), mix(0, .16).lerp(mix(1, .16), .93); j0, j1 = mix(0, .84).lerp(mix(1, .84), .08), mix(0, .84).lerp(mix(1, .84), .93); _nappe(k, T, [i0, i1], [j0, j1], F, "optique", .012, 14, 4)
        for t in (.26, .56): q = i0.lerp(i1, t).lerp(j0.lerp(j1, t), .5); _nappe(k, T, [q + Vector((-.035 * x, 0, .026)), q + Vector((.035 * x, 0, .026))], [q + Vector((-.035 * x, 0, -.026)), q + Vector((.035 * x, 0, -.026))], F, "phare", .018, 2, 2)
        r = P["feuar"]; F = (-x * .5, -.86, 0); _nappe(k, T, m(r[0]), m(r[1]), F, "feur", .012, 16, 6); U, W = m(r[0]), m(r[1]); _nappe(k, T, [mix(0, .2), mix(1, .2)], [mix(0, .45), mix(1, .45)], F, "feu", .017, 16, 3)
        _nappe(k, T, m([(.50, -3, P["pc"] + .06), (.74, -3, P["pc"] + .07)]), m([(.52, -3, P["pc"] - .05), (.76, -3, P["pc"] - .03)]), (0, 1, 0), "plastique", .005, 3, 2); k.cyl((x * .48, C[-1][0] - .16, .27 + P["dz"] * .6), (x * .48, C[-1][0] + .015, .27 + P["dz"] * .6), .036, "chrome", n=14, cap=False)
    # capot, coffre, calandre, pare-chocs
    H = (0, 0, -1); c0_, c1_ = P["capot"]; cx = .70; _fil(k, T, [(-cx, c0_, 3), (-cx - .02, (c0_ + c1_) / 2, 3), (-cx + .02, c1_, 3), (0, c1_ - .05, 3), (cx - .02, c1_, 3), (cx + .02, (c0_ + c1_) / 2, 3), (cx, c0_, 3)], H, "plastique", .012, .003, 30); [_fil(k, T, [(x * .40, c0_ + .02, 3), (x * .54, c1_ - .06, 3)], H, "paint", .03, .010, 8) for x in (-1, 1)]
    AV, AR = (0, 1, 0), (0, -1, 0); g0, g1, gx = P["cal"]; _nappe(k, T, [(-gx, -3, g1), (gx, -3, g1)], [(-gx * .86, -3, g0), (gx * .86, -3, g0)], AV, "plastique", .004, 10, 2); [_fil(k, T, [(-gx * .92, -3, g0 + (g1 - g0) * t), (gx * .92, -3, g0 + (g1 - g0) * t)], AV, "alu", .010, .012, 10) for t in (.25, .5, .75)]; _fil(k, T, [(-gx, -3, g1), (gx, -3, g1)], AV, "chrome", .018, .012, 10)
    pc = P["pc"]; _nappe(k, T, [(-.44, -3, pc + .045), (.44, -3, pc + .045)], [(-.40, -3, pc - .06), (.40, -3, pc - .06)], AV, "plastique", .004, 10, 2); yv = C[0][0]; ya = C[-1][0]; k.box((0, yv - .012, g0 - .045), (.46, .018, .10), "blanc", .004); k.box((0, ya + .012, P["pl"]), (.46, .018, .10), "blanc", .004); k.ball((0, yv - .02, g1 + .035), .035, "chrome", (1, .4, 1), 12); k.ball((0, ya + .01, P["pl"] + .13), .03, "chrome", (1, .4, 1), 12)
    q = P["hay"]; _fil(k, T, [(-.60, 3, q[1]), (-.60, 3, q[0]), (.60, 3, q[0]), (.60, 3, q[1])], AR, "plastique", .012, .003, 24); _nappe(k, T, [(-.62, 3, P["jup"] + .06), (.62, 3, P["jup"] + .06)], [(-.58, 3, P["jup"] - .07), (.58, 3, P["jup"] - .07)], AR, "plastique", .005, 10, 2)
    for x in (-.42, .16): k.beam((x, a0 - .02, h(a0) + .022), (x + .50, a0 + .16, h(a0) + .115), .014, "plastique")
    k.box((0, c1 - .12, hv(c1 - .12) + .055), (.035, .16, .055), "paint", .012, taper=(.4, .4, .03))
    if P.get("spoiler"): k.box((0, c1 + .07, hv(c1) - .008), (1.02, .17, .026), "paint", .012, (-.10, 0, 0))
    if P.get("rails"): [(k.cyl((x * xh * .96, a1 + .15, hv(0) + .06), (x * xh * .96, c1 - .1, hv(0) + .05), .018, "alu", n=8), [k.cyl((x * xh * .96, y, hv(0) - .02), (x * xh * .96, y, hv(0) + .06), .016, "alu", n=6) for y in (a1 + .2, (a1 + c1) / 2, c1 - .15)]) for x in (-1, 1)]
def _loin(k, P):
    """La même voiture vue de loin : silhouette, vitrages, feux et roues, sans le détail."""
    C, G = P["caisse"], P["serre"]; ro, (y1, y2), lx = P["roue"], P["ess"], P["lx"]; ca = k.loft(C, "paint", n=20, e=4.6); se = k.loft(G, "glass", n=16); T, V = _arbre(ca), _arbre(se); h = lambda y: _itp(C, y, 3); hv = lambda y: _itp(G, y, 3); a0, a1, b0, b1, c1, c0 = P["mont"]; xh, xb = P["xh"], P["xb"]; zc = h(0) + .12
    _nappe(k, V, [(-xh - .03, a1 - .03, 2), (xh + .03, a1 - .03, 2)], [(-xh - .03, c1 + .04, 2), (xh + .03, c1 + .04, 2)], (0, 0, -1), "paint", .022, 4, 4)
    for x in (-1, 1):
        m = lambda L: [(x * a, b, c) for a, b, c in L]; [_fil(k, V, [p, q], zc, "paint", w, .02, 3) for p, q, w in (((x * xb, a0, h(a0) + .01), (x * xh, a1, hv(a1) - .02), .08), ((x * xb, c0, h(c0) + .01), (x * xh, c1, hv(c1) - .03), P.get("cu", .17)))]
        for y in (y1, y2): k.cyl((x * (lx - .30), y, ro), (x * (lx + .008), y, ro), ro + .05, "plastique", n=14); k.cyl((x * (lx - .2), y, ro), (x * (lx + .014), y, ro), ro * .62, "acier", n=10)
        _nappe(k, T, m(P["feuav"][0]), m(P["feuav"][1]), (-x * .5, .86, 0), "optique", .035, 6); _nappe(k, T, m(P["feuar"][0]), m(P["feuar"][1]), (-x * .5, -.86, 0), "feur", .035, 6); k.box((x * (xb + .24), a0 + .18, h(a0) + .13), (.18, .13, .13), "paint", 0)
    g0, g1, gx = P["cal"]; _nappe(k, T, [(-gx, -3, g1), (gx, -3, g1)], [(-gx * .86, -3, g0), (gx * .86, -3, g0)], (0, 1, 0), "plastique", .008, 3)
def voiture(k, f=_auto): # berline
    f(k, {"caisse": [(-2.24, .58, .38, .58, 3.4), (-2.20, .74, .27, .66, 3.8), (-2.06, .86, .20, .725), (-1.80, .905, .18, .785), (-1.38, .925, .18, .855, 4.6, .97), (-1.0, .92, .18, .905, 4.6, .96), (-.5, .915, .18, .93, 4.6, .95), (.2, .915, .18, .945, 4.6, .95), (.9, .925, .18, .965, 4.6, .95), (1.38, .93, .19, .975, 4.6, .95), (1.80, .905, .21, .965, 4.4, .95), (2.06, .85, .26, .945, 4.2, .95), (2.17, .78, .34, .90, 3.8), (2.21, .62, .44, .80, 3.4)],
     "serre": [(-1.16, .74, .84, .92, 3, .9), (-.85, .76, .84, 1.12, 3.4, .84), (-.42, .77, .84, 1.36, 3.8, .79), (0, .775, .84, 1.435, 4, .77), (.55, .775, .84, 1.44, 4, .77), (.98, .77, .84, 1.36, 3.8, .79), (1.40, .75, .86, 1.15, 3.4, .84), (1.76, .71, .88, .98, 3, .9)],
     "roue": .325, "ess": (-1.38, 1.38), "lx": .92, "mont": (-1.02, -.40, .22, .26, .98, 1.55), "xh": .60, "xb": .77, "bas": .255, "portes": (-.86, .22, 1.16), "dz": 0, "feuav": ([(.40, -2.24, .605), (.88, -1.84, .705)], [(.44, -2.25, .525), (.88, -1.86, .60)]), "feuar": ([(.40, 2.2, .885), (.90, 1.84, .90)], [(.46, 2.2, .765), (.90, 1.88, .775)]), "capot": (-2.06, -1.04), "cal": (.44, .585, .36), "pc": .315, "pl": .66, "hay": (.62, .93), "jup": .34})
def voiture_b(k, f=_auto): # citadine
    f(k, {"caisse": [(-1.98, .56, .38, .62, 3.4), (-1.94, .72, .27, .71, 3.8), (-1.80, .84, .20, .785), (-1.55, .875, .18, .85), (-1.24, .89, .18, .915, 4.6, .97), (-.9, .885, .18, .955, 4.6, .96), (-.3, .88, .18, .975, 4.6, .95), (.4, .885, .18, .995, 4.6, .95), (1.0, .895, .18, 1.02, 4.6, .95), (1.28, .90, .19, 1.03, 4.6, .95), (1.62, .875, .21, 1.03, 4.4, .95), (1.84, .82, .27, 1.02, 4.2, .95), (1.92, .74, .36, .96, 3.8), (1.95, .58, .46, .84, 3.4)],
     "serre": [(-1.18, .70, .86, .96, 3, .9), (-.85, .725, .86, 1.20, 3.4, .84), (-.45, .735, .86, 1.42, 3.8, .79), (0, .74, .86, 1.505, 4, .77), (.7, .74, .86, 1.505, 4, .77), (1.25, .735, .88, 1.45, 3.9, .78), (1.52, .73, .90, 1.30, 3.6, .82), (1.76, .70, .94, 1.06, 3, .9)],
     "roue": .305, "ess": (-1.24, 1.26), "lx": .885, "mont": (-1.04, -.44, .34, .38, 1.24, 1.60), "xh": .57, "xb": .735, "bas": .255, "portes": (-.72, .36, 0), "dz": .03, "feuav": ([(.42, -1.98, .66), (.84, -1.52, .80)], [(.45, -1.98, .555), (.85, -1.58, .665)]), "feuar": ([(.62, 1.9, 1.00), (.87, 1.62, 1.02)], [(.62, 1.9, .74), (.88, 1.68, .76)]), "capot": (-1.80, -1.06), "cal": (.47, .575, .30), "pc": .33, "pl": .60, "hay": (.52, .99), "jup": .35, "cu": .26, "spoiler": 1, "jonc": "plastique", "poi": "paint", "br": 6, "larg": .19})
def voiture_c(k, f=_auto): # tout-terrain urbain
    f(k, {"caisse": [(-2.18, .64, .50, .78, 3.8), (-2.14, .80, .38, .87, 4.2), (-2.00, .90, .32, .935), (-1.72, .935, .30, .985), (-1.34, .945, .30, 1.03, 5, .97), (-1.0, .94, .29, 1.06, 5, .96), (-.4, .935, .29, 1.075, 5, .96), (.4, .94, .29, 1.09, 5, .96), (1.0, .945, .29, 1.105, 5, .96), (1.36, .95, .30, 1.11, 5, .96), (1.78, .93, .32, 1.11, 4.8, .96), (2.02, .88, .38, 1.10, 4.6, .96), (2.12, .80, .46, 1.05, 4.2), (2.15, .66, .56, .94, 3.8)],
     "serre": [(-1.14, .77, .98, 1.08, 3, .92), (-.85, .79, .98, 1.32, 3.6, .87), (-.50, .80, .98, 1.57, 4, .83), (-.1, .805, .98, 1.665, 4.4, .82), (.8, .805, .98, 1.67, 4.4, .82), (1.55, .80, 1.0, 1.62, 4.2, .83), (1.82, .79, 1.02, 1.44, 3.8, .87), (2.00, .75, 1.04, 1.16, 3, .92)],
     "roue": .375, "ess": (-1.34, 1.36), "lx": .94, "mont": (-1.02, -.50, .22, .25, 1.50, 1.84), "xh": .65, "xb": .80, "bas": .385, "portes": (-.80, .20, 1.10), "dz": .17, "feuav": ([(.44, -2.18, .815), (.92, -1.76, .90)], [(.46, -2.18, .72), (.92, -1.78, .79)]), "feuar": ([(.66, 2.1, 1.06), (.92, 1.80, 1.07)], [(.66, 2.1, .80), (.93, 1.84, .81)]), "capot": (-2.00, -1.04), "cal": (.60, .79, .38), "pc": .47, "pl": .74, "hay": (.62, 1.06), "jup": .47, "cu": .15, "dd": 1.12, "rails": 1, "aile": "plastique", "larg": .24, "br": 5, "spoiler": 1})
def voiture_l(k): voiture(k, _loin)
def voiture_b_l(k): voiture_b(k, _loin)
def voiture_c_l(k): voiture_c(k, _loin)
def camion(k):
    ca = k.loft([(-3.7, .95, .55, 1.5, 6), (-3.62, 1.12, .5, 1.9, 6), (-3.3, 1.18, .5, 2.55, 6, .94), (-2.9, 1.18, .5, 2.72, 7, .94), (-2.1, 1.18, .5, 2.72, 7, .94), (-2.0, 1.1, .6, 2.6, 6)], "paint"); k.box((0, -3.56, 1.98), (1.86, .2, .72), "glass", .06, (-.28, 0, 0)); [k.box((x * 1.15, -2.72, 2.0), (.06, .66, .6), "glass", .03) for x in (-1, 1)]
    k.box((0, .9, 2.0), (2.36, 5.5, 2.3), "kaki", .16, seg=3); [k.box((0, -1.7 + i * .87, 2.02), (2.42, .06, 2.32), "kakif", .02) for i in range(7)]; k.box((0, .3, .72), (1.0, 7., .24), "acierf"); k.box((0, -3.76, .72), (2.2, .16, .3), "acierf", .05)
    for x in (-1, 1): [_roue(k, x * .98, y, .5, .34, 6) for y in (-2.75, 1.6, 2.75)]; tr = _arbre(ca); _fil(k, tr, [(x * 2, -3.25, 1.02), (x * 2, -3.25, 2.45), (x * 2, -2.25, 2.45), (x * 2, -2.25, .8), (x * 2, -2.45, .62)], (-x, 0, 0), "plastique", .016); k.box((x * 1.17, -2.36, 1.55), (.03, .20, .035), "chrome", .01); k.box((x * 1.34, -3.42, 2.05), (.10, .16, .46), "plastique", .03); k.beam((x * 1.1, -3.38, 2.2), (x * 1.34, -3.42, 2.2), .03, "plastique"); k.box((x * .82, -3.74, 1.05), (.3, .08, .2), "phare", .04); k.box((x * .95, 3.66, .95), (.26, .05, .14), "feu", .02); k.cyl((x * .98, -1.85, 1.0), (x * .98, -1.85, 3.0), .07, "chrome")
    k.box((0, 3.66, 2.1), (.8, .03, .8), "croix", .01); _nappe(k, tr, [(-.8, -5, 1.45), (.8, -5, 1.45)], [(-.75, -5, .95), (.75, -5, .95)], (0, 1, 0), "plastique", .006, 8, 2); [_fil(k, tr, [(-.78, -5, .95 + t), (.78, -5, .95 + t)], (0, 1, 0), "alu", .02, .015, 8) for t in (.12, .25, .38)]
def bus(k):
    ca = k.loft([(-5.6, 1.0, .5, 2.6, 7), (-5.5, 1.2, .4, 2.95, 8, .96), (-5.0, 1.26, .38, 3.1, 9, .97), (5.0, 1.26, .38, 3.1, 9, .97), (5.5, 1.2, .42, 3.0, 8, .96), (5.6, 1.0, .6, 2.7, 7)], "paint"); k.box((0, -5.56, 2.0), (2.1, .16, 1.3), "glass", .08)
    for x in (-1, 1): [k.box((x * 1.245, -4.2 + i * 1.42, 2.1), (.05, 1.28, .95), "glass", .06) for i in range(7)]; [_roue(k, x * 1.10, y, .5, .3, 8) for y in (-3.7, 3.3)]; tr = _arbre(ca); [_fil(k, tr, [(x * 2, -4.91 + i * 1.42, .48), (x * 2, -4.91 + i * 1.42, 1.58), (x * 2, -4.91 + i * 1.42, 2.75)], (-x, 0, 0), "plastique", .014) for i in range(8)]; _fil(k, tr, [(x * 2, -5.0, .78), (x * 2, 5.0, .78)], (-x, 0, 0), "plastique", .014); _fil(k, tr, [(x * 2, -5.0, 2.72), (x * 2, 5.0, 2.72)], (-x, 0, 0), "chrome", .02); [k.box((x * 1.255, y, .60), (.02, .7, .20), "plastique", .01) for y in (-1.9, .2, 4.4)]; k.box((x * 1.40, -5.45, 2.3), (.10, .16, .5), "plastique", .03); k.beam((x * 1.15, -5.4, 2.6), (x * 1.40, -5.45, 2.5), .035, "plastique"); k.box((x * .85, -5.62, .9), (.34, .08, .18), "phare", .04); k.box((x * .9, 5.62, 1.1), (.24, .06, .3), "feu", .03); k.box((x * 1.265, 0, 1.2), (.02, 9.6, .10), "noir", .005)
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
ALL = [n for n, f in list(globals().items()) if callable(f) and getattr(f, "__code__", None) and f.__code__.co_varnames[:1] == ("k",) and (f.__code__.co_argcount == 1 or n.startswith("voiture"))]
# --- Campagne, places et rivages
def _revol(k, prof, mat, n=32):
    """Révolution autour de z, prof = (rayon, hauteur) de bas en haut côté visible ; arêtes vives gardées."""
    bm = bmesh.new(); A = np.arange(n) * 2 * math.pi / n; ri = lambda q: [bm.verts.new((q[0] * math.cos(a), q[0] * math.sin(a), q[1])) for a in A]; av = None; bas = None
    for p, q in zip(prof, prof[1:]):
        an = math.atan2(q[1] - p[1], q[0] - p[0]); b = bas if av is not None and abs((an - av + math.pi) % (2 * math.pi) - math.pi) < .7 else ri(p); h = ri(q); [bm.faces.new((b[i], b[(i + 1) % n], h[(i + 1) % n], h[i])) for i in range(n)]; av, bas = an, h
    return k.obj(bm, mat)
def _pan(k, P, ep, mat):
    """Plaque épaisse : quadrilatère P (4 points) décalé de ep vers le bas."""
    bm = bmesh.new(); P = [Vector(p) for p in P]; n = (P[1] - P[0]).cross(P[2] - P[0]).normalized() * ep; a = [bm.verts.new(p) for p in P]; b = [bm.verts.new(p - n) for p in P]; bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[i], b[i], b[(i + 1) % 4], a[(i + 1) % 4])) for i in range(4)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return k.obj(bm, mat, smooth=False)
def _toit(k, L, W, z, h, mat, deb=.45, ep=.14, c=(0, 0)):
    """Toit à deux pentes, faîtage selon y."""
    x, y = c; q = deb * h / (W / 2)
    for s in (-1, 1): P = [(x, y - L / 2 - deb, z + h), (x, y + L / 2 + deb, z + h), (x + s * (W / 2 + deb), y + L / 2 + deb, z - q), (x + s * (W / 2 + deb), y - L / 2 - deb, z - q)]; _pan(k, P if s < 0 else P[::-1], -ep if s < 0 else -ep, mat)
    k.cyl((x, y - L / 2 - deb, z + h + .08), (x, y + L / 2 + deb, z + h + .08), .13, mat, n=8)
def _pignon(k, W, z, h, y, mat, x=0):
    bm = bmesh.new(); bm.faces.new([bm.verts.new((x + a, y, b)) for a, b in ((-W / 2, z), (W / 2, z), (0, z + h))]); k.obj(bm, mat, smooth=False); bm = bmesh.new(); bm.faces.new([bm.verts.new((x + a, y, b)) for a, b in ((0, z + h), (W / 2, z), (-W / 2, z))]); k.obj(bm, mat, smooth=False)
def _baie(k, c, w, h, ax, sg, volets=True):
    """Fenêtre : encadrement, vitrage en retrait, croisillon, volets, appui. ax 0 : mur face à x, 1 : face à y."""
    x, y, z = c; P = lambda u, d, v: (x + sg * d, y + u, z + v) if ax == 0 else (x + u, y + sg * d, z + v); D = lambda u, d, v: (d, u, v) if ax == 0 else (u, d, v)
    k.box(P(0, .02, 0), D(w, .05, h), "fenetre", .005); [k.box(P(s * w / 2, .05, 0), D(.10, .14, h + .2), "pierre", .01) for s in (-1, 1)]; k.box(P(0, .06, h / 2 + .06), D(w + .3, .16, .16), "pierre", .01); k.box(P(0, .10, -h / 2 - .06), D(w + .34, .26, .09), "pierre", .01); k.box(P(0, .06, 0), D(.05, .05, h), "blanc", .004); k.box(P(0, .06, h * .12), D(w, .05, .045), "blanc", .004)
    if volets: [k.box(P(s * (w / 2 + .10 + w * .27), .06, 0), D(w * .5, .05, h + .06), "volet", .01) for s in (-1, 1)]
def _logis(k, L, W, H, h, c=(0, 0), porte=1):
    x, y = c; k.box((x, y, H / 2 - .3), (W, L, H + .6), "platre", .03); k.box((x, y, .1), (W + .14, L + .14, .9), "pierre", .04); [_pignon(k, W, H, h, y + s * L / 2, "platre", x) for s in (-1, 1)]; _toit(k, L, W, H, h, "tuile", .5, .16, c); [k.box((x + a * W / 2, y + b * L / 2, H / 2), (.34, .34, H), "pierre", .03) for a in (-1, 1) for b in (-1, 1)]
    k.box((x + W * .18, y + L * .28, H + h * .78), (.75, .75, 1.9), "pierre", .04); k.box((x + W * .18, y + L * .28, H + h * .78 + .98), (.92, .92, .12), "tuile", .02); [k.cyl((x + W * .18, y + L * .28 + d, H + h * .78 + 1), (x + W * .18, y + L * .28 + d, H + h * .78 + 1.35), .12, "tuile", .10, 10) for d in (-.18, .18)]
def ferme(k):
    _logis(k, 11., 7.2, 5.4, 3.0)
    for y in (-3.7, 0, 3.7):
        _baie(k, (3.6, y, 4.15), .95, 1.2, 0, 1); _baie(k, (-3.6, y, 4.15), .95, 1.2, 0, -1)
        if y: _baie(k, (3.6, y, 1.55), 1., 1.4, 0, 1)
        _baie(k, (-3.6, y, 1.55), 1., 1.4, 0, -1)
    k.box((3.63, 0, 1.15), (.08, 1.1, 2.2), "volet", .02); k.box((3.68, 0, 2.36), (.16, 1.5, .22), "pierre", .02); [k.box((3.7, s * .65, 1.1), (.2, .2, 2.3), "pierre", .02) for s in (-1, 1)]; k.box((4.05, 0, .1), (.9, 1.9, .3), "pierre", .04); _pan(k, [(3.6, -1.2, 2.95), (3.6, 1.2, 2.95), (4.7, 1.2, 2.6), (4.7, -1.2, 2.6)], .1, "tuile"); [k.beam((3.65, s * 1.05, 2.1), (4.5, s * 1.05, 2.6), .08, "bois") for s in (-1, 1)]
    _baie(k, (0, -5.5, 4.2), .9, 1.1, 1, -1); _baie(k, (0, -5.5, 6.6), .6, .7, 1, -1, False); _baie(k, (0, 5.5, 4.2), .9, 1.1, 1, 1)
    # appentis
    k.box((-.6, 7.4, 1.25), (5.2, 3.8, 2.7), "pierre", .04); _pan(k, [(-3.5, 5.5, 3.9), (2.3, 5.5, 3.9), (2.3, 9.7, 2.6), (-3.5, 9.7, 2.6)], .14, "tuile"); k.box((2.02, 7.4, 1.05), (.08, 1.9, 2.1), "bois", .02)
    [k.cyl((3.72, s * 5.35, .2), (3.72, s * 5.35, 5.3), .05, "acierf", n=8) for s in (-1, 1)]; [k.cyl((s * 4.08, -6, 5.02), (s * 4.08, 6, 5.02), .08, "acierf", n=8) for s in (-1, 1)]
def logis(k):
    _logis(k, 8.4, 6.6, 3.1, 2.9)
    for y in (-2.6, 2.6): _baie(k, (3.3, y, 1.65), 1., 1.25, 0, 1); _baie(k, (-3.3, y, 1.65), 1., 1.25, 0, -1)
    k.box((3.33, .1, 1.1), (.08, 1., 2.1), "bois", .02); k.box((3.38, .1, 2.28), (.16, 1.4, .2), "pierre", .02); k.box((3.7, .1, .08), (.8, 1.6, .24), "pierre", .03); _baie(k, (0, -4.2, 3.7), .85, 1., 1, -1); _baie(k, (0, 4.2, 3.7), .85, 1., 1, 1)
    for y in (-1.8, 1.8): # lucarnes
        k.box((2.2, y, 4.35), (1.5, 1.2, 1.3), "platre", .02); k.box((2.97, y, 4.4), (.05, .75, .85), "fenetre", .005); _pan(k, [(1.0, y, 5.55), (3.2, y, 5.55), (3.2, y - .85, 4.95), (1.0, y - .85, 4.95)][::-1], .08, "tuile"); _pan(k, [(1.0, y, 5.55), (3.2, y, 5.55), (3.2, y + .85, 4.95), (1.0, y + .85, 4.95)], .08, "tuile")
    k.cyl((3.35, -4.05, .2), (3.35, -4.05, 3.), .045, "acierf", n=8)
def grange(k):
    W, L = 11., 18.; k.box((0, 0, .3), (W + .2, L + .2, .9), "pierre", .05); k.box((0, 0, 2.7), (W, L, 4.6), "bois", .03)
    for s in (-1, 1):
        y = s * L / 2; bm = bmesh.new(); P = [(-5.5, 5.), (5.5, 5.), (3.9, 7.7), (0, 9.4), (-3.9, 7.7)]; bm.faces.new([bm.verts.new((a, y, b)) for a, b in (P if s < 0 else P[::-1])]); k.obj(bm, "bois", smooth=False)
        k.box((0, y + s * .06, 2.4), (4.6, .1, 4.2), "bois", .02); [k.box((a, y + s * .13, 2.4), (.18, .08, 4.3), "blanc", .01) for a in (-2.3, 0, 2.3)]; [k.box((0, y + s * .13, z), (4.7, .08, .18), "blanc", .01) for z in (.35, 2.4, 4.5)]; [k.beam((a, y + s * .13, .4), (a + 2.2, y + s * .13, 2.35), .13, "blanc") for a in (-2.2, 0)]; [k.beam((a + 2.2, y + s * .13, 2.45), (a, y + s * .13, 4.45), .13, "blanc") for a in (-2.2, 0)]; k.box((0, y + s * .06, 6.9), (1.5, .1, 1.5), "noir", .02); [k.beam((a, y + s * .1, 6.1), (a, y + s * .1, 7.7), .14, "blanc") for a in (-.8, .8)]
        x = s * 5.5; T = [(x + s * .5, 4.75), (s * 3.95, 7.8), (0, 9.55)]
        for (a, b), (c, d) in zip(T, T[1:]): P = [(a, -L / 2 - .6, b), (a, L / 2 + .6, b), (c, L / 2 + .6, d), (c, -L / 2 - .6, d)]; _pan(k, P if s > 0 else P[::-1], .12, "ardoise")
        for i in range(5): k.box((s * 5.53, -7 + i * 3.5, 3.4), (.06, .9, .8), "noir", .01)
def silo(k):
    P = [(2.55, .5)]
    for i in range(26): z = .6 + i * .39; P += [(2.6, z), (2.66, z + .10), (2.66, z + .2), (2.6, z + .3)]
    k.cyl((0, 0, 0), (0, 0, .5), 2.9, "beton", n=32, bevel=.05); _revol(k, P + [(2.78, 10.62), (2.74, 10.74), (.5, 12.3), (.5, 12.75), (.42, 12.85), (.01, 12.9)], "alu", 36)
    [k.beam((2.8, s * .25, .4), (2.8, s * .25, 11.), .05, "acierf") for s in (-1, 1)]; [k.beam((2.8, -.25, .8 + i * .5), (2.8, .25, .8 + i * .5), .035, "acierf") for i in range(20)]; [k.beam((0, s * 2.72, .5), (0, s * 2.72, 10.6), .12, "acierf") for s in (-1, 1)]; k.cyl((-2.5, 0, 11.), (-4.6, 0, .6), .14, "acierf", n=10)
def tracteur(k):
    k.loft([(-2.05, .30, .80, 1.45, 5), (-1.95, .36, .74, 1.55, 5), (-.2, .40, .74, 1.68, 5), (.0, .40, .74, 1.68, 5)], "vertt", n=24); k.box((0, -2.07, 1.12), (.5, .06, .55), "noir", .02); [k.ball((s * .2, -2.08, 1.36), .07, "phare", n=10) for s in (-1, 1)]; k.box((0, .75, .85), (.7, 1.6, .5), "acierf", .04)
    k.box((0, .65, 1.35), (1.2, 1.4, .5), "vertt", .06); k.loft([(-.02, .55, 1.55, 2.62, 6, .9), (1.32, .58, 1.55, 2.62, 6, .9)], "glass", n=20); k.box((0, .65, 2.68), (1.35, 1.6, .12), "vertt", .05); [k.beam((sx * .56, sy, 1.5), (sx * .52, sy, 2.65), .07, "noir") for sx in (-1, 1) for sy in (0., 1.32)]
    for s in (-1, 1):
        k.wheel(s * .92, .95, .86, .46, "jaune"); k.wheel(s * .72, -1.45, .50, .30, "jaune"); k.box((s * .92, .95, 1.80), (.52, 1.25, .07), "vertt", .03); k.box((s * .92, .34, 1.62), (.52, .07, .42), "vertt", .02, (.6, 0, 0))
    k.cyl((.28, -.9, 1.6), (.28, -.9, 2.55), .045, "acierf", n=10); k.beam((0, 1.4, .6), (0, 2.1, .5), .1, "acierf")
def botte(k): k.cyl((-.62, 0, .72), (.62, 0, .72), .74, "paille", n=22, bevel=.08); [k.torus((x, 0, .72), .745, .018, "toile", (1, 0, 0), 22, 5) for x in (-.4, -.13, .13, .4)]; [k.torus((s * .63, 0, .72), r, .03, "paille", (1, 0, 0), 18, 5) for s in (-1, 1) for r in (.18, .36, .54)]
def barriere(k): [k.beam((x, 0, -.4), (x, 0, 1.25), .13, "planche") for x in (-1.5,)]; [k.box((0, .07, z), (3.06, .05, .13), "planche", .01, (0, r, 0)) for z, r in ((.45, .008), (.80, -.012), (1.12, .01))]
def muret(k):
    r = np.random.default_rng(4)
    for j in range(4):
        x = -1.55 + (j % 2) * .16
        while x < 1.5: w = r.uniform(.28, .55); k.box((x + w / 2, r.uniform(-.03, .03), .12 + j * .235), (w * .96, .44 - j * .03 + r.uniform(-.03, .04), .235), "pierre", .05, (r.uniform(-.05, .05), r.uniform(-.04, .04), r.uniform(-.05, .05)), seg=1); x += w
def pylone(k):
    k.lattice((0, 0, 0), (0, 0, 15), 2.3, .85, 6, .13, "acier"); k.lattice((0, 0, 15), (0, 0, 27), .85, .42, 8, .10, "acier"); k.lattice((0, 0, 27), (0, 0, 29.5), .42, .04, 2, .08, "acier")
    for z, w in ((17.5, 4.2), (21.5, 5.4), (25.5, 3.8)):
        for s in (-1, 1):
            for y in (-.5, .5): k.beam((s * .6, y, z), (s * w, 0, z + .35), .09, "acier"); k.beam((s * .55, y, z + 1.2), (s * w, 0, z + .40), .07, "acier"); [k.beam((s * (.6 + (w - .6) * i / 4), y * (1 - i / 4), z + .35 * i / 4), (s * (.6 + (w - .6) * (i + .5) / 4), y * (1 - (i + .5) / 4), z + 1.2 - .8 * (i + .5) / 4), .045, "acier") for i in range(4)]
            [k.cyl((s * w, 0, z + .3 - i * .2), (s * w, 0, z + .22 - i * .2), .15, "volet", .10, 8) for i in range(6)]; k.cyl((s * w, 0, z + .4), (s * w, 0, z - .95), .025, "acierf", n=6)
    [k.box((a * 2.3, b * 2.3, .1), (.8, .8, .5), "beton", .04) for a in (-1, 1) for b in (-1, 1)]
def pylone_l(k):
    k.lattice((0, 0, 0), (0, 0, 15), 2.3, .85, 3, .14, "acier"); k.lattice((0, 0, 15), (0, 0, 28.6), .85, .2, 3, .11, "acier")
    for z, w in ((17.5, 4.2), (21.5, 5.4), (25.5, 3.8)): [k.beam((s * .6, 0, z), (s * w, 0, z + .35), .11, "acier") for s in (-1, 1)]; [k.beam((s * .55, 0, z + 1.2), (s * w, 0, z + .40), .09, "acier") for s in (-1, 1)]; [k.beam((s * w, 0, z + .3), (s * w, 0, z - .95), .10, "volet") for s in (-1, 1)]
def poteau(k): k.cyl((0, 0, -.6), (0, 0, 8.2), .15, "bois", .10, 10); k.box((0, .1, 7.6), (1.9, .10, .12), "bois", .01); [k.cyl((x, .1, 7.66), (x, .1, 7.86), .045, "volet", .03, 8) for x in (-.8, -.3, .3, .8)]; k.beam((-.5, .1, 7.55), (0, .05, 7.0), .05, "acierf"); k.beam((.5, .1, 7.55), (0, .05, 7.0), .05, "acierf")
def eolienne(k):
    k.cyl((0, 0, -.5), (0, 0, .5), 3.4, "beton", n=32, bevel=.1); k.cyl((0, 0, .4), (0, 0, 24), 1.75, "coque", 1.35, 32); k.cyl((0, 0, 24), (0, 0, 48), 1.35, "coque", .95, 32); [k.torus((0, 0, z), r, .05, "acier", n=32, k=6) for z, r in ((.6, 1.78), (24, 1.38))]; k.box((0, -1.74, 1.7), (.9, .1, 2.1), "acierf", .03)
    k.loft([(-2.3, .95, 48.2, 50.5, 4), (-1.9, 1.15, 48.0, 50.8, 4), (3.6, 1.05, 48.1, 50.8, 5), (4.4, .8, 48.5, 50.6, 5)], "coque", n=28); k.box((0, 3.2, 51.1), (.1, .1, .8), "acierf"); k.ball((0, 3.2, 51.55), .13, "feu", n=10); k.box((0, 1.4, 50.9), (1.2, 1.5, .3), "acier", .05)
def pales(k):
    k.loft([(-1.7, .06, -.06, .06, 2), (-1.45, .5, -.5, .5, 2), (-.8, .95, -.95, .95, 2), (.5, 1.05, -1.05, 1.05, 2)], "coque", n=24)
    for i in range(3):
        a = i * 2 * math.pi / 3; ux, uz = math.sin(a), math.cos(a); bm = bmesh.new(); R = []; st = [(.6, .42, .42, 0, .3), (2.2, .48, .40, 0, .28), (4.5, 1.15, .24, .35, .20), (9, .95, .17, .25, .12), (16, .62, .10, .12, .05), (21.5, .34, .06, .05, .02), (22.6, .06, .03, .02, 0)]
        for l, c, e, d, tw in st:
            r = []
            for j in range(10): t = j * 2 * math.pi / 10; u = math.cos(t) * c + d; v = math.sin(t) * e * (1 - .35 * math.cos(t)); u, v = u * math.cos(tw * 2) - v * math.sin(tw * 2), u * math.sin(tw * 2) + v * math.cos(tw * 2); r.append(bm.verts.new((ux * l + uz * u, v - .5 - l * l * .0022, uz * l - ux * u)))
            R.append(r)
        for p, q in zip(R, R[1:]): [bm.faces.new((p[j], q[j], q[(j + 1) % 10], p[(j + 1) % 10])) for j in range(10)]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); k.obj(bm, "coque")
def chateau_eau(k):
    [k.cyl((math.cos(a) * 3.1, math.sin(a) * 3.1, 0), (math.cos(a) * 2.7, math.sin(a) * 2.7, 15), .2, "acier", n=10) for a in np.arange(6) * math.pi / 3]; [k.torus((0, 0, z), 3.1 - z * .027, .09, "acier", n=24, k=6) for z in (5, 10)]
    for i in range(6):
        a, b = i * math.pi / 3, (i + 1) * math.pi / 3
        for z in (0, 5, 10): p = lambda t, q: (math.cos(t) * (3.1 - q * .027), math.sin(t) * (3.1 - q * .027), q); k.beam(p(a, z + .2), p(b, z + 4.8), .05, "acierf"); k.beam(p(b, z + .2), p(a, z + 4.8), .05, "acierf")
    k.cyl((0, 0, 0), (0, 0, 15), .35, "acierf", n=12); k.cyl((0, 0, 14.8), (0, 0, 15.1), 4.6, "acierf", n=32); k.torus((0, 0, 16.1), 4.5, .035, "acierf", n=32, k=5); [k.beam((math.cos(a) * 4.5, math.sin(a) * 4.5, 15), (math.cos(a) * 4.5, math.sin(a) * 4.5, 16.1), .04, "acierf") for a in np.arange(16) * math.pi / 8]
    k.cyl((0, 0, 15.1), (0, 0, 21), 3.8, "blanc", n=36, bevel=.02); k.ball((0, 0, 15.2), 3.8, "blanc", (1, 1, .35), 32); [k.torus((0, 0, z), 3.82, .06, "acier", n=36, k=6) for z in (17, 19, 21)]; k.cyl((0, 0, 21), (0, 0, 23), 4.05, "rouge", .2, 36, .02)
def pompe(k):
    """Chevalet de pompage : socle, tour en A, contrepoids, moteur (le balancier est à part)."""
    k.box((0, .6, .15), (2., 8.6, .5), "beton", .05); [k.beam((s * .75, -.9 + d, .4), (s * .25, 0, 4.6), .20, "acierf") for s in (-1, 1) for d in (-.6, 2.0)]; [k.beam((-.6, -1.2 + d, 1.8), (.6, -1.2 + d, 1.8), .1, "acierf") for d in (0, 2.1)]; k.box((0, 0, 4.65), (.8, .5, .25), "acierf", .03)
    k.box((0, 3.6, .9), (1., 1.3, 1.1), "jaune", .06); [k.box((s * .75, 3.4, 1.35), (.16, 2.6, .6), "acierf", .06, (-.5, 0, 0)) for s in (-1, 1)]; [k.cyl((s * .7, 2.5, 1.9), (s * .84, 2.5, 1.9), .62, "jaune", n=20, bevel=.03) for s in (-1, 1)]; k.box((0, 4.6, .8), (.9, .9, .8), "vertt", .06); k.cyl((0, -3.5, 0), (0, -3.5, 1.5), .16, "acier", n=12); k.torus((0, -3.5, 1.1), .28, .05, "rouge", n=16, k=6); k.cyl((0, -3.5, .7), (1.8, -3.5, .7), .09, "acier", n=10); k.cyl((0, -3.5, 1.5), (0, -3.5, 5.), .035, "acier", n=8)
def balancier(k):
    k.box((0, -.2, 0), (.34, 6.6, .5), "jaune", .04); bm = bmesh.new(); A = [(-3.45 - .95 * math.cos(t) + .75, 1.35 * math.sin(t) * 1.15) for t in np.linspace(-.95, .95, 9)] + [(-2.9, 1.)] + [(-2.9, -1.)]; a = [bm.verts.new((-.2, y, z)) for y, z in A]; b = [bm.verts.new((.2, y, z)) for y, z in A]; bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[i], b[i], b[(i + 1) % 11], a[(i + 1) % 11])) for i in range(11)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); k.obj(bm, "rouge", smooth=False); k.cyl((-.5, 0, -.15), (.5, 0, -.15), .14, "acierf", n=12); [k.beam((s * .45, 2.9, 0), (s * .68, 2.6, -2.8), .09, "acierf") for s in (-1, 1)]; k.beam((-.5, 2.9, 0), (.5, 2.9, 0), .14, "acierf")
def phare_mer(k):
    _revol(k, [(6.2, 0), (6.2, .8), (4.4, 1.1), (4.3, 2.0), (3.0, 24.), (3.0, 24.4)], "coque", 40); [k.cyl((0, 0, z), (0, 0, z + 4.2), 4.34 - (z - 2) * .0592, "rouge", 4.34 - (z + 2.2) * .0592, 40) for z in (5.5, 14.)]
    k.cyl((0, 0, 24.3), (0, 0, 24.7), 4.1, "pierre", n=36); k.torus((0, 0, 25.8), 3.95, .045, "acierf", n=36, k=6); k.torus((0, 0, 25.2), 3.95, .03, "acierf", n=36, k=5); [k.beam((math.cos(a) * 3.95, math.sin(a) * 3.95, 24.6), (math.cos(a) * 3.95, math.sin(a) * 3.95, 25.8), .05, "acierf") for a in np.arange(20) * math.pi / 10]
    k.cyl((0, 0, 24.6), (0, 0, 25.5), 2.2, "coque", n=24); k.cyl((0, 0, 25.5), (0, 0, 28.3), 1.9, "glass", n=16); [k.beam((math.cos(a) * 1.95, math.sin(a) * 1.95, 25.5), (math.cos(a) * 1.95, math.sin(a) * 1.95, 28.3), .08, "acierf") for a in np.arange(8) * math.pi / 4]; k.cyl((0, 0, 28.3), (0, 0, 30.2), 2.4, "rouge", .15, 28); k.cyl((0, 0, 30.), (0, 0, 31.6), .05, "acierf", n=8); k.ball((0, 0, 26.9), 1.98, "ambre", (1, 1, .35), 20)
    [k.box((math.sin(a) * (4.3 - (z - 2) * .0592), -math.cos(a) * (4.3 - (z - 2) * .0592), z), (.7, .3, 1.1), "fenetre", .03, (0, 0, a)) for z, a in ((4, 0), (10, .8), (12.6, 2.4), (20, -.6), (22, 2.))]; k.box((0, -4.35, 1.9), (1.3, .4, 2.3), "bois", .04)
def voilier(k):
    k.loft([(-4.6, .05, .75, 1.05, 2.2), (-3.6, .55, .05, 1.02, 2.4), (-1.6, 1.15, -.35, .95, 2.6), (1.2, 1.30, -.38, .92, 2.8), (3.4, 1.05, -.12, .98, 3), (3.9, .95, .1, 1., 3)], "coque", n=28); k.loft([(-3.5, .45, .98, 1.06, 6), (-1.5, 1.05, .92, 1.0, 6), (3.6, .95, .92, 1.0, 6)], "bois", n=20); k.loft([(-1.7, .45, .98, 1.35, 4), (-1.1, .68, .98, 1.52, 4), (1.0, .72, .98, 1.5, 4)], "coque", n=20); [k.box((s * .69, -.2, 1.27), (.03, 1.3, .16), "glass", .01) for s in (-1, 1)]
    k.cyl((0, -.9, 1.), (0, -.9, 11.4), .075, "alu", .05, 10); k.cyl((0, -.9, 1.95), (0, 3.2, 1.9), .06, "alu", n=10)
    def voile(A, B, C, cr, n=8):
        bm = bmesh.new(); G = [[None] * (n + 1) for _ in range(n + 1)]
        for i in range(n + 1):
            for j in range(n + 1): u, v = i / n, j / n; p = Vector(A).lerp(B, v).lerp(Vector(C).lerp(B, v), u); p.x += cr * math.sin(math.pi * u) * math.sin(math.pi * min(1, v * .9 + .1)) * (1 - v * .5); G[i][j] = bm.verts.new(p)
        [bm.faces.new((G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1])) for i in range(n) for j in range(n)]; bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.001); g2 = bm.copy(); bmesh.ops.reverse_faces(g2, faces=g2.faces[:]); k.obj(bm, "voilure"); k.obj(g2, "voilure")
    voile((0, -.85, 2.1), (0, -.9, 11.1), (0, 3.05, 2.05), .55); voile((0, -4.3, 1.3), (0, -1., 9.6), (0, -.6, 1.7), .7)
def barque(k):
    k.loft([(-2.3, .06, .35, .62, 2.2), (-1.5, .55, .02, .58, 2.4), (0, .78, -.14, .52, 2.6), (1.6, .66, -.06, .56, 3), (2., .56, .05, .58, 3)], "volet", n=24); k.loft([(-1.7, .35, .50, .60, 4), (0, .68, .42, .54, 4), (1.8, .52, .46, .59, 4)], "bois", n=18); [k.box((0, y, .60), (1.25, .26, .05), "bois", .01) for y in (-.8, .5)]; k.box((0, 2.05, .75), (.28, .22, .5), "noir", .04)
def fontaine(k):
    P = [(4.9, 0), (4.9, .12), (4.6, .15), (4.6, .55), (4.85, .62), (4.85, .74), (4.35, .74), (4.3, .45), (.1, .45)]; _revol(k, P, "granit", 48); k.cyl((0, 0, .5), (0, 0, .60), 4.33, "onde", n=48)
    _revol(k, [(1.1, .5), (1.05, .75), (.55, .95), (.42, 1.5), (.5, 1.75), (1.2, 2.05), (2.1, 2.35), (2.15, 2.45), (2.0, 2.42), (1.2, 2.25), (.1, 2.2)], "granit", 36); k.cyl((0, 0, 2.25), (0, 0, 2.38), 1.9, "onde", n=36); _revol(k, [(.34, 2.3), (.26, 2.7), (.30, 3.15), (.7, 3.4), (1.05, 3.62), (1.07, 3.7), (.95, 3.66), (.5, 3.55), (.1, 3.5)], "granit", 28); k.cyl((0, 0, 3.52), (0, 0, 3.62), .92, "onde", n=28); _revol(k, [(.16, 3.5), (.12, 3.9), (.2, 4.05), (.02, 4.3)], "granit", 16)
def table(k):
    k.cyl((0, 0, .72), (0, 0, .75), .36, "alu", n=20); k.cyl((0, 0, .03), (0, 0, .72), .025, "acierf", n=8); k.cyl((0, 0, 0), (0, 0, .03), .22, "acierf", n=14)
    for s in (-1, 1):
        [k.beam((s * .55 + a * .17, b * .17, 0), (s * .55 + a * .16, b * .16, .45), .022, "acierf") for a in (-1, 1) for b in (-1, 1)]; k.box((s * .55, 0, .46), (.38, .38, .03), "rouge", .01); [k.beam((s * .73, b * .16, .45), (s * .80, b * .16, .88), .022, "acierf") for b in (-1, 1)]; k.box((s * .785, 0, .76), (.025, .38, .22), "rouge", .008, (0, s * .16, 0))
    k.cyl((0, 0, .75), (0, 0, 2.55), .02, "alu", n=8); bm = bmesh.new(); t = bm.verts.new((0, 0, 2.62)); R = [bm.verts.new((math.cos(a) * 1.35, math.sin(a) * 1.35, 2.16)) for a in np.arange(8) * math.pi / 4]; V = [bm.verts.new((v.co.x, v.co.y, 2.03)) for v in R]; [bm.faces.new((t, R[i], R[(i + 1) % 8])) for i in range(8)]; [bm.faces.new((R[i], V[i], V[(i + 1) % 8], R[(i + 1) % 8])) for i in range(8)]; g2 = bm.copy(); bmesh.ops.reverse_faces(g2, faces=g2.faces[:]); k.obj(bm, "paint", smooth=False); k.obj(g2, "paint", smooth=False)
def jardiniere(k):
    k.loft([(-1.3, .42, 0, .62, 9, 1.12), (0, .42, 0, .62, 9, 1.12), (1.3, .42, 0, .62, 8, 1.12)], "granit", n=20); k.box((0, 0, .60), (.84, 2.5, .06), "terre", .01); r = np.random.default_rng(3)
    for i in range(26): x, y = r.uniform(-.3, .3), r.uniform(-1.15, 1.15); k.ball((x, y, .70 + r.uniform(0, .1)), r.uniform(.12, .2), "vertp" if i % 3 else "vertt", (1, 1, .8), 6)
    for i in range(34): x, y = r.uniform(-.36, .36), r.uniform(-1.2, 1.2); k.ball((x, y, .80 + r.uniform(-.02, .06)), .045, "paint", n=5)
def abribus(k):
    [k.beam((x, .6, 0), (x, .6, 2.5), .07, "acierf") for x in (-1.9, 0, 1.9)]; k.box((0, .05, 2.52), (4.2, 1.7, .09), "acierf", .03); [k.beam((-1.9, .6, z), (1.9, .6, z), .04, "alu") for z in (.35, 1.1, 1.75, 2.35)]; [k.beam((-1.95, -.5, z), (-1.95, .6, z), .04, "alu") for z in (.35, 1.1, 1.75, 2.35)]; k.beam((-1.95, -.5, 0), (-1.95, -.5, 2.5), .07, "acierf"); k.box((-.9, .57, 1.6), (1.1, .03, 1.), "blanc", .01); k.box((-.9, .55, 1.6), (1., .02, .9), "volet", .004); k.box((1.98, .0, 1.25), (.14, 1.25, 2.), "acierf", .03); [k.box((1.98 + s * .075, 0, 1.3), (.01, 1.1, 1.75), "ambref", .002) for s in (-1, 1)]; k.box((-.2, .35, .46), (2.6, .36, .05), "bois", .01); [k.beam((x, .4, 0), (x, .4, .45), .05, "acierf") for x in (-1.3, .9)]
def stand(k):
    [k.beam((x, y, 0), (x, y, 2.2 + (y > 0) * .4), .06, "planche") for x in (-1.4, 1.4) for y in (-.9, .9)]; k.box((0, -.35, .85), (2.9, 1.1, .06), "planche", .01); k.box((0, -.88, .45), (2.9, .04, .8), "planche", .01)
    n = 9
    for i in range(n): x0, x1 = -1.6 + 3.2 * i / n, -1.6 + 3.2 * (i + 1) / n; m = "paint" if i % 2 else "blanc"; _pan(k, [(x0, 1.05, 2.72), (x0, -1.35, 2.12), (x1, -1.35, 2.12), (x1, 1.05, 2.72)], .03, m); _pan(k, [(x0, -1.35, 2.13), (x0, -1.36, 1.9), (x1, -1.36, 1.9), (x1, -1.35, 2.13)], .02, m)
    r = np.random.default_rng(8)
    for i in range(5):
        x = -1.15 + i * .57; k.box((x, -.4, .96), (.5, .8, .16), "planche", .01); c = ("rouge", "jaune", "vertt", "ambref", "tuile")[i]; [k.ball((x + r.uniform(-.18, .18), -.4 + r.uniform(-.32, .32), 1.05 + r.uniform(0, .04)), .062, c, n=6) for _ in range(20)]
def mat_drapeau(k): k.cyl((0, 0, 0), (0, 0, .5), .55, "granit", .45, 24, .03); k.cyl((0, 0, .5), (0, 0, 13), .10, "alu", .05, 14); k.ball((0, 0, 13.08), .13, "or", n=14); k.cyl((0, 0, .5), (0, 0, .7), .2, "acierf", .13, 14)
def bidon(k):
    P = [(.27, 0), (.30, .01), (.30, .035), (.285, .045)]
    for z in (.30, .59): P += [(.285, z - .03), (.303, z - .008), (.303, z + .008), (.285, z + .03)]
    _revol(k, P + [(.285, .845), (.30, .855), (.30, .88), (.275, .885), (.27, .86), (0.001, .862)], "paint", 20); k.cyl((.12, .1, .86), (.12, .1, .89), .035, "acierf", n=8); k.cyl((-.14, -.08, .86), (-.14, -.08, .88), .025, "acierf", n=8)
def caisse(k): k.box((0, 0, .5), (.94, 1.14, .94), "planche", .01); [k.box((a * .49, b * .55, .5), (.06, .12, 1.), "planche", .008) for a in (-1, 1) for b in (-1, 1)]; [k.box((a * .49, 0, z), (.05, 1.2, .11), "planche", .008) for a in (-1, 1) for z in (.06, .94)]; [k.box((0, b * .59, z), (1., .05, .11), "planche", .008) for b in (-1, 1) for z in (.06, .94)]; [k.beam((a * .5, -.5, .1), (a * .5, .5, .9), .05, "planche") for a in (-1, 1)]
def tuyaux(k):
    for x, z in ((-.62, .3), (0, .3), (.62, .3), (-.31, .84), (.31, .84), (0, 1.38)): k.cyl((x, -3, z), (x, 3, z), .30, "alu", n=18, bevel=.012); [k.cyl((x, s * 3., z), (x, s * 3.006, z), .255, "noir", n=18, bevel=.001) for s in (-1, 1)]
    [k.box((s * 1.05, y, .15), (.2, .16, .3), "planche", .01) for s in (-1, 1) for y in (-2, 2)]
def tente(k):
    W, L = 2.6, 4.; P = [(-W, 0), (-W, 1.7), (0, 3.), (W, 1.7), (W, 0)]
    for (a, b), (c, d) in zip(P, P[1:]): _pan(k, [(a, -L, b), (c, -L, d), (c, L, d), (a, L, b)], .04, "kaki")
    for y in (-L, L): bm = bmesh.new(); f = [bm.verts.new((a, y * .985, b)) for a, b in P]; bm.faces.new(f); g2 = bm.copy(); bmesh.ops.reverse_faces(g2, faces=g2.faces[:]); k.obj(bm, "kakif", smooth=False); k.obj(g2, "kakif", smooth=False)
    k.box((0, -L - .01, .95), (1.1, .04, 1.9), "noir", .01); [k.beam((s * W, y, 1.7), (s * (W + 1.2), y, .05), .025, "toile") for s in (-1, 1) for y in (-3.6, -1.2, 1.2, 3.6)]; [k.beam((s * (W + .03), y, 0), (s * (W + .03), y, 1.7), .07, "bois") for s in (-1, 1) for y in (-3.9, 0, 3.9)]
def sacs(k):
    r = np.random.default_rng(2)
    for j in range(4):
        for i in range(6 - (j % 2)): k.ball((-1.55 + (j % 2) * .3 + i * .62, r.uniform(-.04, .04), .13 + j * .22), .33, "toile", (1., .62, .42), 10)
def panneau(k): k.cyl((0, 0, -.2), (0, 0, 2.7), .04, "alu", n=10); k.box((0, -.05, 2.25), (1.9, .03, .42), "volet", .01); k.box((0, -.07, 2.25), (1.8, .01, .33), "blanc", .002); k.box((.15, -.05, 1.75), (1.5, .03, .32), "blanc", .01)
def glissiere(k): [k.beam((x, .12, -.3), (x, .12, .75), .11, "acier") for x in (-2, 0)]; [k.box((0, y, z), (4.04, .02, h), "acier", .003, (t, 0, 0)) for y, z, h, t in ((0, .72, .1, .5), (-.03, .62, .1, -.5), (0, .53, .1, .5), (-.03, .44, .1, -.5))]
def roche(k, g=1, sc=(1., 1.2, .8)):
    from mathutils import noise
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.); o = Vector((g * 7.3, g * 3.1, g * 5.7))
    for v in bm.verts:
        p = v.co.normalized(); d = 1 + .55 * noise.noise(p * 1.1 + o) + .22 * noise.noise(p * 2.7 + o); 
        for i in range(7): n = noise.random_unit_vector() if False else Vector((math.sin(i * 2.4 + g), math.cos(i * 1.7 + g * 2), math.sin(i * 3.1 + g * 3))).normalized(); q = p.dot(n) * d; m = .72 + .10 * math.sin(i * 5 + g); p2 = (q - m) if q > m else 0; d -= p2 * .85 / max(p.dot(n), .3)
        v.co = Vector((p.x * sc[0], p.y * sc[1], p.z * sc[2])) * d; v.co += p * .05 * noise.noise(p * 6 + o)
    dec = bm; k.obj(dec, "pierre")
def rocher_a(k): roche(k, 1)
def rocher_b(k): roche(k, 2, (1.3, .9, 1.25))
def rocher_c(k): roche(k, 5, (1.1, 1.5, .55))
def souche(k): k.cyl((0, 0, -.3), (0, 0, .5), .42, "bois", .33, 14, .03); k.cyl((0, 0, .5), (0, 0, .515), .29, "paille", n=14); [k.cyl((math.cos(a) * .2, math.sin(a) * .2, .2), (math.cos(a) * .75, math.sin(a) * .75, -.1), .13, "bois", .05, 8) for a in (0, 1.3, 2.5, 4., 5.2)]
def rondins(k): [k.cyl((x, -2.4 + d, z), (x, 2.4 + d, z), r, "bois", r * .92, 14, .02) or [k.cyl((x, s * 2.41 + d, z), (x, s * 2.42 + d, z), r * .86, "paille", n=12) for s in (-1, 1)] for x, z, r, d in ((-.72, .33, .33, .1), (0, .35, .35, -.1), (.74, .32, .32, .05), (-.36, .93, .31, -.05), (.38, .94, .33, .12), (0, 1.5, .3, 0))]
def make(n, out):
    bpy.ops.wm.read_factory_settings(use_empty=True); globals()["VIF"] = globals()[n].__code__.co_firstlineno > _revol.__code__.co_firstlineno; k = K(); globals()[n](k); V, F, NR, C, U, U2 = [], [], [], [], [], []; base = 0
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
            h += (1 - .6 * w / D) if w is not None else (.45 if g and n not in ("pales", "balancier", "satellite", "monument", "drone", "tourelle", "tchar", "rotor", "fusil", "eclat", "lameverre") else 0)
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
