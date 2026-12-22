"""Corps MakeHuman (CC0) en numpy pur : maillage de base, cibles, squelette « default », pose par directions d'os.
Repère du jeu : 1 unité = 1 m, Y vers le haut, l'être regarde vers -Z."""
import os, json, gzip, functools
import numpy as np

SP = os.environ.get("SCRATCH", "/tmp/claude-0/s/406207233336/scratchpad")
DATA = SP + "/mh/mpfb2/src/mpfb/data"


@functools.lru_cache(None)
def base():
    v, vt, f, ft, grp = [], [], [], [], ""
    for l in open(DATA + "/3dobjs/base.obj"):
        if l.startswith("v "):
            v.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("vt "):
            vt.append([float(x) for x in l.split()[1:3]])
        elif l.startswith("g "):
            grp = l.split()[1]
        elif l.startswith("f ") and grp == "body":
            c = [x.split("/") for x in l.split()[1:]]
            f.append([int(x[0]) - 1 for x in c])
            ft.append([int(x[1]) - 1 for x in c])
    return np.array(v), np.array(vt), np.array(f), np.array(ft)


@functools.lru_cache(4096)
def target(path):
    p = DATA + "/targets/" + path + ".target.gz"
    idx, d = [], []
    for l in gzip.open(p, "rt"):
        if l.startswith("#") or not l.strip():
            continue
        c = l.split()
        idx.append(int(c[0]))
        d.append([float(x) for x in c[1:4]])
    return np.array(idx, int), np.array(d).reshape(-1, 3)


def _split(x, names):
    """Poids de deux paliers voisins pour un réglage 0..1 (0,5 = milieu)."""
    if x < .5:
        return {names[0]: 1 - 2 * x, names[1]: 2 * x}
    return {names[1]: 2 - 2 * x, names[2]: 2 * x - 1}


class Human:
    def __init__(self, gender=0., age=.5, muscle=.5, weight=.5, height=.5, targets=None, race="caucasian", scale=1.):
        """age : 0,5 jeune adulte, 1 vieillard (jamais moins : adultes seulement)."""
        v, self.vt, self.f, self.ft = base()
        v = v.copy()
        g = {"female": 1 - gender, "male": gender}
        a = {"young": 1 - (age - .5) * 2, "old": (age - .5) * 2}
        m = _split(muscle, ["minmuscle", "averagemuscle", "maxmuscle"])
        w = _split(weight, ["minweight", "averageweight", "maxweight"])
        h = {"minheight": max(0, 1 - 2 * height), "maxheight": max(0, 2 * height - 1)}

        def add(path, k):
            if abs(k) < 1e-4:
                return
            i, d = target(path)
            np.add.at(v, i, d * k)
        for gn, gk in g.items():
            for an, ak in a.items():
                add(f"macrodetails/{race}-{gn}-{an}", gk * ak)
                for mn, mk in m.items():
                    for wn, wk in w.items():
                        k = gk * ak * mk * wk
                        if k < 1e-4:
                            continue
                        add(f"macrodetails/universal-{gn}-{an}-{mn}-{wn}", k)
                        for hn, hk in h.items():
                            p = f"macrodetails/height/{gn}-{an}-{mn}-{wn}-{hn}"
                            if os.path.exists(DATA + "/targets/" + p + ".target.gz"):
                                add(p, k * hk)
        for p, k in (targets or {}).items():
            add(p, k)
        self.raw = v
        self.v = self._axes(v[:13380])
        low = self.v[:, 1].min()
        self.low = low
        self.v[:, 1] -= low
        self._bones()
        self.scale = scale
        if scale != 1:
            self.v *= scale
            self.head = {k: x * scale for k, x in self.head.items()}
            self.tail = {k: x * scale for k, x in self.tail.items()}

    @staticmethod
    def _axes(v):
        return np.stack([-v[:, 0], v[:, 1], -v[:, 2]], 1) * .1

    def _bones(self):
        r = json.load(open(DATA + "/rigs/standard/rig.default.json"))
        b = r["bones"] if "bones" in r else r
        g = json.load(open(DATA + "/mesh_metadata/basemesh_vertex_groups.json"))
        allv = self._axes(self.raw)
        allv[:, 1] -= self.low

        def loc(d):
            s = d["strategy"]
            if s == "CUBE":
                rg = g[d["cube_name"]]
                ids = np.concatenate([np.arange(x[0], x[1] + 1) for x in rg])
                return allv[ids].mean(0)
            if s == "VERTEX":
                return allv[d["vertex_index"]]
            if s == "MEAN":
                return allv[d["vertex_indices"]].mean(0)
            raise ValueError(s)
        self.head = {k: loc(x["head"]) for k, x in b.items()}
        self.tail = {k: loc(x["tail"]) for k, x in b.items()}
        self.parent = {k: (x["parent"] or None) for k, x in b.items()}
        order, done = [], set()
        while len(order) < len(b):
            for k in b:
                if k not in done and (self.parent[k] is None or self.parent[k] in done):
                    order.append(k)
                    done.add(k)
        self.order = order
        self.ix = {k: i for i, k in enumerate(order)}
        w = json.load(open(DATA + "/rigs/standard/weights.default.json"))["weights"]
        W = np.zeros((13380, len(order)), np.float32)
        for k, l in w.items():
            if k in self.ix:
                for i, x in l:
                    if i < 13380:
                        W[i, self.ix[k]] = x
        s = W.sum(1, keepdims=True)
        W[s[:, 0] < 1e-6, self.ix["head"]] = 1
        self.W = W / np.maximum(W.sum(1, keepdims=True), 1e-6)

    def pose(self, aim=None, rot=None, stretch=None, thick=None, twist=None, root=None, root_rot=None):
        """aim : direction monde d'un os (arc le plus court) ; rot : rotation (axe-angle, degrés) ajoutée, repère monde,
        héritée ; stretch : longueur ; thick : épaisseur (non hérités). Rend les sommets posés et les têtes d'os."""
        aim, rot, stretch, thick, twist = aim or {}, rot or {}, stretch or {}, thick or {}, twist or {}
        R, H, T = {}, {}, {}
        out = np.zeros_like(self.v)
        for k in self.order:
            p = self.parent[k]
            h = self.head[k]
            d = self.tail[k] - h
            L = np.linalg.norm(d)
            d = d / max(L, 1e-9)
            if p is None:
                Rp = np.eye(3) if root_rot is None else axis(root_rot)
                hp = h.copy() if root is None else np.array(root, float)
            else:
                Rp = R[p]
                hp = T[p](h[None])[0]
            Rk = Rp
            if k in rot:
                Rk = axis(rot[k]) @ Rk
            if k in aim:
                t = np.array(aim[k], float)
                t /= np.linalg.norm(t)
                Rk = arc(Rk @ d, t) @ Rk
            if k in twist:
                a = Rk @ d
                Rk = axis(a * twist[k]) @ Rk
            s, th = stretch.get(k, 1.), thick.get(k, 1.)
            S = np.eye(3) * th + np.outer(d, d) * (s - th)
            M = Rk @ S
            # Les enfants suivent la longueur, pas l'épaisseur.
            Mc = Rk @ (np.eye(3) + np.outer(d, d) * (s - 1))
            R[k], H[k] = Rk, hp
            T[k] = (lambda M, h, hp: lambda x: (x - h) @ M.T + hp)(Mc, h, hp)
            w = self.W[:, self.ix[k]:self.ix[k] + 1]
            m = w[:, 0] > 0
            out[m] += w[m] * ((self.v[m] - h) @ M.T + hp)
        self.pv, self.pH, self.pR, self.pth = out, H, R, thick
        self.pT = {k: T[k](self.tail[k][None])[0] for k in self.order}
        return out


def axis(r):
    r = np.radians(np.array(r, float))
    a = np.linalg.norm(r)
    if a < 1e-9:
        return np.eye(3)
    x, y, z = r / a
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def arc(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    c = np.dot(a, b)
    if c > .999999:
        return np.eye(3)
    if c < -.9999:
        o = np.cross(a, [1, 0, 0])
        if np.linalg.norm(o) < .1:
            o = np.cross(a, [0, 0, 1])
        o /= np.linalg.norm(o)
        return 2 * np.outer(o, o) - np.eye(3)
    v = np.cross(a, b)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


ARM = [["upperarm01", "upperarm02"], ["lowerarm01", "lowerarm02"]]
LEG = [["upperleg01", "upperleg02"], ["lowerleg01", "lowerleg02"]]


class Pose:
    """Pose par étapes : on règle l'échine, on lit les épaules, puis on tend les membres vers des points."""
    def __init__(self, h, **root):
        self.h = h
        self.a, self.r, self.s, self.t, self.w = {}, {}, {}, {}, {}
        self.root = root

    def go(self):
        return self.h.pose(self.a, self.r, self.s, self.t, self.w, **self.root)

    def limb(self, side, groups, pts, thick=(1, 1), twist=(0, 0)):
        self.go()
        p = self.h.pH[groups[0][0] + side]
        for g, q, th, tw in zip(groups, pts, thick, twist):
            q = np.array(q, float)
            L0 = sum(np.linalg.norm(self.h.tail[b + side] - self.h.head[b + side]) for b in g)
            d = q - p
            for i, b in enumerate(g):
                self.a[b + side] = d
                self.s[b + side] = np.linalg.norm(d) / L0
                self.t[b + side] = th
                if tw and i == 0:
                    self.w[b + side] = tw
            p = q
        return self

    def fingers(self, side, dirs, curl=(0, -.35, -.5), stretch=1., thick=1., spread_meta=.6, palm=None, down=(0, -1, 0)):
        """dirs : direction (monde) de chaque doigt 1..5 ; curl : part ajoutée vers « down » par phalange."""
        dn = np.array(down, float)
        for i, d in enumerate(dirs):
            d = np.array(d, float) / np.linalg.norm(d)
            if i > 0:
                m = "metacarpal%d%s" % (i, side)
                b = np.array(palm if palm is not None else d, float)
                self.a[m] = b * (1 - spread_meta) + d * spread_meta
            for j in range(3):
                n = "finger%d-%d%s" % (i + 1, j + 1, side)
                self.a[n] = d + dn * curl[j]
                self.s[n] = stretch
                self.t[n] = thick
        return self


def mx(p):
    return [-p[0], p[1], p[2]]
