from commun import *
from gestes_plus import emote   # seulement elle : le reste des outils ne change pas
FIN[0] = .36   # budget de triangles
P = Perso("pic", 1.52)
squelette(P, bassin=.40, torse=.52, cou=.79, sommet=1.4, epaule=(.21, .0, .73), coude=(.36, .03, .60), poignet=(.46, -.02, .47), hanche=(.13, .0, .37), genou=(.15, -.03, .22), cheville=(.165, .03, .09), pointe=.21,
    oeil=(.125, -.255, 1.085), sourcil=(.12, -.33, 1.19), oreille=((.25, -.03, 1.24), (.33, -.05, 1.36)), machoire=((0, -.16, .90), (0, -.36, .88)), extra_1=("tete", (0, .05, 1.30), (0, .22, 1.52)), extra_2=("torse", (0, .16, .72), (0, .44, .84)), canon=(0, -.62, 0))
P.palettes = [dict(peau=hexa("eabf8f"), peau2=hexa("c98f63"), poil=hexa("eabf8f"), ep=hexa("4b2f2a"), ep2=hexa("fff0cf"), ep3=hexa("8a5a3c"), nez=hexa("2c1a1f"), iris=hexa("5a86c9"), blanc=hexa("fffdf4"), cil=hexa("3a221f"), gilet=hexa("8d4f2b"), fourr=hexa("f3dcae"), fut=hexa("3f5c7d"), metal=hexa("e2b04a"), pans=hexa("f8ead2"), langue=hexa("d6606a"), hampe=hexa("7a4a2c"), lien=hexa("d8443c"), botte=hexa("4d3530")),
    dict(peau=hexa("cfe3c0"), peau2=hexa("8fb58a"), poil=hexa("cfe3c0"), ep=hexa("1f6b4e"), ep2=hexa("ff7fb0"), ep3=hexa("3fae6a"), nez=hexa("17352b"), iris=hexa("e8562e"), blanc=hexa("fffdf4"), cil=hexa("12392c"), gilet=hexa("f0a63a"), fourr=hexa("fff3da"), fut=hexa("7a3b2e"), metal=hexa("f4f0e2"), pans=hexa("ffd0dd"), langue=hexa("d6606a"), hampe=hexa("2f7a52"), lien=hexa("fff0c0"), botte=hexa("5a2d25")),
    dict(peau=hexa("e6e4f5"), peau2=hexa("a9a5cf"), poil=hexa("e6e4f5"), ep=hexa("e8ecfa"), ep2=hexa("3e7bff"), ep3=hexa("9fb4ee"), nez=hexa("20223f"), iris=hexa("8b3fe0"), blanc=hexa("ffffff"), cil=hexa("2b2d55"), gilet=hexa("23274a"), fourr=hexa("8fe3ff"), fut=hexa("5b4aa8"), metal=hexa("c9d6ff"), pans=hexa("ffd75e"), langue=hexa("d6606a"), hampe=hexa("6a7fd0"), lien=hexa("ffd75e"), botte=hexa("1c1f3d"))]
sc = (.125, -.255, 1.085)
crane = U(.07, ell((0, .03, 1.10), (.335, .31, .30)), ell((0, -.09, .99), (.25, .22, .17)), miroir(ell((.19, -.12, .96), (.13, .13, .11))))
mus = cone((0, -.22, .985), (0, -.46, .995), .135, .056)
tete = S(.025, U(.05, crane, mus), miroir(ell(sc, (.108, .116, .118))), ell((0, -.36, .912), (.11, .2, .022)), courbe([(-.05, -.42, .925), (-.115, -.31, .915), (-.165, -.24, .885)], [.009, .011, .004]))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; ligne = 1.20 - .75 * np.clip(x - .06, 0, 1) - .55 * np.clip(y + .16, 0, 1) + .022 * np.abs(((np.arctan2(p[:, 0], -p[:, 1] + .1) * 6) % 1) - .5) * 2
    c = mel(L["peau"], L["peau2"], ss(.98, .86, z) * .5 + ss(-.2, .0, y) * .35); c = mel(c, L["peau2"] * A(1.08, .72, .72), (1 - ss(.02, .09, np.hypot(x - .215, z - .985))) * .45 * (y < 0))
    c = mel(c, L["ep"], ss(ligne - .008, ligne + .012, z)); c = mel(c, L["ep"], (1 - ss(.007, .013, np.abs(p[:, 0]))) * (y < -.42) * ss(.985, .97, z) * (z > .92))
    # barbe de trois jours
    q = np.sin(p[:, 0] * 150) * np.sin(p[:, 1] * 150 + p[:, 2] * 60); c = mel(c, L["cil"], ss(.72, .9, q) * ss(.955, .92, z) * (y < -.05) * .55)
    d = np.hypot((p[:, 0] + .205) * 1.0 + (z - 1.20) * .35, 0); c = mel(c, L["pans"], (1 - ss(.006, .012, np.abs(d))) * (z > 1.13) * (z < 1.24) * (y < -.12) * 0); return c
P.piece("tete", mailler(tete, (-.42, -.58, .74), (.42, .42, 1.46), 2300), "tete", p_tete)
P.piece("truffe", bille((0, -.505, 1.022), (.058, .046, .042), 14, 9), "tete", "nez", mat=.9)
# pansement sur le museau
pa = mailler(I(.004, gonfle(tete, .008), boite((.01, -.33, 1.08), (.085, .035, .09), .01, rot(0, 0, 18))), (-.14, -.5, .98), (.14, -.24, 1.2), 200)
P.piece("pansement", pa, "tete", lambda p, n, L: mel(L["pans"], L["pans"] * .8, ss(.026, .030, np.abs((p @ rot(0, 0, 18))[:, 0] - .0)) * (np.sin(p[:, 0] * 420) * np.sin(p[:, 1] * 420) > .5)), occ=.5)
mach = U(.025, cone((0, -.18, .885), (0, -.40, .905), .115, .062), ell((0, -.16, .88), (.13, .12, .07)))
P.piece("machoire", mailler(S(.008, mach, ell((0, -.34, .955), (.085, .13, .040))), (-.24, -.55, .74), (.24, .02, 1.0), 420), "machoire", lambda p, n, L: mel(mel(L["peau"], L["langue"] * .75, ss(.2, .6, n[:, 2]) * (p[:, 1] < -.2)), L["cil"], ss(.72, .9, np.sin(p[:, 0] * 150) * np.sin(p[:, 1] * 150 + p[:, 2] * 60)) * .5 * (n[:, 2] < .1)))
P.piece2("dent", tube([(.052, -.425, .925), (.055, -.445, .968)], [.017, .009], 7, 3), "machoire", "blanc", mat=.6, occ=.3)
oeil(P, sc, .114, ouvert=33, penche=20, gros=.58, pup=.30, regard=(-.12, .0), sx=.95)
sourcil(P, [(.030, 1.165), (.12, 1.212), (.235, 1.225)], [.030, .038, .014], sur=U(.02, tete, miroir(ell(sc, .12))))
ore = S(.015, ell((.285, -.03, 1.285), (.075, .045, .08)), ell((.285, -.075, 1.285), (.05, .035, .055)))
P.piece2("oreille", mailler(ore, (.17, -.13, 1.17), (.4, .05, 1.4), 240), (["tete", "oreille_{c}"], .04), lambda p, n, L: mel(L["peau2"], L["peau2"] * A(1.05, .7, .7), ss(-.045, -.06, p[:, 1])))
# --- épines : rangées en quinconce, plus longues sur la crête et le dos
g = np.random.default_rng(4)
def epine(b, d, L, r):
    d = norm(d); t = norm(np.cross(d, A(1, 0, 0)) + 1e-3); return tube([tuple(b - d * .03), tuple(b + d * L * .52 + A(0, .0, .016)), tuple(b + d * L + A(0, .03, -.035))], [r * 1.12, r * .72, .002], 6, 3)
def peint_ep(b, d, L):
    d = norm(d)
    def f(p, n, C): t = (p - b) @ d / L; c = mel(C["ep"], C["ep3"], ss(.12, .42, t)); c = mel(c, C["ep"] * .9, ss(.50, .56, t)); return mel(c, C["ep2"], ss(.70, .76, t))
    return f
def semer(f, pts, os_, L0, r0):
    for b in pts:
        b = A(*b)
        for _ in range(12): b = b - f(b[None])[0] * grad(f, b[None])[0]
        n = grad(f, b[None], 5e-3)[0]; d = norm(n + A(0, .55, .10) + g.normal(size=3) * .09); L = L0 * (1.0 + .34 * g.random()); P.piece("epine", epine(b, d, L, r0), os_, peint_ep(b, d, L), mat=.35, occ=.75)
for i, (el, nb) in enumerate(((80, 4), (58, 7), (36, 8), (13, 8), (-12, 7))):
    e = np.radians(el)
    for j in range(nb):
        a = np.radians((-88 + 176 * (j + .5 * (i % 2) * .8) / (nb - 1)) * (1.0 if el < 60 else .75)); c = A(np.sin(a) * np.cos(e), np.cos(a) * np.cos(e) - .15 * (el > 50), np.sin(e))
        semer(crane, [A(0, .03, 1.10) + c * .3], "extra_1" if el > 30 else "tete", .30 if el > 30 else .27, .034)
for j in range(5): a = (j - 2) / 2; semer(crane, [A(a * .17, -.13 + .03 * abs(a), 1.36)], "extra_1", .24, .032)
cp = corps(P, ((0, .0, .50), (.215, .19, .185)), ((0, .02, .68), (.205, .17, .14)), bras=(.078, .068, .062), jambes=(.105, .09, .08))
for i, z in enumerate((.76, .66, .56, .47)):
    nb = (5, 6, 5, 4)[i]
    for j in range(nb): a = np.radians(-66 + 132 * j / (nb - 1)); semer(gonfle(cp, .03), [A(np.sin(a) * .2, np.cos(a) * .2, z)], "extra_2" if i < 3 else "bassin", .25, .033)
def p_corps(p, n, L): x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["peau"], L["peau2"], ss(.02, .12, y)); return mel(c, L["peau2"], ss(.33, .2, z) * .4)
P.piece("corps", mailler(cp, (-.56, -.28, .03), (.56, .3, .92), 1500), OS_CORPS, p_corps)
def rg(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; ouv = np.where(y < 0, .050 + .10 * np.clip((.66 - z) / .2, 0, 1.4) + .09 * np.clip((z - .72) / .08, 0, 1), -1); return np.maximum.reduce([.455 - z, ouv - x, x - .265, z - .84])
gil = coquille(cp, .034, rg, .014)
def p_gil(p, n, L): r = rg(p); c = mel(L["gilet"], L["gilet"] * .7, ss(.66, .46, p[:, 2])); c = mel(c, L["gilet"] * 1.25, ss(.5, .9, bruit(p, 22, 3)) * .3); c = mel(c, L["fourr"], ss(-.034, -.024, r) + ss(.012, .004, cp(p))); s = (np.abs(r + .046) < .004) & (np.sin((p[:, 2] + np.abs(p[:, 0])) * 170) > -.2); return mel(c, L["fourr"], s * .8)
P.piece("gilet", mailler(gil, (-.34, -.28, .38), (.34, .3, .92), 1000), OS_CORPS, p_gil, mat=.2)
# rapiéçage carré-rond asymétrique
P.piece("piece", mailler(I(.004, gonfle(gil, .007), boite((.165, -.17, .60), (.045, .1, .045), .012, rot(0, 14, 0))), (.09, -.28, .52), (.24, -.05, .68), 140), OS_CORPS, lambda p, n, L: mel(L["fut"], L["fourr"], (np.abs(np.maximum(np.abs(((p - A(.165, 0, .60)) @ rot(0, 14, 0))[:, 0]), np.abs(((p - A(.165, 0, .60)) @ rot(0, 14, 0))[:, 2])) - .034) < .004) & (np.sin(p[:, 0] * 300) * 1 + np.sin(p[:, 2] * 300) > 0)))
fut = coquille(cp, .020, lambda p: np.maximum(p[..., 2] - .470, .235 - p[..., 2]), .012)
P.piece("culotte", mailler(fut, (-.36, -.28, .2), (.36, .3, .52), 760), OS_CORPS, lambda p, n, L: mel(mel(L["fut"], L["fut"] * .7, ss(.4, .24, p[:, 2])), L["fut"] * 1.35, ss(.262, .256, p[:, 2])))
cein = I(.008, gonfle(cp, .036), lambda p: np.abs(p[..., 2] - .455) - .026); P.piece("ceinture", mailler(cein, (-.3, -.28, .4), (.3, .3, .52), 360), (["bassin"], .05), "botte", mat=.4)
P.piece("boucle", bille((0, -.232, .455), (.044, .018, .036), 12, 7), "bassin", "metal", mat=.9)
f, b, h = poing(P, .118, gros=1.05); P.piece2("main", mailler(f, b, h, 560), "main_{c}", "peau")
P.piece2("pied", mailler(*pied(P, .115, .215, .11, orteils=0), 420), "pied_{c}", lambda p, n, L: mel(L["botte"], L["botte"] * .5, ss(.03, .018, p[:, 2])), mat=.35)
c = A(*P.J["cheville"]); P.piece2("revers", mailler(tore(c + A(-.005, 0, .075), .083, .027), c - A(.14, .14, .0), c + A(.14, .14, .13), 220), "jambe_{c}", "fourr")
mt, u = A(*P.J["poignet"]), P.J["u"]; P.piece("bande", mailler(U(.006, *[tore(mt - u * (.02 + .028 * i), .062, .019, u + A(.1 * (i % 2), .1, 0)) for i in range(4)]) if False else gonfle(miroir(U(.006, *[tore(mt - u * (.02 + .028 * i), .060, .018, u) for i in range(4)])), 0), A(-.56, -.15, .4), A(-.3, .15, .68), 360), "avant_bras_d", "pans")
# --- sagaie : une épine géante
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z))
def p_sag(p, n, L): t = (p - O)[:, 1]; c = mel(L["ep3"], L["ep"], ss(-.30, -.36, t)); c = mel(c, L["ep2"], ss(-.44, -.49, t)); return mel(c, L["ep"], ss(.42, .5, t))
P.piece("sagaie", tube([X(0, .58, .02), X(0, .3, .012), X(0, 0, 0), X(0, -.30, 0), X(0, -.52, .004), X(0, -.78, .02)], [.012, .030, .037, .042, .036, .002], 9, 4), "arme", p_sag, mat=.45, dens=1.2)
P.piece("lien", mailler(U(.004, *[tore(X(0, -.13 - .026 * i, 0), .041, .014, (0, 1, .12)) for i in range(4)]), X(-.08, -.26, -.08), X(.08, -.08, .08), 380), "arme", "lien")
for s, dz in ((.02, -.10), (-.03, -.12)): P.piece("plume", tube([X(s, -.17, -.03), X(s * 2, -.14, -.03 + dz * .6), X(s * 3, -.09, dz * 1.5)], [.012, .030, .005], 7, 3, plat=.3, haut=(1, 0, 0)), "arme", "ep2")
P.ressorts = ["oreille_g", "oreille_d", "extra_1", "extra_2"]

an = Anim(P, dict(main_d=(-.37, -.13, .66), main_g=(.33, -.17, .50), arme=(-24, 0, 14), torse=(5, 0, -8), tete=(-15, 0, 7), pied_g=(.03, -.03, 0, 0, 12), pied_d=(-.03, .05, 0, 0, 16), sourcil=(-.006, 5, 0)))
an.course(T=.36, foulee=.44, appui=.36, haut=.13, rebond=.035, penche=16, roulis=9, lacet=15, bassin=-.045, ecart=.0, plus={"main_g": lambda t: A(0, .16 * np.sin(PI2 * t / .36 + .6), .05), "arme": onde((5, 0, 4), .18), "extra_1": onde((12, 0, 0), .18, .2), "extra_2": onde((12, 0, 0), .18, .3)})
an.clip("tir", .50, {"main_d": cles((0, (-.02, .14, .16)), (.045, (.10, -.22, .12)), (.12, (.12, -.24, .02)), (.30, (.05, -.08, -.02)), (.50, (0, 0, 0))), "arme": cles((0, (22, 0, -10)), (.045, (24, 0, -14)), (.14, (34, 0, -14)), (.5, (0, 0, 0))), "torse": som(cles((0, (-6, 0, -16)), (.05, (11, 0, 22)), (.18, (9, 0, 16)), (.5, (0, 0, 0)))), "tete": cles((0, (0, 0, 8)), (.05, (-6, 0, -14)), (.2, (-4, 0, -10)), (.5, (0, 0, 0))), "main_g": cles((0, (0, -.08, .1)), (.06, (.06, .16, .02)), (.5, (0, 0, 0))), "extra_1": som(ressort(.0, (-34, 0, 0), 7, 5, .03)), "extra_2": som(ressort(.0, (-30, 0, 0), 7, 5, .03)), "paupiere": cles((0, (0, 0)), (.05, (.35, .35)), (.3, (.2, .2)), (.5, (0, 0))), "sourcil": cles((0, (0, 0, 0)), (.05, (-.012, 8, 0)), (.5, (0, 0, 0))), "machoire": cles((0, 0), (.05, 14), (.3, 4), (.5, 0))})
boule = {"bassin": A(0, .06, .13, 62, 0, 0), "torse": A(42, 0, 8), "tete": A(58, 0, -7), "pied_g": A(-.03, -.20, .30, 30, 0), "pied_d": A(.03, -.24, .32, 30, 0), "main_g": A(-.14, -.10, .0), "main_d": A(.16, -.08, -.14), "arme": A(100, 0, 40), "paupiere": A(1, 1), "extra_1": A(-14, 0, 0), "extra_2": A(-14, 0, 0)}
an.clip("super", .26, {k: cles((0, v * 0), (.09, v * -.12 if k in ("bassin", "torse", "tete") else v * .1), (.22, v), (.26, v)) for k, v in boule.items()}); an.clip("super_boucle", .4, {k: (lambda v: lambda t: v)(v) for k, v in boule.items()}, True)
an.clip("super_fin", .42, {k: cles((0, v), (.14, v * -.12), (.28, v * .04), (.42, v * 0)) for k, v in boule.items()} | {"*etire": cles((0, .9), (.12, 1.14), (.24, .95), (.42, 1))})
# Émote : la danse bougonne, il piétine en pompant la sagaie et tous ses piquants vibrent
def geste_emote():   # noms locaux : rien de la peinture n'est masqué
    TE = 1.8; pa = lambda t, d=0.0: np.sin(PI2 * (t / .9 - d)); sa = lambda t, d=0.0: abs(np.sin(PI2 * (t / .9 - d))); fr_ = lambda t: float(np.exp(-((t - 1.35) / .20) ** 2)); vib = lambda t, d: 9 * np.sin(PI2 * 10 * t + d) * fr_(t)
    emote(an, TE, {"bassin": lambda t: A(.045 * pa(t), 0, -.030 + .035 * sa(t), 0, 9 * pa(t), 5 * pa(t, .06)), "torse": lambda t: A(-3 + 6 * sa(t, .1), -6 * pa(t, .05), 5 * pa(t, .1)), "tete": lambda t: A(4 + 7 * sa(t, .12) - 6 * fr_(t), 11 * pa(t, .1), 5 * np.sin(PI2 * 7.7778 * t) * fr_(t)),
        "pied_d": lambda t: A(-.02, 0, .10 * max(0, pa(t)) ** .8, 0, 0), "pied_g": lambda t: A(.02, 0, .10 * max(0, -pa(t)) ** .8, 0, 0), "=main_d": lambda t: A(-.44, -.20, .70 + .13 * sa(t, .06)), "=arme": lambda t: A(-86 + 5 * pa(t, .1), 0, 6 * pa(t)), "=main_g": lambda t: A(.40 + .03 * sa(t), -.15 - .07 * pa(t), .56 + .15 * sa(t, .06)), "poing_g": lambda t: A(-30, 0, 10 * pa(t)),
        "oreille": lambda t: A(12 * sa(t, .2), 0, 0), "extra_1": lambda t: A(-9 * sa(t, .2) - 16 * fr_(t) + vib(t, 0), 0, 0), "extra_2": lambda t: A(-8 * sa(t, .26) - 14 * fr_(t) + vib(t, 1.4), 0, 0), "paupiere": lambda t: A(.35, .35) + A(.65, .65) * fr_(t), "sourcil": lambda t: A(-.010, 9, 6 * pa(t, .1)), "machoire": lambda t: A(9 * sa(t, .1))})
geste_emote()
gestes_base(an, 1.0, attente=2.4, leve=(-.38, -.10, 1.05), plus={"attente": {"main_g": A(0, 0, 0), "extra_1": onde((5, 0, 0), 1.2, .3), "extra_2": onde((6, 0, 0), 1.2, .35)}, "menu": {"arme": cles((0, (0, 0, 0)), (1.1, (0, 0, 0)), (1.4, (-50, 0, 0)), (1.9, (-56, 0, 0)), (2.3, (0, 0, 0)), (4.2, (0, 0, 0))), "main_d": cles((0, (0, 0, 0)), (1.1, (0, 0, .0)), (1.35, (0, .02, .11)), (1.9, (0, .02, .10)), (2.25, (0, 0, -.02)), (4.2, (0, 0, 0))), "extra_1": som(onde((5, 0, 0), 1.4), ressort(2.25, (-26, 0, 0), 7, 5)), "extra_2": som(onde((5, 0, 0), 1.4), ressort(2.27, (-26, 0, 0), 7, 5))}, "touche": {"extra_1": ressort(0, (-40, 0, 0), 7, 6), "extra_2": ressort(0, (-40, 0, 0), 7, 6)}})
if __name__ == "__main__": livrer(P, an)
