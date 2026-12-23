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
        if axe == "jambe": r = np.where((M.main(P) < .080 * M.k) & (np.abs(P[..., 0]) > M.J[0][0] + .06 * M.k), .2, r) # les mains pendent à hauteur de cuisse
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
def nox(b, M, c):
    """Léna devenue l'arme de la Directive : carapace noire à joints rouges, masque lisse sans visage (ou visage nu, nox_nue)."""
    k = M.k; e = M.oeil; masque = c.get("masque", True); L = tete(b, c, M, (lambda V: (tete_cou(M)(V)) ) if not masque else tete_cou(M)); F = forge(.034, "23252b", "a9b0ba", 1., g=11, eventail=(0, M.yc(M.ep), M.taille - .10 * k, .20 * k), seuil=.50); Fg = forge(.040, "1e2025", "a9b0ba", .9, g=12, seuil=.56)
    def suit(t):
        fond(t, "maille", .026, .0004, "17181c", "050506", (.30, .55), .3, .2); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P); li = dmin(np.where(z > M.hanche, np.abs(x - .052 * k - .28 * np.abs(z - M.taille - .03)), 1), np.where(a > .1, np.abs(np.sin(ph - .6)) * .05, 1), np.where((j > .02) & (z < M.fourche), np.abs(np.sin(pj - .7)) * .07, 1)); t.rainure(li, .0022, .0016); t.pose(sm(.0014, .0005, li) * sm(.46, .56, fbm(P, 7., 3, 4)), "ff2a2a", .3, 0., .9); t.salir(.2)
    L.append(combinaison(b, M, suit, 5000))
    def buste(P): x = np.abs(P[..., 0]); z = P[..., 2]; return dmax(x - .150 * k + .22 * np.maximum(0, z - M.ep), M.taille + .015 * k + .75 * x - z, z - (M.cou - .040 * k - .10 * x), M.avant(P) + .008 * k)
    L.append(dure(b, M, "buste", buste, F, 2048, ep=.010, biseau=.006, sub=3, lissage=4, tris=1900, texel=1.15)); L.append(dure(b, M, "dorsale", segments(M, M.taille - .02 * k, M.ep + .01, 8, .034, -.01, .004, True), Fg, ep=.014, biseau=.005, tris=620))
    nq = M.h["neck_01"]; L.append(dure(b, M, "col", lambda P: dmax(M.cou - .045 * k - P[..., 2], P[..., 2] - M.cou - .040 * k, np.hypot(P[..., 0], P[..., 1] - nq[1]) - .10 * k), Fg, ep=.007, biseau=.004, lissage=14, tris=520))
    for i, (t0, t1, h) in enumerate(((-.40, .12, .022), (.0, .36, .015), (.26, .56, .010))): L.append(dure(b, M, "epaule%d" % i, dents(bague(M, t0, t1, "bras", .25, 1.25 - .1 * i, .16), M, .016, 5), Fg, ep=h, biseau=.005, lissage=12, bosse=lambda V, t1=t1: .012 * sm(t1 - .3, t1, M.bras(V)[0]), tris=420))
    L.append(dure(b, M, "gantelet", dents(bague(M, 1.02, 1.92, onde=.04), M, .026, 4), Fg, ep=.010, biseau=.005, lissage=8, tris=900)); L.append(dure(b, M, "griffes", bague(M, 1.98, 3.4, "bras", 0, 1.6), Fg, ep=.004, biseau=.003, lissage=4, tris=520)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .05 + .4 * np.abs(P[..., 0]) * (M.avant(P) < 0)) - .018, np.where(M.bras(P)[0] > .3, .1, -1)), Fg, ep=.007, lissage=12, tris=520))
    L.append(dure(b, M, "tassette", dents(bague(M, -.02, .50, "jambe", .8, .7, .05), M, .05, 5, "jambe"), Fg, ep=.012, lissage=12, tris=420)); L.append(dure(b, M, "jambiere", dents(bague(M, .92, 1.84, "jambe", 1.2, 1.35, .05), M, .024, 5, "jambe"), Fg, ep=.010, lissage=10, tris=720)); L.extend(bottes(b, M, M.genou - .06, lambda t: (cuir(t, "0b0b0d", "1d1d22", .34), t.salir(.15)), .005, coul="0f0f12"))
    if masque:
        def bord(P): return dmax(M.menton - .012 * k - P[..., 2], P[..., 2] - e[2] - .050 * k + .35 * np.maximum(0, .030 - np.abs(P[..., 0])), P[..., 1] - e[1] - .070 * k)
        def face(t):
            metal(t, np.ones_like(t.h), "2b2d33", .16, .4); D, H, F_ = fissures(t.P, t.C, .034, 19, (1, 1, .5)); v = fbm(t.P, 12., 3, 61); u = sm(.50, .60, v); t.rainure(np.where(u > .1, D, 1), .0011, .0010); t.pose(sm(.0012, .0005, D) * sm(.56, .64, v), "ff2a2a", .3, 0., 1.); x = np.abs(t.P[..., 0]); z = t.P[..., 2] - e[2]; o = np.abs(z + .010 * k - .32 * (x - .032 * k)) - .0052 * k * sm(.060, .030, x) ; o = dmax(o, .011 * k - x, x - .060 * k); t.pose(sm(.0015, -.0015, o), "ff3a34", .1, 0., 1.); t.rainure(np.abs(x) + .0, .0010, .0010); t.usure(t.d + .003, .003, "c9ced6")
        L.append(crane(b, M, "masque", bord, .010, 46, face, 1100, 2, 1024, ep=.005, texel=1.5))
    ep_ = M.h["upperarm_l"]; P_ = [((ep_ + np.array([.012 + .030 * i, .024, .052 - .016 * i]) * k) * [s_, 1, 1], (s_ * (.5 + .4 * i), .7, .75 - .3 * i), (.11 - .025 * i) * k, .018 * k) for s_ in (-1, 1) for i in range(3)] + [((M.h["lowerarm_l"] + np.array([-.01, .032, .01]) * k) * [s_, 1, 1], (s_ * .1, 1., .6), .13 * k, .016 * k) for s_ in (-1, 1)]; L.append(pointes(b, M, "pointes", P_, "24262c", g=9)); return L
def fissures(P, C, f, g=0, etire=(1, 1, 1), eventail=None):
    """Lames d'acier : distance au joint (m), hasard par lame, pente propre à chaque lame. eventail : pointe d'où elles rayonnent."""
    from scipy.spatial import cKDTree
    E = np.array(etire); p = P[C].astype(np.float64)
    if eventail is not None:
        r = np.hypot(p[:, 0], p[:, 2] - eventail[2]); p = np.stack([np.arctan2(p[:, 0], p[:, 2] - eventail[2]) * eventail[3], np.sign(p[:, 1] - eventail[1]) * .3, r], 1)
        fx = eventail[3] / np.maximum(r, .03)
    else: fx = 1.
    q = p * E; lo, hi = q.min(0) - 2 * f, q.max(0) + 2 * f; n = np.ceil((hi - lo) / f).astype(int); r = np.random.default_rng(40 + g); G_ = np.stack(np.meshgrid(*[np.arange(x) for x in n], indexing="ij"), -1).reshape(-1, 3); S_ = lo + (G_ + r.random(G_.shape) * .95) * f; d, ix = cKDTree(S_).query(q, 2); a, b_ = ix[:, 0], ix[:, 1]; w = (d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.linalg.norm(S_[a] - S_[b_], axis=1) + 1e-9); nn = norm(S_[a] - S_[b_]) * E; w = w / np.sqrt((nn[:, 0] * fx) ** 2 + nn[:, 1] ** 2 + nn[:, 2] ** 2 + 1e-9); D, H, F = np.full(C.shape, .01, np.float32), np.zeros(C.shape, np.float32), np.zeros(C.shape, np.float32); D[C] = w; H[C] = r.random(len(S_))[a]; u = norm(r.normal(size=(len(S_), 3)) * [1, .2, .35]); F[C] = ((q - S_[a]) * u[a]).sum(1); return D, H, F
def forge(cell=.040, coul="3b3e44", arete="b4bac2", lueur=.6, etire=(1, 1, .34), g=0, ru=.42, eventail=None, seuil=.60):
    """Acier noir en lames assemblées par le champ : facettes, arêtes frottées, joints profonds ; le métal ne rougeoie qu'au fond de quelques joints."""
    def p(t):
        D, H, F = fissures(t.P, t.C, cell, g, etire, eventail); metal(t, np.ones_like(t.h), coul, ru, .7); t.al *= (.55 + .85 * H)[..., None]; t.ru = np.clip(t.ru + .20 * (H - .5), .14, 1); t.h += F * .26 + H * .0018 + sm(0, .0022, D) * .0012; t.ao *= .40 + .60 * sm(0, .0030, D)
        t.usure(D - .0022, .0022, arete, .95); t.usure(t.d + .003, .0035, arete, .95); v = fbm(t.P, 8., 3, 51 + g); t.pose(sm(.0018, .0008, D), "070707", .6, .4); k = sm(.0016, .0006, D) * sm(seuil, seuil + .10, v); t.pose(k, "c8521c", .4, 0., lueur); t.salir(.28)
    return p
def pointes(b, M, nom, L, coul="2b2e34", g=0, texel=1.):
    """Éclats acérés plantés dans l'armure. L : (point, direction, longueur, largeur)."""
    V, T_, U, W, N = [], [], [], [], []; r = np.random.default_rng(g)
    for q, d, lo, la in L:
        d = norm(np.asarray(d, float)); i = np.argmin(((b.V[:, :] - q) ** 2).sum(1)); w = b.W[i]; a = norm(np.cross(d, [.3, .2, 1.])); c_ = np.cross(d, a); n = 5; an = np.sort(r.random(n) * .5 + np.arange(n)) / n * 2 * np.pi; ba = np.asarray(q) - d * lo * .16; mi = np.asarray(q) + d * lo * r.uniform(.22, .36); po = np.asarray(q) + d * lo; R0 = [ba + (a * np.cos(x) + c_ * .34 * np.sin(x)) * la * .8 for x in an]; R1 = [mi + (a * np.cos(x) + c_ * .34 * np.sin(x)) * la * r.uniform(.9, 1.15) for x in an]
        for k in range(n):
            j = (k + 1) % n
            for tri in ((R0[k], R0[j], R1[j]), (R0[k], R1[j], R1[k]), (R1[k], R1[j], po)):
                o = len(V); nn = norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])); s_ = 1 if nn @ (sum(tri) / 3 - mi) > 0 or nn @ (tri[0] - (ba + d * ((tri[0] - ba) @ d))) > 0 else -1; tri = tri if s_ > 0 else (tri[0], tri[2], tri[1]); nn = nn * s_; V += list(tri); N += [nn] * 3; W += [w] * 3; T_.append((o, o + 1, o + 2)); cc = lambda x: (((x - ba) @ a) / .12 % 1 * .2 + .4 + .1 * k / n, ((x - ba) @ d) / .5 * .8 + .1); U.append([cc(x) for x in tri])
    p = Piece(nom, np.array(V), np.array(T_), np.array(U), np.array(W), texel=texel); p.N = np.array(N)
    def mat(q):
        R = 256; y, x = np.meshgrid(np.arange(R), np.arange(R), indexing="ij"); z = np.stack([x / R * .3, y / R * .3, x * 0.], -1).astype(np.float32); f_ = fbm(z, 60., 4, g); s_ = fbm(z * [1, .1, 1], 300., 2, 3); c = rgb(coul) * (.6 + .9 * f_ + .5 * (s_ - .5))[..., None]; e = sm(.62, .75, f_)[..., None]; return uni(c * (1 - e) + rgb("9aa1aa") * e, None, .30 + .25 * f_, 1.)
    p.mat = mat; return p
def dents(d, M, amp=.018, n=9, axe="bras"):
    """Bord déchiqueté autour d'un membre."""
    def f_(P): t, ph = getattr(M, axe)(P); return d(P) + amp * (np.abs((ph * n / 6.2832) % 1 - .5) * 2 - .5) * (t > -5)
    return f_
def iskar(b, M, c):
    k = M.k; L = tete(b, c, M, tete_cou(M)); F = forge(.040, g=1, eventail=(0, M.yc(M.ep), M.taille - .06 * k, .22 * k), seuil=.54); Fg = forge(.048, "33363c", g=2); Fs = forge(.060, "3f4249", lueur=.0, etire=(1, 1, .8), g=3)
    def suit(t):
        fond(t, "ecaille", .040, .0006, "22252a", "08090b", (.40, .68), .7, .25); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P); cu_ = dmax(x - .060 * k - .16 * np.maximum(0, z - M.taille), M.hanche - .02 - z, z - M.ep); ja = np.where(j > -5, np.maximum(np.cos(pj) * -.05 + .015, z - M.fourche - .02), .1); L_ = np.minimum(cu_, ja); g = triplan(trame("cuir"), P, t.N, .05)[..., 0]; w = sm(.0015, -.0015, L_); t.h += -t.h * w + w * g * .0003; t.pose(w, rgb("0d0b0a") * (.6 + .7 * g[..., None]), .46, 0.); t.rainure(L_, .0018, .0016)
        for q in (.62, .74, .86): t.rainure(np.where(a > -5, (a - q) * .28, 1), .0016, .0016) # manches plissées au coude
        t.salir(.3)
    L.append(combinaison(b, M, suit, 4800))
    def buste(P): # plastron d'un seul tenant qui descend en pointe sur le ventre, échancré au cou
        x = np.abs(P[..., 0]); z = P[..., 2]; bas = M.taille + .02 * k + .62 * x + .020 * k * (np.abs((x * 21 / k) % 1 - .5) * 2 - .5); return dmax(x - .165 * k + .20 * np.maximum(0, z - M.ep), bas - z, z - (M.cou - .035 * k - .10 * x), M.avant(P) + .008 * k)
    def relief(V): x = np.abs(V[:, 0]); z = V[:, 2]; return .007 * np.exp(-((x - .075) / .055) ** 2 - ((z - M.ep + .085 * k) / .07) ** 2) - .007 * np.exp(-(x / .012) ** 2) + .006 * sm(.10, .16, x)
    L.append(dure(b, M, "buste", buste, F, 2048, ep=.014, biseau=.007, sub=3, lissage=4, bosse=relief, tris=2300, texel=1.15))
    L.append(dure(b, M, "dorsale", segments(M, M.taille - .02 * k, M.ep + .01, 6, .060, -.01, .004, True), Fs, ep=.016, biseau=.006, tris=620))
    nq = M.h["neck_01"]
    def col(P): av = -(P[..., 1] - nq[1]); an = np.arctan2(P[..., 0], P[..., 1] - nq[1]); r = np.hypot(P[..., 0], P[..., 1] - nq[1]); return dmax(M.cou - .055 * k - P[..., 2], P[..., 2] - (M.cou + .050 * k - .42 * np.maximum(0, av + .015)) + .016 * (np.abs((an * 2.2) % 1 - .5) * 2 - .5), .030 * sm(.02, .06, av) - np.abs(P[..., 0]), r - .120 * k)
    L.append(dure(b, M, "col", col, Fg, ep=.010, biseau=.005, lissage=10, bosse=lambda V: .030 * sm(M.cou - .05, M.cou + .05, V[:, 2]), tris=760))
    # Épaules dissymétriques : à gauche trois lames superposées, à droite une masse d'éclats
    g_ = lambda f_, s: (lambda P: np.where(P[..., 0] * s > 0, f_(P), .2))
    for i, (t0, t1, h) in enumerate(((-.46, .12, .034), (-.02, .36, .024), (.26, .60, .014))): L.append(dure(b, M, "epaule_a%d" % i, g_(dents(bague(M, t0, t1, "bras", .25, 1.35 - .1 * i, .12), M, .026, 5), -1), Fg, ep=h, biseau=.007, lissage=14, bosse=lambda V, t1=t1: .018 * sm(t1 - .3, t1, M.bras(V)[0]), tris=520, sub=3))
    for i, (t0, t1, h) in enumerate(((-.40, .20, .026), (.08, .48, .015))): L.append(dure(b, M, "epaule_b%d" % i, g_(dents(bague(M, t0, t1, "bras", .25, 1.25, .10), M, .022, 5), 1), Fg, ep=h, biseau=.007, lissage=14, bosse=lambda V, t1=t1: .014 * sm(t1 - .3, t1, M.bras(V)[0]), tris=420))
    for t0, t1, h in ((1.02, 1.50, .015), (1.42, 1.92, .010)): L.append(dure(b, M, "gantelet", dents(bague(M, t0, t1, onde=.03), M, .030, 4), Fg, ep=h, biseau=.005, lissage=10, bosse=lambda V: .008 * sm(1.3, 1.05, M.bras(V)[0]), tris=700))
    L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] + .10 * M.avant(P) - M.hanche - .045 * k) - .024 * k, np.where(M.bras(P)[0] > .3, .1, -1)), lambda t: (cuir(t, "0e0c0b", "241d18"), t.pose(sm(.036, .032, np.abs(t.P[..., 0]) + .5 * np.abs(t.P[..., 2] - M.hanche - .045 * k)) * (M.avant(t.P) < 0), "4a4d54", .26, 1.), t.rainure(np.abs(t.d + .006), .001, .0008)), ep=.008, lissage=14, tris=520))
    L.append(dure(b, M, "tassette", dents(bague(M, -.02, .44, "jambe", .9, .85, .05), M, .045, 5, "jambe"), Fs, ep=.018, lissage=14, tris=420)); L.append(dure(b, M, "cuissard", dents(bague(M, .34, .80, "jambe", .2, 1.15, .05), M, .030, 5, "jambe"), Fg, ep=.010, lissage=10, tris=520)); L.append(dure(b, M, "genou", bague(M, .86, 1.10, "jambe", 1.25, .85, .08), Fg, ep=.018, lissage=10, tris=300)); L.append(dure(b, M, "jambiere", dents(bague(M, 1.12, 1.80, "jambe", 1.15, 1.35, .04), M, .030, 5, "jambe"), Fg, ep=.013, lissage=10, tris=640)); L.extend(bottes(b, M, M.genou - .09 * k, lambda t: (cuir(t, "100e0d", "221b17"), t.salir(.3)), .005, coul="14110f"))
    L.append(dure(b, M, "soleret", lambda P: dmax(.016 * k + .35 * np.maximum(0, P[..., 1] - M.J[2][1] + .02) - P[..., 2], P[..., 2] - M.chev - .055 * k, .012 - np.abs((P[..., 1] - M.J[2][1] + .30) % .052 - .026) - .010), Fg, ep=.022, biseau=.006, lissage=26, bosse=lambda V: .008 * sm(M.J[2][1] - .02, M.J[2][1] - .16, V[:, 1]), tris=900))
    # Éclats : épaule gauche hérissée, coudes, col
    eg = M.h["upperarm_l"] * [-1, 1, 1]; ed = M.h["upperarm_l"]; cg = M.h["lowerarm_l"] * [-1, 1, 1]; cd = M.h["lowerarm_l"]; r = np.random.default_rng(8); P_ = []
    for i in range(5): u = i / 4; P_.append((eg + np.array([.034 - .112 * u, .020 + .030 * math.sin(3.1 * u), .080 - .052 * u * u]) * k, (-.28 - .85 * u, .50 - .15 * u, 1.05 - .62 * u), (.115 + .075 * math.sin(math.pi * (u * .75 + .12))) * k, (.030 - .008 * abs(u - .4)) * k))
    for i in range(2): P_.append((ed + np.array([.012 + .052 * i, .030, .066 - .022 * i]) * k, (.45 + .55 * i, .55, .95 - .4 * i), (.095 - .02 * i) * k, .022 * k))
    for q, s in ((cg, -1), (cd, 1)): P_.append((q + np.array([s * -.012, .036, .010]) * k, (s * -.15, 1., .75), .105 * k, .018 * k))
    L.append(pointes(b, M, "pointes", P_, g=5)); return L
def aster(b, M, c):
    k = M.k; L = tete(b, c, M, tete_cou(M)); o = acier("8a6a34", "f0d28c", None, .004, .30); oi = acier("8a6a34", "f6dda0", ("ffd27a", 1.), .004, .22, 1.)
    def suit(t):
        fond(t, "serge", .030, .00025, "2a2b31", "0f1013", (.62, .78), 0., .10); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P); fl = dmax(.085 * k + .30 * np.abs(z - M.taille - .04) - x, z - M.ep + .02, np.where(a > .0, .1, -1)); al = np.where(a > -5, (.62 - a) * .28, .1); jl = np.where((j > -5) & (z < M.fourche + .10), .030 - .055 * np.cos(pj), .1); d = dmin(fl, al, jl); w = sm(.001, -.001, d); g = triplan(trame("maille"), P, t.N, .035)[..., 0]; t.pose(w, rgb("6e1414") * (.6 + .8 * g[..., None]), .55, .2); t.h += w * g * .0003; f_ = sm(.0034, .0022, np.abs(d)); t.pose(f_, "c79a4a", .28, 1.); t.h += f_ * .0006; t.rainure(np.where(z < M.ep, x, 1), .001, .0008, .3); t.salir(.25, "0c0a09")
    L.append(combinaison(b, M, suit, 5200)); L.append(dure(b, M, "plastron", pectoral(M, .150, .070, .145, -.01, .06), oi, ep=.009, biseau=.006, lissage=8, tris=900))
    def soleil(P): x, z = P[..., 0], P[..., 2] - (M.ep - .055 * k); r = np.hypot(x, z); an = np.arctan2(x, z); return dmax(r - .040 * k * (.62 + .38 * np.abs(np.cos(an * 4)) ** 3), M.avant(P))
    L.append(dure(b, M, "soleil", soleil, lambda t: (metal(t, np.ones_like(t.h), "e8c680", .2), t.pose(sm(.018, .010, np.hypot(t.P[..., 0], t.P[..., 2] - (M.ep - .055 * k))), "fff2cf", .2, 0., 1.)), ep=.016, biseau=.004, lissage=4, sub=3, tris=300, texel=1.4))
    for i, (t0, t1, h) in enumerate(((-.36, .16, .020), (.02, .40, .012))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.15, .12), o, ep=h, biseau=.006, lissage=16, tris=420))
    L.append(dure(b, M, "brassard", bague(M, 1.20, 1.88, onde=.05), oi, ep=.008, biseau=.005, lissage=10, tris=700)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.taille + .02 + .35 * np.abs(P[..., 0]) * (M.avant(P) < 0) - .02) - .020, np.where(M.bras(P)[0] > .3, .1, -1)), o, ep=.006, lissage=12, tris=520))
    L.append(dure(b, M, "jambiere", bague(M, 1.06, 1.86, "jambe", 1.2, 1.5, .05), o, ep=.009, lissage=10, tris=620)); L.extend(bottes(b, M, M.genou - .03 * k, lambda t: (cuir(t, "121013", "2a2628", .42), t.salir(.2)), .005, coul="17151a")); return L
def blinde(coul, incr=None):
    """Blindage de guerre : impacts, coulures, bandes de marquage usées."""
    q = acier(coul, "b9bfc6", incr, .004, .40, 1.)
    def p(t):
        q(t); r = np.random.default_rng(3); P = t.P[t.C]; idx = r.integers(0, len(P), 26); h = np.zeros(len(P), np.float32); m = np.zeros(len(P), np.float32)
        for i in idx: d = np.linalg.norm(P - P[i], axis=1); R = r.uniform(.006, .016); h -= .0035 * np.exp(-(d / R) ** 2); h += .0012 * np.exp(-((d - R * 1.5) / (R * .35)) ** 2); m = np.maximum(m, sm(R * 1.7, R * .9, d))
        H, K = np.zeros_like(t.h), np.zeros_like(t.h); H[t.C] = h; K[t.C] = m; t.h += H; t.pose(K * .7, "8e9298", .3, 1.); z = np.abs(fbm(t.P * [1, 1, .15], 60., 3, 8) - .5); t.pose(sm(.03, .0, z) * .5, "1a1613", .8, .3)
    return p
def bastion(b, M, c):
    k = M.k; L = []; bl = blinde("4b5058"); bi = blinde("4b5058", ("ff3b2a", 1.)); nr = acier("1b1e23", "7d848c", None, .004, .4)
    def suit(t): fond(t, "maille", .045, .0008, "23262c", "08090b", (.5, .75), .5, .2); t.salir(.2)
    L.append(combinaison(b, M, suit, 4200, haut=.06, mains=9., gonfle=.006)); L.append(dure(b, M, "plastron", pectoral(M, .20, .02, .20, .004, .03), bl, ep=.034, biseau=.012, lissage=22, tris=900))
    def coeur(P): r = np.hypot(P[..., 0], P[..., 2] - (M.ep - .075 * k)); return dmax(r - .040 * k, M.avant(P))
    L.append(dure(b, M, "coeur", coeur, lambda t: (metal(t, np.ones_like(t.h), "2a2e34", .3), t.pose(sm(.031 * k, .028 * k, np.hypot(t.P[..., 0], t.P[..., 2] - (M.ep - .075 * k))), "ff4a30", .15, 0., 1.)), ep=.044, biseau=.006, lissage=20, sub=3, tris=260, texel=1.3))
    L.append(dure(b, M, "abdos", segments(M, M.taille - .06 * k, M.ep - .22 * k, 4, .125, -.01, .005), nr, ep=.018, biseau=.008, lissage=18, tris=900)); L.append(dure(b, M, "dorsale", lambda P: dmax(np.abs(P[..., 0]) - .17 * k, M.taille + .06 - P[..., 2], P[..., 2] - M.cou + .03, -M.avant(P) + .02), bl, ep=.034, biseau=.012, lissage=22, tris=620))
    L.append(dure(b, M, "col", lambda P: dmax(M.cou - .05 * k - P[..., 2], P[..., 2] - M.cou - .04 * k, np.abs(P[..., 0]) - .13 * k), nr, ep=.020, biseau=.008, lissage=16, tris=420))
    for i, (t0, t1, h) in enumerate(((-.48, .30, .046), (.12, .58, .028))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.5, .06), bi if i == 0 else nr, ep=h, biseau=.012, lissage=22, tris=560))
    L.append(dure(b, M, "avantbras", bague(M, 1.04, 1.86, onde=.02), bi, ep=.028, biseau=.010, lissage=16, tris=900)); L.append(dure(b, M, "coude", bague(M, .84, 1.02), nr, ep=.015, biseau=.008, lissage=14, tris=360)); L.append(dure(b, M, "main", bague(M, 1.98, 2.55, "bras", 0, 1.7), nr, ep=.010, biseau=.005, lissage=8, tris=360))
    L.append(dure(b, M, "bassin", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .02) - .055 * k + .25 * np.abs(P[..., 0]) * 0, np.where(M.bras(P)[0] > .3, .1, -1)), nr, ep=.016, biseau=.008, lissage=18, tris=700))
    L.append(dure(b, M, "cuissard", bague(M, .20, .80, "jambe", .1, 2.2, .02), bl, ep=.026, biseau=.010, lissage=16, tris=900)); L.append(dure(b, M, "genou", bague(M, .88, 1.08, "jambe", 1.2, 1.1, .03), nr, ep=.032, biseau=.010, lissage=14, tris=360)); L.append(dure(b, M, "jambiere", bague(M, 1.12, 1.86, "jambe"), bi, ep=.026, biseau=.010, lissage=14, tris=900)); L.extend(bottes(b, M, M.chev + .05, nrb(M), .020, tris=900))
    # Heaume forgé : un volume calculé, plus aucune trace du visage dessous.
    e = M.oeil; q = b.V[(np.abs(b.V[:, 0]) < .05 * k) & (b.V[:, 2] > e[2] + .02 * k)]; y0, y1 = q[:, 1].min(), q[:, 1].max(); haut = q[:, 2].max(); yc = (y0 + y1) / 2; zc = e[2] + .030 * k; A = .101 * k; B = (y1 - y0) / 2 + .026 * k; C_ = haut - zc + .024 * k
    def heaume(gap=0.):
        def g(V):
            x, y, z = V[:, 0], V[:, 1] - yc, V[:, 2] - zc; n = 2.5; h_ = sm(0, .02 * k, z); u = np.stack([x / A, y / B, np.maximum(z, 0) / C_ * h_], 1); r = np.maximum((np.abs(u) ** n).sum(1) ** (1 / n), 1e-4); X, Y = x / r, y / r; Z = np.where(z > 0, z / np.where(h_ > .5, r, 1), z)
            f = sm(.1, .8, -Y / B); X = X * (1 - .16 * sm(0, -.13 * k, z) * f); ar = np.maximum(0, 1 - np.abs(X) / (.060 * k)); Y = Y - f * (.016 * k * ar + .010 * k * sm(-.02 * k, -.09 * k, z) * ar) # arête du nez au menton
            am = .0075 * k * sm(.026 * k, .032 * k, Z) * sm(.056 * k, .050 * k, Z) + .0065 * k * sm(.044 * k, .050 * k, np.abs(X)) * sm(-.026 * k, -.032 * k, Z) * f + .008 * k * sm(.014 * k, .009 * k, np.abs(X)) * sm(.05 * k, .056 * k, Z); s_ = 1 + (am - gap) / A
            return np.stack([X * s_, Y * s_ + yc, np.where(Z > 0, Z * s_, Z) + zc], 1)
        return g
    nu, nl, nd = 96, 34, 30; th = np.linspace(0, 2 * np.pi, nu + 1); pr_ = [(1., z) for z in np.linspace(M.menton - .06 * k - zc, 0, nl, endpoint=False)] + [(np.cos(f), np.sin(f) * C_) for f in np.linspace(0, np.pi / 2 - .004, nd)]; nv = len(pr_)
    Vb = np.array([[np.sin(a) * A * r, np.cos(a) * B * r + yc, z + zc] for r, z in pr_ for a in th]); uv = np.array([[.02 + .60 * i / nu, .02 + .40 * j / nv] for j in range(nv) for i in range(nu + 1)]); I = lambda i, j: j * (nu + 1) + i
    Tb = np.array([t for j in range(nv - 1) for i in range(nu) for t in ((I(i, j), I(i, j + 1), I(i + 1, j + 1)), (I(i, j), I(i + 1, j + 1), I(i + 1, j)))]); w_ = b.W[np.argmax(b.V[:, 2])]; base = lambda: (Vb.copy(), Tb.copy(), uv[Tb], np.repeat(w_[None], len(Vb), 0))
    bas = lambda P: M.menton - .030 * k + .10 * np.maximum(0, P[..., 1] - yc) - P[..., 2]
    def fente(P): x = np.abs(P[..., 0]); z = P[..., 2] - e[2] + .004 * k; return dmax(np.abs(z - .20 * (x - .03 * k)) - .0085 * k * sm(.090 * k, .055 * k, x) - .0015 * k, x - .080 * k, P[..., 1] - yc)
    def grille(P): x = np.abs(P[..., 0]); z = P[..., 2] - e[2] + .078 * k; r = (np.maximum(x - .016 * k, 0) + .0045 * k) % (.0105 * k) - .0045 * k; return dmax(np.abs(r) - .0022 * k, np.abs(z - .25 * x) - .022 * k, x - .048 * k, .012 * k - x, P[..., 1] - yc)
    def peint(t):
        bl(t); x = np.abs(t.P[..., 0]); z = t.P[..., 2] - zc; g_ = grille(t.P); t.pose(sm(.0012, -.0008, g_), "050608", .9, .1); t.rainure(np.abs(np.abs(x) - .046 * k) + np.maximum(0, z + .034 * k), .0016, .0016); t.rainure(z - .024 * k, .0016, .0016); t.rainure(np.where(z > .056 * k, x - .016 * k, 1), .0014, .0014)
        v = np.hypot(((np.arctan2(t.P[..., 0], t.P[..., 1] - yc) * 9 / np.pi) % 1 - .5) * np.pi / 9 * A, z - .041 * k); t.pose(sm(.0046 * k, .0038 * k, v), "7d848c", .28, 1.); t.h += .0016 * sm(.0050 * k, .0030 * k, v); t.usure(t.d + .003, .003, "b9bfc7")
    L.append(crane(b, M, "casque", lambda P: dmax(bas(P), -fente(P)), .010, 30, peint, 2200, 2, ep=.004, forme=heaume(), base=base(), texel=1.4))
    L.append(crane(b, M, "visiere", lambda P: fente(P) - .012, .010, 30, lambda t: (t.pose(np.ones_like(t.h), "0a0e14", .2, .4), t.pose(sm(.0050 * k, .0015 * k, np.abs(t.P[..., 2] - e[2] + .004 * k - .20 * (np.abs(t.P[..., 0]) - .03 * k))), "ff4a30", .1, 0., 1.)), 300, 2, ep=0., forme=heaume(.006 * k), base=base())); return L
def nrb(M): return lambda t: (metal(t, np.ones_like(t.h), "262b33", .42), t.rainure(t.P[..., 1] - M.h["ball_l"][1], .003, .002), t.salir(.4))
def volta(b, M, c):
    k = M.k; L = tete(b, c, M, tete_cou(M)); ac = acier("39424b", "b8c6d0", ("6fe3ff", 1.), .003, .3, 1.); an = acier("39424b", "b8c6d0", None, .003, .32)
    def suit(t):
        fond(t, "maille", .028, .00035, "14181d", "050608", (.38, .6), .1, .15); P = t.P; x = np.abs(P[..., 0]); z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P); d = dmax(.070 * k + .35 * np.abs(z - M.taille - .05) - x, z - M.ep - .02, np.where(a > .1, .1, -1)); d = dmin(d, np.where((j > -5) & (z < M.fourche + .10), .020 - .06 * np.cos(pj), .1), np.where(a > -5, .012 - .05 * np.cos(ph), .1)); w = sm(.001, -.001, d); g = triplan(trame("ecaille"), P, t.N, .03)[..., 0]; t.pose(w, rgb("0f4a58") * (.55 + .8 * g[..., None]), .4, .3); t.h += w * g * .0003; t.rainure(d, .0012, .001)
        zz = np.abs(((z * 5.5) % 1.) - .5) * .06; e = dmin(np.where(z > M.hanche, np.abs(x - .028 * k - zz), 1), np.where(a > .1, np.abs(np.sin(ph) * .05 - zz + .015), 1), np.where((j > .1) & (z < M.fourche), np.abs(np.sin(pj + 1.3) * .07 - zz + .015), 1)); f_ = sm(.0030, .0016, e); t.pose(f_, "9ff0ff", .2, 0., 1.); t.h -= f_ * .0004; t.salir(.12)
    L.append(combinaison(b, M, suit, 5200))
    for i, (t0, t1, h) in enumerate(((-.30, .20, .016), (.06, .42, .010))): L.append(dure(b, M, "epaule%d" % i, bague(M, t0, t1, "bras", .25, 1.05, .12), ac if i == 0 else an, ep=h, biseau=.005, lissage=16, tris=420))
    L.append(dure(b, M, "brassard", bague(M, 1.15, 1.90, onde=.03), ac, ep=.009, biseau=.005, lissage=10, tris=700)); L.append(dure(b, M, "col", lambda P: dmax(M.cou - .035 * k - P[..., 2], P[..., 2] - M.cou - .028 * k, np.abs(P[..., 0]) - .10 * k), an, ep=.006, biseau=.004, lissage=12, tris=360)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .05 + .3 * np.abs(P[..., 0]) * (M.avant(P) < 0)) - .016, np.where(M.bras(P)[0] > .3, .1, -1)), an, ep=.006, lissage=12, tris=520)); L.append(dure(b, M, "jambiere", bague(M, 1.08, 1.86, "jambe", 1.2, 1.4, .05), ac, ep=.008, lissage=10, tris=620)); L.extend(bottes(b, M, M.genou - .06, lambda t: (cuir(t, "0d0f12", "1d2228", .36), t.salir(.15)), .005, coul="14181d")); return L
def cendre(b, M, c):
    k = M.k; e = M.oeil; L = tete(b, dict(c, cheveux=None), M, lambda V: ((V[:, 2] > M.menton - .02) & (V[:, 1] < e[1] + .09) & (np.abs(V[:, 0]) < .10)) | (M.bras(V)[0] > 1.93))
    ve = lambda t: (t.pose(np.ones_like(t.h), "8fb7b4", .10, .15), t.pose(sm(.35, .75, fbm(t.P, 40., 3, 2)), "d8f0ee", .06, 0.), t.usure(t.d + .002, .003, "ffffff", .8))
    def suit(t):
        fond(t, "serge", .040, .0004, "4a4a4e", "1d1d20", (.8, .95), 0., .3); P = t.P; z = P[..., 2]; a, ph = M.bras(P); j, pj = M.jambe(P)
        for A_, u, n_ in ((a, 1.1, 5), (j, 1.1, 5)): q = np.where((A_ > u) & (A_ < u + .8), np.abs((((A_ - u) * n_ * 2 + .12 * np.sin(ph if n_ == 5 else pj)) % 1) - .5) * .05, 1); t.rainure(q, .002, .0014, .5)
        x = np.abs(P[..., 0] - .35 * (z - M.taille)); s_ = dmax(x - .05 * k, z - M.ep, M.taille - z, np.where(a > .2, .1, -1)); w = sm(.0015, -.0015, s_); t.pose(w, "6a0f0c", .75, 0.); t.rainure(s_, .0018, .0014); t.salir(.4, "120f0e")
    L.append(combinaison(b, M, suit, 4800, gonfle=.007)); L.append(dure(b, M, "epaule0", bague(M, -.34, .26, "bras", .25, 1.1, .16), ve, ep=.018, biseau=.004, lissage=12, tris=420)); L.append(dure(b, M, "brassard", bague(M, 1.18, 1.86, "bras", .3, 1.2, .08), ve, ep=.012, biseau=.004, lissage=10, tris=420)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .05) - .024, np.where(M.bras(P)[0] > .3, .1, -1)), lambda t: (cuir(t),), ep=.009, lissage=12, tris=520)); L.append(dure(b, M, "jambiere", bague(M, 1.15, 1.8, "jambe", 1.2, 1.1, .06), ve, ep=.010, biseau=.004, lissage=10, tris=420)); L.extend(bottes(b, M, M.chev + .16, lambda t: (cuir(t, "141416", "26262a"), t.salir(.4)), .006, tris=900))
    ouv = lambda P: dmax(np.hypot(P[..., 0] / (.058 * k), (P[..., 2] - e[2] + .025) / (.098 * k)) * .06 - .06, P[..., 1] - e[1] - .055); et = lambda t: (fond(t, "serge", .035, .0005, "5a5a60", "242428", (.85, .97), 0., .3), t.salir(.35, "120f0e"))
    L.append(crane(b, M, "capuche", lambda P: dmax(-ouv(P), M.cou - .045 - P[..., 2]), .024, 34, et, 2300, 2, ep=.002, base=capuchon(b, M, M.cou - .075, .024))); L.append(crane(b, M, "masque", lambda P: dmax(P[..., 2] - e[2] + .030 + .10 * np.abs(P[..., 0]), M.menton - .05 - P[..., 2], P[..., 1] - e[1] - .10), .006, 10, lambda t: (fond(t, "serge", .03, .0004, "3a1010", "160606", (.8, .95), 0., .2), t.rainure(np.abs(t.P[..., 0]), .0016, .001)), 500, 1, ep=.002))
    q = pointes(b, M, "verre", [((M.h["upperarm_l"] + np.array([.008 + .034 * i, .010, .060 - .020 * i]) * k) * [s_, 1, 1], (s_ * (.35 + .4 * i), .35, 1. - .3 * i), (.19 - .035 * i) * k, .024 * k) for s_ in (-1, 1) for i in range(3)] + [((M.h["hand_l"] + np.array([.0, -.02, .06]) * k) * [s_, 1, 1], (s_ * .35, -.25, -1.), .34 * k, .020 * k) for s_ in (-1, 1)], "7fb0ae", g=21); L.append(q); return L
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
    L.append(dure(b, M, "epaule0", bague(M, -.10, .42, "bras", .25, 1.1, .05), ma, ep=.014, biseau=.006, lissage=14, tris=300)); L.append(dure(b, M, "coude", bague(M, .86, 1.12, "bras", 0, 1.3), ma, ep=.012, lissage=12, tris=160)); L.append(dure(b, M, "ceinture", lambda P: dmax(np.abs(P[..., 2] - M.hanche - .045) - .026, np.where(M.bras(P)[0] > .3, .1, -1)), no, ep=.016, lissage=14, tris=360)); L.append(dure(b, M, "genou", bague(M, .84, 1.14, "jambe", 1.2, 1.1, .03), ma, ep=.018, lissage=12, tris=260)); L.extend(bottes(b, M, M.chev + .15, lambda t: (cuir(t, "0e0d0c", "1c1916"), t.salir(.5, "2a241c")), .008, tris=700))
    L.append(crane(b, M, "casque", lambda P: dmax(e[2] + .030 - .32 * np.maximum(0, P[..., 1] - e[1] - .02) * 1.0 - P[..., 2], M.menton + .035 - P[..., 2]), .012, 26, lambda t: (t.pose(np.ones_like(t.h), "2b2d27", .62, .0), t.h.__iadd__((fbm(t.P, 400., 2, 1) - .5) * .0004), t.usure(t.d + .003, .004, "6c7066", .6), t.rainure(np.abs(t.P[..., 0]) - .055, .002, .0016), t.salir(.35)), 700, 1, ep=.007))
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
        try:
            if c.get("doigts"): doigts()
            b = Body(c["macro"], c["face"], c["h"]); M = Mesures(b); livre(b, globals()[c.get("fn", n)](b, M, c), sys.argv[1], n, c["sex"], c.get("S", 1024), c.get("Sh", 512), c.get("loin", 1500), c.get("orm", 2))
        except Exception: traceback.print_exc()
        print(n, round(time.time() - t), "s", flush=True)
