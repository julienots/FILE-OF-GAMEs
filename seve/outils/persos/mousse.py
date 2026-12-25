from commun import *
from gestes_plus import emote   # seulement elle : le reste des outils ne change pas
FIN[0] = .50   # budget de triangles
P = Perso("mousse", 2.02)
squelette(P, bassin=.55, torse=.70, cou=1.20, sommet=1.95, epaule=(.40, .02, 1.10), coude=(.60, .05, .86), poignet=(.70, -.03, .62), main=.22, hanche=(.21, .02, .50), genou=(.235, -.04, .30), cheville=(.25, .03, .11), pointe=.26,
    oeil=(.125, -.345, 1.555), sourcil=(.13, -.40, 1.67), oreille=((.25, .02, 1.78), (.34, .02, 1.92)), queue=[(0, .30, .56), (0, .37, .58), (0, .43, .61), (0, .48, .64)], machoire=((0, -.24, 1.36), (0, -.50, 1.32)), arme=False, canon=(0, -.75, .85), extra_1=("torse", (.36, .06, 1.30), (.42, .06, 1.55)))
P.palettes = [dict(poil=hexa("85532f"), poil2=hexa("5a3520"), clair=hexa("dcae78"), mousse=hexa("6d9c2f"), mousse2=hexa("3a6420"), mousse3=hexa("a9c74a"), nez=hexa("2a1a1c"), iris=hexa("c97a22"), blanc=hexa("fffbef"), cil=hexa("3a2218"), pierre=hexa("8b8f9c"), pierre2=hexa("c4cad4"), lichen=hexa("9fbf55"), corde=hexa("d9b36c"), chap=hexa("e2433a"), pied=hexa("fff0d6"), chap2=hexa("ff9d2e"), langue=hexa("d9666a"), fleur=hexa("ff8fc2"), coeur=hexa("ffd23a"), griffe=hexa("33241f")),
    dict(poil=hexa("e9eef6"), poil2=hexa("aebdd6"), clair=hexa("ffffff"), mousse=hexa("58b9d6"), mousse2=hexa("2a6f9c"), mousse3=hexa("c6f3ff"), nez=hexa("1d2740"), iris=hexa("2f83d6"), blanc=hexa("ffffff"), cil=hexa("33456b"), pierre=hexa("7fc3e8"), pierre2=hexa("e4fbff"), lichen=hexa("ffffff"), corde=hexa("c2455a"), chap=hexa("7d5bd6"), pied=hexa("ffffff"), chap2=hexa("ff7fae"), langue=hexa("d9666a"), fleur=hexa("ffffff"), coeur=hexa("8fe3ff"), griffe=hexa("2b3a5c")),
    dict(poil=hexa("3b3140"), poil2=hexa("201a27"), clair=hexa("8f7a86"), mousse=hexa("e0672a"), mousse2=hexa("94321c"), mousse3=hexa("ffc04a"), nez=hexa("120d14"), iris=hexa("ffb52e"), blanc=hexa("fff6e0"), cil=hexa("150f18"), pierre=hexa("4a4452"), pierre2=hexa("8d8494"), lichen=hexa("ff8a3a"), corde=hexa("f0d9a8"), chap=hexa("ffd23a"), pied=hexa("fff0d6"), chap2=hexa("8fd14a"), langue=hexa("d9666a"), fleur=hexa("ff5a4a"), coeur=hexa("ffe9a8"), griffe=hexa("0f0b12"))]
sc = (.125, -.345, 1.555)
crane = U(.10, ell((0, -.02, 1.56), (.335, .325, .30)), miroir(ell((.19, -.12, 1.44), (.18, .18, .16))))
mus = U(.05, ell((0, -.36, 1.43), (.165, .16, .115)), ell((0, -.28, 1.40), (.19, .16, .12)))
joues = miroir(U(.03, courbe([(.27, -.10, 1.44), (.37, -.06, 1.36), (.42, .0, 1.27)], [.09, .06, .012]), courbe([(.29, -.04, 1.52), (.40, .02, 1.47), (.46, .07, 1.40)], [.08, .055, .012])))
tete = S(.03, U(.05, crane, mus, joues), miroir(ell(sc, (.092, .11, .104))), ell((0, -.44, 1.338), (.14, .2, .028)), miroir(courbe([(.05, -.50, 1.352), (.13, -.42, 1.365), (.185, -.33, 1.40)], [.011, .012, .004])))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["poil"], L["poil2"], ss(-.05, .3, y) * .6); m = mus(p); c = mel(c, L["clair"], ss(.026, .0, m)); c = mel(c, L["clair"], (1 - ss(.8, 1.0, np.hypot((x - .125) / .125, (z - 1.60) / .13))) * (y < -.1) * .55)
    c = mel(c, L["poil2"], (1 - ss(.008, .015, x)) * (y < -.48) * ss(1.44, 1.42, z) * (z > 1.35)); return c
P.piece("tete", mailler(tete, (-.56, -.62, 1.15), (.56, .42, 1.95), 2200), "tete", p_tete)
P.piece("truffe", mailler(U(.02, ell((0, -.505, 1.492), (.078, .045, .048)), ell((0, -.505, 1.47), (.04, .04, .045))), (-.12, -.6, 1.39), (.12, -.42, 1.58), 260), "tete", "nez", mat=.9)
mach = S(.01, U(.03, ell((0, -.36, 1.315), (.135, .15, .065)), ell((0, -.26, 1.31), (.17, .12, .07))), ell((0, -.40, 1.375), (.10, .13, .036)))
P.piece("machoire", mailler(mach, (-.24, -.6, 1.18), (.24, -.08, 1.42), 420), "machoire", lambda p, n, L: mel(L["clair"], L["langue"] * .8, ss(.2, .6, n[:, 2]) * (p[:, 1] < -.25)))
P.piece2("croc", tube([(.075, -.485, 1.335), (.078, -.505, 1.375)], [.018, .006], 7, 3), "machoire", "blanc", mat=.6, occ=.3)
oeil(P, sc, .098, ouvert=48, penche=8, gros=.66, pup=.36)
sourcil(P, [(.045, 1.660), (.12, 1.695), (.215, 1.690)], [.026, .040, .018], sur=U(.02, tete, miroir(ell(sc, .104))))
ore = S(.02, ell((.295, .02, 1.835), (.105, .06, .105)), ell((.295, -.045, 1.835), (.068, .045, .068)))
P.piece2("oreille", mailler(ore, (.16, -.1, 1.7), (.43, .12, 1.97), 300), (["tete", "oreille_{c}"], .05), lambda p, n, L: mel(L["poil"], L["clair"], ss(-.012, -.03, p[:, 1])))
# --- corps massif
cp = corps(P, ((0, -.02, .72), (.40, .345, .31)), ((0, .02, 1.05), (.41, .31, .235)), bras=(.165, .145, .135), jambes=(.175, .15, .14), k=.09, plus=(ell((0, .10, 1.16), (.34, .22, .16)),))
meb = miroir(U(.03, courbe([(.62, .06, .88), (.74, .08, .80), (.80, .10, .70)], [.12, .07, .012]), courbe([(.60, .12, .95), (.70, .19, .90), (.76, .23, .82)], [.11, .06, .012])))
cpf = U(.05, cp, meb)
def p_corps(p, n, L):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]; c = mel(L["poil"], L["poil2"], ss(-.05, .25, y) * .5 + ss(.45, .2, z) * .3); v = np.hypot(x / .27, (z - .74) / .30) + .035 * np.sin(np.arctan2(z - .74, x) * 11); return mel(c, L["clair"], ss(1.03, .93, v) * (y < 0))
P.piece("corps", mailler(cpf, (-.92, -.44, .05), (.92, .46, 1.4), 2300), (OS_CORPS[0], .08), p_corps)
# --- mousse : cape bosselée sur les épaules et le crâne
def bosse(p, a): return a * (np.sin(p[..., 0] * 21 + 1.3 * np.sin(p[..., 1] * 13)) * np.sin(p[..., 1] * 23 + .7) * np.sin(p[..., 2] * 19 + p[..., 0] * 9) + .5 * np.sin(p[..., 0] * 43) * np.sin(p[..., 1] * 41 + 2) * np.sin(p[..., 2] * 37))
def coule(p): x, y, z = p[..., 0], p[..., 1], p[..., 2]; a = np.arctan2(y, x); g = .055 * np.sin(a * 7 + .8) + .04 * np.sin(a * 11 + 2); return np.where(y < -.05, 1.10 + 1.0 * np.clip(.30 - np.abs(x), 0, 1) + .22 * np.clip(-y, 0, 1), 1.10 - 1.5 * np.clip(y + .05, 0, .25)) + g - .10 * (x > 0) - z
def mou(p): return I(.03, lambda q: gonfle(cpf, .036)(q) - bosse(q, .020), coule)(p)
def p_mou(p, n, L): b = bosse(p, 1); c = mel(L["mousse"], L["mousse2"], ss(.1, -.7, b)); c = mel(c, L["mousse3"], ss(.35, .9, b) * .8); c = mel(c, L["mousse2"], ss(-.06, .0, coule(p)) * .7); return mel(c, L["mousse3"], ss(.86, .97, np.sin(p[:, 0] * 83) * np.sin(p[:, 1] * 79) * np.sin(p[:, 2] * 81 + 1)) * .8)
P.piece("mousse", mailler(mou, (-.70, -.44, .6), (.70, .52, 1.48), 1900), ([o for o in OS_CORPS[0] if "cuisse" not in o and "jambe" not in o], .08), p_mou)
def coule2(p): a = np.arctan2(p[..., 1], p[..., 0]); return 1.735 + .035 * np.sin(a * 6 + 1) + .02 * np.sin(a * 11) - .30 * np.clip(p[..., 1] - .02, 0, .3) - p[..., 2]
def mou2(p): return I(.025, lambda q: gonfle(crane, .030)(q) - bosse(q * 1.15, .016), coule2)(p)
P.piece("calotte", mailler(mou2, (-.42, -.42, 1.5), (.42, .42, 2.0), 760), "tete", lambda p, n, L: mel(p_mou(p * 1.0, n, L), L["mousse2"], ss(-.05, .0, coule2(p)) * .6))
# champignons, fleur, brin
def champi(c, r, h, pen, chap, os_, pts=6):
    c = A(*c); R = rot(*pen); up = R @ A(0, 0, 1); P.piece("pied_ch", tube([tuple(c - up * .03), tuple(c + up * h * .6), tuple(c + up * h)], [r * .36, r * .28, r * .3], 8, 2), os_, "pied", occ=.6)
    pr = [(r * .3, -r * .10), (r * .85, -r * .16), (r * 1.0, -.02 * r), (r * .93, r * .28), (r * .62, r * .60), (r * .25, r * .74), (0, r * .77)]; T = c + up * h; dirs = [norm(A(np.cos(k * 2.4) * np.sin(q), np.sin(k * 2.4) * np.sin(q), np.cos(q))) for k, q in ((i, .25 + .95 * (i / pts)) for i in range(pts))]
    def pe(p, n, L): q = (p - T) @ R / r; d = q / np.linalg.norm(q, axis=1, keepdims=True); t = np.max([ss(.965, .98, d @ v) for v in dirs] + [np.zeros(len(p))], 0) * (q[:, 2] > .05); c_ = mel(L[chap], L[chap] * .7, ss(.4, -.1, q[:, 2])); c_ = mel(c_, L["pied"], t); return mel(c_, L["pied"] * .85, (q[:, 2] < -.04) * ss(.1, .0, q[:, 2] + .06))
    P.piece("chapeau", tour(pr, 14, T, R), os_, pe, mat=.5, occ=.7)
champi((.36, .02, 1.315), .115, .13, (0, 12, 0), "chap", "extra_1", 9); champi((.47, .10, 1.24), .075, .08, (-10, 34, 0), "chap", "extra_1", 6); champi((.27, .14, 1.36), .065, .08, (-22, 0, 0), "chap", "extra_1", 6)
champi((-.38, .16, 1.27), .07, .07, (-24, -24, 0), "chap2", "torse", 0); champi((-.45, .06, 1.23), .05, .06, (0, -34, 0), "chap2", "torse", 0)
champi((-.12, .05, 1.875), .06, .06, (-10, -16, 0), "chap", "tete", 5)
F0 = A(.16, -.15, 1.88); Rf = rot(28, 22, 0)
P.piece("petales", mailler(U(.006, *[ell(F0 + Rf @ A(np.cos(a) * .042, np.sin(a) * .042, .012), (.036, .036, .014), Rf) for a in np.arange(5) * PI2 / 5]), F0 - .12, F0 + .12, 300), "tete", "fleur", occ=.4); P.piece("coeur", bille(F0 + Rf @ A(0, 0, .022), .021, 9, 6), "tete", "coeur", occ=.3)
# corde et feuille
cein = I(.01, gonfle(cp, .042), lambda p: np.abs(p[..., 2] - .505 - .05 * p[..., 1]) - .034)
P.piece("corde", mailler(cein, (-.5, -.46, .4), (.5, .46, .62), 520), (["bassin"], .05), lambda p, n, L: mel(L["corde"], L["corde"] * .55, ss(.2, .9, np.sin(np.arctan2(p[:, 1], p[:, 0]) * 34 + p[:, 2] * 70))))
P.piece("noeud", mailler(U(.02, ell((.16, -.385, .50), (.055, .04, .045)), courbe([(.16, -.39, .49), (.20, -.41, .40), (.19, -.40, .30)], [.026, .026, .030]), courbe([(.14, -.39, .49), (.12, -.41, .41), (.13, -.40, .345)], [.026, .024, .030])), (.03, -.5, .24), (.28, -.3, .58), 300), "bassin", lambda p, n, L: mel(L["corde"], L["corde"] * .6, ss(.2, .9, np.sin(p[:, 2] * 150 + p[:, 0] * 60))))
# --- gantelets de pierre moussue
M, u = A(*P.J["poignet"]), P.J["u"]; cg = M + u * .13; g = np.random.default_rng(7); kf = np.arange(26) + .5; ph_ = np.arccos(1 - 2 * kf / 26); th_ = np.pi * (1 + 5 ** .5) * kf; dirs = np.stack([np.cos(th_) * np.sin(ph_), np.sin(th_) * np.sin(ph_), np.cos(ph_)], 1) + g.normal(size=(26, 3)) * .16; dirs /= np.linalg.norm(dirs, axis=1, keepdims=True); rp = .205 + g.random(26) * .035
def roc(p): q = p - cg; d = [q @ (dirs[i] * A(1, 1, 1)) - rp[i] for i in range(26)]; m = 60.0; return np.log(np.sum([np.exp(np.clip(x * m, -50, 50)) for x in d], 0)) / m
a_ = norm(A(0, -1, 0) - u * (-u[1])); l_ = np.cross(u, a_)
phal = [cg + l_ * (i - 1) * .125 + a_ * .155 + u * .085 for i in range(3)]
gant = S(.018, U(.018, roc, *[boite(tuple(c), (.056, .075, .075), .035, np.stack([l_, a_, u], 1)) for c in phal]), *[courbe([tuple(cg + l_ * .19 + a_ * .1 - u * .02), tuple(cg + l_ * .22 - u * .06), tuple(cg + l_ * .19 - a_ * .1 - u * .01)], [.010, .014, .008])])
def p_gant(p, n, L): d = np.sort(np.array([(p - cg) @ dirs[i] - rp[i] for i in range(26)]), 0); ar = ss(.022, .004, d[-1] - d[-2]); c = mel(L["pierre"], L["pierre"] * .72, ss(.3, .9, bruit(p, 17, 2))); c = mel(c, L["pierre2"], ar * .75); return mel(c, L["lichen"], ss(.35, .55, n[:, 2] + .35 * bruit(p, 24, 5)) * .9)
P.piece2("gant", mailler(gant, cg - .33, cg + .33, 900), "main_{c}", p_gant, mat=.1)
P.piece2("manchette", mailler(tore(M - u * .025, .135, .036, u), M - .24, M + .24, 260), "avant_bras_{c}", lambda p, n, L: mel(L["corde"], L["corde"] * .55, ss(.2, .9, np.sin(p[:, 0] * 90 + p[:, 1] * 110))))
P.piece2("pied", mailler(*pied(P, .165, .27, .14, orteils=4, k=.02), 520), "pied_{c}", lambda p, n, L: mel(L["poil"], L["poil2"], ss(.12, .03, p[:, 2])))
for i in range(4):
    x = (i - 1.5) * .165 * 1.35 / 3; P.piece2("griffe", tube([(.258 + x, -.255 + abs(x) * .28, .075), (.258 + x, -.305 + abs(x) * .28, .055), (.258 + x, -.335 + abs(x) * .28, .022)], [.026, .021, .004], 7, 2), "pied_{c}", "griffe", mat=.6, occ=.4)
P.piece("queue", mailler(U(.03, ell((0, .39, .62), (.11, .11, .11)), courbe([(0, .42, .64), (0, .50, .66), (.0, .56, .72)], [.09, .06, .01])), (-.16, .24, .46), (.16, .62, .8), 220), ["bassin", "queue_1", "queue_2"], "poil")
P.ressorts = ["oreille_g", "oreille_d", "extra_1"]

an = Anim(P, dict(main_d=(-.50, -.24, .74), main_g=(.50, -.24, .74), torse=(7, 0, 0), tete=(-15, 0, 0), pied_g=(.02, -.03, 0, 0, 14), pied_d=(-.02, .04, 0, 0, 14)), coude=(.95, .5, -.35))
an.course(T=.56, foulee=.60, appui=.40, haut=.15, rebond=.05, penche=15, roulis=15, lacet=17, bras=.24, bassin=-.05, buste=14, plus={"extra_1": onde((8, 0, 7), .28, .1)})
def coup(t0, c):   # direct : épaule, buste et bassin passent derrière le poing
    m = 1 if c == "g" else -1; o = "d" if c == "g" else "g"
    return {"main_" + c: cles((max(0, t0 - .07), (.04 * m, .16, .10)), (t0, (-.26 * m, -.44, .16)), (t0 + .05, (-.28 * m, -.46, .13)), (t0 + .2, (0, 0, 0))), "main_" + o: cles((max(0, t0 - .07), (0, 0, 0)), (t0, (-.08 * m * -1, .12, .08)), (t0 + .2, (0, 0, 0))), "torse": cles((max(0, t0 - .07), (0, 0, 15 * m)), (t0, (9, 0, -34 * m)), (t0 + .06, (9, 0, -34 * m)), (t0 + .22, (0, 0, 0))), "tete": cles((max(0, t0 - .07), (0, 0, -10 * m)), (t0, (-6, 0, 28 * m)), (t0 + .06, (-6, 0, 28 * m)), (t0 + .22, (0, 0, 0)))}
c1, c2 = coup(.07, "d"), coup(.28, "g"); an.clip("tir", .54, {k: som(c1[k], c2[k]) for k in c1} | {"machoire": cles((0, 2), (.07, 16), (.2, 4), (.28, 18), (.54, 0)), "sourcil": cles((0, (-.01, 12, 0)), (.4, (-.01, 12, 0)), (.54, (0, 0, 0))), "extra_1": som(ressort(.08, (-18, 0, 12), 4, 6), ressort(.29, (-18, 0, -12), 4, 6)), "oreille": ressort(.08, (20, 0, 0), 4, 6)})
# Grondement : il se dresse, frappe le sol des deux poings, rugit
an.clip("super", .95, {"main_g": cles((0, (0, 0, 0)), (.18, (-.12, .02, .86)), (.24, (-.12, .02, .88)), (.33, (-.24, -.30, -.42)), (.46, (-.24, -.30, -.42)), (.62, (.22, .05, .1)), (.8, (.2, .04, .1)), (.95, (0, 0, 0))), "main_d": cles((0, (0, 0, 0)), (.18, (.12, .02, .86)), (.24, (.12, .02, .88)), (.33, (.24, -.30, -.42)), (.46, (.24, -.30, -.42)), (.62, (-.22, .05, .1)), (.8, (-.2, .04, .1)), (.95, (0, 0, 0))), "bassin": cles((0, (0,) * 6), (.18, (0, .03, .03, -8, 0, 0)), (.24, (0, .03, .035, -9, 0, 0)), (.33, (0, .05, -.20, 22, 0, 0)), (.46, (0, .05, -.20, 22, 0, 0)), (.64, (0, 0, .0, -4, 0, 0)), (.95, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.2, (-20, 0, 0)), (.33, (34, 0, 0)), (.46, (30, 0, 0)), (.62, (-16, 0, 0)), (.8, (-14, 0, 0)), (.95, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.2, (-14, 0, 0)), (.33, (-22, 0, 0)), (.5, (-16, 0, 0)), (.62, (-18, 0, -5)), (.7, (-20, 0, 5)), (.8, (-18, 0, -3)), (.95, (0, 0, 0))), "machoire": cles((0, 0), (.2, 14), (.33, 6), (.5, 12), (.6, 34), (.8, 32), (.95, 0)), "sourcil": cles((0, (0, 0, 0)), (.2, (-.012, 14, 0)), (.8, (-.012, 14, 0)), (.95, (0, 0, 0))), "extra_1": ressort(.33, (26, 0, 0), 4, 4), "oreille": cles((0, (0, 0, 0)), (.33, (26, 0, 0)), (.7, (18, 0, 0)), (.95, (0, 0, 0))), "*etire": cles((0, 1), (.2, 1.06), (.33, .93), (.5, 1), (.95, 1))})
# Émote : tambour sur le ventre, puis les deux poings au ciel
def geste_emote():   # noms locaux : rien de la peinture n'est masqué
    TE = 2.24; tb = .28; hau_ = lambda t: float(np.interp(t, [1.60, 1.82, 1.98, 2.18], [0, 1, 1, 0])); hau_ = (lambda h: lambda t: h(t) ** 2 * (3 - 2 * h(t)))(hau_)
    def tape(m):   # une main frappe tous les deux temps ; l'autre se relève
        def f(t):
            u = ((t / tb + (0 if m > 0 else 1)) % 2) / 2; r = np.sin(np.pi * u) ** .7; y = A(m * (.17 + .13 * r), -.47 - .15 * r, .74 + .26 * r); return y + (A(m * .50, -.20, 1.62) - y) * hau_(t)
        return f
    cg = lambda t: np.sin(PI2 * t / (4 * tb)); cp_ = lambda t, d=0.0: np.exp(-((((t - d) / tb) % 1) / .30) ** 2) * (1 - hau_(t))
    emote(an, TE, {"=main_g": tape(1), "=main_d": tape(-1), "poing_g": lambda t: A(40 * (1 - hau_(t)), 0, 20 * (1 - hau_(t))), "poing_d": lambda t: A(40 * (1 - hau_(t)), 0, -20 * (1 - hau_(t))), "bassin": lambda t: A(.055 * cg(t), 0, -.035 - .022 * cp_(t, .02) + .09 * np.sin(np.pi * np.clip((t - 1.74) / .34, 0, 1)), -4 * hau_(t), 7 * cg(t), 0), "torse": lambda t: A(-9 - 9 * hau_(t) + 3 * cp_(t, .03), -5 * cg(t - .05), 7 * np.sin(PI2 * t / (2 * tb)) * (1 - hau_(t))), "tete": lambda t: A(7 + 7 * cp_(t, .05) - 16 * hau_(t), -9 * cg(t - .10), 0),
        "pied_g": lambda t: A(.02, 0, .06 * max(0, -cg(t)) * (1 - hau_(t)) + .10 * np.sin(np.pi * np.clip((t - 1.74) / .34, 0, 1)), 0, 6), "pied_d": lambda t: A(-.02, 0, .06 * max(0, cg(t)) * (1 - hau_(t)) + .10 * np.sin(np.pi * np.clip((t - 1.74) / .34, 0, 1)), 0, 6), "extra_1": lambda t: A(10 * cp_(t, .06), 0, 12 * cg(t - .12)), "oreille": lambda t: A(12 * cp_(t, .06) - 14 * hau_(t), 0, 0), "queue": lambda t: A(0, 0, 22 * np.sin(PI2 * t / (2 * tb))), "paupiere": lambda t: A(.35, .35) * (1 - hau_(t)) + A(.9, .9) * hau_(t), "sourcil": lambda t: A(.008 + .012 * hau_(t), -5, 0), "machoire": lambda t: A(5 + 5 * cp_(t, .02) + 20 * hau_(t)), "*etire": lambda t: A(1 - .018 * cp_(t, .02) + .03 * hau_(t))})
geste_emote()
gestes_base(an, 1.4, attente=3.2, leve=(-.50, -.12, 1.62), joie=.9, plus={"menu": {"main_g": cles((0, (0, 0, 0)), (1.2, (0, 0, 0)), (1.6, (-.24, -.08, .18)), (2.4, (-.24, -.08, .18)), (2.9, (0, 0, 0)), (4.2, (0, 0, 0))), "main_d": cles((0, (0, 0, 0)), (1.3, (.02, .08, .0)), (1.62, (.26, -.03, .16)), (1.75, (.22, -.05, .16)), (1.95, (.27, -.03, .16)), (2.4, (.26, -.03, .16)), (2.9, (0, 0, 0)), (4.2, (0, 0, 0)))}, "victoire": {"main_g": cles((0, (.12, .05, .5)), (.24, (0, 0, 0)), (.55, (.08, .05, .42)), (1.05, (.1, .03, .3)), (1.58, (.12, .05, .5)))}, "depot": {"main_g": A(0, 0, 0)}})
if __name__ == "__main__": livrer(P, an)
