"""Asgard : temple, statues, armes géantes, cadavres, pont."""
from formes import *
R_ = np.random.default_rng

def _colonne(brise):
    c = Champ((-1.6, -1.6, -.3), (1.6, 1.6, 12.4), .05, LISSE); r = R_(5)
    c.plus(s_boite((0, 0, .22), (2.75, 2.7, .62), rot("z", 2), .06), k=0); c.plus(s_cyl((0, 0, .72), 1.22, .42)); c.plus(s_tore((0, 0, .98), 1.02, .16))
    z = .95
    for i, h in enumerate((2.2, 2.5, 2.1, 2.3, 1.55)):
        ra = .97 - z * .016; d = r.normal(0, .025, 2); c.plus(s_cyl((d[0], d[1], z + h / 2), ra, h - .05, euler(r.normal(0, .35), r.normal(0, .35)), ra - .03), (-1.4, -1.4, z - .2), (1.4, 1.4, z + h + .2)); z += h
    c.plus(s_cyl((0, 0, 11.35), .84, .7, None, 1.22)); c.plus(s_boite((0, 0, 11.88), (2.6, 2.55, .52), rot("z", -1.5), .05)); c.plus(s_tore((0, 0, 10.95), .84, .11))
    for a in (0, 90, 180, 270):
        q = rot("z", a + 45); c.plus(s_tore(q @ A(1.12, 0, 11.35), .17, .10, q @ rot("x", 90)), (-1.6, -1.6, 10.9), (1.6, 1.6, 11.9), .04)
    def erode(X, Y, Z):
        n = fbm(X, Y, Z, .55, 11); e = np.clip(n - .42, 0, 1) * 1.0; garde = np.minimum(np.abs(Z - 2.55), np.abs(Z - 9.3)); return .028 * fbm(X, Y, Z, 1.5, 3) + np.minimum(e, .30) * np.clip((garde - .75) * 2, .0, 1)
    c.bosse(erode); c.moins(s_plan((0, 0, 7.4), (.3, -.95, .15)), (-1.6, .74, 6.2), (1.6, 1.6, 8.6), .02)
    c.creuse((.9, -.9, 5.2), (.6, -1.1, 6.1), .28, .15, .05); c.creuse((-1.3, 1.2, .7), (-1.4, .6, 0), .3, .2)
    P = []
    if brise:
        c.et(lambda X, Y, Z: Z - 4.9 - .75 * X + .5 * Y - .55 * fbm(X, Y, Z, .5, 21) - .9 * cellule(X, Y, Z, .55, 2) - .25 * cellule(X, Y, Z, 1.3, 1), 0, ROCHE); P.append(c.maille(900, sans_bas=.0))
        d = Champ((-1.2, -1.2, -1.6), (1.2, 1.2, 1.6), .05, LISSE); d.plus(s_cyl((0, 0, 0), .9, 2.0)); d.bosse(lambda X, Y, Z: .03 * fbm(X, Y, Z, 1.4, 5) + np.clip(fbm(X, Y, Z, .6, 8) - .35, 0, .3)); d.et(lambda X, Y, Z: Z - .85 - .5 * fbm(X, Y, Z, .5, 3), 0, ROCHE); d.et(lambda X, Y, Z: -Z - .8 - .5 * fbm(X, Y, Z, .5, 9), 0, ROCHE); t = d.maille(300)
        P.append(t.bouge(euler(90, 0, 35), (2.0, -1.4, .68))); P += gravats(9, lambda r: (r.normal(.3, 1.5), -1.0 + r.normal(0, 1.3)), (.35, .95), 3)
    else: P.append(c.maille(1080, sans_bas=.0))
    ray = lambda z: .985 - z * .016
    P += tresse(surf_cyl(ray)(2.55, .50), 0, 1, 5, 45, .27, .095, manque=0, seed=2, ferme=True)
    if not brise: P += tresse(surf_cyl(ray)(9.3, .36), 0, 1, 5, 35, .20, .08, manque=0, seed=4, ferme=True)
    for zz in ((1.93, 3.17) if brise else (1.93, 3.17, 8.85)):
        th = np.arange(12) / 12 * 2 * np.pi; N = np.stack([np.cos(th), np.sin(th), th * 0], -1); P.append(ruban(N * ray(zz) + A(0, 0, zz), N, .13, .07, LISSE, us=.5, ferme=True))
    return P
@element
def colonne(): finit("colonne", _colonne(0), col=[cb((0, 0, .35), (2.7, 2.7, .7)), cc((0, 0, 6), 1.0, 12), cb((0, 0, 11.8), (2.5, 2.5, .8))], pv=5, brise="colonne_b", budget=1800)
@element
def colonne_b(): finit("colonne_b", _colonne(1), col=[cb((0, 0, .35), (2.7, 2.7, .7)), cc((0, 0, 2.3), 1.0, 4.6), cb((2.0, -1.4, .7), (2.0, 1.6, 1.4), 35)], pv=0, budget=1800)

@element
def colonne_couchee():
    P = []; r = R_(9)
    for i, (x, y, L, rz, rx) in enumerate(((-3.7, .1, 3.0, 4, 10), (-.1, -.25, 2.8, -7, 80), (3.5, .55, 2.6, 17, 200))):
        c = Champ((-1.15, -1.15, -2), (1.15, 1.15, 2), .05, LISSE); ra = .97 - i * .035; c.plus(s_cyl((0, 0, 0), ra, L, None, ra - .04)); c.plus(s_cyl((0, 0, -L / 2 + .1), ra + .06, .22)) if i == 0 else None
        c.bosse(lambda X, Y, Z: .03 * fbm(X, Y, Z, 1.4, 5 + i) + np.clip(fbm(X, Y, Z, .55, 8 + i) - .38, 0, .32)); s = 1 if i < 2 else -1
        c.et(lambda X, Y, Z: s * Z - L * .42 - .5 * fbm(X, Y, Z, .5, 3 + i) - .3 * X, 0, ROCHE)
        if i == 1: c.et(lambda X, Y, Z: -Z - L * .42 - .45 * fbm(X, Y, Z, .5, 13), 0, ROCHE)
        Q = [c.maille(330)]
        if i < 2: Q += tresse(surf_cyl(ra + .015)(-.45 if i == 0 else .15, .42), 0, 1, 4, 28, .25, .08, seed=i, ferme=True, enf=.05)
        for q in Q: P.append(q.bouge(rot("z", rz) @ rot("y", 90) @ rot("z", rx), (x, y, ra - .22 - .05 * i)))
    P += gravats(6, lambda r: (r.uniform(-5, 5), r.choice([-1, 1]) * r.uniform(.8, 1.7)), (.3, .7), 5); P = [fonds(p, -.1) for p in P]
    finit("colonne_couchee", P, col=[cb((-3.7, .1, .72), (3.0, 1.75, 1.45), 4), cb((-.1, -.25, .7), (2.6, 1.7, 1.4), -7), cb((3.5, .55, .65), (2.5, 1.65, 1.3), 17)], pv=4, budget=1500)

def frise(P, x0, x1, y, z, h, nb, seed=0, dos=False, manque=0, larg=.22, haut=.085, pas=7):
    s = -1 if not dos else 1; S = surf_plan((x0, y, z), (x1 - x0, 0, 0), (0, 0, h), (0, s, 0)); P += tresse(S, 0, 1, nb, nb * pas, larg, haut, manque=manque, seed=seed, enf=.12)
@element
def mur_temple():
    som = lambda x: 7.0 - (1.5 if x < -2.9 else 0) - (.9 if x < -1.4 else 0)
    P = appareil(8, 7, 1.05, 3, None, som, ecl=5, lb=(1.1, 2.3)); P.append(bloc((0, 0, 2.7), (7.7, .62, 5.3), None, 1, GRAVIER, 0))
    P.append(bloc((0, -.62, 3.62), (7.95, .22, 1.05), None, 5, LISSE, 1, .05, .4)); frise(P, -3.8, 3.8, -.735, 3.62, .33, 5, 1)
    for x in (-3.55, 3.5):
        for k, (z, h) in enumerate(((0.6, 1.25), (2.0, 1.5), (3.7, 1.7), (5.2, 1.1))): P.append(bloc((x, -.52, z), (.95, .75, h * 1.03), euler(0, 0, 1.5 * (-1) ** k), 40 + k + int(x), LISSE, 2, .12))
    finit("mur_temple", [fonds(p) for p in P], col=[cb((0, 0, 2.6), (8, 1.15, 5.2)), cb((1.1, 0, 6.05), (5.6, 1.1, 1.8)), cb((-3.55, -.5, 2.9), (.95, .8, 5.6)), cb((3.5, -.5, 2.9), (.95, .8, 5.6))], pv=8, brise="mur_temple_b", budget=1500)
@element
def mur_temple_b():
    som = lambda x: 1.0 + abs(x + .3) ** 1.35 * .85 + (.6 if x > 2 else 0)
    P = appareil(8, 6.2, 1.05, 3, None, som, ecl=6, lb=(1.1, 2.3)); P.append(bloc((-3.2, 0, 1.6), (1.5, .6, 3.1), None, 1, GRAVIER, 0)); P.append(bloc((3.1, 0, 1.6), (1.6, .6, 3.2), None, 2, GRAVIER, 0)); P.append(bloc((0, 0, .5), (5, .6, 1.0), None, 4, GRAVIER, 1))
    P += gravats(17, lambda r: (r.normal(-.2, 1.5), r.choice([-1, 1]) * abs(r.normal(.9, .9))), (.5, 1.25), 7)
    finit("mur_temple_b", [fonds(p) for p in P], col=[cb((-3.2, 0, 2.2), (1.6, 1.15, 4.4)), cb((3.2, 0, 2.3), (1.6, 1.15, 4.6)), cb((-1.9, 0, 1.0), (1.1, 1.15, 2)), cb((1.7, 0, 1.0), (1.2, 1.15, 2)), cb((0, 0, .5), (2.6, 1.15, 1.0))], pv=0, budget=1500)

def _voussoirs(P, c, r0, r1, ep, n, a0=0, a1=180, seed=0, y=0.0, lancette=1.0, manque=()):
    for i in range(n):
        if i in manque: continue
        a = math.radians(a0 + (a1 - a0) * (i + .5) / n); rm = (r0 + r1) / 2; w = math.radians(abs(a1 - a0) / n) * rm * 1.10; cle = i == n // 2; x, z = math.cos(a) * rm, math.sin(a) * rm * lancette + (.12 if cle else 0); tilt = math.degrees(math.atan2(math.sin(a) * lancette, math.cos(a)))
        P.append(bloc((c[0] + x, y - (.14 if cle else 0), c[2] + z), ((r1 - r0) * (1.28 if cle else 1), ep * (1.12 if i % 2 else 1.0) + (.2 if cle else 0), w), rot("y", -tilt), seed * 30 + i, LISSE, 3, .10))
@element
def mur_temple_fenetre():
    def trou(a, b):
        if b < 2.3 or a > 5.7: return None
        m = (max(a, 2.3) + min(b, 5.7)) / 2; w = 1.35 if m < 4.0 else 1.35 * math.sqrt(max(.12, 1 - ((m - 4.0) / 1.95) ** 2)); return (-w - .1, w + .1)
    som = lambda x: 7.0 - (1.3 if x > 2.8 else 0) - (.7 if x < -3.1 else 0)
    P = appareil(8, 7, 1.05, 12, trou, som, ecl=5, lb=(1.0, 2.1)); _voussoirs(P, (0, 0, 4.0), 1.30, 1.95, 1.35, 9, seed=3, lancette=1.12)
    for s in (-1, 1):
        for k, z in enumerate((2.75, 3.55)): P.append(bloc((s * 1.6, 0, z), (.62, 1.33 - .08 * k, .86), rot("z", s * 1.5), 80 + k + s, LISSE, 3, .1))
    P.append(bloc((0, -.05, 2.16), (3.9, 1.6, .42), None, 90, LISSE, 4, .16)); P.append(bloc((0, 0, 1.0), (7.6, .62, 2.0), None, 1, GRAVIER, 0)); P += [bloc((s * 2.9, 0, 3.4), (1.7, .6, 4.6), None, 1, GRAVIER, 0) for s in (-1, 1)]
    S = lambda s, t: (A(math.cos(math.pi * s) * (1.63 + .16 * t), -.70, 4.0 + math.sin(math.pi * s) * (1.63 + .16 * t) * 1.12), A(0, -1, 0)); frise(P, -1.7, 1.7, -.86, 2.16, .10, 4, 3, larg=.10, haut=.05, pas=6)
    for s in (-1, 1): P += tresse(surf_plan((s * 1.6, -.67, 2.4), (0, 0, 1.5), (.14, 0, 0), (0, -1, 0)), 0, 1, 2, 14, .13, .06, enf=.08)
    finit("mur_temple_fenetre", [fonds(p) for p in P], col=[cb((0, 0, 1.15), (8, 1.15, 2.3)), cb((-2.75, 0, 4.4), (2.5, 1.15, 4.2)), cb((2.75, 0, 4.2), (2.5, 1.15, 3.8)), cb((0, 0, 6.5), (4, 1.15, 1.0))], pv=6, brise="mur_temple_fenetre_b", budget=1800)
@element
def mur_temple_fenetre_b():
    def trou(a, b): return None if b < 2.3 else (-1.45, 1.45)
    som = lambda x: 4.4 - (x + 4) * .28 if x < 0 else 2.2 + max(0, x - 1.4) * .9
    P = appareil(8, 5.6, 1.05, 12, trou, som, ecl=5, lb=(1.0, 2.1)); _voussoirs(P, (0, 0, 4.0), 1.30, 1.95, 1.35, 9, seed=3, lancette=1.12, manque=(0, 1, 2, 3, 4, 5, 6)); P.append(bloc((-1.6, 0, 2.75), (.62, 1.33, .9), None, 80, LISSE, 3)); P.append(bloc((-1.6, 0, 3.6), (.62, 1.28, .9), None, 81, LISSE, 3)); P.append(bloc((-.7, -.05, 2.12), (2.3, 1.6, .42), rot("y", 3), 90, LISSE, 4, .16)); P.append(bloc((0, 0, 1.0), (7.6, .62, 1.9), None, 1, GRAVIER, 0))
    P += gravats(16, lambda r: (r.normal(1.0, 1.5), -abs(r.normal(1.1, .8)) * r.choice([1, 1, -1])), (.45, 1.1), 27)
    finit("mur_temple_fenetre_b", [fonds(p) for p in P], col=[cb((0, 0, 1.1), (8, 1.15, 2.2)), cb((-2.75, 0, 3.2), (2.5, 1.15, 1.9)), cb((3.2, 0, 2.8), (1.6, 1.15, 1.4))], pv=0, budget=1800)

@element
def arche_monument():
    P = []; r = R_(3)
    for s in (-1, 1):
        z = 0
        for k, (h, w, e) in enumerate(((1.1, 4.1, 3.7), (1.7, 3.3, 3.0), (1.5, 3.15, 2.85), (1.8, 3.05, 2.8), (1.4, 3.0, 2.75), (.7, 3.6, 3.2))):
            P.append(bloc((s * 5.0 + r.normal(0, .05), r.normal(0, .05), z + h / 2), (w, e, h * 1.02), euler(r.normal(0, .4), r.normal(0, .4), r.normal(0, 1.2)), 200 + k + s * 20, LISSE, 6, .09, 1.2)); z += h
        x = s * 5.0
        for sg in (-1, 1): P += tresse(surf_plan((x, sg * 1.50, 1.35), (0, 0, 5.9), (.78, 0, 0), (0, sg, 0)), 0, 1, 2.5, 22, .42, .17, seed=s + 5, enf=.14)
        for dx in (-1.22, 1.22): P.append(ruban([(x + dx, -1.46, z_) for z_ in (1.3, 3.2, 5.3, 7.3)], [(0, -1, 0)] * 4, .22, .13, enf=.12))
        P.append(bloc((x + s * .2, 0, 9.0), (3.0, 2.7, 1.9), None, 230 + s, LISSE, 5, .12)); P.append(bloc((x + s * .3, 0, 10.8), (2.3, 2.5, 1.9), rot("y", 2 * s), 240 + s, ROCHE, 6, .16))
        P.append(bloc((x - s * .9, 0, 12.15), (3.0, 2.4, 1.1), rot("y", s * 14), 250 + s, LISSE, 5, .15))
        d = tete_dragon(500, LISSE, 1.5).bouge(None, e=2.15).bouge(rot("z", s * 90) @ rot("x", 24), (s * 1.6, .0, 11.6)); P.append(d)
    _voussoirs(P, (0, 0, 8.05), 3.5, 5.0, 2.9, 13, seed=5, lancette=.98)
    Q = lambda i: (lambda u, v: (A(math.cos(math.radians(168 - i * 13)) * (3.85 + v * .75) + math.sin(math.radians(168 - i * 13)) * (u - .5) * .55, -1.66, 8.05 + (math.sin(math.radians(168 - i * 13)) * (3.85 + v * .75) - math.cos(math.radians(168 - i * 13)) * (u - .5) * .55) * .98), A(0, -1, 0)))
    for i, ch in enumerate("ragnarokthuna"): 
        if i != 6: P += rune(ch, Q(i), LISSE, .16, .12, enf=.12)
    P.append(bloc((0, -1.45, 13.1), (1.5, .6, 1.5), rot("y", 45), 270, LISSE, 3)); P += gravats(5, lambda r: (r.choice([-1, 1]) * r.uniform(2.6, 7), r.normal(0, 2)), (.5, 1.2), 33)
    finit("arche_monument", [fonds(p) for p in P], col=[cb((-5, 0, 4.1), (3.4, 3.1, 8.2)), cb((5, 0, 4.1), (3.4, 3.1, 8.2)), cb((-5.1, 0, 10), (3, 2.7, 3.6)), cb((5.1, 0, 10), (3, 2.7, 3.6)), cb((0, 0, 12.4), (7.4, 2.7, 1.9))], pv=0, budget=3500)

@element
def dalle_temple():
    r = R_(14); P = []; ys = [-4, -2.75, -1.35, .1, 1.45, 2.7, 4]
    for i in range(6):
        x = -4.0; h = ys[i + 1] - ys[i]
        while x < 3.9:
            w = r.uniform(1.1, 2.1); w = w if 4 - x - w > .6 else 4 - x; cx, cy = x + w / 2, (ys[i] + ys[i + 1]) / 2; d = math.hypot(cx - 1.1, cy + .6); x += w
            if d < .75: continue
            t = max(0, 1 - d / 2.6); u = nor(A(cx - 1.1, cy + .6, 0)); tilt = 15 * t + abs(r.normal(0, .7)); z = -.05 + .22 * t + r.normal(0, .025); R = np.eye(3)
            ax = np.cross(A(0, 0, 1), u); an = -math.radians(tilt); K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); R = np.eye(3) + math.sin(an) * K + (1 - math.cos(an)) * K @ K
            P.append(bloc((cx, cy, z), (w - .05, h - .05, .42), R @ rot("z", r.normal(0, .8)), 300 + len(P), LISSE if r.random() < .75 else ROCHE, 4, .16, 1.0).vire(lambda c, n: n[:, 2] < -.5))
    P += gravats(6, lambda r: (1.1 + r.normal(0, .5), -.6 + r.normal(0, .5)), (.35, .8), 9, enfonce=.5); n = 5; g = np.linspace(-3.9, 3.9, n); V = [(x, y, -.04) for y in g for x in g]; P.append(Piece(V, [f for i in range(n - 1) for j in range(n - 1) for f in ([i * n + j, i * n + j + 1, i * n + n + j + 1], [i * n + j, i * n + n + j + 1, i * n + n + j])], BOUE))
    finit("dalle_temple", P, col=[cb((0, 0, -.02), (8, 8, .36)), cb((1.1, -.6, .22), (2.2, 2.2, .3), 20)], pv=0, budget=900, portee=.9)

@element
def escalier():
    P = []; r = R_(4); n = 10; h, d = .28, .55; col = []
    for i in range(n):
        x = -4.55; y = -2.75 + d * (i + .5)
        while x < 4.5:
            w = r.uniform(1.6, 3.1); w = w if 4.55 - x - w > .9 else 4.55 - x; manq = i == n - 2 and x > 1.5 and x < 3; c = bloc((x + w / 2, y + r.normal(0, .03) + .12, h * (i + 1) - .22), (w * 1.0, d + .30, .44), euler(r.normal(0, .8), r.normal(0, .9), r.normal(0, .8)), 400 + len(P), LISSE if r.random() < .8 else ROCHE, 4 if r.random() < .5 else 3, .16, 1.0); x += w
            if not manq: P.append(c.vire(lambda c, n: (n[:, 2] < -.5)))
        col.append(cb((0, y + (n * d - d * (i + 1)) / 2 + .0, h * (i + .5)), (9.2, d * (n - i), h)))
    for s in (-1, 1):
        for k in range(4):
            y0 = -2.2 + k * 1.45; zt = .75 + k * .74; P.append(bloc((s * 4.98, y0, zt / 2 - .1), (.85, 1.5, zt + .2), euler(0, 0, r.normal(0, 1)), 460 + k + 7 * s, LISSE, 5, .13)); 
        P.append(bloc((s * 5.0, -2.75, .55), (1.2, 1.0, 1.35), rot("z", 6 * s), 480 + s, LISSE, 6, .12)); P += tresse(surf_plan((s * 5.0 - .3, -3.27, .55), (.6, 0, 0), (0, 0, .3), (0, -1, 0)), 0, 1, 1.5, 8, .12, .07, enf=.08); col.append(cb((s * 5, -1.5, .75), (.9, 2.6, 1.5))); col.append(cb((s * 5, 1.4, 1.5), (.9, 3.0, 3.0)))
    P.append(Piece([(-4.7, -2.7, -.1), (4.7, -2.7, -.1), (4.7, 2.75, 2.45), (-4.7, 2.75, 2.45), (-4.7, 2.95, -.1), (4.7, 2.95, -.1)], [[0, 1, 2], [0, 2, 3], [3, 2, 5], [3, 5, 4]], GRAVIER)); P += [bloc((x, 2.95, 1.2), (2.4, .5, 2.6), None, 495 + int(x), LISSE, 4, .15) for x in (-3.4, -1.1, 1.2, 3.45)]
    P += gravats(3, lambda r: (r.uniform(0, 4), -3.1 + r.normal(0, .3)), (.3, .6), 19); finit("escalier", [fonds(p) for p in P], col=col, pv=0, budget=1200)

def _epee_pierre(c, M):
    y, t = M[1], M[2] + .55; g = t - 2.6; c.plus(s_boite((0, y, g / 2 + .5), (.86, .28, g - .9), None, .05)); c.plus(s_boite((0, y, g), (2.9, .46, .46), None, .08)); [c.cap((s * 1.3, y, g), (s * 1.72, y, g - .28), .28, .2, .05) for s in (-1, 1)]; c.cap((0, y, g), (0, y, t), .2); c.ell((0, y, t + .1), (.46, .34, .34)); [c.moins(s_boite((0, y + s * .2, g / 2 + .9), (.24, .14, g - 1.8), None, .02)) for s in (-1, 1)]
def _pose_statue():
    V0, _ = corps_ange(); V, F = corps_ange(bras_d=(-12, 0, 10), avant_d=(-50, 0, 52), bras_g=(-12, 0, -10), avant_g=(-50, 0, -52), tete=(12, 0, 0)); V = V * 13.6 + A(0, .1, 1.15); g = (np.abs(V0[:, 0]) > .15) & (np.abs(V0[:, 0]) < .2) & (V0[:, 2] < .45) & (V0[:, 2] > .3) & (V0[:, 1] < 0); return V, F, V[g].mean(0) * A(0, 1, 1)
def _statue(corps_aussi=True, manteau=True):
    c = Champ((-3.9, -3.6, -.3), (3.9, 3.4, 14.6), .07, LISSE)
    V, F, M = _pose_statue(); print('mains', M.round(2))
    if corps_aussi: verse(c, V, F)
    _epee_pierre(c, M)
    V0, _ = corps_ange(); m = V[(V0[:, 2] > .76) & (V0[:, 2] < .80) & (V0[:, 1] < -.05) & (np.abs(V0[:, 0]) < .03)].mean(0); print("menton", m.round(2))
    for x, L in ((-.30, 1.0), (0, 1.75), (.30, 1.1)): c.chaine([(x * .6, m[1] + .1, m[2] + .02), (x, m[1] - .06, m[2] - .4), (x * 1.0, m[1] + .02, m[2] - .4 - L * .5), (x * .5, m[1] + .16, m[2] - .4 - L)], [.13, .21, .18, .05], .07)
    def cape(X, Y, Z):
        t = np.clip((11.5 - Z) / 10.4, 0, 1); w = 1.75 + 1.35 * t; pli = np.cos(X * 3.6 + 1.5 * t + .8 * np.sin(Z * .35)); y = .50 + 1.3 * t ** .8 + .24 * pli * (.35 + t) - .20 * (X / w) ** 2; bas = 1.0 + 1.9 * np.clip(bruit(X, X * 0, X * 0, .55, 9) + .1, 0, 1); return np.maximum(np.maximum(np.abs(Y - y) - .15, np.abs(X) - w - .25 * bruit(X * 0, Y * 0, Z, .35, 5)), np.maximum(Z - 11.6 + np.abs(X) * .25, bas - Z)) * .85
    if manteau: c.plus(cape, (-3.8, .1, .8), (3.8, 3.3, 11.8), 0)
    c.bosse(lambda X, Y, Z: .030 * fbm(X, Y, Z, .8, 4) + np.clip(fbm(X, Y, Z, .32, 31) - .55, 0, .3) * .5); return c
def _socle(P, n=0):
    for i in range(3): P.append(bloc((-2.35 + i * 2.35, 0, .42), (2.38, 5.0, .95), euler(0, 0, (i - 1) * .7), 500 + i + n, LISSE, 5, .11)); P.append(bloc((-1.95 + i * 1.95, .05, 1.02), (1.98, 4.2, .5), euler(0, 0, (1 - i)), 510 + i + n, LISSE, 4, .12))
    S = surf_plan((-3.2, -2.53, .45), (6.4, 0, 0), (0, 0, .28), (0, -1, 0)); P += tresse(S, 0, 1, 5, 40, .17, .08, enf=.1, seed=3)
@element
def statue_dieu():
    P = []; _socle(P); P += [_statue(False).maille(1300, angle=55, sans_bas=1.0), corps(*_pose_statue()[:2], 3900)]; finit("statue_dieu", [fonds(p) for p in P], col=[cb((0, 0, .6), (7, 4.9, 1.25)), cb((0, .2, 4.2), (4.2, 2.8, 6)), cb((0, .1, 9.2), (5.4, 2.6, 4.4)), cb((0, -.2, 12.3), (1.6, 1.8, 2))], pv=8, brise="statue_dieu_b", budget=6000, portee=2.5)
@element
def statue_dieu_b():
    P = []; _socle(P); c = _statue(); cut = lambda X, Y, Z: Z - 6.0 + .5 * X - .3 * Y - .7 * fbm(X, Y, Z, .3, 6) - .3 * cellule(X, Y, Z, .35, 1)
    c.et(cut, 0, ROCHE); P.append(c.maille(1900, angle=55, sans_bas=1.0)); c = _statue(True, False); c.moins(cut, None, None, 0, ROCHE); c.et(lambda X, Y, Z: Y - 3.3 + 0 * X, 0, ROCHE); q = c.maille(2700, angle=55).bouge(None, (0, 0, -9)); P.append(q.bouge(euler(80, 0, 0) @ rot("z", 158), (0, 0, 0)).bouge(euler(0, 6, 24), (2.2, -5.4, .95)).vire(lambda c, n: c[:, 2] < -.15))
    P += gravats(10, lambda r: (r.normal(1, 2.6), -3 + r.normal(0, 1.2)), (.4, 1.2), 15); finit("statue_dieu_b", [fonds(p) for p in P], col=[cb((0, 0, .6), (7, 4.9, 1.25)), cb((-.1, .2, 3.3), (4, 2.8, 4.4)), cb((2.6, -6.4, .9), (4.4, 6.0, 1.8), 24)], pv=0, budget=6000, portee=2.5)

@element
def statue_tete():
    c = Champ((-3.4, -3.9, -1.7), (3.4, 3.4, 5.4), .055, LISSE); k = 0
    c.ell((0, .25, 2.9), (2.0, 2.35, 2.45)); c.ell((0, -.55, 1.55), (1.62, 1.75, 1.75), None, .5); c.ell((0, -1.15, .35), (1.15, 1.15, 1.0), None, .5)  # crâne, face, menton
    c.cap((-1.05, -1.88, 2.72), (1.05, -1.88, 2.72), .42, None, .30); c.cap((0, -2.0, 2.75), (0, -2.42, 2.95), .30, .16, .25)
    for s in (-1, 1):
        c.creuse((s * .62, -2.55, 2.18), (s * .92, -2.05, 2.15), .40, .34, .22); c.ell((s * .74, -1.86, 2.16), (.42, .36, .27), rot("z", s * -12), .05); c.cap((s * .40, -2.13, 2.10), (s * 1.10, -1.92, 2.06), .055, .045, .03); c.cap((s * .42, -2.10, 1.97), (s * 1.08, -1.88, 1.93), .07, .05, .05)  # yeux clos
        c.chaine([(s * .16, -2.36, 2.68), (s * .62, -2.40, 2.72), (s * 1.12, -2.08, 2.55), (s * 1.38, -1.6, 2.3)], [.16, .19, .17, .1], .10); c.ell((s * 1.02, -1.62, 1.55), (.48, .5, .40), None, .35); c.ell((s * .22, -2.42, 1.52), (.21, .24, .17), None, .10); c.creuse((s * .42, -2.55, 1.28), (s * .98, -2.0, .75), .10, .06, .18)
        c.cap((s * 1.78, -.1, 1.7), (s * 1.95, .05, 2.4), .24, .34, .1); c.creuse((s * 2.1, -.25, 2.1), (s * 2.0, -.1, 2.0), .15, None, .1)
        c.chaine([(s * .12, -2.50, 1.17), (s * .55, -2.42, 1.05), (s * .98, -2.05, .62), (s * 1.12, -1.75, -.1), (s * 1.02, -1.7, -.8)], [.17, .24, .22, .17, .07], .08)  # moustache
        c.chaine([(s * 1.60, -.55, 3.2), (s * 1.78, -.75, 2.2), (s * 1.70, -.95, 1.2), (s * 1.50, -1.2, .1), (s * 1.25, -1.5, -1.2)], [.26, .30, .30, .28, .15], .12)
    c.chaine([(0, -2.10, 2.75), (0, -2.42, 2.2), (0, -2.66, 1.62)], [.21, .20, .25], .10); c.cap((-.34, -2.18, .86), (.34, -2.18, .86), .15, None, .08); c.creuse((-.40, -2.42, 1.0), (.40, -2.42, 1.0), .055, None, .05)
    c.ell((0, -1.55, -.35), (1.35, .85, 1.35), None, .25); c.moins(lambda X, Y, Z: np.abs(np.sin(X * 6.5 + .9 * np.sin(Z * 2.2 + X) + .5 * bruit(X, Y, Z, .7, 3))) * .14 - .012 + np.where((Y < -1.0) & (Z < .62 + .25 * np.abs(X)) & (np.abs(X) < 1.5), 0, 9), (-1.7, -3, -1.7), (1.7, -.8, 1.2), .05)
    for i in range(5): x = (i - 2) * .42; c.chaine([(x, -2.2 + abs(x) * .3, -.2), (x * 1.05, -2.42 + abs(x) * .3, -.75), (x * .9, -2.2 + abs(x) * .3, -1.5)], [.24, .27, .12], .08)
    c.plus(lambda X, Y, Z: np.maximum(np.sqrt((X / 2.16) ** 2 + ((Y - .22) / 2.5) ** 2 + ((Z - 2.95) / 2.42) ** 2) - 1, 3.02 - Z - .12 * np.abs(X) + .0 * Y) * 1.6, (-2.9, -3.2, 2.5), (2.9, 3.2, 5.6), .04)  # casque
    c.plus(lambda X, Y, Z: np.abs(np.sqrt((X / 2.24) ** 2 + ((Y - .2) / 2.58) ** 2) - 1) * 2.2 - .16 + np.maximum(np.abs(Z - 3.18 - .10 * np.abs(X)) - .26, 0) * 2, (-2.9, -3.3, 2.6), (2.9, 3.3, 4), .03); c.chaine([(0, -2.35, 3.3), (0, -2.0, 4.35), (0, -1.0, 5.1), (0, .4, 5.42), (0, 1.6, 5.0), (0, 2.5, 3.9)], [.20, .22, .22, .22, .22, .2], .05); c.cap((0, -2.36, 3.35), (0, -2.55, 2.55), .19, .12, .05, plat=((0, 1, 0), .7))
    for s in (-1, 1): c.chaine([(s * 2.0, .1, 3.5), (s * 2.7, -.1, 3.9), (s * 3.05, -.5, 4.5), (s * 2.95, -.9, 5.2)][:4 if s < 0 else 2], [.42, .36, .25, .07][:4 if s < 0 else 2], .1)
    c.bosse(lambda X, Y, Z: .035 * fbm(X, Y, Z, .7, 4) + np.clip(fbm(X, Y, Z, .3, 17) - .45, 0, .4)); c.creuse((1.2, 1.6, 5.3), (2.2, .6, 3.4), .7, .4, .05, ROCHE); c.creuse((1.0, -2.3, 3.4), (1.7, -2.0, .4), .10, .05, .02); c.moins(s_plan((1.45, -2.0, 2.3), (-.65, .6, -.4)), (1.0, -2.9, 1.8), (2.4, -1.6, 3.2), .02, ROCHE)
    p = c.maille(3150, angle=55); p.bouge(euler(-16, 24, 0)).bouge(rot("z", 14), (0, .3, .35)); p.vire(lambda c, n: c[:, 2] < -.12); P = [p] + gravats(9, lambda r: ((lambda a, d: (math.cos(a) * d, math.sin(a) * d - .3))(r.uniform(0, 6.28), r.uniform(2.6, 3.6))), (.4, 1.0), 12)
    finit("statue_tete", [fonds(p, .0) for p in P], col=[cc((0, .2, 2.2), 2.3, 4.4), cb((.3, -1.8, 1.0), (2.8, 2.4, 2.4), 14)], pv=0, budget=3500, portee=1.8)

@element
def trone():
    P = []; r = R_(8)
    for i, (w, d, z, h) in enumerate(((6.4, 5.6, .22, .5), (5.4, 4.7, .62, .45))): P += [bloc((-w / 4, -.1 * i, z), (w / 2, d, h), None, 600 + i, LISSE, 5, .15), bloc((w / 4, 0, z), (w / 2, d * .98, h), rot("z", 1), 610 + i, LISSE, 5, .15)]
    P += [bloc((0, .1, 1.45), (2.7, 2.5, 1.35), None, 620, LISSE, 5, .08), bloc((0, -.2, 2.22), (3.0, 2.7, .3), rot("x", 1), 621, LISSE, 5, .2)]
    H = [4.3, 5.6, 6.3, 5.4, 4.6]
    for i, h in enumerate(H): x = (i - 2) * .66; P.append(bloc((x, 1.45 + abs(i - 2) * -.10, .8 + h / 2), (.70, .5, h), euler(-4, (i - 2) * 1.6, 0), 630 + i, LISSE, 5, .22)); 
    for i in (0, 1, 3, 4): x = (i - 2) * .69; h = H[i] + .85; P.append(tour([(.30, 0), (.34, .15), (.16, .32), (.10, .6), (0, .95)], 6, LISSE, i, .06).bouge(euler(-4, (i - 2) * 1.6), (x, 1.25 - abs(i - 2) * .1, h - .1)))
    P += tresse(surf_plan((0, 1.05, 2.6), (0, .24, 3.9), (.62, 0, 0), (0, -1, .06)), 0, 1, 2, 18, .26, .11, enf=.12, seed=1); P += tresse(surf_plan((-1.3, -1.60, 2.2), (2.6, 0, 0), (0, 0, .08), (0, -1, 0)), 0, 1, 3, 15, .08, .05, enf=.06)
    P += tresse(surf_plan((-1.2, -1.17, 1.45), (2.4, 0, 0), (0, 0, .38), (0, -1, 0)), 0, 1, 2, 14, .2, .08, enf=.09)
    for s in (-1, 1):
        P += [bloc((s * 1.62, .1, 1.75), (.62, 2.6, 2.0), rot("z", s), 640 + s, LISSE, 5, .14), bloc((s * 1.62, -.05, 2.9), (.72, 2.7, .34), rot("x", 2), 650 + s, LISSE, 5, .2), bloc((s * 1.7, 1.45, 3.0), (.8, .8, 4.6), rot("y", s * 1.5), 660 + s, LISSE, 5, .16)]
        P.append(tete_dragon(300, LISSE).bouge(None, e=1.0).bouge(rot("x", 14), (s * 1.62, -1.1, 2.55))); P.append(tete_dragon(300, LISSE).bouge(None, e=1.15).bouge(euler(0, s * 8, s * 24), (s * 1.75, 1.5, 5.0)))
        P += tresse(surf_plan((s * 1.96, -1.0, 1.8), (0, 2.1, 0), (0, 0, .55), (s, 0, 0)), 0, 1, 2, 12, .16, .08, enf=.09)
    P += gravats(4, lambda r: (r.uniform(-3, 3), -2.9), (.3, .55), 41); finit("trone", [fonds(p) for p in P], col=[cb((0, 0, .22), (6.4, 5.6, .45)), cb((0, 0, .6), (5.4, 4.7, .5)), cb((0, 0, 1.55), (3.0, 2.7, 1.5)), cb((-1.62, 0, 1.95), (.7, 2.7, 2.3)), cb((1.62, 0, 1.95), (.7, 2.7, 2.3)), cb((0, 1.45, 3.7), (4.2, .8, 6))], pv=8, budget=2500)

@element
def brasero():
    P = [tour([(.0, 1.30), (.34, 1.34), (.62, 1.52), (.80, 1.82), (.86, 2.0), (.94, 2.03), (.92, 2.10), (.80, 2.08), (.72, 1.86), (.5, 1.72), (0, 1.70)], 12, FER, 2, .035, us=.4)]; r = R_(3)
    for i in range(3):
        a = 120 * i + 90; R = rot("z", a); Q = [(.50, 0, 1.5), (.62, 0, 1.15), (.44, 0, .75), (.42, 0, .42), (.72, 0, .12), (.95, 0, .05), (1.02, 0, .16)]; P.append(tube(Q, [.06, .075, .055, .05, .065, .075, .03], 5, FER, .1, "pointe", "plat", i, 50, haut=(0, 1, 0)).bouge(R))
        P.append(tube([(.44, 0, .62), (.20, 0, .60), (0, 0, .66)], [.03, .03, .03], 4, FER, .05, "plat", "plat", i).bouge(R)); P.append(tube([(.86, 0, 2.0), (1.0, 0, 2.18), (.96, 0, 2.38), (.84, 0, 2.42), (.80, 0, 2.34)], [.055, .05, .042, .03, .012], 4, FER, .08, "pointe", "plat", i + 9).bouge(rot("z", a + 60)))
    P.append(tour([(0, .54), (.11, .60), (.13, .67), (.09, .74), (0, .80)], 7, FER, 5, .05)); th = np.linspace(0, 2 * np.pi, 10, endpoint=False); P.append(tube(np.stack([.43 * np.cos(np.linspace(0, 2 * np.pi, 10)), .43 * np.sin(np.linspace(0, 2 * np.pi, 10)), .44 + 0 * np.linspace(0, 1, 10)], -1), .025, 4, FER, .05, "ouvert"))
    for i in range(9): a = r.uniform(0, 6.28); d = .55 * math.sqrt(r.random()); P.append(eclat((math.cos(a) * d, math.sin(a) * d, 1.86 + (.12 - d * .1)), r.uniform(.12, .22), 700 + i, BRULE, 5, us=.2))
    for i in range(3): P.append(planche((r.normal(0, .3), r.normal(0, .3), 1.75), (r.normal(0, .35), r.normal(0, .35), 2.32), .09, .08, (1, 0, 0), BRULE, 1, (.02, .12), i))
    finit("brasero", P, col=[cc((0, 0, 1.75), .92, .8), cc((0, 0, .7), .6, 1.4)], pv=3, metal=True, us=.35, budget=900, portee=.6)

@element
def coffre():
    P = []; w, d, h = 1.6, .95, .62; r = R_(2)
    for s in (-1, 1):
        for i in range(3): P.append(planche((-w / 2 + .03, s * d / 2, .12 + .2 * i), (w / 2 - .03, s * d / 2 + r.normal(0, .008), .12 + .2 * i), .195, .06, (0, s, 0), BOIS, 2, (.01, .01), i + 10 * s, .006).bouge())
        for i in range(4): P.append(planche((s * (w / 2 - .02), -d / 2 + .12 + i * .235, .03), (s * (w / 2 - .02), -d / 2 + .12 + i * .235, h + .05 + .36 * math.sin(math.acos(np.clip(((i + .5) / 4 * 2 - 1), -.97, .97)))), .225, .06, (s, 0, 0), BOIS, 1, (0, .0), i + 20 * s, .004))
    n = 7
    for i in range(n): a = math.pi * (i + .5) / n; y, z = -math.cos(a) * (d / 2 + .0), h + .05 + math.sin(a) * .36; P.append(planche((-w / 2 - .02, y, z), (w / 2 + .02, y, z + r.normal(0, .008)), .235, .055, (0, -math.cos(a), math.sin(a)), BOIS, 2, (.015, .015), 40 + i, .006))
    th = np.linspace(0, math.pi, 9); arc = lambda x, k=0: ([(x, -math.cos(t) * (d / 2 + .035 + k), h + .05 + math.sin(t) * (.395 + k)) for t in th], [(0, -math.cos(t), math.sin(t)) for t in th])
    def bande(Q, N, L, e): 
        Q, N = np.asarray(Q, float), nor(N); T = nor(np.gradient(Q, axis=0)); W = nor(np.cross(N, T)); m = len(Q); V = np.concatenate([Q - W * L / 2 - N * .02, Q - W * L / 2 + N * e, Q + W * L / 2 + N * e, Q + W * L / 2 - N * .02]); F = []
        for i in range(m - 1):
            for c in range(3): a, b = c * m, c * m + m; F += [[a + i, b + i, b + i + 1], [a + i, b + i + 1, a + i + 1]]
        p = Piece(V, F, FER, angle=30, us=.3); n = np.cross(p.V[p.F[:, 1]] - p.V[p.F[:, 0]], p.V[p.F[:, 2]] - p.V[p.F[:, 0]])
        if (n[2::6] * N[p.F[2::6, 0] % m]).sum() < 0: p.F = p.F[:, ::-1]
        return p
    for x in (-.62, 0, .62):
        Q, N = arc(x); P.append(bande(Q, N, .13, .02))
        for s in (-1, 1): P.append(bande([(x, s * (d / 2 + .03), .02), (x, s * (d / 2 + .03), .35), (x, s * (d / 2 + .03), h + .03)], [(0, s, 0)] * 3, .13, .02))
        for i in (1, 4, 7): q = A(*Q[i]) + nor(N[i]) * .02; P.append(tour([(.035, 0), (.026, .02), (0, .03)], 5, FER, i).bouge(np.stack(repere(N[i]), 1), q))
    for s in (-1, 1): P.append(bande([(-w / 2 - .03, s * (d / 2 + .03), h + .01), (0, s * (d / 2 + .035), h + .012), (w / 2 + .03, s * (d / 2 + .03), h + .01)], [(0, s, 0)] * 3, .10, .03)); P.append(bande([(s * (w / 2 + .015), -.5, h), (s * (w / 2 + .015), 0, h), (s * (w / 2 + .015), .5, h)], [(s, 0, 0)] * 3, .10, .03)); P.append(tube([(s * (w / 2 + .03), -.17, .42), (s * (w / 2 + .10), -.14, .36), (s * (w / 2 + .12), 0, .32), (s * (w / 2 + .10), .14, .36), (s * (w / 2 + .03), .17, .42)], .022, 5, FER, .05, "plat", "plat"))
    for sx in (-1, 1):
        for sy in (-1, 1): P.append(bloc((sx * (w / 2 - .02), sy * (d / 2 - .02), .10), (.20, .20, .22), None, 70 + sx + 2 * sy, FER, 3, .15, us=.3))
    P.append(tour([(.17, 0), (.17, .035), (.12, .055), (.0, .06)], 10, FER, 7, .02).bouge(euler(90), (0, -d / 2 - .045, h - .03))); P.append(bloc((0, -d / 2 - .105, h - .05), (.03, .012, .09), None, 3, OBSI, 0)); P.append(planche((0, -d / 2 - .06, h + .16), (0, -d / 2 - .09, h - .02), .10, .04, (0, -1, 0), FER, 1, (0, 0), 6))
    for s in (-1, 1): P += tresse(surf_plan((s * .31, -d / 2 - .032, .33), (.40, 0, 0), (0, 0, .15), (0, -1, 0)), -.5, .5, 1.5, 9, .035, .022, FER, enf=.012)
    finit("coffre", [fonds(p, .01) for p in P], col=[cb((0, 0, .5), (1.65, 1.0, 1.0))], pv=2, metal=True, us=.3, budget=1200, portee=.4)

def _stele(L, H, e, seed, coupe=None, pas=.035, penche=0, cible=520):
    c = Champ((-L * .75, -.55, -.35), (L * .75, .55, H + .3), pas, ROCHE); r = R_(seed); c.plus(lambda X, Y, Z: np.maximum(np.maximum(np.abs(Y) - e / 2 * (1.1 - .25 * Z / H) + .03 * bruit(X, X * 0, Z, .5, 4), np.abs(X + .06 * bruit(Z, 0, 0, .6, seed)) - L / 2 * (1 - .22 * np.clip(Z / H, 0, 1) ** 2.5) - .05 * bruit(Z, X * 0, X * 0, .8, seed + 1)), Z - H + .55 * (np.abs(X - .12) / (L * .5)) ** 2 + .05 * bruit(X, 0, 0, 1.3, seed)) * .9)
    for _ in range(8): n = nor(A(r.choice([-1, 1]) * r.uniform(.35, 1), r.choice([-1, 1]) * r.uniform(.5, 1), r.normal(0, .16))); p = A(np.sign(n[0]) * L * .5, np.sign(n[1]) * e * .5, r.uniform(.2, .8) * H) - n * r.uniform(.05, .13); c.moins(s_plan(p, -n))
    c.bosse(lambda X, Y, Z: .022 * fbm(X, Y, Z, 1.6, seed) + np.clip(fbm(X, Y, Z, .7, seed + 9) - .5, 0, .2)); 
    if coupe: c.et(coupe, 0, ROCHE)
    return c, c.maille(cible, angle=40, sans_bas=-.05)
def _pose(c, y0=-1.0):  # projette un dessin (x, z) sur la face avant
    def f(x, z): p, n, ok = touche(c, [(x, y0, z)], (0, 1, 0), 1.6); n = n[0]; n = nor(n * A(.35, 1, .35)); return p[0] if ok[0] else A(x, -.18, z), n
    return f
def _serpent(H=3.0, e=1.0, mot="thorsleikrragnarok", xs=(-.60, .50), haut=.045):
    """Bandeau de serpent en arche autour de la pierre, runes à l'intérieur."""
    a, b = xs; w = (b - a) / 2; m = (a + b) / 2; Q = [(m + w, .45)]
    for z in np.linspace(.9, H - .3 - w, 3): Q.append((m + w, z))
    for t in np.linspace(20, 160, 6): Q.append((m + w * math.cos(math.radians(t)), H - .3 - w + w * math.sin(math.radians(t)) * 1.05))
    for z in np.linspace(H - .3 - w, .8, 4): Q.append((m - w, z))
    Q += [(m - w * .85, .52), (m - w * .35, .42), (m + w * .15, .60)]; return np.array(Q)
def _pierre_runique(brise):
    coupe = (lambda X, Y, Z: Z - 1.35 - .7 * X - .2 * fbm(X, Y, Z, .8, 3)) if brise else None; c, p = _stele(2.0, 3.05, .6, 6, coupe, cible=430); P = [p]; f = _pose(c); Q = _serpent(2.88); T = nor(np.gradient(Q, axis=0)); N = np.stack([-T[:, 1], T[:, 0]], 1)
    garde = (lambda q: q[1] < 1.2 + .7 * q[0]) if brise else (lambda q: True)
    for s in (-1, 1):
        G = [q + n * s * .135 for q, n in zip(Q, N)]; g = [garde(q) for q in G]; run = []
        for q, o in zip(G + [None], g + [False]):
            if o: run.append(f(*q))
            else:
                if len(run) > 1: P.append(ruban([x[0] for x in run], [x[1] for x in run], .07, .05, LISSE, .02, .3))
                run = []
    h = Q[-1]; 
    if garde(h):
        S = [f(h[0] - .05, h[1] - .02), f(h[0] + .14, h[1] + .06), f(h[0] + .32, h[1] + .02)]; P.append(ruban([x[0] for x in S], [x[1] for x in S], [.27, .30, .07], [.05, .08, .03], LISSE, .02, .3))
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]); mot = "thorsilkrahanumtifa"; 
    for i, ch in enumerate(mot):
        a = .22 + i * .262
        if a > s[-1] - .5: break
        o = A(np.interp(a, s, Q[:, 0]), np.interp(a, s, Q[:, 1])); t = nor(A(np.interp(a + .05, s, Q[:, 0]), np.interp(a + .05, s, Q[:, 1])) - o); n = A(-t[1], t[0])
        if garde(o): P += rune(ch, lambda u, v: f(*(o + t * (u - .5) * .17 + n * (v - .5) * .20)), LISSE, .24, .04, .2, .012)
    if garde((0, 1.7)): P += tresse(lambda a, b: f(.02 + .27 * b, .95 + 1.15 * a), 0, 1, 1.5, 12, .10, .055, enf=.02, us=.3)
    if brise:
        d, q = _stele(2.0, 3.05, .6, 6, lambda X, Y, Z: -(Z - 1.45 - .7 * X - .2 * fbm(X, Y, Z, .8, 3)), cible=300); P.append(q.bouge(euler(84, 0, 0), (0, 0, 0)).bouge(euler(4, 6, -30), (-.2, .35, .22))); P += gravats(6, lambda r: (r.normal(.3, .6), -.6 + r.normal(0, .4)), (.15, .4), 5)
    P += gravats(3, lambda r: (r.normal(0, .8), r.choice([-1, 1]) * .5), (.25, .45), 8); return P
@element
def pierre_runique(): finit("pierre_runique", [fonds(p, .0) for p in _pierre_runique(0)], col=[cb((0, 0, 1.45), (1.7, .6, 2.9))], pv=3, brise="pierre_runique_b", budget=1200, portee=.6)
@element
def pierre_runique_b(): finit("pierre_runique_b", [fonds(p, .0) for p in _pierre_runique(1)], col=[cb((0, 0, .65), (1.7, .6, 1.3))], pv=0, budget=1200, portee=.6)

@element
def bouclier_geant():
    P = []; r = R_(6); R = 2.0; n = 9
    for i in range(n):  # planches convexes du plateau
        x = (i - (n - 1) / 2) * (2 * R / n); L = math.sqrt(max(.05, R * R - (abs(x) + .10) ** 2)); hb = -L; ht = L
        if i == 7: ht = L * .25
        if i == 2: ht = L * .86
        P.append(planche((x, 0, hb), (x, 0, ht), 2 * R / n * .97, .13, (0, -1, 0), BOIS, 2, (0, .30 if i in (7, 2) else .0), i, .015, us=.4, courbe=(0, -.10 * (1 - (x / R) ** 2), 0)))
    a0 = 0; th = np.radians(np.linspace(70, 398, 20)); prof = [(-.12, -.10), (.0, -.14), (.10, -.06), (.10, .10), (-.12, .12)]; V, F = [], []
    for k, t in enumerate(th):
        w = 1 + r.normal(0, .012); V += [((R + p) * w * math.cos(t), q, (R + p) * w * math.sin(t)) for p, q in prof]
    for k in range(len(th) - 1):
        for j in range(4): a, b = k * 5 + j, k * 5 + 5 + j; F += [[a, a + 1, b + 1], [a, b + 1, b]]
    P.append(Piece(V, F, FER, angle=40, us=.3)); n_ = np.cross(P[-1].V[F[0][1]] - P[-1].V[F[0][0]], P[-1].V[F[0][2]] - P[-1].V[F[0][0]]); P[-1].F = P[-1].F if n_[1] < 0 else P[-1].F[:, ::-1]
    P.append(tour([(.72, 0), (.70, .07), (.50, .10), (.44, .30), (.30, .46), (0, .54)], 12, FER, 3, .02, us=.3).bouge(euler(90), (0, -.16, 0)))
    for i in range(8):
        a = math.radians(45 * i + 10); q = A(math.cos(a), 0, math.sin(a)); S = [q * .62 + A(0, -.22, 0), q * 1.2 + A(0, -.19, 0), q * 1.86 + A(0, -.13, 0)]
        if i != 0: P.append(ruban(S[::2], [(0, -1, 0)] * 2, .15, .05, FER, .03, .3)); P.append(tour([(.09, 0), (.06, .06), (0, .08)], 6, FER, i).bouge(euler(90), q * 1.55 + A(0, -.2, 0)))
    P += tresse(lambda s, t: (A(math.cos(2 * np.pi * s) * (.98 + .13 * t), -.21, math.sin(2 * np.pi * s) * (.98 + .13 * t)), A(0, -1, 0)), 0, 1, 5, 30, .08, .04, OR, ferme=True, enf=.03, us=.2)
    for z in (-.8, .75): P.append(planche((-1.6, .13, z), (1.6, .13, z + .05), .22, .10, (0, 1, 0), BOIS, 1, (0, 0), 30))
    for p in P: p.bouge(euler(-17, 7, 0), (0, 0, 1.35))
    P = [p.vire(lambda c, n: c[:, 2] < -.18) for p in P]; P += gravats(5, lambda r: (r.uniform(-1.5, 1.5), r.choice([-.45, .35])), (.3, .6), 4, (ROCHE, BOUE), enfonce=.45)
    finit("bouclier_geant", P, col=[cb((0, .1, 1.6), (3.9, .7, 3.2))], pv=5, metal=True, us=.35, budget=900, portee=.9)

@element
def epee_geante():
    r = R_(4); P = []; Z = np.array([0, .6, 1.3, 2.0, 2.7, 3.3, 4.0, 4.7, 5.3, 6.0, 6.7, 7.4, 7.9, 8.2]); V, F, UV = [], [], []; k = 0; entaille = {3: .16, 6: .26, 10: .12}
    for i, z in enumerate(Z):
        w = .50 + .10 * z / 8; wl, wr = w * r.uniform(.94, 1.03) - entaille.get(i, 0), w * r.uniform(.94, 1.03) - (.22 if i == 8 else 0); e = .115 + .02 * z / 8; V += [(-wl, 0, z), (-w * .42, -e, z), (-w * .17, -e * .55, z), (w * .17, -e * .55, z), (w * .42, -e, z), (wr, 0, z), (w * .42, e, z), (w * .17, e * .55, z), (-w * .17, e * .55, z), (-w * .42, e, z)]
    m = 10; V = np.array(V)
    for i in range(len(Z) - 1):
        for j in range(m): a, b, c, d = i * m + j, i * m + (j + 1) % m, i * m + m + (j + 1) % m, i * m + m + j; F += [[a, b, c], [a, c, d]]
    P.append(Piece(V, F, FER, angle=25, us=.6))
    c = Champ((-2.0, -.6, 7.7), (2.0, .6, 11.6), .03, FER); c.chaine([(-1.62, 0, 8.05), (-1.1, 0, 8.32), (0, 0, 8.42), (1.1, 0, 8.32), (1.62, 0, 8.05)], [.17, .20, .27, .20, .17], .04, plat=((0, 1, 0), .8)); c.ell((-1.70, 0, 8.0), (.20, .17, .24), None, .04); c.ell((1.70, 0, 8.0), (.20, .17, .24), None, .04); c.plus(s_boite((0, 0, 8.4), (.9, .42, .46), None, .06), k=.05)
    c.cap((0, 0, 8.4), (0, 0, 10.3), .17, .145, .03, FIBRE); c.moins(lambda X, Y, Z: np.abs(np.sin(Z * 9 + np.arctan2(Y, X) * .5)) * .3 - .035 + np.where((Z > 8.75) & (Z < 10.2), 0, 9), (-.3, -.3, 8.7), (.3, .3, 10.3), .01)
    c.ell((0, 0, 10.55), (.40, .20, .25), None, .05, FER)
    for x in (-.24, 0, .24): c.ell((x, 0, 10.74), (.16, .17, .20 + (.08 if x == 0 else 0)), None, .03, FER)
    c.bosse(lambda X, Y, Z: .012 * fbm(X, Y, Z, 1.8, 3)); P.append(c.maille(560, angle=45, us=.5))
    f = surf_plan((0, -.10, 5.2), (0, 0, .30), (.19, 0, 0), (0, -1, 0)); P += runes("mjolnir".replace("j", "i"), lambda s, v: f(-s + 7, (v - .5) * 1.6), couche=OR, ep=.15, haut=.035, us=.2, enf=.03)
    P += tresse(surf_plan((-1.35, -.20, 8.33), (2.7, 0, 0), (0, 0, .07), (0, -1, 0)), 0, 1, 4, 16, .05, .035, OR, enf=.05, us=.2)
    for p in P: p.bouge(euler(9, 11, 0), (0, 0, -.35))
    P = [p.vire(lambda c, n: c[:, 2] < -.2) for p in P]
    for i in range(8): a = i * .8 + r.normal(0, .2); d = r.uniform(.55, 1.15); P.append(eclat((math.cos(a) * d, math.sin(a) * d * .8, .06), r.uniform(.3, .62), 900 + i, BOUE if i % 3 else ROCHE, 7, (1, .8, .7), euler(r.normal(0, 25), r.normal(0, 25), i * 40)))
    finit("epee_geante", P, col=[cb((.1, -.1, .9), (1.1, .5, 2.4)), cb((.75, -.6, 3.6), (1.15, .6, 3.2)), cb((1.35, -1.1, 6.7), (1.2, .6, 3.2)), cb((1.75, -1.4, 8.4), (3.2, .7, .9)), cb((2.0, -1.6, 9.8), (.6, .6, 2.0))], pv=6, metal=True, us=.5, budget=1200, portee=1.2)

@element
def chaine_geante():
    P = []; r = R_(5); n = 9; x = -6.6
    for i in range(n):
        a = np.linspace(0, 2 * np.pi, 15)[:-1]; L, W = .52, .42; Q = np.stack([np.cos(a) * W + np.sign(np.cos(a)) * L * np.minimum(1, np.abs(np.cos(a)) * 3), np.sin(a) * W, a * 0], -1); Q = np.concatenate([Q, Q[:1]]); p = tube(Q, .185, 6, FER, .06, "ouvert", "ouvert", i, 60, haut=(0, 0, 1), us=.5); y = math.sin(i * .9) * .55; dy = math.cos(i * .9) * .5; z = .45 + (.55 * max(0, math.sin(i * 1.1 - .6))) if i % 2 else .17 + (.42 * max(0, math.sin(i * 1.1 - .6)))
        P.append(p.bouge(euler(84 if i % 2 else r.normal(0, 7), r.normal(0, 7), math.degrees(math.atan(dy * .55))), (x, y, z))); x += 1.63
    P = [p.vire(lambda c, n: c[:, 2] < -.12) for p in P]; P.append(eclat((-6.4, .1, -.05), .55, 3, ROCHE, 8, (1.4, 1, .6))); finit("chaine_geante", P, col=[cb((-4.4, .4, .4), (5.4, 1.2, .8), -8), cb((.6, -.3, .4), (4.8, 1.3, .8), 5), cb((5.0, .3, .4), (4.2, 1.2, .8), -5)], pv=0, metal=True, us=.5, budget=1600, portee=.8)

@element
def dieu_mort():
    k = 12.4; V, F = corps_ange(cuisse_d=(-122, 0, -8), tibia_d=(92, 0, 0), cuisse_g=(-88, 0, 16), tibia_g=(5, 0, 0), torse=(-15, 0, 4), tete=(30, 6, 16), bras_d=(-8, -10, 0), avant_d=(-22, 0, 0), bras_g=(4, 26, 0), avant_g=(-16, 14, 0), halo=True); V = V * k + A(0, 0, -4.85); r = R_(3)
    h = mem_ange()[2][F[:, 0]] == 2; aur = corps(V, F[h], 420, OR, .02); aur.vire(lambda c, n: (c[:, 0] > .4) & (c[:, 2] > 8.2)); P = [corps(V, F[~h], 3300, LISSE, .03), aur]
    d = Champ((-4.6, -4.4, -.35), (4.6, 2.4, 6.0), .09, FIBRE)  # cape effondrée, plis au sol
    def drap(X, Y, Z):
        s = np.clip((Y + 3.6) / 5.0, 0, 1); h_ = .12 + 5.2 * np.clip((Y - .2) / 1.5, 0, 1) ** 1.6 + .20 * np.sin(X * 3.4 + 1.3 * np.sin(Y * 1.1) + .5 * bruit(X, Y, X * 0, .4, 3)) * (.5 + s) + .22 * bruit(X, Y, X * 0, .5, 7); w = 2.1 + 1.6 * np.sin(np.clip((1.6 - Y) / 5, 0, 1) * 1.6); bord = np.abs(X + .25 * bruit(Y, X * 0, X * 0, .7, 2)) - w; bas = -3.4 - Y + 1.5 * np.abs(bruit(X, X * 0, X * 0, .8, 5)); return np.maximum(np.maximum(np.abs(Z - h_) * .5 - .07, bord), np.maximum(bas, Y - 1.75))
    d.plus(drap); P.append(d.maille(560, angle=60, us=.5))
    P += [bloc((-.6, 2.7, 1.5), (3.6, 1.8, 3.2), euler(-8, 3, 6), 800, ROCHE, 8, .16), bloc((2.1, 2.9, 1.1), (2.4, 2.0, 2.4), euler(-5, -8, -14), 801, ROCHE, 8, .18), bloc((-2.8, 2.9, .9), (2.0, 1.9, 2.1), euler(4, 10, 20), 802, LISSE, 6, .16), bloc((.3, 2.9, 3.7), (2.7, 1.3, 1.7), euler(-10, -5, 3), 803, ROCHE, 8, .2)]
    # lance qui l'a cloué, cape en lambeaux, sang d'or
    P.append(tube([(.9, -4.6, 7.6), (.6, -2.2, 5.0), (.35, -.4, 3.05)], [.10, .11, .11], 6, BOIS, .06, "plat", "casse", 3, us=.3)); P.append(tube([(1.55, -4.5, .0), (.9, -3.0, 4.6), (.2, .35, 3.4)], .03, 3, FER)) if 0 else None
    for i in range(9): a = r.uniform(0, 6.28); d = r.uniform(2.8, 5); P.append(eclat((math.cos(a) * d, math.sin(a) * d * .8 - 1, .1), r.uniform(.25, .6), 850 + i, OR if i < 2 else LISSE, 8, (1, .8, .6)))
    finit("dieu_mort", [fonds(p, .0) for p in P], col=[cb((0, 2.6, 2.0), (7, 2.2, 4)), cb((0, .4, 2.6), (3.6, 2.8, 5.2)), cb((0, -2.6, .9), (3.6, 4.6, 1.9)), cb((0, .4, 6.0), (2, 2, 2.4))], pv=0, budget=5000, portee=2)

@element
def geant_mort():
    """Géant effondré sur le ventre, bras tendu vers le ciel, dos ouvert sur les côtes."""
    c = Champ((-5.4, -3.6, -.9), (5.4, 3.6, 3.6), .055, CHAIR if 0 else LISSE); P = []; G = 0
    c = Champ((-5.6, -3.8, -.9), (5.6, 3.8, 4.2), .06, FIBRE); PE = CENDRE
    # tronc le long de x, tête vers -x
    c.ell((-1.55, 0, 1.0), (1.55, 1.75, 1.10), None, 0, PE); c.ell((-.2, 0, .95), (1.3, 1.25, .95), None, .5, PE); c.ell((1.15, .05, .90), (1.15, 1.35, 1.0), None, .5, FIBRE); c.ell((-2.4, -1.0, 1.35), (.95, .95, .75), None, .3, PE); c.ell((-2.4, 1.05, 1.35), (.95, .95, .75), None, .3, PE)
    c.chaine([(-2.7, 0, 1.4), (-3.4, -.1, 1.15)], [.75, .62], .3, PE); T_ = lambda p: tuple(A(-4.15, -.1, .82) + euler(0, -62, 0) @ rot("z", -90) @ rot("z", 38) @ A(*p))  # repère du visage : x travers, -y avant, z sommet
    E = lambda p, r_, k=.1, m=PE: c.ell(T_(p), (r_,) * 3 if np.isscalar(r_) else r_, None if np.isscalar(r_) else euler(0, -62, 0) @ rot("z", -90) @ rot("z", 38), k, m); K = lambda P_, R__, k=.06, m=PE: c.chaine([T_(p) for p in P_], R__, k, m)
    E((0, .08, .25), (.62, .78, .70)); E((0, -.22, -.1), (.50, .55, .55), .15); K([(-.36, -.60, .26), (0, -.70, .22), (.36, -.60, .26)], [.13, .15, .13]); K([(0, -.70, .2), (0, -.88, -.02), (0, -.92, -.14)], [.10, .11, .15])
    for s in (-1, 1): c.creuse(T_((s * .22, -.86, .10)), T_((s * .26, -.55, .10)), .12, .09, .05); E((s * .24, -.58, .08), .11, .02); E((s * .36, -.48, -.12), .20, .12); E((s * .13, -.80, -.14), .10, .05); K([(s * .56, -.02, .05), (s * .66, .05, .22)], [.10, .15])
    c.creuse(T_((-.2, -.80, -.38)), T_((.2, -.80, -.38)), .07, None, .04)
    for i in range(9): x = (i - 4) * .125; K([(x, -.62 + abs(x) * .4, -.42), (x * 1.2, -.78 + abs(x) * .4, -.75), (x * 1.1, -.66 + abs(x) * .5, -1.15 - .25 * (i % 2))], [.13, .15, .05], .05, FIBRE)
    for i in range(12): t = (i - 5.5) / 5.5; K([(t * .30, -.25 + .1 * abs(t), .93), (t * .68, .15, .72), (t * .84, .45, .15), (t * .95, .62, -.45 - .3 * (i % 2))], [.12, .16, .17, .06], .06, FIBRE)
    c.chaine([(-2.4, 1.35, 1.35), (-3.2, 2.5, .95), (-4.3, 2.6, .55)], [.68, .52, .42], .2, PE); c.ell((-2.9, 2.0, 1.12), (.8, .6, .55), rot("z", -45), .2, PE); c.ell((-3.7, 2.62, .8), (.75, .48, .45), None, .2, PE); c.ell((-4.75, 2.55, .40), (.52, .48, .24), None, .15, PE)
    for i in range(4): c.chaine([(-5.0, 2.2 + i * .23, .42), (-5.35, 2.12 + i * .27, .38), (-5.5, 2.1 + i * .28, .1)], [.14, .12, .09], .05, PE)
    c.chaine([(-2.4, -1.35, 1.35), (-1.8, -2.55, .9), (-.55, -2.9, .55)], [.68, .52, .42], .2, PE); c.ell((-2.15, -2.0, 1.1), (.75, .6, .55), rot("z", 62), .2, PE); c.ell((-1.2, -2.78, .78), (.75, .48, .45), None, .2, PE); c.ell((-.1, -2.95, .42), (.5, .42, .24), None, .15, PE)
    for i in range(4): c.chaine([(.2, -3.2 + i * .19, .42), (.55, -3.28 + i * .22, .30), (.62, -3.28 + i * .22, .08)], [.13, .115, .08], .05, PE)
    for s, kx, ky in ((-1, 2.9, -1.0), (1, 2.5, 1.35)): c.chaine([(1.5, s * .62, .9), (kx, ky, .75), (kx + 1.7 - (s > 0) * .4, ky + (s > 0) * .9, .5)], [.90, .56, .36], .25, PE); c.ell((kx + .6, ky + (s > 0) * .3, .72), (.85, .50, .52), rot("z", 40 if s > 0 else 0), .2, PE); q = A(kx + 1.8 - (s > 0) * .4, ky + (s > 0) * .95, .38); c.ell(q + A(.2, 0, -.05), (.62, .36, .34), rot("z", 35 if s > 0 else -10), .15, PE)
    c.plus(lambda X, Y, Z: np.maximum(np.abs(np.sqrt(((X - 1.5) / 1.9) ** 2 + ((Y - .05) / 1.50) ** 2 + ((Z - .75) / 1.18) ** 2) - 1) * 1.2 - .10, np.maximum(-X + .75, Z * 0 + X - 2.7 + .9 * bruit(Y, 0, 0, .9, 3))), (.5, -2.4, 0), (3.4, 2.4, 2.7), .06, FIBRE)  # pagne de fourrure
    c.chaine([(.75, .05 + y * 1.42, .78 + math.sqrt(max(0, 1 - y * y)) * 1.10) for y in np.linspace(-1, 1, 7)], [.17] * 7, .05, FER)
    c.creuse((-2.3, .15, 2.35), (-.2, .15, 2.1), .62, .5, .10, CHAIR); c.creuse((-2.0, .15, 1.8), (-.5, .15, 1.7), .5, .4, .1, CHAIR)
    for i in range(5):
        x = -2.35 + i * .5
        for s in (-1, 1): c.chaine([(x, .15 + s * .06, 1.45), (x - .05, .15 + s * .50, 1.75), (x - .1, .15 + s * .72, 2.15), (x - .12, .15 + s * .60, 2.62 - .1 * i)], [.09, .095, .085, .03], .03, OS)
        c.ell((x + .2, .15, 1.45), (.2, .16, .16), None, .04, OS)
    c.bosse(lambda X, Y, Z: .035 * fbm(X, Y, Z, .9, 4)); P = [c.maille(3650, angle=55).vire(lambda c, n: c[:, 2] < -.08)]
    P.append(tube([(-1.0, -.4, 1.2), (-.6, -.9, 3.1), (-.3, -1.35, 5.0)], [.11, .11, .10], 6, BOIS, .05, "casse", "plat", 4)); P.append(tube([(.6, .5, 1.1), (1.2, .9, 2.7), (1.6, 1.15, 3.9)], [.09, .09, .085], 6, BOIS, .05, "casse", "plat", 5)); P.append(planche((-3.3, 3.2, .25), (-1.0, 3.5, .12), .32, .30, (0, 0, 1), BOIS, 2, (0, .1), 8)); P.append(bloc((-3.6, 3.15, .45), (1.3, .75, .85), euler(0, 6, 12), 77, FER, 7, .22, us=.4))
    for i in range(12): a = i * .52; P.append(eclat((math.cos(a) * 4.9, math.sin(a) * 2.7, .05), .45 + .25 * (i % 3), 870 + i, (NEIGE, CENDRE, ROCHE)[i % 3], 7, (1.5, 1, .45), rot("z", i * 37)))
    finit("geant_mort", [fonds(p, .0) for p in P], col=[cb((-1.1, 0, 1.1), (4.2, 3.2, 2.2)), cb((1.7, 0, .9), (2.2, 2.7, 1.9)), cb((-4.1, -.2, .8), (1.7, 1.6, 1.6)), cb((3.6, 0, .55), (2.6, 3.2, 1.1)), cb((-3.6, 2.4, .5), (3.4, 1.3, 1.1), -10), cb((-1.0, -2.6, .5), (3.0, 1.2, 1.1), 14)], pv=0, budget=4500, portee=1.6)

@element
def pont_bifrost():
    """Travée brisée : tablier de grandes dalles à incrustation d'or, parapets, bout déchiqueté dans le vide. S'étend en y de +12 (rive) à -12."""
    P = []; r = R_(16); bord = lambda x: -11.2 + 2.6 * abs(math.sin(x * 1.1 + .6)) + 1.4 * math.sin(x * 2.3); fl = lambda y: .55 * (1 - (y / 12) ** 2); y = 12.0; j = 0
    while y > -11:
        h = r.uniform(1.9, 2.7); x = -4.0; yy = y - h / 2
        while x < 3.9:
            w = r.uniform(1.7, 2.9); w = w if 4 - x - w > .8 else 4 - x; cx = x + w / 2; x += w
            if yy - h * .2 < bord(cx): continue
            t = max(0, (-yy - 5) / 7); P.append(bloc((cx, yy, fl(yy) - .32 - .12 * t * r.random()), (w - .04, h - .04, .75), euler(r.normal(0, .5 + 2.2 * t), r.normal(0, .5 + 2.5 * t), r.normal(0, .5)), 1000 + len(P), LISSE, 4, .11, .8))
        y -= h
    c = Champ((-4.8, -12.6, -6.4), (4.8, 12.4, .8), .14, ROCHE)  # masse porteuse arquée
    c.plus(lambda X, Y, Z: np.maximum(np.maximum(np.abs(X) - 3.75 + .30 * np.clip(-Z - .5, 0, 9), Z + .45 - fl(Y)), -(Z + .9 + 5.0 * np.clip((Y + 9) / 20, 0, 1) ** 2.2)) * .8); [c.creuse((-5, 2.5 - i * 4.8, -2.8 + i * .75), (5, 2.5 - i * 4.8, -2.8 + i * .75), 1.55 - .3 * i, None, .05) for i in range(3)]
    c.moins(lambda X, Y, Z: Y + 10.0 - 2.3 * np.abs(np.sin(X * 1.1 + .6)) - 1.2 * np.sin(X * 2.3) - 1.3 * fbm(X, Y, Z, .3, 4) - .8 * cellule(X, Y, Z, .3, 1) - .35 * Z, None, None, .0, ROCHE); c.bosse(lambda X, Y, Z: .16 * fbm(X, Y, Z, .35, 6) + .10 * cellule(X, Y, Z, .35, 2)); P.append(c.maille(780, angle=40))
    for s in (-1, 1):
        for i, yy in enumerate((11.2, 7.4, 3.6, -.2, -4.0, -7.4)):
            if s > 0 and i == 5: continue
            hh = 1.55 if not (s > 0 and i == 3) else .7; P.append(bloc((s * 3.75, yy, fl(yy) + hh / 2), (.72, .8, hh), euler(r.normal(0, 1.5), r.normal(0, 1.5), r.normal(0, 3)), 1100 + i + 10 * s, LISSE, 5, .16))
            if hh > 1: P.append(tour([(.36, 0), (.40, .12), (.20, .30), (.26, .46), (0, .82)], 6, OR if (i + s) % 3 == 0 else LISSE, i, .05).bouge(None, (s * 3.75, yy, fl(yy) + hh - .05)))
            if i < 5 and not (s > 0 and i in (2, 3)) and not (s < 0 and i == 4): P.append(bloc((s * 3.75, yy - 1.9, fl(yy - 1.9) + .5), (.42, 3.1, .95), euler((fl(yy - 3.8) - fl(yy)) / 3.8 * -57, 0, 0), 1130 + i + 10 * s, LISSE, 5, .15)); P += tresse(surf_plan((s * 3.53, yy - .6, fl(yy - 1.9) + .55), (0, -2.6, 0), (0, 0, .26), (-s, 0, 0)), 0, 1, 2, 9, .12, .06, LISSE, enf=.08) if i < 4 else []
    for x in (-.62, .62):  # rail d'or de Bifröst
        Y = np.linspace(11.9, bord(x) + 1.6, 11); P.append(ruban([(x, q, fl(q) + .055) for q in Y], [(0, 0, 1)] * 11, .20, .05, OR, .06, .15))
    P += tresse(lambda s, t: (A(.36 * t, 11.5 - 18.5 * s, fl(11.5 - 18.5 * s) + .055), A(0, 0, 1)), 0, 1, 6, 42, .13, .045, OR, enf=.07, us=.15)
    finit("pont_bifrost", P, sol=False, col=[cb((0, 7.5, .05), (8, 9, .8)), cb((0, 0, .15), (8, 7, .8)), cb((0, -5.6, .02), (7.6, 5, .8)), cb((-3.75, 3.5, 1.0), (.7, 16, 1.4)), cb((3.75, 7.5, 1.0), (.7, 8.5, 1.4)), cb((0, 7.5, -2.4), (6.6, 8, 4.2))], pv=0, budget=3500, portee=2.5)

if __name__ == "__main__": lance(sys.argv[1:])
