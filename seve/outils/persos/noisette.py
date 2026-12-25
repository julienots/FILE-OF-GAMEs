from gestes_plus import *
FIN[0] = .588   # budget de triangles
P = Perso("noisette", 1.58)
squelette(P, bassin=.41, torse=.52, cou=.80, sommet=1.45, epaule=(.160, .01, .735), coude=(.31, .03, .60), poignet=(.41, -.02, .48), hanche=(.115, .01, .375), genou=(.135, -.03, .225), cheville=(.15, .03, .085), pointe=.21,
    oeil=(.142, -.225, 1.125), sourcil=(.150, -.33, 1.26), oreille=((.20, .04, 1.33), (.30, .08, 1.72)), queue=[(0, .12, .42), (0, .42, .44), (0, .64, .82), (0, .66, 1.36)], machoire=((0, -.17, .97), (0, -.34, .94)),
    extra_1=("torse", (.215, .0, .56), (.30, .02, .34)), canon=(0, -.12, .06))
P.palettes = [   # noisette ; brume (aviatrice de nuit d'hiver) ; artifice (nuit de fête)
    dict(poil=hexa("9a5f3e"), poil2=hexa("5e3222"), fonce=hexa("3f2119"), creme=hexa("f8e2c4"), nez=hexa("3a1a18"), iris=hexa("5aa83a"), blanc=hexa("fffdf6"), cil=hexa("38190f"), cuir=hexa("2f7a62"), cuir2=hexa("1d4f45"), laine=hexa("f7e6c8"), sangle=hexa("d8452f"), sac=hexa("d8452f"), sac2=hexa("8f2720"), metal=hexa("f2b53c"), verre=hexa("4fd0ee"), verre2=hexa("1c6fae"), noix=hexa("c98238"), noix2=hexa("6d3f1c"), cupule=hexa("7f9a3a"), meche=hexa("ffe9b0"), feu=hexa("ffb52a"), langue=hexa("e8606a"), bande=hexa("f0c48c"), motif=0),
    dict(poil=hexa("8d9cb4"), poil2=hexa("56648a"), fonce=hexa("2f3654"), creme=hexa("e6ecf8"), nez=hexa("2a2438"), iris=hexa("e88a1e"), blanc=hexa("fffdf6"), cil=hexa("20243c"), cuir=hexa("c22f3c"), cuir2=hexa("7c1a30"), laine=hexa("dfeaf8"), sangle=hexa("3a3f5e"), sac=hexa("3f6fb5"), sac2=hexa("27437a"), metal=hexa("dfe9f4"), verre=hexa("ffcf4a"), verre2=hexa("d4661c"), noix=hexa("8fd8f2"), noix2=hexa("3f86c4"), cupule=hexa("f4fbff"), meche=hexa("ffffff"), feu=hexa("5fe0ff"), langue=hexa("e8606a"), bande=hexa("dfe8f8"), motif=1),
    dict(poil=hexa("4b3a86"), poil2=hexa("2a1d5c"), fonce=hexa("1b1140"), creme=hexa("ffc7ec"), nez=hexa("150b30"), iris=hexa("ff4fa8"), blanc=hexa("fffdf6"), cil=hexa("150b30"), cuir=hexa("ffc52e"), cuir2=hexa("e8781e"), laine=hexa("ff8fcf"), sangle=hexa("24d0c0"), sac=hexa("24d0c0"), sac2=hexa("0f7f8c"), metal=hexa("ff5fae"), verre=hexa("a8ff5a"), verre2=hexa("1fa86a"), noix=hexa("ff5f8f"), noix2=hexa("b0206a"), cupule=hexa("ffe04a"), meche=hexa("ffffff"), feu=hexa("9dff4a"), langue=hexa("ff7ab0"), bande=hexa("ff9ad8"), motif=2)]

# ---------------------------------------------------------------- tête : joues gonflées, une noisette de côté
sc = (.142, -.225, 1.125)
crane = U(.09, ell((0, .02, 1.14), (.325, .30, .275)), miroir(ell((.175, -.10, 1.0), (.165, .165, .135))), ell((.245, -.10, .99), (.125, .135, .118)))
museau = U(.05, ell((0, -.255, 1.03), (.105, .115, .078)), miroir(ell((.045, -.305, 1.005), (.062, .062, .052))))
meches = miroir(U(.03, courbe([(.28, -.02, 1.05), (.39, .02, 1.02), (.455, .08, 1.045)], [.085, .055, .010]), courbe([(.25, .02, .95), (.345, .06, .90), (.41, .13, .885)], [.08, .05, .010])))
houppe = U(.02, courbe([(.03, -.02, 1.39), (.07, -.06, 1.52), (.02, -.15, 1.585)], [.075, .05, .008]), courbe([(-.04, .0, 1.39), (-.05, .0, 1.53), (-.13, -.05, 1.60)], [.075, .05, .008]), courbe([(.0, .08, 1.38), (.02, .14, 1.52), (.06, .10, 1.62)], [.075, .045, .008]))
bouche_ = courbe([(-.135, -.215, 1.040), (-.080, -.315, .990), (0, -.360, .972), (.080, -.315, .990), (.135, -.215, 1.040)], [.005, .015, .022, .015, .005])
cavite = ell((0, -.235, .955), (.078, .115, .034))
tete = S(.018, S(.03, U(.045, U(.045, crane, museau), meches, houppe), miroir(ell(sc, (.116, .125, .134)))), bouche_, cavite)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n); c = mel(L["poil"], L["poil2"], ss(1.28, 1.52, z + .03 * m) * .75 + ss(.10, .32, y) * .35 + .12 * ss(.1, .8, m))
    joue = ss(1.055, 1.035, z - .10 * ss(.10, .30, x) + .10 * ss(.36, .48, x) + .010 * np.sin(x * 58)) * ss(.10, .03, y); c = mel(c, L["creme"], joue)
    c = mel(c, L["creme"], (1 - ss(.155, .180, np.hypot((x - .150) * 1.0, (z - 1.135) * .98))) * (y < -.05) * .95)   # cercle clair autour des yeux
    c = mel(c, L["poil2"], (1 - ss(.020, .034, x)) * ss(1.09, 1.14, z) * (y < 0) * .6)
    c = mel(c, L["langue"] * A(1, .85, .85) + .12, (1 - ss(.02, .085, np.hypot(x - .255, (z - 1.0) * 1.2))) * (y < 0) * .45)
    for i in range(3): c = mel(c, L["fonce"], (1 - ss(.005, .010, np.hypot(x - .062 - .024 * (i % 2), z - 1.020 - .017 * (i - 1)))) * (y < -.28) * .8)
    c = mel(c, L["cil"], ss(.003, -.005, bouche_(p)) * (y < -.18) * ss(.088, .066, np.abs(p[:, 0])) * ss(1.004, .996, z)); return mel(c, L["langue"] * .38, ss(.010, .0, cavite(p)))
P.piece("tete", mailler(tete, (-.52, -.48, .76), (.52, .40, 1.68), 3000), "tete", p_tete)
P.piece("truffe", bille((0, -.372, 1.058), (.040, .030, .028), 12, 8), "tete", "nez", mat=.9)
P.piece("dents", mailler(U(.004, *[boite((x, -.350, .955), (.025, .014, .036), .010, rot(-6, 0, 0)) for x in (-.0265, .0265)]), (-.08, -.40, .88), (.08, -.30, 1.02), 170), "tete", "blanc", mat=.8, occ=.35)
mach = S(.010, U(.03, cone((0, -.15, .925), (0, -.285, .918), .080, .050), ell((0, -.18, .92), (.115, .09, .045))), ell((0, -.255, .962), (.066, .10, .030)))
P.piece("machoire", mailler(mach, (-.18, -.4, .80), (.18, -.02, 1.03), 340), "machoire", lambda p, n, L: mel(L["creme"], mel(L["langue"], L["langue"] * .5, ss(-.25, -.17, p[:, 1])), ss(.25, .6, n[:, 2]) * (np.hypot(p[:, 0] / .07, (p[:, 1] + .255) / .10) < 1.02)))
oeil(P, sc, .124, ouvert=56, penche=2, sx=.92, gros=.66, pup=.36, paup=lambda p, n, L: np.broadcast_to(L["poil"], p.shape))
P.piece2("cils", mailler(U(.004, *[courbe([(.238 - .02 * i, -.268 + .0 * i, 1.185 + .022 * i), (.285 - .018 * i, -.300, 1.212 + .026 * i), (.312 - .012 * i, -.300, 1.248 + .024 * i)], [.013, .010, .003]) for i in range(2)]), (.17, -.37, 1.12), (.37, -.18, 1.34), 150), "paupiere_{c}", "cil")
sourcil(P, [(.066, 1.268), (.140, 1.302), (.222, 1.282)], [.015, .023, .008], sur=U(.02, tete, miroir(ell(sc, .132))), e=.012)
# oreilles pointues à long pinceau
ore = S(.02, courbe([(.185, .04, 1.32), (.245, .055, 1.46), (.29, .075, 1.60)], [.115, .092, .014], ((.10, -1, .1), .55)), courbe([(.195, -.045, 1.34), (.25, -.03, 1.45), (.28, .0, 1.54)], [.070, .055, .010], ((.10, -1, .1), .75)))
P.piece2("oreille", mailler(ore, (.02, -.12, 1.2), (.44, .24, 1.66), 380), (["tete", "oreille_{c}"], .05), lambda p, n, L: mel(mel(L["poil"], L["poil2"], ss(1.44, 1.56, p[:, 2])), L["creme"], ss(.25, .55, -n[:, 1]) * (p[:, 1] < .035) * ss(1.56, 1.50, p[:, 2])))
pin = U(.010, courbe([(.265, .07, 1.53), (.305, .075, 1.66), (.375, .10, 1.80)], [.042, .040, .006]), courbe([(.28, .07, 1.54), (.345, .08, 1.63), (.425, .11, 1.69)], [.036, .032, .006]), courbe([(.25, .07, 1.55), (.265, .08, 1.66), (.30, .11, 1.755)], [.034, .030, .006]))
P.piece2("pinceau", mailler(pin, (.18, -.0, 1.46), (.48, .18, 1.84), 300), "oreille_{c}", lambda p, n, L: mel(L["poil2"], L["bande"] if L["motif"] else L["fonce"], ss(1.56, 1.66, p[:, 2])))
# lunettes d'aviatrice relevées sur le front
def surf(x, el, e=0.0):
    d = norm(A(x, -np.cos(np.radians(el)), np.sin(np.radians(el)))); q = A(0, .02, 1.14) + d * .20
    for _ in range(40): q = q - d * min(crane(q[None])[0], .05)
    return q + d * e, d
gc, gd_ = surf(.42, 51, .028); gd_ = norm(gd_ + A(-.12, 0, .05)); B = base(gd_, A(0, 0, 1)); BR = np.stack([np.cross(B[:, 1], gd_), B[:, 1], gd_], 1)
P.piece2("cerclage", mailler(S(.006, ell(gc, (.134, .120, .060), BR), ell(gc + gd_ * .055, (.096, .084, .070), BR)), gc - .18, gc + .18, 460), "tete", lambda p, n, L: mel(L["metal"], L["metal"] * A(.72, .52, .40), ss(.35, -.2, n[:, 2])), mat=.95)
P.piece2("verre", mailler(ell(gc + gd_ * .010, (.107, .095, .048), BR), gc - .15, gc + .15, 170), "tete", lambda p, n, L: (lambda u: mel(mel(L["verre2"], L["verre"], ss(-.7, .8, u)), A(1, 1, 1), ss(.05, .02, np.abs(u - .28)) * .85 + ss(.03, .01, np.abs(u - .46)) * .7))((p - gc * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)) @ A(.5, 0, 1) / .11), mat=1.0, occ=.3, lum=.05)
P.piece("pontet", mailler(cone(gc * A(-1, 1, 1) * A(.4, 1, 1), gc * A(.4, 1, 1), .022, .022), gc * A(-1, 1, 1) - .08, gc + .08, 90), "tete", "cuir", mat=.4)
san = I(.008, gonfle(crane, .018), lambda p: np.abs((p - A(0, .02, 1.14)) @ norm(A(0, .62, 1)) - .150) - .026); san = S(.01, san, miroir(ell(gc, (.125, .11, .10))), lambda p: p[..., 1] + .15 + 10 * (np.abs(p[..., 0]) > .2))
P.piece("sangle_l", mailler(san, (-.42, -.34, 1.02), (.42, .40, 1.46), 620), "tete", lambda p, n, L: mel(L["cuir2"], L["cuir2"] * 1.6 + .03, ss(.018, .014, np.abs((p - A(0, .02, 1.14)) @ norm(A(0, .62, 1)) - .150)) * (np.sin(p[:, 0] * 160 + p[:, 1] * 120) > -.3) * 0 + ss(.3, .9, n[:, 2]) * .3), mat=.35)

# ---------------------------------------------------------------- corps et blouson
tor = U(.05, ell((0, .0, .50), (.165, .145, .165)), ell((0, .0, .68), (.150, .125, .135)))
cp = corps(P, ((0, .0, .50), (.165, .145, .165)), ((0, .0, .68), (.150, .125, .135)), bras=(.064, .056, .054), jambes=(.098, .078, .064))
E_, C_, M_ = (A(*P.J[k]) for k in ("epaule", "coude", "poignet")); ua = norm(M_ - C_)
def region(p):
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); x, y, z = q[..., 0], q[..., 1], q[..., 2]; bras = x > .235 - .05 * (z > .6)
    bas_ = np.where(bras, -1, .468 - .03 * ss(.0, .14, y) - z); ouv = np.where(y < 0, .006 + .075 * np.clip((z - .66) / .12, 0, 1.2) + .04 * np.clip((.58 - z) / .1, 0, 1.2) - x, -1); return np.maximum.reduce([bas_, ouv, (q - C_) @ ua - .085, z - .80])
def dbras(p): q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1); return (q - C_) @ ua
def p_corps(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n); c = mel(L["poil"], L["poil2"], ss(.2, .9, m) * .25 + ss(.02, .14, y) * .3); c = mel(c, L["creme"], ss(.105, .085, x - .015 * np.sin(z * 60)) * (y < 0) * (z > .25)); return mel(c, L["fonce"], ss(.235, .205, z + .012 * np.sin(np.arctan2(y, x - .14) * 6)))
P.piece("corps", mailler(rentre(cp, region), (-.50, -.24, .03), (.50, .24, .88), 1500), OS_CORPS, p_corps)
blo = coquille(cp, .032, region, .013)
def p_blo(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; r = region(p); c = mel(L["cuir"], L["cuir2"], ss(.66, .47, z) * .6 + ss(.2, .9, bruit(p, 26, 3)) * .22); c = mel(c, L["cuir"] * 1.3 + .04, ss(.4, .9, n[:, 2]) * .35)
    c = mel(c, L["laine"] * .92, ss(.012, .005, cp(p))); c = mel(c, L["laine"], ss(-.024, -.014, r) * (y < 0) * (x < .2)); c = mel(c, L["cuir2"], ss(.022, .014, np.abs(z - .492 + .03 * ss(0, .14, y))) * (x < .24) * .9)
    s = (np.abs(r + .040) < .0032) & (np.sin((z + x) * 200) > -.2); c = mel(c, L["metal"], s * .7); return mel(c, L["cuir2"], ss(.006, .002, np.abs(x - .155 - .02 * np.sin(z * 9))) * (z > .6) * .8)
P.piece("blouson", mailler(blo, (-.46, -.24, .38), (.46, .26, .86), 1300), OS_CORPS, p_blo, mat=.42)
def laine(p, n, L): return mel(L["laine"], L["laine"] * A(.80, .66, .66), ss(.0, .9, np.sin(p[:, 0] * 95) * np.sin(p[:, 1] * 95 + 1) + np.sin(p[:, 2] * 95 + 2) * .7) * .35)
col = U(.02, flocons((0, .008, .765), .165, .062, 11, (0, -.25, 1)), flocons((0, .0, .815), .135, .058, 9, (0, -.25, 1), dec=.5), miroir(U(.02, ell((.055, -.180, .715), .050), ell((.095, -.170, .660), .044))))
P.piece("col", mailler(col, (-.27, -.29, .56), (.27, .27, .92), 1150), "torse", laine)
k = C_ + ua * .098; P.piece2("poignet", mailler(flocons(tuple(k), .054, .036, 7, tuple(ua), k=.014), k - .12, k + .12, 330), "avant_bras_{c}", laine)
P.piece("tirette", bille(A(*face(blo, .006, .60, .004)), (.013, .010, .022), 8, 6), "torse", "metal", mat=.9)
ba = A(*face(blo, .10, .625, .004)); P.piece("ailes", mailler(U(.004, ell(ba, (.017, .012, .017)), *[ell(ba + A(s * .036, .006, .006), (.030, .008, .013), rot(0, -s * 22, s * 14)) for s in (-1, 1)]), ba - .08, ba + .08, 170), "torse", "metal", mat=.95)
# besace pleine de noisettes, sangle en travers
nb = norm(A(.38, 0, .33)); ban = I(.006, gonfle(tor, .050), lambda p: np.abs((p - A(.035, 0, .615)) @ nb) - .021)
P.piece("sangle", mailler(ban, (-.26, -.24, .36), (.26, .24, .86), 560), ["torse", "bassin"], lambda p, n, L: mel(L["sangle"], L["sangle"] * .55, ss(.010, .016, np.abs((p - A(.035, 0, .615)) @ nb))), mat=.3)
SC = A(.305, -.005, .425); RS = rot(0, 10, 0)
sac = S(.012, U(.03, boite(SC, (.090, .145, .108), .055, RS), ell(SC + A(.012, 0, -.03), (.115, .162, .100))), ell(SC + A(-.01, 0, .12), (.070, .122, .090)))
def p_sac(p, n, L): z = (p - SC) @ RS[:, 2]; c = mel(L["sac"], L["sac2"], ss(.04, -.10, z) * .7); c = mel(c, L["sac2"], ss(.060, .070, z)); c = mel(c, L["sac2"] * .6, ss(.0, -.03, sac(p) - 0) * 0 + ss(.05, .02, np.linalg.norm((p - SC - A(-.01, 0, .12)) / A(.070, .122, .090), axis=1) - 1) * (z > .03)); s = (np.abs(z - .036) < .0035) & (np.sin(p[:, 1] * 200) > -.2); return mel(c, L["bande"], s * .9)
P.piece("sac", mailler(sac, SC - A(.16, .20, .18), SC + A(.16, .20, .17), 560), "extra_1", p_sac, mat=.3)
rab = I(.008, S(.004, gonfle(sac, .016), gonfle(sac, .002)), lambda p: np.maximum.reduce([.03 - (p[..., 0] - SC[0]), np.abs(p[..., 1]) - .105 - .3 * np.clip(p[..., 2] - SC[2] + .02, -.05, 0), SC[2] - .055 - p[..., 2], p[..., 2] - SC[2] - .10]))
P.piece("rabat", mailler(rab, SC - A(.02, .19, .12), SC + A(.18, .19, .16), 260), "extra_1", lambda p, n, L: mel(L["sac2"], L["bande"], (1 - ss(.026, .030, np.hypot(p[:, 1], p[:, 2] - SC[2] + .006)))), mat=.35)
def noix(c, r, R=np.eye(3), t=1.0):
    """Noisette ventrue et sa cupule dentelée."""
    c = A(*c); return U(.012, ell(c, (r * .97, r * .97, r), R), cone(c - R[:, 2] * r * .75, c - R[:, 2] * r * 1.18, r * .30, r * .06)), I(.006, S(.004, ell(c + R[:, 2] * r * .06, r * 1.13), ell(c - R[:, 2] * r * .10, r * 1.07)), lambda p: (lambda q: r * .22 + r * .14 * np.sin(np.arctan2(q[..., 1], q[..., 0]) * 7) - q[..., 2])((p - c) @ R))
def p_noix(c, r, R):
    def f(p, n, L): q = (p - c) @ R; a = np.arctan2(q[:, 1], q[:, 0]); C = mel(L["noix"], L["noix2"], ss(.2, .95, np.sin(a * 9 + np.sin(q[:, 2] / r * 3))) * .35 + ss(-.4, -1.1, q[:, 2] / r) * .7); return np.clip(mel(C, L["noix"] * 1.35 + .05, ss(.4, 1, n[:, 2]) * .35), 0, 1)
    return f
def p_cup(c, r, R): return lambda p, n, L: (lambda q: mel(L["cupule"], L["cupule"] * .55, ss(.2, .8, np.sin(np.arctan2(q[:, 1], q[:, 0]) * 12) * np.sin(q[:, 2] / r * 9))))((p - c) @ R)
for i, (d, r, rx) in enumerate(((A(-.012, -.075, .108), .066, (20, 10, 0)), (A(.012, .035, .128), .070, (-150, 20, 0)), (A(-.03, .105, .095), .056, (30, -20, 0)))):
    R = rot(*rx); c = SC + d; f1, f2 = noix(c, r, R); P.piece(f"noix_{i}", mailler(f1, c - r * 1.5, c + r * 1.5, 130), "extra_1", p_noix(c, r, R), mat=.7); 
    if i != 1: P.piece(f"cupule_{i}", mailler(f2, c - r * 1.5, c + r * 1.5, 150), "extra_1", p_cup(c, r, R))
P.piece("meche_s", tube([tuple(SC + A(.012, .035, .19)), tuple(SC + A(.03, .02, .235)), tuple(SC + A(.06, .035, .25))], [.010, .009, .008], 5, 3), "extra_1", "meche")
# membres
f, b, h = poing(P, .106); P.piece2("main", mailler(f, b, h, 540), "main_{c}", lambda p, n, L: mel(L["fonce"], L["poil2"], ss(.3, 1, n[:, 2]) * .5))
P.piece2("pied", mailler(*pied(P, .095, .21, .09), 430), "pied_{c}", lambda p, n, L: mel(mel(L["fonce"], L["poil2"], ss(.3, 1, n[:, 2]) * .5), L["fonce"] * .55, ss(.02, .008, p[:, 2])))
# ---------------------------------------------------------------- queue : panache immense, plus haut que la tête
Q = [(0, .10, .43), (0, .28, .37), (0, .50, .45), (0, .66, .72), (0, .68, 1.04), (0, .62, 1.34), (0, .70, 1.62), (0, .88, 1.72), (0, 1.0, 1.60)]
que = U(.05, courbe(Q, [.055, .10, .165, .225, .260, .250, .190, .115, .012]), miroir(U(.03, courbe([(.10, .60, .64), (.24, .66, .80), (.335, .66, .98)], [.14, .095, .010]), courbe([(.12, .66, .96), (.27, .70, 1.12), (.36, .70, 1.33)], [.15, .10, .010]), courbe([(.10, .64, 1.28), (.23, .68, 1.46), (.29, .74, 1.66)], [.14, .09, .010]))), courbe([(0, .72, .62), (.03, .90, .72), (0, .99, .88)], [.13, .09, .010]), courbe([(0, .76, .98), (-.04, .96, 1.08), (0, 1.03, 1.26)], [.14, .09, .010]), courbe([(0, .56, .44), (-.02, .74, .44), (.0, .86, .52)], [.10, .075, .010]))
def p_queue(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; m = poils(p, n, 26, 9); ax = np.abs(x) + .018 * np.sin(z * 40) + .02 * m; c = mel(L["poil"], L["poil2"], .35 * ss(.2, .9, m)); c = mel(c, L["bande"], ss(.17, .27, ax) * .9); c = mel(c, L["poil2"], ss(.10, .055, ax) * (n[:, 1] > -.2) * .85)
    c = mel(c, L["fonce"], ss(.44, .36, z + .02 * m) * .5); c = mel(c, L["creme"], ss(1.60, 1.70, z + .03 * m) * .95)
    if L["motif"] == 1: c = mel(c, L["creme"], ss(.15, .45, np.sin(z * 13 + y * 9 + .35 * m)) * ss(.5, .6, z) * .95)
    if L["motif"] == 2: a = np.arctan2(x, y - .45); e = etoiles(a * 2.6, z * 5.2); c = mel(c, L["meche"], e * (z < 1.6)); e2 = etoiles(a * 2.6 + 7.5, z * 5.2 + 3.5); c = mel(c, L["feu"], e2 * (z < 1.6))
    return c
P.piece("queue", mailler(que, (-.44, .0, .22), (.44, 1.14, 1.90), 1900), ["bassin", "queue_1", "queue_2", "queue_3"], p_queue)
# ---------------------------------------------------------------- noisette à mèche, dans la main droite
O = P.p_arme; NC = O + A(.0, -.075, .060); RN = rot(155, 0, 8); f1, f2 = noix(NC, .116, RN)
P.piece("noix", mailler(f1, NC - .18, NC + .18, 330), "arme", p_noix(NC, .116, RN), mat=.75); P.piece("cupule", mailler(f2, NC - .19, NC + .19, 330), "arme", p_cup(NC, .098, RN))
mc = [tuple(NC + A(0, .01, .118)), tuple(NC + A(.01, .015, .175)), tuple(NC + A(.045, .0, .21)), tuple(NC + A(.075, -.01, .205))]
P.piece("meche", tube(mc, [.012, .010, .010, .009], 7, 4), "arme", "meche")
et = NC + A(.085, -.012, .205); P.piece("etincelle", mailler(U(.006, ell(et, .022), *[cone(et, et + norm(A(*d)) * .062, .013, .001) for d in ((1, 0, .3), (-.3, 0, 1), (.4, -.9, .3), (.2, .9, .4), (.3, 0, -1), (-.8, -.5, -.2))]), et - .08, et + .08, 260), "arme", lambda p, n, L: np.clip(mel(L["feu"] * .6 + .45, L["feu"], ss(.015, .045, np.linalg.norm(p - et, axis=1))), 0, 1), emi=1.2, occ=0)
P.ressorts = ["oreille_g", "oreille_d", "queue_1", "queue_2", "queue_3", "extra_1"]

# ---------------------------------------------------------------- gestes
an = AnimPlus(P, dict(main_d=(-.35, -.20, .60), main_g=(.35, -.13, .50), arme=(4, 0, 12), torse=(4, 0, -8), tete=(-13, 0, 6), pied_g=(.02, -.04, 0, 0, 10), pied_d=(-.02, .05, 0, 0, 16)))
an.course(T=.38, foulee=.52, appui=.33, haut=.115, rebond=.05, penche=14, roulis=6, lacet=14, bassin=-.045, plus={"main_g": lambda t: A(.0, .15 * np.sin(PI2 * t / .38 + .6), .06), "arme": onde((6, 0, 5), .19), "extra_1": lambda t: A(-6 + 10 * np.sin(PI2 * t / .19), 10 + 7 * np.sin(PI2 * t / .19 + .6), 0), "queue": A(14, 0, 0)})
# Tir : bras armé derrière l'oreille, lâcher à 0,067 s, la main replonge dans la besace et ressort une noisette
an.clip("tir", .5, {"main_d": cles((0, (-.02, .24, .40)), (.033, (.0, .16, .44)), (.067, (.12, -.24, .36)), (.10, (.20, -.26, .10)), (.15, (.26, -.14, -.12)), (.27, (.50, -.09, .02)), (.32, (.53, -.05, -.03)), (.40, (.20, -.10, .14)), (.5, (0, 0, 0))), "arme": cles((0, (-60, 0, 0)), (.067, (40, 0, -8)), (.15, (60, 0, -10)), (.32, (0, 0, 60)), (.5, (0, 0, 0))),
    "torse": cles((0, (-14, 0, -30)), (.033, (-6, 0, -20)), (.067, (15, 0, 24)), (.12, (20, 0, 32)), (.30, (8, 6, 12)), (.5, (0, 0, 0))), "tete": cles((0, (6, 0, 18)), (.067, (-8, 0, -14)), (.14, (-10, 0, -20)), (.30, (6, 0, 6)), (.5, (0, 0, 0))), "main_g": cles((0, (-.02, -.18, .20)), (.067, (.08, .14, .02)), (.14, (.08, .16, -.02)), (.30, (.10, .04, .14)), (.5, (0, 0, 0))), "poing_d": cles((0, (-40, 0, 0)), (.067, (30, 0, 0)), (.15, (40, 0, 0)), (.5, (0, 0, 0))),
    "machoire": cles((0, 4), (.06, 22), (.2, 8), (.5, 0)), "sourcil": cles((0, (-.006, 6, 0)), (.07, (-.012, 12, 0)), (.3, (.012, -4, 0)), (.5, (0, 0, 0))), "paupiere": cles((0, (.1, .1)), (.06, (.4, .25)), (.2, (0, 0)), (.5, (0, 0))), "oreille": ressort(.05, (34, 0, 0), 4, 6), "queue": ressort(.05, (-30, 0, 0), 3.4, 5), "extra_1": som(ressort(.07, (0, 26, 0), 4, 5), cles((0, (0, 0, 0)), (.26, (0, 0, 0)), (.32, (10, -8, 0)), (.42, (0, 6, 0)), (.5, (0, 0, 0))))})
escamote(an, "tir", "arme", cles((0, 1), (.067, 1), (.10, .001), (.30, .001), (.367, 1.25), (.433, .95), (.5, 1)))
# Averse : elle empoigne la besace, plie, et la vide vers le ciel
SB = .92
an.clip("super", SB, {"racine": cles((0, (0,) * 6), (.24, (0,) * 6), (.38, (0, 0, .20, 0, 0, 0)), (.44, (0, 0, .21, 0, 0, 0)), (.56, (0,) * 6), (SB, (0,) * 6)), "bassin": cles((0, (0,) * 6), (.10, (0, .02, -.05, 8, 0, 6)), (.22, (0, .03, -.14, 20, 0, 0)), (.34, (0, -.04, .03, -10, 0, 0)), (.55, (0, -.02, .0, -4, 0, 0)), (.62, (0, .01, -.09, 9, 0, 0)), (.76, (0, 0, .005, 0, 0, 0)), (SB, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.10, (8, 4, 24)), (.22, (24, 0, 4)), (.34, (-22, 0, 6)), (.50, (-20, 0, 6)), (.64, (10, 0, 0)), (SB, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.10, (12, 4, 14)), (.22, (6, 0, 0)), (.34, (-20, 0, -4)), (.50, (-24, 0, -4)), (.66, (4, 0, 0)), (SB, (0, 0, 0))),
    "=main_g": cles((0, (.35, -.13, .50)), (.10, (.36, -.12, .44)), (.22, (.17, -.34, .36)), (.33, (.16, -.32, 1.02)), (.50, (.17, -.30, 1.02)), (.68, (.33, -.20, .52)), (SB, (.35, -.13, .50))), "=main_d": cles((0, (-.35, -.20, .60)), (.10, (.10, -.30, .46)), (.22, (-.13, -.34, .36)), (.33, (-.14, -.32, 1.02)), (.50, (-.15, -.30, 1.02)), (.68, (-.33, -.22, .56)), (SB, (-.35, -.20, .60))), "poing_g": cles((0, (0, 0, 0)), (.22, (-20, 0, 0)), (.34, (-50, 0, 0)), (.5, (-50, 0, 0)), (.7, (0, 0, 0)), (SB, (0, 0, 0))), "poing_d": cles((0, (0, 0, 0)), (.22, (-20, 0, 0)), (.34, (-50, 0, 0)), (.5, (-50, 0, 0)), (.7, (0, 0, 0)), (SB, (0, 0, 0))),
    "pied_g": cles((0, (0,) * 5), (.27, (0,) * 5), (.33, (0, .0, 0, 34, 0)), (.42, (.03, .08, -.02, 60, 0)), (.55, (0, 0, 0, 6, 0)), (.58, (0,) * 5), (SB, (0,) * 5)), "pied_d": cles((0, (0,) * 5), (.27, (0,) * 5), (.33, (0, 0, 0, 34, 0)), (.42, (-.03, -.02, .06, 40, 0)), (.55, (0, 0, 0, 6, 0)), (.58, (0,) * 5), (SB, (0,) * 5)),
    "queue": cles((0, (0, 0, 0)), (.22, (-22, 0, 0)), (.36, (30, 0, 0)), (.60, (-18, 0, 0)), (.76, (8, 0, 0)), (SB, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.24, (-14, 0, 0)), (.36, (34, 0, 0)), (.58, (-22, 0, 0)), (.75, (6, 0, 0)), (SB, (0, 0, 0))), "machoire": cles((0, 0), (.2, 4), (.34, 28), (.56, 24), (SB, 0)), "sourcil": cles((0, (0, 0, 0)), (.2, (-.010, 12, 0)), (.36, (.022, -6, 0)), (.6, (.02, -6, 0)), (SB, (0, 0, 0))), "*etire": cles((0, 1), (.22, .93), (.34, 1.07), (.46, 1.0), (.62, .92), (.76, 1.02), (SB, 1))})
an.echelles = getattr(an, "echelles", {}); escamote(an, "super", "arme", cles((0, 1), (.10, .001), (.70, .001), (.80, 1.2), (.88, 1), (SB, 1)))
def tient_sac(t, W, p):
    R = W["torse"] @ rot(*cles((0, (0, 0, 0)), (.12, (0, 0, -20)), (.22, (10, 0, -90)), (.31, (-10, 0, -90)), (.37, (38, 0, -90)), (.42, (-26, 0, -90)), (.50, (-20, 0, -90)), (SB, (0, 0, 0)))(t)); m = (p["main_g"] + p["main_d"]) / 2; return m + W["torse"] @ A(0, -.06, .08) - R @ (SC - P.os["extra_1"][0]), R
lache(an, "super", "extra_1", tient_sac, cles((0, 0), (.10, 0), (.17, 1), (.52, 1), (.68, 0), (SB, 0)))
# Émote : elle jongle avec sa noisette allumée, d'une main à l'autre, en se dandinant
TE = 1.8; bt = lambda t: np.cos(PI2 * 2 * (t - .1) / TE); cs = lambda t: np.sin(PI2 * (t - .02) / TE)
an.clip("emote", TE, {"bassin": lambda t: A(.055 * cs(t), 0, -.045 - .045 * bt(t), 5, 5 * cs(t), 8 * cs(t)), "torse": lambda t: A(-3 + 5 * bt(t), -8 * cs(t), 10 * cs(t)), "tete": lambda t: A(-14 - 9 * np.cos(PI2 * 2 * (t - .5) / TE), 6 * cs(t + .1), -20 * np.sin(PI2 * (t - .5) / TE)),
    "=main_d": cycle(TE, (.0, (-.33, -.27, .50)), (.10, (-.32, -.28, .46)), (.20, (-.31, -.28, .74)), (.40, (-.36, -.22, .60)), (.85, (-.40, -.16, .56)), (1.45, (-.33, -.27, .60)), (1.65, (-.32, -.28, .58))), "=main_g": cycle(TE, (.0, (.38, -.18, .56)), (.55, (.33, -.27, .60)), (.75, (.32, -.28, .58)), (.90, (.33, -.27, .48)), (1.0, (.32, -.28, .46)), (1.10, (.31, -.28, .74)), (1.30, (.36, -.22, .60))), "poing_d": A(-55, 0, 0), "poing_g": A(-55, 0, 0),
    "pied_g": cycle(TE, (0, (.02, 0, 0, 0, 4)), (.25, (.02, 0, 0, 0, 4)), (.42, (.06, -.02, .10, 18, 10)), (.60, (.03, -.02, 0, 0, 6)), (1.7, (.02, 0, 0, 0, 4))), "pied_d": cycle(TE, (0, (-.02, 0, 0, 0, 4)), (1.15, (-.02, 0, 0, 0, 4)), (1.32, (-.06, -.02, .10, 18, 10)), (1.50, (-.03, -.02, 0, 0, 6)), (1.7, (-.02, 0, 0, 0, 4))),
    "queue": lambda t: A(8 * np.cos(PI2 * 2 * (t - .3) / TE), 0, -30 * np.sin(PI2 * (t - .22) / TE)), "queue_bout": lambda t: A(5 * np.cos(PI2 * 2 * (t - .4) / TE), 0, -16 * np.sin(PI2 * (t - .36) / TE)), "oreille": lambda t: A(12 * np.cos(PI2 * 2 * (t - .22) / TE), 0, 0), "extra_1": lambda t: A(0, 12 + 12 * np.cos(PI2 * 2 * (t - .2) / TE), 0), "machoire": lambda t: A(12 + 8 * bt(t)), "sourcil": lambda t: A(.018 + .008 * bt(t), -5, 0), "paupiere": cligne(.92, d=.2)}, True)
def jongle(t, W, p):
    g = p["main_g"] + W["main_g"] @ (P.os["main_g"][1] - P.os["main_g"][0]) * .55; d_ = p["arme"]; t = (t - .2) % TE; R = W["torse"]
    if t < .62: s = t / .62; return d_ + (g - d_) * s + R @ A(0, -.26, .84) * 4 * s * (1 - s), R @ rot(-720 * s, 0, 0)
    if t < .90: return g, R
    if t < 1.52: s = (t - .90) / .62; return g + (d_ - g) * s + R @ A(0, -.26, .84) * 4 * s * (1 - s), R @ rot(-720 * s, 0, 0)
    return d_, R
lache(an, "emote", "arme", jongle)
gestes_base(an, .75, attente=2.2, leve=(-.32, -.12, 1.10), joie=1.2, plus={"menu": {"main_d": cles((0, (0, 0, 0)), (.9, (0, 0, 0)), (1.05, (.02, -.04, -.10)), (1.2, (.03, -.05, .16)), (1.45, (.02, -.03, .05)), (1.85, (.02, -.04, .08)), (1.98, (.02, -.04, -.06)), (2.4, (0, 0, 0)), (4.2, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (1.1, (0, 0, 0)), (1.5, (-14, 0, -10)), (1.9, (4, 0, -8)), (2.4, (0, 0, 0)), (4.2, (0, 0, 0))), "extra_1": onde((0, 5, 0), 2.1, .2)}, "victoire": {"extra_1": cles((0, (0, 0, 0)), (.25, (0, 0, 0)), (.45, (0, 34, 0)), (.8, (0, 0, 0)), (1.45, (0, 0, 0)))}, "ko": {"main_g": cles((0, (0, 0, 0)), (.42, (0, 0, 0)), (.60, (.12, .30, -.06)), (.70, (.12, .24, -.04)), (.80, (.12, .30, -.06)), (1, (.12, .30, -.06))), "queue": cles((0, (0, 0, 0)), (.25, (-14, 0, 0)), (.42, (10, 24, 0)), (.60, (-6, 38, 0)), (1, (-6, 38, 0)))}, "apparition": {"extra_1": ressort(.2, (0, 30, 0), 4, 5)}})
lache(an, "menu", "arme", lambda t, W, p: (p["arme"] + A(0, 0, 4 * .42 * (s := np.clip((t - 1.2) / .65, 0, 1)) * (1 - s)), W["torse"] @ rot(4 - 720 * s, 0, 12)), lambda t: float(1.2 < t < 1.85))
if __name__ == "__main__": livrer_plus(P, an)
