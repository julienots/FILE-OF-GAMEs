from commun import *
FIN[0] = .46   # budget de triangles
P = Perso("motte", 1.55)
squelette(P, bassin=.38, torse=.50, cou=.82, sommet=1.4, epaule=(.27, -.01, .74), coude=(.44, .02, .62), poignet=(.54, -.05, .48), main=.20, hanche=(.16, .02, .34), genou=(.185, -.03, .22), cheville=(.20, .03, .09), pointe=.22,
    oeil=(.135, -.325, 1.115), sourcil=(.13, -.36, 1.22), queue=[(0, .24, .36), (0, .34, .34), (0, .44, .33), (0, .54, .36)], machoire=((0, -.20, .91), (0, -.42, .88)), arme=False, canon=(0, -.55, .55), extra_1=("torse", (0, .20, .74), (0, .40, .70)))
P.palettes = [dict(poil=hexa("5f4b73"), poil2=hexa("3a2b4d"), clair=hexa("9b83b0"), rose=hexa("ff9aa8"), rose2=hexa("d9596f"), griffe=hexa("fff1d6"), casque=hexa("ffbf1f"), casque2=hexa("d9861a"), lampe=hexa("fff2a0"), metal=hexa("b9c3cf"), cuir=hexa("7a4526"), sal=hexa("2f8f8a"), sal2=hexa("1c5f66"), fil=hexa("ffd76a"), verre=hexa("bff0ea"), iris=hexa("3b2550"), blanc=hexa("ffffff"), cil=hexa("241a33"), botte=hexa("4b3328"), langue=hexa("d9596f"), monture=hexa("d98a34"), sac=hexa("b5763d")),
    dict(poil=hexa("d9b88a"), poil2=hexa("a87f55"), clair=hexa("fff0d2"), rose=hexa("ff8a7a"), rose2=hexa("c9493f"), griffe=hexa("ffffff"), casque=hexa("e8443a"), casque2=hexa("a3252b"), lampe=hexa("c8f4ff"), metal=hexa("e6ecf2"), cuir=hexa("3c4250"), sal=hexa("39415c"), sal2=hexa("232840"), fil=hexa("ffffff"), verre=hexa("ffd9a0"), iris=hexa("3a2418"), blanc=hexa("ffffff"), cil=hexa("5a3b26"), botte=hexa("262b3b"), langue=hexa("c9493f"), monture=hexa("e8443a"), sac=hexa("6b7690")),
    dict(poil=hexa("2b3340"), poil2=hexa("151a24"), clair=hexa("4e6072"), rose=hexa("7dffb8"), rose2=hexa("23a86f"), griffe=hexa("c9ffe0"), casque=hexa("3f4a5c"), casque2=hexa("202836"), lampe=hexa("8dffb0"), metal=hexa("7dffb8"), cuir=hexa("1c222e"), sal=hexa("7a2fa0"), sal2=hexa("4a1a68"), fil=hexa("7dffb8"), verre=hexa("a8ffce"), iris=hexa("0e2a1e"), blanc=hexa("ffffff"), cil=hexa("0c1018"), botte=hexa("171c27"), langue=hexa("23a86f"), monture=hexa("7dffb8"), sac=hexa("4a1a68"))]
sc = (.135, -.325, 1.115)
crane = U(.10, ell((0, .0, 1.07), (.335, .32, .28)), ell((0, -.08, .97), (.30, .26, .19)))
mus = U(.05, cone((0, -.24, 1.0), (0, -.50, 1.02), .15, .075), miroir(ell((.075, -.36, .955), (.095, .11, .075))))
tete = S(.02, U(.06, crane, mus), ell((0, -.40, .895), (.12, .2, .028)))
g = np.random.default_rng(1)
def p_poil(p, n, L): c = mel(L["poil"], L["poil2"], ss(-.05, .3, p[:, 1]) * .5 + ss(.5, .25, p[:, 2]) * .3); return mel(c, L["clair"], ss(.55, .95, np.sin(p[:, 0] * 55 + 2 * np.sin(p[:, 2] * 23)) * np.sin(p[:, 2] * 34 + p[:, 1] * 25)) * .22)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = p_poil(p, n, L); m = mus(p); c = mel(c, L["clair"], ss(.03, -.005, m) * .85); c = mel(c, L["rose"], ss(-.44, -.475, y) * .9)
    for i in range(3): c = mel(c, L["poil2"], (1 - ss(.006, .011, np.hypot(x - .075 - .026 * (i % 2), z - .955 - .018 * (i - 1)))) * (y < -.36))
    return c
P.piece("tete", mailler(tete, (-.42, -.64, .72), (.42, .40, 1.40), 2100), "tete", p_tete)
# groin étoilé
no = [ell((0, -.535, 1.025), (.060, .042, .052))] + [ell((np.cos(a) * .072, -.525, 1.025 + np.sin(a) * .066), (.026, .030, .026)) for a in np.arange(9) * PI2 / 9 + .35]
P.piece("groin", mailler(S(.006, U(.010, *no), miroir(ell((.022, -.585, 1.025), (.011, .022, .014)))), (-.14, -.62, .90), (.14, -.44, 1.15), 640), "tete", lambda p, n, L: mel(L["rose"], L["rose2"], ss(.05, .11, np.hypot(p[:, 0], p[:, 2] - 1.025)) * .55 + ss(-.57, -.555, p[:, 1]) * .0), mat=.5)
mach = S(.008, U(.03, ell((0, -.33, .875), (.115, .14, .052)), ell((0, -.22, .88), (.15, .12, .06))), ell((0, -.37, .928), (.09, .13, .032)))
P.piece("machoire", mailler(mach, (-.2, -.54, .76), (.2, -.04, .97), 340), "machoire", lambda p, n, L: mel(L["clair"], L["langue"] * .75, ss(.2, .6, n[:, 2]) * (p[:, 1] < -.22)))
P.piece2("dent", mailler(boite((.028, -.468, .895), (.026, .016, .044), .012), (-.01, -.5, .83), (.07, -.43, .96), 110), "tete", "blanc", mat=.6, occ=.3)
# lunettes rondes : verres bombés, yeux grossis derrière, monture de laiton, sangle
c0 = A(*sc); dv = norm(A(.24, -1, .05))
def p_verre(p, n, L):
    s = np.where(p[:, 0] < 0, -1, 1); q = p * A(1, 1, 1); q = np.stack([p[:, 0] * s, p[:, 1], p[:, 2]], 1) - c0; ex = norm(np.cross(A(0, 0, 1), -dv)); u = q @ ex * -1; v = q[:, 2]; u = u + .018
    c = mel(L["verre"], L["verre"] * A(.62, .72, .8), ss(-.09, .1, v)); r = np.hypot(u, v * .95); c = mel(c, L["blanc"], ss(.088, .082, r)); c = mel(c, L["iris"], ss(.050, .045, np.hypot(u + .006, v * .95 + .004))); c = mel(c, A(1, 1, 1), ss(.018, .013, np.hypot(u + .024 * s, v - .022))); c = mel(c, A(1, 1, 1), ss(.009, .006, np.hypot(u - .018 * s, v + .018)) * .8)
    pau = ss(.040, .044, v + .22 * u); c = mel(c, L["poil"] * 1.05, pau * ss(.097, .09, r)); c = mel(c, L["cil"], ss(.007, .003, np.abs(v + .22 * u - .041)) * ss(.093, .088, r)); return mel(c, A(1, 1, 1), ss(.012, .006, np.abs(u * s - v * .5 - .060 * 1)) * .35)
Rv = np.stack([norm(np.cross(A(0, 0, 1), -dv)), -dv, np.cross(norm(np.cross(A(0, 0, 1), -dv)), -dv)], 1)
P.piece2("verre", mailler(ell(tuple(c0), (.122, .050, .122), Rv), c0 - .16, c0 + .16, 420), "tete", p_verre, mat=1.0, dens=2.2, occ=.5, lum=.05)
P.piece2("monture", mailler(tore(tuple(c0 - dv * .008), .124, .024, dv), c0 - .18, c0 + .18, 460), "tete", "monture", mat=.9)
P.piece("pont", mailler(courbe([(-.05, -.385, 1.135), (0, -.40, 1.155), (.05, -.385, 1.135)], [.016, .018, .016]), (-.1, -.46, 1.08), (.1, -.33, 1.2), 110), "tete", "monture", mat=.9)
san = I(.006, gonfle(crane, .016), lambda p: np.maximum(np.abs(p[..., 2] - 1.115) - .030, p[..., 1] + .20)); P.piece("sangle", mailler(san, (-.4, -.3, 1.0), (.4, .4, 1.22), 420), "tete", "cuir", mat=.3)
sourcil(P, [(.060, 1.245), (.14, 1.272), (.235, 1.255)], [.018, .026, .012], "poil2", sur=U(.02, tete, miroir(ell(tuple(c0), (.13, .06, .13), Rv))), e=.0)
# casque de mineur : coque nervurée, visière, lampe
RC = rot(-9, -5, 0); CC = A(0, .02, 1.215)
def cas(p):
    q = (p - CC) @ RC; coque = np.maximum(ell((0, 0, 0), (.345, .345, .275))(q), .015 - q[..., 2])
    ne = np.minimum.reduce([np.maximum(np.maximum(ell((0, 0, 0), (.362, .362, .292))(q), np.abs(q[..., 0] - o * (1)) - .020), .03 - q[..., 2]) for o in (-.13, 0, .13)]); r = np.hypot(q[..., 0], q[..., 1] + .03 * (q[..., 1] < 0)); bord = np.hypot(np.maximum(np.abs(r - .34 - .055 * ss(.1, -.3, q[..., 1])) - .055, 0), q[..., 2] - .012 - .02 * ss(-.2, -.45, q[..., 1]) * -1) - .017
    d = np.minimum(coque, ne); h = np.clip(.5 + .5 * (bord - d) / .025, 0, 1); d = bord + (d - bord) * h - .025 * h * (1 - h); return d
P.piece("casque", mailler(cas, CC - A(.5, .56, .10), CC + A(.5, .5, .36), 1300), "tete", lambda p, n, L: (lambda q: mel(mel(L["casque"], L["casque2"], ss(.10, .0, q[:, 2]) * .5), L["casque2"], ss(.45, .6, bruit(q, 15, 6)) * .35 + ss(-.02, -.2, n[:, 2]) * .6))((p - CC) @ RC), mat=.7)
Lp = CC + RC @ A(0, -.325, .125); al = RC @ norm(A(0, -1, .16))
P.piece("lampe", mailler(S(.006, U(.012, cyl(tuple(Lp + al * -.03), tuple(Lp + al * .085), .082, .016), tore(tuple(Lp + al * .08), .076, .018, al)), cyl(tuple(Lp + al * .06), tuple(Lp + al * .14), .062, .01)), Lp - .15, Lp + .15, 520), "tete", "metal", mat=.9)
P.piece("ampoule", mailler(ell(tuple(Lp + al * .062), (.064, .036, .064), np.stack([norm(np.cross(al, A(0, 0, 1))), al, np.cross(norm(np.cross(al, A(0, 0, 1))), al)], 1)), Lp - .13, Lp + .14, 150), "tete", lambda p, n, L: np.clip(mel(L["lampe"] * 1.15, L["lampe"] * A(1, .82, .5), ss(.025, .065, np.linalg.norm(np.cross(p - Lp, al), axis=1))), 0, 1), emi=1.2, occ=0)
# --- corps trapu, salopette
cp = corps(P, ((0, .0, .50), (.285, .26, .235)), ((0, .0, .70), (.265, .225, .15)), bras=(.092, .085, .085), jambes=(.125, .11, .10), k=.07)
P.piece("corps", mailler(cp, (-.66, -.34, .03), (.66, .34, .95), 1500), OS_CORPS, lambda p, n, L: mel(p_poil(p, n, L), L["clair"], ss(.05, -.06, p[:, 1]) * ss(.19, .12, np.abs(p[:, 0])) * .8))
def rs(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; hb = np.where(y < 0, .535 + .165 * ss(.185, .165, x), .56 + .10 * ss(.16, .13, x)); return np.maximum(z - hb, .165 + .09 * ss(.07, .02, x) - z)
sal = coquille(cp, .028, rs, .014)
def p_sal(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; r = rs(p); c = mel(L["sal"], L["sal2"], ss(.5, .2, z) * .7); c = mel(c, L["sal2"], ss(.45, .7, bruit(p, 20, 4)) * .35); c = mel(c, L["fil"], (np.abs(r + .024) < .0035) * (np.sin((z + np.abs(x)) * 170) > -.2) * .85); pk = np.maximum(np.abs(x) - .085, np.abs(z - .555) - .06); c = mel(c, L["sal2"], ss(.006, .001, np.abs(pk)) * (y < 0)); return mel(c, L["fil"], (np.abs(pk + .013) < .003) * (y < 0) * (np.sin((z + x) * 170) > -.2) * .85)
P.piece("salopette", mailler(sal, (-.40, -.34, .1), (.40, .34, .78), 1150), OS_CORPS, p_sal)
bre = I(.005, gonfle(cp, .032), lambda p: np.maximum(np.abs(np.abs(p[..., 0]) - .135) - .032, .60 - p[..., 2])); P.piece("bretelles", mailler(bre, (-.25, -.32, .55), (.25, .32, .92), 560), OS_CORPS, "sal2")
P.piece2("bouton", bille(A(*face(cp, .135, .655, .036)), (.026, .012, .026), 10, 6), OS_CORPS, "metal", mat=.9)
cein = I(.008, gonfle(cp, .046), lambda p: np.abs(p[..., 2] - .40 - p[..., 0] * -.08) - .028); P.piece("ceinture", mailler(cein, (-.38, -.36, .3), (.38, .36, .5), 420), (["bassin"], .05), "cuir", mat=.35)
P.piece("etui", mailler(boite((-.25, -.13, .37), (.05, .04, .065), .022, rot(0, 0, 40)), (-.36, -.25, .26), (-.14, .0, .47), 160), "bassin", "sac", mat=.3); P.piece("piolet", mailler(U(.01, cone((-.27, -.15, .42), (-.28, -.16, .54), .016, .016), courbe([(-.34, -.20, .545), (-.28, -.16, .56), (-.21, -.11, .535)], [.006, .022, .006])), (-.4, -.26, .38), (-.16, -.06, .62), 200), "bassin", "metal", mat=.8)
# sac à dos en rouleau
P.piece("sac", mailler(U(.03, boite((0, .315, .68), (.17, .085, .13), .07), cyl((-.21, .33, .84), (.21, .33, .84), .066, .03)), (-.28, .18, .5), (.28, .46, .95), 480), ["torse", "extra_1"], lambda p, n, L: mel(mel(L["sac"], L["cuir"], ss(.012, .008, np.abs(np.abs(p[:, 0]) - .11))), L["casque2"], ss(.79, .80, p[:, 2]) * .55), mat=.2)
# --- énormes pattes griffues, paumes roses
M, u = A(*P.J["poignet"]), P.J["u"]; a_ = norm(A(.10, -1, -.15) - u * (u @ A(.10, -1, -.15))); l_ = np.cross(u, a_); cg = M + u * .13
pal = ell(tuple(cg), (.155, .085, .145), np.stack([l_, a_, u], 1)); dg = []; gr = []
for i in range(4):
    x = (i - 1.5) * .078; b = cg + l_ * x + u * (.115 - .10 * abs(i - 1.5) ** 2 * .12); dg.append(cone(tuple(b - u * .05), tuple(b + u * .035), .046, .044)); gr.append((b + u * .045, x))
dg.append(cone(tuple(cg - l_ * .13 + u * -.02), tuple(cg - l_ * .185 + u * .05 + a_ * .03), .046, .038))
P.piece2("patte", mailler(U(.018, pal, *dg), cg - .34, cg + .34, 720), "main_{c}", lambda p, n, L: mel(L["rose"], L["rose2"], ss(.10, .0, np.linalg.norm(p - cg * np.where(p[:, :1] < 0, A(-1, 1, 1), 1), axis=1) - .06) * .5), mat=.35)
for b, x in gr: P.piece2("griffe", tube([tuple(b - u * .02), tuple(b + u * .095 + l_ * x * .12 + a_ * .012), tuple(b + u * .185 + l_ * x * .1 + a_ * .062)], [.036, .030, .003], 8, 4, plat=.75, haut=tuple(a_)), "main_{c}", lambda p, n, L: L["griffe"] * np.ones_like(p), mat=.7, occ=.8)
P.piece2("griffe_p", tube([tuple(cg - l_ * .18 + u * .04 + a_ * .025), tuple(cg - l_ * .215 + u * .11 + a_ * .05), tuple(cg - l_ * .215 + u * .165 + a_ * .09)], [.028, .022, .003], 8, 3), "main_{c}", "griffe", mat=.7)
P.piece2("poignet", mailler(tore(tuple(M - u * .005), .092, .026, u), M - .17, M + .17, 240), "avant_bras_{c}", "cuir", mat=.3)
P.piece2("botte", mailler(U(.03, pied(P, .125, .23, .125, orteils=0)[0], cone((.195, .03, .10), (.19, .02, .19), .105, .108)), (.02, -.32, -.02), (.38, .26, .32), 560), "pied_{c}", lambda p, n, L: mel(mel(L["botte"], L["botte"] * .5, ss(.036, .026, p[:, 2])), L["cuir"] * 1.5, ss(-.165, -.175, p[:, 1]) * ss(.03, .036, p[:, 2])), mat=.45)
P.piece("queue", tube([(0, .24, .37), (0, .34, .345), (0, .44, .335), (0, .55, .365)], [.042, .034, .026, .006], 8, 3), ["queue_1", "queue_2", "queue_3"], "rose", mat=.3)
P.ressorts = ["queue_1", "queue_2", "queue_3", "extra_1"]

an = Anim(P, dict(main_d=(-.40, -.27, .56), main_g=(.40, -.27, .56), poing_g=(-34, 0, 0), poing_d=(-34, 0, 0), torse=(8, 0, 0), tete=(-15, 0, 0), pied_g=(.02, -.02, 0, 0, 16), pied_d=(-.02, .03, 0, 0, 16)), coude=(.95, .45, -.2))
an.course(T=.34, foulee=.40, appui=.38, haut=.11, rebond=.03, penche=20, roulis=13, lacet=14, bras=.10, bassin=-.03, plus={"main_g": A(0, 0, -.02), "main_d": A(0, 0, -.02)})
# balayage croisé des deux pattes
an.clip("tir", .48, {"main_d": cles((0, (-.12, .12, .16)), (.03, (-.16, .10, .20)), (.09, (.10, -.22, .10)), (.14, (.46, -.12, -.02)), (.24, (.44, -.08, -.03)), (.48, (0, 0, 0))), "main_g": cles((0, (.10, .08, .12)), (.05, (.16, .10, .18)), (.13, (-.08, -.24, .10)), (.19, (-.44, -.10, .0)), (.28, (-.42, -.06, 0)), (.48, (0, 0, 0))), "poing_d": cles((0, (0, 0, -40)), (.09, (-30, 0, 10)), (.16, (-20, 0, 60)), (.48, (0, 0, 0))), "poing_g": cles((0, (0, 0, -40)), (.13, (-30, 0, 10)), (.2, (-20, 0, 60)), (.48, (0, 0, 0))), "torse": cles((0, (-4, 0, -24)), (.09, (13, 0, 10)), (.15, (14, 0, 26)), (.21, (13, 0, -16)), (.32, (8, 0, -10)), (.48, (0, 0, 0))), "tete": cles((0, (0, 0, 14)), (.09, (-6, 0, -8)), (.15, (-7, 0, -16)), (.21, (-6, 0, 10)), (.48, (0, 0, 0))), "machoire": cles((0, 4), (.08, 20), (.25, 10), (.48, 0)), "extra_1": ressort(.1, (-14, 0, 14), 4, 6)})
# Tunnel : il plonge la tête la première, puis ressort en vrille
an.clip("super", .55, {"racine": cles((0, (0,) * 6), (.14, (0, .06, .0, -6, 0, 0)), (.27, (0, -.18, .45, 70, 0, 0)), (.40, (0, -.52, .10, 128, 0, 60)), (.55, (0, -.62, -1.5, 150, 0, 160))), "bassin": cles((0, (0,) * 6), (.13, (0, .03, -.12, 10, 0, 0)), (.26, (0, 0, .02, 0, 0, 0)), (.55, (0,) * 6)), "main_g": cles((0, (0, 0, 0)), (.14, (.04, .12, .12)), (.28, (-.26, -.18, .62)), (.55, (-.26, -.18, .66))), "main_d": cles((0, (0, 0, 0)), (.14, (-.04, .12, .12)), (.28, (.26, -.18, .62)), (.55, (.26, -.18, .66))), "pied_g": cles((0, (0,) * 5), (.18, (0,) * 5), (.32, (0, .12, .03, 50, 0)), (.55, (0, .1, 0, 60, 0))), "pied_d": cles((0, (0,) * 5), (.18, (0,) * 5), (.32, (0, .02, .06, 50, 0)), (.55, (0, .1, 0, 60, 0))), "torse": cles((0, (0, 0, 0)), (.14, (12, 0, 0)), (.3, (-8, 0, 0)), (.55, (-8, 0, 0))), "tete": cles((0, (0, 0, 0)), (.3, (14, 0, 0)), (.55, (14, 0, 0)))})
an.clip("super_boucle", .5, {"racine": A(0, 0, -2.4, 0, 0, 0)}, True)
an.clip("super_fin", .72, {"racine": cles((0, (0, 0, -1.7, 0, 0, -420)), (.14, (0, 0, .55, 0, 0, -160)), (.24, (0, 0, .72, 0, 0, -50)), (.42, (0,) * 6), (.72, (0,) * 6)), "main_g": cles((0, (-.22, -.1, .62)), (.13, (-.2, -.08, .66)), (.26, (.22, 0, .34)), (.42, (.14, 0, .1)), (.72, (0, 0, 0))), "main_d": cles((0, (.22, -.1, .62)), (.13, (.2, -.08, .66)), (.26, (-.22, 0, .34)), (.42, (-.14, 0, .1)), (.72, (0, 0, 0))), "pied_g": cles((0, (0, 0, 0, 60, 0)), (.26, (.05, .08, .08, 44, 0)), (.42, (.03, 0, 0, 0, 0)), (.72, (0,) * 5)), "pied_d": cles((0, (0, 0, 0, 60, 0)), (.26, (-.05, -.04, .12, 30, 0)), (.42, (-.03, 0, 0, 0, 0)), (.72, (0,) * 5)), "bassin": cles((0, (0,) * 6), (.42, (0,) * 6), (.49, (0, .02, -.12, 14, 0, 0)), (.72, (0,) * 6)), "torse": cles((0, (-8, 0, 0)), (.24, (-14, 0, 0)), (.49, (14, 0, 0)), (.72, (0, 0, 0))), "machoire": cles((0, 0), (.2, 26), (.45, 14), (.72, 0)), "*etire": cles((0, 1.12), (.2, 1.08), (.42, 1.04), (.5, .82), (.6, 1.04), (.72, 1))})
gestes_base(an, 1.0, attente=2.3, leve=(-.38, -.14, 1.12), plus={"victoire": {"main_g": cles((0, (.1, .0, .42)), (.24, (0, 0, .0)), (.48, (.02, -.08, .24)), (.9, (.06, 0, .2)), (1.5, (.1, 0, .42)))}, "menu": {"main_d": cles((0, (0, 0, 0)), (1.0, (0, 0, 0)), (1.35, (.20, -.05, .60)), (1.5, (.24, -.05, .60)), (1.65, (.20, -.05, .60)), (1.9, (.23, -.05, .60)), (2.4, (0, 0, 0)), (4.2, (0, 0, 0))), "poing_d": cles((0, (0, 0, 0)), (1.0, (0, 0, 0)), (1.35, (-60, 0, 30)), (1.9, (-60, 0, 30)), (2.4, (0, 0, 0)), (4.2, (0, 0, 0)))}, "attente": {"poing_g": onde((9, 0, 0), .77), "poing_d": onde((9, 0, 0), 1.15)}})
# émote « la taupinière » : elle creuse l'air en cadence, puis tourne sur elle-même d'un bond
Te = 2.0; s_ = lambda k, d=0.0: (lambda t: np.sin(PI2 * (k * t / Te - d))); ca = cles((0, 1), (1.16, 1), (1.32, 0), (1.72, 0), (1.92, 1), (Te, 1)); cr = lambda t: float(ca(t)[0])
an.clip("emote", Te, {"racine": cles((0, (0,) * 6), (1.24, (0, 0, 0, 0, 0, -16)), (1.38, (0, 0, .10, 0, 0, 60)), (1.52, (0, 0, .26, 0, 0, 190)), (1.68, (0, 0, .02, 0, 0, 344)), (1.76, (0, 0, 0, 0, 0, 364)), (Te, (0, 0, 0, 0, 0, 360))), "*etire": cles((0, 1), (1.16, 1), (1.28, .90), (1.46, 1.09), (1.68, 1.03), (1.76, .88), (1.9, 1.02), (Te, 1)),
    "bassin": lambda t: A(.065 * s_(2)(t) * cr(t), 0, -.045 + .035 * np.cos(PI2 * 4 * t / Te) * cr(t), 3, 8 * s_(2)(t) * cr(t), 10 * s_(2)(t) * cr(t)), "torse": lambda t: A(-5 + 5 * s_(4, .1)(t) * cr(t), -10 * s_(2, .03)(t) * cr(t), -17 * s_(2, .05)(t) * cr(t)), "tete": lambda t: A(4 - 7 * s_(4, .18)(t), 9 * s_(2, .1)(t) * cr(t), 8 * s_(2, .05)(t) * cr(t)),
    "main_d": lambda t: A(.05, -.04 - .12 * s_(2, .15)(t), .28 + .24 * s_(2)(t)) * cr(t) + A(-.10, .06, .34) * (1 - cr(t)), "main_g": lambda t: A(-.05, -.04 + .12 * s_(2, .15)(t), .28 - .24 * s_(2)(t)) * cr(t) + A(.10, .06, .34) * (1 - cr(t)), "poing_d": lambda t: A(-34 + 30 * s_(2, .1)(t) * cr(t), 0, 0), "poing_g": lambda t: A(-34 - 30 * s_(2, .1)(t) * cr(t), 0, 0),
    "pied_g": lambda t: A(.02, 0, .06 * max(0, -s_(2)(t)) * cr(t), 26 * max(0, -s_(2)(t)) * cr(t) + 34 * (1 - cr(t)) * (1.3 < t < 1.7), 4), "pied_d": lambda t: A(-.02, 0, .06 * max(0, s_(2)(t)) * cr(t), 26 * max(0, s_(2)(t)) * cr(t) + 34 * (1 - cr(t)) * (1.3 < t < 1.7), 4),
    "machoire": lambda t: A(9 + 7 * s_(4)(t)), "paupiere": lambda t: A(.55, .55) * (1 - .5 * cr(t)), "sourcil": lambda t: A(.014 + .008 * s_(4)(t), -5, 0), "queue": lambda t: A(10, 0, -34 * s_(2, .12)(t)), "queue_bout": lambda t: A(0, 0, -20 * s_(2, .25)(t)), "extra_1": lambda t: A(6 * s_(4, .2)(t), 0, 0)}, True)
if __name__ == "__main__": livrer(P, an)
