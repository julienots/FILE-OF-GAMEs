"""Tenues de chaque personnage : fonction nom(b, M, c) -> pièces."""
from tenues import *
def tete_cou(M): return lambda V: ((V[:, 2] > M.cou - .03 * M.k) & (np.abs(V[:, 0]) < M.xe * .7)) | (M.bras(V)[0] > 1.93)
def mains(M): return lambda V: M.bras(V)[0] > 1.93
# --- Champs d'armure partagés : négatif dedans, en mètres
def pectoral(M, bas=.175, haut=.045, large=.150, creux=.006, pointe=.05):
    k = M.k
    def d(P): x = np.abs(P[..., 0]); z = P[..., 2]; return dmax(creux * k - x, x - large * k + .22 * np.maximum(0, z - M.ep), (M.ep - bas * k - pointe * k * (1 - x / (.15 * k)) + .9 * np.maximum(0, x - .10 * k)) - z, z - (M.cou - haut * k - .12 * x), (M.avant(P) + .012 * k) * 1.)
    return d
def segments(M, z0, z1, n, large, creux=.004, jeu=.004, dos=False):
    k = M.k
    def d(P):
        x = np.abs(P[..., 0]); z = P[..., 2] + x * .28; h = (z1 - z0) / n; q = (z - z0) / h; c = np.abs(q - np.floor(q) - .5) * h - (h / 2 - jeu * k); f_ = -M.avant(P) - .0 if dos else M.avant(P); return dmax(creux * k - x, x - (large * k + .12 * (z - z0)), z0 - z, z - z1, c, f_ + .02 * k)
    return d
def bague(M, t0, t1, axe="bras", p0=None, p1=None, onde=.0):
    """Portion de membre entre t0 et t1 ; angle limité entre p0 et p1 si donné."""
    def d(P):
        t, ph = getattr(M, axe)(P); L = np.linalg.norm((M.A if axe == "bras" else M.J)[1] - (M.A if axe == "bras" else M.J)[0]); o = onde * np.abs(ph); r = dmax((t0 + o - t) * L, (t - t1 + o * .6) * L)
        if p0 is not None: r = dmax(r, (np.abs(ph - p0) - p1) * .05)
        return np.where(t < -5, .2, r)
    return d
def soude(*F): return lambda P: dmin(*[f_(P) for f_ in F])
def acier(coul="2b2f35", arete="aeb3ba", incr=None, l=.0032, ru=.34, em=.8, sombre=.0):
    """Peinture standard d'une plaque : acier brossé, arêtes usées, filet incrusté en option."""
    def p(t):
        metal(t, np.ones_like(t.h), coul, ru); t.usure(t.d + .003, l, arete)
        if incr: q = np.abs(t.d + .0125); f_ = sm(.0016, .0008, q); t.h -= f_ * .0007; t.pose(f_, incr[0], .3, 1., em * incr[1]); t.ao *= 1 - .3 * sm(.004, .0015, q)
        t.salir(.30)
    return p
# ===================================================================================================================================
def iskar(b, M, c):
    cu = ("b0683a", .35); k = M.k; L = tete(b, c, M, tete_cou(M))
    def suit(t):
        r = fond(t, "ecaille", .052, .0007, "40444b", "15171a", (.42, .7), .8, .22); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; fr = M.avant(P); a, ph = M.bras(P); j, pj = M.jambe(P)
        cu_ = dmax(x - .075 * k - .10 * np.maximum(0, z - M.taille), M.hanche - .02 - z, z - M.ep) # bande de cuir ventrale et dorsale
        ja = np.where(j > -5, np.maximum(np.cos(pj) * -.05 + .015, z - M.fourche - .02), .1); L_ = np.minimum(cu_, ja); g = triplan(trame("cuir"), P, t.N, .05)[..., 0]; w = sm(.0015, -.0015, L_); t.h += -t.h * w + w * g * .0002; t.pose(w, rgb("16130f") * (.6 + .6 * g[..., None]), .5, 0.); t.rainure(L_, .0016, .0014)
        for q in (.55, 1.05): t.rainure(np.where(a > -5, (a - q) * .28, 1), .0014, .0012)
        t.salir(.25)
    L.append(combinaison(b, M, suit, 5000)); A = acier("767c86", "d5d9de", cu, .003, .36); An = acier("555a63", "bcc0c7", None, .003, .40)
    L.append(dure(b, M, "plastron", pectoral(M), A, ep=.012, biseau=.007, bosse=lambda V: .010 * np.exp(-((np.abs(V[:, 0]) - .075) / .05) ** 2), tris=900))
    L.append(dure(b, M, "abdos", segments(M, M.taille - .035 * k, M.ep - .215 * k, 4, .080), An, ep=.008, biseau=.005, tris=900)); L.append(dure(b, M, "dorsale", segments(M, M.taille - .02 * k, M.ep - .02, 7, .040, -.01, .004, True), An, ep=.012, biseau=.006, tris=620))
    def col(P): r = np.hypot(P[..., 0], P[..., 1] - M.h["neck_01"][1]); return dmax(M.cou - .055 * k + .25 * np.maximum(0, -(P[..., 1] - M.h["neck_01"][1])) * -1 - P[..., 2], P[..., 2] - (M.cou + .035 * k - .30 * np.maximum(0, -(P[..., 1] - M.h["neck_01"][1] + .02))), .010 - np.abs(P[..., 0]) - 9 * (P[..., 1] > M.h["neck_01"][1]), r - .115 * k)
    L.append(dure(b, M, "col", col, A, ep=.009, biseau=.005, lissage=14, bosse=lambda V: .016 * sm(M.cou - .04, M.cou + .03, V[:, 2]), tris=520))
    for i, (t0, t1, h) in enumerate(((-.42, .10, .024), (-.06, .32, .017), (.22, .54, .010))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.25 - .12 * i, .10), A if i < 2 else An, ep=h, biseau=.007, lissage=16, bosse=lambda V, t1=t1: .012 * sm(t1 - .3, t1, M.bras(V)[0]), tris=420))
    for t0, t1, h in ((1.10, 1.52, .011), (1.46, 1.90, .008)): L.append(dure(b, M, "gantelet", bague(M, t0, t1, onde=.03), A, ep=h, biseau=.005, lissage=10, bosse=lambda V: .006 * sm(1.3, 1.1, M.bras(V)[0]), tris=520))
    L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] + .10 * M.avant(P) - M.hanche - .045 * k) - .021 * k, np.where(M.bras(P)[0] > .3, .1, -1)), lambda t: (cuir(t, "14110f", "2c231b"), t.pose(sm(.030, .027, np.abs(t.P[..., 0])) * (M.avant(t.P) < 0), "8a5a34", .3, 1.), t.rainure(np.abs(t.d + .006), .001, .0008)), ep=.006, lissage=14, tris=520))
    L.append(dure(b, M, "cuissard", bague(M, .20, .74, "jambe", .2, 1.05, .05), An, ep=.009, lissage=10, tris=520)); L.append(dure(b, M, "genou", bague(M, .86, 1.10, "jambe", -1.25, .85, .05), A, ep=.013, lissage=10, tris=300)); L.append(dure(b, M, "jambiere", bague(M, 1.13, 1.80, "jambe", -1.15, 1.25, .04), A, ep=.010, lissage=10, tris=520))
    L.extend(bottes(b, M, M.chev + .20 * k, lambda t: (cuir(t), t.salir(.3)))); return L
def aster(b, M, c):
    k = M.k; L = tete(b, c, M, tete_cou(M)); o = acier("b98a3e", "f0d28c", None, .004, .24); oi = acier("b98a3e", "f6dda0", ("ffd27a", 1.), .004, .22, 1.)
    def suit(t):
        fond(t, "serge", .030, .00025, "e4ded2", "a79f92", (.62, .78), 0., .10); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P); fl = dmax(.085 * k + .30 * np.abs(z - M.taille - .04) - x, z - M.ep + .02, np.where(a > .0, .1, -1)); al = np.where(a > -5, (.62 - a) * .28, .1); jl = np.where((j > -5) & (z < M.fourche + .10), .030 - .055 * np.cos(pj), .1); d = dmin(fl, al, jl); w = sm(.001, -.001, d); g = triplan(trame("maille"), P, t.N, .035)[..., 0]; t.pose(w, rgb("101a38") * (.6 + .8 * g[..., None]), .55, .2); t.h += w * g * .0003; f_ = sm(.0034, .0022, np.abs(d)); t.pose(f_, "c79a4a", .28, 1.); t.h += f_ * .0006; t.rainure(np.where(z < M.ep, x, 1), .001, .0008, .3); t.salir(.10, "4a4038")
    L.append(combinaison(b, M, suit, 5200)); L.append(dure(b, M, "plastron", pectoral(M, .150, .070, .145, -.01, .06), oi, ep=.009, biseau=.006, lissage=8, tris=900))
    def soleil(P): x, z = P[..., 0], P[..., 2] - (M.ep - .055 * k); r = np.hypot(x, z); an = np.arctan2(x, z); return dmax(r - .040 * k * (.62 + .38 * np.abs(np.cos(an * 4)) ** 3), M.avant(P))
    L.append(dure(b, M, "soleil", soleil, lambda t: (metal(t, np.ones_like(t.h), "e8c680", .2), t.pose(sm(.018, .010, np.hypot(t.P[..., 0], t.P[..., 2] - (M.ep - .055 * k))), "fff2cf", .2, 0., 1.)), ep=.016, biseau=.004, lissage=4, sub=3, tris=300, texel=1.4))
    for i, (t0, t1, h) in enumerate(((-.36, .16, .020), (.02, .40, .012))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.15, .12), o, ep=h, biseau=.006, lissage=16, tris=420))
    L.append(dure(b, M, "brassard", bague(M, 1.20, 1.88, onde=.05), oi, ep=.008, biseau=.005, lissage=10, tris=700)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.taille + .02 + .35 * np.abs(P[..., 0]) * (M.avant(P) < 0) - .02) - .020, np.where(M.bras(P)[0] > .3, .1, -1)), o, ep=.006, lissage=12, tris=520))
    L.append(dure(b, M, "jambiere", bague(M, 1.06, 1.86, "jambe", -1.2, 1.5, .05), o, ep=.009, lissage=10, tris=620)); L.extend(bottes(b, M, M.genou - .03 * k, lambda t: (cuir(t, "d8cfbf", "efe8da", .42), t.salir(.12, "5a4a38")), .005, coul="b9ad98")); return L
def bastion(b, M, c):
    k = M.k; L = []; bl = acier("9aa0a6", "e2e5e8", None, .004, .36); bi = acier("9aa0a6", "e2e5e8", ("7fc4ff", 1.), .004, .34, 1.); nr = acier("262b33", "8d949c", None, .004, .4)
    def suit(t): fond(t, "maille", .045, .0008, "23262c", "08090b", (.5, .75), .5, .2); t.salir(.2)
    L.append(combinaison(b, M, suit, 4200, haut=.06, mains=9., gonfle=.006)); L.append(dure(b, M, "plastron", pectoral(M, .20, .02, .20, .004, .03), bl, ep=.034, biseau=.012, lissage=22, tris=900))
    def coeur(P): r = np.hypot(P[..., 0], P[..., 2] - (M.ep - .075 * k)); return dmax(r - .040 * k, M.avant(P))
    L.append(dure(b, M, "coeur", coeur, lambda t: (metal(t, np.ones_like(t.h), "2a2e34", .3), t.pose(sm(.031 * k, .028 * k, np.hypot(t.P[..., 0], t.P[..., 2] - (M.ep - .075 * k))), "cfeaff", .15, 0., 1.)), ep=.044, biseau=.006, lissage=20, sub=3, tris=260, texel=1.3))
    L.append(dure(b, M, "abdos", segments(M, M.taille - .06 * k, M.ep - .22 * k, 4, .125, -.01, .005), nr, ep=.018, biseau=.008, lissage=18, tris=900)); L.append(dure(b, M, "dorsale", lambda P: dmax(np.abs(P[..., 0]) - .17 * k, M.taille + .06 - P[..., 2], P[..., 2] - M.cou + .03, -M.avant(P) + .02), bl, ep=.034, biseau=.012, lissage=22, tris=620))
    L.append(dure(b, M, "col", lambda P: dmax(M.cou - .05 * k - P[..., 2], P[..., 2] - M.cou - .04 * k, np.abs(P[..., 0]) - .13 * k), nr, ep=.020, biseau=.008, lissage=16, tris=420))
    for i, (t0, t1, h) in enumerate(((-.48, .30, .046), (.12, .58, .028))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.5, .06), bi if i == 0 else nr, ep=h, biseau=.012, lissage=22, tris=560))
    L.append(dure(b, M, "avantbras", bague(M, 1.04, 1.86, onde=.02), bi, ep=.028, biseau=.010, lissage=16, tris=900)); L.append(dure(b, M, "coude", bague(M, .84, 1.02), nr, ep=.015, biseau=.008, lissage=14, tris=360)); L.append(dure(b, M, "main", bague(M, 1.98, 2.55, "bras", 0, 1.7), nr, ep=.010, biseau=.005, lissage=8, tris=360))
    L.append(dure(b, M, "bassin", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .02) - .055 * k + .25 * np.abs(P[..., 0]) * 0, np.where(M.bras(P)[0] > .3, .1, -1)), nr, ep=.016, biseau=.008, lissage=18, tris=700))
    L.append(dure(b, M, "cuissard", bague(M, .20, .80, "jambe", .1, 2.2, .02), bl, ep=.026, biseau=.010, lissage=16, tris=900)); L.append(dure(b, M, "genou", bague(M, .88, 1.08, "jambe", -1.2, 1.1, .03), nr, ep=.032, biseau=.010, lissage=14, tris=360)); L.append(dure(b, M, "jambiere", bague(M, 1.12, 1.86, "jambe"), bi, ep=.026, biseau=.010, lissage=14, tris=900)); L.extend(bottes(b, M, M.chev + .05, nrb(M), .020, tris=900))
    e = M.oeil; bas = lambda P: M.menton - .035 * k + .30 * np.maximum(0, P[..., 1] - e[1] - .02) * 0 - P[..., 2]
    def fente(P): x = np.abs(P[..., 0]); z = P[..., 2] - e[2]; return dmax(dmin(dmax(np.abs(z + .12 * x) - .013 * k, x - .072 * k), dmax(x - .009 * k, z, -.085 * k - z)), P[..., 1] - e[1] - .06)
    L.append(crane(b, M, "casque", lambda P: dmax(bas(P), -fente(P)), .016, 30, lambda t: (bl(t), t.rainure(np.where(t.P[..., 1] > e[1] + .05, np.abs(t.P[..., 0]) - .035, 1), .002, .002), t.rainure(t.P[..., 2] - e[2] - .045 - .2 * (t.P[..., 1] - e[1]), .0018, .0018)), 1500, 2, ep=.010))
    L.append(crane(b, M, "visiere", lambda P: fente(P) - .012, .012, 30, lambda t: (t.pose(np.ones_like(t.h), "0a0e14", .12, .6), t.pose(sm(.010, .004, np.abs(t.P[..., 2] - e[2] + .12 * np.abs(t.P[..., 0]))), "9fd4ff", .1, 0., 1.)), 300, 2, ep=0.)); return L
def nrb(M): return lambda t: (metal(t, np.ones_like(t.h), "262b33", .42), t.rainure(t.P[..., 1] - M.h["ball_l"][1], .003, .002), t.salir(.4))
def volta(b, M, c):
    k = M.k; L = tete(b, c, M, tete_cou(M)); ac = acier("39424b", "b8c6d0", ("6fe3ff", 1.), .003, .3, 1.); an = acier("39424b", "b8c6d0", None, .003, .32)
    def suit(t):
        fond(t, "maille", .028, .00035, "14181d", "050608", (.38, .6), .1, .15); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P); d = dmax(.070 * k + .35 * np.abs(z - M.taille - .05) - x, z - M.ep - .02, np.where(a > .1, .1, -1)); d = dmin(d, np.where((j > -5) & (z < M.fourche + .10), .020 - .06 * np.cos(pj), .1), np.where(a > -5, .012 - .05 * np.cos(ph), .1)); w = sm(.001, -.001, d); g = triplan(trame("ecaille"), P, t.N, .03)[..., 0]; t.pose(w, rgb("0f4a58") * (.55 + .8 * g[..., None]), .4, .3); t.h += w * g * .0003; t.rainure(d, .0012, .001)
        zz = np.abs(((z * 5.5) % 1.) - .5) * .06; e = dmin(np.where(z > M.hanche, np.abs(x - .028 * k - zz), 1), np.where(a > .1, np.abs(np.sin(ph) * .05 - zz + .015), 1), np.where((j > .1) & (z < M.fourche), np.abs(np.sin(pj + 1.3) * .07 - zz + .015), 1)); f_ = sm(.0030, .0016, e); t.pose(f_, "9ff0ff", .2, 0., 1.); t.h -= f_ * .0004; t.salir(.12)
    L.append(combinaison(b, M, suit, 5200))
    for i, (t0, t1, h) in enumerate(((-.30, .20, .016), (.06, .42, .010))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.05, .12), ac if i == 0 else an, ep=h, biseau=.005, lissage=16, tris=420))
    L.append(dure(b, M, "brassard", bague(M, 1.15, 1.90, onde=.03), ac, ep=.009, biseau=.005, lissage=10, tris=700)); L.append(dure(b, M, "col", lambda P: dmax(M.cou - .035 * k - P[..., 2], P[..., 2] - M.cou - .028 * k, np.abs(P[..., 0]) - .10 * k), an, ep=.006, biseau=.004, lissage=12, tris=360)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .05 + .3 * np.abs(P[..., 0]) * (M.avant(P) < 0)) - .016, np.where(M.bras(P)[0] > .3, .1, -1)), an, ep=.006, lissage=12, tris=520)); L.append(dure(b, M, "jambiere", bague(M, 1.08, 1.86, "jambe", -1.2, 1.4, .05), ac, ep=.008, lissage=10, tris=620)); L.extend(bottes(b, M, M.genou - .06, lambda t: (cuir(t, "0d0f12", "1d2228", .36), t.salir(.15)), .005, coul="14181d")); return L
def cendre(b, M, c):
    k = M.k; e = M.oeil; L = tete(b, dict(c, cheveux=None), M, lambda V: ((V[:, 2] > M.menton - .02) & (V[:, 1] < e[1] + .09) & (np.abs(V[:, 0]) < .10)) | (M.bras(V)[0] > 1.93))
    ve = lambda t: (t.pose(np.ones_like(t.h), "8fb7b4", .10, .15), t.pose(sm(.35, .75, fbm(t.P, 40., 3, 2)), "d8f0ee", .06, 0.), t.usure(t.d + .002, .003, "ffffff", .8))
    def suit(t):
        fond(t, "serge", .040, .0004, "4a4a4e", "1d1d20", (.8, .95), 0., .3); P = t.P; z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P)
        for A_, u, n_ in ((a, 1.1, 5), (j, 1.1, 5)): q = np.where((A_ > u) & (A_ < u + .8), np.abs((((A_ - u) * n_ * 2 + .12 * np.sin(ph if n_ == 5 else pj)) % 1) - .5) * .05, 1); t.rainure(q, .002, .0014, .5)
        x = np.abs(P[..., 0] - .35 * (z - M.taille)); s_ = dmax(x - .05 * k, z - M.ep, M.taille - z, np.where(a > .2, .1, -1)); w = sm(.0015, -.0015, s_); t.pose(w, "5a1414", .75, 0.); t.rainure(s_, .0018, .0014); t.salir(.4, "120f0e")
    L.append(combinaison(b, M, suit, 4800, gonfle=.007)); L.append(dure(b, M, "epaule0", bague(M, -.34, .26, "bras", .25, 1.1, .16), ve, ep=.018, biseau=.004, lissage=12, tris=420)); L.append(dure(b, M, "brassard", bague(M, 1.18, 1.86, "bras", .3, 1.2, .08), ve, ep=.012, biseau=.004, lissage=10, tris=420)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .05) - .024, np.where(M.bras(P)[0] > .3, .1, -1)), lambda t: (cuir(t),), ep=.009, lissage=12, tris=520)); L.append(dure(b, M, "jambiere", bague(M, 1.15, 1.8, "jambe", -1.2, 1.1, .06), ve, ep=.010, biseau=.004, lissage=10, tris=420)); L.extend(bottes(b, M, M.chev + .16, lambda t: (cuir(t, "141416", "26262a"), t.salir(.4)), .006, tris=900))
    ouv = lambda P: dmax(np.hypot(P[..., 0] / (.058 * k), (P[..., 2] - e[2] + .025) / (.098 * k)) * .06 - .06, P[..., 1] - e[1] - .055); et = lambda t: (fond(t, "serge", .035, .0005, "5a5a60", "242428", (.85, .97), 0., .3), t.salir(.35, "120f0e"))
    L.append(crane(b, M, "capuche", lambda P: dmax(-ouv(P), M.cou - .045 - P[..., 2]), .024, 34, et, 1100, 1, ep=.008)); L.append(crane(b, M, "masque", lambda P: dmax(P[..., 2] - e[2] + .030 + .10 * np.abs(P[..., 0]), M.menton - .05 - P[..., 2], P[..., 1] - e[1] - .10), .006, 10, lambda t: (fond(t, "serge", .03, .0004, "3a1010", "160606", (.8, .95), 0., .2), t.rainure(np.abs(t.P[..., 0]), .0016, .001)), 500, 1, ep=.002)); return L
def soldat(b, M, c):
    k = M.k; e = M.oeil; L = []
    def camo(t, a="3b3d33", d="17180f"):
        fond(t, "serge", .035, .0004, a, d, (.82, .95), 0., .15); n = fbm(t.P * [1, 1, .7], 9., 3, 3); n2 = fbm(t.P * [1, 1, .7], 13., 3, 8); t.al = t.al * (1 - .62 * sm(.50, .53, n))[..., None]; w = sm(.56, .59, n2)[..., None]; t.al = t.al * (1 - w) + rgb("55513f") * .7 * w * (.6 + .5 * triplan(trame("serge"), t.P, t.N, .035))
    def suit(t):
        camo(t); P = t.P; a, ph = M.bras(P); j, pj = M.jambe(P)
        for f_, n_ in ((a, 7), (j, 6)): t.h += np.where(f_ > .1, np.sin(f_ * n_ * 6 + 2 * np.sin(ph * 2 + f_ * 9) + fbm(P, 14., 2, 4) * 5) * .0011, 0)
        t.rainure(np.where(a > -5, np.sin(ph) * .05, 1), .0012, .001); t.rainure(np.where(j > .1, np.cos(pj) * .08, 1), .0012, .001); t.salir(.35)
    L.append(combinaison(b, M, suit, 3000, haut=.03, gonfle=.012, R=1024)); no = lambda t: (fond(t, "maille", .03, .0006, "1c1e1f", "070808", (.75, .9), 0., .2), t.salir(.3))
    L.append(crane(b, M, "cagoule", lambda P: dmax(M.cou - .02 - P[..., 2]), .005, 6, lambda t: fond(t, "serge", .025, .0004, "1f2021", "0a0a0b", (.85, .95), 0., .2), 700, 0, ep=.001)); L.append(dure(b, M, "gants", bague(M, 1.86, 4.), lambda t: (cuir(t, "0f0f10", "202022"),), ep=.003, biseau=.004, lissage=1, sub=1, tris=700))
    def gilet(P): x = np.abs(P[..., 0]); z = P[..., 2]; return dmax(M.taille - .03 - z, z - M.ep + .015 - .55 * np.maximum(0, .16 * k - x) * (x > .07 * k), x - .165 * k, np.where(M.bras(P)[0] > .02, .1, -1))
    def pg(t):
        fond(t, "maille", .022, .0005, "2a2c25", "0d0e0a", (.8, .95), 0., .2); z = t.P[..., 2]; x = t.P[..., 0]
        for q in range(9): t.rainure(z - (M.taille - .01 + q * .034 * k), .0016, .0011, .5)
        g = dmax(np.abs(((x / .062) % 1) - .5) * .062 - .027, np.abs(z - M.taille - .065 * k) - .048 * k, M.avant(t.P)); w = sm(.001, -.003, g); t.h += w * .009; t.pose(w * .5, "33352b", .85, 0.); t.rainure(g, .0015, .002); t.salir(.4)
    L.append(dure(b, M, "gilet", gilet, pg, ep=.026, biseau=.010, lissage=24, bosse=lambda V: .016 * sm(M.taille + .13, M.taille + .10, V[:, 2]) * (M.avant(V) < -.05), tris=1100)); ma = acier("2c2f2b", "7f847c", None, .003, .55)
    L.append(dure(b, M, "epaule0", bague(M, -.10, .42, "bras", .25, 1.1, .05), ma, ep=.014, biseau=.006, lissage=14, tris=300)); L.append(dure(b, M, "coude", bague(M, .86, 1.12, "bras", 0, 1.3), ma, ep=.012, lissage=12, tris=160)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .045) - .026, np.where(M.bras(P)[0] > .3, .1, -1)), no, ep=.016, lissage=14, tris=360)); L.append(dure(b, M, "genou", bague(M, .84, 1.14, "jambe", -1.2, 1.1, .03), ma, ep=.018, lissage=12, tris=260)); L.extend(bottes(b, M, M.chev + .15, lambda t: (cuir(t, "0e0d0c", "1c1916"), t.salir(.5, "2a241c")), .008, tris=700))
    L.append(crane(b, M, "casque", lambda P: dmax(e[2] + .030 - .32 * np.maximum(0, P[..., 1] - e[1] - .02) * 1.0 - P[..., 2], M.menton + .035 - P[..., 2]), .022, 26, lambda t: (t.pose(np.ones_like(t.h), "2b2d27", .62, .0), t.h.__iadd__((fbm(t.P, 400., 2, 1) - .5) * .0004), t.usure(t.d + .003, .004, "6c7066", .6), t.rainure(np.abs(t.P[..., 0]) - .055, .002, .0016), t.salir(.35)), 700, 1, ep=.007))
    L.append(crane(b, M, "lunettes", lambda P: dmax(np.abs(P[..., 2] - e[2] - .002) - .027 * k, P[..., 1] - e[1] - .035, np.abs(P[..., 0]) - .076 * k), .016, 22, lambda t: (t.pose(np.ones_like(t.h), "0c0c0d", .7, 0.), t.pose(sm(.0, -.004, t.d + .009), "2a0d08", .06, .7, .28)), 300, 2, ep=.007)); return L
# --- Civils et proches : vrais vêtements taillés
def denim(a): return a
def chemise(coul, bas=.0):
    """Repeint le haut (étoffes bleues du paquet) sans toucher au jean : le jean est délavé, le haut est uni."""
    def f_(a, n, rr):
        R = a.shape[0]; h = np.zeros((R, R), bool); h[int(R * .595):, :] = True; w = laine(n, coul); a = np.where(h[..., None], w, a); rr = np.where(h, .9, .78).astype(np.float32); return a, rr
    return f_
def civil(b, M, c, tenue, chauss, repeint=None, bras_nus=False, coul_ch=None):
    v = vetement(b, tenue, repeint=repeint); s = vetement(b, chauss, "shoes", "chaussures", ru=.45, texel=.8, repeint=(lambda a, n, r: (teinter(a, a.mean(-1) > .004, coul_ch), r)) if coul_ch else None); return tete(b, c, M, visible(b, M, [v, s], bras_nus)) + [v, s]
def assombrit(k, s=1., t="ffffff"): return lambda a, n, r: (np.clip(a.mean(-1, keepdims=True) * (1 - s) + a * s, 0, 1) * k * rgb(t), r)
def evade(b, M, c): return civil(b, M, c, "male_casualsuit02", "shoes02", lambda a, n, r: (chemise("6d6656")(a, n, r)[0] * np.where((np.arange(2048) < 1218)[:, None, None], np.array([.62, .55, .45]), 1) * (.55 + .6 * np.asarray(Image.fromarray(np.random.default_rng(2).random((40, 40)).astype(np.float32)).resize((2048, 2048), Image.BICUBIC)))[..., None], r))
def enfant(b, M, c): return civil(b, M, c, "male_casualsuit02", "shoes02", lambda a, n, r: (chemise("5a4a38")(a, n, r)[0] * np.where((np.arange(2048) < 1218)[:, None, None], np.array([.55, .5, .45]), 1), r))
def lena(b, M, c): return civil(b, M, c, "male_casualsuit02", "shoes01", lambda a, n, r: (chemise("8a2f28")(a, n, r)[0] * np.where((np.arange(2048) < 1218)[:, None, None], np.array([.6, .5, .42]), 1), r))
def mere(b, M, c): return civil(b, M, c, "female_elegantsuit01", "shoes01", assombrit(1.5, .25, "ffe2c4"))
def vael(b, M, c): return civil(b, M, c, "toigo_male_double-breasted_suit", "shoes04", lambda a, n, r: (np.where((a[..., 1] > a[..., 2] * 1.05)[..., None], np.where((a.mean(-1) > .45)[..., None], rgb("d9d9d6"), rgb("4a0f10") * (a.mean(-1, keepdims=True) * 3)), a.mean(-1, keepdims=True) * np.array([.62, .64, .70])), r))
def civil_a(b, M, c): return civil(b, M, c, "male_casualsuit03", "shoes01")
def civil_b(b, M, c): return civil(b, M, c, "toigo_male_double-breasted_suit", "shoes04")
def civil_c(b, M, c): return civil(b, M, c, "female_elegantsuit01", "shoes03", assombrit(1.3, .9))
def civil_d(b, M, c): return civil(b, M, c, "toigo_female_double-breasted_suit", "shoes03")
if __name__ == "__main__":
    import traceback
    for n in sys.argv[2:]:
        t = time.time(); start(); c = CAST[n]
        try: b = Body(c["macro"], c["face"], c["h"]); M = Mesures(b); livre(b, globals()[n](b, M, c), sys.argv[1], n, c["sex"], c.get("S", 1024), c.get("Sh", 512), c.get("loin", 1500))
        except Exception: traceback.print_exc()
        print(n, round(time.time() - t), "s", flush=True)
