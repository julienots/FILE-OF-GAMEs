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

    def low(self, count, keep=None, dens=None, calm=25, cap=None):
        v, f = B.decimate(self.V, self.Q, count, keep, cap)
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

    def export(self, rig, soft=.55, it=3, fix=None, extra=(), mhmap=None, tag=None, scale=1.):
        """fix(v, pièce) -> os forcé ; mhmap : os MakeHuman (préfixe) -> os du jeu, poids d'origine près du corps ; tag : type de dent -> os."""
        rig.finish()
        fx = np.full(len(self.lv), -1)
        if fix is not None:
            fx = fix(self.lv, self.kind)
        for i, (_, _, k) in enumerate(self.spikes):
            if tag and i in tag:
                fx[self.kind == i] = rig.names.index(tag[i])
        j, w = rig.weights(self.lv, self.lf, soft, it, fx)
        if mhmap:
            W = np.zeros((len(self.lv), len(rig.names)))
            np.put_along_axis(W, j, w, 1)
            G = np.zeros((len(self.h.order), len(rig.names)), np.float32)
            for k, b in enumerate(self.h.order):
                for p, t in mhmap:
                    if b == p or (p.endswith("*") and b.startswith(p[:-1])):
                        G[k, rig.names.index(t)] = 1
                        break
            C = self.h.W @ G
            d, i = self.fl.tree.query(self.lv, workers=S.WK)
            D = (C[self.fl.ci[i]] * self.fl.cw[i][..., None]).sum(1)
            t = D.sum(1)
            m = (ss(.045, .02, d) * (t > .5) * (fx < 0))[:, None]
            W = W * (1 - m) + D / np.maximum(t, 1e-6)[:, None] * m
            M = S.lap(self.lf, len(self.lv))
            for _ in range(1):
                W = np.where(fx[:, None] >= 0, W, .6 * W + .4 * (M @ W))
            j, w = B.top4(W)
        s = self.lo.src
        m = dict(v=self.lo.v, n=self.lo.n, t=np.concatenate([self.lo.t, self.lo.s[:, None]], 1), uv=self.lo.uv, f=self.lo.f, j=j[s], w=w[s])
        if scale != 1:
            m["v"] = m["v"] * scale
            rig.pos = [q * scale for q in rig.pos]
            for _, e in extra:
                e["v"] = e["v"] * scale
        B.glb(KIT + "/%s.glb" % self.name, rig, [("Corps", m)] + list(extra))
        log("GLB écrit :", KIT + "/%s.glb" % self.name, len(rig.names), "os")

    def shot(self, views, res=560, samples=10, tag="lo", extra=()):
        """Aperçu du maillage de jeu avec sa couleur cuite."""
        t = self.D
        n = t.shape[0]
        u = self.lo.uv
        c = t[np.clip((u[:, 1] * n).astype(int), 0, n - 1), np.clip((u[:, 0] * n).astype(int), 0, n - 1)] ** 2.2
        view.render([(self.lo.v, self.lo.f, c)] + list(extra), OUT + "/%s_%s" % (self.name, tag), views, res=res, samples=samples)


def flesh_paint(b, base="a89e8f", kind="m", tones=(), joints=(), dirt=.55, cloth="24232a", mould="4a4136", raw=("3a1113", "74362f"), rough=.52,
                vein="3f4760", vk=.75, bone="c9bda0", post=None, scale=1., dirtc="2a211b", dr=.9):
    """Peinture de cadavre au texel. Colonnes d'attributs : 0 veine, 1 étoffe, 2 courbure, 3 chair à vif, 4 os ; puis ao, pièce, abscisse."""
    k = scale
    tones = tones or (("8b8f8a", .45, .55, -.2, .6), ("6d5560", .22, .60, .05, .55), ("a08e62", .16, .35, .15, .6))

    def detail(P, A):
        tr, raw_ = A[:, 1], A[:, 3]
        d, i = cells(P, .010 * k, 1)
        crack = np.minimum(d[:, 1] - d[:, 0], .25) / .25
        sk = crack * .00045 + ridge(P, .035 * k, 3, 2) * -.0011 + fbm(P, .012 * k, 2, 3) * .0006
        wv = (np.sin(P[:, 0] * 2100 / k + P[:, 2] * 900 / k) + np.sin(P[:, 1] * 2100 / k)) * .00018 + ridge(P * [1, .35, 1], .05 * k, 2, 7) * .003
        rw = ridge(P, .018 * k, 3, 15) * .0022 + fbm(P, .03 * k, 3, 16) * .0016
        return (lerp(lerp(sk, rw, raw_), wv, tr)) * k

    def col(P, N, A, h):
        ve, tr, cv, ins, os_ = A[:, :5].T
        ao, knd, t = A[:, -3:].T
        ph = b.fl.skin(P, kind) if hasattr(b, "fl") else np.ones((len(P), 3))
        lum = (ph / ph.mean(0)).clip(.55, 1.5)
        c = rgb(base) * lum ** .9
        for i, (h_, s_, a_, lo_, hi_) in enumerate(tones):
            c = lerp(c, rgb(h_), a_ * ss(lo_, hi_, fbm(P, s_ * k, 4, 1 + i)))
        c = lerp(c, rgb("5b4452"), .45 * ss(.55, .85, ridge(P, .055 * k, 3, 4)))
        c = lerp(c, rgb(vein), vk * ss(.25, .9, ve))
        for q, r in joints:
            d = np.linalg.norm(P - q, axis=1)
            c = lerp(c, rgb("7a3f3c"), .55 * ss(r, r * .25, d + .05 * k * noise(P, .05 * k, 5)))
        c = lerp(c, c * [.46, .38, .38], ss(0, -1.1, cv) * .80)
        c = lerp(c, np.minimum(c * 1.25, 1), ss(.25, 1.2, cv) * .5)
        dt = ss(dirt, .0, P[:, 1] + dirt * .4 * fbm(P, .12 * k, 3, 6)) * dr if dirt else np.zeros(len(P))
        run = ss(.30, .75, fbm(P * [1, .12, 1], .035 * k, 3, 8) + .25 * ss(0, -.6, cv))
        c = lerp(c, rgb("3a2420"), run * .5)
        ro = rough + .12 * noise(P, .03 * k, 9) - .10 * ss(.2, .8, ve)
        fl = lerp(np.tile(rgb(raw[0]), (len(P), 1)), rgb(raw[1]), ss(-.3, .5, fbm(P, .035 * k, 4, 10)))
        fl = lerp(fl, rgb("2b0609"), ss(.45, .9, ridge(P, .03 * k, 3, 11)) * .7)
        c = lerp(c, fl, ins)
        ro = lerp(ro, .24 + .1 * noise(P, .01 * k, 4), ins)
        # Liseré de croûte autour des plaies.
        c = lerp(c, rgb("2a0c0b"), .8 * ss(.0, .35, ins) * ss(.75, .4, ins))
        bn = lerp(np.tile(rgb(bone), (len(P), 1)), rgb("6b4a30"), ss(-.1, .6, fbm(P, .05 * k, 3, 17)) * .8)
        c = lerp(c, bn * lerp(np.ones((len(P), 3)), A_([.5, .4, .35]), ss(0, -.8, cv)), os_)
        ro = lerp(ro, .5, os_)
        fb = rgb(cloth) * (.8 + .5 * fbm(P, .06 * k, 4, 12)[:, None])
        fb = lerp(fb, rgb(mould), .5 * ss(.1, .6, fbm(P, .10 * k, 4, 13)))
        fb = lerp(fb, fb * .5, ss(0, -1., cv) * .7)
        c = lerp(c, fb, tr)
        ro = lerp(ro, .93, tr)
        c = lerp(c, rgb(dirtc), dt * (.55 + .45 * ss(.3, -.3, noise(P, .02 * k, 7))))
        ro = lerp(ro, .85, dt * .7)
        gl = np.zeros(len(P))
        if post:
            c, ro, gl, ao = post(P, N, A, c, ro, gl, ao)
        for i, n in enumerate(b.names):
            m = np.abs(knd - i - 1) < .5
            if n == "dent":
                q = lerp(np.tile(rgb("4a2c1a"), (len(P), 1)), rgb("cbbb93"), ss(.0, .38, t)) * (.85 + .3 * noise(P, .006 * k, 3)[:, None])
                c[m], ro[m], gl[m] = q[m], .3, 0
            if n == "griffe":
                q = lerp(np.tile(rgb("6b5a44"), (len(P), 1)), rgb("1d1613"), ss(.2, .9, t))
                c[m], ro[m], gl[m] = q[m], .42, 0
            if n == "epine":
                q = lerp(np.tile(rgb("2b2320"), (len(P), 1)), rgb("6d5a48"), ss(.5, 1., t))
                c[m], ro[m], gl[m] = q[m], .4, 0
        return c * (.55 + .45 * ao[:, None]), ro, gl, ao
    return detail, col


def mask_lines(b, L, wide=1.3, far=.05):
    d, r, _ = L.near(b.V, far)
    return np.exp(-(d / np.maximum(r, 1e-4) / wide) ** 2) * (d < 1)


# --- anatomie poussée, commune aux corps MakeHuman -------------------------------------------------------
class Spine:
    def __init__(self, b, pts, up=(0, 1, 0), step=.01):
        self.c, _ = S.curve(pts, step)
        tg = np.gradient(self.c, axis=0)
        self.tg = tg / np.linalg.norm(tg, axis=1, keepdims=True)
        self.L = np.cumsum(np.r_[0, np.linalg.norm(np.diff(self.c, axis=0), axis=1)])
        self.up, self.b = np.array(up, float), b
        self.tree = cKDTree(self.c)

    def at(self, t):
        k = int(np.clip(t, 0, .999) * len(self.c))
        n = np.cross(self.tg[k], [1, 0, 0])
        n *= np.sign(n @ self.up) or 1
        return self.c[k], n

    def knobs(self, F, t0=.03, t1=1., gap=.07, r=1., side=1, k=.026):
        """Vertèbres : side=1 côté dos (up)."""
        for s in np.arange(t0 * self.L[-1], t1 * self.L[-1], gap):
            c, n = self.at(s / self.L[-1])
            q = self.b.fl.surf(c, n * side, .025)
            F.add(Ball(q + n * side * .004, np.array([.017, .021, .026]) * r), k)

    def coord(self, V):
        """abscisse 0..1, écart latéral, hauteur dorsale (+) / ventrale (-)"""
        _, k = self.tree.query(V, workers=S.WK)
        n = np.cross(self.tg[k], [1, 0, 0])
        n *= np.sign(n @ self.up)[:, None]
        return self.L[k] / self.L[-1], np.abs(V[:, 0] - self.c[k, 0]), ((V - self.c[k]) * n).sum(1)

    def ribs(self, tors, t0, t1, amp=.016, gap=.062, slant=.55, belly=.035, b0=.06):
        t, lat, dv = self.coord(self.b.V)
        L = self.L[-1]
        under = ss(.02, -.05, dv)
        r = .5 + .5 * np.cos((t * L - lat * slant - under * .05) * 2 * np.pi / gap + .5 * noise(self.b.V, .2, 3))
        m = tors * ss(.045, .075, lat) * ss(t0, t0 + .1, t) * ss(t1, t1 - .1, t)
        self.b.push(m * (r ** 1.4 * amp - amp * .7))
        if belly:
            self.b.push(-tors * ss(t0 + .1, t0 - .02, t) * ss(b0, b0 + .1, t) * under * belly, 6)


SIDES = ((".R", 1, "D"), (".L", -1, "G"))
SEGS = (("upperarm01", "lowerarm01", 6, .008), ("lowerarm01", "wrist", 7, .008), ("upperleg01", "lowerleg01", 7, .010), ("lowerleg01", "foot", 6, .009))


def sinews(b, k=1., segs=SEGS):
    H = b.h.pH
    e = np.zeros(len(b.V))
    for s, x, _ in SIDES:
        for i, (p, q, n, am) in enumerate(segs):
            e += b.grp(p + s, p.replace("01", "02") + s) * sinew(b.V, H[p + s], H[q + s], n, am * k, i + 1 + (x < 0) * 7)
    b.push(e, 1)
    tl = Lines()
    for s, x, _ in SIDES:
        for i in range(1, 5):
            up = b.handup if hasattr(b, "handup") else (0, 1, .1)
            tl.add([b.fl.surf(H["wrist" + s] * .7 + H["finger%d-1%s" % (i + 1, s)] * .3, up, .015), b.fl.surf(H["finger%d-1%s" % (i + 1, s)], up, .012)], .006)
    d, r, _ = tl.near(b.V)
    b.push(b.grp("wrist*", "metacarpal*", "finger*") * np.exp(-(d / .006) ** 2) * .005)


def veins(b, spec, seed=3, r=.005, push=.0028):
    """spec : [(point, direction, longueur, nombre, dispersion)] ; rend les lignes et creuse le relief."""
    rng = np.random.default_rng(seed)
    tree = cKDTree(b.V)
    vl = Lines()
    for p, d, L, n, sp in spec:
        for i in range(n):
            walk(b.V, b.N, tree, np.array(p) + rng.normal(size=3) * sp, np.array(d, float) + rng.normal(size=3) * .25, L * rng.uniform(.6, 1.1), rng,
                 .010 if r < .01 else r * 2, .6, r, .11, vl)
    b.vl = vl
    b.push(mask_lines(b, vl, 1.1) * push)
    log("veines")
    return vl


def limb_veins(b, n=(3, 4, 3, 4)):
    H = b.h.pH
    o = []
    for s, _, _ in SIDES:
        for (p, q, _, _), m in zip(SEGS, n):
            a, z = H[p + s], H[q + s]
            for i in range(m):
                o.append((a + (z - a) * (.05 + .4 * i / max(m, 1)), z - a, .7 * np.linalg.norm(z - a) + .15, 1, .05))
    return o


def wrap(b, groups, edge, o=0, holes=.68, amp=(.013, .012)):
    """Étoffe sculptée sur la peau : groups = influence, edge = bord (positif au-delà). Rend le masque."""
    V = b.V
    ed = edge + .10 * noise(V, .13, 4 + o) + .05 * noise(V, .035, 5 + o)
    m = (groups * ss(.008, -.008, ed) > .5) * (1 - ss(holes, holes + .04, fbm(V, .11, 3, 8 + o) * .5 + .5))
    fold = ridge(V * [1, .45, 1], .10, 2, 9 + o) - .4 + .5 * fbm(V, .05, 2, 4 + o)
    b.push(m * (amp[0] + amp[1] * fold), 1)
    return m.astype(float)


def claws(b, L=.045, r=.0085, toes=True, drop=.010):
    H, T = b.h.pH, b.h.pT
    for s, _, _ in SIDES:
        for i in range(5):
            q, e = H["finger%d-3%s" % (i + 1, s)], T["finger%d-3%s" % (i + 1, s)]
            d = (e - q) / np.linalg.norm(e - q)
            b.spikes.append(B.spike(e - d * .012 + A_([0, .004, 0]), e + d * L + A_([0, -drop, 0]), r, n=6, rings=3) + ("griffe",))
        for i in range(5 if toes else 0):
            n = "toe%d-%d%s" % (i + 1, 2 if i == 0 else 3, s)
            q, e = H[n], T[n]
            d = (e - q) / np.linalg.norm(e - q)
            b.spikes.append(B.spike(e - d * .006 + A_([0, .006, 0]), e + d * .022, r * .85, n=5, rings=2) + ("griffe",))


def on(h, bone, p):
    """Point du corps au repos entraîné par un os de la pose."""
    return h.pR[bone] @ ((np.array(p, float) - h.head[bone]) * h.pth.get(bone, 1.)) + h.pH[bone]


def human_teeth(b, tag, head="tete", jaw="machoire", L=.011, sharp=.35, seed=1, n=10, wide=1.):
    """Deux arcades de dents humaines pourries, vissées au crâne et à la mâchoire."""
    h = b.h
    k = h.scale
    rng = np.random.default_rng(seed)
    up, lo = h.head["oris05"], h.head["oris06.R"]
    for arc, (bone, y, sg, own) in enumerate((("head", up[1] - .001 * k, -1, head), ("jaw", lo[1] + .006 * k, 1, jaw))):
        for i in range(n):
            if rng.random() < .10:
                continue
            a = (i + .5) / n * 2 - 1
            x, z = .024 * k * a * wide, up[2] + (.012 + .030 * a * a) * k
            l = L * k * rng.uniform(.75, 1.45)
            p = A_([x, y - sg * .004 * k, z])
            e = p + A_([rng.normal() * .0015, sg * l, -.002 * k])
            q, r = on(h, bone, p), on(h, bone, e)
            tag[len(b.spikes)] = own
            b.spikes.append(B.spike(q, r, .0036 * k, n=5, rings=2, tip=sharp) + ("dent",))


def eyes(b, r=.0125, inset=.006):
    """Globes laiteux au fond des orbites ; rend leurs centres."""
    o = []
    for s, _, _ in SIDES:
        p = b.h.head["eye" + s] + A_([0, 0, inset])
        q = on(b.h, "head", p)
        b.F.add(Ball(q, r * b.h.scale), 0)
        o.append(q)
    return o


def human_rig(b, spine, r=1., hands=True, jaw=True, legs=True, arms=True, head=None):
    """spine : [(nom, os MH, rayon)] du bassin à la nuque. Rend squelette et table de poids MakeHuman."""
    H, T = b.h.pH, b.h.pT
    g, mp = B.Rig(), []
    for i, (n, k, q) in enumerate(spine):
        g.add(n, H[k], spine[i - 1][0] if i else None, to=H[spine[i + 1][1]] if i + 1 < len(spine) else H["head"], r=q * r)
    names = ["root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "neck02", "neck03"]
    own = {k: n for n, k, _ in spine}
    cur = spine[0][0]
    for k in names:
        cur = own.get(k, cur)
        mp.append((k, cur))
    low, top = spine[0][0], own.get("spine01", own.get("spine02", cur))
    mp += [("pelvis*", low), ("clavicle*", top), ("shoulder*", top), ("breast*", own.get("spine03", top))]
    g.add("tete", H["head"], spine[-1][0], to=T["head"], r=.10 * r)
    if jaw:
        g.add("machoire", H["jaw"], "tete", to=T["jaw"], r=.045 * r)
        mp += [(k, "machoire") for k in ("jaw", "oris02", "oris06*", "oris07*", "tongue*", "special0*")]
    mp += [(k, "tete") for k in ("head", "oris*", "eye*", "levator*", "orbi*", "oculi*", "risor*", "tempor*", "special*")]
    for s, x, n in SIDES:
        if arms:
            g.add("bras" + n, H["upperarm01" + s], top, to=H["lowerarm01" + s], r=.055 * r)
            g.add("avantbras" + n, H["lowerarm01" + s], "bras" + n, to=H["wrist" + s], r=.045 * r)
            g.add("main" + n, H["wrist" + s], "avantbras" + n, to=H["finger3-1" + s], r=.04 * r)
            mp += [("upperarm*" + "", None)] if False else [("upperarm01" + s, "bras" + n), ("upperarm02" + s, "bras" + n), ("lowerarm01" + s, "avantbras" + n), ("lowerarm02" + s, "avantbras" + n), ("wrist" + s, "main" + n)]
            mp += [("metacarpal%d%s" % (i, s), "main" + n) for i in range(1, 5)]
            for i in range(1, 6):
                g.add("doigt%d%s" % (i, n), H["finger%d-1%s" % (i, s)], "main" + n, to=H["finger%d-2%s" % (i, s)], r=.016 * r)
                g.add("griffe%d%s" % (i, n), H["finger%d-2%s" % (i, s)], "doigt%d%s" % (i, n), to=T["finger%d-3%s" % (i, s)], r=.014 * r)
                mp += [("finger%d-1%s" % (i, s), "doigt%d%s" % (i, n)), ("finger%d-2%s" % (i, s), "griffe%d%s" % (i, n)), ("finger%d-3%s" % (i, s), "griffe%d%s" % (i, n))]
        if legs:
            g.add("cuisse" + n, H["upperleg01" + s], low, to=H["lowerleg01" + s], r=.075 * r)
            g.add("tibia" + n, H["lowerleg01" + s], "cuisse" + n, to=H["foot" + s], r=.055 * r)
            g.add("pied" + n, H["foot" + s], "tibia" + n, to=H["toe2-1" + s], r=.045 * r)
            g.add("orteils" + n, H["toe2-1" + s], "pied" + n, to=T["toe2-3" + s], r=.04 * r)
            mp += [("upperleg01" + s, "cuisse" + n), ("upperleg02" + s, "cuisse" + n), ("lowerleg01" + s, "tibia" + n), ("lowerleg02" + s, "tibia" + n), ("foot" + s, "pied" + n)]
            mp += [("toe%d-%d%s" % (i, j, s), "orteils" + n) for i in range(1, 6) for j in range(1, 4)]
    return g, mp


def mask(F, q, n, k, tw=0, sex=0, age=.6, mouth=.9, sink=.040, blend=.07, grow=.012, up=(0, 1., 0)):
    """Visage humain poussé de l'intérieur contre la peau au point q (normale n), taille k, tourné de tw degrés. Rend sa rotation."""
    h = mh.Human(gender=sex, age=age, muscle=.5, weight=.35, height=.5, scale=k, targets={
        "expression/units/caucasian/mouth-open": mouth, "head/head-fat-decr": .6})
    hd = [i for i, b in enumerate(h.order) if b == "head" or b == "jaw" or b.startswith(("oris", "eye", "levator", "orbi", "oculi", "risor", "tempor", "special", "tongue"))]
    m = np.nonzero(h.W[:, hd].sum(1) > .5)[0]
    o = hp(h, (0, 1.585, -.06))
    n = A_(n, float) / np.linalg.norm(n)
    z = -n
    u = A_(up, float) - z * (z @ A_(up, float))
    u /= np.linalg.norm(u)
    x = np.cross(u, z)
    a = np.radians(tw)
    x, u = x * np.cos(a) + u * np.sin(a), u * np.cos(a) - x * np.sin(a)
    R = np.stack([x, u, z], 1)
    c = q - n * sink * k
    P = (h.v - o) @ R.T + c
    V, f, _ = S.subdiv(P, h.f, h.vt, h.ft, 1)
    N = S.normals(V, f)
    ok = np.isin(cKDTree(P).query(V, workers=S.WK)[1], m)
    F.add(Solid(V[ok], N[ok], grow * k), blend * k)
    for ex in (-1, 1):
        F.cut(Ball((hp(h, (.031 * ex, 1.612, -.150)) - o) @ R.T + c, .020 * k), .03 * k)
    F.cut(Ball((hp(h, (0, 1.535, -.158)) - o) @ R.T + c, A_([.020, .026, .022]) * k, R), .02 * k)
    return R


def hp(h, p):
    """Point de tête exprimé dans le repère du modèle masculin de référence, ramené à la tête de ce corps (yeux et bouche calés)."""
    e, m = h.head["eye.R"], h.head["oris05"]
    s = (e[1] - m[1]) / .061
    return A_([p[0] * s, m[1] + (p[1] - 1.551) * s, m[2] + (p[2] + .150) * s])


def sores(b, where, th=.62, size=.075):
    """Escarres : petites plaies groupées, plus rares que la peau saine."""
    V = b.V
    return ss(th, th + .08, fbm(V, size, 3, 31) * .5 + .5 + .10 * noise(V, .5, 32)) * where
