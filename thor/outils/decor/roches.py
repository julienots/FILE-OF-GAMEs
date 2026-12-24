"""Rochers, aiguilles, glace, débris, herbes."""
from formes import *
R_ = np.random.default_rng

def roc(d, seed, pas, cible, strate=.10, coupe=None, inclin=(12, 5), n=16, bas=-.12, mat=ROCHE, cel=.35, bancs=6.0, us=1.0, mats=None):
    """Masse anguleuse : plans de fracture, bancs de sédiment décalés, éclats de Worley."""
    d = np.asarray(d, float); r = R_(seed); m = d.max() * .62; c = Champ((-d[0] * .62, -d[1] * .62, bas - pas * 3), (d[0] * .62, d[1] * .62, d[2] * 1.3), pas, mat); B = euler(inclin[0], inclin[1], r.uniform(0, 360)); N = []
    for i in range(n):
        q = nor(r.normal(size=3) * A(1, 1, .75)); N.append((q, r.uniform(.72, 1.02)))
    h = d / 2 * A(1, 1, 2 / 1.0)
    def f(X, Y, Z):
        x, y, z = X / (d[0] * .5), Y / (d[1] * .5), Z / d[2]; v = -9.0 * np.ones(np.broadcast_shapes(X.shape, Y.shape, Z.shape), F32)
        for q, k in N: v = np.maximum(v, q[0] * x + q[1] * y + max(q[2], -.15) * (z * 1.05) - k * (.98 if q[2] < .4 else .92))
        v = np.maximum(v, z - 1.0); v = v * d.min() * .5
        xb, yb, zb = loc(X, Y, Z, (0, 0, 0), B); e = zb / d[2]; k = bancs; et = np.floor(e * k + .35 * bruit(X, Y, Z, .5 / d[2] * 2, seed)); fr = e * k + .35 * bruit(X, Y, Z, .5 / d[2] * 2, seed) - et
        dec = B1(et * 3.17 + .1, seed, .9) * strate * d.min() * 1.0; return v + dec + strate * d.min() * .35 * np.clip(np.abs(fr - .5) * 2 - .78, 0, 1) * 4 * .6
    c.plus(f); L = d.max(); c.bosse(lambda X, Y, Z: cel * L * .10 * (.35 - cellule(X, Y, Z, 2.6 / L, seed)) + .02 * L * fbm(X, Y, Z, 3.0 / L, seed + 3) + .006 * L * fbm(X, Y, Z, 11 / L, seed + 5))
    if coupe: c.et(coupe, 0, mat)
    if mats: mats(c)
    return c.maille(cible, angle=38, sans_bas=bas + pas, us=us)
def _rocher(nom, d, seed, pas, col, pv, bcol, **k):
    @element
    def f(): finit(nom, [roc(d, seed, pas, 690, **k)], col=col, pv=pv, brise=nom + "_b", budget=700, portee=max(d) * .25)
    @element
    def g():
        h = d[2]; P = [roc(d, seed, pas, 400, coupe=lambda X, Y, Z: Z - h * .36 - .22 * h * fbm(X, Y, Z, 1.6 / h, 7) - .5 * h * (cellule(X, Y, Z, 1.8 / h, 1) - .3) * .5 - .25 * X, **k)]; r = R_(seed)
        for i in range(8): a = i * .8 + r.normal(0, .25); q = r.uniform(.36, .62); P.append(eclat((math.cos(a) * d[0] * q, math.sin(a) * d[1] * q, h * .05), h * r.uniform(.09, .22), seed + i, ROCHE, 9, (1.2, .9, .75)))
        finit(nom + "_b", [fonds(p, 0) for p in P], col=bcol, pv=0, budget=700, portee=max(d) * .25)
    g.__name__ = nom + "_b"; GENS[nom] = GENS.pop("f"); GENS[nom + "_b"] = GENS.pop("g") if "g" in GENS else g
_rocher("rocher_a", (4.6, 3.6, 3.4), 27, .055, [cb((0, 0, 1.4), (3.5, 2.7, 2.8), 10)], 4, [cb((0, 0, .5), (3.4, 2.6, 1.0), 10)], strate=.12, bancs=3.6, cel=.5)
_rocher("rocher_b", (7.6, 5.4, 6.4), 8, .10, [cb((0, 0, 1.6), (6.2, 4.4, 3.2), 0), cb((0, 0, 4.2), (4.2, 3.2, 2.6), 0)], 6, [cb((0, 0, 1.0), (6, 4.4, 2.0), 0)], strate=.085, inclin=(26, 8), bancs=4.6, cel=.5)
_rocher("rocher_c", (2.4, 1.9, 1.5), 15, .028, [cb((0, 0, .65), (1.9, 1.45, 1.3), 0)], 2, [cb((0, 0, .25), (1.8, 1.4, .5), 0)], strate=.10, bancs=2.6, cel=.5, inclin=(18, -8))

@element
def aiguille():
    r = R_(5); c = Champ((-5.2, -4.8, -.6), (5.2, 4.8, 24.6), .16, ROCHE)
    for x, y, h, ra, ix, iy in ((0, 0, 24, 3.0, .7, .3), (-1.9, .9, 15.5, 2.3, -.5, .6), (1.9, -1.0, 11.5, 2.2, 1.1, -.5), (.7, 2.0, 8.2, 2.0, .3, 1.0), (-1.4, -1.9, 6.4, 1.9, -.8, -.7)):
        N = [nor(A(math.cos(a), math.sin(a), r.uniform(.08, .20))) for a in np.sort(r.uniform(0, 6.28, 7))]; off = r.uniform(.8, 1.05, 7)
        def f(X, Y, Z):
            t = np.clip(Z / h, 0, 1.2); u, v = X - x - ix * t * 2, Y - y - iy * t * 2; k = ra * (1 - .86 * t ** 1.15) ; w = -9.0
            for n, o in zip(N, off): w = np.maximum(w, u * n[0] + v * n[1] - k * o * .9)
            return np.maximum(w, Z - h - .4 * u) * .9
        c.plus(f)
    B = euler(14, 8, 0); c.bosse(lambda X, Y, Z: .35 * (.35 - cellule(X * 1.2, Y * 1.2, Z * .45, .30, 2)) + .16 * B1(np.floor((Z + .25 * X + .15 * Y) * .9 + .4 * bruit(X, Y, Z, .15, 1)) * 2.3, 3, .7) + .10 * fbm(X, Y, Z, .35, 8)); finit("aiguille", [c.maille(1790, angle=38, sans_bas=-.3)], col=[cc((-.1, 0, 3.5), 3.6, 7), cc((.2, 0, 9.5), 2.6, 5), cc((.7, .2, 16), 1.6, 8), cc((1.2, .5, 22), .7, 4)], pv=0, budget=1800, portee=4)

def _glace(brise):
    r = R_(9); P = []; S = [((0, 0), 9.0, 1.35, (6, -4)), ((1.2, .5), 6.4, 1.0, (-6, 15)), ((-1.1, .4), 5.4, .95, (-8, -17)), ((.3, -1.1), 4.4, .85, (19, 4)), ((-.6, 1.3), 3.8, .8, (-20, -7)), ((1.6, -.8), 2.9, .65, (14, 26)), ((-1.8, -.7), 2.6, .6, (13, -30))]
    for i, ((x, y), h, ra, (ax, ay)) in enumerate(S):
        n = 6 if i < 3 else 5; an = np.arange(n) / n * 6.283 + r.uniform(0, 1); hh = h; V = [np.stack([np.cos(an) * ra * k * r.uniform(.8, 1.15, n), np.sin(an) * ra * k * r.uniform(.8, 1.15, n), np.full(n, z) + r.normal(0, h * .02, n)], 1) for z, k in ((-.5, 1.0), (hh * .30, .92), (hh * .62, .74), (hh * .84, .42))]
        if brise and i < 5: V = V[:2] if i else V[:3]; V[-1][:, 2] += r.normal(0, h * .07, n) - h * .06; top = V[-1].mean(0) - A(0, 0, h * .05)
        else: top = A(r.normal(0, ra * .15), r.normal(0, ra * .15), hh)
        W = np.concatenate(V + [top[None]]); F = []; k = len(V)
        for a in range(k - 1):
            for j in range(n): q = (a * n + j, a * n + (j + 1) % n, a * n + n + (j + 1) % n, a * n + n + j); F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if (j + a) % 2 else [[q[0], q[1], q[3]], [q[1], q[2], q[3]]]
        F += [[(k - 1) * n + j, (k - 1) * n + (j + 1) % n, k * n] for j in range(n)]; P.append(Piece(W, F, GLACE, angle=20, us=.2).bouge(euler(ax * (.6), ay * .8), (x, y, 0)))
    for i in range(16 if brise else 9): a = r.uniform(0, 6.28); d = r.uniform(1.4, 3.1); P.append(eclat((math.cos(a) * d, math.sin(a) * d, .05), r.uniform(.25, .8 if brise else .5), 60 + i, GLACE if i % 3 else NEIGE, 6, (1.3, .9, .7), us=.2))
    c = Champ((-3, -2.8, -.4), (3, 2.8, 1.3), .1, NEIGE); c.plus(lambda X, Y, Z: (Z - .75 * np.exp(-(X ** 2 + Y ** 2 * 1.3) / 3.2) - .12 * fbm(X, Y, X * 0, .4, 3) + .12)); P.append(c.maille(170, angle=60, sans_bas=-.12, us=.2).vire(lambda c, n: (np.abs(c[:, 0]) > 2.85) | (np.abs(c[:, 1]) > 2.65) | (n[:, 2] < 0))); return P
@element
def glace_pic(): finit("glace_pic", _glace(0), col=[cc((0, 0, 2.2), 1.9, 4.4), cc((-.3, -.2, 6), .9, 4)], pv=4, brise="glace_pic_b", budget=900, us=.3, portee=2, ao_min=.3)
@element
def glace_pic_b(): finit("glace_pic_b", _glace(1), col=[cc((0, 0, 1.0), 1.8, 2.0)], pv=0, budget=900, us=.3, portee=2, ao_min=.3)

@element
def stalactite():
    c = Champ((-1.9, -1.9, -6.2), (1.9, 1.9, .5), .055, ROCHE)
    for x, y, L, ra in ((0, 0, 5.9, .95), (.85, .35, 3.4, .6), (-.7, .55, 2.5, .55), (.15, -.85, 2.9, .5), (-.75, -.6, 1.6, .5)): c.chaine([(x, y, .3), (x * 1.05, y * 1.05, -L * .22), (x * 1.08 + .05, y * 1.1, -L * .6), (x * 1.1 + .08, y * 1.1, -L)], [ra, ra * .66, ra * .32, .03], .35)
    c.plus(s_ell((0, 0, .15), (1.7, 1.6, .45)), k=.35); c.bosse(lambda X, Y, Z: .05 * np.sin(Z * 9 + 3 * bruit(X, Y, Z, .8, 2)) * .6 + .05 * fbm(X, Y, Z, 1.2, 4)); finit("stalactite", [c.maille(495, angle=50).vire(lambda c, n: c[:, 2] > .02)], sol=False, col=[cc((0, 0, -1.3), .8, 2.6), cc((.05, 0, -4), .35, 3)], pv=2, budget=500, portee=1.5)

def _eclat(nom, seed, d, coul=ROCHE):
    @element
    def f(): finit(nom, [eclat((0, 0, 0), .3, seed, coul, 14, d, np.eye(3)).bouge(None, (0, 0, .16))], sol=False, budget=80, us=.4, pv=1, col=[])
    GENS[nom] = GENS.pop("f")
_eclat("eclat_a", 1, (1, .8, .65)); _eclat("eclat_b", 2, (1.15, .55, .5)); _eclat("eclat_c", 3, (.8, .75, .9), LISSE)
@element
def planche_eclat(): finit("planche_eclat", [planche((-.45, 0, .05), (.42, .03, .07), .16, .045, (0, 0, 1), BOIS, 3, (.10, .22), 3, .012), planche((.1, .03, .07), (.62, .07, .09), .05, .025, (0, 0, 1), BOIS, 1, (.03, .16), 5, .01), planche((-.62, -.05, .04), (-.2, -.03, .05), .045, .03, (0, 0, 1), BOIS, 1, (.14, .03), 6, .01)], budget=60, us=.3, pv=1)
@element
def os_eclat(): finit("os_eclat", [os_long((-.28, 0, .05), (.27, .05, .06), .035, OS, 6, 1, True), eclat((.18, .1, .03), .06, 4, OS, 5)], budget=80, us=.3, pv=1)

def lame(p, a, L, w, courb, couche, r, deux=True):
    """Brin plié, visible des deux côtés."""
    d = A(math.cos(a), math.sin(a), 0); s = A(-d[1], d[0], 0); p = np.asarray(p, float); m = p + d * courb * L * .25 + A(0, 0, L * .6); t = p + d * courb * L * .95 + A(0, 0, L * (1 - .35 * courb)); V = [p - s * w / 2, p + s * w / 2, m + s * w * .4, m - s * w * .4, t]; F = [[0, 1, 2], [0, 2, 3], [3, 2, 4]]; u0 = r.random(); UV = [[(u0 + (0, w, w * .9, w * .1, w * .5)[i] / 2, (0, 0, L * .6, L * .6, L)[i] / 2) for i in f] for f in F]
    V2 = V + V; F2 = F + [[i + 5 for i in f[::-1]] for f in F]; return Piece(V2, F2, couche, np.array(UV + [u[::-1] for u in UV]), 80, .3)
@element
def herbe_seche():
    r = R_(2); P = []
    for i in range(15): a = r.uniform(0, 6.28); d = .24 * math.sqrt(r.random()); P.append(lame((math.cos(a) * d, math.sin(a) * d, -.03), a + r.normal(0, .7), r.uniform(.32, .92), r.uniform(.03, .055), r.uniform(.15, .75), FIBRE, r))
    for p in P: p.ao = .45
    finit("herbe_seche", P, budget=90, us=.2, pv=0, portee=.3)
@element
def fougere_morte():
    r = R_(6); P = []
    for i in range(6):
        a = i / 6 * 6.283 + r.normal(0, .25); L = r.uniform(.6, .9); d = A(math.cos(a), math.sin(a), 0); s = A(-d[1], d[0], 0); f = lambda t: d * L * t * 1.05 + A(0, 0, L * (1.5 * t - 1.45 * t * t) * .85 + .0); V, F = [], []; n = 6
        for k in range(n):  # folioles recroquevillées de part et d'autre de la nervure
            t = .16 + .80 * k / n; w = L * .30 * math.sin(math.pi * (t * .86 + .10)) ** .8
            for g in (-1, 1): q = len(V); V += [f(t), f(t + .15), f(t + .10) + s * g * w * r.uniform(.75, 1.2) - A(0, 0, w * r.uniform(.25, .7))]; F.append([q, q + 1, q + 2] if g < 0 else [q + 1, q, q + 2])
        q = len(V); V += [f(-.02) - s * .012, f(-.02) + s * .012, f(.98)]; F.append([q, q + 1, q + 2]); V = np.array(V); m = len(V); UV = [[((V[v] @ s) / 1.2 + .5 + i * .13, (V[v] @ d) / 1.2) for v in g] for g in F]; P.append(Piece(np.concatenate([V, V]), F + [[v + m for v in g[::-1]] for g in F], FEUILLES, np.array(UV + [u[::-1] for u in UV]), 80, .3)); P[-1].ao = .4
    finit("fougere_morte", P, budget=160, us=.2, portee=.3)

if __name__ == "__main__": lance(sys.argv[1:])
