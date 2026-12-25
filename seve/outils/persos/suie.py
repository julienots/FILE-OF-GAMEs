from gestes_plus import *
FIN[0] = .60   # budget de triangles
P = Perso("suie", 1.72)
squelette(P, bassin=.51, torse=.64, cou=.99, sommet=1.63, epaule=(.190, .0, .895), coude=(.335, .04, .745), poignet=(.445, -.03, .60), main=.16, hanche=(.11, .02, .46), genou=(.13, -.05, .275), cheville=(.14, .03, .07), pointe=.17,
    oeil=(.140, -.238, 1.345), sourcil=(.15, -.34, 1.48), oreille=((.045, .27, 1.38), (.16, .54, 1.24)), queue=[(0, .15, .52), (0, .28, .44), (0, .42, .36), (0, .58, .29)], machoire=((0, -.20, 1.20), (0, -.46, 1.17)), canon=(0, -.42, .03),
    extra_1=("torse", (0, .15, .95), (0, .27, .68)), extra_2=("extra_1", (0, .27, .68), (0, .35, .36)))
P.palettes = [   # suie ; pie ; perruche
    dict(plume=hexa("34324f"), plume2=hexa("1c1a30"), reflet=hexa("5a6fc0"), ventre=hexa("4a4568"), bec=hexa("6a6a82"), bec2=hexa("30304a"), iris=hexa("ffc21f"), blanc=hexa("fff8e8"), cil=hexa("120f20"), masque=hexa("e0314a"), masque2=hexa("8f1232"), cape=hexa("8a2450"), cape2=hexa("4a1034"), doubl=hexa("f0a63a"), corset=hexa("5c2f7a"), corset2=hexa("33184a"), or_=hexa("ffc63d"), pant=hexa("3f3a72"), pant2=hexa("241f48"), cuir=hexa("7a4326"), patte=hexa("8a8aa4"), acier=hexa("93b4ea"), acier2=hexa("4a66bd"), manche=hexa("e0314a"), rubis=hexa("ff3d6a"), emeraude=hexa("2fe08a"), perle=hexa("fff3e0"), langue=hexa("d9596f"), gant=hexa("241f38"), motif=0),
    dict(plume=hexa("23283a"), plume2=hexa("10131f"), reflet=hexa("2fb9a8"), ventre=hexa("dde4f2"), bec=hexa("3a3f52"), bec2=hexa("171a26"), iris=hexa("a86bff"), blanc=hexa("fff8e8"), cil=hexa("0b0d16"), masque=hexa("ffd23f"), masque2=hexa("d98a1a"), cape=hexa("1f6f8f"), cape2=hexa("0f3550"), doubl=hexa("eef2fa"), corset=hexa("1f9a9f"), corset2=hexa("0f5a70"), or_=hexa("cfd9ee"), pant=hexa("2a3f7a"), pant2=hexa("16224a"), cuir=hexa("20304f"), patte=hexa("4a5068"), acier=hexa("ffe38a"), acier2=hexa("d98a1a"), manche=hexa("1f6f8f"), rubis=hexa("4fd8ff"), emeraude=hexa("b07bff"), perle=hexa("ffffff"), langue=hexa("d9596f"), gant=hexa("c9d3e8"), motif=1),
    dict(plume=hexa("35b84f"), plume2=hexa("14783f"), reflet=hexa("b8ec4a"), ventre=hexa("ffe04a"), bec=hexa("ff8a3a"), bec2=hexa("c9401f"), iris=hexa("ff5a2a"), blanc=hexa("fffdf0"), cil=hexa("12301f"), masque=hexa("2a5fd8"), masque2=hexa("173a94"), cape=hexa("ff5f3a"), cape2=hexa("b52a3a"), doubl=hexa("ffe04a"), corset=hexa("1f8fd0"), corset2=hexa("135a9a"), or_=hexa("ff9ecb"), pant=hexa("f7f0dc"), pant2=hexa("d9b98a"), cuir=hexa("b0502a"), patte=hexa("ff9ecb"), acier=hexa("ffb0e0"), acier2=hexa("e0489a"), manche=hexa("2a5fd8"), rubis=hexa("ff5fa8"), emeraude=hexa("4ff0ff"), perle=hexa("fff3e0"), langue=hexa("d9596f"), gant=hexa("2a5fd8"), motif=2)]
def ecailles(p, e=1.0):
    a = np.arctan2(p[:, 0], p[:, 1] + 1e-6); r = np.floor(p[:, 2] * 13 * e); u = a * 5.0 + .5 * (r % 2); fu = (u % 1) - .5; fv = (p[:, 2] * 13 * e) % 1; return ss(.52, .72, np.hypot(fu * 1.5, (fv - .75) * .9)), np.abs(fu)
def p_plume(p, n, L, e=1.0):
    """Plumes en quinconce, reflet métallique du côté du ciel."""
    b, axe = ecailles(p, e); c = mel(L["plume"], L["plume2"], b * .8); c = mel(c, L["reflet"], ss(.35, 1.0, n[:, 2] + .25 * n[:, 0]) * .55 * (1 - b)); return mel(c, L["plume2"], ss(.05, .02, axe) * .4)

# ---------------------------------------------------------------- tête
sc = (.140, -.238, 1.345)
crane = U(.09, ell((0, .0, 1.355), (.315, .290, .275)), ell((0, .0, 1.19), (.245, .225, .17)), miroir(ell((.13, -.10, 1.21), (.15, .15, .12))))
crete = U(.012, *[courbe(q, r_, (ax, .5)) for q, r_, ax in (([(-.02, -.09, 1.57), (-.05, -.02, 1.73), (-.13, .10, 1.86)], [.080, .066, .006], (.8, -.3, .4)), ([(.03, -.03, 1.58), (.07, .06, 1.73), (.15, .20, 1.83)], [.080, .064, .006], (.8, .3, -.4)), ([(-.05, .08, 1.55), (-.11, .20, 1.66), (-.19, .34, 1.70)], [.078, .058, .006], (.8, -.3, .4)), ([(.04, .12, 1.53), (.09, .26, 1.62), (.14, .41, 1.62)], [.075, .055, .006], (.8, .3, -.4)))])
joues = miroir(U(.02, courbe([(.24, .0, 1.20), (.32, .05, 1.14), (.38, .12, 1.12)], [.08, .052, .008]), courbe([(.20, .04, 1.11), (.28, .10, 1.05), (.32, .18, 1.04)], [.07, .045, .008])))
tete = S(.03, U(.03, crane, joues, crete), miroir(ell(sc, (.120, .125, .134))))
def rmas(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; haut = 1.445 + .16 * ss(.10, .32, x) - .05 * ss(.05, .0, x); bas_ = 1.245 + .11 * ss(.12, .30, x) + .02 * ss(.05, 0, x); av = np.maximum(z - haut, bas_ - z); ar = np.abs(z - 1.385) - .026; return np.where(y < .02, np.minimum(av, ar + np.clip(-y, 0, 1)), ar)
mas = S(.004, coquille(crane, .017, rmas, .008), miroir(ell(sc, (.118, .125, .131))))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = p_plume(p, n, L, 1.05)
    if L["motif"] == 1: c = mel(c, L["ventre"], ss(1.17, 1.13, z - .02 * np.sin(x * 50)) * (y < .05) * .0)
    if L["motif"] == 2: c = mel(c, L["ventre"], ss(1.42, 1.36, z - .02 * np.sin(x * 40)) * ss(.10, -.02, y)); c = mel(c, L["plume2"], ss(.25, .6, np.sin(np.arctan2(y, x) * 9 + z * 60)) * (y > .02) * ss(1.2, 1.3, z) * .7); c = mel(c, L["masque"], (1 - ss(.030, .040, np.hypot(x - .215, z - 1.165))) * (y < 0))
    return mel(c, L["reflet"], ss(1.62, 1.80, z) * .7)
P.piece("tete", mailler(tete, (-.44, -.42, .98), (.44, .50, 1.94), 2300), "tete", p_tete, mat=.35)
P.piece("masque", mailler(mas, (-.38, -.38, 1.12), (.38, .36, 1.68), 900), "tete", lambda p, n, L: (lambda r: mel(mel(L["masque"], L["masque2"], ss(1.44, 1.24, p[:, 2]) * .7), L["or_"], ss(-.018, -.012, r) * (p[:, 1] < -.02) * .95))(rmas(p)), mat=.35)
oeil(P, sc, .124, ouvert=36, penche=15, gros=.64, pup=.34, regard=(-.09, .0), sx=.93, paup="masque")
sourcil(P, [(.052, 1.448), (.150, 1.492), (.265, 1.548)], [.015, .026, .008], sur=U(.02, tete, mas, miroir(ell(sc, .134))), e=.010)
P.piece2("cils", mailler(U(.004, *[courbe([(.245 - .02 * i, -.275, 1.405 + .022 * i), (.295 - .018 * i, -.305, 1.440 + .026 * i), (.322 - .012 * i, -.305, 1.482 + .024 * i)], [.014, .011, .003]) for i in range(2)]), (.17, -.38, 1.34), (.38, -.2, 1.58), 150), "paupiere_{c}", "cil")
# bec de corneille, fort et busqué
bec = U(.02, courbe([(0, -.23, 1.285), (0, -.40, 1.280), (0, -.53, 1.235), (0, -.605, 1.165)], [.105, .088, .052, .008], ((1, 0, 0), .78)), courbe([(-.075, -.24, 1.225), (0, -.42, 1.215), (.075, -.24, 1.225)], [.022, .022, .022]))
def p_bec(p, n, L): z = p[:, 2] + .10 * np.clip(-.40 - p[:, 1], 0, 1); c = mel(L["bec2"], L["bec"], ss(1.22, 1.34, z)); c = mel(c, L["bec"] * 1.25 + .06, ss(.5, 1, n[:, 2]) * .5); return mel(c, L["cil"], (1 - ss(.010, .017, np.hypot((p[:, 1] + .345) * .55, p[:, 2] - 1.300))) * (np.abs(p[:, 0]) > .03))
P.piece("bec", mailler(bec, (-.13, -.66, 1.12), (.13, -.14, 1.42), 480), "tete", p_bec, mat=.75)
P.piece("bec_b", mailler(S(.006, courbe([(0, -.20, 1.185), (0, -.36, 1.185), (0, -.485, 1.168)], [.075, .055, .010], ((1, 0, 0), .85)), ell((0, -.30, 1.222), (.045, .15, .026))), (-.1, -.52, 1.09), (.1, -.12, 1.25), 230), "machoire", lambda p, n, L: mel(L["bec2"] * 1.1, L["langue"], ss(.3, .7, n[:, 2]) * (np.abs(p[:, 0]) < .04) * (p[:, 1] < -.18)), mat=.6)
# anneau volé à la joue droite
P.piece("creole", mailler(tore((-.300, .02, 1.115), .052, .013, (.2, 1, 0)), (-.40, -.06, 1.02), (-.2, .1, 1.2), 200), "tete", "or_", mat=1.0)
# rubans du masque, noués derrière
P.piece("noeud", mailler(U(.012, ell((0, .300, 1.385), (.030, .030, .034)), miroir(ell((.060, .315, 1.40), (.052, .020, .036), rot(0, -20, -14)))), (-.14, .24, 1.32), (.14, .37, 1.47), 170), "tete", "masque", mat=.3)
def ruban(u, v): s = 1; return A(.030 + .13 * v + .008 * np.sin(v * 9), .310 + .30 * v - .02 * np.sin(v * 7), 1.375 - .10 * v - .10 * v * v) + (u - .5) * A(.022, .010, .055) * (.55 + .75 * v) + A(0, 0, -.03 * dent(u) * (v > .98))
P.piece2("ruban", nappe(ruban, 5, 8, .012), (["tete", "oreille_{c}"], .05), lambda p, n, L: mel(L["masque"], L["masque2"], ss(.33, .30, p[:, 1]) * .6 + ss(.545, .55, p[:, 1]) * 0), mat=.3)

# ---------------------------------------------------------------- corps
cp = corps(P, ((0, .015, .65), (.180, .165, .175)), ((0, .0, .845), (.178, .148, .145)), bras=(.074, .066, .060), jambes=(.085, .038, .034), k=.055, plus=(cone((0, .01, .92), (0, .0, 1.10), .105, .13),))
rem = rot(0, 0, 0)
def rco(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; return np.maximum.reduce([.585 - .04 * ss(.09, .0, x) * (y < 0) - z, z - .815 - .055 * ss(.0, .09, x) * ss(.17, .12, x) * (y < 0) - .06 * (y > 0.05), x - .205])
def rpa(p): return np.maximum(p[..., 2] - .575, .315 - p[..., 2])
def p_corps(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = p_plume(p, n, L, 1.1); c = mel(c, L["ventre"], ss(.02, -.06, y) * ss(.15, .11, x - .012 * np.sin(z * 70)) * (.55 if L["motif"] == 0 else 1.0))
    if L["motif"] == 1: c = mel(c, L["ventre"], ss(.02, -.02, np.abs(x - .245) - .040))   # épaulettes blanches de la pie
    if L["motif"] == 2: c = mel(c, L["masque"], ss(.36, .42, x) * (z > .5)); c = mel(c, L["ventre"], ss(.025, .015, np.abs(x - .355)) * (z > .5))
    return mel(c, L["patte"], ss(.345, .33, z))
P.piece("corps", mailler(rentre(cp, rco), (-.54, -.27, .03), (.54, .27, 1.14), 1500), OS_CORPS, p_corps, mat=.3)
cor = coquille(cp, .026, rco, .012)
def p_cor(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; r = rco(p); c = mel(L["corset"], L["corset2"], ss(.80, .57, z) * .7); c = mel(c, L["corset2"], ss(.007, .002, np.abs((np.abs(x) * 1.0 - .075)) ) * (y < 0) * .8); la = np.minimum(np.abs((z * 13) % 1 - .5 - x * 6.5), np.abs((z * 13) % 1 - .5 + x * 6.5)); c = mel(c, L["or_"], ss(.13, .07, la) * (np.abs(x) < .040) * (y < 0) * (z < .80)); return mel(c, L["or_"], ss(-.014, -.008, r))
P.piece("corset", mailler(cor, (-.26, -.25, .5), (.26, .26, .92), 700), OS_CORPS, p_cor, mat=.45)
pan_ = lambda p: np.maximum(U(.03, *[ell((s * .118, .005, .455), (.120, .135, .125)) for s in (-1, 1)], ell((0, .015, .545), (.185, .165, .09)))(p), .335 - p[..., 2]) - .004
def p_pan(p, n, L): a = np.arctan2(p[:, 1], np.abs(p[:, 0]) - .118); c = mel(L["pant"], L["pant2"], ss(.50, .34, p[:, 2]) * .7 + ss(.3, 1, np.sin(a * 9)) * .3); return mel(c, L["or_"], ss(.352, .346, p[:, 2]))
P.piece("culotte", mailler(pan_, (-.28, -.2, .3), (.28, .22, .66), 620), (["bassin", "cuisse_g", "cuisse_d", "jambe_g", "jambe_d"], .06), p_pan, mat=.2)
# ceinture et butin : perles, médaillon, bagues, bourse
def rce(p): return np.abs(p[..., 2] - .575 - p[..., 0] * .16) - .028
tcei = U(.03, cp, pan_, cor); P.piece("ceinture", mailler(I(.008, I(.008, gonfle(tcei, .018), rce), lambda p: np.abs(p[..., 0]) - .25), (-.27, -.24, .48), (.27, .26, .68), 420), "bassin", "cuir", mat=.4)
def pt(x, dz, e=.0): y = face(tcei, x, .575 + x * .16 + dz, .020 + e)[1]; return A(x, y, .575 + x * .16 + dz)
b0 = pt(.0, 0, .004); P.piece("boucle", mailler(S(.006, ell(b0, (.050, .020, .044)), ell(b0 + A(0, -.012, 0), (.030, .02, .026))), b0 - .08, b0 + .08, 190), "bassin", "or_", mat=1.0); P.piece("gemme_b", bille(b0 + A(0, -.010, 0), (.026, .016, .022), 8, 6), "bassin", "rubis", mat=1.0, lum=.12)
for i in range(8): s = i / 7; q = pt(.055 + .135 * s, -.030 - .062 * np.sin(np.pi * s), .006); P.piece("perle", bille(q, .0165, 7, 5), "bassin", "perle", mat=.9)
q = pt(-.085, -.075, .008); P.piece("medaillon", mailler(U(.004, cyl(q + A(0, -.010, 0), q + A(0, .012, 0), .042, .008), tore(q + A(0, 0, .055), .016, .006, (0, 1, 0))), q - .08, q + .09, 170), "bassin", lambda p, n, L: mel(L["or_"], L["emeraude"], ss(.026, .022, np.hypot(p[:, 0] - q[0], p[:, 2] - q[2])) * (n[:, 1] < -.5)), mat=1.0)
q2 = pt(-.155, -.060, .01); P.piece("bague", mailler(U(.004, tore(q2, .026, .008, (.2, 1, 0)), ell(q2 + A(0, -.006, -.032), (.018, .015, .018))), q2 - .06, q2 + .06, 170), "bassin", lambda p, n, L: mel(L["or_"], L["rubis"], ss(-.018, -.024, p[:, 2] - q2[2])), mat=1.0)
bo = A(.200, .07, .500); P.piece("bourse", mailler(U(.018, ell(bo, (.062, .066, .070)), cone(bo + A(-.01, 0, .06), bo + A(-.015, 0, .10), .022, .040)), bo - A(.1, .1, .1), bo + A(.1, .1, .16), 240), "bassin", lambda p, n, L: mel(mel(L["cuir"] * 1.25, L["cuir"] * .7, ss(.0, -.06, p[:, 2] - bo[2])), L["or_"], ss(.012, .008, np.abs(p[:, 2] - bo[2] - .064))), mat=.3)
P.piece("piece", mailler(cyl(bo + A(.0, -.02, .10), bo + A(.012, -.03, .105), .034, .005), bo + A(-.06, -.08, .05), bo + A(.07, .05, .16), 90), "bassin", "or_", mat=1.0)
# ---------------------------------------------------------------- cape effilochée et col dressé
def cape(u, v):
    a = np.radians(-112 + 224 * u); fr = 1 - .20 * dent(u * 6 + .5) ** 1.0 * (v > .99) - .11 * dent(u * 3.0 + .2) * v ** 3; vv = v * fr; r = .205 + .20 * vv ** .8 + .018 * np.sin(u * 44) * vv; z = .965 - .655 * vv - .035 * np.cos(a) * (1 - vv); av = .06 * vv
    return A(np.sin(a) * r * 1.06, np.cos(a) * r * .80 + .03 + av * np.cos(a), z)
VC = nappe(cape, 37, 9, .014)
def p_cape(p, n, L):
    ex = (p[:, 0] * n[:, 0] + (p[:, 1] - .03) * n[:, 1]) > 0; z = p[:, 2]; a = np.arctan2(p[:, 0], p[:, 1] - .03); c = mel(L["cape"], L["cape2"], ss(.80, .36, z) * .75); c = mel(c, L["cape"] * 1.25 + .03, ss(.4, 1, np.sin(a * 11)) * .25)
    lo = np.abs(np.sin(a * 5.5) * .5 + (z - .55) * 7) ; c = mel(c, L["or_"], ss(.09, .05, np.abs(z - .905 - .010 * np.sin(a * 20))/.12) * .9)
    c = mel(c, L["cape2"] * .7, etoiles(a * 2.2, z * 5.5, 4, .42) * (z < .85) * .55) if L["motif"] == 0 else mel(c, L["doubl"], etoiles(a * 2.2, z * 5.5, 4 if L["motif"] == 1 else 6, .42) * (z < .85) * .85)
    d = mel(L["doubl"], L["doubl"] * A(.6, .45, .5), ss(.85, .40, z)); return np.where(ex[:, None], c, d)
P.piece("cape", VC, (["torse", "extra_1", "extra_2"], .07), p_cape, mat=.2)
def col_(u, v): a = np.radians(-128 + 256 * u); pt_ = 1 - .0 * u; h = .16 + .05 * np.cos(a * 1.0) ** 2 + .035 * (abs(u - .5) > .40); r = .165 + .115 * v ** 1.3; return A(np.sin(a) * r * 1.05, np.cos(a) * r * .92 + .02, .935 + h * v - .012 * np.cos(a))
P.piece("col", nappe(col_, 19, 5, .018), "torse", lambda p, n, L: np.where(((p[:, 0] * n[:, 0] + (p[:, 1] - .02) * n[:, 1]) > 0)[:, None], mel(L["cape"], L["cape2"], ss(1.08, .95, p[:, 2]) * .6), L["doubl"]), mat=.25)
br = A(0, -.158, .935); P.piece("broche", mailler(U(.004, ell(br, (.034, .018, .034)), *[ell(br + A(np.cos(a) * .036, .004, np.sin(a) * .036), (.014, .012, .014)) for a in np.arange(6) * PI2 / 6]), br - .08, br + .08, 200), "torse", lambda p, n, L: mel(L["emeraude"], L["or_"], ss(.022, .028, np.hypot(p[:, 0] - br[0], p[:, 2] - br[2]))), mat=1.0)
P.piece("attache", mailler(courbe([(-.185, -.05, .945), (-.09, -.145, .925), (.09, -.145, .925), (.185, -.05, .945)], [.018, .014, .014, .018]), (-.24, -.2, .87), (.24, .02, 1.0), 200), "torse", "or_", mat=.95)
# mains gantées, rémiges
f, b, h = poing(P, .110); P.piece2("main", mailler(f, b, h, 540), "main_{c}", lambda p, n, L: mel(L["gant"], L["gant"] * 1.6 + .05, ss(.4, 1, n[:, 2]) * .5), mat=.35)
M_, u = A(*P.J["poignet"]), P.J["u"]; C_, E_ = A(*P.J["coude"]), A(*P.J["epaule"])
P.piece2("manchette", mailler(U(.006, tore(M_ - u * .030, .062, .016, u), tore(M_ - u * .055, .064, .013, u)), M_ - .13, M_ + .08, 200), "avant_bras_{c}", "or_", mat=.95)
def remige(t, l): b = E_ + (C_ - E_) * t * 2 if t < .5 else C_ + (M_ - C_) * (t * 2 - 1); d = norm(A(.16, .80, -.55)); return courbe([tuple(b), tuple(b + d * l * .55), tuple(b + d * l + A(0, 0, -.03))], [.048, .048, .010], ((1, .1, 0), .42))
P.piece2("remiges", mailler(U(.010, *[remige(t, l) for t, l in ((.42, .20), (.58, .25), (.74, .25), (.88, .19))]), (.18, -.1, .36), (.62, .34, .98), 520), (["bras_{c}", "avant_bras_{c}"], .06), lambda p, n, L: mel(mel(L["plume"], L["plume2"], ss(.2, .8, np.sin(p[:, 2] * 75 + p[:, 1] * 55)) * .6), L["ventre"] if L["motif"] == 1 else L["reflet"], ss(.14, .21, p[:, 1]) * (.85 if L["motif"] else .6)), mat=.35)
# serres
C = A(*P.J["cheville"]); se = [ell((C[0], .02, .055), (.050, .058, .05))]
for a, l in ((-30, .19), (2, .22), (34, .19), (180, .14)): r = np.radians(a); se += [courbe([(C[0], .02, .055), (C[0] + np.sin(r) * l * .6, .02 - np.cos(r) * l * .6, .062), (C[0] + np.sin(r) * l, .02 - np.cos(r) * l, .034)], [.040, .036, .032])]
P.piece2("serre", mailler(I(.01, U(.02, *se), plan((0, 0, .003), (0, 0, -1))), (-.04, -.28, -.02), (.34, .24, .14), 460), "pied_{c}", "patte", mat=.4)
for a, l in ((-30, .19), (2, .22), (34, .19)): r = np.radians(a); d = A(np.sin(r), -np.cos(r), 0); b = A(C[0], .02, .036) + d * l; P.piece2("ongle", tube([tuple(b - d * .01 + A(0, 0, .01)), tuple(b + d * .042), tuple(b + d * .068 + A(0, 0, -.026))], [.022, .017, .003], 5, 2), "pied_{c}", "cil", mat=.7, occ=.4)
P.piece2("jonc", mailler(tore((.137, .012, .135), .046, .015), (.06, -.07, .1), (.21, .09, .17), 130), "jambe_{c}", "or_", mat=.95)
qu = U(.012, *[courbe([(0, .15, .55), (np.sin(a) * .14, .31, .42), (np.sin(a) * .26, .54 - abs(a) * .10, .26 + abs(a) * .08)], [.06, .062, .010], ((np.sin(a) * -.2, .7, 1), .32)) for a in (-.6, -.2, .2, .6)]); P.piece("queue", mailler(qu, (-.30, .04, .16), (.30, .66, .66), 480), ["bassin", "queue_1", "queue_2", "queue_3"], lambda p, n, L: mel(mel(L["plume"], L["plume2"], ss(.2, .6, np.sin(p[:, 1] * 62)) * .7), L["reflet"], ss(.42, .54, p[:, 1]) * .8), mat=.3)
# ---------------------------------------------------------------- dagues-plumes : trois en éventail à droite, une à gauche
O = P.p_arme
def dague(c, d, h, l=.50):
    """Lame en forme de plume : c poignée, d direction, h normale du plat."""
    d, h = norm(A(*d)), norm(A(*h)); c = A(*c); t = np.cross(d, h); en = lambda s, w: ell(c + d * s + t * w, (.020, .020, .05), None)
    lame = courbe([c + d * .03, c + d * l * .35 + t * .006, c + d * l * .70 + t * .004, c + d * l], [.022, .060, .052, .003], (h, .26)); enc = [cone(c + d * l * s + t * w * .020, c + d * l * (s + .10) + t * w * .11, .007, .011) for s, w in ((.36, 1), (.56, -1), (.68, 1))]; man = cone(c - d * .10, c + d * .04, .013, .017)
    fo_ = U(.004, S(.003, lame, *enc), man)
    def peint(p, n, L): x = (p - c) @ d; y = np.abs((p - c) @ t); k = mel(L["acier2"], L["acier"], ss(.004, .020, y) * .0 + ss(-.4, .8, n @ h) * .6 + ss(l * .3, l, x) * .4); k = mel(k, L["acier"] * .92, ss(.007, .003, y)); k = mel(k, L["acier2"] * .8, ss(.4, .9, np.sin((x - y * 1.2) * 130)) * (y > .008) * .5); return np.clip(mel(k, L["manche"], ss(.045, .035, x)), 0, 1)
    return fo_, peint
for i, a in enumerate((-30, 0, 30)):
    r = np.radians(a); d = A(np.sin(r), -np.cos(r), .16 + .05 * (i == 1)); c = O + A(np.sin(r) * .05, -.02, .02 + .016 * (i - 1)); f_, pe = dague(c, d, (0, .1, 1)); P.piece("dague", mailler(f_, c - .16 + d * .16 - .08, c + d * .34 + .28, 260), "arme", pe, mat=1.0, lum=.05)
u_ = P.J["u"]; gp = M_ + u_ * .088; lg = norm(np.cross(u_, norm(A(0, -1, 0) - u_ * (-u_[1])))); f_, pe = dague(gp, -lg * 1.0 + A(0, -.12, 0) if lg[2] > 0 else lg + A(0, -.12, 0), (0, -1, 0), .44); P.piece("dague_g", mailler(f_, gp - .45, gp + .45, 220), "main_g", pe, mat=1.0, lum=.05)
P.ressorts = ["oreille_g", "oreille_d", "queue_1", "queue_2", "queue_3", "extra_1", "extra_2"]

# ---------------------------------------------------------------- gestes
an = AnimPlus(P, dict(main_d=(-.36, -.20, .72), main_g=(.36, .0, .66), arme=(-16, 0, 14), paupiere=(.10, .10), bassin=(0, .03, -.045, 6, 0, 0), torse=(12, 0, -12), tete=(-20, 0, 9), pied_g=(.03, -.08, 0, 0, 12), pied_d=(-.03, .07, 0, 0, 22)), coude=(.70, .55, -.5))
an.course(T=.38, foulee=.58, appui=.31, haut=.13, rebond=.04, penche=19, roulis=5, lacet=13, bassin=-.065, plus={"main_g": lambda t: A(.02, .13 + .05 * np.sin(PI2 * t / .19), .04), "arme": onde((4, 0, 5), .19), "extra_1": lambda t: A(24 + 7 * np.sin(PI2 * t / .19), 0, 5 * np.sin(PI2 * t / .38)), "extra_2": lambda t: A(16 + 10 * np.sin(PI2 * t / .19 - 1.1), 0, 6 * np.sin(PI2 * t / .38 - 1)), "oreille": lambda t: A(26 + 9 * np.sin(PI2 * t / .19 - .6), 0, 0)})
# Tir : le bras revient de l'épaule opposée et fouette vers l'avant ; les trois dagues partent à 0,067 s, il en ressort trois de la cape
an.clip("tir", .46, {"=main_d": cles((0, (.12, -.27, .96)), (.033, (.04, -.38, .98)), (.067, (-.20, -.42, .90)), (.10, (-.40, -.26, .84)), (.15, (-.47, -.10, .80)), (.26, (-.33, .10, .62)), (.30, (-.32, .10, .62)), (.37, (-.40, -.18, .80)), (.46, (-.36, -.20, .72))), "arme": cles((0, (-20, 0, 60)), (.067, (6, 0, -6)), (.12, (10, 0, -50)), (.28, (30, 0, -120)), (.37, (-24, 0, -10)), (.46, (0, 0, 0))), "poing_d": cles((0, (0, 0, 40)), (.067, (0, 0, -10)), (.13, (0, 0, -30)), (.30, (0, 0, 0)), (.46, (0, 0, 0))),
    "torse": cles((0, (4, 0, 42)), (.033, (8, 0, 30)), (.067, (12, 0, -2)), (.12, (8, 0, -20)), (.28, (0, 0, -14)), (.46, (0, 0, 0))), "tete": cles((0, (0, 0, -34)), (.067, (-6, 0, 4)), (.13, (-4, 0, 14)), (.28, (2, 0, 10)), (.46, (0, 0, 0))), "main_g": cles((0, (-.04, -.16, .10)), (.067, (.04, .12, .04)), (.15, (.05, .15, .06)), (.46, (0, 0, 0))), "extra_1": ressort(.04, (34, 0, 14), 3.6, 5), "extra_2": ressort(.07, (30, 0, 16), 3.4, 4.5), "oreille": ressort(.05, (34, 0, 20), 4, 5), "queue": ressort(.05, (-20, 0, 0), 4, 6),
    "paupiere": cles((0, (.1, .1)), (.06, (.35, .35)), (.2, (.1, .1)), (.46, (0, 0))), "sourcil": cles((0, (-.006, 6, 0)), (.06, (-.012, 10, 0)), (.46, (0, 0, 0))), "machoire": cles((0, 0), (.06, 16), (.2, 5), (.46, 0))})
escamote(an, "tir", "arme", cles((0, 1), (.067, 1), (.10, .001), (.27, .001), (.333, 1.2), (.40, .96), (.46, 1)))
# Ombre : elle rabat la cape sur son bec, se vrille et s'efface à 0,30 s ; ressort basse, prête à frapper
SB = .74; ma = lambda *k: cles(*k)
an.clip("super", SB, {"racine": ma((0, (0,) * 6), (.10, (0, 0, 0, 0, 0, 26)), (.32, (0, 0, .05, 0, 0, -300)), (.40, (0, 0, 0, 0, 0, -352)), (.48, (0, 0, 0, 0, 0, -360)), (SB, (0, 0, 0, 0, 0, -360))), "bassin": ma((0, (0,) * 6), (.10, (0, .02, -.06, 4, 0, 0)), (.28, (0, 0, .02, -4, 0, 0)), (.42, (0, 0, -.20, 14, 0, 0)), (.56, (0, 0, -.13, 10, 0, 0)), (SB, (0,) * 6)), "torse": ma((0, (0, 0, 0)), (.10, (-8, 0, 20)), (.28, (-6, 0, 0)), (.42, (22, 0, 10)), (.56, (14, 0, 6)), (SB, (0, 0, 0))), "tete": ma((0, (0, 0, 0)), (.10, (-4, 0, -10)), (.28, (14, 0, 0)), (.42, (-20, 0, -8)), (.56, (-14, 0, -5)), (SB, (0, 0, 0))),
    "=main_g": ma((0, (.36, .0, .66)), (.10, (.46, .06, .90)), (.16, (.42, -.24, 1.0)), (.23, (.05, -.42, 1.06)), (.34, (.03, -.42, 1.05)), (.44, (.48, .06, .72)), (.56, (.46, .10, .72)), (SB, (.36, .0, .66))), "=main_d": ma((0, (-.36, -.20, .72)), (.10, (-.46, .02, .92)), (.16, (-.38, -.28, .96)), (.23, (-.02, -.38, .96)), (.34, (-.02, -.38, .96)), (.44, (-.46, -.18, .60)), (.56, (-.44, -.18, .62)), (SB, (-.36, -.20, .72))), "arme": ma((0, (0, 0, 0)), (.22, (-20, 0, 80)), (.34, (-20, 0, 80)), (.44, (6, 0, -20)), (.56, (6, 0, -16)), (SB, (0, 0, 0))), "extra_1": ma((0, (0, 0, 0)), (.10, (18, 0, 0)), (.20, (46, 0, 26)), (.34, (52, 0, 34)), (.46, (20, 0, -18)), (.58, (30, 0, 0)), (SB, (0, 0, 0))), "extra_2": ma((0, (0, 0, 0)), (.22, (26, 0, 20)), (.36, (34, 0, 26)), (.48, (4, 0, -24)), (.60, (20, 0, 0)), (SB, (0, 0, 0))), "oreille": ma((0, (0, 0, 0)), (.2, (40, 0, 40)), (.36, (44, 0, 40)), (.5, (-10, 0, -20)), (SB, (0, 0, 0))), "queue": ma((0, (0, 0, 0)), (.2, (-20, 0, 24)), (.45, (-26, 0, -14)), (SB, (0, 0, 0))),
    "pied_g": ma((0, (0,) * 5), (.10, (0, 0, 0, 0, 0)), (.18, (-.06, .02, .02, 44, -6)), (.32, (-.06, .03, .03, 48, -6)), (.40, (.06, -.06, 0, 0, 4)), (.60, (.06, -.06, 0, 0, 4)), (.68, (.02, -.02, .04, 8, 0)), (SB, (0,) * 5)), "pied_d": ma((0, (0,) * 5), (.10, (0, 0, 0, 0, 0)), (.18, (.06, -.03, .02, 44, -6)), (.32, (.06, -.04, .03, 48, -6)), (.40, (-.07, .06, 0, 0, 6)), (SB - .08, (-.03, .03, .02, 6, 3)), (SB, (0,) * 5)), "paupiere": ma((0, (0, 0)), (.12, (.5, .5)), (.32, (.8, .8)), (.44, (.15, .15)), (SB, (0, 0))), "sourcil": ma((0, (0, 0, 0)), (.42, (-.012, 10, 0)), (SB, (0, 0, 0))), "machoire": ma((0, 0), (.4, 4), (.46, 18), (SB, 0)), "*etire": ma((0, 1), (.10, .94), (.28, 1.10), (.42, .88), (.54, 1.02), (SB, 1))})
# Émote : pas de voleuse sur la pointe des serres, cape sur le bec, un œil à gauche, un œil à droite
TE = 2.2; pas_ = lambda t: cycle(TE, (0, -.17), (.10, -.17), (.42, .0), (.74, .17), (1.10, .17), (1.20, .17), (1.52, .0), (1.84, -.17), (2.2, -.17))(t)[0]
def pied_s(k):   # k : +1 gauche, -1 droite ; deux petits pas dans chaque sens
    a = cycle(TE, (0, 0), (.10, 0), (.26, 1), (.42, 1), (1.36, 1), (1.52, 0), (2.2, 0)) if k > 0 else cycle(TE, (0, 0), (.42, 0), (.58, 1), (.74, 1), (1.20, 1), (1.36, 0), (2.2, 0)); T1 = ((.10, .26), (1.36, 1.52)) if k > 0 else ((.42, .58), (1.20, 1.36))
    def f(t):
        h = max([0] + [np.sin(np.pi * (t - u) / (v - u)) for u, v in T1 if u < t < v]); return A(k * .02 + (a(t)[0] - .5) * .30, -.02 * k, .13 * h, 42 + 14 * h, 2)
    return f
reg = cycle(TE, (0, 1), (.10, 1), (.70, -1), (1.10, -1), (1.20, -1), (1.80, 1)); reb = lambda t: abs(np.sin(PI2 * (t - .10) / .64)) if (.10 < t < .74 or 1.20 < t < 1.84) else 0
an.clip("emote", TE, {"=pied_g": pied_s(1), "=pied_d": pied_s(-1), "bassin": lambda t: A(pas_(t), -.02, .015 + .028 * reb(t) - .02 * np.exp(-((t - .92) / .10) ** 2) - .02 * np.exp(-((t - 2.02) / .10) ** 2), 4, 14 * (pas_(t + .08) - pas_(t - .08)) / .1, -6 * reg(t)[0]), "=torse": lambda t: A(18 - 5 * reb(t), 0, 14 * reg(t)[0]), "=tete": lambda t: A(-16 + 4 * reb(t), 7 * reg(t - .06)[0], -32 * reg(t - .06)[0]),
    "=main_g": lambda t: A(.08, -.42, 1.03 + .018 * reb(t)), "poing_g": A(-10, 0, 50), "=main_d": lambda t: A(-.30 - .03 * reb(t), -.18 - .05 * reb(t), .92 + .03 * reb(t - .05)), "=arme": lambda t: A(-64, 0, -16 + 8 * np.sin(PI2 * t / TE * 2)), "extra_1": lambda t: A(10 + 7 * reb(t - .06), 0, -260 * (pas_(t + .02) - pas_(t - .10)) / 1.2 * .5), "extra_2": lambda t: A(8 + 8 * reb(t - .12), 0, -260 * (pas_(t - .06) - pas_(t - .18)) / 1.2 * .6), "oreille": lambda t: A(10 * reb(t - .08), 0, 0), "queue": lambda t: A(-12 + 8 * reb(t - .1), 0, 14 * reg(t - .1)[0]),
    "paupiere": som(A(.12, .12), lambda t: A(.35, .0) * np.exp(-((t - .93) / .07) ** 2)), "sourcil": lambda t: A(.010 * np.sin(PI2 * t / .55), 0, 6 * reg(t)[0]), "machoire": lambda t: A(5 * reb(t))}, True)
gestes_base(an, .9, attente=2.6, leve=(-.36, -.14, 1.22), plus={"attente": {"arme": lambda t: A(0, 0, 14 * np.exp(-((t - 1.7) / .10) ** 2) - 9 * np.exp(-((t - 1.9) / .10) ** 2))}, "victoire": {"extra_1": cles((0, (4, 0, 0)), (.2, (-8, 0, 0)), (.4, (44, 0, 0)), (.75, (20, 0, 0)), (.95, (-6, 0, 0)), (1.48, (4, 0, 0))), "extra_2": cles((0, (4, 0, 0)), (.25, (-8, 0, 0)), (.48, (40, 0, 0)), (.85, (24, 0, 0)), (1.05, (-8, 0, 0)), (1.48, (4, 0, 0)))}, "menu": {"=main_d": cles((0, (-.36, -.20, .72)), (1.0, (-.36, -.20, .72)), (1.3, (-.26, -.34, .98)), (2.2, (-.26, -.34, .98)), (2.7, (-.36, -.20, .72)), (4.2, (-.36, -.20, .72))), "arme": cles((0, (0, 0, 0)), (1.0, (0, 0, 0)), (1.3, (-50, 0, 0)), (1.5, (-50, 0, -40)), (1.75, (-50, 0, 34)), (2.0, (-50, 0, -16)), (2.2, (-50, 0, 0)), (2.7, (0, 0, 0)), (4.2, (0, 0, 0)))}, "ko": {"main_g": cles((0, (0, 0, 0)), (.42, (0, 0, 0)), (.60, (.12, .30, -.06)), (.70, (.12, .24, -.04)), (.80, (.12, .30, -.06)), (1, (.12, .30, -.06))), "extra_1": cles((0, (0, 0, 0)), (.3, (-20, 0, 0)), (1, (-34, 0, 0)))}, "apparition": {"extra_1": cles((0, (60, 0, 0)), (.18, (58, 0, 0)), (.34, (-10, 0, 0)), (.55, (12, 0, 0)), (.8, (0, 0, 0))), "extra_2": cles((0, (40, 0, 0)), (.2, (44, 0, 0)), (.38, (-14, 0, 0)), (.6, (10, 0, 0)), (.8, (0, 0, 0)))}})
if __name__ == "__main__": livrer_plus(P, an)
