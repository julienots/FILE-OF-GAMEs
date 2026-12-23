from commun import *
FIN[0] = .54   # budget de triangles
P = Perso("hulotte", 1.78)
squelette(P, bassin=.56, torse=.70, cou=1.02, sommet=1.72, epaule=(.22, .0, .93), coude=(.36, .04, .77), poignet=(.46, -.03, .61), main=.17, hanche=(.11, .02, .50), genou=(.125, -.05, .29), cheville=(.13, .03, .07), pointe=.17,
    oeil=(.142, -.262, 1.345), sourcil=(.15, -.33, 1.47), oreille=((.20, -.02, 1.58), (.34, .03, 1.84)), queue=[(0, .18, .56), (0, .28, .48), (0, .38, .40), (0, .50, .32)], machoire=((0, -.28, 1.21), (0, -.40, 1.17)), canon=(0, -.92, .01), extra_1=("torse", (.13, .14, 1.02), (.18, .32, .84)), extra_2=("extra_1", (.18, .32, .84), (.22, .44, .60)))
P.palettes = [dict(plume=hexa("9a6b48"), plume2=hexa("5f3d2e"), creme=hexa("fdebcd"), tache=hexa("d9b183"), bec=hexa("f3a02c"), iris=hexa("f6b21f"), blanc=hexa("fff8e8"), cil=hexa("3a2420"), gilet=hexa("2c3f73"), gilet2=hexa("e8c25a"), echarpe=hexa("c4374f"), echarpe2=hexa("ffe2b8"), or_=hexa("ffc845"), patte=hexa("f0a63a"), bambou=hexa("c9b04f"), bambou2=hexa("7d6a2a"), lien=hexa("c4374f"), aile=hexa("7b5238"), langue=hexa("d9596f")),
    dict(plume=hexa("f2f5fb"), plume2=hexa("a9b6d3"), creme=hexa("ffffff"), tache=hexa("4a5a86"), bec=hexa("394263"), iris=hexa("3fb8ff"), blanc=hexa("ffffff"), cil=hexa("2a3358"), gilet=hexa("7a2f52"), gilet2=hexa("ffd0e0"), echarpe=hexa("2f8f8a"), echarpe2=hexa("eaffff"), or_=hexa("dfe8f5"), patte=hexa("566189"), bambou=hexa("5e6d9e"), bambou2=hexa("333d66"), lien=hexa("2f8f8a"), aile=hexa("d5deef"), langue=hexa("d9596f")),
    dict(plume=hexa("3c2f63"), plume2=hexa("1f1840"), creme=hexa("d8b8ff"), tache=hexa("ff9e5e"), bec=hexa("ffd35a"), iris=hexa("8dff7a"), blanc=hexa("fff8e8"), cil=hexa("150f2c"), gilet=hexa("14342f"), gilet2=hexa("8dff7a"), echarpe=hexa("ff9e3a"), echarpe2=hexa("3c2f63"), or_=hexa("ffd35a"), patte=hexa("ffb040"), bambou=hexa("2f7f62"), bambou2=hexa("17483a"), lien=hexa("ff9e3a"), aile=hexa("2a2149"), langue=hexa("d9596f"))]
sc = (.142, -.262, 1.345)
crane = U(.09, ell((0, .0, 1.36), (.335, .295, .285)), ell((0, .0, 1.18), (.26, .23, .18)))
disque = miroir(ell((.125, -.215, 1.335), (.175, .10, .185), rot(0, 16, 14)))
tete = S(.03, U(.03, crane, disque), miroir(ell(sc, (.128, .12, .132))))
def p_plume(p, n, L, e=1.0):
    """Écailles de plumes en quinconce, tachetées de crème."""
    a = np.arctan2(p[:, 0], p[:, 1] + 1e-6); r = np.floor(p[:, 2] * 15 * e); u = a * 6.0 + .5 * (r % 2); fu = (u % 1) - .5; fv = (p[:, 2] * 15 * e) % 1; d = np.hypot(fu * 1.5, (fv - .75) * .9); c = mel(L["plume"], L["plume2"], ss(.60, .74, d) * .75); return mel(c, L["tache"], ss(.17, .12, np.hypot(fu * 1.1, fv - .42)) * .9)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = p_plume(p, n, L); q = np.hypot((x - .125) / .195, (z - 1.33) / .205); m = ss(1.02, .97, q) * (y < -.08); a = np.arctan2(z - 1.335, x - .13); cr = mel(L["creme"], L["tache"], ss(.35, .9, np.sin(a * 22)) * ss(.62, .98, q) * .75); c = mel(c, cr, m); c = mel(c, L["plume2"], ss(.05, .02, np.abs(q - 1.04)) * (y < -.06)); return mel(c, L["plume2"], ss(.035, .015, x) * ss(1.38, 1.44, z) * (y < -.15))
P.piece("tete", mailler(tete, (-.44, -.42, .96), (.44, .38, 1.72), 2100), "tete", p_tete)
bec = courbe([(0, -.27, 1.285), (0, -.375, 1.265), (0, -.405, 1.175)], [.062, .046, .006]); P.piece("bec", mailler(bec, (-.1, -.46, 1.1), (.1, -.2, 1.38), 320), "tete", lambda p, n, L: mel(L["bec"], L["bec"] * .65, ss(1.24, 1.17, p[:, 2])), mat=.7)
P.piece("bec_b", mailler(courbe([(0, -.28, 1.215), (0, -.355, 1.195)], [.042, .012]), (-.08, -.4, 1.12), (.08, -.22, 1.28), 130), "machoire", lambda p, n, L: L["bec"] * .72 * np.ones_like(p), mat=.6)
oeil(P, sc, .127, ouvert=40, penche=9, gros=.74, pup=.38, paup="plume", regard=(-.07, .0), sx=.95)
aig = U(.02, courbe([(.17, -.06, 1.55), (.27, -.03, 1.69), (.385, .035, 1.865)], [.10, .07, .010], ((.0, 1, 0), .6)), courbe([(.21, -.0, 1.53), (.33, .03, 1.64), (.43, .08, 1.74)], [.08, .05, .008], ((.0, 1, 0), .6)))
P.piece2("aigrette", mailler(aig, (.04, -.18, 1.42), (.48, .16, 1.92), 420), (["tete", "oreille_{c}"], .05), lambda p, n, L: mel(mel(L["plume"], L["plume2"], ss(1.6, 1.8, p[:, 2])), L["creme"], ss(-.05, -.08, p[:, 1]) * ss(1.56, 1.62, p[:, 2]) * .8))
sourcil(P, [(.060, 1.455), (.15, 1.500), (.265, 1.545)], [.016, .030, .010], "creme", sur=U(.02, tete, miroir(ell(sc, .134))), e=.008)
# monocle, œil droit (-X), chaînette
cm = A(-sc[0], sc[1] - .055, sc[2]); P.piece("monocle", mailler(tore(tuple(cm), .128, .017, (-.28, -1, .10)), cm - .18, cm + .18, 420), "tete", "or_", mat=1.0)
P.piece("chaine", mailler(courbe([(-.265, -.27, 1.29), (-.315, -.20, 1.16), (-.285, -.19, 1.03), (-.19, -.20, .95)], [.0095] * 4), (-.4, -.34, .9), (-.12, -.1, 1.34), 260), ["tete", "torse"], "or_", mat=.9)
# --- corps élancé
cp = corps(P, ((0, .02, .66), (.215, .20, .23)), ((0, .0, .88), (.20, .17, .15)), bras=(.075, .066, .06), jambes=(.085, .036, .034), k=.06)
P.piece("corps", mailler(cp, (-.52, -.28, .03), (.52, .28, 1.12), 1500), OS_CORPS, lambda p, n, L: mel(mel(p_plume(p, n, L, 1.1), L["creme"], ss(.0, -.08, p[:, 1]) * ss(.17, .14, np.abs(p[:, 0]))), L["patte"], ss(.345, .33, p[:, 2])))
cul = coquille(cp, .030, lambda p: np.maximum(p[..., 2] - .56, .335 + .018 * np.sin(np.arctan2(p[..., 1], np.abs(p[..., 0]) - .115) * 7) - p[..., 2]), .016); P.piece("culotte", mailler(cul, (-.3, -.28, .26), (.3, .3, .62), 560), OS_CORPS, lambda p, n, L: mel(L["creme"], L["tache"], ss(.45, .33, p[:, 2]) * .7))
def rg(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; bas_ = .545 - .055 * ss(-.05, -.2, y) * ss(.16, .02, x) + .02; ouv = np.where(y < 0, .11 * np.clip((z - .80) / .16, 0, 1.2) - .001, -1); return np.maximum.reduce([bas_ - z, ouv - x, x - .225, z - 1.0])
gil = coquille(cp, .028, rg, .013)
def p_gil(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; r = rg(p); c = mel(L["gilet"], L["gilet"] * .65, ss(.8, .55, z)); m = np.sin(np.arctan2(x, -y) * 16) * np.sin(z * 62); c = mel(c, L["gilet"] * 1.5, ss(.72, .88, m) * .55); c = mel(c, L["gilet2"], ss(-.026, -.018, r)); return mel(c, L["gilet"] * .5, ss(.004, .001, np.abs(x)) * (y < 0) * (z < .8))
P.piece("gilet", mailler(gil, (-.3, -.28, .44), (.3, .3, 1.06), 900), OS_CORPS, p_gil, mat=.25)
for z in (.60, .69, .78): P.piece("bouton", bille(A(*face(cp, -.035, z, .032)), (.018, .010, .018), 9, 6), ["torse", "bassin"], "or_", mat=.95)
# écharpe longue
ec = lambda p: tore((0, .0, 1.015), .165, .062, (0, -.12, 1))(p) + .009 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 5 + p[..., 2] * 50)
def p_ech(p, n, L): return mel(L["echarpe"], L["echarpe2"], ss(-.2, .2, np.sin((p[:, 2] * .9 - p[:, 1] * 1.1 + np.abs(p[:, 0]) * .25) * 62) - .55))
P.piece("echarpe", mailler(U(.03, ec, courbe([(-.09, -.17, .99), (-.11, -.215, .88), (-.10, -.215, .74)], [.05, .055, .052], ((0, 1, 0), .42))), (-.28, -.32, .66), (.28, .28, 1.12), 720), "torse", p_ech)
P.piece("pan", mailler(courbe([(.10, .14, 1.02), (.17, .28, .92), (.21, .37, .76), (.25, .46, .56)], [.045, .062, .066, .064], ((.3, -.5, .3), .30)), (-.02, .04, .44), (.42, .58, 1.12), 420), ["torse", "extra_1", "extra_2"], p_ech)
# ailes : trois longues plumes en guise de doigts + rémiges sur l'avant-bras
M, u = A(*P.J["poignet"]), P.J["u"]; a_ = norm(A(0, -1, 0) - u * (-u[1])); l_ = np.cross(u, a_); cg = M + u * .07
def p_aile(p, n, L): s = np.where(p[:, :1] < 0, A(-1, 1, 1), 1); t = (p * s - M) @ u; return mel(mel(L["plume"], L["aile"], ss(-.1, .05, t)), L["creme"], ss(.17, .19, t + .015 * np.sin(p[:, 1] * 80)))
main_ = U(.018, ell(tuple(cg), (.082, .072, .09), np.stack([l_, a_, u], 1)), *[courbe([tuple(cg + l_ * x * .6 + u * .03), tuple(cg + l_ * x * 1.1 + u * .12 + a_ * .035), tuple(cg + l_ * x * 1.15 + u * (.20 - abs(x) * .4) + a_ * .085)], [.040, .038, .012]) for x in (-.065, 0, .065)], courbe([tuple(cg - l_ * .06), tuple(cg - l_ * .10 + u * .04 + a_ * .06), tuple(cg - l_ * .08 + u * .07 + a_ * .12)], [.036, .030, .012]))
P.piece2("main", mailler(main_, cg - .24, cg + .28, 620), "main_{c}", p_aile)
C_, E_ = A(*P.J["coude"]), A(*P.J["epaule"])
def remige(t, L_, s): b = E_ + (C_ - E_) * t * 2 if t < .5 else C_ + (M - C_) * (t * 2 - 1); d = norm(A(.10, .80, -.62)); return courbe([tuple(b), tuple(b + d * L_ * .55), tuple(b + d * L_ + A(0, 0, -.03))], [.05, .050, .012], ((1, .1, 0), .42))
P.piece2("remiges", mailler(U(.012, *[remige(t, l, 0) for t, l in ((.30, .20), (.45, .25), (.60, .27), (.75, .25), (.90, .20))]), (.16, -.12, .32), (.62, .34, 1.02), 760), (["bras_{c}", "avant_bras_{c}"], .06), lambda p, n, L: mel(mel(L["aile"], L["plume2"], ss(.3, .8, np.sin(p[:, 2] * 70 + p[:, 1] * 50)) * .5), L["creme"], ss(.155, .20, p[:, 1]) * .8))
# serres
C = A(*P.J["cheville"]); se = [ell((C[0], .02, .055), (.052, .06, .05))]
for a, l in ((-30, .19), (2, .22), (34, .19), (180, .14)): r = np.radians(a); b = (C[0] + np.sin(r) * l, .02 - np.cos(r) * l, .034); se += [courbe([(C[0], .02, .055), (C[0] + np.sin(r) * l * .6, .02 - np.cos(r) * l * .6, .062), b], [.040, .036, .034])]
P.piece2("serre", mailler(I(.01, U(.02, *se), plan((0, 0, .003), (0, 0, -1))), (-.04, -.28, -.02), (.32, .24, .14), 520), "pied_{c}", "patte", mat=.4)
for a, l in ((-30, .19), (2, .22), (34, .19)): r = np.radians(a); d = A(np.sin(r), -np.cos(r), 0); b = A(C[0], .02, .036) + d * l; P.piece2("ongle", tube([tuple(b - d * .01 + A(0, 0, .01)), tuple(b + d * .042), tuple(b + d * .066 + A(0, 0, -.026))], [.022, .017, .003], 6, 2), "pied_{c}", "cil", mat=.7, occ=.4)
qu = U(.012, *[courbe([(0, .16, .60), (np.sin(a) * .14, .30, .46), (np.sin(a) * .26, .46, .30 + abs(a) * .1)], [.06, .062, .016], ((np.sin(a) * -.2, .7, 1), .32)) for a in (-.5, 0, .5)]); P.piece("queue", mailler(qu, (-.28, .04, .2), (.28, .56, .7), 520), ["bassin", "queue_1", "queue_2", "queue_3"], lambda p, n, L: mel(mel(L["plume"], L["plume2"], ss(.2, .6, np.sin(p[:, 1] * 62))), L["creme"], ss(.40, .44, p[:, 1])))
# --- sarbacane de bambou
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z)); no_ = (.38, .16, -.10, -.38, -.66)
P.piece("sarbacane", mailler(S(.004, U(.008, cone(X(0, .52, 0), X(0, -.90, 0), .036, .031), *[tore(X(0, y, 0), .030, .015, (0, 1, 0)) for y in no_], cone(X(0, .50, 0), X(0, .56, 0), .040, .052), cone(X(0, -.84, 0), X(0, -.91, 0), .036, .050)), cone(X(0, -.86, 0), X(0, -1.0, 0), .022, .030)), X(-.09, -1.0, -.09), X(.09, .62, .09), 900), "arme", lambda p, n, L: mel(mel(L["bambou"], L["bambou2"], np.max([ss(.016, .006, np.abs((p - O)[:, 1] - y)) for y in no_], 0)), L["bambou"] * 1.2, ss(.5, .9, np.sin((p - O)[:, 0] * 190)) * .4) * np.where((np.linalg.norm((p - O)[:, [0, 2]], axis=1) < .027) & ((p - O)[:, 1] < -.86), .25, 1)[:, None], mat=.55)
P.piece("ligature", mailler(U(.004, *[tore(X(0, -.20 - .024 * i, 0), .036, .013, (0, 1, .1)) for i in range(5)]), X(-.07, -.34, -.07), X(.07, -.16, .07), 420), "arme", "lien")
for s, c in ((1, "creme"), (-1, "lien")): P.piece("pendentif", tube([X(.02 * s, -.25, -.03), X(.035 * s, -.235, -.10), X(.05 * s, -.21, -.19)], [.010, .030, .005], 7, 3, plat=.3, haut=(0, 1, 0)), "arme", c)
P.piece("mire", mailler(U(.004, cone(X(0, -.52, .03), X(0, -.52, .07), .010, .010), tore(X(0, -.52, .095), .026, .008, (0, 1, 0))), X(-.05, -.56, .0), X(.05, -.48, .14), 180), "arme", "or_", mat=.9)
P.ressorts = ["oreille_g", "oreille_d", "queue_1", "queue_2", "queue_3", "extra_1", "extra_2"]

an = Anim(P, dict(main_d=(-.17, -.20, .86), main_g=(.16, -.34, .92), arme=(-10, 0, 40), prise=1, torse=(-1, 0, -7), tete=(-9, 0, 6), pied_g=(.01, -.03, 0, 0, 12), pied_d=(-.01, .04, 0, 0, 12)), prise_g=O + A(0, -.28, -.035), coude=(.75, .45, -.6))
an.course(T=.42, foulee=.60, appui=.32, haut=.19, rebond=.05, penche=11, roulis=4, lacet=11, bassin=-.06, plus={"arme": onde((3, 0, 4), .21), "extra_1": lambda t: A(-16 + 9 * np.sin(PI2 * t / .21), 0, 10 * np.sin(PI2 * t / .42)), "extra_2": lambda t: A(-14 + 12 * np.sin(PI2 * t / .21 - 1), 0, 13 * np.sin(PI2 * t / .42 - 1))})
vm, va = A(.06, .02, .245), A(8, 0, -33)   # embouchure au bec, tube vers la cible
an.clip("tir", .62, {"main_d": som(cles((0, vm * .8), (.04, vm), (.34, vm), (.62, (0, 0, 0))), ressort(.05, (0, .035, .0), 5, 9)), "arme": som(cles((0, va * .85), (.04, va), (.34, va), (.62, (0, 0, 0))), ressort(.05, (-7, 0, 0), 5, 8)), "tete": cles((0, (6, 0, -3)), (.045, (13, 0, -4)), (.12, (4, 0, -4)), (.34, (3, 0, -4)), (.62, (0, 0, 0))), "torse": cles((0, (-7, 0, 3)), (.045, (7, 0, 5)), (.2, (0, 0, 5)), (.62, (0, 0, 0))), "paupiere": cles((0, (.15, .0)), (.05, (.85, .0)), (.32, (.8, .0)), (.62, (0, 0))), "oreille": ressort(.05, (24, 0, 0), 4, 6), "extra_1": ressort(.05, (-14, 0, 0), 4, 6), "queue": ressort(.05, (12, 0, 0), 4, 6)})
# Bourrasque : elle inspire en se cabrant, puis rabat les deux ailes
an.clip("super", .78, {"bassin": cles((0, (0,) * 6), (.2, (0, .04, -.03, -6, 0, 0)), (.32, (0, -.06, -.07, 14, 0, 0)), (.5, (0, -.05, -.06, 12, 0, 0)), (.78, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.2, (-20, 0, 8)), (.32, (22, 0, 6)), (.5, (18, 0, 6)), (.78, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.2, (-12, 0, 0)), (.32, (-8, 0, -4)), (.5, (-8, 0, -4)), (.78, (0, 0, 0))), "prise": cles((0, 0), (.08, -1), (.58, -1), (.78, 0)), "main_d": cles((0, (0, 0, 0)), (.2, (-.32, .22, .42)), (.31, (-.02, -.26, .02)), (.5, (.0, -.22, -.02)), (.78, (0, 0, 0))), "main_g": cles((0, (0, 0, 0)), (.2, (.34, .34, .40)), (.31, (.06, -.16, .0)), (.5, (.08, -.12, -.04)), (.78, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.2, (-60, 0, -60)), (.32, (20, 0, -30)), (.5, (20, 0, -30)), (.78, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.2, (-20, 0, 0)), (.33, (40, 0, 0)), (.78, (0, 0, 0))), "queue": cles((0, (0, 0, 0)), (.2, (-20, 0, 0)), (.33, (40, 0, 0)), (.78, (0, 0, 0))), "extra_1": cles((0, (0, 0, 0)), (.33, (-50, 0, 0)), (.55, (-30, 0, 0)), (.78, (0, 0, 0))), "machoire": cles((0, 0), (.2, 20), (.32, 26), (.5, 20), (.78, 0)), "sourcil": cles((0, (0, 0, 0)), (.3, (-.012, 10, 0)), (.5, (-.012, 10, 0)), (.78, (0, 0, 0)))})
gestes_base(an, .85, attente=2.9, leve=(-.36, -.10, 1.34), plus={"attente": {"tete": lambda t: A(0, 15 * np.exp(-((t - 1.9) / .22) ** 2), 6 * np.exp(-((t - 1.9) / .22) ** 2))}, "menu": {"tete": lambda t: A(0, 22 * np.exp(-((t - 1.5) / .3) ** 2) - 16 * np.exp(-((t - 3.1) / .28) ** 2), 0), "main_g": cles((0, (0, 0, 0)), (4.2, (0, 0, 0)))}})
if __name__ == "__main__": livrer(P, an)
