"""Royaume des morts : drakkars, porte de Hel, main géante, ossements, stèle."""
from formes import *
import asgard; GENS.clear()
from montagnes import vertebre; GENS.clear()
R_ = np.random.default_rng

def coque(L, B, brise=0.0, seed=1):
    """Coque à clins le long de y ; avant en -y. Retourne pièces et forme(t, s)."""
    r = R_(seed); P = []; b = lambda t: B * (1 - abs(t) ** 2.7) ** .75 + .03; zs = lambda t: 1.55 + 2.0 * abs(t) ** 3.2; zk = lambda t: .10 + 1.55 * abs(t) ** 6
    def f(t, s): a = s * math.pi / 2; return A(b(t) * math.sin(a) ** .8, t * L / 2, zk(t) + (zs(t) - zk(t)) * (1 - math.cos(a)) ** .85)
    ns, nt = 7, 14; Tt = np.sign(np.linspace(-1, 1, nt + 1)) * np.abs(np.linspace(-1, 1, nt + 1)) ** .9 * .985
    def troue(i, j, c): 
        if not brise: return False
        t = (Tt[i] + Tt[i + 1]) / 2; s = (j + .5) / ns; h = B1(t * 3.1 + c * 5 + s * .8, 5) + .8 * B1(t * 7.7 + s * 3.1 + c, 9); return h > .55 - .25 * brise * (s > .5) or (c > 0 and abs(t - .12) < .30 and s > .22 + .5 * abs(t - .12)) or (c < 0 and s > .72 and abs(t + .3) < .4)
    for c in (-1, 1):
        for j in range(ns):
            V, F, UV = [], [], []
            for i in range(nt + 1):
                s0, s1 = j / ns, (j + 1) / ns; p, q = f(Tt[i], s0), f(Tt[i], s1); n = nor(np.cross(f(min(Tt[i] + .01, 1), s0) - f(Tt[i] - .01, s0), q - p)); n = n * (1 if n[0] > 0 else -1); w = r.normal(0, .006); lo = p + n * .055 - (q - p) * .10; hi = q + n * (.012 + w); V += [lo, hi, p - n * .015]
            V = np.array(V) * A(c, 1, 1); y = V[:, 1]
            for i in range(nt):
                if troue(i, j, c): continue
                a, e = i * 3, i * 3 + 3; T = [[a, e, e + 1], [a, e + 1, a + 1], [a + 2, e + 2, e], [a + 2, e, a], [e + 1, e + 2, a + 2], [e + 1, a + 2, a + 1]]  # clin, chant, vaigrage
                w = .30; T = T if c > 0 else [t[::-1] for t in T]; F += T
                for t in T: UV.append([((v % 3 == 1) * w / 2.5 + j * .37 + (v % 3 == 2) * .03, y[v] / 2.5) for v in t])
            if F: P.append(Piece(V, F, BOIS, np.array(UV), 32, .6))
    # quille, étraves
    T = np.linspace(-1, 1, 13); P.append(tube([A(0, t * L / 2, zk(t) - .05) for t in T], .11, 5, BOIS, .05, "plat", "plat", 2, 45, plat=(.8, 1.4), us=.6))
    return P, f, zs, b
def _fil(p): return p
def drakkar_(nom, L, brise, budget, col, pv):
    r = R_(31); P, f, zs, b = coque(L, 2.15, brise); hx = lambda t, c, z: A(c * b(t) * .97, t * L / 2, z)
    # étrave et étambot recourbés, tête de dragon et queue en volute
    y0 = -L / 2 * .985; P.append(tube([(0, y0 + .35, 1.4), (0, y0 - .25, 2.9), (0, y0 - .55, 4.0), (0, y0 - .45, 4.7)], [.16, .17, .17, .19], 6, BOIS, .05, "ouvert", "ouvert", 3, 50, plat=(.8, 1.3))); P.append(tete_dragon(560, BOIS, 1.0).bouge(None, e=1.25).bouge(euler(4), (0, y0 - .50, 4.35)))
    if not brise: a = np.linspace(-.4, 5.6, 13); Q = [(0, -y0 - .35, 1.4), (0, -y0 + .25, 2.9)] + [(0, -y0 - .05 + (.75 - .10 * x) * math.cos(x), 4.0 + (.75 - .10 * x) * math.sin(x)) for x in a]; P.append(tube(Q, np.linspace(.17, .05, len(Q)), 6, BOIS, .05, "pointe", "ouvert", 4, 50, plat=(.8, 1.3)))
    else: P.append(tube([(0, -y0 - .35, 1.4), (0, -y0 + .2, 2.6), (0, -y0 + .3, 3.3)], [.17, .17, .15], 6, BOIS, .05, "casse", "ouvert", 4, 50, plat=(.8, 1.3)))
    for t in np.linspace(-.78, .78, 9):  # membrures
        for c in (-1, 1): sm = 1.0 if not brise else r.uniform(.75, 1.12); P.append(tube([f(t, s) * A(c * .955, 1, 1) + A(0, 0, .05) for s in np.linspace(.05, sm, 4)], .06, 4, BOIS, .06, "casse" if brise else "plat", "ouvert", int(t * 50) + c, 45, us=.4))
    for i, t in enumerate(np.linspace(-.62, .62, 8)):  # bancs
        if brise and i in (2, 4, 5): continue
        z = 1.12 + .5 * abs(t) ** 3; w = b(t) * .86; P.append(planche((-w, t * L / 2, z), (w if not brise or i % 3 else w * .2, t * L / 2, z + (0 if not brise else r.normal(0, .06))), .30, .06, (0, 0, 1), BOIS, 1, (0, .2 if brise else 0), i))
    for x in (-.62, 0, .62):
        for t0, t1 in ((-.72, -.05), (0, .72)):
            if brise and t0 == 0 and x >= 0: continue
            P.append(planche((x, t0 * L / 2, .52), (x, t1 * L / 2, .52), .56, .05, (0, 0, 1), PLANCHES, 1, (.05, .4 if brise else .05), int(x * 9) + 3))
    for c in (-1, 1):  # lisse de plat-bord
        T = np.linspace(-.93, .93, 9); T = T if not brise else (T[:5] if c > 0 else T[3:]); P.append(tube([hx(t, c, zs(t) + .04) for t in T], .075, 4, BOIS, .05, "casse" if brise else "plat", "casse" if brise else "plat", 9 + c, 45, us=.5))
        for i, t in enumerate(np.linspace(-.6, .6, 9)):  # boucliers
            if (brise and (c > 0 or i in (0, 1, 4, 6))) or (not brise and i == 6 and c > 0): continue
            q = hx(t, c, zs(t) - .12) + A(c * .13, 0, 0); co = (FER, BOIS, OR)[(i + (c > 0)) % 3] if 0 else BOIS; R_o = np.stack(repere(A(c, 0, .12)), 1); P.append(tour([(.47, -.03), (.48, .02), (.15, .05), (.13, .10), (0, .15)], 9, FER, i, .02, us=.3).bouge(R_o, q)); u = P[-1]; g = np.linalg.norm(u.V[u.F].mean(1) - q, axis=1) > .17; u.c[g] = BOIS
    if not brise:
        P.append(tube([(0, .3, .5), (.03, .3, 4), (0, .34, 8.6)], [.17, .15, .10], 7, BOIS, .04, "rond", "ouvert", 12, 50, us=.4)); P.append(tube([(-3.4, .1, 7.3), (0, .05, 7.75), (3.5, .1, 7.5)], [.07, .11, .07], 5, BOIS, .05, "rond", "rond", 13, 50, us=.4))
        # voile en lambeaux gonflée, deux faces
        nu, nv = 8, 5; V, UV, F = [], [], []; h = R_(5)
        for j in range(nv + 1):
            for i in range(nu + 1): u, v = i / nu, j / nv; x = -3.3 + 6.7 * u; bas = 1 - .62 * abs(B1(u * 2.1, 6)) - .10 * (i % 2); V.append((x * (1 - .06 * v), .08 - .9 * math.sin(math.pi * u) * math.sin(math.pi * min(1, v * .8 + .12)) + h.normal(0, .03), 7.55 - .25 * abs(u - .45) - 4.2 * v * bas)); UV.append((u * 3.3, -v * 2.1))
        for j in range(nv):
            for i in range(nu):
                if (i, j) in ((2, 2), (6, 3), (5, 4), (1, 4)): continue
                a = j * (nu + 1) + i; F += [[a, a + 1, a + nu + 2], [a, a + nu + 2, a + nu + 1]]
        m = len(V); P.append(Piece(V + (np.array(V) + A(0, .02, 0)).tolist(), F + [[v + m for v in t[::-1]] for t in F], FIBRE, np.array([[UV[v] for v in t] for t in F] + [[UV[v] for v in t[::-1]] for t in F]), 70, .5)); P[-1].ao = .45
        for q in ((0, y0 + .2, 3.4), (0, -y0 - .2, 3.4), (-2.1, 1.6, 1.7), (2.1, 1.6, 1.7)): P.append(tube([(0, .33, 8.3), q], .025, 3, FIBRE, .05, "ouvert", "ouvert", us=.2))
        for i, t in enumerate((-.35, -.05, .3)):
            for c in (-1, 1): q = hx(t, c, zs(t) - .25); P.append(tube([q - A(c * 1.0, 0, -.25), q + A(c * 1.6, .1, -.6), q + A(c * 3.1, .2, -1.15)], .045, 4, BOIS, .05, "ouvert", "plat", i, us=.4)); e = q + A(c * 3.1, .2, -1.15); P.append(planche(e, e + A(c * .85, .05, -.3), .20, .035, (0, 0, 1), BOIS, 1, (0, 0), i))
    else:
        P.append(tube([(0, .3, .4), (.25, .2, 1.8), (.45, .1, 2.6)], [.17, .16, .15], 7, BOIS, .04, "casse", "ouvert", 12, 50)); P.append(tube([(.9, -.6, 1.9), (3.0, -2.2, 1.0), (5.2, -3.9, .3)], [.15, .14, .11], 7, BOIS, .04, "rond", "casse", 13, 50))
        V0 = Champ((-.2, -6.2, -.8), (6.6, -.2, 3.0), .10, FIBRE); V0.plus(lambda X, Y, Z: np.maximum(np.maximum(np.abs(Z - (.35 + 1.45 * np.exp(-((X * .62 + Y * .78 + .5) ** 2) / .5) * np.clip(1 - X / 6, 0, 1) + .14 * np.sin(X * 3.1 + Y * 2) + .12 * bruit(X, Y, X * 0, .6, 2))) - .05, np.hypot((X - 3.1) / 2.5, (Y + 2.9) / 1.9) - 1 + .3 * bruit(X, Y, X * 0, .6, 8)), 0 * X - 9)); P.append(V0.maille(330, angle=60, us=.6))
    return P
@element
def drakkar(): finit("drakkar", drakkar_("drakkar", 18, 0, 5000, None, 6), sol=False, col=[cb((0, 0, .35), (2.8, 13, .5)), cb((-2.0, 0, 1.1), (.4, 11, 1.3)), cb((2.0, 0, 1.1), (.4, 11, 1.3)), cb((-1.3, -6.6, 1.7), (.5, 3.4, 1.8), -22), cb((1.3, -6.6, 1.7), (.5, 3.4, 1.8), 22), cb((-1.3, 6.6, 1.7), (.5, 3.4, 1.8), 22), cb((1.3, 6.6, 1.7), (.5, 3.4, 1.8), -22), cc((0, -9.2, 3.8), .4, 4), cc((0, .3, 4.5), .2, 8)], pv=8, budget=5000, portee=1.6)
@element
def drakkar_epave():
    P = drakkar_("drakkar_epave", 20, 1.0, 5000, None, 6); [p.bouge(euler(0, 17, 0) @ rot("x", 3), (0, 0, -.35)) for p in P]; r = R_(8); c = Champ((-5.4, -9.6, -.5), (5.4, 10.6, 1.4), .16, SABLE); c.plus(lambda X, Y, Z: Z - .85 * np.exp(-((X + 1.9 - .3 * np.sin(Y * .4)) / 1.3) ** 2) * np.exp(-(Y / 7.5) ** 4) - .55 * np.exp(-((X - .4) / 1.2) ** 2 - ((Y - 4) / 3.2) ** 2) - .10 * fbm(X, Y, X * 0, .3, 5) + .10); P.append(c.maille(330, angle=65).vire(lambda c, n: (n[:, 2] < .15) | (c[:, 2] < -.05)))
    for i in range(12): a = r.uniform(0, 6.28); x, y = 1.9 + r.normal(0, 1.4), r.normal(1, 3.6); P.append(planche((x, y, .06), (x + math.cos(a) * r.uniform(.7, 2), y + math.sin(a) * r.uniform(.7, 2), r.uniform(.05, .5)), .28, .05, (0, 0, 1), BOIS, 1, (.2, .3), i + 40))
    for i in range(3): P.append(crane(100, seed=i, machoire=i == 0).bouge(None, e=.28).bouge(euler(r.normal(0, 30), r.normal(0, 30), i * 100), (1.2 + i * .9, 2.2 - i * 1.4, .05)))
    P = [p.vire(lambda c, n: c[:, 2] < -.25) for p in P]; finit("drakkar_epave", P, col=[cb((-1.3, 0, .9), (2.0, 13, 1.8)), cb((-.3, -7.3, 1.5), (1.2, 3.6, 2.6)), cb((-.3, 7.6, 1.3), (1.2, 3.4, 2.4)), cc((-.3, -10.2, 3.0), .45, 5)], pv=6, budget=5000, portee=1.8)

@element
def os_tas():
    r = R_(41); c = Champ((-1.7, -1.5, -.2), (1.7, 1.5, 1.2), .055, OS); c.plus(lambda X, Y, Z: Z - .50 * np.exp(-(X ** 2 + 1.3 * Y ** 2) / .75) + .10 - .10 * cellule(X, Y, Z, 1.6, 1) - .04 * fbm(X, Y, Z, 2, 3)); P = [c.maille(110, angle=40).vire(lambda c, n: (n[:, 2] < .05) | (np.hypot(c[:, 0], c[:, 1]) > 1.55))]
    for i in range(11): a = r.uniform(0, 6.28); d = r.uniform(.2, 1.0); q = A(math.cos(a) * d, math.sin(a) * d, .48 * math.exp(-d * d / .75) + .04); b = r.uniform(0, 6.28); L = r.uniform(.5, .95); e = A(math.cos(b), math.sin(b), r.normal(-.1, .35)) * L * .5; P.append(tube([q - e, q - e * .8, q + e * .8, q + e], [.055, .032, .032, .058], 4, OS, .1, "rond" if i % 3 else "casse", "rond", i, 60, us=.5))
    for i, (x, y, z) in enumerate(((0, -.30, .42), (.55, -.45, .16), (-.55, -.15, .32), (-.25, .5, .14), (.35, .35, .24))): P.append(crane(96, seed=i, machoire=False).bouge(None, e=.30).bouge(euler(r.normal(-8, 18), r.normal(0, 25), r.normal(0, 50) + (180 if y > .3 else 0)), (x, y, z)))
    for i in range(5): y = -.35 + i * .13; P.append(tube([(.75, y, .10), (.95, y, .42), (1.25, y + .03, .45), (1.42, y + .05, .12)], [.028, .026, .022, .012], 3, OS, .1, "pointe", "ouvert", i, us=.5))
    finit("os_tas", P, col=[cb((0, 0, .25), (1.8, 1.5, .55))], pv=2, budget=900, portee=.5)

@element
def main_geante():
    c = Champ((-3.4, -3.2, -.7), (3.4, 3.0, 7.6), .06, LISSE); c.chaine([(.35, .5, -1), (.15, .25, 1.0), (0, 0, 2.3)], [1.05, .95, .88], .3, plat=((0, 1, 0), .85)); c.plus(s_boite((0, -.08, 3.35), (2.25, .95, 2.0), euler(6), .40), k=.5); c.ell((1.0, -.35, 2.95), (.62, .62, .95), euler(0, 14, 0), .35); c.ell((-.85, -.30, 2.9), (.5, .5, .85), None, .3)
    D = [(-.92, 4.20, (1.05, .80, .62), .33, -10, (8, 26, 34)), (-.32, 4.42, (1.25, .95, .70), .37, -3, (4, 20, 30)), (.32, 4.40, (1.18, .90, .68), .36, 4, (10, 32, 40)), (.92, 4.15, (.95, .72, .55), .31, 12, (18, 40, 48))]
    for i, (x, z, L, ra, ou, pl) in enumerate(D):  # doigts crispés
        p = A(x, -.02, z); a = 0; Q = [p - A(0, 0, .5)]; Q.append(p)
        for l, q in zip(L, pl): a += q; d = A(math.sin(math.radians(ou)) * math.cos(math.radians(a)), -math.sin(math.radians(a)), math.cos(math.radians(a)) * math.cos(math.radians(ou))); p = p + d * l; Q.append(p)
        if i == 1: Q = Q[:4]  # doigt brisé
        c.chaine(Q, [ra * 1.2, ra * 1.2, ra * 1.05, ra * .95, ra * .76][:len(Q)], .10)
        for q in Q[2:4]: c.ell(q + A(0, .10, .02), (ra * 1.14, ra * 1.0, ra * .85), None, .08)
        if i != 1: d = nor(Q[-1] - Q[-2]); c.ell(Q[-1] + d * .12 + A(0, .16, .05), (ra * .55, .10, .24), euler(-a), .03)
    c.chaine([(.95, -.25, 2.7), (1.65, -.62, 3.3), (2.0, -1.05, 4.0), (1.92, -1.55, 4.5)], [.52, .45, .40, .30], .18)
    for x in (-.55, 0, .55): c.cap((x * .8, .46, 3.0), (x * 1.05, .42, 4.2), .09, .12, .12)
    c.creuse((-.9, -.75, 3.3), (.8, -.85, 3.75), .06, None, .06); c.creuse((-.8, -.75, 2.75), (.4, -.85, 3.3), .05, None, .06); c.plus(s_tore((.08, .12, 1.75), 1.0, .16, euler(4, 5)), None, None, .05); c.plus(s_tore((.10, .16, 1.35), 1.02, .13, euler(4, 5)), None, None, .05)
    c.creuse((-1.2, .8, 2.2), (-.6, .9, 4.0), .05, .03, .02); c.bosse(lambda X, Y, Z: .035 * fbm(X, Y, Z, .7, 4) + np.clip(fbm(X, Y, Z, .35, 23) - .5, 0, .3) * .8 * np.clip(4 - Z, 0, 1)); c.moins(s_plan((-.32, 0, 6.3), (0, .3, -1)), (-.85, -1.9, 6.1), (.25, .6, 7.6), 0, ROCHE); p = c.maille(2700, angle=52, sans_bas=-.4); p.bouge(euler(-6, -9, 0)); P = [p] + gravats(5, lambda r: (r.normal(0, 1.7), -1.7 + r.normal(0, .4)), (.4, .8), 6)
    d = Champ((-3.2, -3.0, -.4), (3.2, 3.0, 1.2), .12, SABLE); d.plus(lambda X, Y, Z: Z - .62 * np.exp(-((X - .3) ** 2 + (Y - .3) ** 2) / 2.4) + .10 - .06 * fbm(X, Y, X * 0, .5, 3)); P.append(d.maille(110, angle=65).vire(lambda c, n: (n[:, 2] < .1) | (c[:, 2] < -.06))); finit("main_geante", [fonds(p, -.1) for p in P], col=[cc((.1, .2, 1.3), 1.05, 2.6), cb((-.4, 0, 4.0), (2.7, 1.5, 3.0))], pv=0, budget=3000, portee=1.6)

@element
def porte_hel():
    r = R_(51); P = []
    for s in (-1, 1):  # piédroits, crânes empilés
        z = 0
        for k, h in enumerate((1.6, 2.0, 2.1, 2.0, 2.2, 1.9, 1.4)): P.append(bloc((s * (6.3 - .06 * k), r.normal(0, .06), z + h / 2), (2.8 - .16 * k + (.7 if k == 0 else 0), 2.6 - .12 * k + (.6 if k == 0 else 0), h * 1.02), euler(r.normal(0, .5), r.normal(0, .5), r.normal(0, 1.6)), 960 + k + 10 * s, ROCHE if k % 3 == 1 else CENDRE, 6, .13)); z += h
        for k in range(6): P.append(crane(84, seed=k % 3 + 3 * (s > 0), machoire=False).bouge(None, e=1.15).bouge(euler(-4 + r.normal(0, 5), r.normal(0, 9), s * -8 + r.normal(0, 10)), (s * (5.35 + .55 * (k % 2)), -1.42 + .04 * k, 1.7 + k * 1.55)))
        for k in range(5): z0 = 2.2 + k * 2.1; P.append(tube([(s * 7.2, -.5, z0), (s * 8.3, -.8, z0 + .5), (s * 8.7, -1.3, z0 + 1.5), (s * 8.3, -1.7, z0 + 2.5)], [.26, .24, .18, .03], 5, OS, .08, "pointe", "ouvert", k, 60, plat=(1, .7)))
    a = np.radians(np.linspace(8, 172, 12))  # arc de côtes et linteau
    for i in range(9): t = math.radians(18 + i * 18); d = A(math.cos(t), 0, math.sin(t)); q = A(0, 0, 11.6) + d * A(5.6, 1, 3.6); P.append(bloc(q, (1.7, 2.1, 1.95 if i != 4 else 2.4), rot("y", -math.degrees(t)), 990 + i, CENDRE if i % 2 else ROCHE, 5, .15))
    for i in range(8):
        if i in (3, 4): continue
        t = math.radians(16 + i * 21); q = A(math.cos(t) * 6.3, -.3, 11.9 + math.sin(t) * 4.2); e = A(math.cos(t) * 1.1, -.5, 1.2 + .8 * math.sin(t)); P.append(tube([q, q + e * .8 + A(0, -.3, 0), q + e * 1.5 + A(0, -1.1, .2)], [.26, .19, .03], 5, OS, .1, "pointe", "ouvert", i + 20, 60))
    P.append(crane(470, OS, False, True, 0, 9).bouge(None, e=3.6).bouge(euler(10), (0, -1.15, 13.1)))
    for s in (-1, 1):  # vantaux de fer, légèrement gauchis
        F = []; H = lambda x: 11.4 + 3.3 * math.sqrt(max(0, 1 - (x / 5.1) ** 2))
        for i in range(4):
            x = s * (.62 + i * 1.23)
            for k, (z0, z1) in enumerate(((.05, 4.0), (4.05, 8.1), (8.15, None))): z1 = z1 or H(abs(x) + .2) + .25; F.append(planche((x, .15 + r.normal(0, .03), z0), (x + r.normal(0, .01), .15 + r.normal(0, .03), z1), 1.21, .22, (0, -1, 0), FER, 1, (0, 0), 1000 + i * 3 + k + 20 * s, .0, .5))
        for x, w, z0, z1 in ((2.5, 4.9, .08, 11.7), (1.85, 3.6, 11.6, 14.3)): F.append(planche((s * x, .27, z0), (s * x, .27, z1), w, .08, (0, -1, 0), FER, 1, (0, 0), 1090 + int(z0), 0, .6))  # fond plein : aucun jour entre les lames
        for z in (1.1, 4.05, 7.2, 10.2):  # pentures à volutes
            F.append(planche((s * .12, -.03, z), (s * 4.75, -.03, z + .02), .46, .13, (0, -1, 0), FER, 2, (0, 0), 1040 + int(z) + s, .01, .4, effile=(1, .6)))
            for i in (0, 2): F.append(tour([(.13, 0), (.10, .09), (0, .13)], 5, FER, i, us=.3).bouge(euler(90), (s * (.55 + i * 1.18), -.09, z)))
        for z in (2.55, 8.7): F += tresse(surf_plan((s * .35, .03, z), (s * 4.1, 0, 0), (0, 0, .52), (0, -1, 0)), 0, 1, 2, 14, .22, .11, FER, enf=.04, us=.4)
        F.append(crane(150, OS, True, False, 0, 11 + s).bouge(None, e=1.45).bouge(euler(-4), (s * 1.35, -.25, 4.95))); a = np.linspace(0, 6.283, 12); F.append(tube(np.stack([s * 1.35 + .62 * np.sin(a), -.95 - .10 * np.cos(a), 4.75 - .55 + .62 * np.cos(a)], 1), .10, 5, FER, .05, "ouvert", "ouvert", 3, us=.3))
        for i in range(3): F.append(os_long((s * (.35 + i * .0) + s * .1, -.12, 5.9 + i * 1.7), (s * .42, -.14, 7.3 + i * 1.7), .11, OS, 5, i)) if i < 2 else None
        P += [f.bouge(None, (-s * 5.15, 0, 0)).bouge(rot("z", s * 3.5), (s * 5.15, 0, 0)) for f in F if f is not None]
    P += [bloc((x, .1, .06), (3.3, 3.0, .32), euler(0, 0, r.normal(0, 1.5)), 1080 + int(x), CENDRE, 4, .16) for x in (-3.3, 0, 3.3)]; P += gravats(6, lambda r: (r.uniform(-8, 8), -2.4 + r.normal(0, .5)), (.4, 1.0), 14, (CENDRE, ROCHE))
    P = [p.copie().bouge(None, e=1.0) for p in P]; finit("porte_hel", [fonds(p) for p in P], col=[cb((-6.3, 0, 6.6), (2.8, 2.6, 13.2)), cb((6.3, 0, 6.6), (2.8, 2.6, 13.2)), cb((0, .15, 7), (10.2, .5, 14)), cb((0, 0, 15.2), (9, 2.2, 2.6))], pv=0, metal=True, us=.5, budget=4500, portee=1.8)

def _st(brise):
    coupe = (lambda X, Y, Z: Z - 1.25 + .5 * X - .2 * fbm(X, Y, Z, .8, 5)) if brise else None; c, p = asgard._stele(1.5, 3.5, .72, 27, coupe, cible=300 if not brise else 250); p.c[p.c == ROCHE] = CENDRE; P = [p]; f = asgard._pose(c); g = (lambda x, z: z < 1.05 - .5 * x) if brise else (lambda x, z: z < 3.1)
    for i, ch in enumerate("helramnatu"): x, z = (-.21 if i % 2 else .21), 2.85 - (i // 2) * .44; P += rune(ch, lambda u, v: f(x + (u - .5) * .26, z + (v - .5) * .32), LISSE, .16, .035, .2, .015) if g(x, z + .2) else []
    for x in (-.42, .42):
        Z = [z for z in np.linspace(.35, 2.7, 6) if g(x, z + .1)]
        if len(Z) > 1: Q = [f(x * (1 - .06 * z), z) for z in Z]; P.append(ruban([q[0] for q in Q], [q[1] for q in Q], .07, .04, LISSE, .02, .3))
    P.append(crane(96, machoire=False).bouge(None, e=.34).bouge(euler(-14, 9, 12), (.42, -.56, -.03)))
    if brise: d, q = asgard._stele(1.5, 3.5, .72, 27, lambda X, Y, Z: -(Z - 1.35 + .5 * X - .2 * fbm(X, Y, Z, .8, 5)), cible=200); q.c[:] = CENDRE; P.append(q.bouge(None, (0, 0, -1.3)).bouge(euler(-86, 0, 0)).bouge(euler(3, 5, 24), (.35, .45, .22)))
    return P + gravats(3 if not brise else 5, lambda r: (r.normal(0, .5), -.45 + r.normal(0, .25)), (.16, .36), 9, (CENDRE, ROCHE))
@element
def stele(): finit("stele", [fonds(p) for p in _st(0)], col=[cb((0, 0, 1.6), (1.2, .45, 3.2))], pv=3, brise="stele_b", budget=700, portee=.6)
@element
def stele_b(): finit("stele_b", [fonds(p) for p in _st(1)], col=[cb((0, 0, .55), (1.2, .45, 1.1))], pv=0, budget=700, portee=.6)

if __name__ == "__main__": lance(sys.argv[1:])
