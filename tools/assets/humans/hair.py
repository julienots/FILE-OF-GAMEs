"""Cheveux, barbes, sourcils et yeux. Pas de cartes transparentes : des volumes sculptés, mèches en relief et en couleur
(cuites ensuite), pour rester en une seule matière opaque."""
import bpy, numpy as np, math
from mathutils import Vector
from .cloth import new_obj, verts, set_verts, normals, subdiv, smooth, fnoise, smooth_it
from .base import BI

def flow_attr(ob, vec):
    a = ob.data.attributes.new("flow", "FLOAT_VECTOR", "POINT"); a.data.foreach_set("vector", np.asarray(vec, float).ravel())
def val_attr(ob, name, v):
    a = ob.data.attributes.new(name, "FLOAT", "POINT"); a.data.foreach_set("value", np.asarray(v, float).ravel())

def polar_flow(V, pole, axis, K=1.0, low=1.0):
    """Mèches qui rayonnent d'un épi (sommet du crâne) ou convergent vers un chignon."""
    A = np.asarray(axis, float); A /= np.linalg.norm(A); u = np.cross(A, [1, 0, .01]); u /= np.linalg.norm(u); w = np.cross(A, u)
    D = V - pole; s = np.linalg.norm(D, axis=1); a = np.arctan2(D @ u, D @ w)
    return np.stack([np.cos(a) * K, np.sin(a) * K, s * low], 1), a, s

class Head:
    def __init__(self, body):
        self.b = body; self.k = body.k
        ff = [i for i in body.body_faces if min(body.V[v][2] for v in body.faces[i]) > body.head["neck_01"][2] - .02]
        self.ff = ff; self.V, self.F, self.uv, self.idx = body.sub(ff)
        e = body.eye["l"]; self.e = e; self.c = np.array([0, e[1] + .085, e[2] + .035])
        s = np.zeros(len(body.V)); s[body.group["scalp"]] = 1
        nb = [[] for _ in body.V]
        for f in body.faces:
            for a, b in zip(f, f[1:] + f[:1]): nb[a].append(b); nb[b].append(a)
        for _ in range(5): s = np.array([(s[i] + sum(s[j] for j in nb[i])) / (1 + len(nb[i])) if nb[i] else 0 for i in range(len(s))])
        self.scalp = s[self.idx]
        ears = np.zeros(len(body.V), bool); ears[body.group["ears"]] = True; self.ears = ears[self.idx]
        lips = np.zeros(len(body.V), bool); lips[body.group["lips"]] = True; self.lips = lips[self.idx]
        self.inner = body.W[self.idx]
    def shell(self, name, mask, thick, sub=2, floor=.06):
        k = [i for i, f in enumerate(self.F) if min(mask[v] for v in f) > floor or np.mean([mask[v] for v in f]) > floor * 1.6]
        used = sorted({v for i in k for v in self.F[i]}); m = {v: i for i, v in enumerate(used)}
        ob = new_obj(name, self.V[used], [tuple(m[v] for v in self.F[i]) for i in k], [self.uv[i] for i in k])
        val_attr(ob, "mask", mask[used]); val_attr(ob, "th", thick[used])
        N0 = normals(ob); set_verts(ob, verts(ob) + N0 * thick[used][:, None])
        return subdiv(ob, sub)
    def attr(self, ob, name):
        a = np.empty(len(ob.data.vertices)); ob.data.attributes[name].data.foreach_get("value", a); return a
    def short(self, thick=.012, messy=.5, bald=0., grow=0., name="hair"):
        """Cheveux courts d'homme, plus ou moins longs, en bataille ou clairsemés."""
        V = self.V; c = self.c; m = self.scalp.copy()
        if bald: m *= 1 - smooth(c[2] + .035 - .05 * bald, c[2] + .095 - .05 * bald, V[:, 2]) * smooth(c[1] + .09, c[1] + .02, V[:, 1])
        m[self.ears] = 0
        t = thick * smooth(.3, 1., m) ** .8 * (1 + .35 * smooth(c[2], c[2] + .09, V[:, 2])) - .004 * (1 - smooth(.2, .5, m)) + .0008
        ob = self.shell(name, m, t, floor=.22); P = verts(ob); N = normals(ob); mm = self.attr(ob, "mask")
        pole = np.array([.012, c[1] + .055, self.b.top + .01]); fl, a, s = polar_flow(P, pole, (0, .25, 1))
        cl = fnoise(np.stack([np.cos(a) * 2.2, np.sin(a) * 2.2, s * 9], 1), 1.7, 3.) ; fi = fnoise(np.stack([np.cos(a) * 9, np.sin(a) * 9, s * 14], 1), 1.6, 8.)
        d = (cl * .009 * messy + fi * .0042 * (.5 + messy)) * smooth(.25, .8, mm) * (thick / .012) ** .5 + fi * .0016 * smooth(.6, .25, mm)
        P = P + N * d[:, None]; P[:, 2] -= np.abs(cl) * .006 * messy * smooth(c[2] + .06, c[2] - .02, P[:, 2]) * smooth(.1, .4, mm)
        set_verts(ob, P); flow_attr(ob, np.stack([np.cos(a) * 26, np.sin(a) * 26, s * 14], 1)); return [ob]
    def tied(self, bun=.036, bunz=.0, thick=.010, part=True, name="hair", low=False):
        """Cheveux tirés, raie au milieu, chignon."""
        V = self.V; c = self.c; m = np.clip(self.scalp * 1.15, 0, 1); m[self.ears] = 0
        t = thick * smooth(.3, 1., m) ** .8 + .0008 - .004 * (1 - smooth(.2, .5, m)); ob = self.shell(name, m, t, floor=.22)
        P = verts(ob); N = normals(ob); mm = self.attr(ob, "mask"); zb = c[2] + (.02 if not low else -.035) + bunz; back = P[(np.abs(P[:, 2] - zb) < .012) & (np.abs(P[:, 0]) < .03)][:, 1]
        bc = np.array([0, (back.max() if len(back) else c[1] + .07) - .004, zb])
        fl, a, s = polar_flow(P, bc, (0, -1, .35)); cl = fnoise(np.stack([np.cos(a) * 5, np.sin(a) * 5, s * 5], 1), 1.6, 1.); fi = fnoise(np.stack([np.cos(a) * 16, np.sin(a) * 16, s * 8], 1), 1.6, 5.)
        d = (cl * .0035 + fi * .0022) * smooth(.05, .5, mm)
        if part: d -= .005 * np.exp(-(P[:, 0] / .004) ** 2) * smooth(c[1] + .04, c[1] - .02, P[:, 1])
        d += .006 * np.exp(-((np.abs(P[:, 0]) - .05) / .025) ** 2) * smooth(c[1] + .04, c[1] - .04, P[:, 1]) * smooth(.1, .5, mm)
        set_verts(ob, P + N * d[:, None]); flow_attr(ob, np.stack([np.cos(a) * 26, np.sin(a) * 26, s * 12], 1))
        import bmesh
        bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=40, radius=1); s_ = bpy.context.object; s_.name = "bun"
        Q = verts(s_); r = 1 + .05 * np.sin(np.arctan2(Q[:, 0], Q[:, 2]) * 3 + np.arccos(np.clip(Q[:, 1], -1, 1)) * 7) + .04 * fnoise(Q, 2.)
        Q = Q * r[:, None] * np.array([1.12, .72, 1.0]) * bun + bc + [0, bun * .45, 0]; ang = np.arctan2(Q[:, 0] - bc[0], Q[:, 2] - bc[2])
        set_verts(s_, Q); s_.data.polygons.foreach_set("use_smooth", [True] * len(s_.data.polygons)); rr = np.linalg.norm((Q - bc)[:, [0, 2]], axis=1)
        flow_attr(s_, np.stack([rr * 700, Q[:, 1] * 260, ang * 1.2], 1)); return [ob, s_]
    def beard_mask(self, full=1., mous=1., side=1.):
        V = self.V; e = self.e; mo = self.b.mouth; ch = self.b.chin; x = np.abs(V[:, 0]); y, z = V[:, 1], V[:, 2]
        lz = V[self.lips]; lt, lb, lw = lz[:, 2].max(), lz[:, 2].min(), np.abs(lz[:, 0]).max(); lm = V[self.lips][:, 1].min()
        ear_y = V[self.ears][:, 1].min(); nose = e[2] - .047 * self.k
        # Ligne de joue : de la patte au coin de la moustache.
        t = np.clip((y - lm) / max(.01, ear_y - lm), 0, 1); line = (lt + .006) + (e[2] - .018 - lt) * smooth(.45, 1.05, t)
        body = smooth(line + .006, line - .010, z) * smooth(ch[2] - .035, ch[2] - .012, z + .22 * np.clip(y - ch[1] - .03, 0, .1)) * smooth(ear_y + .012, ear_y - .004, y)
        hole = smooth(.0, 1., 1.25 - np.hypot(x / (lw * 1.05), (z - (lt + lb) / 2) / ((lt - lb) * .62 + .004)))
        body = body * (1 - np.clip(hole * 2, 0, 1))
        dr = .011 * smooth(lw * .75, lw * 1.35, x); up = .006 * smooth(lw * .25, lw * 1.2, x)      # pointes tombantes, sous les joues
        m_ = smooth(lt - .001 - dr, lt + .003 - dr, z) * smooth(nose + .005 - up, nose - .001 - up, z) * smooth(lw * 1.5, lw * 1.2, x) * smooth(lm + .045, lm + .028, y)
        sb = smooth(ear_y - .028, ear_y - .016, y) * smooth(ear_y + .006, ear_y - .002, y) * smooth(e[2] - .05, e[2] - .035, z) * smooth(e[2] + .03, e[2] + .01, z)
        m = np.maximum(np.maximum(body * full, m_ * mous), sb * side); m[self.ears | self.lips] = 0
        return m * smooth(-1e-4, 1e-4, 1.) if False else np.clip(m, 0, 1)
    def beard(self, length=.02, full=1., mous=1., side=1., ragged=.5, name="beard"):
        m = self.beard_mask(full, mous, side); V = self.V; ch = self.b.chin
        t = smooth(.12, .9, m) * (.0022 + length * .32 + length * np.exp(-(V[:, 0] / .03) ** 2) * smooth(ch[2] + .02, ch[2] - .005, V[:, 2])) - .003 * (1 - smooth(.1, .4, m))
        ob = self.shell(name, m, t, sub=3, floor=.12); P = verts(ob); N = normals(ob); mm = self.attr(ob, "mask")
        f1 = fnoise(np.stack([P[:, 0] * 90, P[:, 1] * 90, P[:, 2] * 14], 1), 1., 2.); f2 = fnoise(np.stack([P[:, 0] * 260, P[:, 1] * 260, P[:, 2] * 30], 1), 1., 6.)
        P = P + N * ((f1 * .35 + f2 * .2) * (.0016 + length * .24) * smooth(.1, .6, mm))[:, None]
        P[:, 2] -= length * 1.1 * smooth(ch[2] + .015, ch[2] - .02, P[:, 2]) * mm * (.6 + ragged * f1) * np.exp(-(P[:, 0] / .045) ** 2)
        set_verts(ob, P); flow_attr(ob, np.stack([P[:, 0] * 420, P[:, 1] * 420, P[:, 2] * 45], 1)); return [ob]
    def paint(self, V, brow=1., stubble=0.):
        """Masques peints dans la peau : sourcils et barbe de trois jours (par sommet, maillage fin)."""
        e = self.e; r = .0141 * self.k; x = np.abs(V[:, 0]); u = (x - (e[0] - 1.15 * r)) / (3.1 * r)
        zc = e[2] + r * (1.42 + .55 * np.sin(np.clip(u, 0, 1) * 2.2) - .35 * u); th = r * (.40 - .24 * np.clip(u, 0, 1))
        b = smooth(1.25, .3, np.abs(V[:, 2] - zc) / th) * smooth(-.08, .06, u) * smooth(1.06, .8, u) * smooth(e[1] + .035, e[1] + .02, V[:, 1])
        return b * brow

def eyes(body):
    out = []
    for s in "lr":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=1); o = bpy.context.object; o.name = "eye_" + s
        Q = verts(o); Q = np.stack([Q[:, 0], -Q[:, 2], Q[:, 1]], 1); r = body.eye_r
        d = np.hypot(Q[:, 0], Q[:, 2]); bul = np.where((Q[:, 1] < 0) & (d < .5), .07 * (1 - (d / .5) ** 2), 0)
        val_attr(o, "iris", np.where(Q[:, 1] < 0, d, 2.)); flow_attr(o, Q)
        G = body.group["helper-%s-eye" % s]; c = (body.V[G].max(0) + body.V[G].min(0)) / 2
        P = Q * r * (1 + bul)[:, None] * 1.0 + c; set_verts(o, P); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); out.append(o)
    return out
