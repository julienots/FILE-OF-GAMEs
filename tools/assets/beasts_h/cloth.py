"""Loques : atlas commun (toile, dentelle, cheveux, algues, corde, soie) et drapé par contraintes sur le corps sculpté."""
from common import *

# Zones de l'atlas : u0, v0, u1, v1 (v = 0 en haut : bord cousu)
ZONE = {"toile": (.0, .0, .5, .5), "dentelle": (.5, .0, 1., .5), "cheveux": (.0, .5, .5, 1.), "algue": (.5, .5, .75, 1.),
        "corde": (.75, .5, .8125, 1.), "soie": (.8125, .5, 1., 1.)}


def atlas(res=1024):
    from PIL import Image
    H = res // 2
    rgba, hgt, ro = np.zeros((res, res, 4)), np.zeros((res, res)), np.full((res, res), .9)
    lin = np.asarray(Image.open(mh.SP + "/ph/tex/rough_linen/diff.jpg").convert("L").resize((H, H), Image.LANCZOS)) / 255.
    lin = lin / lin.mean()

    def grid(z):
        u0, v0, u1, v1 = [int(round(x * res)) for x in ZONE[z]]
        Y, X = np.mgrid[0:v1 - v0, 0:u1 - u0]
        h, w = Y.shape
        return (slice(v0, v1), slice(u0, u1)), (X + .5) / w, (Y + .5) / h

    def n(x, y, s, o=0, k=4):
        return fbm(np.stack([x.ravel(), y.ravel(), np.full(x.size, o * 1.7)], 1), s, k, o).reshape(x.shape)

    def tear(x, y, o, side=.05, bot=.16, holes=.62):
        e = .5 * n(x, y, .22, o) + .35 * n(x, y, .05, o + 1)
        th = np.sin(x * 260 + 3 * n(x, y, .1, o + 2)) * .5 + .5        # fils qui pendent
        d = np.minimum.reduce([x - side * (.55 + e), 1 - x - side * (.55 + e), 1 - y - bot * (.75 + 1.3 * e) - .05 * (th > .6)])
        hole = holes - (.5 + .5 * n(x, y, .16, o + 3)) - .22 * ss(.35, 1., y)
        return np.minimum(d * 6, hole * 5)
    # Toile grossière.
    s, x, y = grid("toile")
    a = tear(x, y, 1, holes=.80)
    c = np.stack([lin] * 3, -1) * .62
    st = ss(.05, .5, n(x, y, .25, 5))
    c = c * (1 - .45 * st[..., None]) * (1 - .4 * ss(.12, .0, a)[..., None])
    rgba[s] = np.concatenate([c, ss(-.03, .03, a)[..., None]], -1)
    hgt[s] = lin * .35 + .9 * n(x * 1.0, y * .35, .06, 7, 3) + .5 * n(x, y, .02, 8, 2)
    # Dentelle et tulle : maille fine, motifs pleins, larges manques.
    s, x, y = grid("dentelle")
    fl = np.zeros_like(x)
    for cx, cy in [(i / 5 + .1 + (j % 2) * .1, j / 6 + .08) for i in range(-1, 6) for j in range(7)]:
        r, t = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
        fl = np.maximum(fl, ss(.012, 0, np.abs(r - .055 - .018 * np.cos(6 * t))) + ss(.024, .018, r))
    net = np.maximum(np.abs(np.sin((x + y) * 190)), np.abs(np.sin((x - y) * 190))) > .80
    full = np.maximum(fl, net)
    a = np.minimum(tear(x, y, 11, holes=.80), full - .5)
    solid = ss(.08, .0, y)
    a = np.maximum(a, np.minimum(solid - .5, tear(x, y, 11, holes=.95)))
    c = np.repeat((.62 + .22 * fl - .25 * ss(.0, .6, n(x, y, .3, 13)))[..., None], 3, -1) * [1, .95, .84]
    rgba[s] = np.concatenate([c, ss(-.05, .05, a)[..., None]], -1)
    hgt[s] = fl * .5 + n(x, y * .4, .08, 14) * .8
    # Cheveux mouillés : mèches collées qui s'effilent.
    s, x, y = grid("cheveux")
    rng = np.random.default_rng(4)
    A, Z, T = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
    for i in range(420):
        x0, L, w = rng.uniform(.02, .98), rng.uniform(.35, .99), rng.uniform(.0022, .0062)
        cl = round(x0 * 9) / 9 + rng.normal() * .02
        xc = x0 + (cl - x0) * ss(.1, .9, y) * .85 + .012 * np.sin(y * rng.uniform(4, 11) + rng.uniform(0, 6))
        ww = w * (1 - (y / L).clip(0, 1) ** 2 * .8)
        k = (1 - ((x - xc) / ww) ** 2) * (y < L)
        z = rng.random()
        m = (k > 0) & (z + k * .3 > Z)
        Z[m], A[m], T[m] = (z + k * .3)[m], 1, (.35 + .65 * k * rng.uniform(.4, 1.))[m]
    rgba[s] = np.concatenate([np.repeat(T[..., None], 3, -1) * [.78, .72, .68], A[..., None]], -1)
    hgt[s] = Z * 1.2
    ro[s] = .38
    # Algues : lames ondulées.
    s, x, y = grid("algue")
    A, T, Z = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
    for i in range(26):
        x0, L, w = rng.uniform(.06, .94), rng.uniform(.4, .98), rng.uniform(.02, .055)
        xc = x0 + .05 * np.sin(y * rng.uniform(5, 14) + rng.uniform(0, 6)) * y
        ww = w * (1 - (y / L).clip(0, 1) ** 3) * (1 + .3 * np.sin(y * 60 + i))
        k = 1 - np.abs((x - xc) / np.maximum(ww, 1e-4))
        m = (k > 0) & (y < L)
        A[m], T[m], Z[m] = 1, (.35 + .4 * k * rng.uniform(.5, 1.) + .25 * (k > .85))[m], k[m] + i * .1
    rgba[s] = np.concatenate([np.repeat(T[..., None], 3, -1), A[..., None]], -1)
    hgt[s] = Z
    ro[s] = .3
    # Corde torsadée.
    s, x, y = grid("corde")
    t = np.abs(np.sin((x * 1.2 + y * 22) * np.pi))
    c = (.35 + .5 * t + .15 * n(x * .3, y * 3, .04, 21))[..., None] * [.9, .78, .58]
    rgba[s] = np.concatenate([c, np.ones_like(x)[..., None]], -1)
    hgt[s] = t * 2
    # Soie d'araignée : nappe de fils.
    s, x, y = grid("soie")
    A = np.zeros_like(x)
    for i in range(110):
        p, q, w = rng.uniform(-.1, 1.1), rng.uniform(-.1, 1.1), rng.uniform(.004, .012)
        A = np.maximum(A, ss(w, w * .3, np.abs(x - (p + (q - p) * y) - .02 * np.sin(y * 9 + i))))
    A *= ss(1.0, .75, y + .25 * n(x, y, .2, 25))
    rgba[s] = np.concatenate([np.full(x.shape + (3,), .78) * (.7 + .3 * A[..., None]), A[..., None]], -1)
    hgt[s] = A
    ro[s] = .45
    # Couleur étalée sous l'alpha nul pour des mipmaps propres.
    k = ndimage.distance_transform_edt(rgba[..., 3] < .5, return_distances=False, return_indices=True)
    rgba[..., :3] = rgba[k[0], k[1], :3]
    gy, gx = np.gradient(ndimage.gaussian_filter(hgt, .7))
    N = np.stack([-gx * 1.6, gy * 1.6, np.ones_like(gx)], -1)
    N /= np.linalg.norm(N, axis=-1, keepdims=True)
    os.makedirs(KIT, exist_ok=True)
    B.save(KIT + "/loques_diff.png", rgba)
    B.save(KIT + "/loques_nor.png", N * .5 + .5)
    ao = ss(-1.5, .5, hgt - ndimage.gaussian_filter(hgt, 8))
    B.save(KIT + "/loques_orm.png", np.stack([.5 + .5 * ao, ro, np.zeros_like(ro)], -1))
    log("atlas des loques")


class Wardrobe:
    """Collection de pièces drapées, fondues en un seul maillage « Loques »."""
    def __init__(self, V, N, rig, W=None):
        self.V, self.N, self.tree, self.rig = V, N, cKDTree(V), rig
        self.p = []

    def _out(self, p, gap, k=1.):
        d, i = self.tree.query(p, workers=S.WK)
        s = ((p - self.V[i]) * self.N[i]).sum(1)
        m = (s < gap) & (d < .12)
        p = p.copy()
        p[m] += self.N[i[m]] * (gap - s[m])[:, None] * k
        p[:, 1] = np.maximum(p[:, 1], .012)
        return p, d

    def panel(self, top, length, zone="toile", tint="8a8276", nu=10, nv=8, gather=1.25, fall=(0, -1, 0), gap=.012, it=260, pins=None,
              part=(0, 1), taper=1., stiff=.25, seed=0, vlen=1., grav=.0016, soft=1., shade=.35):
        """top : points du bord cousu ; gather > 1 fronce ; fall : direction de départ ; pins : lignes (j) cousues au corps."""
        rng = np.random.default_rng(seed)
        c, t = S.curve(top, .01)
        L = np.cumsum(np.r_[0, np.linalg.norm(np.diff(c, axis=0), axis=1)])
        x = np.linspace(0, L[-1], nu + 1)
        T = np.stack([np.interp(x, L, c[:, k]) for k in range(3)], 1)
        du, dv = L[-1] / nu * gather, length / nv
        f = np.array(fall, float)
        f = np.broadcast_to(f / np.linalg.norm(f, axis=-1, keepdims=True), (nu + 1, 3))
        P = T[:, None] + f[:, None] * (np.arange(nv + 1) * dv)[None, :, None] + rng.normal(size=(nu + 1, nv + 1, 3)) * .008
        mid = T.mean(0)
        w = 1 - (1 - taper) * np.arange(nv + 1) / nv
        P = mid + (P - mid - f[:, None] * (np.arange(nv + 1) * dv)[None, :, None]) * w[None, :, None] + f[:, None] * (np.arange(nv + 1) * dv)[None, :, None]
        I = np.arange((nu + 1) * (nv + 1)).reshape(nu + 1, nv + 1)
        X = P.reshape(-1, 3)
        fix = np.zeros(len(X), bool)
        fix[I[:, 0]] = True
        X0, _ = self._out(X, gap)
        X[fix] = X0[fix]
        E = []
        for a, b, l in ((I[:-1], I[1:], du), (I[:, :-1], I[:, 1:], dv), (I[:-1, :-1], I[1:, 1:], np.hypot(du, dv)), (I[1:, :-1], I[:-1, 1:], np.hypot(du, dv)),
                        (I[:-2], I[2:], du * 2), (I[:, :-2], I[:, 2:], dv * 2)):
            ww = l if a.shape[1] != nv + 1 or zone == "corde" else l
            E.append((a.ravel(), b.ravel(), np.full(a.size, ww), stiff if l in (du * 2, dv * 2) else .85))
        prev = X.copy()
        for s in range(it):
            v = (X - prev) * .96
            prev = X.copy()
            v[:, 1] -= grav
            X = X + np.where(fix[:, None], 0, v)
            for _ in range(3):
                acc, cnt = np.zeros_like(X), np.zeros(len(X))
                for a, b, l, k in E:
                    d = X[b] - X[a]
                    n = np.linalg.norm(d, axis=1) + 1e-9
                    q = d * ((n - l) / n * .5 * k)[:, None]
                    np.add.at(acc, a, q)
                    np.add.at(acc, b, -q)
                    np.add.at(cnt, a, 1)
                    np.add.at(cnt, b, 1)
                X = X + np.where(fix[:, None], 0, acc / np.maximum(cnt, 1)[:, None] * 2.2)
            Y, dist = self._out(X, gap)
            X = np.where(fix[:, None], X, Y)
            prev = prev + (Y - X) * 0 + np.where(dist[:, None] < gap * 1.6, (X - prev) * .5, 0)
        u0, v0, u1, v1 = ZONE[zone]
        U, Vv = np.meshgrid(np.linspace(part[0], part[1], nu + 1), np.linspace(0, vlen, nv + 1), indexing="ij")
        uv = np.stack([u0 + (u1 - u0) * (.01 + .98 * U.ravel()), v0 + (v1 - v0) * (.01 + .98 * Vv.ravel())], 1)
        q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4)
        _, dist = self._out(X, 0)
        free = np.clip((np.arange(nv + 1) / nv)[None].repeat(nu + 1, 0).ravel() * soft * ss(.012, .06, dist), 0, 1)
        pin = X[I[:, :1].repeat(nv + 1, 1).ravel()]
        self._push(X, S.tris(q), uv, tint, free, np.where(dist[:, None] < .05, X, pin), shade, rng)
        return X.reshape(nu + 1, nv + 1, 3)

    def _push(self, X, f, uv, tint, free, anchor, shade, rng):
        c = rgb(tint) ** 1.0
        sh = 1 - shade * (.5 + .5 * fbm(X, .25, 3, 40)) - shade * ss(.5, 0, X[:, 1]) * .8
        self.p.append((X, f, uv, np.concatenate([np.clip(c * sh[:, None], 0, 1), free[:, None]], 1), anchor))

    def ribbon(self, pts, w, zone="cheveux", tint="17130f", n=8, part=(0, 1), face=(0, 0, 1), sag=0., soft=1., seed=0, gap=.006, rep=1., stick=True, shade=.2):
        """Mèche ou corde : bande qui suit une courbe, tournée vers « face », plaquée hors du corps."""
        c, t = S.curve(pts, .01)
        k = np.linspace(0, len(c) - 1, n + 1).astype(int)
        c, t = c[k], t[k]
        if stick:
            for _ in range(3):
                c, _d = self._out(c, gap)
        tg = np.gradient(c, axis=0)
        s = np.cross(tg, np.array(face, float))
        s /= np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-6)
        ww = S.radii(w, t)
        X = np.stack([c - s * ww[:, None], c, c + s * ww[:, None]], 1).reshape(-1, 3)
        if stick:
            X, _d = self._out(X, gap * .7)
        I = np.arange(3 * (n + 1)).reshape(n + 1, 3)
        q = np.stack([I[:-1, :-1], I[:-1, 1:], I[1:, 1:], I[1:, :-1]], -1).reshape(-1, 4)
        u0, v0, u1, v1 = ZONE[zone]
        U = np.tile([part[0], (part[0] + part[1]) / 2, part[1]], n + 1)
        vv = (t[:, None].repeat(3, 1).ravel() * rep)
        vv = vv if rep <= 1 else np.abs((vv + 1) % 2 - 1)
        uv = np.stack([u0 + (u1 - u0) * (.01 + .98 * U), v0 + (v1 - v0) * (.01 + .98 * vv)], 1)
        _, dist = self._out(X, 0)
        free = np.clip(t[:, None].repeat(3, 1).ravel() * soft * ss(.005, .05, dist), 0, 1)
        self._push(X, S.tris(q), uv, tint, free, np.where(dist[:, None] < .03, X, np.repeat(c[:1], len(X), 0)), shade, np.random.default_rng(seed))
        return self

    def rope(self, pts, r=.016, tint="958f86", sides=5, n=16, soft=1., seed=0):
        """Corde ronde."""
        c, t = S.curve(pts, .01)
        k = np.linspace(0, len(c) - 1, n + 1).astype(int)
        c, t = c[k], t[k]
        L = np.cumsum(np.r_[0, np.linalg.norm(np.diff(c, axis=0), axis=1)])
        tg = np.gradient(c, axis=0)
        tg /= np.linalg.norm(tg, axis=1, keepdims=True)
        u = np.cross(tg, [.3, .2, 1.])
        u /= np.linalg.norm(u, axis=1, keepdims=True)
        w = np.cross(tg, u)
        a = np.linspace(0, 2 * np.pi, sides + 1)
        X = (c[:, None] + (u[:, None] * np.cos(a)[None, :, None] + w[:, None] * np.sin(a)[None, :, None]) * r).reshape(-1, 3)
        I = np.arange((n + 1) * (sides + 1)).reshape(n + 1, sides + 1)
        q = np.stack([I[:-1, :-1], I[:-1, 1:], I[1:, 1:], I[1:, :-1]], -1).reshape(-1, 4)
        u0, v0, u1, v1 = ZONE["corde"]
        vv = np.abs((L / .5 + 1) % 2 - 1)
        uv = np.stack([u0 + (u1 - u0) * (.02 + .96 * np.tile(np.linspace(0, 1, sides + 1), n + 1)), v0 + (v1 - v0) * (.01 + .98 * vv.repeat(sides + 1))], 1)
        self._push(X, S.tris(q), uv, tint, t.repeat(sides + 1) * soft, X if soft == 0 else np.repeat(c, sides + 1, 0), .3, np.random.default_rng(seed))
        return self

    def mesh(self, soft=.55, fix=None):
        """fix(anchor) -> indice d'os forcé (ou -1)."""
        X, f = B.merge([(a[0], a[1]) for a in self.p])
        uv, col, an = (np.concatenate([a[k] for a in self.p]) for k in (2, 3, 4))
        self.rig.finish()
        # Poids lus au point d'attache : l'étoffe suit la peau où elle est cousue.
        _, i = self.tree.query(an, workers=S.WK)
        src = self.V[i]
        D = self.rig.dist(src)
        lab = D.argmin(1)
        if fix is not None:
            fx = fix(an)
            lab = np.where(fx >= 0, fx, lab)
        n = len(self.rig.names)
        nb = np.eye(n, dtype=bool)
        for a, p in enumerate(self.rig.par):
            if p >= 0:
                nb[a, p] = nb[p, a] = True
        d0 = D[np.arange(len(X)), lab]
        W = np.clip(1 - (D - d0[:, None]) / (soft + .35 * d0[:, None]), 0, 1) ** 2 * nb[lab]
        if fix is not None:
            m = fx >= 0
            W[m] = 0
            W[m, fx[m]] = 1
        M = S.lap(f, len(X))
        for _ in range(3):
            W = .5 * W + .5 * (M @ W)
        j, w = B.top4(W)
        lo = B.Low.__new__(B.Low)
        lo.v, lo.f, lo.uv, lo.n = X, f, uv, S.normals(X, f)
        lo.tan()
        log("loques :", len(f), "triangles")
        self.view = (X, f, col[:, :3])
        return ("Loques", dict(v=X, n=lo.n, t=np.concatenate([lo.t, lo.s[:, None]], 1), uv=uv, f=f, j=j, w=w, c=col)), len(f)


if __name__ == "__main__":
    atlas()
