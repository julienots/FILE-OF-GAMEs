"""Montagnes des géants : ossements colossaux, sapin gelé, corne d'alarme, autel."""
from formes import *
R_ = np.random.default_rng

@element
def crane_geant():
    p = crane(3150, OS, True, False, 1.15, 5).bouge(None, e=8.6); X, Y, Z = p.V.T; p.V += nor(p.V - A(0, 0, 4)) * (.10 * fbm(X, Y, Z, .5, 6))[:, None]; p.bouge(euler(-13, 7, 9), (0, .3, -.35)); P = [p.vire(lambda c, n: c[:, 2] < -.3)]; r = R_(3)
    for i in range(9): a = i * .7; P.append(eclat((math.cos(a) * r.uniform(3.4, 4.6), math.sin(a) * r.uniform(3.6, 4.6), .05), r.uniform(.4, .9), 40 + i, (OS, ROCHE, NEIGE)[i % 3], 8, (1.3, 1, .6)))
    P.append(planche((1.6, -3.3, 4.9), (2.4, -5.4, 7.6), .30, .22, (1, 0, 0), BOIS, 2, (0, .5), 6)); finit("crane_geant", [fonds(q, -.05) for q in P], col=[cc((0, .8, 4.8), 3.2, 8), cb((0, -2.4, 1.3), (4.2, 2.6, 3.0), 9)], pv=0, budget=3500, portee=2.5)

def vertebre(cible=54):
    if "vert" not in _mem_v:
        c = Champ((-1.1, -.55, -.75), (1.1, .55, 1.35), .04, OS); c.cap((0, -.30, 0), (0, .30, 0), .36, None, .1); c.cap((0, -.36, 0), (0, -.30, 0), .42); c.cap((0, .30, 0), (0, .36, 0), .42); c.chaine([(0, 0, .3), (0, .12, .75), (0, .30, 1.15)], [.17, .13, .09], .08, plat=((1, 0, 0), .6))
        for s in (-1, 1): c.chaine([(s * .25, 0, .1), (s * .62, .08, .25), (s * .9, .16, .18)], [.15, .11, .08], .08)
        _mem_v["vert"] = c.maille(cible, angle=50)
    return _mem_v["vert"].copie()
_mem_v = {}
@element
def cage_thoracique():
    """Allée de côtes : échine le long de y, praticable dessous (6 m de haut)."""
    r = R_(7); P = []; n = 17; Y = np.linspace(8.2, -8.0, n); zs = lambda y: 5.9 - 3.6 * max(0, (abs(y - .6) / 8.8)) ** 2.4; xs = lambda y: .55 * math.sin(y * .28)
    for i, y in enumerate(Y):
        if i in (13,): continue
        pe = math.degrees(math.atan2(zs(y - .3) - zs(y + .3), -.6)); P.append(vertebre().bouge(None, e=1.12 - .25 * abs(y) / 8).bouge(euler(180 - pe if abs(pe) > 90 else -pe, r.normal(0, 4), r.normal(0, 4)), (xs(y), y, zs(y) + (0 if i < 13 else -.5))))
    for i in range(10):
        y = 5.4 - i * 1.15; k = math.sin(math.pi * (i + 1.6) / 12) ** .7
        for s in (-1, 1):
            cas = (s > 0 and i in (3, 7)) or (s < 0 and i == 8); W, H = 3.9 * k + .3, zs(y); Q = []
            for t in np.linspace(0, 1, 9): a = -.15 + t * 2.75; Q.append((xs(y) + s * (W * math.sin(min(a, 2.6)) ** .85 if a > 0 else a * .5) if a > 0 else xs(y) + s * .2, y - 1.0 * t + .5 * t * t + r.normal(0, .03), H * (.5 + .5 * math.cos(min(a, 3.0))) * 1.03 - .15 * t))
            Q = np.array(Q)[:5 if cas else 9]; R = np.array([.20, .24, .22, .21, .20, .19, .18, .15, .09])[:len(Q)] * (1.05 - .1 * abs(i - 4) / 5); P.append(tube(Q, R, 6, OS, .08, "casse" if cas else "rond", "ouvert", i * 2 + (s > 0), 60, plat=(.8, 1.25)))
            if cas: e = Q[-1] * A(1.05, 1, 0) + A(s * .5, .3, .12); P.append(tube([e, e + A(s * .3, 1.2, .05), e + A(s * .1, 2.3, .0)], [.2, .18, .08], 6, OS, .08, "rond", "casse", i + 40, 60))
    c = Champ((-2.6, 7.2, -.3), (2.6, 10.6, 3.4), .07, OS)  # bassin
    for s in (-1, 1): c.chaine([(s * .3, 8.4, 2.1), (s * 1.2, 8.9, 2.5), (s * 2.0, 8.7, 2.7), (s * 2.2, 8.0, 2.2)], [.35, .30, .26, .2], .2, plat=((0, 1, 0), .6)); c.chaine([(s * 1.1, 8.9, 2.2), (s * 1.35, 9.2, 1.2), (s * .9, 9.6, .5), (s * .15, 9.6, .75)], [.42, .40, .26, .2], .2); c.creuse((s * 1.8, 9.3, 1.2), (s * 1.2, 9.3, 1.2), .33, None, .08)
    c.chaine([(0, 8.2, 2.5), (0, 9.0, 1.9), (0, 9.7, 1.6)], [.42, .35, .12], .2); c.bosse(lambda X, Y, Z: .03 * fbm(X, Y, Z, .9, 2)); P.append(c.maille(520, angle=55)); P.append(os_long((1.8, 9.6, .3), (4.9, 8.3, .25), .24, OS, 6, 3)); P.append(os_long((-1.7, 9.7, .3), (-3.4, 11.9, .25), .24, OS, 6, 4, True))
    for p in P: p.bouge(None, (0, -1.6, 0))
    P = [p.vire(lambda c, n: c[:, 2] < -.35) for p in P]; col = []
    for i in range(1, 9, 1):
        y = 5.4 - i * 1.15 - 2.2; W = 3.9 * math.sin(math.pi * (i + 1.6) / 12) ** .7 + .3
        for s in (-1, 1): col.append(cc((s * W * .97, y, 1.3), .28, 2.6))
    finit("cage_thoracique", P, col=col + [cb((0, 7.4, 1.4), (4.4, 2.2, 2.8))], pv=0, budget=3500, portee=2.5)

@element
def sapin_mort():
    r = R_(9); P = []; T = np.array([(0, 0, -.3), (.05, 0, 1.6), (-.05, .06, 3.6), (.08, .02, 6.0), (.0, -.05, 8.4), (.1, 0, 10.4), (.12, .02, 12.0)]); P.append(tube(T, [.36, .27, .23, .18, .12, .07, .01], 8, ECORCE, .10, "pointe", "ouvert", 1, 60, us=.6)); z = 1.8; k = 0
    while z < 11.1:
        n = 5 if z < 8 else 4; a0 = r.uniform(0, 6.28)
        for i in range(n):
            if r.random() < .13: continue
            a = a0 + i / n * 6.283 + r.normal(0, .2); L = (3.6 - .29 * z) * r.uniform(.65, 1.12) + .25; d = A(math.cos(a), math.sin(a), 0); c = A(np.interp(z, T[:, 2], T[:, 0]), np.interp(z, T[:, 2], T[:, 1]), z + r.normal(0, .1)); cas = r.random() < .2; L = L * .45 if cas else L; Q = [c, c + d * L * .4 + A(0, 0, -.02 * L), c + d * L * .75 + A(0, 0, -.22 * L), c + d * L + A(0, 0, -.40 * L)]; ra = .055 * (1.2 - z / 16); P.append(tube(Q, [ra * 1.5, ra, ra * .7, ra * .3], 3, ECORCE, .1, "pointe", "ouvert", k, 70, us=.5))
            s = A(-d[1], d[0], 0)
            if not cas:
                for t, g in ((.34, -1), (.5, 1), (.66, -1), (.82, 1)) if L > 1.0 else (): q = c + d * L * t - A(0, 0, .40 * L * t ** 2.2); e = q + (s * g + d * .7) * L * .30 - A(0, 0, .16 * L); P.append(tube([q, e], [ra * .6, .01], 3, ECORCE, .1, "pointe", "ouvert", k + 90, 70, us=.5))
                if z < 10.3 and r.random() < .5:  # neige lourde sur la branche, frange de givre dessous
                    w = .17 * L ** .7; S = [np.array(Q[0]) * .75 + np.array(Q[1]) * .25, np.array(Q[1]) * .5 + np.array(Q[2]) * .5, np.array(Q[3]) * .8 + np.array(Q[2]) * .2]; P.append(ruban([x + A(0, 0, .02) for x in S], [(0, 0, 1)] * 3, [w, w * 1.25, w * .35], [.07, .10, .03], NEIGE, .045, .1)); u = P[-1]; m = len(u.V) // 3; u.F = np.concatenate([u.F, [[0, 2 * m, 1], [1, 2 * m, 2 * m + 1], [1, 2 * m + 1, 2], [2, 2 * m + 1, 2 * m + 2]]]); u.c = np.full(len(u.F), NEIGE); u.ao = .6
            k += 1
        z += r.uniform(.72, 1.0)
    c = Champ((-1.5, -1.4, -.4), (1.5, 1.4, .8), .06, NEIGE); c.plus(lambda X, Y, Z: Z - .42 * np.exp(-(X ** 2 + Y ** 2 * 1.2) / .7) + .06 - .06 * fbm(X, Y, X * 0, .8, 3)); P.append(c.maille(90, angle=60, us=.1).vire(lambda c, n: (n[:, 2] < .1) | (np.hypot(c[:, 0], c[:, 1]) > 1.35))); finit("sapin_mort", P, col=[cc((0, 0, 2.5), .32, 5)], pv=3, budget=1800, us=.4, portee=1.2)

@element
def corne_runique():
    r = R_(11); P = [bloc((0, .1, .28), (2.6, 1.9, .65), rot("z", 2), 900, LISSE, 6, .14), bloc((0, .1, .80), (2.0, 1.45, .55), rot("z", -2), 901, LISSE, 6, .13), bloc((.05, .15, 1.35), (1.25, 1.0, .70), rot("z", 3), 902, LISSE, 6, .14)]; P += tresse(surf_plan((-1.2, -.87, .30), (2.4, 0, 0), (0, 0, .17), (0, -1, 0)), 0, 1, 3, 18, .10, .05, enf=.06)
    t = np.linspace(0, 1, 15); an = np.radians(215 - 205 * t); C = np.stack([1.55 * np.cos(an) * 1.05 + .2, .15 + .25 * np.sin(t * 3), 2.95 + 1.45 * np.sin(-an) * -1 * -1 + 0 * t], 1); C = np.stack([-.1 + 1.75 * np.cos(np.radians(170 + 215 * t)) * (1 - .1 * t), .15 - .55 * t ** 2, 3.15 + 1.45 * np.sin(np.radians(170 + 215 * t)) * (1 + .15 * t)], 1); R = .06 + .56 * t ** 1.35; R[-1] *= 1.12; T = nor(np.gradient(C, axis=0)); P.append(tube(C, R, 12, OS, .02, "ouvert", "plat", 3, 60, us=.5)); ro = np.stack(repere(T[-1]), 1); P.append(tour([(R[-1] * .98, 0), (R[-1] * .80, -.25), (R[-1] * .55, -.8), (0, -1.1)], 12, OBSI, 4, us=.2).bouge(ro, C[-1]))
    f = P[-1]; n = np.cross(f.V[f.F[0][1]] - f.V[f.F[0][0]], f.V[f.F[0][2]] - f.V[f.F[0][0]]); f.F = f.F[:, ::-1] if n @ (C[-1] - f.V[f.F[0]].mean(0)) < 0 and 0 else f.F
    for i, (l, c) in {1: (.10, OR), 4: (.12, FER), 7: (.16, OR), 10: (.18, FER), 14: (.20, OR)}.items():
        q = np.stack(repere(T[i]), 1); a = R[i]; P.append(tour([(a * .97, -l), (a + .05, -l * .8), (a + .075, 0), (a + .05, l * .8), (a * 1.0, l)], 12, c, i, .01, us=.2).bouge(q, C[i]))
    Rr = np.interp(np.linspace(0, 1, 60), t, R); Cc = np.stack([np.interp(np.linspace(0, 1, 60), t, C[:, k]) for k in range(3)], 1); Tt = nor(np.gradient(Cc, axis=0))
    def S(s, v): x = np.clip(s, 0, 59); j = int(min(x, 58)); g = x - j; c = Cc[j] * (1 - g) + Cc[j + 1] * g; t_ = nor(Tt[j] * (1 - g) + Tt[j + 1] * g); ra = Rr[j] * (1 - g) + Rr[j + 1] * g; lat = A(0, -1, 0); lat = nor(lat - t_ * (lat @ t_)); up = np.cross(t_, lat); a = (v - .5) * 1.0; n = lat * math.cos(a) + up * math.sin(a); return c + n * (ra + .005), n
    for i, ch in enumerate("hemdalruna".replace("d", "th"[:1])): P += rune(ch, lambda u, v, i=i: S(33 + i * 2.0 + (.15 + u * .7) * 1.6 + (3.2 if i > 3 else 0), v * .8 + .1), OR, .16, .025, .2, .02)
    for s, i in ((-1, 3), (1, 9)):  # fourches de fer
        c = C[i]; b = A(c[0] * .55, .15, 1.6); P.append(tube([b, (b + c) / 2 + A(0, .0, .0), c - A(0, 0, R[i])], [.09, .07, .08], 6, FER, .06, "plat", "ouvert", 5 + s, us=.3)); a = np.linspace(-1.9, 1.9, 6); q = np.stack(repere(T[i]), 1); P.append(tube([c + (-A(0, 0, 1) * math.cos(x) + nor(np.cross(T[i], (0, 0, 1))) * math.sin(x)) * (R[i] + .04) for x in a], .05, 5, FER, .05, "plat", "plat", 8 + s, us=.3))
    a = np.linspace(0, 1, 7); q0, q1 = C[4], C[10]; P.append(tube(np.stack([q0 + (q1 - q0) * x - A(0, .15 + .25 * math.sin(math.pi * x), 1.35 * math.sin(math.pi * x) * .55) - A(0, 0, .25) for x in a]), .035, 4, FER, .25, "plat", "plat", us=.3)); P += gravats(3, lambda r: (r.normal(0, 1), -1.35), (.25, .5), 3); finit("corne_runique", [fonds(p) for p in P], col=[cb((0, .1, .55), (2.6, 1.9, 1.1)), cb((0, .1, 1.4), (1.3, 1.0, .7)), cb((.2, 0, 3.1), (3.8, 1.0, 2.9))], pv=5, metal=True, us=.4, budget=1600, portee=1)

@element
def autel():
    r = R_(13); P = [bloc((-.95, .02, .45), (.75, 1.15, 1.05), rot("z", 4), 910, ROCHE, 6, .16), bloc((1.0, -.02, .43), (.70, 1.1, 1.0), rot("z", -5), 911, ROCHE, 6, .16), bloc((.0, .1, .38), (1.1, .8, .85), rot("z", 2), 912, LISSE, 5, .16)]
    c = Champ((-1.8, -1.05, .7), (1.8, 1.05, 1.6), .035, LISSE); c.plus(s_boite((0, 0, 1.12), (3.1, 1.6, .38), rot("z", 1), .03)); c.creuse((-.9, 0, 1.44), (.9, 0, 1.44), .30, None, .05, CHAIR); c.creuse((.9, 0, 1.36), (1.75, -.3, 1.30), .09, .10, .03, CHAIR); c.creuse((-.5, -.1, 1.38), (-.6, -.95, 1.33), .08, .09, .03, CHAIR); [c.moins(s_plan(p, -nor(A(*n)))) for p, n in (((1.45, -.7, 1.3), (1, -.8, .5)), ((-1.45, .7, 1.25), (-1, 1, .3)), ((-1.5, -.65, 1.0), (-1, -.6, -.4)))]; c.bosse(lambda X, Y, Z: .018 * fbm(X, Y, Z, 1.6, 3) + np.clip(fbm(X, Y, Z, .8, 8) - .5, 0, .15)); P.append(c.maille(330, angle=42)); S = surf_plan((-1.4, -.83, 1.10), (2.8, 0, 0), (0, 0, .09), (0, -1, 0)); P += tresse(S, 0, 1, 4, 24, .06, .035, enf=.05)
    P.append(crane(120, seed=2).bouge(None, e=.30).bouge(euler(-5, 4, 14), (1.05, .25, 1.30))); P.append(crane(100, seed=3, machoire=False).bouge(None, e=.29).bouge(euler(0, 70, 40), (-1.15, .35, 1.44)))
    P.append(planche((-.25, .28, 1.34), (.28, .18, 1.36), .055, .012, (0, 0, 1), FER, 1, (0, .10), 4, 0, .2)); P.append(tube([(-.25, .28, 1.34), (-.42, .31, 1.35)], .018, 4, BOIS, .05, "plat", "plat"))
    for i, (x, y, h) in enumerate(((-1.35, -.45, .22), (-1.22, -.55, .14), (1.32, .52, .26), (1.42, .40, .13), (1.2, .58, .10))): P.append(tube([(x, y, 1.28), (x + .008, y, 1.31 + h * .5), (x, y, 1.30 + h)], [.055, .04, .036], 5, OS, .1, "plat", "ouvert", i, us=.1))
    P += gravats(3, lambda r: (r.normal(0, 1.4), -1.0), (.2, .45), 5); finit("autel", [fonds(p) for p in P], col=[cb((0, 0, .65), (3.0, 1.5, 1.3))], pv=5, budget=1000, portee=.7)

if __name__ == "__main__": lance(sys.argv[1:])
