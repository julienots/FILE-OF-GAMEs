"""Argus, paon archer : traîne de onze longues plumes qui s'ouvre en roue, ocelles lumineux, aigrette, plastron émaillé, arc en forme de lyre."""
from atelier_d import *
FIN[0] = .50
P = Legende("argus", 1.92); Legende.reflet = .5
squelette(P, bassin=.60, torse=.74, cou=1.08, sommet=1.62, epaule=(.165, .0, .985), coude=(.290, .05, .835), poignet=(.385, -.045, .700), main=.15, hanche=(.092, .01, .56), genou=(.118, -.065, .335), cheville=(.128, .040, .105), pointe=.225,
    oeil=(.122, -.175, 1.355), sourcil=(.12, -.27, 1.47), oreille=((.012, .03, 1.56), (.10, .10, 1.95)), machoire=((0, -.17, 1.262), (0, -.33, 1.225)), arme=True, canon=(0, -.34, 0))
B = P.p_arme; NK = B + A(0, .105, 0); P.ose("extra_1", tuple(NK), tuple(NK + A(0, .12, 0)), "arme"); P.ose("extra_2", tuple(NK), tuple(NK + A(0, -.4, 0)), "extra_1")
NP = 11; PB = A(0, .150, .660); TH = np.linspace(-101, 101, NP); LG = [1.16 - .020 * abs(i - 5) ** 1.3 for i in range(NP)]
dirp = lambda a: A(np.sin(np.radians(a)), 0, np.cos(np.radians(a)))
P.ose("roue", tuple(PB), tuple(PB + A(0, 0, .3)), "bassin")
for i in range(NP): d = dirp(TH[i]); P.ose(f"roue_{i}", tuple(PB + A(0, .006 * abs(i - 5), 0)), tuple(PB + d * LG[i] * .52), "roue"); P.ose(f"plume_{i}", tuple(PB + d * LG[i] * .52), tuple(PB + d * LG[i]), f"roue_{i}")
P.palettes = [
    dict(bleu=hexa("1f5fe0"), bleu2=hexa("12298c"), cyan=hexa("28c4e8"), masque=hexa("fbfff4"), trait=hexa("101c4c"), bec=hexa("ffcf6a"), bec2=hexa("b8742a"), iris=hexa("ffb82a"), blanc=hexa("ffffff"), cil=hexa("0c1238"), or_=hexa("ffc83e"), or2=hexa("b06a1c"), email=hexa("1fae9a"), email2=hexa("0c5c80"), email3=hexa("8a3ad8"), barbe=hexa("3fae3e"), barbe2=hexa("14633f"), bronze=hexa("d89a30"), anneau=hexa("ffd84a"), lum=hexa("2ff0e0"), coeur=hexa("1c2cc0"), coeur2=hexa("5a1cb8"), revers=hexa("8a6236"), revers2=hexa("54381f"), cuisse=hexa("8a5a34"), patte=hexa("ffb84a"), patte2=hexa("a8641e"), griffe=hexa("3a2a30"), corde=hexa("bffff4"), fleche=hexa("fff2b0"), tissu=hexa("e8dcc0"), gorge=hexa("6a1838"), langue=hexa("ff7a90"), motif=0),
    dict(bleu=hexa("e4f0ff"), bleu2=hexa("9cb8e4"), cyan=hexa("ffffff"), masque=hexa("8fd0f4"), trait=hexa("2c4a8c"), bec=hexa("a8c4e0"), bec2=hexa("5a78a8"), iris=hexa("3aa8ff"), blanc=hexa("ffffff"), cil=hexa("1c2c5c"), or_=hexa("dfe8f4"), or2=hexa("7c90b4"), email=hexa("6cb8f0"), email2=hexa("2c5cb0"), email3=hexa("b8a0f4"), barbe=hexa("f8fcff"), barbe2=hexa("b4cdec"), bronze=hexa("dceaff"), anneau=hexa("ffffff"), lum=hexa("6fe4ff"), coeur=hexa("4a7ce0"), coeur2=hexa("8a78e8"), revers=hexa("c4d4ea"), revers2=hexa("8a9fc4"), cuisse=hexa("f4f8ff"), patte=hexa("8aa4cc"), patte2=hexa("4c6494"), griffe=hexa("24345c"), corde=hexa("d8f8ff"), fleche=hexa("e8fbff"), tissu=hexa("ffffff"), gorge=hexa("3c3a78"), langue=hexa("b89af0"), motif=1),
    dict(bleu=hexa("2a1c3c"), bleu2=hexa("120a20"), cyan=hexa("6a3a8c"), masque=hexa("ffd27a"), trait=hexa("0a0612"), bec=hexa("e8b04a"), bec2=hexa("8c5a1c"), iris=hexa("ff3f8c"), blanc=hexa("fff8f0"), cil=hexa("08040e"), or_=hexa("ffcf5e"), or2=hexa("a86a20"), email=hexa("c81e5c"), email2=hexa("5c0c34"), email3=hexa("1c1230"), barbe=hexa("231632"), barbe2=hexa("0e0818"), bronze=hexa("ffcf5e"), anneau=hexa("ffcf5e"), lum=hexa("ff4fa8"), coeur=hexa("ffe9a0"), coeur2=hexa("ff7ac0"), revers=hexa("6a1c40"), revers2=hexa("30101f"), cuisse=hexa("3c2450"), patte=hexa("e8b04a"), patte2=hexa("8c5a1c"), griffe=hexa("120a18"), corde=hexa("ffc8e8"), fleche=hexa("ffd8f0"), tissu=hexa("e8305c"), gorge=hexa("4a0c2c"), langue=hexa("ff6a90"), motif=2)]
SYM = lambda p: p * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)
def duvet(p, n, L, c1="bleu", c2="bleu2", k=1.0, bord="cyan"):
    """Plumage du corps : petites tuiles nacrées."""
    q = p; a = np.arctan2(q[:, 0], -q[:, 1]) if k > 0 else np.arctan2(q[:, 1], q[:, 2] - .85); R, H, X = plumage(a * 4.6, (q[:, 2] if k > 0 else np.abs(q[:, 0]) * 1.2) * 17); c = mel(L[c1], L[c2], ss(.25, 1.0, R) * .55 + H * .28); c = mel(c, L[bord], ss(.62, .84, R) * ss(1.0, .90, R) * .62); return mel(c, L[c2] * .6, ss(.92, 1.0, R) * .6)
# ---------------------------------------------------------------- tête
sc = (.122, -.175, 1.355)
crane = U(.05, ell((0, .0, 1.350), (.238, .235, .225)), miroir(ell((.085, -.11, 1.265), (.115, .115, .085))), ell((0, .02, 1.16), (.135, .135, .14)))
tete = S(.014, crane, miroir(ell(sc, (.108, .104, .116))))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = duvet(p, n, L); c = mel(c, L["cyan"], ss(.28, .10, np.hypot(x * .8, z - 1.18)) * .35); dx, dz = x - .122, z - 1.355; av = ss(.02, -.05, y)
    h = np.hypot(dx / 1.18, (dz - .050) * 1.0); b = np.hypot((dx - .015) / 1.20, (dz + .058)); c = mel(c, L["masque"], ss(.128, .120, h) * (dz > .02) * av); c = mel(c, L["masque"], ss(.122, .114, b) * (dz < -.03) * av)   # les deux croissants clairs du paon
    tr = np.abs(dz - .10 * np.clip(dx - .06, 0, 1) + .008) - .030 * ss(.30, .06, dx); c = mel(c, L["trait"], ss(.008, .0, tr) * ss(-.13, -.08, dx) * ss(.10, .02, y)); c = mel(c, L["trait"], ss(.128, .121, np.hypot(dx / .96, dz)) * av)
    if L["motif"] == 2: r = np.arctan2(x, z - 1.30); c = mel(c, L["or_"], ss(.75, .95, np.cos(r * 14)) * ss(1.44, 1.50, z) * (y < .10) * .9)
    return c
P.piece("tete", mailler(tete, (-.36, -.36, 1.00), (.36, .32, 1.64), 2100), "tete", p_tete, mat=.3)
bch = U(.012, courbe([(0, -.17, 1.300), (0, -.285, 1.298), (0, -.360, 1.262), (0, -.372, 1.218)], [.066, .052, .030, .005]), ell((0, -.21, 1.318), (.060, .07, .034)))
levb = lambda p: p[..., 2] - 1.252 + .10 * np.clip(p[..., 1] + .34, -1, 0) * 3
P.piece("bec", mailler(I(.006, bch, lambda p: 1.254 - p[..., 2] + .75 * np.clip(-.325 - p[..., 1], 0, 1)), (-.10, -.42, 1.18), (.10, -.10, 1.40), 360), "tete", lambda p, n, L: mel(mel(L["bec"], L["bec2"], ss(1.29, 1.24, p[:, 2]) * .6 + ss(-.33, -.38, p[:, 1]) * .5), L["trait"], ss(.012, .008, np.hypot(np.abs(p[:, 0]) - .036, (p[:, 2] - 1.316) * 1.4)) * (p[:, 1] < -.20)), mat=.9)
P.piece("bec_bas", mailler(I(.006, U(.012, courbe([(0, -.16, 1.232), (0, -.27, 1.228), (0, -.325, 1.240)], [.052, .040, .010]), ell((0, -.18, 1.225), (.055, .05, .03))), lambda p: p[..., 2] - 1.250), (-.09, -.37, 1.16), (.09, -.08, 1.28), 190), "machoire", lambda p, n, L: mel(mel(L["bec"], L["bec2"], .45), L["gorge"], ss(.5, .8, n[:, 2])), mat=.9)
P.piece("langue", mailler(ell((0, -.235, 1.246), (.026, .060, .012)), (-.05, -.31, 1.22), (.05, -.16, 1.27), 60), "machoire", "langue", occ=.4)
oeil(P, sc, .112, ouvert=33, penche=11, gros=.68, pup=.36, paup=lambda p, n, L: mel(L["masque"], L["email3"], ss(1.44, 1.36, p[:, 2]) * .85), regard=(-.07, .0), sx=.93, tris=125, sous=False)
sourcil(P, [(.040, 1.462), (.120, 1.505), (.215, 1.500)], [.010, .020, .005], "trait", sur=U(.02, tete, miroir(ell(sc, .118))), e=.006)
P.piece2("cils", mailler(U(.004, *[courbe([(a, -.205, z), (a + .035, -.175, z + .014), (a + .075, -.13, z + .040)], [.012, .010, .002]) for a, z in ((.215, 1.395), (.222, 1.355))]), (.19, -.24, 1.30), (.33, -.10, 1.48), 110), "tete", "cil")
# aigrette : éventail de tiges à palettes lumineuses
for k, (a, l) in enumerate(((9, .36), (27, .335), (46, .295))):
    o = A(.012 + .006 * k, .03, 1.545); d = norm(A(np.sin(np.radians(a)), .30, np.cos(np.radians(a)))); e = o + d * l
    P.piece2("tige", tube([tuple(o), tuple(o + d * l * .5 + A(0, .012, 0)), tuple(e)], [.011, .008, .007], 5, 2), "oreille_{c}", "trait")
    P.piece2("palette", feuille(e - d * .035, d, (0, -1, .25), .125, 1.05, pas=.36, courbe_=.1, ep=.09), "oreille_{c}", lambda p, n, L, q: (lambda r: mel(mel(mel(L["barbe"], L["anneau"], ss(.42, .36, r)), L["lum"], ss(.30, .25, r)), L["coeur"], ss(.14, .10, r)))(np.hypot(q[:, 0], q[:, 1] - .54)), lumi=lambda p, n, L, q: ss(.30, .25, np.hypot(q[:, 0], q[:, 1] - .54)) * .85, mat=.5, dens=1.6)
# ---------------------------------------------------------------- corps
cp = corps(P, ((0, .005, .68), (.142, .122, .140)), ((0, .0, .93), (.165, .138, .145)), bras=(.064, .058, .052), jambes=(.100, .058, .034), k=.05, plus=(cone((0, .0, 1.00), (0, .01, 1.16), .10, .115), miroir(ell((.112, -.022, .47), (.108, .112, .130)))))
def rpl(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; return np.maximum.reduce([.700 + .05 * (y > 0) - .055 * ss(.09, .0, x) * (y < 0) - z, z - (1.035 - .9 * np.clip(.085 - x, 0, 1) * (y < 0)), (x - .148) * .8 + (z - .93) * .6 - .022, x - .185])
def p_corps(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; br = (x > .185) & (z > .56); c = np.where(br[:, None], duvet(p, n, L, k=-1), duvet(p, n, L)); cu = duvet(p, n, L, "cuisse", "revers2", bord="or_") if L["motif"] != 1 else duvet(p, n, L, "cuisse", "bleu2"); c = np.where((z < .60)[:, None], cu, c); s = ss(.355, .335, z); pt = mel(L["patte"], L["patte2"], ss(.2, .9, np.sin(z * 190)) * .55 + ss(.0, .06, y) * .3); return mel(c, pt, s)
P.piece("corps", mailler(rentre(cp, rpl, .016), (-.50, -.24, .06), (.50, .24, 1.26), 1500), OS_CORPS, p_corps, mat=.3)
# plastron émaillé : cloisons d'or, écailles d'émail, ocelle au coeur
GE = A(0, 0, .925)
def d_plas(p): a = np.arctan2(p[:, 0], -p[:, 1]); return a, plumage(a * 2.6 + .5, p[:, 2] * 11.5 + .35)
def p_plas(p, n, L):
    a, (R, H, X) = d_plas(p); x, y, z = p.T; c = mel(L["email"], L["email2"], ss(.1, .9, R) * .8); c = np.where((H > .62)[:, None], mel(L["email3"], L["email2"], R * .5), c); c = mel(c, np.clip(L["email"] * 1.5 + .15, 0, 1), ss(.42, .10, np.hypot(X * 3, R - .30)) * .6); clo = np.maximum(ss(.80, .90, R), ligne(rpl(p) + .014, .010))
    if L["motif"] == 2: t = np.arctan2(x, z - .70); clo = np.maximum(ss(.70, .92, np.cos(t * 22)) * (y < 0), ligne(rpl(p) + .014, .010)); c = mel(L["email"], L["email3"], ss(.72, 1.0, z) * .5 + .5 * ss(-.3, .5, np.cos(t * 11)))
    c = mel(c, mel(L["or_"], L["or2"], ss(.5, -.6, n[:, 2]) * .7), clo); return c
P.piece("plastron", mailler(coquille(cp, .024, rpl, .010), (-.25, -.24, .60), (.25, .24, 1.08), 1300), "torse", p_plas, mat=.95)
gm = sur(cp, 0, .915, .022)
def p_gem(p, n, L): r = np.hypot(p[:, 0] - gm[0], (p[:, 2] - gm[2]) * .82); return mel(mel(mel(L["or_"], L["lum"], ss(.052, .047, r)), L["coeur"], ss(.030, .025, r)), np.clip(L["lum"] * 1.2 + .3, 0, 1), ss(.011, .007, np.hypot(p[:, 0] - gm[0] + .012, p[:, 2] - gm[2] - .014)))
P.piece("ocelle", mailler(ell(tuple(gm), (.064, .030, .078)), gm - .1, gm + .1, 200), "torse", p_gem, mat=1.0, occ=.3, lumi=lambda p, n, L: (lambda r: ss(.052, .047, r) * ss(.024, .030, r) * .95)(np.hypot(p[:, 0] - gm[0], (p[:, 2] - gm[2]) * .82)))
# collerette de plumes et spallières
PET = contour_lisse([(0, 0, 0), (.20, .25), (.24, .62), (.13, .92), (0, 1.0), (-.13, .92), (-.24, .62), (-.20, .25)], 3)
def p_pet(p, n, L, q): r = np.hypot(q[:, 0], (q[:, 1] - .68) * .8); c = mel(L["cyan"], L["bleu"], ss(.0, .75, q[:, 1])); c = mel(c, L["or_"], ss(.055, .030, q[:, 2]) * (q[:, 1] > .25)); return mel(c, L["bleu2"], ss(.03, .012, np.abs(q[:, 0])) * .7)
cl = []
for i in range(12): a = PI2 * (i + .5) / 12; o = A(np.sin(a) * .105, -np.cos(a) * .100 + .006, 1.075); w = A(np.sin(a), -np.cos(a), 0); cl.append(feuille(o, w * .92 + A(0, 0, -.42), w * .45 + A(0, 0, 1), .150, 1.0, C=PET, pas=.42, courbe_=.30, plie=.10))
P.piece("collerette", colle(*cl), "torse", p_pet, mat=.4)
def spal(p): return U(.006, *[I(.004, S(.004, ell((.190 + .030 * i, .0, .990 - .040 * i), (.098 - .006 * i, .100, .070)), ell((.182 + .030 * i, .0, .975 - .040 * i), (.090, .092, .062))), lambda q, i=i: .965 - .046 * i - q[..., 2]) for i in range(3)])(p)
P.piece2("spalliere", mailler(spal, (.06, -.14, .82), (.36, .14, 1.09), 460), (["torse", "bras_{c}"], .10), lambda p, n, L: (lambda s: mel(mel(L["email"], L["email2"], ss(.6, -.4, n[:, 2]) * .8), mel(L["or_"], L["or2"], ss(.3, -.6, n[:, 2]) * .6), s))(np.maximum(ss(.010, .004, np.min([np.abs(p[:, 2] - .965 + .046 * i) for i in range(3)], 0)), ss(.55, .8, np.sin(p[:, 1] * 62)) * .0)), mat=.95)
# ceinture et pans de plumes
P.piece("ceinture", mailler(coquille(cp, .034, lambda p: np.abs(p[..., 2] - .665 - .15 * np.abs(p[..., 1]) * (p[..., 1] > 0)) - .030, .010), (-.24, -.22, .60), (.24, .22, .75), 380), "bassin", lambda p, n, L: mel(mel(L["or_"], L["or2"], ss(.3, -.6, n[:, 2]) * .6), L["email3"], ss(.011, .007, np.hypot(((np.arctan2(p[:, 0], -p[:, 1]) * 3.2) % 1 - .5) * .05, p[:, 2] - .665))), mat=.95)
PAN = contour_lisse([(-.10, 0, 0), (.10, 0, 0), (.15, .45), (.13, .80), (0, 1.0, 0), (-.13, .80), (-.15, .45)], 3)
for (x, w, l, os_) in ((0, 1.25, .30, "bassin"), (1, 1.0, .20, None)):
    for m_ in ((1,) if x == 0 else (1, -1)):
        o = A(.176 * m_ * x, -.150 if x == 0 else -.055, .655); d = A(.52 * m_ * x, -.18 if x == 0 else -.10, -1); nn = A(.7 * m_ * x, -1 if x == 0 else -.55, 0)
        P.piece("pan", feuille(o, d, nn, l, w, C=PAN, pas=.24, courbe_=-.10, plie=.10), "bassin" if x == 0 else (["bassin", "cuisse_" + ("g" if m_ > 0 else "d")], .10), lambda p, n, L, q: mel(mel(L["tissu"], L["email"], ss(.40, .46, q[:, 1]) * 1.0), L["or_"], np.maximum(ss(.030, .018, q[:, 2]), np.maximum(ligne(q[:, 1] - .43, .018), ss(.10, .07, np.abs(np.hypot(q[:, 0] * 1.6, q[:, 1] - .68) - .12) * 3)))), mat=.5)
# ---------------------------------------------------------------- traîne
PLU = contour_lisse([(0, .0, 0), (.022, .02), (.050, .22), (.050, .46), (.080, .66), (.142, .815), (.150, .90), (.095, .985), (0, 1.02), (-.095, .985), (-.150, .90), (-.142, .815), (-.080, .66), (-.050, .46), (-.050, .22), (-.022, .02)], 3)
def d_oc(q): return np.hypot(q[:, 0], (q[:, 1] - .875) * .92), np.arctan2(q[:, 0], q[:, 1] - .875)
def p_plu(p, n, L, q):
    u, v, d, dev = q[:, 0], q[:, 1], q[:, 2], q[:, 3] > .5; r, a = d_oc(q); ba = ss(.1, .9, np.sin((v * 1.0 - np.abs(u) * 1.6) * 190)); c = mel(L["barbe"], L["barbe2"], ba * .55 + ss(.6, .1, v) * .35)
    if L["motif"] == 0:
        c = mel(c, L["bronze"], ss(.128, .100, r) * .85); c = mel(c, L["barbe"], ss(.100, .094, r)); c = mel(c, L["anneau"], ss(.090, .084, r)); c = mel(c, L["lum"], ss(.074, .069, r)); co = np.hypot(u, (v - .862) * .95) - .012 * np.abs(np.sin(a)) ; c = mel(c, mel(L["coeur2"], L["coeur"], ss(.0, .035, co)), ss(.045, .040, co)); c = mel(c, A(.75, 1, 1), ss(.011, .007, np.hypot(u + .014, v - .884)))
    elif L["motif"] == 1:   # cristal de neige
        fl = np.minimum.reduce([np.abs(np.sin(a - k * np.pi / 3) * r) for k in range(3)]); br_ = np.minimum.reduce([np.abs(np.abs(np.sin(((a + np.pi / 6) % (np.pi / 3)) - np.pi / 6) * r) - (np.cos(((a + np.pi / 6) % (np.pi / 3)) - np.pi / 6) * r - s) * .9) + 9 * (np.cos(((a + np.pi / 6) % (np.pi / 3)) - np.pi / 6) * r < s) + 9 * (np.abs(np.sin(((a + np.pi / 6) % (np.pi / 3)) - np.pi / 6) * r) > .020) for s in (.030, .055)])
        c = mel(c, L["lum"], ss(.120, .085, r) * .45); c = mel(c, L["coeur"], ss(.094, .088, r) * .75); c = mel(c, L["anneau"], ss(.006, .0035, np.abs(r - .092))); c = mel(c, A(1, 1, 1), ss(.0065, .004, np.minimum(fl, br_)) * (r < .080))
    else:   # éventail art déco
        rr = np.hypot(u, (v - .79)); aa = np.arctan2(u, v - .79); c = mel(c, L["lum"], ss(.0, .20, rr) * ss(.80, .84, v) * .0 + ss(.118, .112, r) * .85); c = mel(c, L["barbe2"], ss(.100, .096, r)); c = mel(c, L["or_"], np.maximum(ss(.75, .92, np.cos(aa * 14)) * (r < .096) * (rr > .055), ss(.006, .003, np.abs(rr - .055)) * (r < .096))); c = mel(c, L["coeur"], ss(.046, .042, rr) * (v > .785)); c = mel(c, L["or_"], np.max([ss(.004, .002, np.abs(np.hypot(u, v - .72 + .13 * k) - .10)) * (v > .72 - .13 * k) for k in range(4)], 0) * (v < .74) * .9)
    c = mel(c, L["or_"] if L["motif"] != 1 else L["barbe2"], ss(.010, .005, np.abs(u)) * ss(.80, .74, v)); re_ = mel(L["revers"], L["revers2"], ba * .5 + ss(.012, .006, np.abs(u)) * .5); re_ = mel(re_, L["bronze"], ss(.10, .05, r) * .4); return np.where(dev[:, None], c, re_)
def l_plu(p, n, L, q):
    r, a = d_oc(q); dev = q[:, 3] > .5
    if L["motif"] == 0: co = np.hypot(q[:, 0], (q[:, 1] - .862) * .95) - .012 * np.abs(np.sin(a)); x = ss(.074, .069, r) * ss(.036, .044, co)
    elif L["motif"] == 1: x = ss(.094, .088, r) * .7
    else: x = np.maximum(ss(.118, .112, r) * ss(.094, .100, r), ss(.046, .042, np.hypot(q[:, 0], q[:, 1] - .79)) * (q[:, 1] > .785))
    return np.where(dev, x, x * .25) * .95
def pose_pl(th, L_, larg, y0): d = dirp(th); w = dirp(th + 90); return lambda q: PB + d * (q[:, 1:2] * L_) + w * (q[:, :1] * larg) + A(0, 1, 0) * (y0 - .050 * q[:, 1:2] ** 2 + .10 * np.abs(q[:, :1]) * (q[:, 1:2] < .8))
def P_pl(i, L_, j=None):
    def f(V):
        s = ((V - PB) @ dirp(TH[i] if j is None else (TH[i] + TH[j]) / 2)) / L_ * (L_ / LG[i]); b = ss(.36, .62, s)
        return [(f"roue_{i}", 1 - b), (f"plume_{i}", b)] if j is None else [(f"roue_{i}", (1 - b) * .5), (f"plume_{i}", b * .5), (f"roue_{j}", (1 - b) * .5), (f"plume_{j}", b * .5)]
    return f
for i in range(NP): m = voile(PLU, pose_pl(TH[i], LG[i], 1.12, .010 * abs(i - 5) ** .9), ep=.006, bord=.05, pas=.092, pas_bord=.105, arete=lambda q: .007 * np.exp(-(q[:, 0] / .012) ** 2)); P.piece("plume", m, P_pl(i, LG[i]), p_plu, lumi=l_plu, mat=.35, occ=.45, dens=1.12)
for i in range(NP - 1): L_ = .80 * LG[5]; P.piece("sous_plume", voile(PLU, pose_pl((TH[i] + TH[i + 1]) / 2, L_, .92, -.022 + .008 * abs(i - 4.5)), ep=.006, bord=.05, pas=.12, pas_bord=.115), P_pl(i, L_, i + 1), p_plu, lumi=l_plu, mat=.35, occ=.45, dens=.95)
cr = [feuille(PB + A(0, -.040, 0) + dirp(t) * .03, dirp(t), (0, -1, 0), l, .9, C=PET, pas=.42, courbe_=-.02) for t, l in ((-80, .27), (-48, .31), (-16, .33), (16, .33), (48, .31), (80, .27))]
P.piece("croupe", colle(*cr), "roue", p_pet, mat=.4)
P.piece("noeud", mailler(U(.03, ell(tuple(PB + A(0, -.012, .0)), (.085, .070, .075)), ell(tuple(PB + A(0, -.055, .02)), (.09, .06, .08))), PB - .16, PB + .16, 160), "bassin", "bleu")
# ---------------------------------------------------------------- mains, avant-bras, serres
M, u_ = A(*P.J["poignet"]), P.J["u"]
def p_main(p, n, L):   # gantelets de plumes : tuiles nacrées sur le dos de la main, bout des doigts bagué d'or
    q = SYM(p); s = (q - M) @ u_; a = np.arctan2((q - M)[:, 1], (q - M)[:, 2]); R, H, X = plumage(a * 2.1 + .3, -s * 21); c = mel(mel(L["bleu"], L["bleu2"], ss(.3, 1., R) * .6 + H * .2), L["cyan"], ss(.60, .84, R) * ss(1., .9, R) * .75)
    c = mel(c, mel(L["bleu"], L["cyan"], .45), ss(.10, .16, s) * .8); return mel(c, L["bleu2"], ss(.2, -.8, n[:, 2]) * .55)
f_, b_, h_ = poing(P, .104, doigts=3, gros=1.02, long=1.05); P.piece2("main", mailler(f_, b_ - .06, h_ + .04, 700), "main_{c}", p_main, mat=.3)
P.piece2("brassard", mailler(I(.008, cone(tuple(M - u_ * .16), tuple(M + u_ * .03), .068, .096), lambda p: np.abs((p - M) @ u_ + .066) - .064), M - .24, M + .16, 340), "avant_bras_{c}", lambda p, n, L: (lambda s: mel(mel(L["email"], L["email2"], ss(-.02, -.12, s)), mel(L["or_"], L["or2"], ss(.3, -.7, n[:, 2]) * .6), np.maximum(ligne(np.abs(s + .066) - .055, .011), ss(.62, .8, np.cos(s * 150 + 3 * np.arctan2(p[:, 1], p[:, 2] - .75))) * .9)))((SYM(p) - M) @ u_), mat=.95)
C = A(*P.J["cheville"]); ser = I(.010, U(.018, cone(tuple(C + A(0, 0, .04)), (C[0], C[1] - .015, .045), .042, .048), *[courbe([(C[0], C[1] - .01, .048), (C[0] + s * .045, C[1] - .11, .046), (C[0] + s * .072, -.170 + abs(s) * .02, .030)], [.040, .034, .028]) for s in (-1, 0, 1)], courbe([(C[0], C[1], .045), (C[0], C[1] + .075, .036), (C[0], C[1] + .115, .026)], [.036, .028, .020])), plan((0, 0, .004), (0, 0, -1)))
P.piece2("serre", mailler(ser, (.0, -.25, -.03), (.28, .22, .20), 560), (["jambe_{c}", "pied_{c}"], .04), lambda p, n, L: mel(L["patte"], L["patte2"], ss(.2, .9, np.sin(p[:, 1] * 120 + p[:, 2] * 60)) * .5 + ss(.3, -.6, n[:, 2]) * .4), mat=.6)
for s in (-1, 0, 1): t = A(C[0] + s * .072, -.170 + abs(s) * .02, .030); P.piece2("ongle", tube([tuple(t), tuple(t + A(s * .012, -.034, .010)), tuple(t + A(s * .018, -.062, -.018))], [.021, .016, .003], 5, 2), "pied_{c}", "griffe", mat=.9)
# ---------------------------------------------------------------- arc en lyre
Y = lambda *q: tuple(B + A(*q))
bra = [(0, .0, .045), (0, -.060, .120), (0, -.125, .235), (0, -.100, .360), (0, -.005, .440), (0, .085, .500), (0, .105, .575), (0, .045, .625), (0, -.030, .595), (0, -.028, .540), (0, .018, .535)]
arcb = lambda m: courbe([Y(x, y, z * m) for x, y, z in bra], [.030, .035, .038, .034, .029, .027, .026, .024, .021, .018, .016], ((1, 0, 0), .8))
arc_ = U(.012, cyl(Y(0, 0, -.075), Y(0, 0, .075), .028, .01), arcb(1), arcb(-1), ell(Y(0, -.125, .235), (.036, .046, .060)), ell(Y(0, -.125, -.235), (.036, .046, .060)))
def p_arc(p, n, L): q = p - B; z = np.abs(q[:, 2]); c = mel(L["or_"], L["or2"], ss(.3, -.7, n[:, 2]) * .55 + ss(.4, .95, np.sin((z * 1.0 + q[:, 1]) * 105)) * ss(.08, .14, z) * .35); c = mel(c, mel(L["email"], L["email2"], ss(.12, .40, z)), ss(.55, .75, np.abs(n[:, 0])) * ss(.10, .14, z) * ss(.50, .46, z)); return mel(c, L["email3"], ss(.066, .060, z))
P.piece("arc", mailler(arc_, B - A(.09, .24, .70), B + A(.09, .20, .70), 1500), "arme", p_arc, mat=1.0)
for m_ in (1, -1):
    P.piece("oeil_arc", bille(Y(0, -.013, .572 * m_), (.030, .034, .034), 9, 6), "arme", lambda p, n, L: mel(L["lum"], L["coeur"], ss(.55, .85, np.abs(n[:, 0]))), lumi=.9, mat=1, occ=.2)
    for k, (a, l) in enumerate(((.55, .17), (.15, .21), (-.30, .17))): P.piece("pennage", feuille(Y(0, -.045, .600 * m_), (0, -np.cos(a), m_ * np.sin(a) + m_ * .45), (1, 0, 0), l, .85, C=PET, pas=.45, courbe_=0), "arme", p_pet, mat=.4)
def P_cd(V): t = np.clip(np.abs(V[:, 2] - B[2]) / .47, 0, 1); return [("arme", t), ("extra_1", 1 - t)]
CT = [Y(0, .095, .505), Y(0, .101, .25), Y(0, .105, .0), Y(0, .101, -.25), Y(0, .095, -.505)]
P.piece("corde", tube(CT, [.0075] * 5, 5, 2, haut=(1, 0, 0)), P_cd, "corde", lumi=.8, occ=0)
# flèche : plume au bout d'or
fl0 = NK; P.piece("fut", tube([tuple(fl0 + A(0, .01, 0)), tuple(fl0 + A(0, -.30, 0)), tuple(fl0 + A(0, -.56, 0))], [.010, .010, .009], 6, 1), "extra_2", "fleche", lumi=.7, occ=0)
P.piece("pointe", colle(*[feuille(fl0 + A(0, -.50, 0), (0, -1, 0), nn, .20, .62, C=PET, pas=.45, courbe_=0) for nn in ((1, 0, 0), (0, 0, 1))]), "extra_2", lambda p, n, L, q: mel(L["lum"], L["fleche"], ss(.14, .02, np.abs(q[:, 0]))), lumi=.95, occ=0, mat=.8)
P.piece("empenne", colle(*[feuille(fl0 + A(0, -.13, 0), (nn[2] * .35, 1, nn[0] * .35), nn, .14, .55, C=PET, pas=.5, courbe_=0) for nn in ((1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1))]), "extra_2", p_pet, occ=0)
P.ressorts = ["oreille_g", "oreille_d"]
#GESTES
bt_ = A(*P.os["torse"][0]); cst = lambda v: v if callable(v) else (lambda t: v); f1 = lambda x: float(np.atleast_1d(x)[0])
def EV(o, tg, lac=0., curl=9., rip=None):
    """Pistes de la traîne. o : ouverture (0 fermée, 1 en roue) ; tg : bascule (0 debout, -112 couchée derrière) ; lac : balancement ; rip(t, i) : frisson de chaque plume."""
    o, tg, lac, curl = map(cst, (o, tg, lac, curl)); d = {"roue": lambda t: A(f1(tg(t)), 0, f1(lac(t)))}
    for i in range(NP): d[f"roue_{i}"] = lambda t, i=i: A(0, -TH[i] * (1 - f1(o(t))), 0); d[f"plume_{i}"] = lambda t, i=i: A(f1(curl(t)) + (rip(t, i) if rip else 0), 0, 0)
    return d
def monde(tors, md=None, arme=None, mg=None, tete=None):
    """Bras, arc et tête donnés dans le repère du bassin, quel que soit le tour du buste."""
    R = lambda t: rot(*tors(t)); d = {"=torse": tors}
    if md: d["=main_d"] = lambda t: bt_ + R(t).T @ (md(t) - bt_)
    if mg: d["=main_g"] = lambda t: bt_ + R(t).T @ (mg(t) - bt_)
    if arme: d["=arme"] = lambda t: R(t).T @ Rm(arme(t))
    if tete: d["=tete"] = lambda t: R(t).T @ Rm(tete(t))
    return d
RT = rot(0, 0, 24); GD, GG = A(-.31, -.33, .86), A(.33, -.13, .83); loc_ = lambda w: tuple(bt_ + RT.T @ (w - bt_))
an = AnimD(P, dict(torse=(-2, 0, 24), tete=(-2, 0, -21), main_d=loc_(GD), main_g=loc_(GG), arme=(6, -22, -24), poing_g=(-12, 0, 12), pied_g=(.01, .03, 0, 0, 18), pied_d=(-.01, -.05, 0, 0, 12)), coude=(.8, .5, -.5)); an.corde = A(0, .115, -.015)
FER = dict(o=.42, tg=-104)
# --- course : buste en avant, la traîne file derrière et ondule de la croupe vers les pointes
TC = .40; w2 = lambda d, h=2: (lambda t: np.sin(PI2 * (h * t / TC - d)))
an.course(T=TC, foulee=.62, appui=.33, haut=.16, rebond=.045, penche=14, roulis=5, lacet=9, bras=.07, bassin=-.045, plus={"arme": lambda t: A(-20 + 5 * w2(.1, 1)(t), 0, 0), **EV(lambda t: .34 + .04 * w2(.1)(t), lambda t: -96 + 5 * w2(.05)(t), lambda t: 7 * w2(.12, 1)(t), 2., lambda t, i: 8 * w2(.30 + .02 * abs(i - 5))(t))})
# --- tir : l'arc est déjà bandé, la corde part à deux images, la main arrière s'ouvre
TR_ = lambda t: cles((0, (-3, 0, 54)), (.067, (-4, 0, 56)), (.11, (2, 0, 50)), (.22, (0, 0, 48)), (.5, (-2, 0, 24)))(t)
md_ = cles((0, (.065, -.43, 1.10)), (.067, (.065, -.44, 1.10)), (.10, (.05, -.47, 1.12)), (.2, (.04, -.45, 1.09)), (.5, GD)); mg_ = cles((0, (.20, .10, 1.10)), (.067, (.20, .10, 1.10)), (.12, (.36, .22, 1.16)), (.24, (.38, .18, 1.08)), (.5, GG))
an.clip("tir", .5, {**monde(TR_, md_, clesR((0, (0, 0, 0)), (.067, (0, 0, 0)), (.12, (10, 0, 0)), (.22, (4, 0, 0)), (.5, (6, -22, 0))), mg_, clesR((0, (4, 5, 2)), (.067, (4, 5, 2)), (.12, (-4, 0, 0)), (.5, (-2, 0, 3)))), "prise": cles((0, 1), (.067, 1), (.10, 0), (.5, 0)), "=extra_1": lambda t: A(0, f1(cles((0, .29), (.067, .30), (.100, -.045), (.5, 0))(t)) + (.035 * np.sin(PI2 * 14 * (t - .1)) * np.exp(-(t - .1) * 12) if t > .1 else 0), 0, 0, 0, 0), "extra_2": A(0, 0, 0), "bassin": cles((0, (0, .02, -.015, 0, 0, 8)), (.067, (0, .02, -.02, 0, 0, 8)), (.11, (0, -.03, -.02, 0, 0, 6)), (.5, (0,) * 6)), "paupiere": cles((0, (.62, 0)), (.067, (.66, 0)), (.13, (.1, .1)), (.5, (0, 0))), "sourcil": cles((0, (-.008, 12, 0)), (.1, (-.008, 12, 0)), (.3, (0, 0, 0)), (.5, (0, 0, 0))), "poing_g": cles((0, (0, 0, 0)), (.067, (0, 0, 0)), (.13, (24, 0, 26)), (.5, (0, 0, 0))), "oreille": som(cles((0, (6, 0, 0)), (.5, (0, 0, 0))), ressort(.067, (-22, -8, 0), 5, 6)), **EV(cles((0, .38), (.11, .55), (.5, .42)), cles((0, -101), (.11, -107), (.5, -104)), 0., 9.)})
# --- La Roue : il se ramasse, la traîne se dresse et claque en éventail, frémit, puis se replie
TS = 1.0; fr = lambda a, b, amp=3.2: (lambda t, i: amp * np.sin(PI2 * 11 * t + i * 1.9) * ss(a, a + .06, t) * ss(b, b - .10, t))
TO = cles((0, (-2, 0, 24)), (.15, (17, 0, 14)), (.31, (-17, 0, 0)), (.42, (-11, 0, 0)), (.68, (-12, 0, 0)), (.84, (4, 0, 16)), (TS, (-2, 0, 24)))
PSU = {**monde(TO, cles((0, GD), (.15, (-.14, -.34, .74)), (.30, (-.46, -.06, 1.24)), (.42, (-.47, -.08, 1.20)), (.68, (-.47, -.08, 1.21)), (.86, (-.26, -.36, .86)), (TS, GD)), clesR((0, (6, -22, 0)), (.15, (30, 0, 10)), (.31, (-10, -34, -30)), (.68, (-8, -32, -30)), (.88, (8, -12, 0)), (TS, (6, -22, 0))), cles((0, GG), (.15, (.16, -.32, .76)), (.30, (.46, -.06, 1.24)), (.42, (.48, -.08, 1.20)), (.68, (.48, -.08, 1.21)), (.86, (.33, -.17, .84)), (TS, GG)), clesR((0, (-2, 0, 3)), (.15, (22, 0, 2)), (.31, (-16, 0, 0)), (.44, (-8, 0, 0)), (.68, (-8, 0, 0)), (.85, (4, 0, 2)), (TS, (-2, 0, 3)))), "bassin": cles((0, (0,) * 6), (.15, (0, .03, -.15, 10, 0, 0)), (.30, (0, -.02, .035, -5, 0, 0)), (.42, (0, 0, -.01, 0, 0, 0)), (.68, (0, 0, 0, 0, 0, 0)), (.84, (0, .01, -.05, 3, 0, 0)), (TS, (0,) * 6)), "pied_g": cles((0, (0,) * 5), (.17, (0,) * 5), (.25, (.04, -.02, .04, 22, 0)), (.31, (.07, -.03, 0, 0, 0)), (.80, (.07, -.03, 0, 0, 0)), (.88, (.03, -.01, .03, 6, 0)), (.95, (0,) * 5), (TS, (0,) * 5)),
    "machoire": cles((0, 0), (.15, 3), (.30, 26), (.52, 20), (.66, 0), (TS, 0)), "sourcil": cles((0, (0, 0, 0)), (.15, (-.008, 12, 0)), (.31, (.012, 8, 0)), (.7, (.008, 6, 0)), (TS, (0, 0, 0))), "paupiere": cles((0, (0, 0)), (.15, (.5, .5)), (.30, (0, 0)), (.7, (.12, .12)), (TS, (0, 0))), "oreille": cles((0, (0, 0, 0)), (.16, (-26, -12, 0)), (.33, (16, 24, 0)), (.46, (4, 16, 0)), (.7, (6, 16, 0)), (TS, (0, 0, 0))), "poing_g": cles((0, (0, 0, 0)), (.3, (-40, 0, 20)), (.7, (-40, 0, 20)), (TS, (0, 0, 0))), "*etire": cles((0, 1), (.15, .91), (.30, 1.08), (.42, .99), (.7, 1), (TS, 1)),
}
ALLONGE = lambda t: float(np.interp(t, [0, .50, 1.15, 1.45], [0, .50, .70, 1.0]))   # la pose roue ouverte est tenue tant que partent les rayons
PSU = {k: (lambda f: lambda t: f(ALLONGE(t)) if callable(f) else f)(f) for k, f in PSU.items()}
TSU = 1.45; an.clip("super", TSU, {**PSU, **EV(cles((0, .42), (.15, .02), (.21, .30), (.295, 1.07), (.38, .98), (.46, 1.0), (1.15, 1.0), (1.36, .36), (TSU, .42)), cles((0, -104), (.14, -88), (.22, -50), (.295, -30), (.39, -44), (.48, -40), (1.15, -40), (1.36, -99), (TSU, -104)), 0., cles((0, 9), (.15, -16), (.25, -26), (.32, 14), (.43, -3), (1.15, 2), (1.30, 20), (TSU, 9)), fr(.36, 1.18))})
escamote(an, "super", "roue", lambda t: float(cles((0, 1), (.17, 1), (.295, 1.30), (.40, 1.22), (1.15, 1.24), (1.36, 1), (TSU, 1))(t)[0]))
# --- émote « la parade » : pas chassés, éventail à demi ouvert qui frémit, grand salut roue ouverte
TE = 2.0; K = lambda *k: cycle(TE, *k); s1 = lambda t, d=0.: np.sin(PI2 * (t - d)); b4 = lambda t: np.abs(np.sin(PI2 * t)); pa = lambda t: ss(1.38, 1.24, t) * ss(-.02, .10, t); gl = lambda t: ss(1.26, 1.42, t) * ss(1.98, 1.84, t); q_ = lambda t: 1 - pa(t) - gl(t)
TOE = lambda t: A(-6 + 4 * np.cos(PI2 * 2 * t), -9 * s1(t), 10 * s1(t, .05)) * pa(t) + A(-15, 0, 0) * gl(t) + A(-2, 0, 24) * q_(t)
an.clip("emote", TE, {**monde(TOE, lambda t: A(-.40 - .03 * s1(t), -.20, .90 + .05 * b4(t)) * pa(t) + A(-.46, -.10, 1.24) * gl(t) + GD * q_(t), lambda t: A(4, -22 + 10 * s1(t, .06), -14) * pa(t) + A(-10, -34, -30) * gl(t) + A(6, -22, 0) * q_(t), lambda t: A(.30, .06, .76 + .02 * b4(t)) * pa(t) + A(.47, -.10, 1.22) * gl(t) + GG * q_(t), lambda t: A(-3 + 7 * np.cos(PI2 * 2 * (t - .05)), 11 * s1(t, .04), 9 * s1(t, .1)) * pa(t) + A(-9, 0, 0) * gl(t) + A(-2, 0, 3) * q_(t)), "bassin": lambda t: A(.055 * s1(t), 0, -.045 + .045 * b4(t), 0, 6 * s1(t), -10 * s1(t)) * pa(t) + A(0, 0, .0, -4, 0, 0) * gl(t), "pied_g": lambda t: A(.02, 0, .085 * max(0, -s1(t)) ** 1.4, 26 * max(0, -s1(t)), 0) * pa(t) + A(.05, -.02, .05 * np.exp(-((t - 1.32) / .04) ** 2), 0, 0) * (gl(t) + 0), "pied_d": lambda t: A(-.02, 0, .085 * max(0, s1(t)) ** 1.4, 26 * max(0, s1(t)), 0) * pa(t),
    "machoire": lambda t: A(9 * b4(t) * pa(t) + 24 * gl(t) * ss(1.7, 1.5, t)), "paupiere": lambda t: A(.42, .42) * pa(t) + A(.95, .95) * gl(t) * ss(1.40, 1.48, t) * ss(1.80, 1.70, t), "sourcil": lambda t: A(.010, -4, 6 * s1(t)) * pa(t) + A(.014, -6, 0) * gl(t), "oreille": lambda t: A(8 * np.cos(PI2 * 2 * (t - .1)), 8 + 5 * s1(t, .1), 0) * pa(t) + A(8, 24, 0) * gl(t), "poing_g": lambda t: A(10, 0, -30) * pa(t) + A(-40, 0, 20) * gl(t), "*etire": lambda t: A(1 + .02 * np.cos(PI2 * 2 * t + np.pi)),
    **EV(lambda t: (.52 + .05 * np.cos(PI2 * 2 * t)) * pa(t) + 1.0 * gl(t) + .42 * q_(t), lambda t: (-40 + 4 * np.cos(PI2 * 2 * t)) * pa(t) - 30 * gl(t) - 80 * q_(t), lambda t: 11 * s1(t, .10) * pa(t), lambda t: 4., lambda t, i: 2.6 * np.sin(PI2 * 10 * t + i * 1.9))}, True)
AT = 3.0; TV = 1.3 + .2 * .9; VO = lambda t: ss(.22, .40, t) * ss(TV, TV - .22, t)
vd = K = None
gestes_base(an, .9, attente=AT, leve=(-.40, -.16, 1.26), joie=1.0, plus={"attente": EV(lambda t: .42 + .03 * np.sin(PI2 * t / AT * 2), lambda t: -104 + 1.5 * np.sin(PI2 * t / AT * 2 - .8), lambda t: 4 * np.sin(PI2 * t / AT - .7), 9., lambda t, i: 2.2 * np.sin(PI2 * (2 * t / AT) - .5 - .25 * i) + 5 * np.sin(PI2 * 9 * t + i * 1.7) * ss(1.70, 1.80, t) * ss(2.15, 2.0, t)),
    "touche": EV(lambda t: .42 + .22 * f1(ressort(.02, 1., 4, 6)(t)), lambda t: -104 + 12 * f1(ressort(0, 1., 4, 6)(t)), 0., 9.), "depot": EV(**FER),
    "victoire": {"=arme": A(-8, -26, -10), **EV(lambda t: .55 + .47 * VO(t), lambda t: -46 + 40 * VO(t) , 0., lambda t: 3., lambda t, i: 3 * np.sin(PI2 * round(9 * TV) / TV * t + i * 1.9) * VO(t))},
    "defaite": {"=arme": A(24, -30, -24), "=torse": som(lambda t: A(20, 0, 8), onde((3.5, 0, 0), 2.6, .1)), "=tete": som(lambda t: A(18, 0, -8), onde((3, 0, 8), 2.6, .2)), "=main_d": A(-.27, -.20, .74), "=main_g": A(.27, -.20, .72), **EV(.04, -127, lambda t: 2 * np.sin(PI2 * t / 2.6), 24.)},
    "ko": {"=arme": cles((0, (6, -22, -24)), (.3, (-30, -40, -20)), (.55, (4, -78, 0)), (1, (4, -80, 0))), "=main_d": cles((0, an.g["main_d"]), (.3, (-.38, -.16, 1.08)), (.55, (-.42, .06, .86)), (1, (-.42, .08, .84))), **EV(cles((0, .42), (.25, .5), (.46, 1.0), (.6, .93), (1, .95)), cles((0, -104), (.2, -60), (.42, -3), (1, -2)), 0., cles((0, 9), (.3, 20), (.45, -8), (.6, 0), (1, 0)))},
    "apparition": EV(cles((0, .22), (.2, .28), (.30, .92), (.42, .80), (.8, .42)), cles((0, -26), (.2, -20), (.30, -62), (.44, -50), (.8, -104)), 0., cles((0, -12), (.2, -14), (.31, 22), (.5, 4), (.8, 9))),
    "menu": EV(cles((0, .42), (2.6, .42), (2.78, .12), (3.0, .78), (3.12, .70), (3.55, .72), (4.0, .42), (4.2, .42)), cles((0, -104), (2.6, -104), (2.8, -90), (3.02, -26), (3.15, -34), (3.55, -32), (4.02, -104), (4.2, -104)), lambda t: 4 * np.sin(PI2 * t / 4.2), 9., lambda t, i: 2 * np.sin(PI2 * 3 * t / 4.2 - .25 * i) + 3 * np.sin(PI2 * 10 * t + i * 1.9) * ss(3.05, 3.15, t) * ss(3.65, 3.5, t))})
for c in an.clips: escamote(an, c, "extra_2", (lambda t: float(ss(.105, .070, t))) if c == "tir" else (lambda t: .001))
if __name__ == "__main__":
    hal = [("torse", gm + A(0, -.03, 0), .16, 0), ("arme", A(*Y(0, -.013, .572)), .13, 0), ("arme", A(*Y(0, -.013, -.572)), .13, 0)] + [(f"plume_{i}", PB + dirp(TH[i]) * LG[i] * .87 + A(0, -.05, 0), .20, 0) for i in range(0, NP, 2)]
    livrer_d(P, an, halos=hal, couleurs=[["40f0e0"], ["80e0ff"], ["ff60b0"]], force=.8, rythme=2.2, sonde=U(.05, ell((0, .005, .68), (.142, .122, .14)), ell((0, .0, .93), (.165, .138, .145))))
