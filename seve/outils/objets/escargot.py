from base import *
C = Chose("escargot", 1.9, 1024)
C.ose("racine", (0, 0, 0), (0, 0, .2), None)
C.ose("corps_3", (0, .30, .28), (0, -.18, .34), "racine"); C.ose("corps_2", (0, .30, .28), (0, .80, .20), "corps_3"); C.ose("corps_1", (0, .80, .20), (0, 1.34, .05), "corps_2")
C.ose("corps_4", (0, -.18, .34), (0, -.56, .50), "corps_3"); C.ose("cou", (0, -.56, .50), (0, -.84, .86), "corps_4"); C.ose("tete", (0, -.84, .86), (0, -.98, 1.34), "cou"); C.ose("machoire", (0, -1.0, 1.0), (0, -1.36, .92), "tete")
C.ose2("joue", (.20, -1.16, 1.04), (.36, -1.28, 1.02), "tete"); C.ose2("tent_1", (.15, -.97, 1.30), (.235, -.99, 1.48), "tete"); C.ose2("tent_2", (.235, -.99, 1.48), (.30, -1.03, 1.62), "tent_1")
OE = A(.305, -1.045, 1.70); C.ose2("oeil", tuple(OE), (.305, -1.24, 1.72), "tent_2"); C.ose2("paupiere", tuple(OE), (.305, -1.045, 1.9), "tent_2"); C.ose2("barbe", (.215, -1.24, .93), (.30, -1.41, .86), "machoire")
CQ = A(0, .34, .93); C.ose("coquille", (0, .30, .50), (0, .34, 1.7), "corps_3")
C.ressorts = ["tent_1_g", "tent_1_d", "barbe_g", "barbe_d"]
pal = dict(chair=hexa("f9bd74"), chair2=hexa("e8804c"), ventre=hexa("ffe6b8"), rose=hexa("ff7f7a"), frange=hexa("f2607a"), tache=hexa("c9552f"), iris=hexa("7a3fd0"), blanc=hexa("fffdf4"), bouche=hexa("8c2340"), langue=hexa("ff8296"),
    c1=hexa("4a1f8c"), c2=hexa("a52a9c"), c3=hexa("ff5a78"), c4=hexa("ffb53a"), creme=hexa("fff1cc"), or_=hexa("ffcf45"), or2=hexa("c97a16"), turq=hexa("35d6c4"), mousse=hexa("8cc63f"))
C.palettes = [pal]

# --- coquille : tube en spirale, bombé des deux côtés
K = np.log(1 / .50) / PI2; TH = np.linspace(0, PI2 * 3.1, 190); R0, T0, LG = .515, .235, 1.42; A0 = np.radians(-72)   # départ sous l'avant, part vers l'arrière
E_ = np.exp(-K * TH); an_ = A0 + TH; SX = .27 * ss(.35, 2.1, TH / PI2)
SC = np.stack([SX, CQ[1] - R0 * E_ * np.cos(an_ + np.pi) * -1 * -1, CQ[2] + R0 * E_ * np.sin(an_)], 1); SR = T0 * E_ * (1 + .02 * np.sin(TH * 0))
def spire(p):
    """indice du tour le plus proche et distance, pour x replié."""
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); s = q.shape[:-1]; q = q.reshape(-1, 3); d = np.full(len(q), 9.); k = np.zeros(len(q), int); D = np.zeros((len(q), len(SC)), np.float32)
    for a in range(0, len(q), 20000):
        b = q[a:a + 20000]; m = (np.sqrt((((b[:, None] - SC[None]) / A(LG, 1, 1)) ** 2).sum(-1)) - SR) * .92; k[a:a + 20000] = m.argmin(1); d[a:a + 20000] = m.min(1)
    return d.reshape(s), k.reshape(s), q
BO = tuple(SC[-1] + A(.02, 0, 0)); bouton = miroir(ell(BO, (.075, .085, .085)))
def coq(p): return U(.015, lambda q: spire(q)[0], bouton)(p)
def peint_coq(p, n, pl):
    d, k, q = spire(p); c, r, th = SC[k], SR[k], TH[k]; rad = np.stack([0 * th, q[:, 1] - CQ[1], q[:, 2] - CQ[2]], 1); ur = np.stack([0 * th, SC[k, 1] - CQ[1], SC[k, 2] - CQ[2]], 1); ur /= np.maximum(np.linalg.norm(ur, axis=1, keepdims=True), 1e-6)
    v = (q - c) / A(LG, 1, 1); a = np.arctan2(v[:, 0], (v * ur).sum(1)); b = np.abs(a)   # 0 = crête, pi/2 = flanc, pi = sillon
    ang = np.arctan2(q[:, 2] - CQ[2], q[:, 1] - CQ[1]); tt = (th + np.mod(ang - (A0 + th) + np.pi, PI2) - np.pi) / PI2   # tours, continu
    g = np.clip(tt / 2.7, 0, 1); col = mel(pl["c1"], pl["c2"], ss(.0, .36, g)); col = mel(col, pl["c3"], ss(.30, .62, g)); col = mel(col, pl["c4"], ss(.60, .95, g)); col = col * (1 + .16 * np.cos(a - .9))[:, None] ** 1
    N_ = 11; u = tt * N_; f = np.mod(u, 1) - .5; w = b / np.pi   # motifs répétés, réduits avec le tour
    # écailles en éventail sur le flanc
    yy = (w - .30) / .36; ec = np.hypot(f * 1.75, yy - .02); clair = np.clip(col * 1.35 + .10, 0, 1); col = mel(col, clair, (1 - ss(.60, .66, ec)) * (yy > -.45)); col = mel(col, pl["creme"], (1 - ss(.028, .05, np.abs(ec - .66))) * (w > .16) * (w < .62) * .9)
    col = mel(col, col * .62, (1 - ss(.36, .42, ec)) * (yy > -.6)); go = np.hypot(f * 2.3, (yy - .02) * 1.0); col = mel(col, pl["turq"], 1 - ss(.20, .25, go)); col = mel(col, A(1, 1, 1), 1 - ss(.055, .085, np.hypot(f * 2.3 + .07, yy - .12)))
    # crête : ruban crème, losanges corail, points d'or
    ru = 1 - ss(.115, .125, w); f2 = np.mod(u * 1 + .5, 1) - .5; rc = mel(pl["creme"], pl["creme"] * A(1, .86, .72), ss(.05, .12, w)); lo = np.abs(f2) * 2.0 + w / .115 * .85; rc = mel(rc, pl["c3"], 1 - ss(.50, .56, lo)); rc = mel(rc, pl["or_"], 1 - ss(.18, .24, lo)); rc = mel(rc, pl["c2"], 1 - ss(.085, .125, np.hypot(f * 1.6, w / .115 * .55))); col = mel(col, rc, ru)
    fil = np.abs(w - .135); col = mel(col, mel(pl["or_"], pl["or2"], ss(-.2, 1, -n[:, 2])), 1 - ss(.012, .02, fil))
    fil2 = np.abs(w - .665); col = mel(col, pl["or_"], (1 - ss(.012, .022, fil2))); 
    pe = np.hypot((np.mod(u * 2, 1) - .5) * .5, (w - .72) * 2.6); col = mel(col, pl["creme"], 1 - ss(.055, .08, pe))
    col = mel(col, pl["c1"] * .55, ss(.80, .93, w) * (1 - ss(2.6, 2.9, tt)))   # sillon
    col = mel(col, pl["or_"], ss(2.35, 2.45, tt)); bo = bouton(p); return mel(col, mel(pl["or_"], pl["or2"], ss(.2, 1, np.hypot(p[:, 1] - BO[1], p[:, 2] - BO[2]) / .085)), 1 - ss(.004, .012, bo))
bq = CQ + A(-.72, -.95, -.86), CQ + A(.72, .95, .86)
C.piece("coquille", mailler(coq, *bq, 2300), "coquille", peint_coq, mat=.78, occ=.9, dens=1.35)

# --- corps
semelle = I(.05, ell((0, .12, .10), (.50, 1.30, .17)), plan((0, 0, .015), (0, 0, -1)))
tronc = courbe([(0, 1.30, .07), (0, .95, .16), (0, .5, .30), (0, .0, .40), (0, -.50, .47), (0, -.76, .74), (0, -.93, 1.05)], [.05, .13, .27, .35, .33, .27, .25])
crane = U(.10, ell((0, -.99, 1.13), (.385, .345, .33)), miroir(ell((.19, -1.17, 1.03), (.20, .19, .17))), ell((0, -1.12, .93), (.24, .20, .13)))
pt = [(.13, -.95, 1.32), (.19, -.975, 1.43), (.25, -.995, 1.53), (.30, -1.03, 1.64)]
tents = miroir(courbe(pt, [.105, .078, .072, .10]))
def face(f, x, z, e=0.0):
    """Point de la surface avant à l'aplomb (x, z), décalé de e vers l'extérieur."""
    y = -2.0
    for _ in range(90):
        d = float(f(A([x, y, z]))[0]); y += max(d * .7, 1e-3)
        if d < 1e-3: break
    return (x, y - e, z)
sourire = [face(crane, x, z, -.004) for x, z in ((-.285, 1.085), (-.20, 1.022), (-.10, .985), (0, .972), (.10, .985), (.20, 1.022), (.285, 1.085))]
fente = U(.02, courbe(sourire, [.012, .018, .022, .024, .022, .018, .012]), courbe([(-.10, sourire[2][1] + .07, .985), (0, sourire[3][1] + .07, .972), (.10, sourire[2][1] + .07, .985)], [.030, .042, .030]))
manteau = lambda p: (np.hypot(np.hypot(p[..., 0] / .43, (p[..., 1] - .30) / .62) - 1, (p[..., 2] - .50 - .03 * np.sin(p[..., 1] * 9)) / .30) - .22) * .30
corps0 = U(.09, semelle, tronc); corps1 = U(.05, corps0, manteau); corps2 = U(.07, corps1, crane); corps3 = U(.045, corps2, tents); dos = [ell((np.sin(i * 2.4) * .16, -.62 - .07 * i, .62 + .10 * i + .02), .05) for i in range(0)]
corps = S(.022, corps3, fente)
def chair(p, n, pl):
    y, z, x = p[:, 1], p[:, 2], np.abs(p[:, 0]); c = mel(pl["chair2"], pl["chair"], ss(-.9, .55, n[:, 2] + .35 * bruit(p, 3.2, 1))); c = mel(c, pl["chair"] * A(1, 1.03, 1.08), ss(.9, 1.3, z) * .5)
    c = mel(c, pl["ventre"], ss(.05, .75, -n[:, 1] - .5 * n[:, 2] + .1) * ss(-.35, -.6, y) * (1 - ss(.80, .98, z)) * (1 - ss(.16, .30, x)))                      # plastron
    pl_ = np.abs(np.mod(z * 9.5 + .25 * np.sin(x * 9), 1) - .5); c = mel(c, pl["chair2"], (1 - ss(.04, .16, pl_)) * .5 * ss(-.35, -.6, y) * (1 - ss(.80, .92, z)) * ss(.3, .45, z) * (1 - ss(.12, .26, x)) * (n[:, 1] < -.2))
    bord = np.hypot(p[:, 0] / .50, (y - .12) / 1.30); c = mel(c, pl["frange"], ss(.80, 1.0, bord) * (1 - ss(.20, .34, z))); c = mel(c, pl["ventre"], (1 - ss(.0, .035, np.abs(bord - .84))) * .55 * (1 - ss(.16, .28, z)) * (n[:, 2] > .2))
    # taches du dos et du front
    r = np.random.default_rng(5)
    for i in range(46):
        yy = r.uniform(-.75, 1.05); q = A(r.uniform(-.34, .34), yy, 0); q[2] = 0; dd = np.hypot(p[:, 0] - q[0], (y - q[1]) * .8); t = r.uniform(.022, .055); c = mel(c, pl["tache"], (1 - ss(t * .8, t, dd)) * ss(.35, .7, n[:, 2]) * (z < .95) * (z > .14) * .8)
    for x0, z0, t in ((0, 1.40, .045), (.10, 1.37, .034), (-.10, 1.37, .034), (.045, 1.455, .026), (-.05, 1.455, .026)): c = mel(c, pl["tache"], (1 - ss(t * .75, t, np.hypot(p[:, 0] - x0, (z - z0) * .9))) * (y < -.85) * (y > -1.35) * ss(.3, .5, n[:, 2]) * .75)
    jo = np.hypot((x - .29) / .115, (z - 1.06) / .085); c = mel(c, pl["rose"], (1 - ss(.35, 1.1, jo)) * (n[:, 1] < .1) * (y < -1.05) * .85)
    c = mel(c, pl["chair2"], ss(1.42, 1.64, z) * .45)
    f = fente(p); c = mel(c, pl["bouche"], 1 - ss(.004, .012, f)); return c
LC = ["corps_1", "corps_2", "corps_3", "corps_4", "cou", "tete"]
def poids(V):
    w = Perso._poids(C, V, (LC, .16)); N_ = list(C.os); d = {n: w[:, N_.index(n)] for n in LC}; x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]
    tt = ss(.80, 1.0, z) * (y < -.6); reste = 1 - tt
    for n in LC: d[n] = d[n] * reste
    d["tete"] = d["tete"] + tt
    zb = .972 + .113 * (x / .285) ** 2 * (x < .285) + .113 * (x >= .285); m = ss(.02, -.02, z - zb) * ss(-1.02, -1.20, y) * ss(.74, .86, z); j = ss(1.25, .45, np.linalg.norm((np.stack([x, y, z], 1) - A(.27, -1.20, 1.055)) / A(.17, .20, .15), axis=1)) * .9
    for c, s in (("g", 1), ("d", -1)): d["joue_" + c] = j * (V[:, 0] * s > 0); d["joue_" + c] *= (1 - m * .7)
    d["machoire"] = m * (1 - j * .3); k = 1 - np.clip(d["machoire"] + d["joue_g"] + d["joue_d"], 0, 1)
    for n in LC: d[n] = d[n] * k
    t1 = ss(1.30, 1.44, z) * ss(.05, .12, x); t2 = ss(1.44, 1.58, z)
    for c, s in (("g", 1), ("d", -1)): o = V[:, 0] * s > 0; d["tent_1_" + c] = t1 * (1 - t2) * o; d["tent_2_" + c] = t1 * t2 * o
    for n in LC: d[n] = d[n] * (1 - t1)
    return d
def vague(p): b = np.hypot(p[:, 0] / .50, (p[:, 1] - .12) / 1.30); return p[:, 1] * 9.5, ss(.62, 1.0, b) * (1 - ss(.17, .30, p[:, 2]))
b0, b1 = (-.62, -1.55, -.04), (.62, 1.45, 1.82)
C.piece("corps", mailler(corps, b0, b1, 3300, pas=.019), poids, chair, vague=vague, mat=.42)
C.piece("langue", mailler(U(.02, ell((0, -1.17, .925), (.09, .13, .026))), (-.2, -1.45, .85), (.2, -.98, 1.02), 110), "machoire", "langue", mat=.6, occ=.5)
BA = [(.20, -1.22, .935), (.255, -1.31, .885), (.285, -1.365, .885)]
C.piece2("barbe", tube(BA + [(.30, -1.385, .888)], [.072, .044, .040, .020], 8, 3), "barbe_{c}", lambda p, n, pl: mel(mel(pl["chair"], pl["chair2"], ss(-1.24, -1.32, p[:, 1])), pl["frange"], ss(-1.34, -1.41, p[:, 1]) * .8), mat=.4, occ=.6)
# --- yeux
r = .185; rg = A(.08, .20)
def oeil(p, n, pl):
    cote = np.where(p[:, 0] < 0, -1, 1); d = (p - OE * np.stack([cote, 0 * cote + 1, 0 * cote + 1], 1)) / r; x = d[:, 0] - rg[0] * cote; z = d[:, 2] - rg[1]; av = d[:, 1] < 0; q = np.hypot(x, z); e = .03
    c = mel(pl["blanc"], pl["blanc"] * A(.74, .78, .95), ss(.2, 1, d[:, 2])); c = mel(c, pl["chair2"], ss(.55, .9, d[:, 1])); I_ = pl["iris"]; ci = mel(np.clip(I_ * 1.5 + .16, 0, 1), I_ * .55, ss(-.45, .4, z)); ray = .5 + .5 * np.sin(np.arctan2(z, x) * 22); ci = ci * (1 - .10 * ray * ss(.36, .6, q))[:, None]
    ci = mel(ci, I_ * .25, ss(.56, .66, q)); c = mel(c, ci, (1 - ss(.66 - e, .66 + e, q)) * av); c = mel(c, A(.06, .02, .10), (1 - ss(.36, .42, q)) * av)
    c = mel(c, A(1, 1, 1), (1 - ss(.16, .20, np.hypot(x + .20 , z - .28))) * av); return mel(c, A(1, 1, 1), (1 - ss(.07, .10, np.hypot(x - .24, z + .22))) * av * .9)
C.piece2("oeil", bille(OE, r, 16, 11), "oeil_{c}", oeil, mat=.95, dens=1.9, occ=.4, lum=.06)
def paup(el, tilt=8, demi=80, e=.10): return calotte(OE, r, rot(0, tilt, 0) @ A(0, -np.cos(np.radians(el)), np.sin(np.radians(el))), demi, ep=e)
def pp(p, n, pl): q = np.linalg.norm((np.abs(p * A(1, 0, 0)) + p * A(0, 1, 1) - OE) / r, axis=1); return mel(pl["tache"] * .7, mel(pl["chair2"], pl["chair"], .45), ss(1.0, 1.045, q))
C.piece2("paupiere", paup(90 + 72, -5, 74, .07), "paupiere_{c}", pp, mat=.35, occ=.0)
C.piece2("dessous", paup(-90 - 72, -4, 72, .10), "tent_2_{c}", pp, mat=.35, occ=.0)
# --- petites pousses sur la coquille
def crete(deg, x):
    """Point de la coquille, deg vers l'arrière depuis le sommet."""
    d = A(0, np.sin(np.radians(deg)), np.cos(np.radians(deg))); p = CQ + A(x, 0, 0) + d * 1.3
    for _ in range(80): p = p - d * max(float(coq(p[None])[0]) * .8, 0)
    return tuple(p - d * .012)
def champi(c, h, d_, r_, ry, rx):
    R = rot(rx, ry, 0); T = [(0, -.05), (d_ * .32, -.05), (d_ * .30, 0), (d_ * .24, h * .5), (d_ * .28, h * .8), (0, h * .82)]; Ch = [(0, h * .70), (d_ * .62, h * .66), (d_ * .98, h * .78), (d_ * .9, h * 1.0), (d_ * .52, h * 1.18), (0, h * 1.25)]
    return tour(T, 7, c, R), tour(Ch, 12, c, R)
for i, (c, h, d_, ry, rx) in enumerate(((crete(28, .09), .21, .115, 14, -30), (crete(42, -.08), .15, .085, -16, -44), (crete(17, -.05), .11, .065, -8, -14))):
    t, ch = champi(c, h, d_, 0, ry, rx); C.piece(f"pied{i}", t, "coquille", "creme", occ=.7); ax = rot(rx, ry, 0) @ A(0, 0, 1); c0 = A(*c) + ax * h
    def pc(p, n, pl, c0=c0, ax=ax, d_=d_, ry=ry, rx=rx):
        q = (p - c0) @ rot(rx, ry, 0); k = mel(pl["turq"], pl["turq"] * A(.35, .62, .9), ss(.4, 1.0, np.hypot(q[:, 0], q[:, 1]) / d_)); k = mel(k, pl["creme"], ss(.0, -.03, q[:, 2] + h * .12) * (n @ ax < 0))
        for a in range(6): s = A(np.cos(a * 1.05), np.sin(a * 1.05)) * d_ * .58; k = mel(k, A(1, 1, 1), 1 - ss(d_ * .11, d_ * .15, np.hypot(q[:, 0] - s[0], q[:, 1] - s[1])))
        return mel(k, A(1, 1, 1), 1 - ss(d_ * .16, d_ * .20, np.hypot(q[:, 0], q[:, 1])))
    C.piece(f"chapeau{i}", ch, "coquille", pc, mat=.7, occ=.8, dens=1.3)
for i, (c, d_, l) in enumerate(((crete(24, -.10), (-.9, .25, .5), .22), (crete(52, .02), (.25, .95, .1), .24), (crete(36, .14), (.95, .5, .2), .20))): C.piece(f"feuille{i}", feuille(c, d_, (0, 0, 1), l, l * .34, nl=6), "coquille", lambda p, n, pl: mel(pl["mousse"] * A(.5, .72, .4), pl["mousse"], ss(.0, .8, n[:, 2])), mat=.4, occ=.6)

# --- animations. rx>0 baisse la tête (vers l'avant).
v3 = lambda *a: A(*a); s_ = lambda t, T, d=0: np.sin(PI2 * (t / T - d))
def pose(t, T, resp=1.0): return {}
def deux(d, nom, f):
    for c, m in (("g", 1), ("d", -1)): loc, r_, e = f(m); d[f"{nom}_{c}"] = (loc, A(r_[0], r_[1] * m, r_[2] * m), e)
def lids(d, k): deux(d, "paupiere", lambda m: (O3, A((k if np.ndim(k) == 0 else k[0 if m > 0 else 1]) * 122, 0, 0), 1.0))
def attente(t, T=4.0):
    d = {}; b = s_(t, T / 2); d["corps_3"] = (A(0, 0, .010 * b), O3, 1.0); d["coquille"] = (A(0, 0, .012 * s_(t, T / 2, .1)), A(1.6 * s_(t, T / 2, .15), 2.0 * s_(t, T, .1), 0), 1 + .010 * s_(t, T / 2, .05))
    d["corps_1"] = (O3, A(0, 0, 8 * s_(t, T, .2)), 1.0); d["corps_4"] = (O3, A(1.5 * s_(t, T / 2, .1), 0, 0), 1.0); d["cou"] = (O3, A(2.5 * s_(t, T / 2, .2), 0, 5 * s_(t, T, .05)), 1 + .015 * b)
    d["tete"] = (O3, A(-2 + 3 * s_(t, T / 2, .32), 4 * s_(t, T, .25), 7 * s_(t, T, .12)), 1.0)
    deux(d, "tent_1", lambda m: (O3, A(4 * s_(t, T / 2, .4 + .1 * m), 5 * s_(t, T, .2 + .15 * m), 0), 1.0)); deux(d, "tent_2", lambda m: (O3, A(6 * s_(t, T / 2, .5 + .1 * m), 7 * s_(t, T, .3 + .15 * m), 0), 1.0)); deux(d, "barbe", lambda m: (O3, A(9 * s_(t, T / 4, .1 * m), 0, 8 * s_(t, T / 2, .2 * m)), 1.0))
    k = cligne(T * .28, T * .80, d=.26)(t)[0]; k2 = cligne(T * .30, T * .81, d=.26)(t)[0]; lids(d, (k, k2)); d["machoire"] = (O3, A(2 + 2 * s_(t, T / 2), 0, 0), 1.0); return d
def marche(t, T=1.6):
    d = {}; w = lambda dec, k=1: s_(t, T / k, dec); e = lambda dec: 1 + .075 * w(dec)   # l'onde remonte de la queue vers la tête
    d["corps_1"] = (A(0, 0, .020 * (1 + w(.0))), A(5 * w(.05), 0, 6 * w(.1)), (1 - .06 * w(0), e(0))); d["corps_2"] = (O3, A(4 * w(.2), 0, 3 * w(.2)), (1 - .05 * w(.15), 1 + .055 * w(.15)))
    d["corps_3"] = (A(0, -.028 * w(.30), .018 * w(.28)), A(1.5 * w(.3), 0, 0), (1 - .03 * w(.3), 1 + .04 * w(.3))); d["corps_4"] = (A(0, 0, .012 * w(.45)), A(3.5 * w(.45), 0, 0), (1 - .03 * w(.45), 1 + .06 * w(.45)))
    d["cou"] = (O3, A(8 + 7 * w(.55), 0, 2.5 * w(.3)), (1, 1 + .06 * w(.6))); d["tete"] = (O3, A(-8 - 7 * w(.66), 3 * w(.3), 0), 1.0); d["coquille"] = (A(0, .02 * w(.42), .022 * w(.38)), A(4.5 * w(.40), 3 * w(.65), 0), 1.0)
    deux(d, "tent_1", lambda m: (O3, A(-6 + 10 * w(.78), 3 * w(.4 + .1 * m), 0), 1.0)); deux(d, "tent_2", lambda m: (O3, A(-4 + 13 * w(.88), 4 * w(.5 + .1 * m), 0), 1.0)); deux(d, "barbe", lambda m: (O3, A(16 * w(.8 + .1 * m), 0, 0), 1.0)); lids(d, .10 + .06 * w(.3)); d["machoire"] = (O3, A(4 + 3 * w(.6), 0, 0), 1.0); return d
def mange(t, T=1.6):
    d = {}; m = lambda *k: cles(*[(a * T, b) for a, b in k])(t); ph = t / T
    pl_ = m((0, 34), (.12, 46), (.20, 50), (.32, 20), (.5, 12), (.62, 14), (.78, 10), (.9, 24), (1, 34))[0]; go = m((0, 26), (.10, 34), (.19, 2), (.28, 8), (.35, 1), (.43, 9), (.50, 1), (.58, 9), (.66, 1), (.74, 6), (.88, 14), (1, 26))[0]
    d["corps_4"] = (O3, A(pl_ * .22, 0, 0), 1.0); d["cou"] = (O3, A(pl_ * .62, 0, 0), (1 + m((0, 0), (.62, 0), (.72, .16), (.84, 0), (1, 0))[0], 1.0)); d["tete"] = (O3, A(-pl_ * .22 - 4, 5 * np.sin(PI2 * ph * 2) * (.25 < ph < .75), 0), 1.0); d["machoire"] = (O3, A(go, 0, 0), 1.0)
    j = m((0, 0), (.16, 0), (.24, 1), (.60, 1), (.72, 0), (1, 0))[0]; q = np.sin(PI2 * (ph - .24) / .165); deux(d, "joue", lambda s: (A(.035 * j * s * (1 + .5 * s * q), -.01 * j, .01 * j), O3, 1 + j * (.42 + .24 * s * q)))
    ks = m((0, 0), (.13, .1), (.24, .75), (.62, .72), (.76, .15), (1, 0))[0]; lids(d, ks); deux(d, "tent_1", lambda s: (O3, A(-pl_ * .45 + 8 * np.sin(PI2 * ph * 3) * j, 6 * j, 0), 1.0)); deux(d, "tent_2", lambda s: (O3, A(-pl_ * .3 + 10 * np.sin(PI2 * (ph * 3 - .15)) * j, 5 * j, 0), 1.0)); deux(d, "barbe", lambda s: (O3, A(-20 * j + 22 * np.sin(PI2 * ph * 6) * j, 0, 14), 1.0))
    r_ = m((0, 0), (.14, 5), (.24, -3), (.4, 1), (1, 0))[0]; d["coquille"] = (A(0, 0, .015 * np.sin(PI2 * ph * 2)), A(r_, 1.5 * np.sin(PI2 * ph * 2), 0), 1.0); d["corps_1"] = (O3, A(0, 0, 14 * np.sin(PI2 * ph * 2)), 1.0); return d
def peur(t, T=1.8):
    d = {}; m = lambda *k: cles(*k)(t); f = m((0, 0), (.09, -.25), (.24, 1.08), (.34, 1), (1.05, 1), (1.35, .55), (1.55, .10), (T, 0))[0]; tr = np.sin(PI2 * t * 11) * m((0, 0), (.28, 0), (.36, 1), (.95, 1), (1.1, 0), (T, 0))[0]
    d["corps_4"] = (A(0, .20 * f, 0), O3, (1 + .10 * f, 1 - .34 * f)); d["cou"] = (A(0, .10 * f, -.10 * f), A(38 * f, 0, 1.6 * tr), (1 + .08 * f, 1 - .42 * f)); d["tete"] = (A(0, .06 * f, -.05 * f), A(-26 * f, 0, 2 * tr), 1 - .10 * f)
    d["corps_1"] = (A(0, -.18 * f, 0), A(0, 0, 0), (1 + .12 * f, 1 - .30 * f)); d["corps_2"] = (O3, O3, (1, 1 - .16 * f)); d["coquille"] = (A(.012 * tr, 0, -.10 * f + .02 * abs(tr)), A(6 * f, 2.2 * tr, 0), (1 + .035 * f, 1 - .035 * f))
    d["corps_3"] = (A(0, 0, -.015 * f), O3, 1.0); deux(d, "tent_1", lambda s: (A(0, 0, -.05 * f), A(-14 * f, -12 * f, 0), (1 + .1 * f, 1 - .50 * f))); deux(d, "tent_2", lambda s: (O3, A(0, -8 * f + 3 * tr, 0), (1, 1 - .30 * f)))
    k = m((0, 0), (.08, -.30), (.22, 1), (1.02, 1), (1.12, .35), (1.22, .75), (1.36, .1), (T, 0))[0]; lids(d, k); d["machoire"] = (O3, A(m((0, 2), (.09, 26), (.25, 4), (T, 2))[0], 0, 0), 1.0); return d
if __name__ == "__main__":
    C.clip("attente", 4.0, attente); C.clip("marche", 1.6, marche); C.clip("mange", 1.6, mange); C.clip("peur", 1.8, peur)
    C.livrer(vitesse_marche=.62)
