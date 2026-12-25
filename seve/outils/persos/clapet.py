"""Clapet, castor charpentier : chapeau de papier plié, dents énormes, crayon à l'oreille, tablier de cuir,
queue en bardeaux, et au poing une scie faite d'une tranche de bois dentée d'acier."""
from atelier_c import *
FIN[0] = .56
P = PersoC("clapet", 1.66)
OA = (-.425, -.055, .455)
squelette(P, bassin=.42, torse=.53, cou=.85, sommet=1.45, epaule=(.205, .01, .765), coude=(.355, .03, .62), poignet=(.445, -.02, .50), main=.15, hanche=(.13, .01, .385), genou=(.15, -.03, .23), cheville=(.16, .03, .085), pointe=.22,
    oeil=(.138, -.235, 1.185), sourcil=(.145, -.33, 1.31), oreille=((.255, .06, 1.27), (.32, .08, 1.40)), queue=[(0, .15, .41), (0, .32, .28), (0, .56, .215), (0, .86, .22)], machoire=((0, -.16, .965), (0, -.34, .93)), canon=(0, -.36, .02))
P.ose("extra_1", P.p_arme + A(0, -.36, .02), P.p_arme + A(0, -.36, .20), "arme")
P.palettes = [   # charpentier ; banquise (scieur de glace) ; pantin (tout en bois verni et feuilles)
    dict(poil=hexa("9c5a30"), poil2=hexa("623520"), fonce=hexa("3a2019"), creme=hexa("eac49a"), nez=hexa("35191a"), iris=hexa("3f9fd0"), blanc=hexa("fffdf6"), cil=hexa("33180f"), dent=hexa("ffdf9a"), dent2=hexa("f0a040"), langue=hexa("e8606a"), chem=hexa("d63a2e"), chem2=hexa("7d1a26"), fil=hexa("ffd98a"), cuir=hexa("d08a3e"), cuir2=hexa("8a4d22"), sangle=hexa("5e3220"), laiton=hexa("f6c04a"), papier=hexa("ecdfc2"), encre=hexa("4a4f66"), bois=hexa("e2a25c"), bois2=hexa("9a5a2c"), ecorce=hexa("6b3d22"), acier=hexa("c3cfde"), acier2=hexa("5f7090"), crayon=hexa("ffc52e"), mine=hexa("2b2030"), bard=hexa("a8764c"), bard2=hexa("5f3d2a"), mousse=hexa("7fa03a"), motif=0),
    dict(poil=hexa("f2f5fb"), poil2=hexa("b4c4e2"), fonce=hexa("5a6fa0"), creme=hexa("ffffff"), nez=hexa("27304f"), iris=hexa("f08a24"), blanc=hexa("fffdf6"), cil=hexa("26305a"), dent=hexa("fff7e4"), dent2=hexa("ffcf8a"), langue=hexa("f07a90"), chem=hexa("243a78"), chem2=hexa("14204c"), fil=hexa("f4f8ff"), cuir=hexa("e8573f"), cuir2=hexa("9c2c33"), sangle=hexa("2b2a4a"), laiton=hexa("e6eef8"), papier=hexa("ffd23e"), encre=hexa("c8791a"), bois=hexa("a6ecff"), bois2=hexa("3fa8e0"), ecorce=hexa("e9fbff"), acier=hexa("d8f4ff"), acier2=hexa("5fb0e0"), crayon=hexa("ff6a4a"), mine=hexa("27304f"), bard=hexa("8fd8f5"), bard2=hexa("3f7fc4"), mousse=hexa("ffffff"), motif=1),
    dict(poil=hexa("e9b774"), poil2=hexa("b8763c"), fonce=hexa("6b3a1e"), creme=hexa("ffe6b8"), nez=hexa("c2352e"), iris=hexa("2fae5a"), blanc=hexa("fffaf0"), cil=hexa("4a2415"), dent=hexa("ffffff"), dent2=hexa("efe2c8"), langue=hexa("c23c3c"), chem=hexa("2f7f58"), chem2=hexa("174a3c"), fil=hexa("ffe08a"), cuir=hexa("8c2f3e"), cuir2=hexa("511a30"), sangle=hexa("f0c060"), laiton=hexa("ffe07a"), papier=hexa("7cc04a"), encre=hexa("e8f08a"), bois=hexa("c8503a"), bois2=hexa("7a2230"), ecorce=hexa("4a1a28"), acier=hexa("ffd86a"), acier2=hexa("c08028"), crayon=hexa("2fb0a0"), mine=hexa("173a3c"), bard=hexa("d8663a"), bard2=hexa("8a2f2a"), mousse=hexa("ffd050"), motif=2)]
def pelage(p, n, L, c, e=34):
    """Mèches ; en bois verni pour le pantin, pailleté de givre pour la banquise."""
    if L["motif"] == 2: g = fil_bois(p, (.15, .1, 1), 52, 4); c = mel(c, c * A(.70, .54, .42), g * .62); return mel(c, c * 1.12 + .03, (1 - g) * .35)
    m = poils(p, n, e); c = mel(c, L["poil2"], ss(.15, .9, m) * .34); return mel(c, np.minimum(c * 1.18 + .03, 1), ss(-.2, -.9, m) * .30)
def joints(p, n, L, c, o, u, l=.006):
    """Le pantin montre ses articulations : une fente sombre autour du membre."""
    return mel(c, L["fonce"] * .7, trait(cote(p, o) @ u, l)) if L["motif"] == 2 else c

# ---------------------------------------------------------------- tête
sc = (.138, -.235, 1.185); r_o = .118
crane = U(.08, ell((0, .02, 1.14), (.318, .285, .262)), miroir(ell((.205, -.085, 1.02), (.175, .175, .148))))
museau = U(.05, ell((0, -.27, 1.055), (.135, .115, .085)), miroir(ell((.072, -.315, 1.020), (.088, .078, .070))))
nuque = U(.02, *[courbe([a, tuple(A(*a) + A(*d) * .55 + A(0, .012, .01)), tuple(A(*a) + A(*d))], [.075, .05, .008]) for a, d in (((0, .22, 1.02), (.02, .17, -.10)), ((.12, .20, 1.0), (.09, .15, -.09)), ((-.12, .20, 1.0), (-.10, .14, -.11)), ((.06, .25, 1.13), (.03, .13, -.09)), ((-.07, .25, 1.12), (-.05, .14, -.07)))])
joues = miroir(U(.03, courbe([(.30, -.03, 1.06), (.41, .01, 1.03), (.475, .07, 1.06)], [.085, .055, .008]), courbe([(.29, -.02, .97), (.385, .02, .91), (.445, .09, .895)], [.085, .055, .008]), courbe([(.22, .0, .91), (.29, .03, .845), (.33, .10, .815)], [.07, .045, .008])))
bouche_ = courbe([(-.175, -.235, 1.030), (-.120, -.345, .968), (-.03, -.390, .965), (0, -.392, .985), (.03, -.390, .965), (.120, -.345, .968), (.175, -.235, 1.030)], [.005, .012, .014, .012, .014, .012, .005])
cavite = ell((0, -.25, .945), (.105, .13, .040))
tete = S(.016, S(.03, U(.045, U(.045, crane, museau), joues, nuque), miroir(ell(sc, (.112, .121, .127)))), bouche_, cavite)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n); c = mel(L["poil"], L["poil2"], ss(1.22, 1.42, z + .03 * m) * .6 + ss(.10, .30, y) * .4); c = mel(c, L["fonce"], ss(.075, .02, x + .02 * m) * ss(.0, .12, y) * .55); c = pelage(p, n, L, c)
    mus = ss(1.0, .86, np.hypot(x / .200, (z - 1.025) / .115) + .04 * m) * ss(-.16, -.24, y); c = mel(c, L["creme"], mus); c = mel(c, L["creme"], ss(.965, .925, z + .02 * m) * ss(.02, -.05, y) * .85)
    c = mel(c, L["creme"], (1 - ss(.146, .170, np.hypot(x - .150, z - 1.195) + .006 * m)) * (y < -.05) * .75); c = mel(c, L["poil2"], ss(.030, .012, x) * ss(1.12, 1.18, z) * (y < 0) * .7)
    c = mel(c, L["langue"] * A(1, .85, .85) + .12, ss(.085, .02, np.hypot(x - .285, (z - 1.035) * 1.2)) * (y < 0) * (.5 if L["motif"] != 2 else .9))
    for i in range(4): c = mel(c, L["fonce"], (1 - ss(.005, .009, np.hypot(x - .085 - .026 * (i % 2) - .012 * i, z - 1.030 + .017 * (i - 1)))) * (y < -.28) * .85)
    c = mel(c, L["cil"], ss(.004, -.004, bouche_(p)) * (y < -.2) * .9); c = mel(c, L["langue"] * .35, ss(.010, .0, cavite(p)))
    return mel(c, L["fonce"] * .8, trait(z - .885 - .1 * y, .006) * (L["motif"] == 2) * (y < .15))
P.piece("tete", mailler(tete, (-.55, -.48, .76), (.55, .48, 1.44), 2900), "tete", p_tete)
P.piece("truffe", mailler(U(.02, ell((0, -.392, 1.108), (.060, .036, .034)), ell((0, -.396, 1.080), (.026, .028, .026))), (-.09, -.46, 1.03), (.09, -.33, 1.17), 200), "tete", "nez", mat=.95)
def incisives(p): x = np.abs(p[..., 0]) - .043; b = boite((0, -.392, .905), (.039, .017, .078), .013, rot(-7, 0, 0)); return b(np.stack([x + .0, p[..., 1] + 1.2 * x * x, p[..., 2]], -1))
P.piece("dents", mailler(incisives, (-.11, -.45, .79), (.11, -.33, 1.01), 330), "tete", lambda p, n, L: mel(mel(L["dent"], L["dent2"], ss(.93, .99, p[:, 2]) * .8), L["dent2"], trait(np.abs(p[:, 0]) - .050 + .1 * (p[:, 2] - .9), .010) * .35), mat=.85, occ=.35, lum=.05)
mach = S(.010, U(.03, cone((0, -.15, .925), (0, -.30, .915), .100, .060), ell((0, -.19, .915), (.135, .10, .045))), ell((0, -.26, .962), (.088, .11, .032)))
P.piece("machoire", mailler(mach, (-.2, -.42, .80), (.2, -.02, 1.03), 330), "machoire", lambda p, n, L: mel(pelage(p, n, L, np.broadcast_to(L["creme"], p.shape)), mel(L["langue"], L["langue"] * .5, ss(-.25, -.17, p[:, 1])), ss(.25, .6, n[:, 2]) * (np.hypot(p[:, 0] / .092, (p[:, 1] + .26) / .11) < 1.02)))
yeux(P, sc, r_o, ouvert=52, penche=12, sx=.92, gros=.66, pup=.36, paup=lambda p, n, L: pelage(p, n, L, np.broadcast_to(L["poil"], p.shape)))
sourcil(P, [(.052, 1.292), (.130, 1.338), (.225, 1.320)], [.020, .031, .012], "fonce", sur=U(.02, tete, miroir(ell(sc, .126))), e=.012)
ore = S(.012, ell((.292, .06, 1.300), (.078, .042, .082), rot(0, 26, 0)), ell((.300, .012, 1.302), (.050, .034, .054), rot(0, 26, 0)))
P.piece2("oreille", mailler(ore, (.17, -.02, 1.18), (.42, .14, 1.42), 300), (["tete", "oreille_{c}"], .04), lambda p, n, L: mel(pelage(p, n, L, np.broadcast_to(L["poil2"], p.shape)), L["creme"] * A(1, .82, .78), ss(.052, .040, np.hypot(np.abs(p[:, 0]) - .300, p[:, 2] - 1.302)) * (n[:, 1] < -.1)))
# crayon coincé sur l'oreille droite
ca, cb = A(-.355, -.215, 1.235), A(-.325, .185, 1.335); cu = norm(cb - ca); Rc = base(cu, A(0, 0, 1))[:, [1, 2, 0]]
def p_cray(p, n, L): t = (p - ca) @ cu; q = (p - ca) @ Rc; a = np.arctan2(q[:, 1], q[:, 0]); c = mel(L["crayon"], L["crayon"] * .72, ss(-.2, .2, np.sin(a * 3)) * .6); c = mel(c, L["bois"] * 1.1, ss(.074, .066, t + .008 * np.sin(a * 6))); c = mel(c, L["mine"], ss(.030, .024, t)); c = mel(c, L["acier"], ss(.352, .356, t)); return mel(c, L["langue"], ss(.378, .382, t))
P.piece("crayon", tour([(0, 0), (.006, .004), (.027, .072), (.027, .352), (.030, .356), (.030, .376), (.027, .380), (.024, .410), (0, .414)], 6, ca, Rc), "tete", p_cray, mat=.6, dens=1.3)
# chapeau de papier plié : coque à deux pentes, bord relevé en pointe
HC = A(.01, .035, 1.345); RH = rot(-9, 9, 6); LH, WH = .395, .225; RR = (LH * LH + WH * WH) / (2 * WH)
def lentille(q, e=0.0): return np.hypot(np.abs(q[..., 1]) + RR - WH, q[..., 0]) - RR - e
def coque(p): q = (p - HC) @ RH; x, y, z = np.abs(q[..., 0]), np.abs(q[..., 1]), q[..., 2]; f1 = (x + (z - .05) * 1.30 - .335) * .61; f2 = (y + (z - .05) * .94 - .215) * .73; k = .012; m = np.maximum(f1, f2) + np.maximum(k - np.abs(f1 - f2), 0) ** 2 / (4 * k); return np.maximum(np.maximum(m, .005 - z), lentille(q, .004 + .05 * np.clip(q[..., 2], 0, .1)))
def bord_c(u, v):
    """Bord replié : contour en amande, évasé, relevé aux deux pointes."""
    s = (u * 4) % 4; x = LH * (np.cos(np.pi * s / 2)); sg = 1 if s < 2 else -1; y = sg * (np.sqrt(max(RR * RR - x * x, 0)) - (RR - WH)); z = -.062 + .055 * max(abs(x) - .16, 0) / .24 + v * (.128 + .115 * (abs(x) / LH) ** 2.2); e = 1 + .10 * v
    return HC + RH @ A(x * (1 + .05 * v), (y + sg * .008) * e, z)
bo = nappe(bord_c, 36, 4, .016, ferme=True)
def p_pap(p, n, L, b=False):
    q = (p - HC) @ RH; x, y, z = q[:, 0], q[:, 1], q[:, 2]; c = mel(L["papier"], L["papier"] * A(.70, .68, .76), ss(.14, .02, z) * (not b) * .85 + ss(.35, .0, np.abs(x)) * .12 * b); c = mel(c, np.minimum(L["papier"] * 1.12 + .02, 1), ss(.045, .07, z - .10 * (np.abs(x) / LH) ** 2.2) * b)
    pli = np.maximum(trait(x, .0045) * (not b), trait(np.abs(x) - .185 - .5 * z * b, .004)); c = mel(c, L["papier"] * .55, pli * .8)
    if L["motif"] == 2: v = nervures(np.stack([z * 4 - .2, x * 1.2 + .5, x, x], 1), 7); return mel(mel(c, c * .6, ss(-.05, .3, bruit(p, 14, 3)) * .5), L["encre"], v * .8)
    if L["motif"] == 1: return mel(c, L["encre"], np.maximum(trait(z - .040 * b - .03, .0035) * tirets(x, .022), trait(np.abs(x) - .165, .0035) * tirets(z, .022)) * .9)
    co = ((x + .03) / .105) % 1; li = trait(((z * 62) % 1) - .5, .17) * tirets(x + .03 * np.sin(np.floor(z * 62) * 5.1), .017, .74) * (co > .07) * (co < .93); im = b * (np.maximum(np.abs(np.abs(x + .02) - .06) - .035, np.abs(z - .006) - .024) < 0); ti = b * (np.abs(z - .046) < .011) * (np.abs(x) < .15) * tirets(x, .026, .78)
    return mel(mel(mel(c, L["encre"], li * .55 * (1 - ti) * (np.abs(z - .046) > .016)), mel(L["encre"], c, .35 + .3 * np.sin(x * 160)), im), L["encre"], ti)
P.piece("chapeau", mailler(coque, HC - A(.42, .30, .10), HC + A(.42, .30, .34), 420), "tete", p_pap, mat=.15); P.piece("bord", bo, "tete", lambda p, n, L: p_pap(p, n, L, True), mat=.15)

# ---------------------------------------------------------------- corps, chemise à carreaux
ve, po = ((0, -.02, .53), (.238, .205, .215)), ((0, .0, .745), (.205, .165, .150)); cp = corps(P, ve, po, bras=(.080, .070, .064), jambes=(.112, .092, .082), k=.055)
E_, C_, M_ = (A(*P.J[k]) for k in ("epaule", "coude", "poignet")); ua = norm(M_ - C_); ub = norm(C_ - E_)
def reg_c(p): q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); b = q[..., 0] > .27; return np.maximum.reduce([np.where(b, -1, .42 - q[..., 2]), (q - C_) @ ua - .030, q[..., 2] - .865])
P.piece("corps", mailler(rentre(cp, reg_c, .02), (-.52, -.27, .03), (.52, .25, .90), 1250), OS_CORPS, lambda p, n, L: joints(p, n, L, mel(pelage(p, n, L, mel(L["poil"], L["poil2"], ss(.36, .18, p[:, 2]) * .4)), L["fonce"], ss(.17, .12, p[:, 2]) * .7), P.J["genou"], A(0, 0, 1)))
def p_chem(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; bra = ss(.215, .245, x) * (z < .84); q = np.stack([x, y, z], 1); a_t, b_t = np.arctan2(p[:, 0], -y) * .21, z; a_b, b_b = np.arctan2((q - E_) @ np.cross(ub, A(0, 1, 0)), (q - E_)[:, 1]) * .085, (q - E_) @ ub
    c = mel(L["chem"], L["chem2"], ss(.60, .44, z) * (x < .24) * .35)
    if L["motif"] == 0:
        l1, f1 = tartan(a_t + .02, b_t + .01, .092); l2, f2 = tartan(a_b, b_b, .092); l, f = mel(l1[:, None], l2[:, None], bra)[:, 0], mel(f1[:, None], f2[:, None], bra)[:, 0]; c = mel(c, L["chem2"], l * .78); c = mel(c, L["fil"], f * .55)
    elif L["motif"] == 1:   # jacquard de flocons
        u, v = np.where(bra > .5, a_b, a_t) / .070, np.where(bra > .5, b_b, b_t) / .070; r = np.floor(v) % 3; du, dv = np.abs((u % 1) - .5), np.abs((v % 1) - .5); et = np.maximum.reduce([trait(du, .06) * (dv < .36), trait(dv, .06) * (du < .36), trait(du - dv, .07) * (np.maximum(du, dv) < .30)]); zg = trait(np.abs(((u * 2) % 1) - .5) - ((v % 1) - .25), .10); c = mel(c, L["fil"], np.where(r == 0, et, np.where(r == 1, zg, ss(.16, .10, np.hypot(((u * 2) % 1) - .5, dv)))))
    else:   # marqueterie de losanges
        u, v = np.where(bra > .5, a_b, a_t) / .075, np.where(bra > .5, b_b, b_t) / .11; s = (np.floor(u + v) + np.floor(u - v)) % 2; e = np.minimum(np.abs(((u + v) % 1) - .5), np.abs(((u - v) % 1) - .5)); c = mel(mel(L["chem"], L["cuir"] * 1.1, s), L["fil"], ss(.45, .49, 1 - np.minimum(((u + v) % 1), 1 - ((u + v) % 1)) - .5 + .0) * 0 + ss(.05, .02, np.minimum(np.minimum((u + v) % 1, 1 - (u + v) % 1), np.minimum((u - v) % 1, 1 - (u - v) % 1)))); c = mel(c, c * .72, fil_bois(p, (.3, .1, 1), 60, 8) * .5)
    return mel(c, c * .6, ss(.03, .0, reg_c(p) + .024) * 0 + ss(.2, .9, bruit(p, 24, 3)) * .18)
P.piece("chemise", mailler(coquille(cp, .024, reg_c, .012), (-.47, -.27, .37), (.47, .25, .90), 1250), OS_CORPS, p_chem, mat=.12)
k = C_ + ua * .030; P.piece2("revers", mailler(I(.006, gonfle(cone(k - ua * .03, k + ua * .03, .090, .094), .0), lambda p: np.abs((p - k) @ ua) - .030), k - .15, k + .15, 210), ["avant_bras_{c}"], lambda p, n, L: mel(mel(L["chem2"], L["chem"], .35), L["fil"], trait((cote(p, k) @ ua) - .016, .004) * .7))
P.piece("colv", mailler(U(.012, tore((0, .005, .865), .150, .034, (0, -.22, 1), 1.0), miroir(courbe([(.03, -.165, .845), (.085, -.185, .800), (.125, -.165, .765)], [.030, .034, .012], ((0, 1, 0), .5)))), (-.22, -.24, .73), (.22, .21, .93), 420), "torse", lambda p, n, L: mel(L["chem"], L["chem2"], ss(.2, -.6, n[:, 2]) * .8))
# ---------------------------------------------------------------- tablier de cuir
ft = U(.07, gonfle(ell(*ve), .036), gonfle(ell(*po), .038), ell((0, -.025, .37), (.222, .215, .15)))
def larg(z): return np.interp(z, [.24, .27, .33, .50, .62, .70, .80], [.10, .16, .195, .205, .185, .125, .110])
def reg_t(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; return np.maximum.reduce([x - larg(z), .262 - z, z - .800, y + .02])
def p_tab(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; r = reg_t(p); c = mel(L["cuir"], L["cuir2"], ss(.62, .30, z) * .45 + usure(p, 15, 3) * .22); c = mel(c, np.minimum(L["cuir"] * 1.28 + .04, 1), ss(.55, .9, bruit(p, 21, 12)) * .5); c = mel(c, L["cuir2"] * .7, ss(-.012, -.004, r) * .85); s = trait(r + .024, .0032) * tirets(x * 1.0 + z, .022); c = mel(c, L["fil"], s * .9)
    pc = np.maximum(np.abs(x + .005) - .115, np.maximum(z - .455, .335 - z)); c = mel(c, L["cuir2"] * .75, trait(pc, .005)); c = mel(c, L["fil"], trait(pc + .013, .0028) * tirets(x + z, .020) * .9); c = mel(c, L["cuir2"] * .8, trait(x - .02, .0035) * (pc < 0)); c = mel(c, L["cuir2"], ss(.0, -.004, pc) * .22)
    if L["motif"] == 0: c = mel(c, L["cuir2"] * .8, (ss(.020, .014, np.abs(np.hypot(x + .10, z - .60) - .030) * 2 + 0) * .0 + sum(ss(1, .7, np.hypot((x - a) / b, (z - d) / b)) for a, b, d in ((.12, .028, .56), (-.13, .020, .50), (.07, .016, .62))) * .45))
    if L["motif"] == 1: q = np.abs(((np.stack([x, z], 1) @ A(1, 1)) * 9) % 1 - .5); c = mel(c, L["fil"], ss(.03, .0, np.abs(z - .60 - .02 * np.cos(x * 60)) - .006) * .95)
    if L["motif"] == 2: h = np.hypot(np.abs(x) * .9 + .0, z - .635); th = np.arctan2(z - .635, x); c = mel(c, L["fil"], np.maximum(trait(h - .050 - .014 * np.cos(th * 6), .006), ss(.016, .012, h)))
    return c
P.piece("tablier", mailler(coquille(ft, .014, reg_t, .010), (-.26, -.31, .22), (.26, .02, .84), 900), (["bassin", "torse", "cuisse_g", "cuisse_d"], .07), p_tab, mat=.45)
def sangles(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; f = gonfle(U(.05, ell(*ve), ell(*po), miroir(cone(E_ * A(.6, 1, 1), E_, .095, .085))), .036)(p); ta = np.abs(z - .600) - .024; ep = np.abs((p * A(1, 1, 1) - A(0, 0, .60))[..., 0] * np.where(y > .02, 1, 0) * 0 + x - np.where(y > 0, .105 - .30 * (z - .85), .100)) - .021; ep = np.maximum(ep, .60 - z); s = np.where(y < -.03, np.where(z > .765, ep, np.maximum(ta, larg(z) - .02 - x)), np.minimum(ta, ep)); return np.maximum(np.abs(f) - .011, s * .9)
P.piece("sangles", mailler(sangles, (-.32, -.29, .52), (.32, .28, .96), 900, pas=.0085), (["bassin", "torse"], .05), lambda p, n, L: mel(L["sangle"], np.minimum(L["sangle"] * 1.7 + .05, 1), ss(.3, 1, bruit(p, 40, 2)) * .5), mat=.4)
nd = A(0, .225, .600); P.piece("noeud", mailler(U(.010, ell(nd, (.034, .028, .030)), miroir(U(.006, courbe([nd, nd + A(.075, .03, .055), nd + A(.135, .025, .015), nd + A(.07, .025, -.02), nd], [.017, .021, .023, .019, .014], ((0, 1, 0), .8)), courbe([nd, nd + A(.045, .035, -.07), nd + A(.075, .035, -.150)], [.018, .022, .024], ((0, 1, 0), .5))))), nd - A(.19, .06, .19), nd + A(.19, .09, .10), 420), "bassin", "sangle", mat=.4)
for x, z in ((.090, .775), (-.090, .775)): q = A(*face(ft, x, z, .020)); P.piece("rivet", bille(q, (.018, .012, .018), 8, 5), "torse", "laiton", mat=.95)
# outils de la poche : ciseau, mètre pliant, bout de craie bleue
fp = lambda x, z, e=.012: A(*face(gonfle(ft, .014), x, z, e))
o1 = fp(-.070, .445); P.piece("ciseau", tour([(0, .115), (.016, .112), (.023, .09), (.018, .045), (.021, .015), (.014, .005), (.014, -.05), (0, -.05)], 8, o1, rot(-6, 7, 0)), "bassin", lambda p, n, L: mel(L["bois2"], L["laiton"], ss(.020, .014, np.abs((p - o1)[:, 2] - .008))), mat=.7)
o2 = fp(.062, .450); P.piece("metre", mailler(U(.002, boite(o2 + A(-.013, .004, .028), (.012, .008, .068), .004, rot(-6, -4, 0)), boite(o2 + A(.013, -.002, .020), (.012, .008, .068), .004, rot(-6, 5, 0))), o2 - A(.06, .05, .06), o2 + A(.06, .05, .12), 150), "bassin", lambda p, n, L: mel(L["crayon"], L["mine"], trait((((p - o2)[:, 2] * 62) % 1) - .5, .13) * (np.abs((p - o2)[:, 0]) > .012)), mat=.5)
# maillet à la hanche gauche
mo = A(.262, .015, .470); Rm = rot(4, 8, 0); P.piece("maillet_m", tube([mo + Rm @ A(0, 0, .06), mo + Rm @ A(0, 0, -.05), mo + Rm @ A(0, 0, -.20)], [.016, .014, .017], 7, 2), "bassin", "bois2"); P.piece("maillet", mailler(S(.004, boite(mo + Rm @ A(0, 0, .085), (.046, .076, .044), .020, Rm), lambda p: 1.0 + 0 * p[..., 0]), mo - A(.1, .13, .0), mo + A(.1, .13, .18), 190), "bassin", lambda p, n, L: mel(mel(L["bois"], L["bois2"], fil_bois(p, (0, 1, 0), 80, 3) * .7), L["acier2"], ss(.050, .054, np.abs(((p - mo) @ Rm)[:, 1])) * ss(.066, .062, np.abs(((p - mo) @ Rm)[:, 1]))), mat=.4)
# ---------------------------------------------------------------- mains, pieds palmés
main_c(P, .116, 3, 640, peint=lambda p, n, L: pelage(p, n, L, mel(L["fonce"], L["poil2"], .25 + ss(-.2, 1, n[:, 2]) * .65)))
fpi, b, h = pied(P, .125, .25, .085, 3, .03); C = A(*P.J["cheville"]); palme = I(.02, ell((C[0] + .008, -.135, .022), (.135, .115, .026)), plan((0, 0, .004), (0, 0, -1)))
P.piece2("pied", mailler(U(.012, fpi, palme), A(*b) - A(.05, .06, 0), A(*h) + A(.05, 0, 0), 520), "pied_{c}", lambda p, n, L: mel(mel(L["fonce"], L["poil2"], ss(.3, 1, n[:, 2]) * .45), L["fonce"] * .62, trait(np.sin((np.abs(p[:, 0]) - C[0]) * 47), .22) * (p[:, 1] < -.10) * .8 + ss(.02, .008, p[:, 2])))
# ---------------------------------------------------------------- queue en bardeaux
yc = np.linspace(.10, 1.06, 60); zc = np.interp(yc, [.10, .16, .26, .36, .50, .70, .88, 1.06], [.44, .40, .315, .262, .222, .205, .215, .255]); zc = ndimage.gaussian_filter1d(zc, 2.5, mode="nearest"); PAS = .105
def larq(y): return np.where(y < .66, np.interp(y, [.10, .24, .36, .50, .66], [.075, .085, .155, .215, .238]), .238 * np.sqrt(np.clip(1 - (np.clip(y - .66, 0, 1) / .385) ** 2.4, 0, 1)))
def rang(x, y): return (y + .9 * x * x - .30) / PAS
def queue(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]; d = z - np.interp(y, yc, zc); w = np.maximum(larq(y), .004); r = rang(x, y); u = np.where(r > 0, r % 1, 0); t = np.where(y < .30, np.interp(y, [.10, .22, .30], [.075, .055, .030]), .020 + .017 * u + .012 * (1 - ss(.30, .5, y))); return np.maximum((np.hypot(x / w, d / t) - 1) * np.minimum(t, w) * .9, np.maximum(y - 1.043, .10 - y))
def p_queue(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; r = rang(x, y); i = np.floor(r); u = r - i; co = x / .095 + .5 * (i % 2); j = np.floor(co); g = np.abs(co - j - .5); h = np.sin(i * 12.99 + j * 78.2) * 43758.5; h = h - np.floor(h); c = mel(L["bard"], L["bard2"], h * .55); c = mel(c, np.minimum(c * 1.25 + .03, 1), ss(.55, .95, u) * .45); c = mel(c, c * .62, fil_bois(p, (0, 1, 0), 95, 2) * .55); c = mel(c, L["bard2"] * .45, np.maximum(ss(.455, .485, g), ss(.10, .0, u) * .9)); c = mel(c, L["mousse"], ss(.35, .8, bruit(p, 17, 31)) * ss(.25, .0, u) * .75)
    return mel(pelage(p, n, L, mel(L["poil"], L["poil2"], .4)), c, ss(.285, .325, y + .010 * np.sin(x * 70)))
P.piece("queue", mailler(queue, (-.27, .08, .10), (.27, 1.07, .54), 1500, pas=.0095), ["bassin", "queue_1", "queue_2", "queue_3"], p_queue, mat=.18)
# ---------------------------------------------------------------- la scie : fourche de bois, moyeu de laiton, tranche d'arbre dentée
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z)); AX = A(*X(0, -.36, .02)); RL_ = .235; ND = 15
man = U(.012, courbe([X(0, .15, -.02), X(0, .06, .0), X(0, -.06, .005), X(0, -.125, .015)], [.036, .030, .030, .038]), ell(X(0, .165, -.025), (.044, .034, .044)))
fou = U(.012, *[courbe([X(0, -.11, .02), X(0, -.15, .02 + s * .050), X(0, -.24, .02 + s * .062), X(0, -.375, .02 + s * .056)], [.034, .032, .029, .032], ((0, 0, 1), .62)) for s in (-1, 1)])
def p_man(p, n, L): q = p - O; c = mel(L["bois2"], L["ecorce"], fil_bois(p, (0, 1, 0), 70, 5) * .7); c = mel(c, L["sangle"], ss(.075, .066, np.abs(q[:, 1] - .01)) * (np.abs(q[:, 2]) < .06)); return mel(c, L["sangle"] * 1.6 + .04, trait(((q[:, 1] * 42 + q[:, 0] * 9) % 1) - .5, .10) * ss(.075, .066, np.abs(q[:, 1] - .01)) * .8)
P.piece("manche", mailler(U(.02, man, fou), X(-.09, -.46, -.12), X(.09, .22, .15), 760), "arme", p_man, mat=.45)
P.piece("moyeu", tour([(0, .072), (.020, .070), (.032, .058), (.034, .046), (.030, .0), (.034, -.046), (.030, -.062), (0, -.066)], 12, AX, None), "arme", "laiton", mat=1.0)
def p_lame(p, n, L):
    q = p - AX; d = np.hypot(q[:, 0], q[:, 1]); a = np.arctan2(q[:, 1], q[:, 0]); dd = d + .006 * np.sin(a * 3 + 1) + .003 * np.sin(a * 7); c = mel(L["bois"], L["bois2"], ss(.2, .9, np.sin(dd * 290)) * .60 + ss(.06, .02, d) * .35); c = mel(c, L["bois2"] * .7, trait(np.sin(a * 2.5 + .8), .030) * ss(.02, .10, d) * ss(.165, .14, d) * .9)
    c = mel(c, L["ecorce"], ss(.166, .171, d) * ss(.186, .181, d)); m = mel(L["acier2"], L["acier"], ss(-.3, .8, np.sin(a * ND + d * 60)) * .8 + .2); c = mel(c, m, ss(.180, .186, d)); 
    for k_ in range(5): t = k_ * PI2 / 5 + .3; c = mel(c, L["laiton"], ss(.014, .010, np.hypot(q[:, 0] - .174 * np.cos(t), q[:, 1] - .174 * np.sin(t))))
    return c
P.piece("lame", mailler(disque(AX, np.eye(3), RL_, .021, .010, ND, .042, .28), AX - A(.26, .26, .05), AX + A(.26, .26, .05), 1050, pas=.0062), "extra_1", p_lame, mat=.7, dens=1.35, lum=.04)
P.ressorts = ["oreille_g", "oreille_d", "queue_1", "queue_2", "queue_3"]

# ---------------------------------------------------------------- gestes
an = AnimC(P, dict(main_d=(-.35, -.23, .66), main_g=(.37, -.13, .54), arme=(10, 14, 20), torse=(4, 0, -9), tete=(-11, 0, 8), pied_g=(.03, -.05, 0, 0, 12), pied_d=(-.03, .06, 0, 0, 18), queue=(4, 0, 0)))
tour_ = lambda t0, t1, n=1: cles((t0, (0, 0, 0)), (t1, (0, 0, -360 * n)))
TC = .42; an.course(T=TC, foulee=.54, appui=.33, haut=.16, rebond=.058, penche=13, roulis=9, lacet=13, bassin=-.045, plus={"main_g": lambda t: A(.01, .15 * np.sin(PI2 * t / TC + .6), .05), "arme": onde((5, 5, 6), TC, .1), "extra_1": lambda t: A(0, 0, -360 * t / TC), "queue": lambda t: A(17, 0, 0)})
# Tir : lancer de disque, bras armé derrière l'épaule, la lame part à 0,067 s ; il la rattrape au vol
TT = .62
an.clip("tir", TT, {"main_d": cles((0, (-.10, .24, .24)), (.030, (-.08, .22, .28)), (.067, (.14, -.22, .20)), (.10, (.22, -.22, .12)), (.17, (.26, -.10, .02)), (.30, (.10, -.05, .10)), (.40, (.02, -.12, .20)), (.445, (.00, -.10, .19)), (.49, (-.04, .06, .15)), (TT, (0, 0, 0))), "arme": cles((0, (-20, 30, -70)), (.030, (-14, 34, -78)), (.067, (0, -8, 6)), (.10, (4, -14, 44)), (.17, (10, -10, 56)), (.30, (0, 0, 20)), (.40, (-12, 0, 0)), (.445, (-10, 0, 0)), (.49, (-26, 0, -10)), (TT, (0, 0, 0))),
    "torse": cles((0, (-9, 0, -30)), (.030, (-7, 0, -32)), (.067, (13, 0, 20)), (.11, (18, 0, 32)), (.20, (13, 0, 26)), (.40, (-2, 0, 0)), (.49, (-9, 0, -7)), (TT, (0, 0, 0))), "tete": cles((0, (6, 0, 24)), (.067, (-8, 0, -14)), (.12, (-10, 0, -24)), (.25, (-8, 0, -18)), (.40, (2, 0, 0)), (.49, (5, 0, 5)), (TT, (0, 0, 0))), "main_g": cles((0, (-.06, -.14, .18)), (.067, (.05, .12, .04)), (.13, (.07, .16, .0)), (.30, (.03, .04, .04)), (TT, (0, 0, 0))), "bassin": cles((0, (0, .03, -.02, 0, 0, -8)), (.067, (0, -.04, -.03, 4, 0, 8)), (.2, (0, -.03, -.02, 3, 0, 6)), (.49, (0, .03, -.01, -3, 0, 0)), (TT, (0,) * 6)),
    "extra_1": cles((0, (0, 0, 40)), (.09, (0, 0, -140)), (.38, (0, 0, -140)), (TT, (0, 0, -360))), "machoire": cles((0, 6), (.06, 24), (.2, 8), (.38, 4), (.46, 16), (TT, 0)), "sourcil": cles((0, (-.006, 8, 0)), (.07, (-.014, 14, 0)), (.32, (.016, -5, 0)), (.46, (-.004, 6, 0)), (TT, (0, 0, 0))), "paupiere": cles((0, (.1, .1)), (.06, (.45, .3)), (.2, (0, 0)), (.44, (.0, .0)), (.48, (.5, .5)), (TT, (0, 0))), "oreille": ressort(.05, (32, 0, 0), 4, 6), "queue": som(ressort(.05, (-30, 0, 16), 3.4, 5), ressort(.44, (16, 0, 0), 4, 7))})
escamote(an, "tir", "extra_1", cles((0, 1), (.070, 1), (.095, .001), (.405, .001), (.445, 1.18), (.50, .95), (.56, 1), (TT, 1)))
# Barrage : il bondit, retombe des deux poings, et sa queue claque le sol à 0,42 s
SB = .98
an.clip("super", SB, {"racine": cles((0, (0,) * 6), (.17, (0,) * 6), (.29, (0, -.05, .30, 0, 0, 0)), (.34, (0, -.07, .29, 0, 0, 0)), (.42, (0, -.10, 0, 0, 0, 0)), (.70, (0, -.10, 0, 0, 0, 0)), (.86, (0, 0, 0, 0, 0, 0)), (SB, (0,) * 6)), "*etire": cles((0, 1), (.15, .87), (.26, 1.12), (.37, 1.04), (.415, 1.06), (.46, .84), (.58, 1.03), (.70, 1), (SB, 1)),
    "bassin": cles((0, (0,) * 6), (.15, (0, .02, -.13, 16, 0, 0)), (.28, (0, 0, .03, -12, 0, 0)), (.42, (0, .05, -.06, 14, 0, 0)), (.46, (0, .06, -.17, 22, 0, 0)), (.66, (0, .05, -.15, 20, 0, 0)), (.86, (0, 0, .0, -2, 0, 0)), (SB, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.15, (20, 0, 6)), (.28, (-24, 0, 9)), (.35, (-20, 0, 9)), (.43, (26, 0, 9)), (.48, (33, 0, 9)), (.66, (29, 0, 9)), (.86, (-5, 0, 0)), (SB, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.15, (-10, 0, 0)), (.28, (-8, 0, -6)), (.44, (-22, 0, -8)), (.50, (-34, 0, -8)), (.66, (-34, 0, -8)), (.86, (4, 0, 0)), (SB, (0, 0, 0))),
    "main_d": cles((0, (0, 0, 0)), (.15, (.06, .12, .02)), (.28, (.12, -.04, .66)), (.35, (.12, .02, .68)), (.425, (.13, -.20, .06)), (.47, (.13, -.20, .01)), (.66, (.13, -.20, .03)), (.86, (0, 0, .03)), (SB, (0, 0, 0))), "main_g": cles((0, (0, 0, 0)), (.15, (-.03, .06, .06)), (.21, (.05, -.16, .34)), (.28, (-.12, -.10, .74)), (.35, (-.12, -.04, .76)), (.425, (-.13, -.28, .12)), (.47, (-.13, -.28, .07)), (.66, (-.13, -.28, .09)), (.86, (0, 0, .03)), (SB, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.15, (-10, 0, 0)), (.28, (-70, -10, -10)), (.35, (-78, -10, -10)), (.43, (-50, -10, -14)), (.50, (-62, -10, -14)), (.66, (-60, -10, -14)), (.86, (6, 0, 0)), (SB, (0, 0, 0))), "extra_1": cles((0, (0, 0, 0)), (.16, (0, 0, 60)), (.42, (0, 0, -500)), (.8, (0, 0, -720)), (SB, (0, 0, -720))),
    "pied_g": cles((0, (0,) * 5), (.18, (0, 0, 0, 14, 0)), (.24, (0, 0, 0, 40, 0)), (.32, (.03, .06, .04, 50, 0)), (.42, (.05, -.05, 0, 0, 6)), (.68, (.05, -.05, 0, 0, 6)), (.78, (.02, -.02, .05, 10, 0)), (.86, (0,) * 5), (SB, (0,) * 5)), "pied_d": cles((0, (0,) * 5), (.18, (0, 0, 0, 14, 0)), (.24, (0, 0, 0, 40, 0)), (.32, (-.03, .02, .10, 36, 0)), (.42, (-.05, .03, 0, 0, 6)), (.74, (-.05, .03, 0, 0, 6)), (.84, (-.02, .01, .05, 10, 0)), (.92, (0,) * 5), (SB, (0,) * 5)),
    "queue": cles((0, (0, 0, 0)), (.15, (-12, 0, 0)), (.28, (26, 0, 0)), (.36, (76, 0, 0)), (.43, (-14, 0, 0)), (.50, (10, 0, 0)), (.58, (-10, 0, 0)), (.86, (4, 0, 0)), (SB, (0, 0, 0))), "queue_bout": cles((0, (0, 0, 0)), (.28, (8, 0, 0)), (.38, (24, 0, 0)), (.44, (2, 0, 0)), (.52, (8, 0, 0)), (.62, (0, 0, 0)), (SB, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.24, (30, 0, 0)), (.40, (-34, 0, 0)), (.50, (26, 0, 0)), (.64, (-8, 0, 0)), (SB, (0, 0, 0))), "machoire": cles((0, 0), (.15, 3), (.28, 24), (.45, 28), (.62, 12), (SB, 0)), "sourcil": cles((0, (0, 0, 0)), (.2, (-.012, 14, 0)), (.64, (-.014, 16, 0)), (SB, (0, 0, 0))), "paupiere": cles((0, (0, 0)), (.40, (.1, .1)), (.44, (.6, .6)), (.56, (.2, .2)), (SB, (0, 0)))})
# Émote : gigue des bûcherons, talon, talon, tour de lame sur le doigt, claquement de queue en mesure
TE = 2.0; b4 = lambda t, d=0.0: np.cos(PI2 * 4 * (t / TE - d)); s1 = lambda t, d=0.0: np.sin(PI2 * (t / TE - d)); s2 = lambda t, d=0.0: np.sin(PI2 * 2 * (t / TE - d))
an.clip("emote", TE, {"bassin": lambda t: A(.050 * s2(t), 0, -.045 - .030 * b4(t), 4, 7 * s2(t), 12 * s1(t)), "torse": lambda t: A(-2 + 6 * b4(t, .03), -8 * s2(t, .02), -12 * s1(t, .03)), "tete": lambda t: A(-8 - 7 * b4(t, .06), 8 * s2(t, .06), 14 * s1(t, .05)),
    "pied_g": lambda t: (lambda k: A(.03 + .10 * k, -.13 * k, .10 * np.sin(np.pi * min(1, k)) * (k < .98) * .6 + .03 * k, -26 * k, 16 * k))(max(0, s2(t)) ** .7), "pied_d": lambda t: (lambda k: A(-.03 - .10 * k, -.16 * k, .10 * np.sin(np.pi * min(1, k)) * (k < .98) * .6 + .03 * k, -26 * k, 16 * k))(max(0, -s2(t)) ** .7),
    "=main_d": lambda t: A(-.44, -.13, 1.02 + .05 * b4(t, .05)), "=arme": lambda t: A(-66 + 9 * b4(t, .08), 8 * s2(t), -24), "extra_1": lambda t: A(0, 0, -720 * t / TE), "=main_g": lambda t: A(.40 + .03 * s1(t), -.10 - .05 * s2(t), .60 + .05 * b4(t, .1)), "poing_g": lambda t: A(-20 * b4(t), 0, 14 * s2(t)),
    "queue": lambda t: A(10 + 26 * (.5 + .5 * np.cos(PI2 * 2 * (t / TE - .12))) ** 2, 0, 16 * s1(t)), "queue_bout": lambda t: A(9 * np.cos(PI2 * 2 * (t / TE - .17)), 0, 8 * s1(t, .06)), "oreille": lambda t: A(16 * b4(t, .1), 0, 0), "machoire": lambda t: A(12 + 7 * b4(t)), "sourcil": lambda t: A(.016 + .008 * b4(t), -6, 5 * s1(t)), "paupiere": lambda t: A(.12, .12) + A(.55, .55) * np.exp(-((t - 1.5) / .16) ** 2)}, True)
gestes_base(an, 1.15, attente=2.6, leve=(-.47, -.08, 1.12), plus={"attente": {"extra_1": cles((0, (0, 0, 0)), (.9, (0, 0, 0)), (1.0, (0, 0, 14)), (1.7, (0, 0, -330)), (2.1, (0, 0, -360)), (2.6, (0, 0, -360))), "main_d": cles((0, (0, 0, 0)), (.9, (0, 0, 0)), (1.02, (0, .02, -.03)), (1.16, (0, -.02, .05)), (1.6, (0, 0, 0)), (2.6, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.95, (6, 0, 0)), (1.14, (-10, 0, 0)), (1.7, (0, 0, 0)), (2.6, (0, 0, 0)))}, "victoire": {"arme": A(-24, 0, -34), "extra_1": tour_(.2, 1.45, 2)}, "defaite": {"=arme": A(-16, 12, 26)},
    "menu": {"tete": cles((0, (0, 0, 0)), (2.2, (0, 0, 0)), (2.7, (10, 0, -16)), (3.3, (9, 0, -16)), (3.8, (0, 0, 0)), (4.2, (0, 0, 0))), "main_g": cles((0, (0, 0, 0)), (2.3, (0, 0, 0)), (2.62, (-.18, -.26, .10)), (2.75, (-.25, -.27, .13)), (2.90, (-.17, -.28, .13)), (3.05, (-.25, -.27, .13)), (3.20, (-.17, -.28, .13)), (3.6, (0, 0, 0)), (4.2, (0, 0, 0))), "main_d": cles((0, (0, 0, 0)), (2.3, (0, 0, 0)), (2.65, (.10, -.04, .08)), (3.25, (.10, -.04, .08)), (3.6, (0, 0, 0)), (4.2, (0, 0, 0))), "extra_1": cles((0, (0, 0, 0)), (.7, (0, 0, 0)), (1.5, (0, 0, -340)), (1.9, (0, 0, -360)), (3.3, (0, 0, -360)), (3.4, (0, 0, -346)), (4.0, (0, 0, -720)), (4.2, (0, 0, -720)))},
    "ko": {"queue": cles((0, (0, 0, 0)), (.12, (34, 0, 0)), (.30, (52, 0, 0)), (.44, (64, 0, 0)), (.55, (58, 0, 0)), (1, (58, 0, 0))), "queue_bout": cles((0, (0, 0, 0)), (.4, (8, 0, 0)), (1, (6, 0, 0))), "arme": cles((0, (0, 0, 0)), (.54, (0, 0, 20)), (1, (0, 0, 24)))}, "apparition": {"extra_1": tour_(0, .8, 2), "arme": cles((0, (-14, 0, 0)), (.2, (-20, 0, 0)), (.27, (-40, 0, 0)), (.32, (-36, 0, 0)), (.5, (4, 0, 0)), (.8, (0, 0, 0)))}})
if __name__ == "__main__": livrer_c(P, an, traverse=[("scie", ("manche", "lame"), U(.04, tete, cp), "torse", .02), ("tablier", ("tablier",), cp, "torse", 9)])
