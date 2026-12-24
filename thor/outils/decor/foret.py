"""Forêt des pendus : arbres morts, maison longue, palissade, totem."""
from formes import *
R_ = np.random.default_rng

def chemin(p, d, L, k, r, noue=.25, chute=0.0):
    P = [np.asarray(p, float)]; d = nor(d); s = L / (k - 1)
    for i in range(k - 1): d = nor(d + r.normal(0, noue, 3) + A(0, 0, chute)); P.append(P[-1] + d * s * r.uniform(.8, 1.2))
    return np.array(P)
def ramure(P, p, d, L, ra, niv, r, spec, chute=0.0):
    """spec[niv] = (côtés, points, enfants, rapport de longueur)."""
    n, k, nb, rap = spec[niv]; Q = chemin(p, d, L, k, r, .30 if niv else .22, chute); R = ra * (1 - np.linspace(0, 1, k) ** 1.1 * .86); R[0] *= 1.35; P.append(tube(Q, R, n, ECORCE, .14, "pointe", "ouvert", r.integers(9999), 75, us=.6))
    if niv + 1 < len(spec):
        for i in range(nb):
            t = r.uniform(.28, .97) * (k - 1); j = min(int(t), k - 2); q = Q[j] + (Q[j + 1] - Q[j]) * (t - j); T = nor(Q[j + 1] - Q[j]); e = nor(np.cross(T, r.normal(size=3))); ramure(P, q, T * .55 + e + A(0, 0, .15), L * rap * r.uniform(.6, 1.15) * (1.15 - t / k * .6), np.interp(t, range(k), R) * .62, niv + 1, r, spec, chute)
def tronc(P, R, racines, seed, pas, cible, vrille=2.2, cotes=5, relief=.10, noeuds=5, creux=None, coupe=None, bas=-.4, souches=(), marge=1.2):
    """Tronc tordu en champ : cannelures vrillées, contreforts de racines, nœuds et creux."""
    r = R_(seed); P = np.asarray(P, float); R = np.asarray(R, float); rac = []
    for i in range(racines): a = i / racines * 6.283 + r.normal(0, .25); L = R[0] * r.uniform(2.2, 3.8); b = a + r.normal(0, .5); d, e = A(math.cos(a), math.sin(a), 0), A(math.cos(b), math.sin(b), 0); rac.append(([d * R[0] * .3 + A(0, 0, R[0] * 1.9), d * R[0] * 1.0 + A(0, 0, R[0] * .6), d * R[0] * 1.5 + e * L * .35 + A(0, 0, R[0] * .16), d * R[0] * 1.5 + e * L * .8 + A(0, 0, -R[0] * .32)], [R[0] * .42, R[0] * .42, R[0] * .27, R[0] * .08]))
    m = max(R[0] * (1.5 + 3.8 * .85), np.abs(P[:, :2]).max() + R.max() * 1.6); lo, hi = A(-m, -m, bas - pas * 3), A(m, m, P[:, 2].max() + R[-1] * 2 + marge); lo[:2] = np.maximum(lo[:2], np.minimum.reduce([P[:, :2].min(0) - R.max() * 1.7] + [np.array(q)[:, :2].min(0) - R[0] * .5 for q, _ in rac] + [np.array(q)[:, :2].min(0) - .5 for q, _ in souches])); hi[:2] = np.minimum(hi[:2], np.maximum.reduce([P[:, :2].max(0) + R.max() * 1.7] + [np.array(q)[:, :2].max(0) + R[0] * .5 for q, _ in rac] + [np.array(q)[:, :2].max(0) + .5 for q, _ in souches])); c = Champ(lo, hi, pas, ECORCE)
    c.chaine(P, R, R[0] * .15)
    for q, w in rac: c.chaine(q, w, R[0] * .35)
    for q, w in souches: c.chaine(q, w, R[0] * .20)
    Z0 = P[:, 2]; o = np.argsort(Z0)
    for i in range(noeuds): t = r.uniform(.12, .8) * (len(P) - 1); j = int(t); q = P[j] + (P[min(j + 1, len(P) - 1)] - P[j]) * (t - j); a = r.uniform(0, 6.28); w = np.interp(t, range(len(P)), R); c.plus(s_boule(q + A(math.cos(a), math.sin(a), 0) * w * .85, w * .38), q - w * 2.2, q + w * 2.2, w * .3)
    def cannele(X, Y, Z): cx, cy, w = np.interp(Z, Z0[o], P[o, 0]), np.interp(Z, Z0[o], P[o, 1]), np.interp(Z, Z0[o], R[o]); th = np.arctan2(Y - cy, X - cx); return relief * w * (np.abs(np.sin(th * cotes / 2 + Z * vrille * .5 + .9 * bruit(X, Y, Z, .5, 3))) ** .7 * -1.2 + .6) + .10 * w * fbm(X, Y, Z, 1.0 / R[0], seed)
    c.bosse(cannele)
    if creux: [c.creuse(*q) for q in creux]
    if coupe: c.et(coupe, 0, BOIS)
    return c.maille(cible, angle=55, sans_bas=bas, us=1.0)
def esquilles(P, c, ra, n, h, seed, haut=(0, 0, 1)):
    """Fibres arrachées à la cassure."""
    r = R_(seed); B = np.stack(repere(haut), 1)
    for i in range(n): a = i / n * 6.283 + r.normal(0, .3); d = B @ A(math.cos(a), math.sin(a), 0); q = A(*c) + d * ra * r.uniform(.45, .85); P.append(planche(q - B[:, 2] * h * .35, q + B[:, 2] * h * r.uniform(.3, 1) + d * h * .12, ra * r.uniform(.35, .6), ra * .13, d, BOIS, 1, (0, h * .35), seed + i, .0, .3, effile=(1, .35)))

PENDU_T = ([(0, 0, -.3), (.1, .05, 1.2), (.45, -.15, 2.8), (.25, -.5, 4.4), (-.35, -.35, 5.9), (-.55, .1, 7.2), (-.2, .4, 8.6)], [.95, .74, .62, .56, .50, .42, .30])
@element
def arbre_pendu():
    r = R_(21); P = [tronc(*PENDU_T, 7, 4, .06, 1180, creux=[((.55, -1.1, 3.2), (.42, -.2, 3.3), .22, .30, .1), ((.6, -1.0, 2.6), (.42, -.2, 2.6), .12, .2, .1)], souches=[([(-.35, -.35, 5.8), (-1.2, -.5, 6.7), (-2.2, -.3, 7.2)], [.34, .26, .17]), ([(.3, -.45, 4.5), (1.2, -.9, 5.6), (2.2, -1.1, 6.2)], [.32, .25, .18]), ([(-.5, .1, 7.1), (.3, .7, 8.2), (1.1, 1.2, 9.0)], [.26, .2, .14])])]
    S = [(5, 8, 5, .50), (4, 4, 3, .55), (3, 3, 0, 0)]
    for p, d, L, ra in (((-2.1, -.3, 7.15), (-1, .05, .22), 5.0, .18), ((2.1, -1.08, 6.15), (1, -.25, .20), 5.4, .19), ((1.0, 1.15, 8.9), (.7, .7, .7), 4.4, .15), ((-.2, .4, 8.5), (-.25, .3, 1), 4.2, .24), ((-.45, -.2, 6.3), (-.3, -1, .30), 4.4, .20), ((-.5, .2, 7.5), (-.7, .8, .35), 3.8, .16)): ramure(P, p, d, L, ra, 0, r, S, -.055)
    finit("arbre_pendu", P, col=[cc((.2, -.1, 2.0), .8, 4.0), cc((-.2, -.2, 6), .6, 4)], pv=5, brise="arbre_pendu_b", budget=3500, portee=2)
@element
def arbre_pendu_b():
    r = R_(22); P = [tronc(*PENDU_T, 7, 4, .06, 850, coupe=lambda X, Y, Z: Z - 2.7 - .5 * X - .5 * fbm(X, Y, Z, 1.1, 5) - .9 * cellule(X * 2.2, Y * 2.2, Z * .4, .8, 1) + .4)]; esquilles(P, (.4, -.1, 2.6), .6, 8, 1.3, 31)
    L = np.array([(1.6, -1.0, .55), (3.0, -1.4, .62), (4.8, -1.5, .55), (6.4, -1.1, .75), (7.8, -.6, 1.2)]); P.append(tube(L, [.55, .52, .46, .36, .24], 9, ECORCE, .12, "casse", "casse", 4, 60)); esquilles(P, (1.4, -.95, .55), .45, 6, .9, 41, (-1, .3, 0)); S = [(5, 6, 3, .5), (4, 4, 3, .5), (3, 3, 0, 0)]
    for p, d, LL, ra in (((4.6, -1.5, .7), (.6, .8, .9), 3.6, .19), ((5.8, -1.2, .8), (.7, -1.0, .35), 3.8, .18), ((7.7, -.6, 1.2), (1, .3, .25), 3.0, .2), ((7.0, -.9, 1.0), (.3, .7, .8), 2.6, .14)): ramure(P, p, d, LL, ra, 0, r, S, -.05)
    finit("arbre_pendu_b", P, col=[cc((.2, -.1, 1.2), .8, 2.4), cb((4.3, -1.35, .55), (5.6, 1.0, 1.1), -2)], pv=0, budget=3500, portee=2)
AM = ([(0, 0, -.3), (.05, 0, 1.4), (-.12, .1, 3.2), (.1, .22, 5.0), (.35, .12, 6.8), (.25, -.1, 8.4)], [.60, .44, .37, .31, .24, .15])
@element
def arbre_mort_a():
    r = R_(33); P = [tronc(*AM, 5, 14, .045, 620, vrille=1.1, noeuds=6)]; S = [(5, 5, 4, .55), (4, 4, 3, .5), (3, 3, 0, 0)]
    for z, a, L, ra in ((3.6, 20, 2.6, .13), (4.6, 205, 3.2, .15), (5.5, 100, 2.8, .13), (6.3, 300, 2.7, .12), (7.0, 160, 2.2, .10), (7.7, 40, 1.9, .09)): q = A(np.interp(z, A(*[p[2] for p in AM[0]]), [p[0] for p in AM[0]]), np.interp(z, [p[2] for p in AM[0]], [p[1] for p in AM[0]]), z); ramure(P, q, (math.cos(math.radians(a)), math.sin(math.radians(a)), .75), L, ra, 0, r, S)
    ramure(P, (.25, -.1, 8.3), (-.1, -.1, 1), 2.7, .14, 0, r, S); finit("arbre_mort_a", P, col=[cc((0, .05, 3), .42, 6)], pv=4, brise="arbre_mort_a_b", budget=2200, portee=1.5)
@element
def arbre_mort_a_b():
    r = R_(34); P = [tronc(*AM, 5, 14, .045, 420, vrille=1.1, noeuds=2, coupe=lambda X, Y, Z: Z - 1.5 + .7 * X - .8 * cellule(X * 2.5, Y * 2.5, Z * .4, 1, 1) + .2)]; esquilles(P, (0, 0, 1.5), .36, 7, .9, 32); P.append(tube([(-.8, .7, .32), (-2.4, 1.3, .36), (-4.2, 1.7, .38), (-6.2, 2.2, .7)], [.35, .33, .27, .16], 7, ECORCE, .12, "casse", "casse", 4, 60)); esquilles(P, (-.7, .66, .33), .28, 5, .6, 42, (1, -.4, 0)); S = [(5, 5, 3, .5), (4, 4, 3, .5), (3, 3, 0, 0)]
    for p, d, LL, ra in (((-3.4, 1.5, .5), (-.6, -.8, .7), 2.4, .12), ((-4.4, 1.75, .5), (-.5, .9, .7), 2.6, .12), ((-6.1, 2.2, .7), (-1, .2, .3), 2.6, .14)): ramure(P, p, d, LL, ra, 0, r, S, -.05)
    finit("arbre_mort_a_b", P, col=[cc((0, 0, .7), .42, 1.4), cb((-3.4, 1.4, .35), (5.4, .7, .7), 164)], pv=0, budget=2200, portee=1.5)
BM = ([(0, 0, -.3), (-.1, .05, 1.2), (-.35, 0, 2.8), (-.3, .1, 4.6), (0, .15, 6.4)], [.72, .58, .52, .47, .40])
@element
def arbre_mort_b():
    r = R_(35); P = [tronc(*BM, 6, 24, .05, 880, vrille=1.6, creux=[((-.9, -.8, 1.5), (-.25, 0, 1.6), .24, .34, .1), ((-.8, -.8, 2.2), (-.3, 0, 2.3), .16, .28, .1)], coupe=lambda X, Y, Z: Z - 6.2 + .9 * X - 1.3 * cellule(X * 2.0, Y * 2.0, Z * .3, .9, 1) + .5)]; esquilles(P, (-.05, .15, 6.2), .42, 9, 1.8, 36); S = [(5, 5, 3, .45), (4, 3, 0, 0)]
    for z, a, L, ra in ((3.4, 10, 2.0, .17), (4.4, 190, 2.4, .17), (5.2, 80, 1.6, .13)): ramure(P, (-.3, .05, z), (math.cos(math.radians(a)), math.sin(math.radians(a)), .45), L, ra, 0, r, S)
    finit("arbre_mort_b", P, col=[cc((-.2, .05, 3.2), .58, 6.4)], pv=4, brise="arbre_mort_b_b", budget=1500, portee=1.5)
@element
def arbre_mort_b_b():
    P = [tronc(*BM, 6, 24, .05, 620, vrille=1.6, noeuds=2, coupe=lambda X, Y, Z: Z - 1.3 - .6 * X - .9 * cellule(X * 2.0, Y * 2.0, Z * .4, .9, 1) + .2)]; esquilles(P, (-.1, .05, 1.3), .48, 8, 1.0, 37); P.append(tube([(1.0, -.6, .45), (2.6, -.9, .47), (4.6, -.8, .42)], [.50, .48, .42], 9, ECORCE, .12, "casse", "casse", 4, 60)); esquilles(P, (4.7, -.8, .42), .36, 7, 1.0, 43, (1, .05, 0)); esquilles(P, (.9, -.6, .45), .38, 6, .7, 44, (-1, .1, 0)); P.append(tube([(2.8, -.6, .8), (3.2, .1, 1.5), (3.0, .6, 1.9)], [.16, .1, .06], 5, ECORCE, .15, "pointe", "ouvert", 3))
    finit("arbre_mort_b_b", P, col=[cc((-.05, .05, .7), .6, 1.4), cb((2.8, -.75, .45), (3.8, .9, .9), -3)], pv=0, budget=1500, portee=1.5)

@element
def souche():
    r = R_(5); P = [tronc([(0, 0, -.3), (.03, 0, .7), (.08, .05, 1.5)], [.62, .52, .46], 6, 44, .04, 560, vrille=.8, noeuds=2, coupe=lambda X, Y, Z: Z - .85 - .35 * X - .5 * cellule(X * 2, Y * 2, Z * .5, 1, 1) - .1 * fbm(X, Y, Z, 2, 3) + .12)]; esquilles(P, (.05, .03, .82), .42, 7, .55, 45); finit("souche", P, col=[cc((0, 0, .4), .58, .85)], pv=2, budget=700, portee=.8)
@element
def racines_sol():
    r = R_(8); P = []
    for i in range(6):
        y = (i - 2.5) * .42 + r.normal(0, .12); Q = [(-2.6 + r.uniform(0, .9), y * 1.6 + r.normal(0, .2), -.15)]; n = 8
        for k in range(1, n): Q.append((-2.6 + 5.1 * k / (n - 1), y * (1 - 1.5 * math.sin(k / (n - 1) * 3.14 + i * .35)) + r.normal(0, .2), (-.08 if k in (n - 1,) else .10 + .30 * abs(math.sin(k * 1.3 + i * 1.7)) * (.5 + .5 * math.sin(k / (n - 1) * 3.14))) + .02))
        ra = r.uniform(.12, .24); P.append(tube(Q, ra * np.array([.6, .9, 1, 1.05, .95, .8, .6, .3]), 6 if i < 4 else 5, ECORCE, .15, "pointe", "ouvert", i, 70))
        if i < 5: P.append(tube(chemin(Q[4], (.6, (-1) ** i, .05), 1.4, 4, r, .3, -.12), [ra * .6, ra * .45, ra * .3, ra * .1], 4, ECORCE, .15, "pointe", "ouvert", i + 20, 70))
    P = [p.vire(lambda c, n: c[:, 2] < -.12) for p in P]; finit("racines_sol", P, col=[cb((0, 0, .15), (4.4, 1.1, .32))], pv=2, budget=900, portee=.6)

def _corps_pendu(c, z, k=1.0):
    """Corps enveloppé, pieds en bas ; z = haut du crâne."""
    c.ell((0, -.05, z - .13), (.115, .14, .16), euler(24)); c.cap((0, 0, z - .28), (0, .02, z - .40), .075, None, .04); c.ell((0, .02, z - .58), (.25, .15, .22), None, .06); c.cap((0, .02, z - .6), (0, .02, z - 1.0), .175, .165, .08, plat=((0, 1, 0), .8)); c.chaine([(0, .02, z - 1.0), (.01, -.03, z - 1.38), (0, .03, z - 1.75), (.01, -.06, z - 1.92)], [.185, .125, .085, .055], .06, plat=((0, 1, 0), .9))
    for s in (-1, 1): c.chaine([(s * .22, .02, z - .48), (s * .21, -.06, z - .78), (s * .06, -.17, z - .92)], [.075, .065, .05], .05)
@element
def pendu():
    r = R_(4); c = Champ((-.42, -.36, -5.2), (.42, .36, -2.7), .017, FIBRE); _corps_pendu(c, -2.98); c.bosse(lambda X, Y, Z: .010 * np.abs(np.sin(Z * 26 + X * 9 + 3 * bruit(X, Y, Z, 1.5, 2))) - .006 + .012 * fbm(X, Y, Z, 2.2, 5)); P = [c.maille(500, angle=60, us=.5)]
    P.append(tube([(0, 0, 0), (.01, .01, -.9), (-.01, 0, -1.9), (0, .02, -3.05), (0, .07, -3.24)], .022, 5, FIBRE, .1, "plat", "plat", 1, us=.2)); a = np.linspace(0, 6.283, 9); P.append(tube(np.stack([np.cos(a) * .10, np.sin(a) * .105, -3.31 + .03 * np.sin(a)], 1), .028, 4, FIBRE, .08, "ouvert", "ouvert", 2, us=.2))
    for z, ra, rb in ((-3.62, .30, .21), (-3.86, .27, .23), (-4.12, .21, .19), (-4.36, .155, .16), (-4.62, .125, .13)): tl = r.normal(0, .08); P.append(tube(np.stack([np.cos(a) * ra, np.sin(a) * rb - .01, z + tl * np.cos(a)], 1), .017, 3, ECORCE, .1, "ouvert", "ouvert", int(z * -100), us=.2))
    for i in range(6): t = r.uniform(0, 6.28); z = r.uniform(-4.75, -3.8); q = A(math.cos(t) * .13, math.sin(t) * .11, z); L = r.uniform(.3, .65); P.append(ruban([q, q + A(math.cos(t) * .10, math.sin(t) * .10, -L * .5), q + A(math.cos(t) * .06, math.sin(t) * .12, -L)], [(math.cos(t), math.sin(t), .2)] * 3, [.10, .08, .02], .012, FIBRE, .004, .3))
    finit("pendu", P, sol=False, col=[cc((0, 0, -4.0), .28, 2.0)], pv=1, budget=900, portee=.5)

# ---------------------------------------------------------------- bâti de bois
def rondin(a, b, ra, seed, couche=BOIS, casse=(0, 0), n=6, k=3, us=.6):
    a, b = np.asarray(a, float), np.asarray(b, float); r = R_(int(seed) & 0xffff); t = np.linspace(0, 1, k); P = a + (b - a) * t[:, None]; P[1:-1] += r.normal(0, ra * .22, (k - 2, 3)); return tube(P, ra * r.uniform(.88, 1.1, k), n, couche, .07, "casse" if casse[1] else "plat", "casse" if casse[0] else "plat", seed, 55, us=us)
def _maison(brise):
    r = R_(61); P = []; L, l, hm, hf = 7.0, 2.9, 1.75, 5.9; X = np.linspace(-6.7, 6.7, 8); debout = (lambda x: x < -2.2) if brise else (lambda x: True)
    ext = lambda x, s: 1.0 + .06 * (1 - (x / 7) ** 2)  # murs légèrement bombés, à la viking
    # soubassement de pierres
    for s in (-1, 1):
        x = -7.0
        while x < 6.9:
            w = r.uniform(.8, 1.5); w = min(w, 7.0 - x + .1)
            if not (s < 0 and -4.6 < x + w / 2 < -2.5): P.append(bloc((x + w / 2, s * l * 1.0 * ext(x, s), .20), (w * 1.02, .75, r.uniform(.5, .8)), euler(r.normal(0, 3), r.normal(0, 3), r.normal(0, 4)), len(P) + 600, ROCHE if r.random() < .6 else LISSE, 3, .2))
            x += w
        for y in (-1.95, -.65, .65, 1.95): P.append(bloc((s * 7.0, y, .18), (.75, 1.3, .65), euler(r.normal(0, 3), r.normal(0, 3), r.normal(0, 4)), len(P) + 600, ROCHE, 3, .2))
    # poteaux, madriers verticaux
    for i, x in enumerate(X):
        for s in (-1, 1):
            if s < 0 and i in (): continue
            h = hm if debout(x) else r.uniform(.5, 1.3); y = s * l * ext(x, s); P.append(rondin((x, y, 0), (x + r.normal(0, .04), y - s * .04, h + .15), .15, 100 + i + 10 * s, casse=(0, h < hm), k=2, n=6))
        if i in (1, 3, 4, 6):  # poteaux intérieurs
            for s in (-1, 1): h = 3.7 if debout(x) and not (i == 4) else r.uniform(.9, 2.0); P.append(rondin((x, s * 1.35, 0), (x + r.normal(0, .06), s * 1.35, h), .17, 130 + i + 10 * s, casse=(0, h < 3.7), k=2 if h < 3 else 3)); 
            if debout(x) and i != 4: P.append(planche((x, -2.0, 3.55), (x, 2.0, 3.6), .24, .20, (0, 0, 1), BOIS, 2, (.05, .05), 150 + i, .02))
    for s in (-1, 1):
        x = -6.9
        while x < 6.9:
            w = r.uniform(.36, .52); xc = x + w / 2; x += w
            if s < 0 and -4.5 < xc < -2.65: continue
            t = r.random(); h = hm + r.normal(0, .05)
            if not debout(xc): h = r.uniform(.4, 1.3) if t > .3 else 0
            elif t < .07: h = 0
            elif t < .22: h *= r.uniform(.45, .8)
            if s > 0 and 1.2 < xc < 3.4: h *= .45
            if h > .3: y = s * l * ext(xc, s) + r.normal(0, .02); P.append(planche((xc, y, .1), (xc + r.normal(0, .03), y - s * .03, h), w * .96, .09, (0, s, 0), BOIS, 1, (0, .25 if h < hm - .2 else .02), len(P), .0))
    # pignons
    for sx in (-1, 1):
        if brise and sx > 0:
            for y in (-2.2, -1.2, .4, 1.5): P.append(planche((6.95, y, .1), (6.95 + r.normal(0, .1), y, r.uniform(.6, 1.8)), .45, .09, (1, 0, 0), BOIS, 1, (0, .3), len(P), 0))
            continue
        y = -2.75
        while y < 2.7:
            w = r.uniform(.40, .55); yc = y + w / 2; y += w; h = hf - .25 - abs(yc) * (hf - hm + .1) / 3.05; t = r.random()
            if sx > 0 and t < .35: h *= r.uniform(.35, .75)
            P.append(planche((sx * 6.85, yc, .1), (sx * 6.88, yc + r.normal(0, .02), h), w * .96, .09, (sx, 0, 0), BOIS, 2 if h > 3 else 1, (0, .3 if t < .35 else .02), len(P), .01))
        for s in (-1, 1):  # planches de rive croisées, têtes de dragon
            a, b = A(sx * 7.12, s * 3.35, hm - .55), A(sx * 7.12, -s * .62, hf + .95); P.append(planche(a, b, .10, .42, nor(np.cross(b - a, (1, 0, 0))), BOIS, 3, (.05, .02), 180 + s, .02, courbe=(0, 0, -.12))); P.append(tete_dragon(165, BOIS).bouge(None, (0, 0, -.35)).bouge(None, e=.72).bouge(rot("z", 90 if s > 0 else -90), (0, 0, 0)).bouge(rot("x", s * 28), b))
        P += tresse(lambda a, t: (A(sx * 7.18, 0, 0) + (A(0, 3.1, hm - .2) * (1 - a) + A(0, .1, hf + .15) * a) + A(0, 0, .13 * t), A(sx, 0, 0)), 0, 1, 2, 8, .09, .05, BOIS, enf=.03)
    # charpente
    for i, x in enumerate(X):
        for s in (-1, 1):
            if not debout(x): continue
            if i in (4, 5) and s > 0:  # chevrons rompus tombés vers l'intérieur
                P.append(planche((x, s * 3.25, hm - .35), (x + .2, s * 1.9, 3.1), .17, .20, (1, 0, 0), BOIS, 2, (0, .5), 200 + i, .02)); P.append(planche((x + .3, 1.5, .15), (x - .5, -.8, 2.0), .17, .20, (1, 0, 0), BOIS, 2, (.4, .1), 210 + i, .02)); continue
            P.append(planche((x, s * 3.3, hm - .42), (x, -s * .1, hf + .05), .17, .22, (1, 0, 0), BOIS, 2, (.05, 0), 200 + i + 20 * s, .03))
    if brise: P.append(rondin((-7.3, 0, hf), (-2.0, .1, hf - .35), .17, 230, casse=(0, 1), k=4)); P.append(rondin((-1.2, .5, 2.6), (3.6, -.6, .3), .17, 231, casse=(1, 0), k=3)); P.append(rondin((1.5, 1.4, .25), (6.2, .8, .3), .17, 232, casse=(1, 1), k=3))
    else: P.append(rondin((-7.3, 0, hf), (.9, .05, hf - .28), .17, 230, casse=(0, 1), k=5)); P.append(rondin((7.3, 0, hf), (3.7, -.05, hf - .15), .17, 231, casse=(0, 1), k=3)); P.append(rondin((.2, .3, 3.9), (3.9, .9, .25), .17, 232, casse=(1, 1), k=3))
    for s in (-1, 1): P.append(rondin((-7.1, s * 2.0, 3.0), (-2.0 if brise else (1.2 if s > 0 else 7.1), s * 2.0, 2.96), .11, 240 + s, casse=(0, 1), n=5, k=4))
    # toiture
    for i in range(7):
        a, b = X[i] - (.45 if i == 0 else .02), X[i + 1] + (.45 if i == 6 else .02)
        for s in (-1, 1):
            if not debout(b): continue
            if s > 0 and i in (3, 4, 5) or (s < 0 and i == 4): continue
            tr = {(1, -1): [(1, 1), (0, 2), (1, 2)], (2, 1): [(1, 0), (1, 1)], (5, -1): [(0, 2)], (3, -1): [(1, 2), (1, 1)], (6, 1): [(0, 0)]}.get((i, s), [])
            e = lambda x_: .10 * math.sin(x_ * .8); P.append(pan((a, s * .02, hf + .22 - e(a)), (b, s * .02, hf + .22 - e(b)), (b, s * 3.62, hm - .60 + e(b) * .5), (a, s * 3.62, hm - .60 + e(a) * .5), 2, 3, .11, 260 + i + 30 * s, .10, .5 if tr else .22, manque=tr, gondole=.035))
    if brise:
        P.append(pan((-1.5, 1.8, 1.0), (2.2, 2.2, 1.5), (2.4, -.9, .35), (-1.3, -1.3, .2), 3, 3, .11, 300, .1, .6)); P.append(pan((2.6, -2.6, 1.3), (6.4, -2.4, 1.2), (6.2, .6, .2), (2.7, .3, .25), 3, 3, .11, 301, -.1, .7)); P.append(pan((3.2, 3.6, .15), (6.0, 3.9, .1), (5.9, 2.0, 1.1), (3.3, 1.8, 1.0), 2, 2, .11, 302, 0, .6))
    else: P.append(pan((-.2, 2.6, 2.0), (3.4, 2.6, 1.55), (3.5, .2, .30), (-.1, .0, .42), 3, 3, .11, 300, .1, .6)); P.append(pan((1.4, -.1, 1.5), (3.5, -.3, 1.7), (3.4, -2.2, .25), (1.5, -2.3, .3), 2, 2, .11, 301, -.1, .7))
    # foyer long, chaudron au sol, banc
    for i in range(7): P.append(eclat((-4.6 + i * .42, .35 * (-1) ** i, .1), .24, 310 + i, ROCHE, 6))
    P.append(tour([(0, 0), (.22, .03), (.36, .2), (.38, .40), (.33, .52), (.37, .56), (.30, .54), (.25, .2), (0, .12)], 8, FER, 3, .03, us=.3).bouge(euler(62, 0, 30), (-3.2, -.6, .28))); P.append(planche((-6.4, 2.2, .48), (-2.8, 2.25, .45), .55, .08, (0, 0, 1), BOIS, 2, (0, .1), 320))
    P.append(planche((-2.55, -2.95, .1), (-2.55, -2.93, 1.9), .2, .2, (0, 1, 0), BOIS, 1)); P.append(planche((-4.6, -2.95, .1), (-4.6, -2.93, 1.9), .2, .2, (0, 1, 0), BOIS, 1)); P.append(planche((-4.9, -2.95, 1.92), (-2.25, -2.95, 1.96), .24, .22, (0, 0, 1), BOIS, 1, (.05, .05))); P.append(planche((-4.45, -3.0, .05), (-3.6, -4.2, .12), .85, .08, (0, .3, 1), PLANCHES, 1, (0, .1), 330))
    return P
@element
def maison_longue(): finit("maison_longue", [fonds(p) for p in _maison(0)], col=[cb((-5.85, -2.95, .95), (2.4, .4, 1.9)), cb((2.25, -2.95, .95), (9.6, .4, 1.9)), cb((0, 2.95, .95), (14, .4, 1.9)), cb((-6.95, 0, 1.6), (.4, 5.9, 3.2)), cb((6.95, 0, 1.6), (.4, 5.9, 3.2)), cb((-6.95, 0, 4.2), (.35, 2.6, 2)), cb((2.0, 1.2, .55), (3.4, 2.4, 1.1), 0)], pv=7, brise="maison_longue_b", budget=4500, portee=2)
@element
def maison_longue_b(): finit("maison_longue_b", [fonds(p) for p in _maison(1)], col=[cb((-5.85, -2.95, .95), (2.4, .4, 1.9)), cb((2.25, -2.95, .4), (9.6, .4, .8)), cb((-4.6, 2.95, .95), (4.8, .4, 1.9)), cb((2.4, 2.95, .4), (9.2, .4, .8)), cb((-6.95, 0, 1.6), (.4, 5.9, 3.2)), cb((6.95, 0, .5), (.4, 5.9, 1.0)), cb((.6, .4, .4), (3.6, 3, .8)), cb((4.5, -1, .4), (3.6, 3, .8))], pv=0, budget=4500, portee=2)

def _cabane(brise):
    r = R_(71); P = []; a, b = 2.7, 2.3; H = lambda x, y: (2.5 - .30 * (x + a) - .12 * (y + b)) * (.45 if brise else 1)
    for k in range(9 if not brise else 5):
        z = .16 + k * .27
        for s in (-1, 1):
            for ax in (0, 1):
                zz = z + (.13 if ax else 0); L = a if ax == 0 else b; q = lambda t: (t, s * b) if ax == 0 else (s * a, t); T = [t for t in np.linspace(-L - .35, L + .35, 25) if zz < H(*q(t)) + .12 * math.sin(t * 7 + k * 2.1)]
                if ax == 0 and s < 0: groupes = [[t for t in T if t < -.55], [t for t in T if t > .55]] if z < 1.9 else [T]
                else: groupes = [T]
                for g in groupes:
                    if len(g) < 2 or g[-1] - g[0] < .35: continue
                    t0, t1 = g[0], g[-1]; P.append(rondin((*q(t0), zz), (*q(t1), zz + r.normal(0, .02)), .145 * r.uniform(.8, 1.08), len(P), BRULE, (t0 > -L - .3 and not (ax == 0 and s < 0 and abs(t0 - .55) < .4), t1 < L + .3 and not (ax == 0 and s < 0 and abs(t1 + .55) < .4)), 6, 2, .3))
    for x, h in ((-.62, 2.0), (.62, 1.75)): P.append(planche((x, -b, 0), (x, -b, h * (.5 if brise else 1)), .2, .26, (0, 1, 0), BRULE, 1, (0, .15), 90, 0, .3))
    if not brise:
        P.append(planche((-.9, -b, 2.05), (.8, -b, 1.85), .26, .2, (0, 0, 1), BRULE, 1, (0, .1), 91, 0, .3)); P.append(rondin((-3.2, 0, 3.9), (.3, .05, 3.55), .13, 92, BRULE, (0, 1), 6, 3, .3))
        for i, x in enumerate((-2.7, -1.7, -.6)):
            for s in (-1, 1): L = (1, .8, .55)[i] if s > 0 else 1; e = A(x, 0, 3.92 - .08 * i); c = A(x, s * 2.75, 2.15); P.append(planche(e, e + (c - e) * L, .12, .15, (1, 0, 0), BRULE, 1, (0, .4 if L < 1 else .05), 93 + i, 0, .3))
        P.append(pan((-3.1, -.05, 4.05), (-1.5, -.05, 4.0), (-1.4, -2.9, 2.2), (-3.1, -2.9, 2.2), 3, 3, .07, 95, .05, .8, BRULE, .04, ((2, 0), (1, 2)), .3)); P.append(planche((-2.7, 0, .1), (-2.7, 0, 3.8), .2, .2, (1, 0, 0), BRULE, 1, (0, 0), 96, 0, .3))
    for i in range(7 if not brise else 11): x, y = r.uniform(-1.9, 2.4), r.uniform(-1.8, 1.8); a_ = r.uniform(0, 6.28); P.append(planche((x, y, .12 + r.random() * .2), (x + math.cos(a_) * r.uniform(1, 2.2), y + math.sin(a_) * 1.6, r.uniform(.1, 1.1)), .14, .13, (0, 0, 1), BRULE, 1, (.2, .3), 110 + i, 0, .3))
    c = Champ((-2.6, -2.2, -.1), (2.6, 2.2, .7), .09, CENDRE); c.plus(lambda X, Y, Z: Z - .12 - .22 * np.exp(-((X - .6) ** 2 + Y ** 2) / 1.6) - .10 * fbm(X, Y, X * 0, .7, 4)); P.append(c.maille(130, angle=60).vire(lambda c, n: n[:, 2] < .1)); P += [os_long((.4, .3, .4), (.9, .1, .42), .035, OS, 4, 1), crane(150).bouge(None, e=.26).bouge(euler(-30, 20, 40), (1.1, .4, .36))]
    for i in range(8): x, y = r.normal(0, 1.4), r.normal(0, 1.2); P.append(eclat((x, y, .25), r.uniform(.12, .28), 130 + i, BRULE, 6, us=.2))
    return P
@element
def cabane_brulee(): finit("cabane_brulee", [fonds(p) for p in _cabane(0)], col=[cb((-1.75, -2.3, 1.0), (2.2, .35, 2.0)), cb((1.75, -2.3, .75), (2.2, .35, 1.5)), cb((-1.2, 2.3, 1.0), (3.2, .35, 2.0)), cb((1.7, 2.3, .6), (2.4, .35, 1.2)), cb((-2.7, 0, 1.15), (.35, 4.6, 2.3)), cb((2.7, 0, .5), (.35, 4.6, 1.0))], pv=5, brise="cabane_brulee_b", us=.3, budget=2200, portee=1.2)
@element
def cabane_brulee_b(): finit("cabane_brulee_b", [fonds(p) for p in _cabane(1)], col=[cb((-1.75, -2.3, .45), (2.2, .35, .9)), cb((0, 2.3, .45), (5.4, .35, .9)), cb((-2.7, 0, .5), (.35, 4.6, 1.0))], pv=0, us=.3, budget=2200, portee=1.2)

@element
def palissade():
    r = R_(81); P = []; x = -3.0; i = 0
    while x < 2.85:
        ra = r.uniform(.13, .20); x += ra; h = r.uniform(2.6, 3.4); an = r.normal(0, .035); P.append(tube([(x, r.normal(0, .03), -.1), (x + an * h * .5, .03, h * .55), (x + an * h, r.normal(0, .04), h), (x + an * h, 0, h + r.uniform(.4, .65))], [ra, ra * .97, ra * .90, .01], 6, ECORCE if i % 3 else BOIS, .09, "pointe", "ouvert", i, 45, us=.7)); x += ra + .015; i += 1
    for z in (.95, 2.25): P.append(rondin((-3.05, .24, z), (3.05, .22, z + r.normal(0, .06)), .085, 40 + int(z), BOIS, (1, 1), 5, 3))
    a = np.linspace(0, 6.283, 6)
    for x, z in ((-2.2, .95), (.5, .96), (-1.3, 2.25), (1.6, 2.24)): P.append(tube(np.stack([x + .05 * np.sin(a) + .06 * a / 6, .05 + np.cos(a) * .32, z + .14 * np.sin(a)], 1), .028, 3, FIBRE, .1, "ouvert", "ouvert", int(x * 9), us=.2))
    P.append(crane(150, seed=2).bouge(None, e=.27).bouge(euler(0, 8, -8), (.05, -.02, 3.05))); P.append(rondin((-1.2, 2.0, 0), (-1.0, .3, 2.0), .10, 60, BOIS, (0, 0), 5, 2)); finit("palissade", P, col=[cb((0, .05, 1.6), (6, .5, 3.3))], pv=3, brise="palissade_b", budget=900, portee=.9)
@element
def palissade_b():
    r = R_(82); P = []; x = -3.0; i = 0
    while x < 2.85:
        ra = r.uniform(.13, .20); x += ra; h = max(.25, 2.3 - 1.9 * math.exp(-((x - .2) / 1.4) ** 2) + r.normal(0, .3)); P.append(tube([(x, 0, -.1), (x + r.normal(0, .05), .03, h)], [ra, ra * .94], 6, ECORCE if i % 3 else BOIS, .09, "casse", "ouvert", i, 45, us=.7, casse=1.5)); x += ra + .015; i += 1
    for i in range(6): y = r.uniform(.6, 2.6) * r.choice([1, 1, -1]); a = r.normal(1.4, .5); q = A(r.uniform(-1.6, 1.8), y, .16); d = A(math.cos(a), math.sin(a), 0) * r.uniform(1.0, 1.6); P.append(tube([q - d, q + d * .7, q + d * 1.0], [.16, .15, .01], 6, ECORCE, .1, "pointe", "casse", i + 50, 45)); 
    P.append(rondin((-3.05, .24, .95), (-1.2, .22, .8), .085, 41, BOIS, (1, 1), 5, 2)); P.append(rondin((3.05, .24, .95), (1.6, .3, .6), .085, 42, BOIS, (1, 1), 5, 2)); finit("palissade_b", P, col=[cb((-2.3, .05, .8), (1.4, .45, 1.6)), cb((2.4, .05, .8), (1.2, .45, 1.6)), cb((0, 0, .2), (3.4, .4, .4))], pv=0, budget=900, portee=.9)

def roue(R, seed, casse=False):
    r = R_(seed); P = []; m = 12; a = np.linspace(0, 6.283 * (.72 if casse else 1), m + 1 if not casse else 9); P.append(tube(np.stack([a * 0, np.cos(a) * R, np.sin(a) * R], 1), .07, 4, BOIS, .05, "casse" if casse else "ouvert", "casse" if casse else "ouvert", seed, 40, plat=(1, 1)))
    P.append(tour([(0, -.16), (.09, -.15), (.13, -.05), (.13, .05), (.09, .15), (0, .16)], 7, BOIS, seed, .03).bouge(rot("y", 90)))
    for i in range(8):
        t = 6.283 * i / 8 + .2; L = R if t < 6.283 * .70 or not casse else R * r.uniform(.3, .7); P.append(planche((0, math.cos(t) * .08, math.sin(t) * .08), (0, math.cos(t) * L, math.sin(t) * L), .065, .05, (1, 0, 0), BOIS, 1, (0, .12 if L < R else 0), i + seed))
    return P
@element
def charrette():
    r = R_(91); P = []
    for i in range(6):
        y0 = -1.35 + (i == 3) * .7 ; P.append(planche((-.55 + i * .22, y0, 0), (-.55 + i * .22, 1.35 - (.5 if i == 1 else 0), 0), .205, .05, (0, 0, 1), BOIS, 2, (.05 + .2 * (i == 3), .05 + .2 * (i == 1)), i, .012))
    for y in (-1.0, 0, 1.0): P.append(planche((-.68, y, -.08), (.68, y, -.08), .10, .10, (0, 0, 1), BOIS, 1, (.02, .02), 20 + int(y)))
    for s in (-1, 1):
        P.append(planche((s * .62, 1.3, -.10), (s * .56, -3.0, -.04), .10, .10, (0, 0, 1), BOIS, 3, (.02, .3 if s > 0 else .05), 30 + s, .02, courbe=(0, 0, .12)))
        for y in (-1.2, -.4, .4, 1.2):
            if s > 0 and y > 1: continue
            P.append(planche((s * .66, y, -.1), (s * .74, y, .62), .06, .06, (0, 1, 0), BOIS, 1, (0, .05), 40 + int(y * 5)))
        for z in (.22, .46): P.append(planche((s * .70, -1.35, z), (s * .72, 1.35 if s < 0 else .5, z + .03), .16, .035, (1, 0, 0), BOIS, 2, (.05, .05 if s < 0 else .3), 50 + s + int(z * 10), .015))
    P.append(rondin((-1.0, .35, -.18), (1.0, .35, -.18), .055, 60, BOIS, (0, 0), 6, 2)); [p.bouge(euler(-9, 17, 0), (0, 0, .66)) for p in P]; P += [p.bouge(euler(0, 14, 0), (-.93, .35, .62)) for p in roue(.62, 3)]; P += [p.bouge(euler(0, 78, 15), (1.35, .75, .12)) for p in roue(.62, 4, True)]
    P.append(tour([(0, 0), (.22, .0), (.29, .22), (.29, .44), (.22, .66), (0, .64)], 8, BOIS, 5, .02).bouge(euler(90, 0, 40), (.2, 1.9, .27))); c = Champ((-.6, -.5, -.1), (.6, .5, .5), .035, FIBRE); c.ell((0, 0, .12), (.42, .30, .2)); c.ell((.25, .1, .16), (.22, .22, .2), None, .1); c.bosse(lambda X, Y, Z: .02 * fbm(X, Y, Z, 2, 3)); P.append(c.maille(90, angle=60).bouge(euler(0, 14, 20), (-.1, .5, .72))); finit("charrette", [fonds(p) for p in P], col=[cb((0, 0, .6), (1.6, 2.9, 1.1)), cb((1.35, .75, .12), (1.2, 1.3, .25))], pv=2, budget=1100, portee=.7)

@element
def puits():
    r = R_(95); P = []
    for k in range(3):
        n = 9
        for i in range(n):
            a = 360 / n * (i + .5 * (k % 2)) + r.normal(0, 1.5)
            if k == 2 and i in (2, 3): continue
            h = .36; P.append(bloc((1.02 * math.cos(math.radians(a)), 1.02 * math.sin(math.radians(a)), .15 + k * h), (.40 * r.uniform(.9, 1.15), .74, h * 1.03), euler(r.normal(0, 1.5), r.normal(0, 1.5), a), 700 + len(P), ROCHE if r.random() < .5 else LISSE, 3, .17))
    P.append(tour([(.82, .02), (0, .015)], 9, OBSI, 1).bouge()); P.append(tour([(.80, .9), (.84, .02)], 9, ROCHE, 1).vire(lambda c, n: (n * c)[:, :2].sum(1) > 0) if 0 else tour([(.84, .02), (.80, .9)][::-1], 9, ROCHE, 1))
    for s in (-1, 1): P.append(planche((s * 1.05, .1, .2), (s * 1.0, .1, 2.75), .19, .19, (0, 1, 0), BOIS, 2, (0, .03), 20 + s, .01)); P.append(planche((s * 1.0, .1, 2.2), (s * .5, .1, 2.85), .1, .1, (0, 1, 0), BOIS, 1, seed=25))
    P.append(rondin((-1.3, .1, 1.75), (1.35, .1, 1.72), .085, 30, BOIS, (0, 0), 6, 2)); P.append(planche((-1.25, .1, 2.8), (1.3, .1, 2.78), .16, .16, (0, 0, 1), BOIS, 1, seed=31)); P.append(tube([(1.3, .1, 1.72), (1.42, .1, 1.72), (1.44, .1, 1.42), (1.60, .1, 1.40)], .03, 4, FER, .05, "plat", "plat", us=.3))
    P.append(pan((-1.5, .1, 3.35), (1.5, .1, 3.3), (1.45, -.95, 2.55), (-1.5, -1.0, 2.5), 4, 2, .07, 40, .06, .4, manque=((3, 1),))); P.append(pan((-1.5, .1, 3.35), (.4, .1, 3.33), (.3, 1.2, 2.55), (-1.5, 1.2, 2.5), 3, 2, .07, 41, .06, .6)); [P.append(planche((s * 1.05, .1, 3.3), (s * 1.05, .1 + t * 1.05, 2.5), .07, .09, (1, 0, 0), BOIS, 1, seed=42)) for s in (-1, 1) for t in (-1, 1)]
    P.append(tube([(.1, .02, 1.78), (.1, -.02, 1.2), (.08, -.02, .75)], .022, 4, FIBRE, .1, "plat", "plat", us=.2)); P.append(tube([(.0, .1, 1.74), (.05, .1, 1.74), (.25, .1, 1.74)], .125, 6, FIBRE, .05, "plat", "plat", us=.2)); P.append(tour([(0, .34), (.15, .34), (.19, .68), (.16, .68), (.13, .40), (0, .40)], 7, BOIS, 5, .02).bouge(rot("x", 5), (.08, -.02, 0))); P += gravats(3, lambda r: (r.normal(.6, .5), -1.6), (.3, .5), 77)
    finit("puits", [fonds(p) for p in P], col=[cc((0, 0, .5), 1.25, 1.0), cb((0, .1, 2.9), (2.9, 1.8, .8))], pv=4, budget=1100, portee=.9)

@element
def totem():
    r = R_(97); P = []; P.append(tube([(0, 0, -.2), (.04, .02, 1.2), (-.03, 0, 2.6), (.03, .02, 3.9), (0, 0, 4.35)], [.21, .18, .165, .15, .11], 8, BOIS, .10, "casse", "ouvert", 1, 50)); P.append(crane_bete(330).bouge(None, e=1.25).bouge(euler(8), (0, -.10, 3.75)))
    P.append(rondin((-1.25, -.05, 3.15), (1.2, .0, 3.28), .065, 2, BOIS, (1, 1), 5, 3)); P.append(rondin((-.8, -.05, 2.15), (.85, .0, 2.05), .055, 3, BOIS, (1, 1), 5, 2)); a = np.linspace(0, 6.283, 7)
    for z in (3.2, 2.1, 1.2, .6): P.append(tube(np.stack([np.cos(a) * .22, np.sin(a) * .22, z + .07 * np.sin(a * 1 + z)], 1), .035, 3, FIBRE, .1, "ouvert", "ouvert", int(z * 9), us=.2))
    for i, (x, y, z, an) in enumerate(((-.02, -.24, 2.42, 0), (.05, -.25, 1.45, 12), (-.05, -.26, .85, -14))): P.append(crane(120, seed=i, machoire=False).bouge(None, e=.36).bouge(euler(-6, an * .6, an), (x, y, z)))
    for i, (x, z0, L) in enumerate(((-1.12, 3.15, .7), (-.62, 3.18, 1.0), (.55, 3.24, .8), (1.08, 3.26, .55), (.75, 2.06, .5), (-.72, 2.14, .6))):
        P.append(tube([(x, -.02, z0), (x + .02, -.03, z0 - L)], .014, 3, FIBRE, .1, "plat", "plat", i, us=.2)); q = A(x + .02, -.03, z0 - L)
        if i in (0, 2): P.append(crane(84, seed=i + 4, machoire=False).bouge(None, e=.27).bouge(euler(0, r.normal(0, 8), r.normal(0, 40)), q - A(0, 0, .26)))
        else: [P.append(tube([q + A(k * .04 - .02, 0, .05), q + A(k * .05 - .025, 0, .0), q + A(k * .09 - .045, .02, -.32), q + A(k * .10 - .05, .02, -.38)], [.036, .02, .02, .034], 4, OS, .1, 'plat', 'plat', i + k, us=.3)) for k in range(2)]
    for i, (x, z, w) in enumerate(((-.30, 3.12, .22), (.28, 3.18, .26), (.10, 2.0, .2))): P.append(ruban([(x, -.10, z), (x + .03, -.17, z - .5), (x - .04, -.10, z - 1.0 - .2 * i)], [(0, -1, .1)] * 3, [w, w * 1.2, w * .3], .03, FIBRE, .01, .4)); P.append(ruban([(x - .04, -.095, z - 1.0 - .2 * i), (x + .03, -.165, z - .5), (x, -.095, z)], [(0, 1, 0)] * 3, [w * .3, w * 1.2, w], .0, FIBRE, .01, .4))
    for i in range(6): t = i * 1.05; P.append(eclat((math.cos(t) * .42, math.sin(t) * .42, .08), r.uniform(.18, .3), 720 + i, ROCHE, 6)); 
    for i in range(2): t = i * 2.6 + .5; P.append(crane(84, seed=i + 8, machoire=False).bouge(None, e=.27).bouge(euler(r.normal(0, 25), r.normal(0, 25), i * 110), (math.cos(t) * .62, math.sin(t) * .62, -.02)))
    finit("totem", P, col=[cc((0, 0, 2.2), .28, 4.4)], pv=2, budget=1500, portee=.6)

if __name__ == "__main__": lance(sys.argv[1:])
