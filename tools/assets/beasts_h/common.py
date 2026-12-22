"""Chaîne commune : corps posé -> champ -> haute définition -> déplacements -> maillage de jeu -> cuisson -> GLB."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage
import mh, view, sculpt as S, bake as B
from sculpt import noise, fbm, ridge, ss, lerp, cells, Tube, Ball, Solid, Field, Lines, walk
OUT = mh.SP + "/dh"
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
KIT = ROOT + "/kit/beasts"
_t0 = time.time()
A_ = np.array


def log(*a):
    print("%6.1fs" % (time.time() - _t0), *a, flush=True)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.


_tex = {}


def photo(kind):
    """Peau photographiée CC0 (MakeHuman) aplanie : couleur relative à sa moyenne, sans tétons ni nombril."""
    if kind in _tex:
        return _tex[kind]
    from PIL import Image
    p = {"f": "of/old_eurasian_female_diffuse.png", "m": "om/old_eurasian_male_diffuse.png"}[kind]
    a = np.asarray(Image.open(OUT + "/skins/" + p).convert("RGB")).astype(np.float32) / 255
    n = a.shape[0]
    for x, y, r in ((.324, .302, .028), (.438, .302, .028), (.381, .435, .02), (.381, .575, .06)):
        cx, cy, q = int(x * n), int(y * n), int(r * n)
        Y, X = np.mgrid[cy - q:cy + q, cx - q:cx + q]
        w = np.clip(1.4 - np.hypot(X - cx, Y - cy) / q * 1.4, 0, 1)[..., None]
        src = a[cy - q + int(.075 * n):cy + q + int(.075 * n), cx - q + int(.02 * n):cx + q + int(.02 * n)]
        a[cy - q:cy + q, cx - q:cx + q] = a[cy - q:cy + q, cx - q:cx + q] * (1 - w) + src * w
    _tex[kind] = a
    return a


def sample(tex, uv):
    n = tex.shape[0]
    c = [np.clip((1 - uv[:, 1]) * n - .5, 0, n - 1), np.clip(uv[:, 0] * n - .5, 0, n - 1)]
    return np.stack([ndimage.map_coordinates(tex[..., k], c, order=1, mode="nearest") for k in range(3)], 1)


class Flesh:
    """Corps MakeHuman posé, subdivisé, interrogeable en tout point : os dominant, uv photo, groupes."""
    def __init__(self, h, lv=3, drop=()):
        self.h = h
        V, F, uv = S.subdiv(h.pv, h.f, h.vt, h.ft, lv)
        self.V, self.F, self.uv = V, F, uv
        self.N = S.normals(V, F)
        self.tree = cKDTree(V)
        d, i = cKDTree(h.pv).query(V, k=3, workers=S.WK)
        w = 1 / (d + 1e-4) ** 2
        w /= w.sum(1, keepdims=True)
        self.ci, self.cw = i, w
        self.dropm = self.group(drop) if drop else np.zeros(len(V))

    def dense(self, step=.007):
        """Échantillons resserrés là où la pose a étiré les mailles : positions, normales, sommet d'origine."""
        V, F, N = self.V, self.F, self.N
        q = V[F]
        e = np.maximum(np.linalg.norm(q[:, 1] - q[:, 0], axis=1), np.linalg.norm(q[:, 2] - q[:, 3], axis=1))
        g = np.maximum(np.linalg.norm(q[:, 3] - q[:, 0], axis=1), np.linalg.norm(q[:, 2] - q[:, 1], axis=1))
        nu, nv = np.clip(np.ceil(e / step), 1, 12).astype(int), np.clip(np.ceil(g / step), 1, 12).astype(int)
        P, M, I = [V], [N], [np.arange(len(V))]
        for a, b in {(x, y) for x, y in zip(nu, nv) if x * y > 1}:
            m = (nu == a) & (nv == b)
            for i in range(a + 1):
                for j in range(b + 1):
                    if i in (0, a) and j in (0, b):
                        continue
                    u, w = i / a, j / b
                    k = [(1 - u) * (1 - w), u * (1 - w), u * w, (1 - u) * w]
                    P.append(sum(q[m][:, c] * k[c] for c in range(4)))
                    M.append(sum(N[F[m][:, c]] * k[c] for c in range(4)))
                    I.append(F[m][:, int(np.argmax(k))])
        M = np.vstack(M)
        return np.vstack(P), M / np.maximum(np.linalg.norm(M, axis=1, keepdims=True), 1e-9), np.concatenate(I)

    def group(self, names):
        """Influence (0..1) d'un ensemble d'os (préfixes) sur chaque sommet dense."""
        ok = lambda b: any(b == n or (n.endswith("*") and b.startswith(n[:-1])) for n in names)
        k = [self.h.ix[b] for b in self.h.order if ok(b)]
        w = self.h.W[:, k].sum(1)
        return (w[self.ci] * self.cw).sum(1)

    def near(self, P):
        return self.tree.query(P, workers=S.WK)

    def solid(self, grow=0.):
        P, N, I = self.dense()
        m = self.dropm

        def g(Q, i):
            i = I[i]
            r = grow(Q, i) if callable(grow) else grow
            return r - ss(.35, .65, m[i]) * .4 if m.any() else r
        return Solid(P, N, g)

    def surf(self, p, d, r=.02):
        """Point de peau vu depuis p dans la direction d (le plus loin dans un cylindre fin)."""
        d = np.array(d, float)
        d /= np.linalg.norm(d)
        q = self.V - np.array(p)
        t = q @ d
        e = np.linalg.norm(q - t[:, None] * d, axis=1)
        ok = (e < r) & (t > 0) & (self.dropm < .5)
        if not ok.any():
            return np.array(p) + d * .05
        # premier paquet rencontré depuis l'intérieur
        ts = np.sort(t[ok])
        g = np.nonzero(np.diff(ts) > .03)[0]
        return np.array(p) + d * (ts[g[0]] if len(g) else ts[-1])

    def skin(self, P, kind):
        d, i = self.tree.query(P, k=3, workers=S.WK)
        u = self.uv[i]
        far = np.abs(u - u[:, :1]).max(2) > .02
        w = 1 / (d + 3e-4) ** 2 * ~far
        w /= w.sum(1, keepdims=True)
        return sample(photo(kind), (u * w[..., None]).sum(1))


def frame(a, b, up=(0, 1, 0)):
    ax = (b - a) / np.linalg.norm(b - a)
    u = np.array(up, float) - ax * np.dot(up, ax)
    if np.linalg.norm(u) < 1e-3:
        u = np.cross(ax, [1, 0, 0])
    u /= np.linalg.norm(u)
    return ax, u, np.cross(ax, u)


def limbc(P, a, b, up=(0, 1, 0)):
    """Coordonnées de membre : abscisse 0..1, distance à l'axe, angle."""
    a, b = np.array(a, float), np.array(b, float)
    ax, u, w = frame(a, b, up)
    q = P - a
    t = q @ ax / np.linalg.norm(b - a)
    x, y = q @ u, q @ w
    return t, np.hypot(x, y), np.arctan2(y, x)


def sinew(P, a, b, n=6, amp=.004, o=0, seg=.28):
    """Tendons tirés le long d'un membre : crêtes longitudinales irrégulières."""
    t, r, ph = limbc(P, a, b)
    L = np.linalg.norm(np.array(b) - np.array(a))
    q = np.stack([np.cos(ph) * .12, np.sin(ph) * .12, t * L * .25], 1)
    x = ph * n / 2 + 2.2 * noise(q, .16, o) + 1.3 * t
    w = np.abs(np.sin(x)) ** .7
    m = ss(-.02, .08, t) * ss(1.02, .92, t)
    return -(1 - w) * amp * m * (1 + .6 * noise(q, .1, o + 3))


class Build:
    """Rassemble tout ce qu'il faut pour un être ; chaque script remplit les étapes."""
    def __init__(self, name):
        self.name = name
        self.F = Field()
        self.spikes = []      # (v, f, nom de matière) petites pièces basse définition

    def mesh(self, h=.005):
        self.V, self.Q = S.nets(self.F, h)
        self.M = S.lap(self.Q, len(self.V))
        self.V = S.smooth(self.V, self.M, 3)
        self.N = S.normals(self.V, self.Q)
        log("haute définition", len(self.V), "sommets")
        return self.V, self.N

    def grp(self, *names, blur=4):
        """Influence d'un groupe d'os du corps MakeHuman, sur la haute définition (voisinage calculé une fois)."""
        if not hasattr(self, "_ni"):
            self._ni = self.fl.near(self.V)[1]
        return S.blur(np.asarray(self.fl.group(names), np.float32)[self._ni], self.M, blur)

    def push(self, d, sm=0):
        d = np.asarray(d, float)
        if sm:
            d = S.blur(d, self.M, sm)
        self.V = self.V + self.N * d[:, None]
        self.N = S.normals(self.V, self.Q)
        return self

    def curv(self, n=10):
        """Creux < 0 < bosses, normalisé."""
        sm = self.V
        for _ in range(n):
            sm = .4 * sm + .6 * (self.M @ sm)
        c = ((self.V - sm) * self.N).sum(1)
        return np.clip(c / (np.percentile(np.abs(c), 95) + 1e-9), -1.5, 1.5)

    def preview(self, col=None, views=None, res=480, samples=8, tag="hi", extra=(), dec=None):
        its = [(self.V, self.Q, col)]
        its += [(v, f, np.tile(c, (len(v), 1))) for v, f, c in self.spikes_col()]
        its += list(extra)
        view.render(its, OUT + "/%s_%s" % (self.name, tag), views, res=res, samples=samples)
        log("aperçu", tag)

    def spikes_col(self):
        c = {"dent": rgb("cdbf98"), "griffe": rgb("5a4c3c"), "os": rgb("c9bda0"), "epine": rgb("2a2422")}
        return [(v, f, c.get(k, rgb("888888"))) for v, f, k in self.spikes]

    def low(self, count, keep=None, dens=None, calm=25):
        v, f = B.decimate(self.V, self.Q, count, keep)
        log("décimé")
        self.nbody = len(v)
        # Normales calmes (relief effacé) pour découper des pièces larges.
        c = self.V
        for _ in range(calm):
            c = .4 * c + .6 * (self.M @ c)
        cn = S.normals(c, self.Q)
        d, i = cKDTree(self.V).query(v, k=6, workers=S.WK)
        sn = cn[i].sum(1)
        sn /= np.maximum(np.linalg.norm(sn, axis=1, keepdims=True), 1e-9)
        self.kind = np.full(len(v), -1)
        if self.spikes:
            v, f = B.merge([(v, f)] + [(a, b) for a, b, _ in self.spikes])
            self.kind = np.concatenate([self.kind] + [np.full(len(a), i) for i, (a, b, _) in enumerate(self.spikes)])
        self.lv, self.lf = v, f
        np.savez(OUT + "/%s_low.npz" % self.name, v=v, f=f, sn=sn, kind=self.kind, nbody=self.nbody)
        fd = np.ones(len(f)) if dens is None else dens(v)[f].mean(1).astype(float)
        fd[self.kind[f[:, 0]] >= 0] = 1.1
        uv, ni = B.unwrap(v, f, fd, self.nbody, self.kind, self.spikes, sn)
        self.lo = B.Low(v, f, uv)
        log("maillage de jeu", len(f), "triangles,", ni, "îlots,", len(self.lo.v), "sommets")

    def bake(self, attrs, paint, detail, occ, res=1024, ao_gain=1., bump=1.):
        """attrs : tableau (n, k) sur la haute définition ; on y ajoute ao et numéro de pièce."""
        ao = occ.at(self.V, self.N, gain=ao_gain)
        hv, hn = [self.V], [self.N]
        A = [np.concatenate([attrs, ao[:, None], np.zeros((len(self.V), 2))], 1)]
        names = sorted(set(k for _, _, k in self.spikes))
        for v, f, k in self.spikes:
            p, n = B.dense(v, f)
            a = np.zeros((len(p), attrs.shape[1] + 3))
            a[:, -3] = occ.at(p, n, gain=ao_gain) if False else 1
            a[:, -2] = names.index(k) + 1
            base = v[0]
            a[:, -1] = np.linalg.norm(p - base, axis=1) / max(np.linalg.norm(v[-1] - base), 1e-6)
            hv.append(p), hn.append(n), A.append(a)
        if self.spikes:
            p = np.vstack(hv[1:])
            a = occ.at(p, np.vstack(hn[1:]), gain=ao_gain)
            i = 0
            for x in A[1:]:
                x[:, -3] = a[i:i + len(x)]
                i += len(x)
        self.names = names
        D, Nn, O, use = B.bake(self.lo, np.vstack(hv), np.vstack(hn), np.vstack(A), paint, detail, res, bump=bump)
        log("cuisson %d, atlas rempli à %.0f %%" % (res, use * 100))
        os.makedirs(KIT, exist_ok=True)
        for k, im in (("diff", D), ("nor", Nn), ("orm", O)):
            B.save(KIT + "/%s_%s.png" % (self.name, k), im)
        self.D = D

    def export(self, rig, soft=.55, it=3, fix=None, extra=()):
        rig.finish()
        fx = np.full(len(self.lv), -1)
        if fix is not None:
            fx = fix(self.lv, self.kind)
        j, w = rig.weights(self.lv, self.lf, soft, it, fx)
        s = self.lo.src
        m = dict(v=self.lo.v, n=self.lo.n, t=np.concatenate([self.lo.t, self.lo.s[:, None]], 1), uv=self.lo.uv, f=self.lo.f, j=j[s], w=w[s])
        B.glb(KIT + "/%s.glb" % self.name, rig, [("Corps", m)] + list(extra))
        log("GLB écrit :", KIT + "/%s.glb" % self.name, len(rig.names), "os")

    def shot(self, views, res=560, samples=10, tag="lo", extra=()):
        """Aperçu du maillage de jeu avec sa couleur cuite."""
        t = self.D
        n = t.shape[0]
        u = self.lo.uv
        c = t[np.clip((u[:, 1] * n).astype(int), 0, n - 1), np.clip((u[:, 0] * n).astype(int), 0, n - 1)] ** 2.2
        view.render([(self.lo.v, self.lo.f, c)] + list(extra), OUT + "/%s_%s" % (self.name, tag), views, res=res, samples=samples)
