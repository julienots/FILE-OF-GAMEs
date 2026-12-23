"""Distribution et tenues d'« Iskar » : combinaisons, armures, manteaux. S'appuie sur humans/ (corps MakeHuman CC0)."""
import bpy, bmesh, numpy as np, math
from mathutils import Vector
from humans.cloth import *
from humans.wardrobe import Wardrobe as W, setmat, shift, join
from humans.mats import fabric as F, leather as L, metal as M, suit as S
from humans import hair as H
def T(s): return {x.split()[0]: float(x.split()[1]) for x in s.split(",") if x.strip()}
def LR(s): return ", ".join("%s-%s %s" % (p, x.split()[0], x.split()[1]) for x in s.split(",") for p in "lr")
ISK = T("head-rectangular .5, nose-greek-incr .4, nose-hump-incr .35, nose-scale-vert-incr .3, chin-prominent-incr .5, chin-width-incr .3, chin-bones-incr .5, " + LR("cheek-bones-incr .8, cheek-inner-decr .7, eye-height2-decr .35, eye-bag-incr .3"))
def m(**k): d = dict(gender=1., age=.6, muscle=.7, weight=.45); d.update(k); return d
def f(**k): d = dict(gender=0., age=.56, muscle=.55, weight=.42, cupsize=.42); d.update(k); return d
CAST = {
 "iskar": dict(sex="m", h=1.90, macro=m(muscle=.85, weight=.42, age=.62), tone="b98a6d", face=ISK, hair="17161a", eye="c07a2a", hs=("short", dict(thick=.018, messy=.75)), beard=dict(length=.004, full=.9, side=1), stubble=.9, sat=1, val=1, red=.18),
 "evade": dict(sex="m", h=1.88, macro=m(muscle=.72, weight=.33, age=.58), tone="b08a72", face=ISK, hair="17161a", eye="c07a2a", hs=("short", dict(thick=.010, messy=.7)), beard=None, stubble=1., sat=1, val=1, red=.3),
 "enfant": dict(sex="m", h=1.40, macro=m(age=.19, muscle=.5, weight=.42), tone="c39a80", face=T("head-rectangular .2, nose-scale-vert-decr .2, " + LR("eye-scale-incr .3")), hair="1b191b", eye="8a5a28", hs=("short", dict(thick=.022, messy=1.)), beard=None, stubble=0, sat=1, val=1, red=.2, brow=.7),
 "lena": dict(sex="f", h=1.20, macro=f(age=.14, muscle=.45, weight=.45), tone="c9a086", face=T("head-round .3, " + LR("eye-scale-incr .4")), hair="4a3120", eye="5d6b4a", hs=("tied", dict(bun=.026, low=True)), stubble=0, sat=1, val=1, red=.25, brow=.6),
 "mere": dict(sex="f", h=1.69, macro=f(age=.62, weight=.42), tone="c0957a", face=T("head-oval .5, nose-greek-incr .3, head-age-incr .2, " + LR("cheek-bones-incr .5, eye-bag-incr .4")), hair="2a1d18", eye="6b5232", hs=("tied", dict(bun=.038, low=True)), stubble=0, sat=1, val=1, red=.2),
 "soldat": dict(sex="m", h=1.84, macro=m(), tone="b98f78", face=T("head-square .5"), hair="2a241f", eye="4a5055", hs=("short", dict(thick=.006, messy=.2)), beard=None, stubble=.6, sat=1, val=1, red=.2),
 "vael": dict(sex="m", h=1.86, macro=m(age=.84, muscle=.4, weight=.36), tone="cda48c", face=T("head-age-incr .5, nose-hump-incr .6, nose-scale-vert-incr .5, head-rectangular .6, mouth-scale-vert-decr .6, chin-prominent-incr .4, " + LR("cheek-inner-decr .9, cheek-bones-incr .8, eye-bag-incr .7")), hair="c4c4c6", eye="8fa3b0", hs=("short", dict(thick=.010, messy=.08, bald=.4)), beard=None, stubble=.15, sat=1, val=1, red=.12),
 "aster": dict(sex="f", h=1.80, macro=f(muscle=.75, age=.58), tone="c99f80", face=T("head-oval .5, nose-greek-incr .4, chin-triangle .2, " + LR("cheek-bones-incr .7, eye-scale-incr .2")), hair="c79a45", eye="d8b050", hs=("tied", dict(bun=.044, bunz=.03)), stubble=0, sat=1, val=1, red=.1),
 "bastion": dict(sex="m", h=2.05, macro=m(muscle=1., weight=.75, age=.66), tone="7a5642", face=T("head-square .8, neck-scale-horiz-incr .6"), hair="1a1614", eye="3a2a20", hs=("short", dict(thick=.005, messy=.2)), beard=None, stubble=.5, sat=1, val=1, red=.1),
 "volta": dict(sex="f", h=1.73, macro=f(muscle=.7, age=.55, race=dict(asian=.0, caucasian=.15, african=.85)), tone="6b4530", face=T("head-diamond .3, " + LR("cheek-bones-incr .7, eye-scale-incr .2")), hair="d9e6ee", eye="58c8e8", hs=("short", dict(thick=.030, messy=1.)), stubble=0, sat=1, val=1, red=.05),
 "cendre": dict(sex="m", h=1.80, macro=m(muscle=.65, weight=.3, age=.57, race=dict(asian=.8, caucasian=.2, african=0.)), tone="c49a78", face=T("head-triangular .3, " + LR("eye-height2-decr .3")), hair="8a8a8c", eye="9a2a2a", hs=("short", dict(thick=.022, messy=1.)), stubble=.1, sat=1, val=1, red=.08),
 "civil_a": dict(sex="m", h=1.77, macro=m(muscle=.5, weight=.5, age=.6), tone="b48a70", face=T("head-oval .4, nose-volume-incr .4"), hair="4a3424", eye="4a5a5c", hs=("short", dict(thick=.016, messy=.6)), beard=dict(length=.008, full=1, side=1), stubble=.5, sat=1, val=1, red=.2),
 "civil_b": dict(sex="m", h=1.79, macro=m(muscle=.45, weight=.6, age=.72, race=dict(asian=.0, caucasian=.2, african=.8)), tone="5f4030", face=T("head-square .3"), hair="14110f", eye="2a1e16", hs=("short", dict(thick=.007, messy=.2, bald=.3)), beard=None, stubble=.5, sat=1, val=1, red=.05),
 "civil_c": dict(sex="f", h=1.67, macro=f(weight=.45), tone="c89e84", face=T("head-oval .4, nose-point-up .3"), hair="7a3a1e", eye="4b6470", hs=("tied", dict(bun=.040, bunz=.02)), stubble=0, sat=1, val=1, red=.2),
 "civil_d": dict(sex="f", h=1.63, macro=f(weight=.55, age=.66, race=dict(asian=.9, caucasian=.1, african=0.)), tone="c9a27c", face=T("head-round .4"), hair="141214", eye="2a1c14", hs=("tied", dict(bun=.034, low=True)), stubble=0, sat=1, val=1, red=.1),
}
# --- Outils d'atelier ---------------------------------------------------------------------------------------------
def paint(ob, name, fn, w): H.val_attr(ob, name, fn(verts(ob), w)); return ob
def full(w, mat, ample=.004, cut=.965, name="suit", fields={}, low=.05, tris=2100, neck=.0, sub=2):
    """Combinaison pres du corps : la musculature reste lisible."""
    T_ = w.T; nz = T_.neck + neck
    ob = T_.body_part(name, lambda C, a, t: (C[:, 2] < nz) & (t < cut) & (C[:, 2] > low), lambda V, a, t, N: ample + .004 * smooth(T_.hip + .1, T_.hip, V[:, 2]) * (a < .2) * 0, sub); push_out(ob, T_.tree, ample + .002)
    for k, fn in fields.items(): paint(ob, k, fn, w)
    setmat(ob, mat); w.solid(ob); return w.add(ob, tris, "body")
def plate(w, name, keep, pred, mat, ample=.012, thick=.008, tris=180, puff=None, fields={}, sub=2, weight="body", sm=6, fair=26):
    """Plaque d'armure decoupee dans la forme du corps puis epaissie."""
    T_ = w.T; ob = T_.body_part(name, keep, lambda V, a, t, N: ample + (puff(V, a, t) if puff else 0), sub)
    smooth_it(ob, sm, .5); cut(ob, lambda C: ~pred(C, T_.armt(C)), fair); shift(ob, 0.)
    if not len(ob.data.polygons): print("plaque vide", name); return
    for k, fn in fields.items(): paint(ob, k, fn, w)
    modify(ob, "SOLIDIFY", thickness=thick, offset=1.); setmat(ob, mat); return w.add(ob, tris, weight)
def lames(w, name, z0, z1, n, mat, keep, tris, ample=.012, step=.007, thick=.006, fields={}):
    """Lames horizontales superposees, de haut en bas (cuirasse articulee)."""
    h = (z1 - z0) / n
    for i in range(n):
        a, b = z1 - h * (i + 1) - h * .12, z1 - h * i
        plate(w, name, lambda C, ar, t, a=a, b=b: (C[:, 2] > a - .05) & (C[:, 2] < b + .05) & (ar < .35), lambda C, t, a=a, b=b: (C[:, 2] > a) & (C[:, 2] < b) & keep(C), mat, ample, thick, tris // n, lambda V, ar, t, a=a, b=b: step * smooth(b, a, V[:, 2]), fields)
def pauldron(w, mat, r=.105, layers=3, up=.4, name="pauld", sides="lr", tris=150, spike=.0, field=None):
    for s in sides:
        sg = 1 if s == "l" else -1; a = np.array(w.b.head["upperarm_" + s]); e = np.array(w.b.head["lowerarm_" + s]); d = (e - a) / np.linalg.norm(e - a)
        out = np.array([sg * .55, 0, .83]); out -= d * (out @ d); out /= np.linalg.norm(out); sd = np.cross(d, out); obs = []
        for k in range(layers):
            nu, nv = 14, 28; Q, Fc, uv = [], [], []; rr = r * (1 - .09 * k); c = a + d * (.004 + .052 * k) + out * .010
            for i in range(nu):
                u = i / (nu - 1); ph = -1.15 + u * (1.15 + .55) if k == 0 else -.35 + u * .85
                for j in range(nv):
                    v = (j / (nv - 1) - .5) * 2; th = v * (1.65 - .1 * k)
                    rad = rr * math.cos(ph) if ph < 0 else rr * (1 + .10 * ph)
                    fl = 1 + .10 * u ** 6 + spike * u ** 3 * max(0, 1 - abs(v) * 2.4)
                    p = c + d * (rr * math.sin(ph) if ph < 0 else rr * ph * .9) + (out * math.cos(th) + sd * math.sin(th)) * rad * fl
                    Q.append(p); 
            for i in range(nu - 1):
                for j in range(nv - 1): Fc.append((i * nv + j, i * nv + j + 1, (i + 1) * nv + j + 1, (i + 1) * nv + j) if sg > 0 else (i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1)); uv.append([(j / nv, i / nu), ((j + 1) / nv, i / nu), ((j + 1) / nv, (i + 1) / nu), (j / nv, (i + 1) / nu)])
            o = new_obj(name, Q, Fc, uv); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
            C = np.array([p.center[:] for p in o.data.polygons]); N = np.array([p.normal[:] for p in o.data.polygons])
            if ((C - c) * N).sum() < 0: o.data.flip_normals()
            u_ = np.repeat(np.arange(nu) / (nu - 1), nv); H.val_attr(o, "bord", u_ * .12)
            modify(o, "SOLIDIFY", thickness=.008, offset=1.); subdiv(o, 1); obs.append(o)
        o = join(obs); o.name = name; setmat(o, mat); w.add(o, tris, "body")
def dome(w, gap=.018, name="casque", hair=True, sub=3, sm=8):
    """Coque convexe autour de la tete, base des casques et capuches."""
    P = np.concatenate([w.hd.V[~w.hd.ears]] + ([verts(o) for o in w.hair_obs] if hair else [])); P = P[P[:, 2] > w.T.neck - .01]
    bm = bmesh.new(); [bm.verts.new(p) for p in P]; bmesh.ops.convex_hull(bm, input=bm.verts[:]); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS"); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); modify(ob, "REMESH", mode="VOXEL", voxel_size=.006); smooth_it(ob, sm, .5); shift(ob, gap); smooth_it(ob, 3, .5); ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons)); return ob
def capuche(w, mat, gap=.030, open_=.062, tris=420):
    e = w.b.eye["l"]; ob = dome(w, gap, "coif"); V = verts(ob); back = smooth(e[1] + .08, e[1] + .2, V[:, 1]); V[:, 1] += .035 * back * smooth(e[2] + .05, e[2] - .02, V[:, 2]); V[:, 1] -= .030 * smooth(e[1] + .03, e[1] - .02, V[:, 1]) * smooth(e[2] + .02, e[2] + .07, V[:, 2]); set_verts(ob, V)
    shift(ob, fnoise(verts(ob), 11., 2.) * .006 + np.sin(verts(ob)[:, 1] * 95) * .0018)
    cut(ob, lambda C: (C[:, 1] < e[1] + .045) & (np.hypot(C[:, 0] / open_, (C[:, 2] - e[2] + .02) / .098) < 1) | (C[:, 2] < w.T.neck + .012), 30); modify(ob, "SOLIDIFY", thickness=.007, offset=-1.); setmat(ob, mat); return w.add(ob, tris, "head")
def soles(w): return w.b.head["foot_l"][2]
# Champs signes (metres)
mid = lambda V, w: np.abs(V[:, 0])
hgt = lambda V, w: V[:, 2]
def flank(V, w): return np.abs(V[:, 0]) - .095 - .05 * smooth(w.T.waist - .05, w.T.sh, V[:, 2]) + .02 * np.sin((V[:, 2] - w.T.waist) * 9)
def limb(V, w): t = w.T.armt(V); return np.where(np.abs(V[:, 0]) > .22, np.sin(t * 40) * .02, .05)
def vee(V, w): return (V[:, 2] - (w.T.sh - .10)) - np.abs(V[:, 0]) * .9 + np.where(V[:, 1] > w.b.head["neck_01"][1], .5, 0)
def emblem(V, w, r=.045): d = np.hypot(V[:, 0], V[:, 2] - (w.T.sh - .105)); return np.where(V[:, 1] < 0, d, 1.)
def star(V, w):
    x, z = V[:, 0], V[:, 2] - (w.T.sh - .10); r = np.hypot(x, z); a = np.arctan2(x, z); return np.where(V[:, 1] < 0, .052 * (.42 + .58 * np.abs(np.cos(a * 2)) ** 3) - r, -1.)
def bolt(V, w):
    x, z = V[:, 0], V[:, 2]; zz = np.abs(((z * 7.) % 1.) - .5) * .11; return np.where(np.abs(x) < .22, np.abs(np.abs(x) - .055 - zz), 1.)

# --- Tenues -------------------------------------------------------------------------------------------------------
CU = ("ff8a3a", .85)
def iskar(w):
    T_ = w.T; nk = w.b.head["neck_01"][1]
    full(w, F("15161a", .8, .2, seams=[("mid", .012, .0016, "2a2c32", 0)]), .005, fields={"mid": mid}, tris=1100); w.boots(L("121113", .4, .3), .44, ample=.013, tris=340)
    st = M("3a3e46", .30, .6, [("mid", .0, .006, *CU), ("fl", .0, .004, *CU)], .6)
    lames(w, "waistcoat", T_.waist - .03, T_.sh - .085, 4, st, lambda C: (np.abs(C[:, 0]) < .17), 520, .012, .008, fields={"mid": mid, "fl": flank})
    plate(w, "poitrail", lambda C, a, t: (C[:, 2] > T_.sh - .20) & (C[:, 2] < T_.neck) & (a < .45), lambda C, t: (C[:, 2] > T_.sh - .105 + .25 * np.maximum(0, .06 - np.abs(C[:, 0])) * -1) & (C[:, 2] < T_.neck - .035) & (np.abs(C[:, 0]) < .185), st, .017, .010, 260, fields={"mid": mid, "fl": lambda V, w: np.abs(np.abs(V[:, 0]) - .10 - .4 * (V[:, 2] - T_.sh))})
    j = w.bodice(L("17161a", .5, .35, 0, [("bd", .055, .004, "8a5a34", 0)]), "manteau", ample=.030, over_arm=True, opening=.085, bottom=T_.waist - .03, tris=760, sleeve=.012, cut=.80); paint(j.ob, "bd", mid, w)
    p = w.skirt(L("17161a", .5, .4, .6, [("hem", .0, .009, "8a5a34", 0)]), bottom=.20, flare=.24, pleats=7, depth=.014, opening=.42, tris=760, weight="coat", name="pans", over=.016, bend=.8, train=.05); paint(p.ob, "hem", lambda V, w: V[:, 2] - .235, w)
    w.collar(L("1b1a1e", .5, .3, 0), .085, .0, gap=.034, open_=.62, flare=.020, tris=170); w.waistband(M("4a4e56", .3, .6), h=.055, r=.007, tris=120)
    pauldron(w, M("3a3e46", .28, .7, [("bord", .108, .006, *CU)], .7), .118, 3, tris=210, spike=.22)
    for s in (1, -1):
        plate(w, "gantelet", lambda C, a, t, s=s: (t > .55) & (a > .3) & (C[:, 0] * s > 0), lambda C, t: (t > .62) & (t < .955), M("3a3e46", .28, .7, [("lb", .0, .0035, *CU)], .6), .012, .007, 130, lambda V, a, t: .010 * smooth(.75, .62, t), {"lb": limb})
def evade(w):
    w.trousers(F("6a6152", .92, .7, ground=.7), leg=.026, tris=800); w.boots(L("241d18", .6, .6), .20, tris=260)
    s = w.shirt(F("766c5a", .92, .75, ground=0, seams=[("st", .0, .017, "3a2622", 0)]), ample=.014, sleeve=.020, cut=.62, tris=950, neck=.012, collar=False); paint(s.ob, "st", lambda V, w: V[:, 2] - (w.T.sh - .10), w); w.waistband(F("3a332a", .9, .5, ground=0), h=.03)
def enfant(w):
    w.trousers(F("3d3a38", .9, .6, ground=.6), leg=.020, tris=700); w.boots(L("2a1f18", .6, .5), .16, tris=260); w.shirt(F("8d8470", .9, .4, ground=0), tris=500)
    j = w.bodice(F("4a3d30", .92, .5, ground=0), "veste", ample=.018, over_arm=True, opening=.02, bottom=w.T.waist - .10, tris=850, sleeve=.014); w.scarf(F("7a2f22", .9, .3, ground=0, weave=500.), tails=True, tris=340, fat=.015, r=.052)
def lena(w):
    w.boots(L("2a1f18", .6, .5), .16, tris=240); w.skirt(F("5a4a56", .9, .4, ground=.4), bottom=.34, flare=.13, pleats=14, depth=.007, tris=900, over=.014); full(w, F("2e2a2c", .9, .3), .003, cut=.35, tris=500)
    w.bodice(F("7d4438", .92, .4, ground=0), "veste", ample=.016, over_arm=True, bottom=w.T.waist - .05, tris=850, sleeve=.012); w.scarf(F("b9a98a", .9, .3, ground=0, weave=500.), tails=False, tris=260, fat=.014, r=.046)
def mere(w):
    w.boots(L("201712", .5, .5), .24, tris=240); w.skirt(F("3f3a44", .9, .4, ground=.4), bottom=.20, flare=.14, pleats=18, depth=.010, tris=950)
    w.bodice(F("5b5148", .92, .45, ground=0), "manteau", ample=.022, over_arm=True, bottom=w.T.waist - .06, tris=900, sleeve=.016); w.waistband(L("2e1e13", .5, .3, 0), h=.035); w.shawl(F("6b3b30", .92, .3, ground=0, weave=450.), low=.13, ample=.030, tris=480)
def soldat(w):
    T_ = w.T; g = "474d52"; w.trousers(F(g, .9, .45, ground=.6), leg=.024, tris=620); w.boots(L("141414", .45, .4), .30, ample=.012, tris=300); w.shirt(F(g, .9, .4, ground=0), ample=.012, sleeve=.016, tris=620, cut=.97, collar=False)
    ar = M("23262a", .5, .4, [("em", .034, .004, "c8372a", 0), ("em", .010, .010, "c8372a", 0)], .15, .15)
    plate(w, "gilet", lambda C, a, t: (C[:, 2] > T_.waist - .02) & (C[:, 2] < T_.neck) & (a < .4), lambda C, t: (C[:, 2] > T_.waist + .02) & (C[:, 2] < T_.neck - .045) & (np.abs(C[:, 0]) < .17), ar, .026, .014, 420, fields={"em": emblem})
    w.waistband(L("17181a", .5, .3, 0), h=.055, r=.010, tris=120)
    for i, x in enumerate((-.10, -.045, .045, .10)):
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.name = "poche"; o.scale = (.044, .030, .066); tr, *_ = bvh(w.pieces[3].ob if False else w.layers[-1]).ray_cast(Vector((x, -1, T_.waist - .015)), Vector((0, 1, 0))); o.location = (x, (tr.y if tr else -.14) - .016, T_.waist - .02); bpy.ops.object.transform_apply(); modify(o, "BEVEL", width=.006, segments=3); setmat(o, F("2b2e31", .9, .3, ground=0)); w.add(o, 28, "body")
    pauldron(w, M("23262a", .5, .4, [("bord", .11, .008, "c8372a", 0)], .15, .15), .092, 1, tris=70)
    for s in (1, -1): plate(w, "genou", lambda C, a, t, s=s: (np.abs(C[:, 2] - T_.knee) < .12) & (C[:, 0] * s > 0) & (a < .3), lambda C, t: (np.abs(C[:, 2] - T_.knee) < .06) & (C[:, 1] < w.b.head["calf_l"][1]), M("23262a", .5, .4, None, .15, .15), .034, .010, 40)
    e = w.b.eye["l"]; ob = dome(w, .020); paint(ob, "vis", lambda V, w: np.where(V[:, 1] < e[1] + .035, .030 - np.abs(V[:, 2] - e[2] - .004) + .008 * np.abs(V[:, 0]) * 6 * 0, -.1), w)
    V = verts(ob); V[:, 1] -= .012 * smooth(e[2] - .03, e[2] - .07, V[:, 2]) * smooth(e[1] + .02, e[1] - .03, V[:, 1]); set_verts(ob, V); shift(ob, -.007 * smooth(-.002, .003, H.Head.attr(None, ob, "vis")))
    cut(ob, lambda C: C[:, 2] < T_.neck + .018, 10); modify(ob, "SOLIDIFY", thickness=.006, offset=-1.); setmat(ob, M("2b2f34", .42, .4, [("vis", .0, 0, "0a0c10", 0), ("vis", .026, .0035, "ff3a24", .9)], .1, .2)); w.add(ob, 620, "head")
def vael(w):
    T_ = w.T; w.trousers(F("1c1f26", .8, .15), leg=.014, tris=500); w.boots(L("0e0e10", .25, .2), .16, tris=220); w.shirt(F("16181e", .7, .1, ground=0), tris=300, collar=False)
    j = w.bodice(F("d8d6cf", .75, .12, ground=0, seams=[("bd", .03, .003, "a8322a", 0)]), "manteau", ample=.022, over_arm=True, bottom=T_.waist - .03, tris=900, sleeve=.012); paint(j.ob, "bd", mid, w); w.buttons(j, "a88a4a", 7, T_.waist + .01, T_.neck - .07, x=.055, r=.008)
    w.skirt(F("d8d6cf", .75, .15, ground=.1), bottom=.38, flare=.10, pleats=5, depth=.006, opening=.12, tris=640, weight="coat", name="pans", over=.012, bend=1.2); w.collar(F("a8322a", .7, .1, ground=0), .05, .0, gap=.018, open_=.16); w.waistband(L("141214", .3, .2, 0), h=.05)
def aster(w):
    T_ = w.T; G = "e0a93c"; full(w, S("e6e2d8", .42, [("vee", .0, 0, "23283a", 0), ("vee", .0, .005, G, .25), ("fl", .02, 0, "23283a", 0), ("fl", .02, .004, G, .25), ("star", .0, 0, "ffd98a", 1.)], 260.), .0045, fields={"vee": lambda V, w: vee(V, w) - .035, "fl": flank, "star": star}, tris=2200)
    w.boots(L("d9b25a", .35, .15, .2), .42, ample=.010, tris=320); w.waistband(M("d9a441", .25, .3, None, .1), h=.045, r=.004); pauldron(w, M("dba845", .22, .35, [("bord", .11, .005, "fff0c0", .8)], .15), .092, 2, tris=130)
    for s in (1, -1): plate(w, "brassard", lambda C, a, t, s=s: (t > .5) & (a > .3) & (C[:, 0] * s > 0), lambda C, t: (t > .64) & (t < .95), M("dba845", .22, .35, [("lb", 0, .003, "fff0c0", .7)], .15), .008, .005, 90, None, {"lb": limb})
    p = w.skirt(F("20263a", .7, .1, ground=0, seams=[("hem", 0, .010, G, 0)]), bottom=.22, flare=.20, pleats=9, depth=.016, opening=.95, tris=520, weight="coat", name="pans", over=.006, bend=.5, train=.10); paint(p.ob, "hem", lambda V, w: V[:, 2] - .25, w); w.collar(M("dba845", .25, .3, None, .1), .03, .0, gap=.010, open_=.5, tris=70)
def bastion(w):
    T_ = w.T; BR = "a8742e"; full(w, S("2a2f3a", .6, None, 180.), .006, tris=900); O = ("4ab0ff", .8); C_ = lambda se=None: M("d6d0c2", .55, .25, se, .25, 0., .35)
    plate(w, "cuirasse", lambda C, a, t: (C[:, 2] > T_.sh - .26) & (C[:, 2] < T_.neck + .02) & (a < .5), lambda C, t: (C[:, 2] > T_.sh - .20 + .5 * np.maximum(0, np.abs(C[:, 0]) - .10)) & (C[:, 2] < T_.neck - .02) & (np.abs(C[:, 0]) < .27), C_([("em", .050, .006, *O), ("em", .024, 0.024, *O), ("cl", .0, 0, "2c3a5a", 0), ("cl", .0, .004, BR, 0)]), .040, .020, 520, lambda V, a, t: .030 * smooth(T_.sh - .2, T_.sh - .05, V[:, 2]), {"em": emblem, "cl": lambda V, w: np.abs(V[:, 0]) - .125 - .35 * (V[:, 2] - T_.sh + .12)}, sm=14)
    lames(w, "abdo", T_.waist - .09, T_.sh - .17, 4, C_([("mid", .09, 0, "2c3a5a", 0), ("mid", .09, .003, BR, 0)]), lambda C: np.abs(C[:, 0]) < .19 - .35 * (T_.sh - .17 - C[:, 2]) * .35, 420, .016, .009, .012, {"mid": mid}); pauldron(w, C_([("bord", .10, .006, *O)]), .185, 3, tris=330, spike=.06)
    for s in (1, -1):
        plate(w, "avantbras", lambda C, a, t, s=s: (t > .5) & (a > .3) & (C[:, 0] * s > 0), lambda C, t: (t > .56) & (t < .96), C_([("lb", 0, .004, *O)]), .038, .016, 190, lambda V, a, t: .022 * smooth(.6, .9, t), {"lb": limb})
        plate(w, "cuisse", lambda C, a, t, s=s: (C[:, 2] < T_.hip + .02) & (C[:, 2] > T_.knee - .05) & (C[:, 0] * s > 0) & (a < .3), lambda C, t: (C[:, 2] < T_.hip - .13 + .9 * (np.abs(C[:, 0]) - .09)) & (C[:, 2] > T_.knee + .10 - .25 * (np.abs(C[:, 0]) - .15)) & (np.abs(C[:, 0]) > .075), C_([("ln", 0, .0035, BR, 0)]), .018, .012, 170, None, {"ln": lambda V, w: V[:, 2] - T_.hip + .17 - .9 * (np.abs(V[:, 0]) - .09)})
        plate(w, "tibia", lambda C, a, t, s=s: (C[:, 2] < T_.knee + .12) & (C[:, 2] > .05) & (C[:, 0] * s > 0) & (a < .3), lambda C, t: (C[:, 2] < T_.knee + .06 - .5 * np.maximum(0, C[:, 1] - w.b.head["calf_l"][1] + .03)) & (C[:, 2] > .12), C_([("ln", 0, .0035, BR, 0), ("ln", -.20, .003, BR, 0)]), .016, .012, 210, lambda V, a, t: .018 * smooth(.3, .1, V[:, 2]) + .022 * smooth(T_.knee - .04, T_.knee + .02, V[:, 2]) * (V[:, 1] < w.b.head["calf_l"][1]), {"ln": lambda V, w: V[:, 2] - T_.knee + .035})
    w.boots(M("2c3a5a", .5, .3, None, .2, 0.), .16, ample=.030, tris=260); w.waistband(M("5a5a5c", .5, .3, None, .2, 0.), h=.08, r=.02, tris=120)
    e = w.b.eye["l"]; ob = dome(w, .030, sm=12); paint(ob, "vis", lambda V, w: np.where(V[:, 1] < e[1] + .02, np.minimum(.062 - np.abs(V[:, 0]), .010 - np.abs(V[:, 2] - e[2] - .25 * np.abs(V[:, 0]) + .006)), -.1), w); paint(ob, "mid", mid, w)
    shift(ob, -.010 * smooth(-.003, .003, H.Head.attr(None, ob, "vis")) + .010 * smooth(.012, .004, np.abs(verts(ob)[:, 0])) * smooth(e[2] + .02, e[2] + .05, verts(ob)[:, 2])); cut(ob, lambda C: C[:, 2] < T_.neck + .01, 10); modify(ob, "SOLIDIFY", thickness=.01, offset=-1.); setmat(ob, C_([("vis", -.010, 0, "10141c", 0), ("vis", 0, 0, "7cc8ff", 1.), ("mid", .012, .003, BR, 0)])); w.add(ob, 560, "head")
def volta(w):
    full(w, S("131a24", .38, [("fl", .012, 0, "1f5f70", 0), ("bl", .0, .0055, "7af0ff", 1.), ("lb", .0, .0045, "7af0ff", .9), ("lg", .0, .004, "7af0ff", .8)], 300., glossy=.5), .0045, fields={"fl": flank, "bl": bolt, "lb": limb, "lg": lambda V, w: np.where(V[:, 2] < w.T.hip - .1, np.sin(V[:, 2] * 28) * .03 + .02 * np.sin(np.abs(V[:, 0]) * 60), .05)}, tris=2300, neck=.02)
    w.boots(S("0e131b", .3, None, 300.), .30, ample=.010, tris=280); w.waistband(M("7a8a94", .25, .3), h=.03, r=.004); pauldron(w, M("8c9aa4", .25, .3, [("bord", .10, .006, "7af0ff", 1.)], .1), .084, 1, tris=70)
    j = w.bodice(F("1f5f70", .55, .1, ground=0, seams=[("bd", .11, .003, "7af0ff", .6)]), "veste", ample=.014, over_arm=False, opening=.07, bottom=w.T.sh - .24, tris=300); paint(j.ob, "bd", mid, w)
    for s in (1, -1): plate(w, "bobine", lambda C, a, t, s=s: (t > .5) & (a > .3) & (C[:, 0] * s > 0), lambda C, t: (t > .66) & (t < .95), M("8c9aa4", .22, .3, [("lb", 0, .006, "7af0ff", 1.)], .1), .010, .006, 110, None, {"lb": limb})
def cendre(w):
    T_ = w.T; full(w, S("1b1b1e", .7, [("fl", .0, .004, "6a1a1a", 0)], 260.), .005, fields={"fl": flank}, tris=1500); w.boots(L("161517", .55, .3), .40, ample=.010, tris=320)
    w.bodice(F("77757a", .92, .4, ground=0), "vest", ample=.020, bottom=T_.waist - .06, tris=520, armhole=.05); w.skirt(F("77757a", .92, .5, ground=.4), bottom=.42, flare=.16, pleats=8, depth=.012, opening=.35, tris=640, weight="coat", name="pans", over=.010, bend=.5); w.waistband(L("5a1414", .5, .3, 0), h=.06, r=.008)
    for s in (1, -1): plate(w, "bande", lambda C, a, t, s=s: (t > .4) & (a > .3) & (C[:, 0] * s > 0), lambda C, t: (t > .52) & (t < .96), F("c4beb2", .95, .4, ground=0, seams=[("lb", .0, .003, "6a655c", 0)]), .008, .004, 90, None, {"lb": lambda V, w: np.sin(w.T.armt(V) * 90) * .02})
    e = w.b.eye["l"]; ob = dome(w, .007, "masque", hair=False); cut(ob, lambda C: (C[:, 2] > e[2] - .022) | (C[:, 2] < T_.neck + .02) | (C[:, 1] > e[1] + .10), 14); paint(ob, "mid", mid, w); modify(ob, "SOLIDIFY", thickness=.004, offset=0.); setmat(ob, M("2a2a2e", .4, .3, [("mid", .018, .0022, "b0322a", .5)], .1, .3)); w.add(ob, 190, "head"); capuche(w, F("77757a", .92, .4, ground=0)); w.scarf(F("6a1a1a", .92, .3, ground=0, weave=500.), tails=True, tris=340, fat=.018, r=.064)
def civil_a(w): w.trousers(F("2f3f58", .9, .35, ground=.2), leg=.016, tris=600); w.boots(F("c9c5bd", .7, .3), .11, tris=220); w.shirt(F("b9b4aa", .9, .1, ground=0), tris=350, collar=False); w.bodice(F("7a5a2e", .85, .3, ground=0), "veste", ample=.022, over_arm=True, opening=.035, bottom=w.T.waist - .07, tris=850, sleeve=.018); w.collar(F("7a5a2e", .85, .3, ground=0), .04, .02, gap=.018)
def civil_b(w): w.trousers(F("26282e", .8, .1, ground=.1), leg=.018, tris=560); w.boots(L("120f0e", .3, .2), .11, tris=200); w.shirt(F("d9dce0", .7, .05, ground=0), tris=320); j = w.bodice(F("26282e", .8, .1, ground=0), "veste", ample=.020, over_arm=True, opening=.03, neck_v=.2, vw=.08, bottom=w.T.waist - .16, tris=850, sleeve=.013); w.lapels(j, F("202227", .8, .1, ground=0), opening=.03)
def civil_c(w): w.trousers(F("1f2024", .85, .15, ground=.1), leg=.006, ample=.007, tris=500); w.boots(L("3a2216", .4, .3), .30, tris=260); w.bodice(F("a8472f", .9, .15, ground=0), "manteau", ample=.022, over_arm=True, bottom=w.T.waist - .04, tris=800, sleeve=.014); w.skirt(F("a8472f", .9, .2, ground=.1), bottom=w.T.knee + .06, flare=.10, pleats=5, depth=.006, tris=560, opening=.05, weight="coat", name="pans", over=.012, bend=1.1); w.waistband(L("241812", .4, .2, 0), h=.035); w.scarf(F("d8cdb4", .9, .1, ground=0, weave=500.), tails=False, tris=260, fat=.018, r=.062)
def civil_d(w): w.boots(L("191517", .35, .2), .14, tris=220); w.trousers(F("20222a", .7, .05), leg=.002, ample=.004, tris=400); w.skirt(F("3f6a62", .85, .1, ground=.05), bottom=w.T.knee - .12, flare=.12, pleats=16, depth=.009, tris=800); w.bodice(F("cfc8ba", .9, .1, ground=0), "veste", ample=.016, over_arm=True, bottom=w.T.waist - .05, tris=800, sleeve=.018); w.waistband(L("5a3a22", .4, .2, 0), h=.03)
