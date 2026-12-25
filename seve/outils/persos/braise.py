from commun import *
from gestes_plus import emote   # seulement elle : le reste des outils ne change pas
FIN[0] = .575   # budget de triangles
P = Perso("braise", 1.68)
squelette(P, bassin=.46, torse=.58, cou=.90, sommet=1.6, epaule=(.175, .01, .83), coude=(.33, .04, .69), poignet=(.44, -.01, .55), hanche=(.12, .01, .42), genou=(.14, -.03, .25), cheville=(.15, .03, .09), pointe=.2,
    oeil=(.150, -.232, 1.240), sourcil=(.155, -.36, 1.375), oreille=((.2, .03, 1.44), (.34, .07, 1.88)), queue=[(0, .13, .46), (0, .36, .52), (0, .56, .74), (0, .60, 1.06)], machoire=((0, -.2, 1.05), (0, -.42, 1.03)),
    extra_1=("torse", (.1, .12, .93), (.2, .32, .84)), extra_2=("extra_1", (.2, .32, .84), (.28, .50, .70)), canon=(0, -.60, .03))
P.palettes = [dict(poil=hexa("ec6f26"), fonce=hexa("4a2723"), creme=hexa("ffe8c8"), nez=hexa("2a1a20"), iris=hexa("38b26b"), blanc=hexa("fffdf6"), cil=hexa("35191c"), foulard=hexa("17b3a6"), foulard2=hexa("ffd75e"), veste=hexa("6b3247"), doublure=hexa("f0b04a"), cuir=hexa("8b4a26"), metal=hexa("d9893a"), courge=hexa("e98a1f"), courge2=hexa("3f7a35"), bois=hexa("7a4526"), braise=hexa("ff7a1c"), langue=hexa("e8606a"), poil2=hexa("c94b1c")),
    dict(poil=hexa("8f9bb8"), fonce=hexa("2b2f4d"), creme=hexa("f3f6ff"), nez=hexa("1e1c2e"), iris=hexa("f7a11b"), blanc=hexa("fffdf6"), cil=hexa("1f2138"), foulard=hexa("e2364f"), foulard2=hexa("ffffff"), veste=hexa("2f4f8f"), doublure=hexa("d9e6ff"), cuir=hexa("4a4460"), metal=hexa("d9e3f2"), courge=hexa("6fc6e8"), courge2=hexa("f4fbff"), bois=hexa("4d4a68"), braise=hexa("3fd8ff"), langue=hexa("e8606a"), poil2=hexa("6573a0")),
    dict(poil=hexa("33283d"), fonce=hexa("170f1f"), creme=hexa("ff9b54"), nez=hexa("0f0a14"), iris=hexa("ff4f3a"), blanc=hexa("fff6e0"), cil=hexa("0f0a14"), foulard=hexa("ffc62e"), foulard2=hexa("e4392c"), veste=hexa("b3252f"), doublure=hexa("ffd36b"), cuir=hexa("3a2330"), metal=hexa("ffcf4a"), courge=hexa("7a2f8f"), courge2=hexa("ff9b2e"), bois=hexa("2c1c2b"), braise=hexa("ff4fd0"), langue=hexa("ff7a8a"), poil2=hexa("5a3a5e"))]

# ---------------------------------------------------------------- tête
crane = U(.09, ell((0, .03, 1.24), (.345, .315, .30)), miroir(ell((.17, -.07, 1.11), (.19, .19, .15))))
museau = cone((0, -.24, 1.115), (0, -.47, 1.10), .135, .062)
meches = miroir(U(.03, courbe([(.27, -.06, 1.13), (.40, -.02, 1.08), (.50, .05, 1.055)], [.085, .06, .012]), courbe([(.25, -.03, 1.05), (.35, .02, .97), (.43, .09, .925)], [.08, .055, .012]), courbe([(.29, -.02, 1.21), (.40, .04, 1.19), (.475, .11, 1.20)], [.075, .045, .010])))
houppe = U(.02, courbe([(.02, -.14, 1.50), (.00, -.27, 1.60), (-.08, -.36, 1.585)], [.085, .062, .010]), courbe([(.08, -.08, 1.50), (.11, -.18, 1.62), (.06, -.29, 1.665)], [.08, .055, .010]), courbe([(-.07, -.08, 1.50), (-.13, -.18, 1.58), (-.21, -.25, 1.555)], [.075, .05, .010]), courbe([(.0, .02, 1.5), (.03, .02, 1.64), (.0, -.06, 1.735)], [.08, .05, .010]))
sc = (.150, -.232, 1.240)
tete = S(.03, U(.045, U(.05, crane, museau), meches, houppe), miroir(ell(sc, (.118, .125, .134))), ell((0, -.36, 1.035), (.10, .20, .032)), courbe([(.05, -.43, 1.052), (.105, -.33, 1.075), (.145, -.25, 1.125)], [.010, .012, .004]))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["poil"], L["poil2"], ss(1.36, 1.6, z) * .5 + ss(.05, .3, y) * .4)
    # masque crème : joues, museau, menton, taches au-dessus des yeux
    b = 1.175 + .06 * ss(.06, .3, x) - .10 * ss(.36, .5, x) + .008 * np.sin(x * 60); cr = ss(b + .014, b - .014, z) * ss(.12, .04, y); mus = ss(1.150, 1.128, z + .10 * (x < .035) * 0 + x * .25) * (y < -.3)
    front = 1 - ss(.048, .066, np.hypot((x - .115) * 1.1, (z - 1.415) * 1.5)); c = mel(c, L["creme"], np.maximum(np.where(y < -.33, mus, cr), front * 0))
    c = mel(c, L["fonce"], ss(1.60, 1.70, z + .06 * np.sin(x * 40)) * .75); c = mel(c, L["fonce"], (1 - ss(.012, .02, np.abs(p[:, 0]))) * (y < -.44) * ss(1.09, 1.075, z) * (z > 1.03))
    c = mel(c, L["fonce"], ss(1.052, 1.036, z) * (x < .1) * (y < -.2) * (n[:, 2] < -.2))
    for i in range(3): c = mel(c, L["fonce"], (1 - ss(.006, .011, np.hypot(x - .055 - .022 * (i % 2), z - 1.112 - .016 * (i - 1)))) * (y < -.34) * .7)
    return c
P.piece("tete", mailler(tete, (-.56, -.6, .84), (.56, .42, 1.80), 2700), "tete", p_tete)
P.piece("truffe", bille((0, -.525, 1.128), (.050, .040, .036), 14, 9), "tete", "nez", mat=.9)
mach = U(.02, cone((0, -.24, 1.03), (0, -.435, 1.045), .085, .044), ell((0, -.2, 1.02), (.10, .10, .05)))
mach = S(.008, mach, ell((0, -.36, 1.085), (.062, .115, .035)))
P.piece("machoire", mailler(mach, (-.2, -.55, .9), (.2, -.02, 1.14), 420), "machoire", lambda p, n, L: mel(L["creme"], L["langue"] * .8, ss(.2, .6, n[:, 2]) * (p[:, 1] < -.25)))
croc = tube([(.036, -.445, 1.062), (.038, -.450, 1.035)], [.012, .003], 7, 3); P.piece("croc", croc, "tete", "blanc", mat=.6, occ=.2)
oeil(P, sc, .126, ouvert=46, penche=13, sx=.92, gros=.62)
sourcil(P, [(.050, 1.362), (.140, 1.412), (.245, 1.430)], [.021, .029, .009], sur=U(.02, tete, miroir(ell(sc, .132))))
ore = S(.02, courbe([(.19, .03, 1.42), (.27, .045, 1.63), (.35, .075, 1.90)], [.135, .115, .016], ((.12, -1, 0), .55)), courbe([(.205, -.055, 1.45), (.275, -.04, 1.63), (.335, .01, 1.80)], [.085, .068, .010], ((.12, -1, 0), .75)))
P.piece2("oreille", mailler(ore, (.0, -.14, 1.3), (.5, .24, 1.96), 460), (["tete", "oreille_{c}"], .05), lambda p, n, L: mel(mel(L["poil"], L["fonce"], ss(1.69, 1.75, p[:, 2] + .02 * np.sin(p[:, 0] * 70))), L["creme"], ss(.25, .55, -n[:, 1]) * (p[:, 1] < .035) * ss(1.86, 1.76, p[:, 2]) * ss(1.40, 1.48, p[:, 2])))
duvet = U(.012, *[courbe([(.17 + i * .035, -.03, 1.44), (.185 + i * .04, -.10, 1.52), (.21 + i * .035, -.115, 1.60 - .02 * i)], [.036, .026, .006]) for i in range(3)])
P.piece2("duvet", mailler(duvet, (.08, -.2, 1.36), (.36, .06, 1.68), 240), "oreille_{c}", "creme")

# ---------------------------------------------------------------- corps
cp = corps(P, ((0, .0, .56), (.175, .15, .17)), ((0, .0, .77), (.165, .135, .14)), bras=(.068, .058, .054), jambes=(.095, .078, .066))
def p_corps(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = np.broadcast_to(L["poil"], p.shape); c = mel(c, L["creme"], ss(.115, .095, x - .02 * np.sin(z * 50)) * (y < 0)); c = mel(c, L["fonce"], ss(.27, .245, z + .012 * np.sin(np.arctan2(y, x - .14) * 6))); return mel(c, L["fonce"], ss(.335, .355, x + .008 * np.sin(z * 90)) * (z > .4))
P.piece("corps", mailler(cp, (-.54, -.26, .03), (.54, .26, 1.0), 2100), OS_CORPS, p_corps)
# gilet : bords épais, ouvert devant, pans qui descendent derrière
def region(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; bas_ = .50 - .07 * ss(-.05, .16, y); ouv = np.where(y < 0, .045 + .075 * np.clip((.74 - z) / .2, 0, 1.4) + .10 * np.clip((z - .84) / .08, 0, 1), -1)
    return np.maximum.reduce([bas_ - z, ouv - x, x - .215 + .06 * (z < .7), z - .93])
gil = coquille(cp, .030, region, .012)
def p_gilet(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; r = region(p); c = mel(L["veste"], L["veste"] * .7, ss(.7, .48, z)); c = mel(c, L["doublure"], ss(-.026, -.018, r)); d = cp(p); c = mel(c, L["doublure"] * .8, ss(.012, .004, d)); s = (np.abs(r + .036) < .0035) & (np.sin((z + x) * 190) > -.2); return mel(c, L["doublure"], s * .8)
P.piece("gilet", mailler(gil, (-.32, -.26, .38), (.32, .28, 1.0), 1150), OS_CORPS, p_gilet, mat=.12)
for z in (.60, .69): P.piece("bouton", bille((-.105 - (.69 - z) * .25, -.178 + (.69 - z) * .02, z), (.017, .011, .017), 9, 6), OS_CORPS, "metal", mat=.8)
# ceinture et bourse à braises
cein = I(.01, gonfle(cp, .034), lambda p: np.abs(p[..., 2] - .485 - p[..., 0] * .10) - .030); cein = I(.01, cein, lambda p: np.abs(p[..., 0]) - .25)
P.piece("ceinture", mailler(cein, (-.27, -.25, .38), (.27, .25, .6), 420), (["bassin"], .05), "cuir", mat=.35)
P.piece("boucle", mailler(S(.006, boite((0, -.200, .487), (.042, .014, .036), .012), boite((0, -.21, .487), (.022, .03, .017), .006)), (-.08, -.25, .42), (.08, -.15, .55), 180), "bassin", "metal", mat=.9)
bourse = U(.02, ell((.205, -.075, .445), (.062, .055, .066)), boite((.205, -.085, .488), (.058, .05, .018), .016)); P.piece("bourse", mailler(bourse, (.1, -.18, .34), (.31, .03, .55), 260), "bassin", lambda p, n, L: mel(L["cuir"] * 1.15, L["cuir"] * .7, ss(.472, .468, p[:, 2]) * ss(.46, .467, p[:, 2])), mat=.3)
P.piece("bourse_b", bille((.215, -.135, .455), (.014, .009, .014), 8, 6), "bassin", "metal", mat=.9)
# foulard : anneau plissé + nœud + pans au vent
def fou(p):
    q = np.arctan2(p[..., 1], p[..., 0]); pl = .010 * np.sin(q * 7 + p[..., 2] * 40) + .006 * np.sin(q * 13); return tore((0, -.005, .905 ), .155, .068, (0, -.16, 1), 1.0)(p) + pl
fo = U(.03, fou, courbe([(0, -.17, .88), (.02, -.205, .80), (.0, -.20, .71)], [.075, .055, .012], ((0, 1, 0), .6)))
def p_foul(p, n, L): q = np.arctan2(p[:, 1], p[:, 0]); s = np.sin(q * 5 + p[:, 2] * 26); c = mel(L["foulard"], L["foulard"] * .72, ss(.2, -.8, np.sin(q * 7 + p[:, 2] * 40))); return mel(c, L["foulard2"], ss(.80, .88, np.sin(q * 9) * np.sin(p[:, 2] * 95 + np.round(q * 9 / np.pi) * 1.5)))
P.piece("foulard", mailler(fo, (-.28, -.3, .64), (.28, .26, 1.03), 820), "torse", p_foul)
pan = U(.02, courbe([(.09, .13, .93), (.18, .26, .89), (.22, .38, .80), (.31, .54, .70)], [.03, .055, .062, .05], ((.35, -.2, 1), .32)), courbe([(.07, .14, .92), (.12, .27, .84), (.13, .38, .72)], [.03, .05, .036], ((.35, -.2, 1), .32)))
P.piece("pan", mailler(pan, (-.02, .04, .56), (.45, .66, 1.02), 460), ["torse", "extra_1", "extra_2"], p_foul)
P.piece("noeud", mailler(ell((.085, .135, .925), (.052, .05, .046)), (0, .05, .84), (.17, .22, 1.0), 120), "torse", p_foul)
# membres
f, b, h = poing(P, .112); P.piece2("main", mailler(f, b, h, 520), "main_{c}", "fonce")
def p_pied(p, n, L): return mel(L["fonce"], L["fonce"] * .55, ss(.02, .008, p[:, 2]))
P.piece2("pied", mailler(*pied(P, .10, .2, .095), 430), "pied_{c}", p_pied)
mt = A(*P.J["poignet"]); u = P.J["u"]
P.piece2("bracelet", mailler(U(.012, tore(mt - u * .035, .056, .021, u), tore(mt - u * .068, .057, .021, u)), mt - .13, mt + .1, 260), "avant_bras_{c}", "cuir", mat=.35)
# queue : flamme à mèches, pointe crème
Q = [(0, .10, .47), (0, .24, .44), (0, .42, .54), (0, .56, .76), (0, .56, 1.02), (0, .44, 1.24)]
que = U(.04, courbe(Q, [.06, .10, .155, .185, .14, .012]), courbe([(.05, .50, .72), (.13, .62, .86), (.16, .62, 1.02)], [.12, .09, .012]), courbe([(-.05, .50, .66), (-.14, .60, .80), (-.18, .61, .95)], [.12, .085, .012]), courbe([(0, .52, .80), (.02, .68, .94), (0, .71, 1.09)], [.12, .085, .012]), courbe([(0, .40, .50), (-.03, .57, .55), (-.05, .67, .67)], [.11, .08, .012]))
def p_queue(p, n, L): a = np.arctan2(p[:, 0], p[:, 1] - .5); z = p[:, 2] + .035 * np.sin(a * 5 + 1) + .02 * np.sin(a * 9); c = mel(L["poil"], L["poil2"], ss(.6, .4, p[:, 2]) * .7); c = mel(c, L["fonce"], ss(.80, .86, z) * .55); return mel(c, L["creme"], ss(.90, .925, z))
P.piece("queue", mailler(que, (-.36, .0, .3), (.36, .82, 1.34), 1250), ["bassin", "queue_1", "queue_2", "queue_3"], p_queue)

# ---------------------------------------------------------------- tromblon-courge (visée -Y, poignée à l'origine)
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z))
def cote_c(p): q = p - O; return np.arctan2(q[..., 2] - .035, q[..., 0])
def courge(p):
    a = cote_c(p); l = .5 + .5 * np.cos(a * 9); y = (p - O)[..., 1]; amp = .013 * np.exp(-((y + .2) / .16) ** 2)
    return U(.04, ell(X(0, -.17, .035), (.125, .155, .125)), cone(X(0, -.28, .035), X(0, -.42, .035), .075, .058))(p) - amp * l + amp * .5
bell = S(.008, U(.03, cone(X(0, -.40, .035), X(0, -.52, .035), .062, .085), ell(X(0, -.545, .035), (.135, .045, .135))), cone(X(0, -.40, .035), X(0, -.60, .035), .035, .125))
P.piece("courge", mailler(courge, X(-.2, -.5, -.16), X(.2, .06, .24), 760), "arme", lambda p, n, L: mel(mel(L["courge"], L["courge"] * .72, ss(.6, -.6, np.cos(cote_c(p) * 9))), L["courge2"], ss(.45, .6, np.cos(cote_c(p) * 4.5 + .6 * np.sin((p - O)[:, 1] * 40))) * .85), mat=.45)
P.piece("pavillon", mailler(bell, X(-.2, -.66, -.17), X(.2, -.3, .24), 620), "arme", lambda p, n, L: mel(L["metal"], L["metal"] * A(.75, .5, .35), ss(.6, 1, np.sin((p - O)[:, 1] * 110))), mat=.9)
P.piece("feu", ell_m := mailler(ell(X(0, -.485, .035), (.062, .03, .062)), X(-.1, -.56, -.06), X(.1, -.42, .13), 150), "arme", lambda p, n, L: mel(np.clip(L["braise"] * 1.2 + .25, 0, 1), L["braise"] * .75, ss(.2, .95, np.linalg.norm((p - O - A(0, -.485, .035))[:, [0, 2]], axis=1) / .06)), emi=1.0, occ=0)
for i, a in enumerate((35, 90, 145)):   # fentes incandescentes sur le dessus de la courge
    r = np.radians(a); d = A(np.cos(r), 0, np.sin(r)); c0 = O + A(0, -.17, .035) + d * .128; P.piece("fente", mailler(ell(c0, (.016, .062, .016)), c0 - .09, c0 + .09, 70), "arme", "braise", emi=1.0, occ=0)
P.piece("cerclage", mailler(U(.004, tore(X(0, -.31, .035), .072, .014, (0, 1, 0)), tore(X(0, -.415, .035), .062, .013, (0, 1, 0))), X(-.12, -.46, -.08), X(.12, -.26, .15), 380), "arme", "metal", mat=.9)
crosse = U(.03, cone(X(0, -.03, .035), X(0, .15, .01), .042, .036), courbe([X(0, .13, .015), X(0, .23, -.02), X(0, .27, -.08)], [.040, .055, .038]), cone(X(0, .0, .02), X(0, .02, -.07), .034, .030))
P.piece("crosse", mailler(crosse, X(-.12, -.12, -.16), X(.12, .36, .12), 380), "arme", lambda p, n, L: mel(L["bois"], L["bois"] * .7, ss(.2, .9, np.sin((p - O)[:, 0] * 160 + np.sin((p - O)[:, 1] * 30) * 2))), mat=.25)
P.piece("poignee", mailler(cone(X(0, -.36, -.02), X(0, -.35, -.085), .026, .030), X(-.08, -.44, -.14), X(.08, -.27, .06), 110), "arme", "bois", mat=.25)
P.piece("tige", mailler(U(.01, courbe([X(0, -.05, .14), X(.02, -.02, .21), X(.07, .02, .235)], [.026, .018, .015])), X(-.06, -.12, .09), X(.14, .09, .29), 120), "arme", "courge2")
P.ressorts = ["oreille_g", "oreille_d", "queue_1", "queue_2", "queue_3", "extra_1", "extra_2"]

# ---------------------------------------------------------------- gestes
an = Anim(P, dict(main_d=(-.20, -.17, .665), main_g=(.18, -.26, .70), arme=(12, 0, 34), prise=1, torse=(3, 0, -6), tete=(-13, 0, 5), pied_g=(.02, -.03, 0, 0, 10), pied_d=(-.02, .05, 0, 0, 14)), prise_g=O + A(0, -.355, -.055))
an.course(T=.42, foulee=.56, appui=.33, haut=.17, rebond=.045, penche=13, roulis=5, lacet=13, bassin=-.055, plus={"arme": onde((3, 0, 5), .42), "extra_1": lambda t: A(-14 + 10 * np.sin(PI2 * t / .21), 0, 12 * np.sin(PI2 * t / .42)), "extra_2": lambda t: A(-10 + 12 * np.sin(PI2 * t / .21 - 1), 0, 14 * np.sin(PI2 * t / .42 - 1))})
vise = dict(main_d=A(-.02, -.13, .10), arme=A(-12, 0, -30))
def tenue(v, a, b, c, d): return cles((0, v * 0), (a, v), (b, v), (d, v * 0))
an.clip("tir", .46, {"main_d": som(cles((0, vise["main_d"] * .5), (.035, vise["main_d"]), (.27, vise["main_d"]), (.46, (0, 0, 0))), ressort(.045, (0, .15, .05), 4.2, 9, .035)), "arme": som(cles((0, vise["arme"] * .6), (.035, vise["arme"]), (.27, vise["arme"]), (.46, (0, 0, 0))), ressort(.045, (-19, 0, 5), 4.2, 8, .045)), "torse": som(cles((0, (3, 0, 0)), (.035, (6, 0, 6)), (.27, (2, 0, 6)), (.46, (0, 0, 0))), ressort(.05, (-15, 0, -9), 4.2, 9, .04)), "tete": som(cles((0, (0, 0, 0)), (.04, (4, 0, -3)), (.46, (0, 0, 0))), ressort(.07, (9, -5, 5), 4.2, 9, .05)),
    "paupiere": cles((0, (.1, .1)), (.05, (.55, .8)), (.2, (.3, .4)), (.46, (0, 0))), "sourcil": cles((0, (0, 0, 0)), (.05, (-.012, 12, 0)), (.46, (0, 0, 0))), "machoire": cles((0, 0), (.06, 10), (.46, 0)), "oreille": ressort(.05, (30, 0, 0), 4, 7), "extra_1": ressort(.06, (-24, 0, 0), 4, 6), "queue": ressort(.06, (-14, 0, 0), 4, 6)})
# Traînée : elle se ramasse, puis file à l'horizontale, une main au sol
an.clip("super", .62, {"bassin": cles((0, (0,) * 6), (.09, (0, .08, -.15, 24, 0, 0)), (.18, (0, -.10, -.10, 40, 0, 0)), (.42, (0, -.08, -.11, 36, 0, 0)), (.62, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.09, (14, 0, -20)), (.18, (24, 0, 14)), (.42, (20, 0, 10)), (.62, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.09, (-20, 0, 10)), (.18, (-46, 0, -10)), (.42, (-42, 0, -8)), (.62, (0, 0, 0))), "pied_g": cles((0, (0,) * 5), (.09, (0, -.10, 0, 0, 0)), (.18, (0, .30, .12, 60, 0)), (.42, (0, .32, .10, 60, 0)), (.54, (0, -.12, .04, 0, 0)), (.62, (0,) * 5)), "pied_d": cles((0, (0,) * 5), (.09, (0, .12, 0, 30, 0)), (.18, (0, .16, .2, 40, 0)), (.42, (0, .20, .2, 44, 0)), (.55, (0, .05, .02, 10, 0)), (.62, (0,) * 5)),
    "main_d": cles((0, (0, 0, 0)), (.1, (-.06, .12, 0)), (.18, (-.08, .20, .08)), (.42, (-.08, .20, .08)), (.62, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.18, (-14, 0, -44)), (.42, (-14, 0, -44)), (.62, (0, 0, 0))), "prise": cles((0, 0), (.06, -1), (.46, -1), (.62, 0)), "main_g": cles((0, (0, 0, 0)), (.1, (.06, .10, .0)), (.19, (.05, -.12, -.04)), (.42, (.06, -.08, -.04)), (.62, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.18, (52, 0, 0)), (.42, (48, 0, 0)), (.55, (-14, 0, 0)), (.62, (0, 0, 0))), "queue": cles((0, (0, 0, 0)), (.1, (20, 0, 0)), (.2, (-62, 0, 0)), (.42, (-58, 0, 0)), (.62, (0, 0, 0))), "sourcil": cles((0, (0, 0, 0)), (.1, (-.014, 14, 0)), (.44, (-.014, 14, 0)), (.62, (0, 0, 0))), "machoire": cles((0, 0), (.16, 22), (.42, 16), (.62, 0)), "*etire": cles((0, 1), (.09, .92), (.18, 1), (.62, 1))})
# Émote : solo de guitare sur le tromblon, déhanché et grand final
def geste_emote():   # noms locaux : rien de la peinture n'est masqué
    def bat(t, T, d=0.0): return abs(np.sin(np.pi * (t / T - d)))
    TE = 1.92; tm = TE / 8; ac = lambda t: float(np.exp(-((t - 1.60) / .11) ** 2)); dh = lambda t, d=0.0: np.sin(PI2 * (t / (tm * 4) - d))
    emote(an, TE, {"bassin": lambda t: A(.045 * dh(t), 0, -.045 + .030 * bat(t, tm * 2) + .06 * ac(t), -4 * ac(t), 7 * dh(t), 12 * dh(t, .05)), "torse": lambda t: A(-7 - 13 * ac(t) + 4 * bat(t, tm * 2, .2), -8 * dh(t, .04), -12 * dh(t, .08)), "tete": lambda t: A(9 * bat(t, tm * 2, .12) - 16 * ac(t), 9 * dh(t, .12), 7 * dh(t, .1)),
        "=main_d": lambda t: A(-.13 + .02 * np.sin(PI2 * t / tm), -.27, .66 + .035 * np.sin(PI2 * t / tm) + .06 * ac(t)), "=arme": lambda t: A(-20 - 24 * ac(t) + 3 * np.sin(PI2 * t / tm + .6), 0, 70), "poing_d": lambda t: A(14 * np.sin(PI2 * t / tm + .4), 0, 0),
        "pied_d": lambda t: A(-.05, -.04, 0, 0, 14) + A(0, 0, .05 * max(0, np.sin(PI2 * t / (tm * 2))), 0, 0), "pied_g": lambda t: A(.05, .02, .10 * ac(t), 0, 10) + A(0, 0, 0, 34 * max(0, dh(t)) * (1 - ac(t)), 0), "oreille": lambda t: A(18 * bat(t, tm * 2, .3) - 8 + 26 * ac(t - .06), 0, 8 * dh(t, .2)), "queue": lambda t: A(10 * ac(t - .05), 0, -24 * dh(t, .14)), "queue_bout": lambda t: A(0, 0, -14 * dh(t, .26)),
        "extra_1": lambda t: A(-10 * bat(t, tm * 2, .3), 0, 14 * dh(t, .2)), "extra_2": lambda t: A(-10 * bat(t, tm * 2, .4), 0, 16 * dh(t, .28)), "paupiere": lambda t: A(.95, .95) * ac(t) + A(.30, .30) * (1 - ac(t)), "sourcil": lambda t: A(.014 * ac(t), -6 * ac(t), 0), "machoire": lambda t: A(4 + 8 * bat(t, tm * 2, .1) + 16 * ac(t))})
geste_emote()
gestes_base(an, .85, leve=(-.36, -.12, 1.22), joie=1.15, plus={"menu": {"arme": cles((0, (0, 0, 0)), (1.0, (-6, 0, 4)), (1.5, (-34, 0, -8)), (2.0, (-30, 0, -6)), (2.6, (4, 0, 0)), (4.2, (0, 0, 0))), "main_d": cles((0, (0, 0, 0)), (1.0, (0, 0, 0)), (1.5, (.02, -.03, .10)), (2.0, (.02, -.03, .10)), (2.6, (0, 0, -.01)), (4.2, (0, 0, 0)))}})
if __name__ == "__main__": livrer(P, an)
