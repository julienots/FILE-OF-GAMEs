"""Séléné, reine papillon de lune : quatre grandes ailes à ocelles, couronne en croissant, antennes plumeuses, robe de poudre, sceptre."""
from legende import *
FIN[0] = .50
P = Legende("selene", 1.98); P.reflet = .6
squelette(P, bassin=.61, torse=.75, cou=1.05, sommet=1.64, epaule=(.165, .0, .960), coude=(.300, .035, .800), poignet=(.405, -.03, .665), main=.14, hanche=(.09, .01, .57), genou=(.10, -.045, .335), cheville=(.105, .03, .095), pointe=.165,
    oeil=(.142, -.232, 1.315), sourcil=(.145, -.29, 1.455), oreille=((.095, -.12, 1.55), (.34, -.20, 1.80)), machoire=((0, -.20, 1.15), (0, -.33, 1.13)), canon=(0, -.03, .82), extra_1=("bassin", (0, .17, .62), (0, .27, .36)), extra_2=("extra_1", (0, .27, .36), (0, .40, .10)))
def yz(x, z): return .165 + .30 * x + .50 * np.clip(z - .95, 0, 2) + .22 * np.clip(.95 - z, 0, 2)
P.ose2("aile", (.06, float(yz(.06, 1.0)), 1.0), (.42, float(yz(.42, 1.28)), 1.28), "torse"); P.ose2("aile_bout", (.42, float(yz(.42, 1.28)), 1.28), (.90, float(yz(.90, 1.56)), 1.56), "aile"); P.ose2("aile_bas", (.06, float(yz(.06, .92)), .92), (.60, float(yz(.60, .45)), .45), "torse")
P.palettes = [
    dict(aile=hexa("8fe3a2"), aile2=hexa("2b9f7e"), marge=hexa("f6e884"), costa=hexa("8a2f78"), oc=hexa("5a2f78"), oc2=hexa("ffd75a"), oc3=hexa("ffffff"), peau=hexa("f4dcee"), peau2=hexa("bd92dc"), joue=hexa("ff9fc4"), chev=hexa("d9c9f0"), chev2=hexa("8c6cc8"), four=hexa("f3e6d4"), four2=hexa("b795cf"), robe=hexa("a48cf5"), robe2=hexa("4a36a8"), robe3=hexa("d6c8fb"), or_=hexa("ffcf6a"), lum=hexa("ffe98a"), lum2=hexa("8ff5c4"), gant=hexa("7a5fd6"), iris=hexa("8a5cf0"), blanc=hexa("ffffff"), cil=hexa("3a2360"), levre=hexa("e0609a"), manche=hexa("f2ecff")),
    dict(aile=hexa("c22c3c"), aile2=hexa("4a1030"), marge=hexa("ff9a3c"), costa=hexa("1e0a1c"), oc=hexa("16060f"), oc2=hexa("ffb02e"), oc3=hexa("ffe9b0"), peau=hexa("ffdcc8"), peau2=hexa("d98f8a"), joue=hexa("ff7a6a"), chev=hexa("3a1428"), chev2=hexa("16060f"), four=hexa("5c1c34"), four2=hexa("2a0a1c"), robe=hexa("7a1630"), robe2=hexa("210a1a"), robe3=hexa("ff8a4a"), or_=hexa("ffb63e"), lum=hexa("ff7a2a"), lum2=hexa("ff4a3a"), gant=hexa("2a0c1e"), iris=hexa("ff5a2a"), blanc=hexa("fff4ea"), cil=hexa("1c0814"), levre=hexa("a01030"), manche=hexa("ffb63e")),
    dict(aile=hexa("ffe36a"), aile2=hexa("ffc23c"), marge=hexa("ff6fae"), costa=hexa("ff5a9e"), oc=hexa("d83a84"), oc2=hexa("ffffff"), oc3=hexa("fff2b0"), peau=hexa("fff0e2"), peau2=hexa("f0bfa8"), joue=hexa("ff8fb0"), chev=hexa("ff8abc"), chev2=hexa("cf4488"), four=hexa("fff6c8"), four2=hexa("ffc86a"), robe=hexa("ff7ab2"), robe2=hexa("b82a6e"), robe3=hexa("fff0a0"), or_=hexa("fff6d8"), lum=hexa("ff6ab4"), lum2=hexa("ffe04a"), gant=hexa("ff7ab4"), iris=hexa("28b8a8"), blanc=hexa("ffffff"), cil=hexa("7a1f4e"), levre=hexa("e03a78"), manche=hexa("ffffff"))]
# --- visage de poudre
sc = (.142, -.232, 1.315)
crane = U(.08, ell((0, .0, 1.325), (.295, .275, .270)), miroir(ell((.13, -.13, 1.225), (.13, .12, .10))), ell((0, -.17, 1.160), (.10, .10, .075)), U(.02, ell((0, -.292, 1.245), (.020, .024, .018))))
bou = lambda p: np.hypot(p[..., 2] - (1.176 + 5.0 * p[..., 0] ** 2), np.maximum(p[..., 1] + .18, 0) + np.maximum(np.abs(p[..., 0]) - .052, 0)) - .0055
tete = S(.014, S(.02, crane, miroir(ell(sc, (.121, .115, .137)))), bou)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["peau"], L["peau2"], ss(1.38, 1.60, z) * .6 + ss(1.16, 1.06, z) * .5); c = mel(c, L["joue"], ss(.085, .02, np.hypot(x - .215, (z - 1.205) * 1.25)) * (y < 0) * .55)
    e = np.hypot((x - .142) / .150, (z - 1.325) / .165); c = mel(c, L["robe2"], ss(1.16, .92, e) * ss(1.30, 1.40, z) * (y < 0) * .38)   # fard
    li = np.hypot(x / .050, (z - 1.176 - 4.0 * x ** 2) / .021); c = mel(c, L["levre"], ss(1.1, .85, li) * (y < -.15)); c = mel(c, L["levre"] * .35, ss(.004, .0, bou(p))); return mel(c, L["lum2"], l_tete(p, n, L))
def l_tete(p, n, L):
    """Poudre de lune : trois points sous l'œil, goutte au front."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; t = np.min([np.hypot(x - a, z - b) - r for a, b, r in ((.175, 1.150, .009), (.205, 1.160, .011), (.234, 1.178, .009))], 0); g = np.hypot(x / .016, (z - 1.455) / .032); return np.maximum(ss(.004, -.001, t), ss(1.1, .85, g)) * (y < 0) * .9
P.piece("tete", mailler(tete, (-.36, -.38, 1.02), (.36, .32, 1.64), 2300), "tete", p_tete, lumi=l_tete)
P.piece("levre_b", mailler(ell(tuple(sur(crane, 0, 1.160, -.004)), (.034, .012, .010)), sur(crane, 0, 1.160) - .05, sur(crane, 0, 1.160) + .05, 100), "machoire", "levre", mat=.5)
oeil(P, sc, .130, ouvert=45, penche=7, gros=.76, pup=.36, paup=lambda p, n, L: mel(L["robe2"], L["peau"], ss(1.46, 1.33, p[:, 2]) * .75), regard=(-.07, .01), sx=.90, tris=125)
sourcil(P, [(.065, 1.468), (.145, 1.502), (.232, 1.480)], [.008, .015, .005], "cil", sur=tete, e=.006)
P.piece2("cils", mailler(U(.004, *[courbe([face(tete, a, b, .012), (a + d, -.215 + e_, b + h * .55), (a + d * 2.2, -.175 + e_, b + h)], [.013, .010, .003]) for a, b, d, e_, h in ((.228, 1.395, .030, .02, .045), (.250, 1.355, .036, .04, .022))]), (.18, -.34, 1.30), (.38, -.05, 1.50), 170), "tete", "cil")
# chevelure de duvet : calotte, boucles et mèches qui encadrent
cal = I(.02, gonfle(ell((0, .012, 1.335), (.305, .285, .275)), .030), lambda p: np.where(p[..., 1] < .02, 1, 0) * (1.475 + .35 * np.abs(p[..., 0]) * (np.abs(p[..., 0]) < .16) + .056 * (np.abs(p[..., 0]) >= .16) - 1.9 * np.clip(np.abs(p[..., 0]) - .20, 0, 1) - p[..., 2]) - .0 + np.where(p[..., 1] >= .02, 1.10 - p[..., 2] + .0, 0))
mc = [courbe([(m * .10, -.262, 1.545), (m * .20, -.262, 1.50), (m * .285, -.19, 1.38), (m * .315, -.13, 1.20), (m * .275, -.14, 1.07), (m * .325, -.17, 1.02)], [.046, .062, .062, .055, .040, .006]) for m in (1, -1)]
mb = [courbe([tuple(A(np.sin(a) * .20, np.cos(a) * .22 + .02, 1.34)), tuple(A(np.sin(a) * .29, np.cos(a) * .31 + .02, 1.18)), tuple(A(np.sin(a) * .27, np.cos(a) * .30 + .02, 1.04)), tuple(A(np.sin(a) * .335, np.cos(a) * .37 + .02, .985 - .03 * np.cos(a)))], [.10, .085, .062, .007]) for a in np.radians([-84, -50, -17, 17, 50, 84])]
fr = [courbe([(.0, -.235, 1.57), (-.06, -.292, 1.525), (-.135, -.295, 1.475), (-.165, -.285, 1.42)], [.046, .046, .032, .005]), courbe([(.02, -.235, 1.57), (.055, -.295, 1.52), (.10, -.300, 1.485)], [.040, .036, .005])]
chv = U(.018, cal, *mc, *mb, *fr)
P.piece("chevelure", mailler(chv, (-.44, -.42, .92), (.44, .46, 1.68), 1900), "tete", lambda p, n, L: mel(mel(L["chev"], L["chev2"], ss(1.40, 1.0, p[:, 2]) * .85), L["chev2"], ss(.0, .6, flot(p, (0, .1, 1), 38, .10, 7)) * .75), mat=.3)
# --- couronne : bandeau d'or, croissant de lune dressé
def croissant(c, R, r, dec, ep, n=14, vert=(0, 0, 1), hor=(1, 0, 0), ouvert=48, pas=.05):
    """Croissant pointes en l'air ; R : rayon dehors, r : rayon dedans, dec : décalage du cercle intérieur."""
    a0 = np.radians(ouvert); ext = [(np.sin(t) * R, -np.cos(t) * R) for t in np.linspace(-np.pi + a0, np.pi - a0, n)]; x1, y1 = ext[-1]; b1 = np.arctan2(x1, -(y1 - dec)); r = np.hypot(x1, y1 - dec); int_ = [(np.sin(t) * r, -np.cos(t) * r + dec) for t in np.linspace(b1, -b1, n)][1:-1]
    C = np.array(ext + int_); v, h = A(*vert), A(*hor); return voile(C, lambda q: A(*c) + h * q[:, :1] + v * q[:, 1:2], ep=ep, bord=R * .22, pas=pas, pas_bord=pas * .8)
CR = A(0, -.115, 1.735); incl = rot(-14, 0, 0); P.piece("croissant", croissant(CR, .175, .150, .062, .026, ouvert=40, vert=incl @ A(0, 0, 1), pas=.042), "tete", lambda p, n, L, q: mel(L["lum"], np.clip(L["lum"] * 1.25 + .15, 0, 1), ss(.0, .03, q[:, 2])), lumi=.92, mat=.9, occ=.15)
P.piece("lune_c", bille(CR + incl @ A(0, -.004, .045), .046, 12, 8), "tete", lambda p, n, L: mel(L["lum2"], np.clip(L["lum2"] * 1.2 + .2, 0, 1), ss(-.2, .9, n[:, 2])), lumi=.9, mat=1, occ=.1)
bd = lambda p: np.hypot(np.abs(gonfle(cal, .004)(p)), 0 * p[..., 0])
P.piece("bandeau", mailler(tore((0, .0, 1.548), .222, .020, (0, .30, 1), 1.5), (-.28, -.28, 1.42), (.28, .28, 1.70), 420), "tete", "or_", mat=1.0)
for a in (-62, -34, 34, 62): r_ = np.radians(a); b = A(np.sin(r_) * .222, -np.cos(r_) * .222 / 1.04, 1.548 + np.cos(r_) * .066); P.piece("perle", bille(b + A(np.sin(r_) * .012, -np.cos(r_) * .012, .012), (.024, .024, .032), 8, 6), "tete", "lum2", lumi=.8, mat=1, occ=.2)
# antennes en plume
dn = 8; FA = [(0, 0, 0)] + sum([[(.055 + .115 * np.sin(np.pi * (.12 + .80 * k / dn)) , .10 + .86 * (k + .75) / dn, 0), (.045, .10 + .86 * (k + .85) / dn)] for k in range(dn)], []) + [(0, 1.03, 0)]
FA = np.array([[x[0], x[1]] for x in FA] + [[-x[0], x[1]] for x in FA[-2:0:-1]])
def pl_ant(q): t = q[:, 1:2]; c = A(.095, -.125, 1.545) + A(.30, -.02, .20) * t + A(.06, -.05, .17) * np.sin(np.pi * t * .75) + A(.02, -.12, -.03) * t ** 2; return c + A(-.52, .10, .84) * q[:, :1] * .60 + A(0, 1, .1) * np.abs(q[:, :1]) * .10
P.piece2("antenne", voile(FA, pl_ant, ep=.010, bord=.05, pas=.10, pas_bord=.09, arete=lambda q: .012 * np.exp(-(q[:, 0] / .03) ** 2)), (["tete", "oreille_{c}"], .04), lambda p, n, L, q: mel(mel(L["chev2"], L["aile2"], ss(.2, .8, q[:, 1])), L["lum"], np.maximum(ss(.030, .012, np.abs(q[:, 0])), ss(.05, .15, np.abs(q[:, 0])) * ss(.3, .9, q[:, 1]))), lumi=lambda p, n, L, q: np.maximum(ss(.030, .012, np.abs(q[:, 0])) * .5, ss(.05, .15, np.abs(q[:, 0])) * ss(.3, .9, q[:, 1]) * .8))
# --- corps menu, corsage
cp = corps(P, ((0, .0, .70), (.135, .115, .13)), ((0, -.005, .90), (.160, .125, .135)), bras=(.056, .050, .046), jambes=(.080, .062, .052), k=.045)
P.piece("corps", mailler(cp, (-.48, -.20, .04), (.48, .22, 1.14), 1500), OS_CORPS, lambda p, n, L: mel(mel(L["robe"], L["robe2"], ss(.80, .60, p[:, 2]) * ss(.22, .18, np.abs(p[:, 0]))), mel(L["peau"], L["gant"], ss(.24, .34, np.abs(p[:, 0]))), ss(.19, .21, np.abs(p[:, 0])) * (p[:, 2] > .55)) * np.where(p[:, 2:] < .5, .9, 1) + 0)
cors = coquille(cp, .018, lambda p: np.maximum.reduce([.64 - p[..., 2], p[..., 2] - .955 - .03 * np.cos(p[..., 0] * 30), np.abs(p[..., 0]) - .178]), .010)
def p_cors(p, n, L): x = np.abs(p[:, 0]); c = mel(L["robe"], L["robe2"], ss(.88, .66, p[:, 2])); c = mel(c, L["robe3"], ss(.012, .006, np.abs(x - .030 - .16 * np.clip(p[:, 2] - .70, 0, 1))) * (p[:, 1] < 0)); return mel(c, L["or_"], ss(.932, .938, p[:, 2] - .03 * np.cos(p[:, 0] * 30)) + ss(.668, .662, p[:, 2]))
P.piece("corsage", mailler(cors, (-.22, -.2, .60), (.22, .2, 1.02), 560), ["torse", "bassin"], p_cors, mat=.45)
# collerette de duvet
def duvet():
    f = [tore((0, .0, 1.02), .135, .070, (0, -.10, 1), .8)]
    for i, a in enumerate(np.linspace(0, 360, 13, endpoint=False)): t = np.radians(a); d = A(np.sin(t), -np.cos(t), 0); o = A(0, 0, 1.03) + d * .13; l = .150 + .02 * (i % 2); f.append(courbe([tuple(o), tuple(o + d * l * .62 + A(0, 0, .012)), tuple(o + d * l + A(0, 0, -.075))], [.066, .058, .007]))
    return U(.016, *f)
P.piece("duvet", mailler(duvet(), (-.34, -.34, .88), (.34, .34, 1.16), 900), "torse", lambda p, n, L: mel(mel(L["four"], L["four2"], ss(.19, .30, np.hypot(p[:, 0], p[:, 1])) * .6), L["four2"], ss(.1, .8, flot(p, np.column_stack([p[:, 0], p[:, 1], 0 * p[:, 0]]) + 1e-6, 46, .12, 3)) * .5))
P.piece("broche", croissant(tuple(sur(duvet(), 0, .985, .012)), .060, .05, .020, .016, ouvert=42, n=9, pas=.026, vert=norm(A(0, -.25, 1))), "torse", "lum", lumi=.9, mat=.9, occ=.2)
# --- robe de poudre : jupon court, surjupe fendue devant, traîne
def jupe(r0, r1, z0, z1, k=1.6, fr_=.03, nf=9, tr=0.0):
    def f(X):
        a, v = X[:, 0], X[:, 1]; vv = np.clip(v, 0, 1.2); d = tr * np.clip(-np.cos(a), 0, 1) ** 1.5 * vv ** 1.6; r = r0 + (r1 - r0) * vv ** (1 / k) + fr_ * vv ** 1.5 * np.cos(a * nf) + d; return np.stack([np.sin(a) * r, -np.cos(a) * r * .94 + .01, z0 + (z1 - z0) * v - d * .28], 1)
    return f
def P_jupe(V):
    a = np.arctan2(V[:, 0], -V[:, 1]); t = np.clip((.62 - V[:, 2]) / .30, 0, 1); ar = ss(.35, .95, -np.cos(a)); s_ = np.clip(.5 + V[:, 0] * 3.2, 0, 1); j = t * (1 - ar) * .80; e2 = ss(.36, .14, V[:, 2])
    return [("bassin", 1 - j - ar * t), ("cuisse_g", j * s_), ("cuisse_d", j * (1 - s_)), ("extra_1", ar * t * (1 - e2)), ("extra_2", ar * t * e2)]
nn = 9; bas_j = [(np.pi * (1 - 2 * i / (nn * 4)), 1.0 + .075 * abs(np.sin(np.pi * i / 4)) - .04) for i in range(nn * 4 + 1)]
J1 = jupe(.128, .285, .665, .335, 1.5, .012, 9); J2 = jupe(.140, .345, .680, .170, 1.55, .020, 11, tr=.20)
P.piece("jupon", voile(np.array([(-np.pi, 0), (-np.pi / 2, 0), (0, 0), (np.pi / 2, 0), (np.pi, 0)] + bas_j), J1, ep=.007, bord=.1, pas=.24, pas_bord=.20), P_jupe, lambda p, n, L, q: mel(mel(L["robe3"], L["robe"], ss(.9, .2, q[:, 1])), L["or_"], ss(.055, .03, q[:, 2]) * (q[:, 1] > .5)), mat=.35)
am = 2.62; bas_s = [(am * np.cos(np.pi * i / 40), (1.0 + .06 * abs(np.sin(np.pi * i / 5))) * (1 - .32 * abs(np.cos(np.pi * i / 40)) ** 6)) for i in range(41)]
SJ = np.array([(-am * .93, .02), (-1.6, 0), (0, 0), (1.6, 0), (am * .93, .02)] + bas_s); tourne = lambda X: np.column_stack([X[:, 0] + np.pi, X[:, 1]])
def et(q):
    """Semis de poussière de lune sur la surjupe."""
    r = np.random.default_rng(4); S_ = np.column_stack([r.uniform(-2.5, 2.5, 70), r.uniform(.25, 1.05, 70)]); d, i = cKDTree(S_ * A(.30, .5)).query(q[:, :2] * A(.30, .5)); return ss(.0105, .004, d - .006 * (i % 3 == 0))
def p_sj(p, n, L, q): v = q[:, 1]; c = mel(mel(L["robe2"], L["robe"], ss(.05, .75, v)), L["robe3"], ss(.70, 1.05, v) * .75); c = mel(c, c * .78, ss(.2, .95, np.cos(q[:, 0] * 11 + np.pi)) * .5 * ss(0, .4, v)); c = mel(c, L["lum2"], ss(.050, .030, q[:, 2]) * (v > .12)); c = mel(c, L["lum"], et(q)); return c * np.where(q[:, 3:] > .5, 1, .62)
P.piece("surjupe", voile(SJ, lambda X: J2(tourne(X)), ep=.008, bord=.1, pas=.23, pas_bord=.17), P_jupe, p_sj, lumi=lambda p, n, L, q: np.maximum(ss(.050, .030, q[:, 2]) * (q[:, 1] > .12) * .7, et(q) * .9), mat=.35)
P.piece("ceinture", mailler(tore((0, .0, .672), .128, .024, (0, 0, 1), 1.3), (-.18, -.18, .62), (.18, .18, .72), 260), ["bassin", "torse"], "or_", mat=1.0)
# --- bottines, mains, manchettes
f_, b_, h_ = pied(P, .070, .175, .085, 1, .03); P.piece2("pied", mailler(f_, b_, h_, 260), "pied_{c}", lambda p, n, L: mel(L["robe2"], L["or_"], ss(.030, .022, p[:, 2])), mat=.5)
P.piece2("tige", mailler(coquille(cp, .012, lambda p: np.maximum(p[..., 2] - .285 - .025 * np.cos(np.arctan2(p[..., 0] - .10, -p[..., 1]) * 1), .05 - p[..., 2]), .010), (.0, -.16, .03), (.21, .16, .36), 260), (["cuisse_{c}", "jambe_{c}"], .05), lambda p, n, L: mel(L["robe2"], L["or_"], ss(.255, .262, p[:, 2])), mat=.5)
M, u_ = A(*P.J["poignet"]), P.J["u"]
f_, b_, h_ = poing(P, .088, gros=.98, long=1.05); P.piece2("main", mailler(f_, b_, h_, 600), "main_{c}", lambda p, n, L: mel(L["gant"], L["gant"] * 1.35 + .05, ss(-.3, .9, n[:, 2]) * .7), mat=.3)
def man():
    a_ = norm(np.cross(u_, A(0, 1, 0))); b2 = np.cross(u_, a_); f = []
    for i in range(7): t = PI2 * i / 7; d = a_ * np.cos(t) + b2 * np.sin(t); o = M - u_ * .030; f.append(courbe([tuple(o + d * .030), tuple(o + d * .075 - u_ * .022), tuple(o + d * .105 - u_ * .065)], [.036, .032, .005]))
    return U(.012, *f)
P.piece2("manchette", mailler(man(), M - .17, M + .13, 330), "avant_bras_{c}", lambda p, n, L: mel(L["four"], L["four2"], ss(-.2, -.9, n[:, 2])))
# --- ailes de lune
FW = contour_lisse([(.05, 1.045, 0), (.22, 1.235), (.46, 1.445), (.74, 1.60), (.95, 1.635, 0), (.935, 1.49), (.845, 1.325), (.77, 1.17), (.66, 1.055), (.42, .985), (.20, .945), (.05, .93, 0)], 5)
HW = contour_lisse([(.05, .975, 0), (.26, 1.00), (.50, .985), (.665, .90), (.685, .755), (.615, .605), (.565, .47), (.60, .34), (.70, .235), (.80, .215, 0), (.735, .135), (.60, .155), (.485, .285), (.42, .465), (.33, .60), (.19, .72), (.05, .86, 0)], 4)
bosse = lambda q: .035 * np.sin(q[:, 0] * 7) * np.cos(q[:, 1] * 6)
KE = 1.10; gx = lambda x: .05 + (x - .05) * KE; gz = lambda z: .97 + (z - .97) * np.where(z > .97, KE, 1.0)
pf = lambda q: np.stack([gx(q[:, 0]), yz(gx(q[:, 0]), gz(q[:, 1])) + bosse(q) + .006, gz(q[:, 1])], 1); ph_ = lambda q: np.stack([gx(q[:, 0]), yz(gx(q[:, 0]), q[:, 1]) + bosse(q) + .045 + .05 * q[:, 0], q[:, 1]], 1)
def veines(q, o, angles, l=.007):
    """Nervures en éventail depuis l'attache."""
    d = q[:, :2] - A(*o); r = np.linalg.norm(d, axis=1); a = np.degrees(np.arctan2(d[:, 1], d[:, 0])); return np.max([ss(l * 1.6, l * .7, np.abs(np.radians(a - x - 7 * np.sin(r * 4)) * r)) for x in angles], 0) * ss(.06, .14, r)
AF, AH = (6, 17, 28, 38), (-62, -47, -30, -13, 1); OF, OH = (.665, 1.375, .098), (.470, .800, .088)
def ocelle(q, o):
    """Rend (r normalisé, croissant clair)."""
    d = np.hypot(q[:, 0] - o[0], (q[:, 1] - o[1]) * 1.08) / o[2]; c = np.hypot(q[:, 0] - o[0] - .030, q[:, 1] - o[1] - .030) / o[2]; return d, (d < .74) * ss(.60, .68, c)
def p_aile(o, orig, angs, costa):
    def f(p, n, L, q):
        r = np.hypot(q[:, 0] - orig[0], q[:, 1] - orig[1]); c = mel(L["aile2"], L["aile"], ss(.05, .45, r)); c = mel(c, L["marge"], ss(.085, .015, q[:, 2]) * .85 * ss(.15, .35, r)); c = mel(c, L["aile"] * 1.05, ss(.012, .004, np.abs(q[:, 2] - .12)) * .0); c = mel(c, L["aile2"], ss(.016, .006, np.abs(q[:, 2] - .115 - .012 * np.sin(q[:, 0] * 40 + q[:, 1] * 30))) * ss(.3, .4, r) * .75)
        c = mel(c, mel(L["aile2"], L["marge"], .35), veines(q, orig, angs) * .8); c = mel(c, L["costa"], costa(q)); d, k = ocelle(q, o); c = mel(c, L["marge"], ss(1.42, 1.30, d) * .55); c = mel(c, L["oc"], ss(1.06, .98, d)); c = mel(c, L["oc2"], ss(.80, .72, d)); c = mel(c, L["oc"], ss(.44, .38, d)); return np.clip(mel(c, L["oc3"], k), 0, 1)
    return f
def l_aile(o, orig, angs, costa):
    def f(p, n, L, q): r = np.hypot(q[:, 0] - orig[0], q[:, 1] - orig[1]); d, k = ocelle(q, o); return np.max([ss(.80, .72, d) * ss(.38, .46, d) * .95, k * .95, ss(.060, .010, q[:, 2]) * ss(.2, .5, r) * .55 * (1 - costa(q)), veines(q, orig, angs) * .28, np.full(len(p), .10)], 0)
    return f
BC = FW[:22]; cos_ = lambda q: ss(.040, .024, dist_bord_ouvert(BC, q[:, :2])); rien = lambda q: 0 * q[:, 0]
def dist_bord_ouvert(C, X):
    d = np.full(len(X), 9.0)
    for a, b in zip(C[:-1], C[1:]): v = b - a; t = np.clip((X - a) @ v / max(v @ v, 1e-12), 0, 1); d = np.minimum(d, np.linalg.norm(X - a - t[:, None] * v, axis=1))
    return d
P_av = lambda V: (lambda t: [("torse", ss(.09, .05, V[:, 0])), ("aile_{c}", ss(.05, .09, V[:, 0]) * (1 - t)), ("aile_bout_{c}", ss(.05, .09, V[:, 0]) * t)])(ss(.30, .62, V[:, 0])); P_ar = lambda V: [("torse", ss(.09, .05, V[:, 0])), ("aile_bas_{c}", ss(.05, .09, V[:, 0]))]
P.piece2("aile_h", voile(FW, pf, ep=.008, bord=.05, pas=.088, pas_bord=.075, arete=lambda q: .012 * ss(.035, .015, dist_bord_ouvert(BC, q[:, :2]))), P_av, p_aile(OF, (.02, 1.0), AF, cos_), lumi=l_aile(OF, (.02, 1.0), AF, cos_), occ=.45, dens=1.05, mat=.3)
P.piece2("aile_b", voile(HW, ph_, ep=.007, bord=.05, pas=.085, pas_bord=.070), P_ar, p_aile(OH, (.02, .93), AH, rien), lumi=l_aile(OH, (.02, .93), AH, rien), occ=.45, dens=1.05, mat=.3)
# --- sceptre
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z))
P.piece("hampe", tour([(0, -.56), (.012, -.55), (.030, -.50), (.036, -.47), (.018, -.43), (.016, -.10), (.022, -.09), (.022, .09), (.016, .10), (.015, .50), (.030, .52), (.034, .545), (.018, .575), (.022, .60), (0, .61)], 9, O), "arme", lambda p, n, L: mel(L["or_"], L["gant"], ss(.10, .095, np.abs((p - O)[:, 2]))), mat=1.0)
OL = O + A(0, 0, .775); P.piece("croissant_s", croissant(tuple(OL), .185, .15, .050, .024, ouvert=30, pas=.045), "arme", lambda p, n, L, q: mel(L["or_"], L["lum"], ss(.0, .035, q[:, 2]) * .8), lumi=lambda p, n, L, q: ss(.005, .035, q[:, 2]) * .75, mat=1.0, occ=.4)
P.piece("orbe", bille(OL + A(0, 0, .045), .088, 16, 11), "arme", lambda p, n, L: (lambda c: mel(c, L["lum"] * .82, ss(.35, .6, bruit(p, 34, 12)) * .5))(mel(np.clip(L["lum"] * 1.05, 0, 1), np.clip(L["lum"] * 1.25 + .2, 0, 1), ss(-.4, .9, n[:, 2] - n[:, 1] * .4))), lumi=.95, mat=1, occ=.05)
for m_ in (1, -1): P.piece("ailette", feuille(X(.012 * m_, 0, .535), (m_, 0, .55), (0, -1, 0), .13, .95, pas=.34, courbe_=.0), "arme", lambda p, n, L, q: mel(L["aile"], L["lum2"], ss(.12, .03, q[:, 2])), lumi=lambda p, n, L, q: ss(.12, .03, q[:, 2]) * .6)
P.ressorts = ["oreille_g", "oreille_d", "extra_1", "extra_2", "aile_bout_g", "aile_bout_d", "aile_bas_g", "aile_bas_d"]

an = AnimL(P, dict(main_d=(-.38, -.18, .82), main_g=(.36, -.16, .80), poing_g=(-24, 0, 14), arme=(8, 0, 6), torse=(-3, 0, -6), tete=(-6, 0, 6), pied_g=(.01, -.05, 0, 0, 8), pied_d=(-.01, .03, 0, 0, 10), aile=(0, 0, 6), aile_bas=(0, 0, 4)), coude=(.8, .45, -.55))
def vole(f, a, dec=0.0, b=1.0): return {"aile": lambda t: A(0, -4 * np.sin(PI2 * (t * f - dec)), a * np.sin(PI2 * (t * f - dec))), "aile_bout": lambda t: A(0, 0, a * .8 * np.sin(PI2 * (t * f - dec - .16))), "aile_bas": lambda t: A(0, 0, a * .75 * b * np.sin(PI2 * (t * f - dec - .12)))}
TC = .46; an.course(T=TC, foulee=.60, appui=.32, haut=.15, rebond=.045, penche=10, roulis=4, lacet=10, bassin=-.045, plus={**vole(2 / TC, 13), "aile": lambda t: A(0, -4 * np.sin(PI2 * t / (TC / 2)), 16 + 13 * np.sin(PI2 * t / (TC / 2))), "aile_bas": lambda t: A(0, 0, 18 + 10 * np.sin(PI2 * (t / (TC / 2) - .12))), "arme": som(lambda t: A(14, 0, 0), onde((3, 0, 3), TC / 2)), "main_g": lambda t: A(.05, .11 * np.sin(PI2 * t / TC + .6), .02), "extra_1": lambda t: A(-22 + 8 * np.sin(PI2 * t / (TC / 2)), 0, 9 * np.sin(PI2 * t / TC)), "extra_2": lambda t: A(-14 + 11 * np.sin(PI2 * t / (TC / 2) - 1), 0, 11 * np.sin(PI2 * t / TC - 1))})
# tir : le sceptre décrit un arc et s'arrête net, les deux orbes partent
an.clip("tir", .54, {"main_d": som(cles((0, (-.08, .06, .16)), (.03, (-.10, .05, .19)), (.075, (.20, -.24, .10)), (.24, (.21, -.21, .09)), (.54, (0, 0, 0))), ressort(.08, (.0, .03, .01), 5, 8)), "arme": som(cles((0, (-8, -26, 0)), (.03, (-10, -32, 0)), (.075, (54, 10, -10)), (.26, (50, 12, -10)), (.54, (0, 0, 0))), ressort(.08, (-6, 5, 0), 5, 8)), "torse": cles((0, (-6, 0, -16)), (.03, (-7, 0, -19)), (.085, (10, 0, 17)), (.26, (7, 0, 14)), (.54, (0, 0, 0))), "tete": cles((0, (2, 0, 10)), (.03, (3, 0, 13)), (.09, (-6, 4, -12)), (.26, (-4, 4, -10)), (.54, (0, 0, 0))), "main_g": cles((0, (0, -.05, .05)), (.09, (.12, .14, .16)), (.28, (.10, .10, .13)), (.54, (0, 0, 0))), "poing_g": cles((0, (0, 0, 0)), (.1, (-20, 0, 24)), (.54, (0, 0, 0))),
    "aile": cles((0, (0, 0, 20)), (.09, (0, -10, -26)), (.26, (0, -6, -14)), (.54, (0, 0, 0))), "aile_bout": cles((0, (0, 0, 12)), (.12, (0, 0, -20)), (.30, (0, 0, -6)), (.54, (0, 0, 0))), "aile_bas": cles((0, (0, 0, 14)), (.11, (0, 0, -20)), (.28, (0, 0, -8)), (.54, (0, 0, 0))), "oreille": ressort(.07, (22, 0, 0), 4, 6), "extra_1": ressort(.07, (-16, 0, 0), 4, 6), "sourcil": cles((0, (-.004, 9, 0)), (.26, (-.004, 9, 0)), (.54, (0, 0, 0)))})
# Éclipse : elle s'élève, ailes ouvertes, sceptre au zénith, puis abat la nuit
an.clip("super", 1.0, {"racine": cles((0, (0,) * 6), (.12, (0,) * 6), (.30, (0, 0, .30, 0, 0, 0)), (.42, (0, 0, .33, 0, 0, 0)), (.60, (0, 0, .24, 0, 0, 0)), (.80, (0,) * 6), (1.0, (0,) * 6)), "bassin": cles((0, (0,) * 6), (.12, (0, .02, -.10, 11, 0, 0)), (.30, (0, 0, .02, -6, 0, 0)), (.78, (0, 0, .0, 0, 0, 0)), (.86, (0, .01, -.05, 6, 0, 0)), (1.0, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.12, (13, 0, 0)), (.32, (-14, 0, 0)), (.42, (7, 0, 0)), (.60, (4, 0, 0)), (1.0, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.12, (10, 0, 0)), (.32, (-18, 0, 0)), (.44, (4, 0, 0)), (.62, (0, 0, 0)), (1.0, (0, 0, 0))),
    "main_d": cles((0, (0, 0, 0)), (.12, (.06, .02, -.08)), (.31, (.16, -.06, .52)), (.42, (.18, -.12, .30)), (.62, (.16, -.10, .26)), (1.0, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.12, (14, 0, 0)), (.31, (-14, 0, 0)), (.42, (6, 0, 0)), (.62, (4, 0, 0)), (1.0, (0, 0, 0))), "main_g": cles((0, (0, 0, 0)), (.12, (-.08, -.02, -.12)), (.31, (.06, .04, .44)), (.42, (.12, -.04, .10)), (.62, (.11, -.03, .10)), (1.0, (0, 0, 0))), "poing_g": cles((0, (0, 0, 0)), (.31, (-40, 0, 20)), (.42, (10, 0, 30)), (.62, (10, 0, 30)), (1.0, (0, 0, 0))),
    "pied_g": cles((0, (0,) * 5), (.14, (0, 0, 0, 14, 0)), (.30, (.0, .02, .02, 56, 0)), (.62, (.0, .02, .02, 56, 0)), (.80, (0, 0, 0, 0, 0)), (1.0, (0,) * 5)), "pied_d": cles((0, (0,) * 5), (.14, (0, 0, 0, 14, 0)), (.30, (.02, .03, .12, 60, 0)), (.62, (.02, .03, .11, 60, 0)), (.80, (0, 0, 0, 0, 0)), (1.0, (0,) * 5)),
    "aile": cles((0, (0, 0, 0)), (.12, (0, 14, 44)), (.30, (0, -16, -20)), (.36, (0, -18, -22)), (.43, (0, 6, -34)), (.62, (0, 0, -24)), (1.0, (0, 0, 0))), "aile_bout": cles((0, (0, 0, 0)), (.14, (0, 0, 26)), (.32, (0, -8, -14)), (.45, (0, 0, -26)), (.64, (0, 0, -10)), (1.0, (0, 0, 0))), "aile_bas": cles((0, (0, 0, 0)), (.13, (0, 0, 34)), (.32, (0, 14, -14)), (.45, (0, 0, -24)), (.64, (0, 0, -10)), (1.0, (0, 0, 0))), "paupiere": cles((0, (0, 0)), (.14, (.7, .7)), (.28, (.8, .8)), (.40, (0, 0)), (1.0, (0, 0))), "sourcil": cles((0, (0, 0, 0)), (.3, (.012, 0, 0)), (.42, (-.008, 12, 0)), (.62, (-.008, 12, 0)), (1.0, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.14, (-16, 0, 0)), (.32, (20, 0, 0)), (.45, (-22, 0, 0)), (1.0, (0, 0, 0))), "extra_1": cles((0, (0, 0, 0)), (.30, (20, 0, 0)), (.45, (-26, 0, 0)), (.82, (-30, 0, 0)), (1.0, (0, 0, 0))), "extra_2": cles((0, (0, 0, 0)), (.32, (22, 0, 0)), (.50, (-20, 0, 0)), (.86, (-26, 0, 0)), (1.0, (0, 0, 0)))})
bv = lambda t: ss(.2, .3, t) * ss(1.05, .9, t)
gestes_base(an, .75, attente=3.2, leve=(-.32, -.10, 1.34), joie=1.15, plus={"attente": {"aile": lambda t: A(0, 0, 11 * np.sin(PI2 * t / 1.6)), "aile_bout": lambda t: A(0, 0, 9 * np.sin(PI2 * (t / 1.6 - .16))), "aile_bas": lambda t: A(0, 0, 9 * np.sin(PI2 * (t / 1.6 - .12))), "main_g": lambda t: A(0, 0, .02 * np.sin(PI2 * t / 1.6)), "poing_g": onde((6, 0, 4), 1.6, .3)}, "victoire": {"=arme": A(-4, 0, 8), "aile": lambda t: A(0, 0, 34 * np.sin(PI2 * t / (1.45 / 5)) * bv(t)), "aile_bout": lambda t: A(0, 0, 26 * np.sin(PI2 * (t / (1.45 / 5) - .16)) * bv(t)), "aile_bas": lambda t: A(0, 0, 26 * np.sin(PI2 * (t / (1.45 / 5) - .12)) * bv(t))}, "ko": {"aile": cles((0, (0, 0, 0)), (.3, (0, 0, -40)), (.6, (0, 0, -52)), (1.0, (0, 0, -46))), "aile_bas": cles((0, (0, 0, 0)), (.4, (0, 0, -36)), (1.0, (0, 0, -48)))}, "defaite": {"=arme": A(24, 0, 10), "aile": A(0, 22, 34), "aile_bas": A(0, 6, 30), "aile_bout": A(0, 10, 14)}, "touche": {"aile": ressort(0, (0, 0, -30), 5, 7), "aile_bas": ressort(.02, (0, 0, -24), 5, 7)}, "apparition": {"aile": cles((0, (0, 0, 56)), (.2, (0, 0, 50)), (.33, (0, -8, -30)), (.55, (0, 0, 8)), (.8, (0, 0, 0))), "aile_bas": cles((0, (0, 0, 50)), (.22, (0, 0, 44)), (.36, (0, 0, -24)), (.8, (0, 0, 0)))},
    "menu": {"aile": lambda t: A(0, 0, 13 * np.sin(PI2 * t / 2.1)), "aile_bout": lambda t: A(0, 0, 10 * np.sin(PI2 * (t / 2.1 - .16))), "aile_bas": lambda t: A(0, 0, 10 * np.sin(PI2 * (t / 2.1 - .12))), "main_g": cles((0, (0, 0, 0)), (1.2, (0, 0, 0)), (1.7, (-.14, -.12, .32)), (2.1, (-.12, -.14, .36)), (2.6, (.04, -.10, .16)), (3.2, (0, 0, 0)), (4.2, (0, 0, 0))), "poing_g": cles((0, (0, 0, 0)), (1.2, (0, 0, 0)), (1.7, (-50, 0, 0)), (2.1, (-60, 0, 0)), (2.6, (20, 0, 30)), (3.2, (0, 0, 0)), (4.2, (0, 0, 0)))}})
# émote « la valse des phalènes » : deux balancés, une pirouette ailes ouvertes, une révérence
Te = 2.4; s_ = lambda k, d=0.0: (lambda t: np.sin(PI2 * (k * t / Te - d))); pir = cles((0, 0), (.78, 0), (.92, 1), (1.42, 1), (1.58, 0), (Te, 0)); rev = cles((0, 0), (1.56, 0), (1.80, 1), (2.06, 1), (2.32, 0), (Te, 0)); p_ = lambda t: float(pir(t)[0]); r_ = lambda t: float(rev(t)[0]); b_ = lambda t: 1 - p_(t) - r_(t)
bal = lambda t: np.sin(PI2 * t / .8) * (t < .8)
an.clip("emote", Te, {"racine": cles((0, (0,) * 6), (.72, (0, 0, 0, 0, 0, -20)), (.90, (0, 0, .10, 0, 0, 50)), (1.16, (0, 0, .20, 0, 0, 206)), (1.42, (0, 0, .06, 0, 0, 344)), (1.54, (0, 0, 0, 0, 0, 362)), (Te, (0, 0, 0, 0, 0, 360))), "bassin": lambda t: A(.07 * bal(t), 0, -.02 - .025 * abs(bal(t)) - .11 * r_(t), 4 * r_(t), 8 * bal(t), 10 * bal(t)), "torse": lambda t: A(-6 + 26 * r_(t), -10 * bal(t), -12 * bal(t)), "tete": lambda t: A(-2 + 12 * r_(t) - 6 * p_(t), 13 * bal(t), 8 * bal(t)),
    "main_d": lambda t: A(-.04 * bal(t), -.02, .06 + .07 * bal(t)) * (1 - p_(t) - r_(t)) + A(-.02, -.02, .46) * p_(t) + A(-.14, .10, .06) * r_(t), "arme": lambda t: A(0, -12 * bal(t), 0) + A(-8, 0, 0) * p_(t) + A(-6, -34, 0) * r_(t), "main_g": lambda t: A(.05 - .05 * bal(t), -.02, .14 - .10 * bal(t)) * b_(t) + A(.12, .02, .30) * p_(t) + A(-.20, -.14, .02) * r_(t), "poing_g": lambda t: A(-20 * bal(t), 0, 14) * (1 - r_(t)) + A(30, 0, -20) * r_(t),
    "pied_g": lambda t: A(.02 + .05 * bal(t), 0, .05 * max(0, bal(t)), 26 * max(0, bal(t)), 0) + A(0, 0, .02, 56, 0) * p_(t) + A(-.05, -.10, 0, 0, 14) * r_(t), "pied_d": lambda t: A(-.02 + .05 * bal(t), 0, .05 * max(0, -bal(t)), 26 * max(0, -bal(t)), 0) + A(.02, .05, .16, 62, 0) * p_(t) + A(.04, .16, 0, 34, 6) * r_(t),
    "aile": lambda t: A(0, 0, 12 * np.sin(PI2 * t / .4)) * b_(t) + A(0, -14, -18 + 6 * np.sin(PI2 * t / .2)) * p_(t) + A(0, 6, 44) * r_(t), "aile_bout": lambda t: A(0, 0, 10 * np.sin(PI2 * (t / .4 - .16))) * b_(t) + A(0, 0, -10) * p_(t) + A(0, 0, 22) * r_(t), "aile_bas": lambda t: A(0, 0, 10 * np.sin(PI2 * (t / .4 - .12))) * b_(t) + A(0, 10, -14) * p_(t) + A(0, 0, 36) * r_(t), "paupiere": lambda t: A(.15, .15) + A(.6, .6) * p_(t) + A(.65, .65) * r_(t), "sourcil": lambda t: A(.010 + .008 * abs(bal(t)), 0, 0), "oreille": lambda t: A(-14 * p_(t) + 20 * r_(t), 0, 8 * bal(t)), "extra_1": lambda t: A(-26 * p_(t) - 10 * r_(t), 0, -14 * bal(t)), "extra_2": lambda t: A(-22 * p_(t), 0, -14 * bal(t)), "*etire": cles((0, 1), (.74, .97), (.95, 1.05), (1.4, 1.02), (1.56, .95), (1.7, 1), (Te, 1))}, True)
hal = [("arme", OL + A(0, 0, .045), .34, 0), ("tete", CR + A(0, 0, .03), .26, 0)]
for c, m in (("g", 1), ("d", -1)): a, b, d = (f(A([x, z]))[0] for f, x, z in ((pf, OF[0], OF[1]), (ph_, OH[0], OH[1]), (ph_, .75, .19))); hal += [(o, (m * x[0], x[1] - .03, x[2]), r, k) for o, x, r, k in (("aile_bout_" + c, a, .21, 0), ("aile_bas_" + c, b, .19, 0), ("aile_bas_" + c, d, .15, 1))]
if __name__ == "__main__": livrer_l(P, an, halos=hal, couleurs=[["fff0a0", "80f0c0"], ["ff8a30", "ff4a3a"], ["ff80c0", "ffe060"]], force=.9, rythme=1.5)
