"""Racines d'Yggdrasil, vide primordial, sanctuaire, arbre-monde."""
from formes import *
from foret import chemin, esquilles; GENS.clear()
R_ = np.random.default_rng

def toron(c, P, R, n, tours, seed, k=.25, mat=None):
    """Faisceau de brins vrillés autour d'un axe : le corps d'une racine géante."""
    r = R_(seed); t = np.linspace(0, 1, len(P)); m = max(14, len(P) * 3); u = np.linspace(0, 1, m); C = np.stack([np.interp(u, t, np.asarray(P)[:, i]) for i in range(3)], 1)
    for _ in range(2): C[1:-1] = (C[:-2] + 2 * C[1:-1] + C[2:]) / 4
    W = np.interp(u, t, R); T = nor(np.gradient(C, axis=0)); a = np.array(repere(T[0])[0])
    for b in range(n):
        ph = b / n * 6.283 + r.normal(0, .2); w = r.uniform(.42, .62); Q, q = [], []; v = a.copy()
        for i in range(m):
            v = nor(v - T[i] * (v @ T[i])); z = np.cross(T[i], v); g = ph + tours * 6.283 * u[i] + .5 * B1(u[i] * 4 + b, 2); e = .52 + .22 * B1(u[i] * 5 + b * 2.7, 4); Q.append(C[i] + (v * math.cos(g) + z * math.sin(g)) * W[i] * e); q.append(W[i] * w * (1 + .18 * B1(u[i] * 9 + b, 6)))
        c.chaine(Q, q, k * W.min(), mat)
    c.chaine(C, W * .55, k * W.min(), mat); return C, W
def ecorce(c, f=.5, a=.06, seed=3): c.bosse(lambda X, Y, Z: a * (np.abs(bruit(X, Y, Z, f, seed)) * -2 + .6) + a * .5 * fbm(X, Y, Z, f * 2.2, seed + 2)); return c
def radicelles(P, C, W, n, seed, L=(1.5, 3.2), chute=-.35, us=.6):
    r = R_(seed)
    for i in range(n): j = r.integers(2, len(C) - 2); d = nor(r.normal(size=3) * A(1, 1, .6) - A(0, 0, .5)); q = C[j] + d * W[j] * .7; l = r.uniform(*L); P.append(tube(chemin(q, d, l, 5, r, .35, chute), np.array([.13, .10, .075, .05, .01]) * (1 + W[j] * .35), 4, ECORCE, .15, "pointe", "ouvert", seed + i, 70, us=us))

@element
def racine_arc():
    c = Champ((-10.2, -2.6, -.9), (10.2, 2.6, 8.8), .12, ECORCE); X = np.linspace(-9, 9, 11); C, W = toron(c, [(x, .7 * math.sin(x * .35), 7.0 * max(0, 1 - (abs(x) / 8.9) ** 2.3) - .45 + .35 * math.sin(x * 1.1)) for x in X], [1.15, 1.0, .85, .80, .78, .74, .72, .76, .85, 1.0, 1.25], 5, 1.4, 3)
    for s in (-1, 1):
        for i, (a, L) in enumerate(((0, 2.4), (70, 2.2), (-65, 2.3), (150, 1.6), (-140, 1.7))): b = math.radians(a + (0 if s > 0 else 180)); q = A(s * 8.0, .7 * math.sin(s * 2.8), .5); d = A(math.cos(b), math.sin(b), 0); e = q + d * L; e[0] = np.clip(e[0], -10, 10); e[1] = np.clip(e[1], -2.4, 2.4); c.chaine([q + A(0, 0, .5), (q + e) / 2 + A(0, 0, .15), e - A(0, 0, .55)], [.6, .42, .16], .3)
    ecorce(c); P = [c.maille(1620, angle=58, sans_bas=-.5)]; radicelles(P, C[8:-8], W[8:-8], 10, 5); finit("racine_arc", P, col=[cb((-8.0, -.2, 1.4), (2.6, 2.4, 2.9)), cb((8.0, .2, 1.4), (2.6, 2.4, 2.9)), cb((-6.0, -.5, 4.2), (1.9, 1.6, 2.8)), cb((6.0, .5, 4.2), (1.9, 1.6, 2.8)), cb((0, 0, 6.5), (10.5, 1.8, 1.7))], pv=7, budget=2000, us=.8, portee=2.2)
@element
def racine_pilier():
    c = Champ((-4.6, -4.6, -.8), (4.6, 4.6, 20.6), .14, ECORCE); Z = np.linspace(-.6, 20.4, 9); C, W = toron(c, [(.55 * math.sin(z * .4), .45 * math.cos(z * .33) - .3, z) for z in Z], [1.9, 1.35, 1.0, .85, .80, .85, 1.0, 1.35, 1.95], 6, 1.5, 8); r = R_(4)
    for k in range(2):
        for i in range(7):
            a = i / 7 * 6.283 + r.normal(0, .2); L = r.uniform(2.6, 4.2); d = A(math.cos(a), math.sin(a), 0); g = (lambda z: z) if k == 0 else (lambda z: 19.9 - z); o = C[0 if k == 0 else -1] * A(1, 1, 0); c.chaine([o + d * .9 + A(0, 0, g(3.6)), o + d * 1.5 + A(0, 0, g(1.5)), o + d * L * .75 + A(0, 0, g(.35)), o + d * L + A(0, 0, g(-.5))], [.42, .55, .40, .16], .4)
    ecorce(c); P = [c.maille(1880, angle=58, sans_bas=-.35).vire(lambda c, n: c[:, 2] > 20.35)]; radicelles(P, C[6:-3], W[6:-3], 8, 15); finit("racine_pilier", P, col=[cc((0, 0, 1.3), 2.0, 2.6), cc((.2, -.2, 10), 1.15, 15), cc((0, 0, 18.8), 2.0, 2.6)], pv=8, budget=2200, us=.8, portee=2.2)
@element
def racine_murale():
    """Racines plaquées : dos au plan y = 0 (à appuyer contre une paroi), 12 m de large."""
    c = Champ((-6.4, -1.9, -.7), (6.4, .5, 9.6), .10, ECORCE); r = R_(12); C, W = toron(c, [(-1.0, -.2, 9.4), (-.6, -.55, 7.6), (.2, -.7, 5.8), (-.1, -.6, 4.0), (-.6, -.75, 2.0), (-.9, -.6, -.4)], [.95, .85, .80, .72, .70, .85], 4, .9, 9)
    B = [([(.1, -.6, 6.2), (1.6, -.7, 5.6), (3.2, -.45, 5.4), (4.8, -.5, 4.4), (6.1, -.15, 4.5)], [.55, .48, .38, .28, .10]), ([(0, -.6, 4.6), (1.4, -.8, 3.4), (2.6, -.6, 1.7), (4.2, -.65, .9), (5.4, -.5, -.4)], [.55, .50, .42, .36, .25]), ([(-.6, -.5, 7.4), (-2.2, -.6, 6.7), (-3.6, -.4, 5.4), (-5.0, -.45, 5.2), (-6.2, -.15, 4.1)], [.5, .44, .36, .27, .1]), ([(-.4, -.6, 3.6), (-1.9, -.75, 3.0), (-3.2, -.5, 1.5), (-4.4, -.6, .7), (-5.2, -.4, -.4)], [.5, .45, .38, .32, .2]), ([(3.0, -.45, 5.4), (3.7, -.4, 6.7), (4.9, -.2, 7.6)], [.3, .2, .07]), ([(-3.4, -.4, 5.5), (-3.6, -.35, 7.0), (-4.8, -.15, 8.2)], [.3, .2, .07]), ([(2.5, -.6, 1.9), (2.0, -.7, .8), (1.6, -.6, -.4)], [.32, .27, .2])]
    for Q, w in B: c.chaine(Q, w, .22)
    ecorce(c, .7, .05); c.et(lambda X, Y, Z: Y - .28); P = [c.maille(1290, angle=58, sans_bas=-.35).vire(lambda c, n: (c[:, 1] > .12) & (n[:, 1] > .5))]
    for Q, w in B[:4]: radicelles(P, np.repeat(np.array(Q), 2, 0), np.repeat(w, 2), 2, int(Q[1][0] * 10) + 40, (.9, 1.9), -.3)
    finit("racine_murale", P, col=[cb((-.4, -.3, 4.6), (2.2, 1.6, 9.2)), cb((3.3, -.3, 3.2), (4.6, 1.2, 5.2)), cb((-3.5, -.3, 3.6), (4.4, 1.2, 6.2))], pv=5, budget=1500, us=.8, portee=1.6)

@element
def cocon():
    """Pendu par le haut ; une forme humaine repousse la soie de l'intérieur."""
    c = Champ((-.75, -.8, -2.6), (.75, .75, .1), .03, FIBRE); c.ell((0, 0, -1.55), (.52, .50, .86)); c.chaine([(0, 0, .05), (.02, 0, -.35), (0, 0, -.8)], [.10, .11, .28], .18); c.ell((.02, -.36, -1.10), (.15, .15, .19), euler(16), .07); c.ell((-.24, -.38, -1.42), (.10, .10, .13), None, .06); c.cap((.20, -.40, -1.45), (.16, -.50, -1.62), .06, .05, .06); c.ell((-.14, -.38, -2.02), (.16, .15, .16), None, .08); c.ell((.18, -.36, -1.98), (.15, .15, .17), None, .08)
    for s in (-1, 1): c.creuse((.02 + s * .055, -.56, -1.07), (.02 + s * .05, -.44, -1.08), .035, .03, .02)
    c.creuse((.02, -.58, -1.21), (.02, -.44, -1.20), .045, .04, .02); c.bosse(lambda X, Y, Z: .022 * np.sin(Z * 17 + 5 * np.arctan2(Y, X) * 1.0 + 2 * bruit(X, Y, Z, 1.5, 2)) + .02 * fbm(X, Y, Z, 2, 4)); c.creuse((.35, .55, -1.7), (.2, .25, -2.0), .16, .1, .03, CHAIR); P = [c.maille(610, angle=62, us=.3)]; r = R_(3)
    for i in range(9): a = i * .7 + r.normal(0, .2); d = A(math.cos(a), math.sin(a), 0); P.append(tube([d * r.uniform(.5, .95) + A(0, 0, r.uniform(-.05, .05)), d * .36 + A(0, 0, -.62), d * .52 + A(0, 0, -1.35), d * .40 + A(0, 0, -2.1)], [.022, .024, .022, .008], 3, FIBRE, .1, "pointe", "ouvert", i, us=.2))
    for i in range(5): a = r.uniform(0, 6.28); d = A(math.cos(a), math.sin(a), 0); q = d * r.uniform(.05, .3) + A(0, 0, -2.3); P.append(tube([q, q + d * .05 - A(0, 0, .22), q + d * .02 - A(0, 0, r.uniform(.4, .7))], [.03, .018, .006], 3, CHAIR, .1, "pointe", "ouvert", i, us=.1))
    finit("cocon", P, sol=False, col=[cc((0, 0, -1.55), .55, 1.8)], pv=2, budget=900, portee=.6)
@element
def oeufs():
    r = R_(17); c = Champ((-1.35, -1.25, -.2), (1.35, 1.25, 1.5), .034, CHAIR); S = [(0, 0, .55, 1.0), (.62, .1, .42, .78), (-.58, .2, .46, .85), (.15, -.62, .40, .75), (-.42, -.48, .33, .62), (.50, -.45, .26, .5), (.1, .65, .38, .7), (-.85, -.25, .24, .45), (.85, .55, .24, .45)]
    for i, (x, y, q, h) in enumerate(S): c.ell((x, y, q * .85), (.30 * h + .06, .30 * h + .06, .62 * h), euler(r.normal(0, 10) - y * 12, x * 14, 0), .05, OS if i % 3 != 2 else CHAIR)
    c.creuse((-.42, -.95, .72), (-.42, -.40, .42), .20, .15, .02, CHAIR); c.plus(lambda X, Y, Z: Z - .13 * np.exp(-((X ** 2 + Y ** 2) / 1.0) ** 2) + .05 - .05 * fbm(X, Y, X * 0, 1.2, 3), k=.10, mat=CHAIR); c.bosse(lambda X, Y, Z: .014 * (np.abs(bruit(X, Y, Z, 1.6, 4)) * -2 + .5)); P = [c.maille(640, angle=60, us=.2).vire(lambda c, n: (np.hypot(c[:, 0], c[:, 1]) > 1.2) | (n[:, 2] < -.5))]
    for i in range(13): a = r.uniform(0, 6.28); b = a + r.normal(0, .8); q = A(math.cos(a), math.sin(a), 0) * r.uniform(.9, 1.3); e = A(math.cos(b), math.sin(b), 0) * r.uniform(.1, .4) + A(0, 0, r.uniform(.6, 1.15)); m = (q + e) / 2 + A(0, 0, -.08); P.append(tube([q + A(0, 0, .02), m, e], [.03, .014, .02], 3, FIBRE, .1, "pointe", "ouvert", i, us=.1))
    finit("oeufs", P, col=[cc((0, 0, .45), .85, .9)], pv=1, us=.3, budget=900, portee=.5)
@element
def champignons():
    r = R_(19); P = []
    for i, (x, y, h, ra) in enumerate(((0, 0, 1.15, .42), (.42, .18, .75, .30), (-.40, .12, .85, .33), (.12, -.42, .55, .25), (-.28, -.34, .40, .19), (.50, -.26, .34, .16), (-.62, -.18, .28, .13))):
        inc = A(x * .25 + r.normal(0, .05), y * .25 + r.normal(0, .05), 0); T = [A(x, y, -.05), A(x, y, 0) + inc * .4 + A(0, 0, h * .5), A(x, y, 0) + inc + A(0, 0, h * .92)]; P.append(tube(T, [ra * .30, ra * .17, ra * .20], 5, OS, .1, "ouvert", "ouvert", i, 60, us=.1)); n = 9 if i < 3 else 7; k = P[-1]; P.append(tour([(ra * .16, -.02), (ra * .85, -.10 * ra - .02), (ra * 1.04, -.02), (ra * .92, ra * .28), (ra * .48, ra * .62), (0, ra * .74)][0 if i < 4 else 1:], n, GLACE, i, .05, angle=62, us=.1).bouge(euler(r.normal(0, 8) - inc[1] * 60, r.normal(0, 8) + inc[0] * 60), T[2])); P[-1].ao = .5
    P.append(eclat((.05, .05, .0), .42, 4, ROCHE, 8, (1.5, 1.2, .4), np.eye(3))); finit("champignons", P, col=[], pv=1, us=.3, budget=700, portee=.4)

def lunette(c, cx, cy, cz, r, h): pass
@element
def ile_roche():
    c = Champ((-16.5, -15.5, -24), (16.5, 15.5, 3.4), .30, ROCHE); r = R_(23)
    def f(X, Y, Z):
        th = np.arctan2(Y, X); q = np.hypot(X, Y * 1.08); R = 13.6 + 1.7 * np.sin(th * 2 + .6) + .9 * np.sin(th * 5 + 2) + 1.1 * bruit(X, Y, X * 0, .10, 2); haut = Z - .55 - .45 * bruit(X, Y, X * 0, .09, 5) - 1.3 * np.exp(-((X - 8) ** 2 + (Y - 7) ** 2) / 12); k = np.clip(-Z / 22, 0, 1.2); lat = q - R * (1 - k ** .62 * .97) + 2.2 * bruit(X, Y, Z * .3, .16, 6) * np.clip(-Z / 3, 0, 1); return np.maximum(haut, lat * .72)
    c.plus(f)
    for x, y, h, ra in ((-6, 3, 15, 3.6), (5.5, -4.5, 17.5, 3.4), (7, 4.5, 11, 3.0), (-4.5, -6.5, 12, 2.8), (-9, -2, 8, 2.2)): c.chaine([(x, y, -2), (x * .92, y * .92, -h * .55), (x * .85, y * .85, -h)], [ra, ra * .55, .2], 1.6)
    c.bosse(lambda X, Y, Z: np.clip(-Z * .8, .06, 1) * (.75 * (.32 - cellule(X * 1.5, Y * 1.5, Z * .55, .16, 2)) + .30 * fbm(X, Y, Z, .22, 7))); c.peint(lambda X, Y, Z: (Z > -.35) & (bruit(X, Y, X * 0, .13, 9) > .05), CENDRE); finit("ile_roche", [c.maille(2490, angle=42)], sol=False, col=[cc((0, 0, -1.1), 9.5, 3.3), cb((0, 0, -1.1), (22, 12, 3.3), 0), cb((0, 0, -1.1), (12, 21, 3.3), 0), cb((0, 0, -1.1), (21, 12, 3.3), 45), cb((0, 0, -1.1), (21, 12, 3.3), -45), cc((0, 0, -7), 7.5, 9)], pv=0, budget=2500, portee=6)
@element
def fragment_temple():
    r = R_(27); P = []; c = Champ((-7.4, -6.2, -7.6), (7.4, 6.2, .5), .14, ROCHE); c.plus(lambda X, Y, Z: np.maximum(Z + .22, (np.hypot(X, Y * 1.18) - (6.0 + .7 * np.sin(np.arctan2(Y, X) * 3 + 1)) * (1 - np.clip(-Z / 6.6, 0, 1.2) ** .75 * .95) + .9 * bruit(X, Y, Z, .3, 3)) * .7)); c.bosse(lambda X, Y, Z: .45 * (.32 - cellule(X, Y, Z * .6, .32, 1)) + .15 * fbm(X, Y, Z, .5, 5)); P.append(c.maille(760, angle=40))
    ys = np.linspace(-5.2, 5.2, 7)
    for i in range(6):
        x = -6.6
        while x < 6.5:
            w = r.uniform(1.5, 2.4); cx, cy = x + w / 2, (ys[i] + ys[i + 1]) / 2; x += w
            if math.hypot(cx, cy * 1.18) > 6.5 + .5 * math.sin(math.atan2(cy, cx) * 3 + 1): continue
            P.append(bloc((cx, cy, -.12 + r.normal(0, .03)), (w - .04, 1.70, .5), euler(r.normal(0, 1.1), r.normal(0, 1.1), r.normal(0, .8)), 1200 + len(P), LISSE, 4, .14, 1.0).vire(lambda c, n: n[:, 2] < -.6))
    for x, y, h, inc in ((-4.0, 2.7, 5.6, 1), (-1.1, 3.6, 3.1, -3), (2.0, 3.5, 6.4, 2), (4.4, 2.0, 1.5, 0)):  # colonnade brisée
        k = Champ((-1.0, -1.0, -.2), (1.0, 1.0, h + 1.2), .06, LISSE); k.plus(s_boite((0, 0, .15), (1.7, 1.7, .4), None, .04)); k.plus(s_cyl((0, 0, h / 2), .60, h, None, .52)); [k.moins(lambda X, Y, Z, z=z: np.maximum(np.abs(Z - z) - .035, .53 - np.hypot(X, Y))) for z in (1.6, 3.2, 4.8)]; k.et(lambda X, Y, Z: Z - h + .4 - .35 * X - .5 * fbm(X, Y, Z, .9, int(h * 3)), 0, ROCHE); k.bosse(lambda X, Y, Z: .02 * fbm(X, Y, Z, 1.4, 3) + np.clip(fbm(X, Y, Z, .7, 8 + int(h)) - .45, 0, .2)); P.append(k.maille(210, angle=45, sans_bas=.0).bouge(euler(inc, -inc, 0), (x, y, .1)))
    _m = appareil(4.6, 3.4, .8, 29, None, lambda x: 1.2 + 2.2 * max(0, (x + 2.3) / 4.6), ecl=4, lb=(.9, 1.7)); P += [q.bouge(rot("z", 96), (-5.0, -.9, .05)) for q in _m]; P.append(bloc((.5, 3.6, 5.15), (3.9, 1.0, .7), euler(0, 21, 2), 1300, LISSE, 6, .14))
    for i in range(7): a = i * .9; P.append(eclat((math.cos(a) * r.uniform(6.6, 7.6), math.sin(a) * r.uniform(5.2, 6), r.uniform(-3.5, .8)), r.uniform(.3, .85), 1310 + i, (LISSE, ROCHE)[i % 2], 8))
    P += [q.bouge(None, (0, 0, .1)) for q in gravats(5, lambda r: (r.normal(1, 2), -1 + r.normal(0, 1.6)), (.3, .8), 31)]; S = lambda s, t: (A(math.cos(6.283 * s) * (1.9 + .28 * t), -1.2 + math.sin(6.283 * s) * (1.9 + .28 * t), .16), A(0, 0, 1)); P += tresse(S, 0, 1, 6, 36, .16, .06, OR, ferme=True, enf=.06, us=.2)
    finit("fragment_temple", P, sol=False, col=[cc((0, 0, -.4), 5.4, 1.0), cb((0, 0, -.4), (11.6, 5.6, 1.0)), cc((0, 0, -2.3), 4.0, 3.2), cc((-4.0, 2.7, 2.6), .6, 5.2), cc((-1.1, 3.6, 1.3), .6, 2.6), cc((2.0, 3.5, 3.0), .6, 6.0), cc((4.4, 2.0, .6), .6, 1.2), cb((-5.0, -.9, 1.2), (.9, 4.6, 2.4), 6)], pv=0, budget=3000, portee=2.2)

@element
def anneau_runique():
    """Centré sur l'origine, dans le plan XY de Godot (axe Z)."""
    r = R_(33); P = []; n = 22; RR = 8.9; noms = "fuatharkgnistmolez"
    for i in range(n):
        if i in (5, 16): continue
        a = 360 / n * i; q = math.radians(a); off = r.normal(0, .06); d = A(math.cos(q), 0, math.sin(q)); L = 2 * math.pi * RR / n * (.97 if i not in (4, 6, 15, 17) else .82); g = bloc(d * (RR + off) + A(0, r.normal(0, .05), 0), (1.95 + .25 * (i % 2), 1.55 + .15 * (i % 2), L * 1.06), rot("y", -a + r.normal(0, .6)), 1400 + i, LISSE if i % 4 else ROCHE, 6, .10, 1.2); P.append(g)
        ch = ["f", "u", "th", "a", "r", "k", "g", "h", "n", "i", "t", "z", "s", "o", "m", "l", "e"][i % 17]; t = A(-math.sin(q), 0, math.cos(q)); yy = -.80 - .075 * (i % 2)
        P += rune(ch, lambda u, v: (d * (RR - .02 + (v - .5) * 1.25) - t * (u - .5) * .85 + A(0, yy, 0), A(0, -1, 0)), OR, .15, .07, .15, .10); P += rune(ch, lambda u, v: (d * (RR - .02 + (v - .5) * 1.25) + t * (u - .5) * .85 + A(0, -yy, 0), A(0, 1, 0)), OR, .15, .07, .15, .10) if i % 2 == 0 else []
    for s in (-1, 1):
        for ra, w in ((RR - .98, .20), (RR + 1.02, .22)):
            for a0, a1, m in ((95, 252, 15), (276, 430, 15)): th = np.radians(np.linspace(a0, a1, m)); P.append(ruban(np.stack([np.cos(th) * ra, th * 0 + s * .74, np.sin(th) * ra], 1), np.tile([0, s, 0], (m, 1)), w, .10, LISSE, .16, .4))
    for i in range(12):
        a = math.radians(360 / 12 * i + 8); d = A(math.cos(a), 0, math.sin(a)); 
        if i in (2, 3, 8, 9): continue
        P.append(tour([(.42, -.2), (.34, .3), (.14, .85), (0, 1.25 + .5 * (i % 2))], 5, OBSI if i % 2 else LISSE, i, .06).bouge(np.stack(repere(d), 1), d * (RR + 1.0)))
    for k, a0 in ((0, 5), (1, 16)):
        for j in range(4): a = math.radians(360 / n * a0 + r.normal(0, 5)); P.append(eclat(A(math.cos(a), 0, math.sin(a)) * (RR + r.normal(0, .9)) + A(0, r.normal(0, .5), 0), r.uniform(.3, .7), 1450 + j + 9 * k, LISSE, 9))
    col = [dict(t="boite", c=[RR * math.cos(math.radians(a)), RR * math.sin(math.radians(a)), 0], d=[2.2, 2.2, 1.6], ry=0) for a in range(0, 360, 20)]; finit("anneau_runique", P, sol=False, col=col, pv=0, budget=3000, portee=1.6)
@element
def cristal_noir():
    r = R_(37); P = []
    for i, (x, y, h, ra, ax, ay) in enumerate(((0, 0, 6.0, .85, 5, -6), (.95, .2, 4.1, .6, -6, 21), (-.85, .35, 3.6, .58, -12, -24), (.15, -.95, 3.0, .52, 27, 3), (-.55, -.75, 2.0, .4, 24, -28), (1.1, -.7, 1.7, .36, 22, 34), (-.2, 1.0, 2.7, .5, -28, 5), (1.5, .6, 1.3, .3, -16, 42), (-1.55, -.2, 1.4, .3, 6, -44))):
        n = 6 if i < 4 else 5; a = np.sort(np.arange(n) / n * 6.283 + r.uniform(-.25, .25, n)); k = r.uniform(.8, 1.2, n); V = np.concatenate([np.stack([np.cos(a) * ra * w * k, np.sin(a) * ra * w * k * .85, z + np.cos(a + i) * ra * s], 1) for z, w, s in ((-.6, .72, 0), (h * .45, 1.0, .25), (h * .80, .82, .55))] + [[[r.normal(0, ra * .25), r.normal(0, ra * .25), h]]]); F = []
        for l in range(2):
            for j in range(n): q = (l * n + j, l * n + (j + 1) % n, l * n + n + (j + 1) % n, l * n + n + j); F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
        F += [[2 * n + j, 2 * n + (j + 1) % n, 3 * n] for j in range(n)]; P.append(Piece(V, F, OBSI, angle=14, us=.1).bouge(euler(ax, ay), (x, y, 0)))
    for i in range(11): a = i * .57; d = r.uniform(1.5, 2.4); P.append(eclat((math.cos(a) * d, math.sin(a) * d, .08), r.uniform(.2, .5), 1500 + i, OBSI if i % 3 else ROCHE, 7, us=.1))
    P.append(eclat((.1, 0, -.15), 1.9, 1520, ROCHE, 12, (1, .85, .35), np.eye(3))); finit("cristal_noir", P, col=[cc((0, 0, 1.4), 1.3, 2.8), cc((-.2, 0, 4), .7, 3)], pv=4, us=.25, budget=700, portee=1.2, ao_min=.3)
@element
def pilier_lumiere():
    """Obélisque élancé fendu : l'âme de glace claire court dans la faille."""
    r = R_(39); P = [bloc((0, 0, .30), (3.6, 3.6, .75), rot("z", 2), 1530, LISSE, 6, .12), bloc((0, 0, .92), (2.7, 2.7, .65), rot("z", -3), 1531, LISSE, 6, .12)]
    P.append(tube([(0, 0, 1.0), (.03, 0, 6), (-.02, 0, 11), (0, 0, 15.4)], [.34, .30, .24, .02], 6, GLACE, .06, "pointe", "ouvert", 2, 40, us=.1)); P[-1].ao = .9
    for s in range(3):
        a = 120 * s + 30; d = A(math.cos(math.radians(a)), math.sin(math.radians(a)), 0); z = 1.15
        for k, h in enumerate((3.0, 3.4, 3.2, 2.6)):
            H = h * (1.0 if not (s == 1 and k == 3) else .55); w = 1.0 - .17 * k; P.append(bloc(d * (.80 - .13 * k + r.normal(0, .02)) + A(0, 0, z + H / 2), (.62 * w + .12, 1.05 * w + .1, H - .05), rot("z", a + r.normal(0, 1)) @ rot("y", -1.6), 1540 + k + 5 * s, LISSE, 6, .14)); n = d; t = A(-d[1], d[0], 0); zc = z + H / 2; 
            if k < 3: P += tresse(lambda u, v: (d * (1.17 - .195 * k) + t * v * .24 * w + A(0, 0, z + .35 + (H - .7) * u), n), 0, 1, 2, 14, .13 * w, .06, OR, enf=.09, us=.15)
            z += h
    for i in range(5): a = i * 1.26; P.append(eclat((math.cos(a) * r.uniform(.6, 1.1), math.sin(a) * r.uniform(.6, 1.1), 13.8 + i * .5), .22 + .06 * (i % 3), 1560 + i, (LISSE, GLACE)[i % 2], 8, (.8, .8, 1.4)))
    P += [q for i in range(4) for q in [tour([(.30, 0), (.26, .5), (.10, 1.0), (0, 1.5)], 5, LISSE, i, .05).bouge(euler(math.sin(1.57 * i + .8) * 14, -math.cos(1.57 * i + .8) * -14), (math.cos(1.57 * i + .8) * 1.75, math.sin(1.57 * i + .8) * 1.75, .55))]]; finit("pilier_lumiere", [fonds(p) for p in P], col=[cb((0, 0, .6), (3.4, 3.4, 1.2)), cc((0, 0, 7.5), 1.15, 13)], pv=6, us=.35, budget=1500, portee=1.4)
@element
def oeil_pierre():
    c = Champ((-3.9, -1.9, -.4), (3.9, 1.7, 7.6), .055, ROCHE); O = A(0, 0, 3.55)
    c.plus(lambda X, Y, Z: np.maximum(np.hypot(X, Z - 3.55) - 3.35 - .35 * bruit(X, X * 0, Z, .35, 2), np.abs(Y - .1) - .72 + .05 * np.hypot(X, Z - 3.55)) * .9); c.plus(s_boite((0, .15, .2), (3.6, 2.3, 1.2), None, .1), k=.3)
    am = lambda X, Z, w, h: np.maximum(np.hypot(X, Z - 3.55 + h) - w, np.hypot(X, Z - 3.55 - h) - w)  # amande
    c.moins(lambda X, Y, Z: np.maximum(am(X, Z, 2.75, 1.45), Y + .20), None, None, .10); c.plus(lambda X, Y, Z: np.maximum(np.abs(am(X, Z, 2.92, 1.45)) - .22, np.abs(Y + .62) - .30) * .8, None, None, .14, LISSE)
    c.plus(lambda X, Y, Z: np.maximum(np.abs(am(X, Z - .0, 3.32, 1.55)) - .10, np.abs(Y + .52) - .22) * .8, (-3, -1.4, 3.4), (3, .2, 7.5), .08, LISSE)
    c.plus(s_ell((0, .38, 3.55), (1.75, 1.30, 1.55)), None, None, .0, LISSE); c.moins(lambda X, Y, Z: np.maximum(np.abs(np.hypot(X, Z - 3.55) - .98) - .07, Y + .3), None, None, .03); c.moins(lambda X, Y, Z: np.maximum(np.hypot(X / 1.0, (Z - 3.55) / 1.9) - .34, Y + .45), None, None, .03, OBSI); c.peint(lambda X, Y, Z: (np.hypot(X, Z - 3.55) < .92) & (np.hypot(X, Z - 3.55) > .40) & (Y < -.3), OR)
    for i in range(12): a = i / 12 * 6.283 + .26; d = A(math.cos(a), 0, math.sin(a)); c.creuse(O + d * .44 + A(0, -.98, 0), O + d * .88 + A(0, -.86, 0), .035, .05, .02)
    for i in range(16):  # rayons gravés sur le pourtour
        a = i / 16 * 6.283; d = A(math.cos(a), 0, math.sin(a)); c.creuse(O + d * 2.85 + A(0, -.62, 0), O + d * 3.4 + A(0, -.55, 0), .07, .09, .03) if abs(math.sin(a)) > .3 else None
    c.chaine([(-1.9, -.85, 3.05), (-2.05, -.95, 2.2), (-1.8, -.85, 1.2), (-1.95, -.8, .5)], [.09, .15, .13, .08], .06, OBSI); c.bosse(lambda X, Y, Z: .03 * fbm(X, Y, Z, .8, 4) + np.clip(fbm(X, Y, Z, .42, 15) - .5, 0, .3) * np.clip((np.hypot(X, Z - 3.55) - 2.4) * .8, 0, 1)); c.moins(s_plan((2.2, 0, 6.0), (-.75, .1, -.65)), None, None, 0); p = c.maille(2280, angle=50, sans_bas=-.2); r = R_(5); P = [p] + gravats(8, lambda r: (r.uniform(-3, 3), -1.7 + r.normal(0, .4)), (.35, .9), 21); finit("oeil_pierre", [fonds(q) for q in P], col=[cb((0, .1, 3.5), (6.4, 1.5, 4.6)), cb((0, .1, 3.5), (4.6, 1.4, 6.9)), cb((0, .15, .4), (3.6, 2.3, .8))], pv=0, budget=2500, portee=1.2)

@element
def ygg_tronc():
    """Souche de l'arbre-monde : 160 m, contreforts, salle creuse ouverte en -y (avant, +Z dans Godot), sommet arraché."""
    p = .85; c = Champ((-33, -33, -3), (33, 33, 166), p, ECORCE); r = R_(45); ax = lambda z: (3.2 * np.sin(z * .021), 2.6 * np.sin(z * .017 + 1)); Ra = lambda z: 11.5 + 11 * np.exp(-np.clip(z, 0, 999) / 11) + 2.2 * np.exp(-((z - 150) / 22) ** 2) - z * .012
    def corps(X, Y, Z):
        cx, cy = ax(Z); cx, cy = cx - ax(0)[0], cy - ax(0)[1]; x, y = X - cx, Y - cy; th = np.arctan2(y, x); q = np.hypot(x, y); v = .020 * Z; R = Ra(Z); amp = 1 + 1.4 * np.exp(-np.clip(Z, 0, 999) / 14); cote = np.abs(np.sin(th * 4.5 + v * 4.5 + .8 * bruit(X, Y, Z, .012, 2))) ** .8; fin = np.abs(np.sin(th * 11 + v * 11 + 1.5 * bruit(X, Y, Z, .03, 4))) ** .7; return (q - R + amp * (2.4 * (1 - cote) - 1.0) + .9 * (1 - fin)) * .62
    c.plus(corps)
    for i in range(11):  # racines-contreforts, on laisse libre l'avant
        a = -90 + 24 + i * 31.2 + r.normal(0, 4); a = math.radians(a); d = A(math.cos(a), math.sin(a), 0); s = A(-d[1], d[0], 0) * r.normal(0, 5); L = r.uniform(27, 31); c.chaine([d * 11 + A(0, 0, 30), d * 14.5 + A(0, 0, 15), d * 19 + s * .4 + A(0, 0, 6.5), d * 25 + s * .8 + A(0, 0, 2.2), d * L + s + A(0, 0, -2)], [2.6, 3.9, 3.8, 2.7, 1.2], 2.6)
    salle = s_ell((0, 0, 5), (11.5, 11.5, 17)); c.moins(lambda X, Y, Z: salle(X, Y, Z) + 1.2 * bruit(X, Y, Z, .08, 5), (-15, -15, -3), (15, 15, 26), .8, BOIS)
    porte = lambda X, Y, Z: np.maximum(np.hypot(X + .8 * np.sin(Z * .25), np.maximum(Z - 7.5, 0) * .62) - 6.3 - .5 * bruit(X, Y, Z, .12, 3), Y - 2); c.moins(porte, (-12, -33, -3), (12, 3, 24), .6)
    c.moins(lambda X, Y, Z: .35 - Z, (-13, -33, -3), (13, 13, .4)) if 0 else None
    for x, z, R0 in ((9, 74, 5.0), (-10, 104, 4.5), (6, 128, 3.8)):  # moignons de branches
        s = 1 if x > 0 else -1; c.chaine([(s * 4, 0, z - 9), (s * 12, 1, z - 2), (s * 20, 2, z + 4)], [R0 * 1.25, R0, R0 * .75], 2.5)
    c.moins(lambda X, Y, Z: -(19.0 + 2.0 * cellule(X, Y * 1.5, Z * 1.5, .18, 1) * 2 - np.abs(X)), None, None, .0, BOIS)
    c.moins(lambda X, Y, Z: -(Z - 138 - 24 * cellule(X * 1.0, Y * 1.0, Z * .12, .085, 2) - .55 * X + 6 * bruit(X, Y, X * 0, .05, 7)), (-33, -33, 110), (33, 33, 166), 0, BOIS) if 0 else c.moins(lambda X, Y, Z: 138 + 26 * cellule(X, Y, Z * .10, .085, 2) + .5 * X + 6 * bruit(X, Y, X * 0, .05, 7) - Z, (-33, -33, 110), (33, 33, 166), 0, BOIS)
    c.moins(lambda X, Y, Z: np.hypot(X - 3, (Y + 1) * 1.1) - 7.5 + .8 * bruit(X, Y, Z, .1, 2) + np.clip(128 - Z, 0, 99), (-20, -20, 120), (20, 20, 166), .5, BOIS); c.moins(lambda X, Y, Z: np.hypot((X + 7) * .9, (Z - 52) * .32) - 3.2 + np.where(Y < 0, 0, 9), (-14, -22, 38), (0, 0, 66), 1.0, BOIS)
    c.bosse(lambda X, Y, Z: .9 * fbm(X, Y, Z * .4, .06, 8) + .35 * bruit(X, Y, Z * .5, .22, 3)); q = c.maille(8900, angle=62, sans_bas=-1.6, garde=.05); q.per = 4.0; col = []
    for i in range(12):
        a = -90 + 30 * i
        if i == 0: continue
        w = 6.6 if i not in (1, 11) else 6.0; ra = 14.8; a2 = a + (4 if i == 1 else (-4 if i == 11 else 0)); col.append(cb((ra * math.cos(math.radians(a2)), ra * math.sin(math.radians(a2)), 10), (w, w + 1.4, 20), a2))
    col += [cc((0, 0, 60), 13, 84), cc((3, 1, 125), 12, 46), cb((0, -15, 24), (14, 7, 10))]
    for i in range(11): a = math.radians(-90 + 24 + i * 31.2); col.append(cb((23.5 * math.cos(a), 23.5 * math.sin(a), 2.4), (9, 5, 4.8), math.degrees(a)))
    finit("ygg_tronc", [q], col=col, pv=0, budget=9000, us=.8, portee=9)
@element
def ygg_branche():
    """Origine à l'attache, s'étend sur 90 m vers -y (+Z dans Godot) en se relevant."""
    c = Champ((-21, -92, -8), (21, 4, 26), .52, ECORCE); r = R_(47); M = [(0, 3, -2), (1, -14, 1), (-1.5, -30, 2), (2, -47, 6), (.5, -63, 9.5), (-2, -77, 15), (0, -90, 19)]; C, W = toron(c, M, [5.2, 4.2, 3.5, 2.8, 2.1, 1.3, .55], 5, 1.2, 6, .3)
    for Q, w in (([(1.0, -26, 2), (8, -36, 5), (13, -47, 5), (19, -57, 9)], [2.2, 1.7, 1.2, .5]), ([(-1, -40, 4), (-8, -50, 9), (-12, -62, 11), (-18, -70, 17)], [2.0, 1.5, 1.0, .45]), ([(1, -60, 9), (7, -69, 10), (10, -79, 14)], [1.3, .9, .4]), ([(1, -20, 0), (-6, -27, -3), (-12, -30, -2)], [1.8, 1.1, .5])): c.chaine(Q, w, 1.0)
    c.bosse(lambda X, Y, Z: .30 * (np.abs(bruit(X, Y * .4, Z, .14, 3)) * -2 + .6) + .22 * fbm(X, Y, Z, .12, 5)); P = [c.maille(1830, angle=60)]
    for q, d, L, ra in (((19, -57, 9), (.8, -.6, .3), 9, .45), ((-18, -70, 17), (-.7, -.6, .5), 9, .42), ((10, -79, 14), (.5, -.8, .4), 9, .38), ((-12, -30, -2), (-1, -.1, .2), 8, .45), ((13, -47, 5), (.6, -.2, -.8), 9, .5), ((-8, -50, 9), (-.4, -.1, -.9), 10, .55), ((0, -47, 4), (.2, .1, -1), 9, .6), ((2, -30, 0), (.3, -.1, -1), 11, .7), ((-1, -88, 18.5), (-.4, -.9, .2), 7, .4), ((-2, -76, 15), (-.8, -.4, .2), 8, .42), ((7, -69, 10), (.9, .1, .1), 7, .4)): P.append(tube(chemin(q, d, L, 6, r, .22, -.10), np.array([1.5, 1.05, .8, .55, .35, .03]) * ra, 5, ECORCE, .14, "pointe", "ouvert", int(L * 7 + ra * 100), 70, per=4.0))
    P[0].per = 4.0; finit("ygg_branche", P, sol=False, col=[cb((0, -7, 0), (8, 18, 7.6)), cb((0, -24, 1.6), (6.4, 18, 6.0)), cb((.4, -41, 4.2), (5, 18, 5)), cb((1, -57, 8), (4, 16, 4.4)), cb((-.8, -72, 12.5), (3, 16, 5)), cb((7.5, -36, 4.6), (4, 18, 3.6), 30), cb((-7, -50, 8), (3.6, 18, 4), -28)], pv=0, budget=2500, us=.8, portee=6)

if __name__ == "__main__": lance(sys.argv[1:])
