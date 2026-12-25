"""Zigzag, lièvre coursier : immenses jambes, oreilles d'un mètre nouées en arrière, casquette et veste de facteur,
sacoche pleine de lettres, guêtres boutonnées, foulard rayé qui file derrière lui."""
from atelier_c import *
FIN[0] = .56
P = PersoC("zigzag", 1.88)
squelette(P, bassin=.72, torse=.83, cou=1.13, sommet=1.62, epaule=(.172, .01, 1.03), coude=(.305, .045, .875), poignet=(.40, -.02, .74), main=.15, hanche=(.105, .0, .695), genou=(.120, -.065, .40), cheville=(.125, .055, .095), pointe=.27,
    oeil=(.118, -.190, 1.425), sourcil=(.12, -.29, 1.56), machoire=((0, -.14, 1.235), (0, -.32, 1.20)), arme=None, canon=(0, -.46, .74),
    extra_1=("tete", (0, .10, 1.58), (0, .56, 1.86)), extra_2=("extra_1", (0, .57, 1.85), (0, .86, 1.45)))
P.ose("queue_1", (0, .12, .73), (0, .27, .78), "bassin")
P.ose("aile_bas_g", (.13, .06, 1.02), (.245, .13, .70), "torse"); P.ose("aile_g", (.03, .14, 1.13), (.09, .36, 1.09), "torse"); P.ose("aile_bout_g", (.09, .36, 1.09), (.14, .66, .94), "aile_g")
P.palettes = [   # facteur du matin ; grand prix ; lièvre de lune
    dict(poil=hexa("d79a55"), poil2=hexa("94592f"), fonce=hexa("4a2a1c"), creme=hexa("fff0d6"), nez=hexa("e87a78"), rose=hexa("f2a390"), iris=hexa("4fae3c"), blanc=hexa("fffdf6"), cil=hexa("3a2016"), langue=hexa("e8606a"), veste=hexa("2c5fc0"), veste2=hexa("173577"), lis=hexa("e8432f"), or_=hexa("ffca48"), foul=hexa("e8432f"), foul2=hexa("fff2d8"), sac=hexa("b86a34"), sac2=hexa("6e3a20"), pap=hexa("fff6e2"), cire=hexa("d8303a"), guet=hexa("f0dfbd"), guet2=hexa("b89a70"), pied=hexa("b9783f"), motif=0),
    dict(poil=hexa("f6f3ee"), poil2=hexa("c3bdc9"), fonce=hexa("23222e"), creme=hexa("ffffff"), nez=hexa("2b2834"), rose=hexa("f5b3b8"), iris=hexa("e02f3a"), blanc=hexa("fffdf6"), cil=hexa("1d1c26"), langue=hexa("f07a88"), veste=hexa("e5262e"), veste2=hexa("8a1022"), lis=hexa("fff6ea"), or_=hexa("e6ecf4"), foul=hexa("1e1d28"), foul2=hexa("fffdf8"), sac=hexa("2a2936"), sac2=hexa("121119"), pap=hexa("ffd83a"), cire=hexa("e5262e"), guet=hexa("2a2936"), guet2=hexa("e5262e"), pied=hexa("dcd6dc"), motif=1),
    dict(poil=hexa("3d3f94"), poil2=hexa("20215c"), fonce=hexa("12123c"), creme=hexa("b9b6f2"), nez=hexa("ffd877"), rose=hexa("8f7fe0"), iris=hexa("ffc23a"), blanc=hexa("f8f7ff"), cil=hexa("0f0f30"), langue=hexa("d86a9a"), veste=hexa("e6e3f5"), veste2=hexa("9a93cf"), lis=hexa("ffd45a"), or_=hexa("ffdc6a"), foul=hexa("7a3fb8"), foul2=hexa("ffd45a"), sac=hexa("5b3a9c"), sac2=hexa("2c1c5e"), pap=hexa("bff6ff"), cire=hexa("ffd45a"), guet=hexa("8d86d8"), guet2=hexa("4a4396"), pied=hexa("2a2b72"), motif=2)]
def pelage(p, n, L, c, e=34, k=1.0):
    m = poils(p, n, e); c = mel(c, L["poil2"], ss(.15, .9, m) * .34 * k); c = mel(c, np.minimum(c * 1.18 + .03, 1), ss(-.2, -.9, m) * .28)
    if L["motif"] == 2: c = mel(c, L["or_"], etoiles_sur(p, n, 12) * .95)
    return c
# ---------------------------------------------------------------- tête : museau de lièvre, sourire en coin
sc = (.118, -.190, 1.425); r_o = .110; T0 = A(0, .01, 1.40)
crane = U(.07, ell((0, .01, 1.41), (.238, .245, .235)), miroir(ell((.125, -.10, 1.30), (.125, .135, .110))))
museau = U(.045, ell((0, -.235, 1.310), (.098, .130, .082)), miroir(ell((.050, -.315, 1.285), (.062, .062, .055))))
joues = miroir(U(.03, ell((.165, -.055, 1.275), (.110, .115, .095)), courbe([(.18, .0, 1.25), (.235, .05, 1.185), (.255, .12, 1.150)], [.075, .048, .008])))
nuque = U(.02, *[courbe([a, tuple(A(*a) + A(*d) * .55 + A(0, .012, .01)), tuple(A(*a) + A(*d))], [.065, .044, .007]) for a, d in (((0, .19, 1.28), (.02, .14, -.09)), ((.10, .17, 1.27), (.08, .13, -.09)), ((-.10, .17, 1.27), (-.08, .12, -.10)))])
bouche_ = courbe([(-.120, -.215, 1.285), (-.075, -.325, 1.240), (0, -.372, 1.246), (.080, -.325, 1.236), (.145, -.200, 1.305)], [.004, .010, .010, .012, .005]); fente_ = cone((0, -.385, 1.246), (0, -.385, 1.315), .008, .006)
cavite = ell((0, -.235, 1.222), (.070, .11, .030))
tete = S(.014, S(.03, U(.04, U(.04, crane, museau), joues, nuque), miroir(ell(sc, (.105, .112, .118)))), bouche_, fente_, cavite)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n); c = mel(L["poil"], L["poil2"], ss(1.50, 1.66, z + .03 * m) * .5 + ss(.08, .26, y) * .45); c = pelage(p, n, L, c)
    c = mel(c, L["creme"], ss(1.0, .84, np.hypot(x / .150, (z - 1.290) / .092) + .04 * m) * ss(-.10, -.20, y)); c = mel(c, L["creme"], ss(1.245, 1.205, z + .02 * m) * ss(.06, -.02, y)); c = mel(c, L["creme"], (1 - ss(.150, .185, np.linalg.norm(np.stack([x - .118, y + .16, z - 1.430], 1), axis=1) + .008 * m)) * .9)
    c = mel(c, L["poil2"], ss(.034, .012, x) * ss(1.37, 1.43, z) * (y < 0) * .65); c = mel(c, L["rose"], ss(.08, .02, np.hypot(x - .205, (z - 1.315) * 1.2)) * (y < 0) * .55)
    for i in range(4): c = mel(c, L["fonce"], (1 - ss(.0045, .008, np.hypot(x - .062 - .022 * (i % 2) - .008 * i, z - 1.292 + .014 * (i - 1)))) * (y < -.25) * .85)
    if L["motif"] == 1: c = mel(c, L["fonce"], ss(.012, .004, np.abs(x - .205 - .10 * (1.44 - z)) - .016) * ss(1.30, 1.34, z) * ss(1.50, 1.46, z) * (y < .05) * .0 + (1 - ss(.108, .125, np.hypot(x - .122, z - 1.435))) * (y < -.03) * .85)
    if L["motif"] == 2: d = np.hypot(p[:, 0], z - 1.560); c = mel(c, L["or_"], ss(.040, .036, d) * ss(.030, .034, np.hypot(p[:, 0] - .018, z - 1.566)) * (y < 0))
    c = mel(c, L["cil"], ss(.004, -.004, np.minimum(bouche_(p), fente_(p))) * (y < -.17) * .9); return mel(c, L["langue"] * .35, ss(.008, .0, cavite(p)))
P.piece("tete", mailler(tete, (-.40, -.45, 1.10), (.40, .42, 1.70), 2500), "tete", p_tete)
P.piece("truffe", mailler(U(.014, ell((0, -.372, 1.345), (.040, .026, .022)), ell((0, -.380, 1.327), (.018, .020, .018))), (-.07, -.43, 1.28), (.07, -.32, 1.39), 150), "tete", "nez", mat=.9)
P.piece("dents", mailler(U(.003, *[boite((x, -.366, 1.206), (.0265, .012, .044), .010, rot(-8, 0, 0)) for x in (-.0275, .0275)]), (-.08, -.42, 1.12), (.08, -.31, 1.28), 170), "tete", "blanc", mat=.8, occ=.35)
mach = S(.008, U(.03, cone((0, -.13, 1.205), (0, -.285, 1.195), .072, .044), ell((0, -.15, 1.20), (.095, .08, .04))), ell((0, -.235, 1.234), (.058, .095, .026)))
P.piece("machoire", mailler(mach, (-.15, -.38, 1.10), (.15, -.0, 1.29), 260), "machoire", lambda p, n, L: mel(pelage(p, n, L, np.broadcast_to(L["creme"], p.shape), k=.3), mel(L["langue"], L["langue"] * .5, ss(-.23, -.15, p[:, 1])), ss(.25, .6, n[:, 2]) * (np.hypot(p[:, 0] / .062, (p[:, 1] + .235) / .096) < 1.02)))
yeux(P, sc, r_o, ouvert=46, penche=10, sx=.90, gros=.68, pup=.36, paup=lambda p, n, L: pelage(p, n, L, np.broadcast_to(L["poil"], p.shape)))
sourcil(P, [(.048, 1.535), (.120, 1.582), (.205, 1.570)], [.012, .022, .007], "fonce", sur=U(.02, tete, miroir(ell(sc, .117))), e=.010)
P.piece2("moustache", colle(*[tube([A(.085, -.325, z0), A(.15, -.335, z0 + dz * .6), A(.215, -.30, z0 + dz)], [.0045, .0036, .0015], 4, 2) for z0, dz in ((1.300, .035), (1.285, -.005), (1.270, -.045))]), "tete", lambda p, n, L, *r: mel(L["poil2"], L["creme"], ss(.10, .20, np.abs(p[:, 0]))), occ=.2)
# oreilles : deux longues feuilles souples rassemblées par un ruban
def lgo(p): return p
O1 = [(.095, .075, 1.575), (.175, .11, 1.745), (.215, .20, 1.905), (.180, .34, 1.985), (.090, .48, 1.930), (.030, .565, 1.845), (.075, .67, 1.735), (.150, .79, 1.560), (.200, .87, 1.370), (.225, .905, 1.235)]
R1 = [.062, .098, .118, .112, .078, .038, .080, .108, .086, .010]
ax_o = norm(A(.50, -.62, .42)); OP, OR = lisse_courbe(O1, R1, 5); T_ = np.gradient(OP, axis=0); AXI = np.cross(np.tile(norm(A(1, .22, .0)), (len(OP), 1)), T_); AXI /= np.linalg.norm(AXI, axis=1, keepdims=True)
def lame(ep, k, dec):
    """Feuille souple : chaque tronçon est écrasé selon sa propre normale."""
    def f(p):
        d = np.full(p.shape[:-1], 9.0)
        for i in range(len(OP) - 1):
            a, b = OP[i] + AXI[i] * dec * OR[i], OP[i + 1] + AXI[i + 1] * dec * OR[i + 1]; ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1); q = p - a - t[..., None] * ab; n = norm(AXI[i] + AXI[i + 1]); h = q @ n; r = (OR[i] + (OR[i + 1] - OR[i]) * t) * k; s_ = np.linalg.norm(q - h[..., None] * n, axis=-1); e = np.minimum(ep * r + .012, r); d = np.minimum(d, (np.hypot(s_ / r, h / e) - 1) * e)
        return d
    return f
ore, creux = lame(.22, 1.0, 0.0), lame(.26, .66, .20); oreille = S(.010, ore, creux)
def ym(y): return np.interp(y, [.08, .30, .56, .74, .92], [0, .28, .50, .74, 1.0])
def w_or(V):
    k = np.clip((V[:, 1] - .49) / .15, 0, 1); k = k * k * (3 - 2 * k); b = ss(.02, .14, V[:, 1] + (V[:, 2] - 1.58) * .5) if True else 0; return [("tete", (1 - k) * (1 - b)), ("extra_1", (1 - k) * b), ("extra_2", k)]
def p_ore(p, n, L):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1); t = ym(p[:, 1]); c = pelage(p, n, L, mel(L["poil"], L["poil2"], ss(.3, .8, t) * .5)); it = ss(.014, .004, creux(q)); c = mel(c, mel(L["rose"], L["rose"] * .72, ss(.2, .9, np.sin(t * 60) * .3 + ss(.5, 0, t))), it * ss(.86, .80, t)); return mel(c, L["fonce"], ss(.80, .86, t + .012 * poils(p, n)))
P.piece2("oreille", mailler(oreille, (-.02, -.06, 1.16), (.36, .99, 2.12), 1150), w_or, p_ore)
KN = A(0, .565, 1.845); kd = norm(A(0, .62, -.42)); P.piece("ruban", mailler(U(.010, tore(KN, .052, .026, tuple(kd)), *[courbe([KN + A(s * .03, .0, .05), KN + A(s * .11, .01, .105), KN + A(s * .165, .02, .06), KN + A(s * .06, .01, .04)], [.018, .026, .028, .014], ((0, 1, .3), .55)) for s in (-1, 1)], ell(KN + A(0, 0, .055), (.028, .026, .024))), KN - A(.22, .12, .12), KN + A(.22, .12, .17), 420), "extra_1", lambda p, n, L: mel(L["foul"], L["foul"] * .6, ss(.2, -.8, n[:, 2])), mat=.35)
# casquette de facteur, cor de poste en laiton
HC = A(0, -.045, 1.590); RH = rot(13, 0, -3); hq = lambda p: (p - HC) @ RH
cal = U(.02, cyl(HC, HC + RH @ A(0, .01, .095), .172, .03, .182), ell(HC + RH @ A(0, .0, .09), (.196, .200, .034), RH)); visi = I(.008, S(.006, ell(HC + RH @ A(0, -.10, -.012), (.180, .185, .050), RH), ell(HC + RH @ A(0, -.10, -.034), (.172, .178, .050), RH)), lambda p: hq(p)[..., 1] + .085)
def p_cal(p, n, L):
    q = hq(p); a = np.arctan2(q[:, 0], -q[:, 1]); c = mel(L["veste"], L["veste2"], ss(.06, -.0, q[:, 2]) * .5); c = mel(c, np.minimum(L["veste"] * 1.2 + .04, 1), ss(.5, 1, n[:, 2]) * .4); c = mel(c, L["veste2"], ss(.032, .028, q[:, 2]) * .85); c = mel(c, L["lis"], trait(q[:, 2] - .036, .007)); c = mel(c, L["or_"], trait(q[:, 2] - .010, .007) * (q[:, 1] < -.0))
    if L["motif"] == 1: k = (np.floor(a * 6 / np.pi * 1.5) + np.floor(q[:, 2] / .026)) % 2; c = mel(c, np.where(k[:, None] > 0, L["foul"], L["foul2"]), (q[:, 2] < .034) * 1.0); c = mel(c, L["lis"], (np.abs(q[:, 0]) < .035) * (q[:, 2] > .034))
    if L["motif"] == 2: c = mel(c, L["or_"], etoiles(q[:, 0] * 15 + 40, q[:, 1] * 15, 5) * (q[:, 2] > .05))
    return c
P.piece("casquette", mailler(cal, HC - A(.24, .25, .08), HC + A(.24, .25, .18), 560), "tete", p_cal, mat=.25)
P.piece("visiere", mailler(visi, HC - A(.22, .33, .12), HC + A(.22, .0, .06), 260), "tete", lambda p, n, L: mel(L["veste2"] * .7, L["or_"], ss(.93, .97, np.hypot(hq(p)[:, 0] / .180, (hq(p)[:, 1] + .10) / .185)) * .9), mat=.9)
bg = HC + RH @ A(0, -.190, .052); P.piece("insigne", mailler(U(.004, tore(bg, .024, .008, tuple(RH @ A(0, 1, 0))), cone(bg + A(.018, -.002, -.012), bg + A(.050, -.004, .010), .006, .016)), bg - .06, bg + .07, 200), "tete", "or_", mat=1.0, lum=.05)
# ---------------------------------------------------------------- corps fin, jambes de champion
ve, po = ((0, .005, .755), (.158, .138, .125)), ((0, .0, 1.0), (.168, .132, .135)); cuis = miroir(ell((.108, .010, .60), (.108, .128, .150), rot(8, 0, 0))); cp = corps(P, ve, po, bras=(.060, .052, .048), jambes=(.105, .072, .056), k=.05, plus=(cuis,))
E_, C_, M_ = (A(*P.J[k]) for k in ("epaule", "coude", "poignet")); ua = norm(M_ - C_); ub = norm(C_ - E_)
def reg_v(p): q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); x, y, z = q[..., 0], q[..., 1], q[..., 2]; b = x > .235; return np.maximum.reduce([np.where(b, -1, .735 + .05 * ss(.0, -.12, y) * ss(.10, .0, x) - z), (q - C_) @ ua - .115, np.where((y < 0) & (z > .98), .30 * (z - .98) + .004 - x, -1), z - 1.145])
def p_corps(p, n, L): x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["poil"], L["poil2"], ss(.0, .13, y) * .4 + ss(.30, .15, z) * .4); c = pelage(p, n, L, c); c = mel(c, L["creme"], ss(1.15, .75, np.hypot(x / .10, (z - .76) / .16) + .05 * poils(p, n)) * ss(.02, -.05, y)); return c
P.piece("corps", mailler(rentre(rentre(cp, reg_v, .02), lambda p: np.maximum(p[..., 2] - .330, .05 - p[..., 2]), .018), (-.48, -.24, .05), (.48, .24, 1.18), 1650), OS_CORPS, p_corps)
def p_veste(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; q = np.stack([x, y, z], 1); r = reg_v(p); av = (q - C_) @ ua; c = mel(L["veste"], L["veste2"], ss(.95, .74, z) * .5 * (x < .22) + ss(.2, .9, bruit(p, 24, 3)) * .18 + ss(.02, .13, y) * .2); man = x > .23
    c = mel(c, L["lis"], ss(-.020, -.013, r) * (~man)); c = mel(c, L["lis"], trait(x - .008, .006) * (y < 0) * (z < .985)); c = mel(c, L["fonce"] * .8, trait(x, .003) * (y < 0) * (z < .985)); c = mel(c, L["veste2"], trait(np.abs(p[:, 0]) - .105 - .02 * np.sin(z * 8), .004) * (y > 0)); c = mel(c, L["fil"] if "fil" in L else L["or_"], trait(av - .075, .006) * man); c = mel(c, L["lis"], ss(.082, .090, av) * man)
    po_ = np.maximum(np.abs(x - .085) - .034, np.abs(z - .850) - .030); c = mel(c, L["veste2"], trait(po_, .0035) * (y < 0)); c = mel(c, L["veste2"], ss(.0, -.003, np.maximum(np.abs(x - .085) - .036, np.abs(z - .872 + .3 * np.abs(x - .085)) - .012)) * (y < 0) * .7)
    if L["motif"] == 1: c = mel(c, L["lis"], ss(.010, .004, np.abs(x - .115) - .020) * (y > 0) * (z < 1.12)); X, Z = -p[:, 0], z - .955; s7 = np.maximum(ss(.010, .004, np.abs(Z - .055) - .012) * (np.abs(X) < .055), ss(.012, .006, np.abs(X - .035 - .42 * (Z - .055)) - .014) * (Z < .06) * (Z > -.075)); c = mel(mel(c, L["lis"], ss(.112, .106, np.hypot(X, Z + .005)) * (y > 0)), L["fonce"], s7 * (y > 0))
    if L["motif"] == 2: c = mel(c, L["veste2"], ss(.3, .8, np.sin(z * 55 + 2 * np.sin(p[:, 0] * 20))) * .3); d = np.hypot(p[:, 0], z - .95); c = mel(c, L["or_"], ss(.074, .069, d) * ss(.060, .065, np.hypot(p[:, 0] - .026, z - .962)) * (y > 0))
    return c
P.piece("veste", mailler(coquille(cp, .022, reg_v, .010), (-.42, -.22, .68), (.42, .22, 1.18), 1350), OS_CORPS, p_veste, mat=.22)
for z in (.80, .87, .94): 
    q = A(*face(cp, 0, z, .026)); P.piece("bouton", bille(q + A(0, 0, 0), (.015, .010, .015), 8, 5), ["bassin", "torse"], "or_", mat=1.0)
P.piece2("epaulette", mailler(I(.005, gonfle(ell(E_ + A(.0, 0, .022), (.080, .062, .050), rot(0, 26, 0)), .032), lambda p: .055 - (p - E_) @ norm(A(.45, 0, 1))), E_ - A(.13, .11, .06), E_ + A(.14, .11, .14), 170), (["torse", "bras_{c}"], .05), lambda p, n, L: mel(L["veste2"], L["or_"], ss(.030, .045, np.hypot((np.abs(p[:, 0]) - E_[0]) * .8, p[:, 1]) - .022)), mat=.6)
# foulard rayé : tour de cou, nœud, long pan qui flotte
def ray(s, L, pas=.075, plein=.5): return mel(L["foul"], L["foul2"], ss(-.08, .08, np.abs(((s / pas) % 1) * 2 - 1) - plein))
tfo = U(.016, tore((0, .0, 1.125), .120, .044, (0, -.20, 1), 1.1), tore((0, -.012, 1.082), .128, .036, (0, -.32, 1), 1.0), ell((.06, .125, 1.12), (.046, .040, .044)))
def p_foul(p, n, L):
    if L["motif"] == 1: k = (np.floor(ang(p) * 5.1) + np.floor((p[:, 2] + .2 * p[:, 1]) / .042)) % 2; return mel(L["foul"], L["foul2"], k)
    c = ray(ang(p) * .13 + p[:, 2] * .25, L); return mel(c, c * .72, ss(.2, .9, np.sin(p[:, 2] * 120 + 3 * ang(p))) * .35)
P.piece("foulard", mailler(tfo, (-.20, -.22, .99), (.20, .20, 1.21), 620), "torse", p_foul, mat=.1)
PF = np.array([(.06, .13, 1.12), (.085, .24, 1.125), (.10, .36, 1.09), (.13, .50, 1.05), (.145, .64, .95), (.165, .76, .90)]); PC = contour_lisse([(*q, ) for q in PF[:, 1:]], 6, False)
def pan_(k, l, dx):
    def f(u, v): s = v * (len(PF) - 1); i = min(int(s), len(PF) - 2); t = s - i; q0, q1, q2, q3 = PF[max(i - 1, 0)], PF[i], PF[i + 1], PF[min(i + 2, len(PF) - 1)]; q = .5 * (2 * q1 + (q2 - q0) * t + (2 * q0 - 5 * q1 + 4 * q2 - q3) * t * t + (3 * q1 - q0 - 3 * q2 + q3) * t ** 3); q = q * A(1, k, 1) + A(0, (1 - k) * .13, -(1 - k) * .16 * v); return q + A((u - .5) * l * (1 + .35 * v) + dx * v, 0, .018 * np.sin(u * 7 + v * 5) + .03 * (u - .5) * np.sin(v * 6))
    return f
def w_pan(V): k = ss(.16, .22, V[:, 1]); b = ss(.30, .46, V[:, 1]); return [("torse", 1 - k), ("aile_g", k * (1 - b)), ("aile_bout_g", k * b)]
def p_pan(p, n, L, *r): s = np.hypot(p[:, 1] - .13, (p[:, 2] - 1.12)); c = ray(s, L, .11) if L["motif"] != 1 else mel(L["foul"], L["foul2"], (np.floor(s / .045) + np.floor((p[:, 0] + .5) / .045)) % 2); return mel(c, c * .7, ss(.0, -.9, n[:, 2]) * .4)
P.piece("pan", colle(nappe(pan_(1.0, .13, .03), 5, 13, .016), nappe(pan_(.70, .11, -.10), 5, 10, .016)), w_pan, p_pan, mat=.1)
fr = [A(*pan_(1.0, .13, .03)(u, .995)) for u in np.linspace(.08, .92, 5)]; P.piece("franges", colle(*[tube([q, q + A(.005, .035, -.012), q + A(.0, .06, -.035)], [.010, .010, .005], 4, 2) for q in fr]), "aile_bout_g", "foul2")
# ---------------------------------------------------------------- sacoche de courrier
SC = A(.255, .085, .715); RS = rot(0, 9, -14); sq = lambda p: (p - SC) @ RS
sac = S(.010, U(.02, boite(SC, (.062, .150, .115), .040, RS), ell(SC + RS @ A(.016, 0, -.03), (.082, .165, .100), RS)), boite(SC + RS @ A(-.004, 0, .115), (.040, .125, .050), .02, RS))
def p_sac(p, n, L):
    q = sq(p); c = mel(L["sac"], L["sac2"], ss(.02, -.12, q[:, 2]) * .6 + usure(p, 18, 4) * .2); c = mel(c, L["sac2"] * .6, ss(.060, .085, q[:, 2]) * (np.abs(q[:, 0]) < .045)); e = np.maximum(np.abs(q[:, 1]) - .125, np.abs(q[:, 2]) - .085); c = mel(c, L["or_"], trait(e, .003) * tirets(q[:, 1] + q[:, 2], .022) * .8)
    if L["motif"] == 1: k = (np.floor(q[:, 1] / .045) + np.floor(q[:, 2] / .045)) % 2; c = mel(c, np.where(k[:, None] > 0, L["foul"], L["foul2"]), (np.abs(q[:, 2] + .06) < .035))
    return c
P.piece("sac", mailler(sac, SC - A(.15, .23, .18), SC + A(.15, .23, .18), 560), "aile_bas_g", p_sac, mat=.35)
rab = I(.008, S(.004, gonfle(sac, .014), gonfle(sac, .001)), lambda p: (lambda q: np.maximum.reduce([.022 - q[..., 0], np.abs(q[..., 1]) - .130, -.035 - .045 * np.cos(np.clip(q[..., 1] * 12, -1.5, 1.5)) - q[..., 2], q[..., 2] - .118]))(sq(p)))
P.piece("rabat", mailler(rab, SC - A(.14, .23, .14), SC + A(.18, .23, .18), 330), "aile_bas_g", lambda p, n, L: (lambda q: mel(mel(L["sac"] * 1.12, L["sac2"], usure(p, 20, 9) * .35), L["or_"], np.maximum(ss(.030, .026, np.hypot(q[:, 1], q[:, 2] + .030)), trait(np.abs(q[:, 1]) - .108, .003) * tirets(q[:, 2], .02))))(sq(p)), mat=.45)
def lettre(c, R, l, h, os_, nom="lettre"):
    c = A(*c)
    def peint(p, n, L):
        q = (p - c) @ R; x, z = q[:, 0], q[:, 2]; C = mel(L["pap"], L["pap"] * A(.86, .82, .80), ss(-.3, .8, -z / h) * .4); C = mel(C, L["pap"] * .55, trait(z - h * (.05 + .85 * np.abs(x) / l - .10 + .0), .0035) * (z > -h * .1) + trait(z + h * (1 - .9 * np.abs(np.abs(x) / l - 1)) * .9 + .0, .002) * 0); return mel(C, L["cire"], ss(.024, .020, np.hypot(x, z + h * .02) + .002 * np.sin(np.arctan2(z, x) * 7)))
    P.piece(nom, mailler(boite(c, (l, .008, h), .006, R), c - max(l, h) * 1.5, c + max(l, h) * 1.5, 60, pas=.006), os_, peint, mat=.1, dens=1.4)
for d, r in ((A(-.012, -.055, .135), (0, 4, 96)), (A(.004, .035, .150), (0, -9, 84)), (A(-.02, .085, .120), (0, 14, 90))): lettre(SC + RS @ d, RS @ rot(*r), .062, .048, "aile_bas_g")
nb = norm(A(.52, .0, .46)); tor = U(.05, ell(*ve), ell(*po), miroir(cone(E_ * A(.5, 1, 1), E_, .075, .068))); ban = I(.006, gonfle(tor, .034), lambda p: np.abs((p - A(.02, 0, .965)) @ nb) - .021)
P.piece("sangle", mailler(ban, (-.27, -.22, .68), (.27, .24, 1.16), 520), ["torse", "bassin"], lambda p, n, L: mel(mel(L["sac"], L["sac2"], .3), L["or_"], trait(np.abs((p - A(.02, 0, .965)) @ nb) - .013, .0025) * tirets(p[:, 2], .02) * .8), mat=.4)
bq = A(*face(tor, -.045, 1.02, .034)); P.piece("boucle", mailler(S(.003, boite(bq, (.032, .010, .030), .008, rot(0, 48, 0)), boite(bq, (.017, .03, .015), .004, rot(0, 48, 0))), bq - .06, bq + .06, 110), "torse", "or_", mat=1.0)
# ---------------------------------------------------------------- mains, pieds, guêtres
main_c(P, .100, 3, 580, peint=lambda p, n, L: pelage(p, n, L, mel(L["poil"], L["creme"], ss(-.3, .8, n[:, 2]) * .35)))
C = A(*P.J["cheville"]); G = A(*P.J["genou"])
fpi = I(.012, U(.022, ell((C[0] + .006, -.095, .050), (.072, .185, .052)), ell((C[0], C[1], .075), (.060, .070, .062)), *[ell((C[0] + .010 + x, -.255 + abs(x) * .5, .045), (.032, .055, .040)) for x in (-.044, .0, .044)]), plan((0, 0, .004), (0, 0, -1)))
P.piece2("pied", mailler(fpi, (.02, -.34, -.02), (.24, .16, .17), 520), "pied_{c}", lambda p, n, L: mel(pelage(p, n, L, mel(L["pied"], L["creme"], ss(-.14, -.24, p[:, 1]) * .8)), L["fonce"], trait(np.abs(cote(p, C)[:, 0] - .010) - .022, .005) * (p[:, 1] < -.225) * .8 + ss(.018, .008, p[:, 2])))
ax_g = norm(G - C); gue = U(.02, cone(C + ax_g * .235, C + ax_g * .03, .090, .072), ell((C[0] + .003, -.045, .068), (.088, .125, .070))); gue = I(.012, I(.012, I(.012, gue, plan(C + ax_g * .235, ax_g)), plan((0, 0, .034), (0, .25, -1))), plan((0, -.135, .06), (0, -1, -.5)))
def p_gue(p, n, L):
    q = cote(p, C); h = q @ ax_g; c = mel(L["guet"], L["guet2"], ss(.12, .0, h) * .45 + usure(p, 20, 6) * .18); c = mel(c, L["guet2"] * .7, ss(.012, .004, .235 - h) * .9); bl = np.abs(q[:, 1] + .010) ; e = (q[:, 0] > .02); c = mel(c, L["guet2"] * .65, trait(q[:, 1] + .016, .0035) * e)
    for i in range(5): c = mel(c, L["or_"], ss(.013, .010, np.hypot(q[:, 1] - .004, h - .025 - .044 * i)) * e)
    return mel(c, L["guet2"] * .7, trait(((h / .058) % 1) - .5, .05) * .0 + trait(p[:, 1] + .068, .004) * (p[:, 2] < .13) * .8)
P.piece2("guetre", mailler(gue, (.0, -.20, .0), (.26, .18, .40), 700, pas=.0085), (["jambe_{c}", "pied_{c}"], .045), p_gue, mat=.15)
P.piece("queue", mailler(U(.02, ell((0, .165, .755), (.070, .072, .070)), *[courbe([(x, .17, .76 + z), (x * 2.0, .235, .775 + z * 1.6), (x * 2.6, .265, .81 + z * 2.0)], [.045, .032, .006]) for x, z in ((0, .02), (.03, -.005), (-.03, -.005), (0, -.03))]), (-.14, .04, .62), (.14, .32, .90), 260), (["bassin", "queue_1"], .04), lambda p, n, L: mel(L["creme"], L["poil2"], ss(.12, .10, p[:, 1])))
# lettre recommandée, tenue de la main droite
MD = M_ * A(-1, 1, 1); ud = P.J["u"] * A(-1, 1, 1); lc = MD + ud * .105 + A(.0, -.125, .035); lettre(lc, rot(-52, 10, 14), .095, .070, "main_d", "pli")
P.ressorts = ["queue_1", "extra_1", "extra_2", "aile_bas_g", "aile_g", "aile_bout_g"]

P.etirer(.14, .64, .10); P.hauteur = 1.98
# ---------------------------------------------------------------- gestes
an = AnimC(P, dict(main_d=(-.33, -.15, 1.03), main_g=(.36, -.05, .90), torse=(5, 0, -8), tete=(-9, 0, 8), pied_g=(.02, -.09, 0, 0, 8), pied_d=(-.02, .09, 0, 0, 14), bassin=(0, 0, -.022, 0, 0, 0), paupiere=(.12, .12)), libres=["aile_bas_g", "aile_g", "aile_bout_g"],
    suit={"extra_1": {"oreille": .8}, "extra_2": {"oreille": 1.0}, "aile_g": {"queue": .45}, "aile_bout_g": {"queue": .5}}, coude=(.75, .75, -.45))
TC = .44; w2 = lambda t, d=0.0: np.sin(PI2 * (t / (TC / 2) - d)); w1 = lambda t, d=0.0: np.sin(PI2 * (t / TC - d))
an.course(T=TC, foulee=.74, appui=.33, haut=.27, rebond=.070, penche=20, roulis=5, lacet=15, bassin=-.085, bras=.24, plus={"main_g": lambda t: A(-.05, -.08, .06), "main_d": lambda t: A(.05, -.02, .02), "extra_1": lambda t: A(16 + 5 * w2(t, .3), 0, 5 * w1(t)), "extra_2": lambda t: A(22 + 12 * w2(t, .45), 0, 9 * w1(t, .1)), "aile_g": lambda t: A(16 + 8 * w2(t, .2), 0, 10 * w1(t, .1)), "aile_bout_g": lambda t: A(12 + 13 * w2(t, .4), 0, 14 * w1(t, .25)), "aile_bas_g": lambda t: A(-4 + 7 * w2(t, .3), 6 + 6 * w2(t, .2), 0)})
def deux(*k): return cles(*[(t, v) for t, v in k])
# Ruade : ramassé, il bondit et détend les deux pieds joints à 0,067 s, corps à plat, puis retombe
TT = .56
pg = [(0, (.0, .02, .10, 30, 0)), (.030, (-.02, -.06, .30, 6, 0)), (.067, (-.045, -.64, .66, -58, -4)), (.12, (-.045, -.70, .72, -66, -4)), (.18, (-.03, -.60, .60, -50, 0)), (.27, (.0, -.26, .26, -20, 4)), (.35, (.01, -.10, .02, 4, 6)), (.38, (.01, -.10, 0, 0, 6)), (TT, (0,) * 5)]
an.clip("tir", TT, {"ruade": cles((0, 0), (.02, 1), (.24, 1), (.34, 0), (TT, 0)), "racine": cles((0, (0, .05, .0, -4, 0, 0)), (.030, (0, .04, .10, -14, 0, 0)), (.067, (0, 0, .24, -34, 0, 0)), (.12, (0, -.02, .29, -40, 0, 0)), (.20, (0, 0, .22, -26, 0, 0)), (.35, (0, 0, 0, 0, 0, 0)), (TT, (0,) * 6)), "bassin": cles((0, (0, 0, -.15, 10, 0, 0)), (.030, (0, 0, -.05, 0, 0, 0)), (.067, (0, -.03, .02, -14, 0, 0)), (.14, (0, -.03, .02, -14, 0, 0)), (.30, (0, 0, -.02, 0, 0, 0)), (.40, (0, .02, -.13, 9, 0, 0)), (TT, (0,) * 6)),
    "pied_g": cles(*pg), "pied_d": cles(*[(t, A(*v) * A(-1, 1, 1, 1, 1) + A(0, .03, 0, 0, 0) * (0 if t in (0, TT) else 1)) for t, v in pg]), "torse": cles((0, (22, 0, 8)), (.030, (14, 0, 8)), (.067, (-8, 0, 8)), (.13, (-4, 0, 8)), (.24, (14, 0, 4)), (.40, (15, 0, 0)), (TT, (0, 0, 0))), "tete": cles((0, (-14, 0, -8)), (.067, (26, 0, -8)), (.13, (30, 0, -8)), (.26, (6, 0, -4)), (.40, (-10, 0, 0)), (TT, (0, 0, 0))),
    "main_g": cles((0, (-.06, -.18, .10)), (.030, (-.04, -.12, .12)), (.067, (.12, .16, .10)), (.13, (.16, .20, .16)), (.26, (.10, .02, .14)), (.40, (.02, -.06, -.06)), (TT, (0, 0, 0))), "main_d": cles((0, (.06, -.10, .06)), (.030, (.04, -.06, .10)), (.067, (-.12, .22, .02)), (.13, (-.16, .26, .10)), (.26, (-.08, .06, .10)), (.40, (-.02, -.04, -.06)), (TT, (0, 0, 0))),
    "extra_1": som(cles((0, (-14, 0, 0)), (.067, (-20, 0, 0)), (.16, (34, 0, 0)), (.30, (24, 0, 0)), (.42, (-14, 0, 0)), (TT, (0, 0, 0)))), "extra_2": cles((0, (-10, 0, 0)), (.08, (-30, 0, 0)), (.20, (44, 0, 0)), (.33, (30, 0, 0)), (.45, (-20, 0, 0)), (TT, (0, 0, 0))), "aile_g": cles((0, (0, 0, 0)), (.08, (-20, 0, 0)), (.18, (30, 0, 0)), (.40, (-14, 0, 0)), (TT, (0, 0, 0))), "aile_bout_g": cles((0, (0, 0, 0)), (.09, (-26, 0, 0)), (.22, (36, 0, 0)), (.44, (-16, 0, 0)), (TT, (0, 0, 0))), "aile_bas_g": cles((0, (0, 0, 0)), (.10, (18, 12, 0)), (.22, (30, 20, 0)), (.40, (-10, -4, 0)), (TT, (0, 0, 0))),
    "machoire": cles((0, 2), (.067, 24), (.16, 12), (.4, 2), (TT, 0)), "sourcil": cles((0, (-.008, 12, 0)), (.14, (-.010, 14, 0)), (.4, (0, 0, 0)), (TT, (0, 0, 0))), "paupiere": cles((0, (.3, .3)), (.067, (.05, .05)), (.38, (.0, .0)), (.43, (.35, .35)), (TT, (0, 0))), "*etire": cles((0, .92), (.067, 1.05), (.14, 1.02), (.33, 1.03), (.40, .90), (.49, 1.02), (TT, 1))})
# Express : départ de sprinteur, trois foulées éclair en zigzag (0,18 s, 0,40 s, 0,62 s), dérapage
SB = 1.0; zz = cles((.14, 0), (.18, 1), (.34, .8), (.41, -1), (.56, -.8), (.63, 1), (.74, .3), (.84, 0)); av = lambda t: float(ss(.10, .18, t) * ss(.80, .70, t))
def pas_(m):
    def f(t):
        k = av(t); u = (t - .15) / .22 + (0 if m > 0 else .5); u = u % 1; y = -.42 + .84 * ss(0, .45, u) if u < .45 else .42 - .84 * ss(.45, 1, u); z = 0 if u < .45 else .34 * np.sin(np.pi * (u - .45) / .55); r = 46 * ss(.18, .45, u) if u < .45 else 46 * (1 - ss(.5, .85, u)) - 14 * ss(.85, 1, u)
        d = cles((0, (0, 0, 0, 0, 0)), (.12, (.02, -.16, 0, 0, 0) if m > 0 else (-.02, .26, 0, 36, 0)), (.60, (.02, -.16, 0, 0, 0) if m > 0 else (-.02, .1, 0, 0, 0)), (.72, (.03, -.36, .05, -20, 4) if m > 0 else (-.05, .10, .0, 24, 16)), (.80, (.03, -.38, 0, -14, 4) if m > 0 else (-.05, .10, 0, 24, 16)), (.90, (.01, -.12, .04, 0, 0) if m > 0 else (-.02, .04, 0, 4, 0)), (SB, (0,) * 5))(t); return d * (1 - k) + A(.0, y, z, r, 0) * k
    return f
an.clip("super", SB, {"racine": lambda t: A(.10 * zz(t)[0], -.10 * av(t), .02 * av(t), 0, 0, 15 * zz(t)[0]), "bassin": som(lambda t: A(0, 0, 0, 14 * av(t), -13 * zz(t)[0], 0), cles((0, (0,) * 6), (.11, (0, .05, -.24, 26, 0, 0)), (.18, (0, 0, -.05, 12, 0, 0)), (.66, (0, 0, -.06, 12, 0, 0)), (.76, (0, .10, -.17, -14, 0, 0)), (.82, (0, .09, -.16, -12, 0, 0)), (.93, (0, 0, .01, 2, 0, 0)), (SB, (0,) * 6))), "torse": cles((0, (0, 0, 0)), (.11, (32, 0, 6)), (.20, (18, 0, 8)), (.41, (18, 0, -8)), (.63, (18, 0, 8)), (.76, (-12, 0, 8)), (.84, (-6, 0, 8)), (SB, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.11, (-34, 0, 0)), (.20, (-36, 0, -4)), (.63, (-36, 0, -4)), (.78, (6, 0, -8)), (.88, (-6, 0, -6)), (SB, (0, 0, 0))),
    "main_g": lambda t: cles((0, (0, 0, 0)), (.11, (-.10, -.16, -.12)), (.18, (0, .1, .06)), (.66, (0, .06, .06)), (.72, (.09, -.02, .12)), (.79, (.15, -.10, .14)), (.87, (.11, -.06, .09)), (SB, (0, 0, 0)))(t) + av(t) * A(-.05, .19 * np.sin(PI2 * (t - .15) / .22) + .02, .03), "main_d": lambda t: cles((0, (0, 0, 0)), (.11, (.06, -.12, -.22)), (.18, (0, .1, .0)), (.68, (0, .1, .0)), (.78, (-.16, -.02, .10)), (.86, (-.12, .0, .06)), (SB, (0, 0, 0)))(t) - av(t) * A(.05, .19 * np.sin(PI2 * (t - .15) / .22) + .10, -.02),
    "pied_g": pas_(1), "pied_d": pas_(-1), "extra_1": lambda t: A(26 * av(t), 0, -14 * zz(t - .05)[0]) + cles((0, (0, 0, 0)), (.72, (0, 0, 0)), (.80, (-42, 0, 0)), (.90, (12, 0, 0)), (SB, (0, 0, 0)))(t), "extra_2": lambda t: A(34 * av(t) + 8 * np.sin(t * 60) * av(t), 0, -24 * zz(t - .08)[0]) + cles((0, (0, 0, 0)), (.74, (0, 0, 0)), (.84, (-56, 0, 0)), (.94, (16, 0, 0)), (SB, (0, 0, 0)))(t), "aile_g": lambda t: A(30 * av(t), 0, -20 * zz(t - .06)[0]), "aile_bout_g": lambda t: A(26 * av(t) + 12 * np.sin(t * 60 + 1) * av(t), 0, -26 * zz(t - .10)[0]), "aile_bas_g": lambda t: A(14 * av(t), 12 * av(t) - 8 * zz(t - .05)[0], 0),
    "machoire": cles((0, 0), (.11, 3), (.18, 20), (.66, 20), (.78, 12), (SB, 0)), "sourcil": cles((0, (0, 0, 0)), (.12, (-.010, 14, 0)), (.68, (-.010, 14, 0)), (.80, (.012, -6, 0)), (SB, (0, 0, 0))), "paupiere": cles((0, (0, 0)), (.12, (.3, .3)), (.66, (.2, .2)), (.78, (0, 0)), (SB, (0, 0))), "*etire": cles((0, 1), (.11, .90), (.18, 1.05), (.66, 1.02), (.77, .94), (.88, 1.02), (SB, 1))})
# Émote « la course sur place » : genou haut, le pied d'appui recule en glissant, coudes qui pompent
TE = 2.0; bt = lambda t, d=0.0: np.cos(PI2 * 4 * (t / TE - d)); s2 = lambda t, d=0.0: np.sin(PI2 * 2 * (t / TE - d)); s1 = lambda t, d=0.0: np.sin(PI2 * (t / TE - d))
def rm(m):
    def f(t):
        u = (2 * t / TE + (0 if m > 0 else .5)) % 1
        if u < .5: a = u / .5; return A(m * .02, -.17 + .34 * a ** .8, 0, 26 * ss(.7, 1, a), 0)
        a = (u - .5) / .5; h = np.sin(np.pi * a) ** .8; return A(m * .01, .17 - .34 * ss(0, 1, a) - .16 * h, .36 * h, np.interp(a, [0, .3, .7, 1], [26, 34, -6, 0]), 0)
    return f
an.clip("emote", TE, {"pied_g": rm(1), "pied_d": rm(-1), "bassin": lambda t: A(.025 * s2(t, .02), .02, -.045 + .045 * bt(t, .13), 6, 3 * s2(t), 8 * s2(t, .1)), "torse": lambda t: A(7 + 7 * bt(t, .05), 0, -16 * s2(t, .1)), "tete": lambda t: A(-10 - 9 * bt(t, .10), 5 * s1(t), 12 * s2(t, .1) + 16 * s1(t)),
    "=main_g": lambda t: A(.33, -.14 + .20 * s2(t, .10), 1.12 + .10 * s2(t, .10)), "=main_d": lambda t: A(-.33, -.14 - .20 * s2(t, .10), 1.12 - .10 * s2(t, .10)), "poing_g": lambda t: A(-20 * s2(t, .1), 0, 0), "extra_1": lambda t: A(18 * bt(t, .30), 0, 10 * s2(t, .2)), "extra_2": lambda t: A(8 + 30 * bt(t, .42), 0, 18 * s2(t, .3)), "aile_g": lambda t: A(16 * bt(t, .28), 0, 14 * s2(t, .2)), "aile_bout_g": lambda t: A(22 * bt(t, .42), 0, 20 * s2(t, .3)), "aile_bas_g": lambda t: A(9 * bt(t, .3), 8 + 8 * bt(t, .25), 0), "queue": lambda t: A(30 * bt(t, .2), 0, 20 * s2(t)),
    "machoire": lambda t: A(11 + 6 * bt(t, .1)), "sourcil": lambda t: A(.012 + .008 * bt(t), -4, 6 * s1(t)), "paupiere": lambda t: A(.1, .1) + A(.6, .6) * np.exp(-((t - 1.02) / .09) ** 2)}, True)
tap = lambda t0, n=3, p=.16, k=-24: (lambda t: A(0, 0, 0, k * max(0, np.sin(np.pi * (t - t0) / p)) * (1 if (int(np.floor((t - t0) / p)) % 2 == 0) else 0) * (0 <= t - t0 < (2 * n - 1) * p), 0))
gestes_base(an, .72, attente=2.2, leve=(-.42, -.06, 1.58), joie=1.35, plus={"attente": {"pied_g": tap(.9, 3, .11), "bassin": A(0, 0, -.015, 0, 0, 0), "extra_1": onde((2.5, 0, 3), 1.1, .3), "extra_2": onde((4, 0, 5), 1.1, .42), "aile_g": onde((4, 0, 6), 1.1, .1), "aile_bout_g": onde((6, 0, 9), 1.1, .25), "aile_bas_g": onde((2, 2, 0), 1.1, .3)},
    "menu": {"pied_g": som(tap(1.0, 4, .12), tap(3.1, 3, .12)), "main_g": cles((0, (0, 0, 0)), (1.9, (0, 0, 0)), (2.2, (-.18, -.10, .34)), (2.9, (-.18, -.10, .34)), (3.2, (0, 0, 0)), (4.2, (0, 0, 0))), "aile_g": onde((5, 0, 8), 1.4, .1), "aile_bout_g": onde((8, 0, 12), 1.4, .25), "main_d": cles((0, (0, 0, 0)), (.3, (0, 0, 0)), (.55, (.06, -.06, .16)), (.95, (.05, -.05, .15)), (1.3, (0, 0, 0)), (4.2, (0, 0, 0)))},
    "victoire": {"aile_g": cles((0, (0, 0, 0)), (.3, (-26, 0, 0)), (.55, (40, 0, 0)), (.85, (-20, 0, 0)), (1.2, (6, 0, 0)), (1.444, (0, 0, 0))), "aile_bout_g": cles((0, (0, 0, 0)), (.34, (-30, 0, 0)), (.60, (46, 0, 0)), (.92, (-24, 0, 0)), (1.25, (8, 0, 0)), (1.444, (0, 0, 0)))},
    "defaite": {"extra_1": A(-34, 0, 0), "extra_2": A(-44, 0, 0), "aile_g": A(-24, 0, 0), "aile_bout_g": A(-22, 0, 0)}, "ko": {"extra_1": cles((0, (0, 0, 0)), (.2, (14, 0, 0)), (.32, (58, 0, 0)), (.40, (70, 0, 0)), (.60, (84, 0, 0)), (1, (86, 0, 0))), "extra_2": cles((0, (0, 0, 0)), (.22, (20, 0, 0)), (.36, (70, 0, 0)), (.62, (70, 0, 0)), (1, (74, 0, 0))), "aile_g": cles((0, (0, 0, 0)), (.3, (20, 0, 0)), (.55, (60, 0, 0)), (1, (60, 0, 0))), "aile_bout_g": cles((0, (0, 0, 0)), (.55, (30, 0, 0)), (1, (30, 0, 0))), "ruade": cles((0, 0), (.26, 0), (.36, 1), (1, 1)), "pied_d": cles((0, (0,) * 5), (.30, (0,) * 5), (.42, (0, -.16, .0, 0, 0)), (1, (0, -.17, .0, -14, -14))), "pied_g": cles((0, (0,) * 5), (.30, (0,) * 5), (.42, (0, -.10, .0, 0, 0)), (1, (0, -.10, .0, -10, 0)))}, "touche": {"aile_bas_g": ressort(.02, (20, 14, 0), 4, 6)}})
if __name__ == "__main__": livrer_c(P, an, traverse=[])
