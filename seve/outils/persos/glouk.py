from commun import *
from gestes_plus import emote   # seulement elle : le reste des outils ne change pas
P = Perso("glouk", 1.72)
squelette(P, bassin=.46, torse=.58, cou=.96, sommet=1.6, epaule=(.33, .0, .82), coude=(.50, .04, .66), poignet=(.60, -.03, .50), main=.16, hanche=(.20, .03, .40), genou=(.28, -.06, .27), cheville=(.27, .06, .08), pointe=.24,
    oeil=(.205, -.20, 1.375), sourcil=(.205, -.28, 1.50), machoire=((0, -.10, 1.03), (0, -.44, 1.0)), canon=(0, -.62, .20), extra_1=("tete", (0, .06, 1.42), (0, .04, 1.72)), extra_2=("tete", (.0, -.05, 1.05), (.0, -.25, .92)))
P.palettes = [dict(peau=hexa("4faa34"), peau2=hexa("2f7f2b"), ventre=hexa("f4eeb0"), tache=hexa("2f7f2b"), iris=hexa("f5a623"), blanc=hexa("fffdf0"), cil=hexa("1f4a22"), bouche=hexa("a83246"), langue=hexa("f07f92"), zinc=hexa("a9bac6"), zinc2=hexa("5f7385"), rouille=hexa("a98a72"), short=hexa("3b6fc0"), piece=hexa("f2b035"), bret=hexa("e0463c"), bouton=hexa("ffd34f"), bois=hexa("9a5a30"), bois2=hexa("5d3320"), laiton=hexa("e8b048"), bulle=hexa("9fe9ff"), palme=hexa("ff9d3b")),
    dict(peau=hexa("ff8a1f"), peau2=hexa("d44a12"), ventre=hexa("ffe9b8"), tache=hexa("231a2e"), iris=hexa("37c98b"), blanc=hexa("fffdf0"), cil=hexa("231a2e"), bouche=hexa("7a1f3d"), langue=hexa("ff8fa8"), zinc=hexa("e2434f"), zinc2=hexa("8f1f33"), rouille=hexa("ffffff"), short=hexa("2b2540"), piece=hexa("37c98b"), bret=hexa("ffffff"), bouton=hexa("ffd34f"), bois=hexa("37b3a0"), bois2=hexa("1c6a66"), laiton=hexa("ffd34f"), bulle=hexa("d5ffb0"), palme=hexa("37c98b")),
    dict(peau=hexa("5b7bf0"), peau2=hexa("3a3fb0"), ventre=hexa("e6d8ff"), tache=hexa("b46bff"), iris=hexa("ff5fa0"), blanc=hexa("ffffff"), cil=hexa("23246b"), bouche=hexa("6b1f5c"), langue=hexa("ff9ad0"), zinc=hexa("ffd05a"), zinc2=hexa("c07a22"), rouille=hexa("fff3c4"), short=hexa("6b2c86"), piece=hexa("ff7fc0"), bret=hexa("ffd05a"), bouton=hexa("ffffff"), bois=hexa("e8e0f5"), bois2=hexa("8c7ab8"), laiton=hexa("ff7fc0"), bulle=hexa("ffc4f0"), palme=hexa("ff7fc0"))]
sc = (.205, -.20, 1.375)
crane = U(.10, ell((0, -.03, 1.16), (.40, .33, .235)), ell((0, -.14, 1.10), (.385, .30, .155)), miroir(ell((.205, -.11, 1.33), (.155, .165, .155))))
fente = lambda p: np.abs(p[..., 2] - (1.055 + .22 * np.clip(np.abs(p[..., 0]) - .16, 0, 1) ** 1.3 + .02 * np.cos(p[..., 0] * 9))) - .010
tete = S(.02, crane, miroir(ell(sc, (.135, .13, .135))))
g = np.random.default_rng(3); tac = [(A(*c), r) for c, r in [((.0, .05, 1.40), .075), ((.17, .20, 1.30), .085), ((-.20, .16, 1.33), .07), ((-.05, .27, 1.18), .08), ((.32, .10, 1.16), .06), ((-.35, .05, 1.14), .055), ((.24, .30, .95), .09), ((-.16, .33, .90), .08), ((.04, .36, .70), .085), ((-.32, .20, .68), .075), ((.36, .12, .74), .07), ((.13, -.30, 1.27), .03), ((-.06, -.33, 1.25), .024), ((-.29, .26, 1.05), .06)]]
def taches(p, c, L):
    for q, r in tac: d = np.linalg.norm(p - q, axis=1) / r; c = mel(c, L["tache"], ss(1.08, .94, d)); c = mel(c, L["peau"] * .9, ss(.62, .5, d) * .75)
    return c
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["peau"], L["peau2"], ss(-.1, .3, y) * .45); c = taches(p, c, L); lv = 1.055 + .22 * np.clip(x - .16, 0, 1) ** 1.3 + .02 * np.cos(p[:, 0] * 9)
    c = mel(c, L["ventre"], ss(lv + .004, lv - .012, z) * ss(.06, -.05, y)); c = mel(c, L["bouche"], ss(.014, .006, np.abs(z - lv)) * (y < -.08) * (x < .372) * ss(.35, .75, np.abs(n[:, 2]))); c = mel(c, L["peau2"], (1 - ss(.010, .017, np.hypot(x - .045, (z - 1.215) * 1.5))) * (y < -.25))
    return mel(c, L["peau"] * A(1.15, .8, .75), (1 - ss(.02, .07, np.hypot(x - .30, z - 1.135))) * (y < -.1) * .0)
P.piece("tete", mailler(tete, (-.48, -.52, .84), (.48, .38, 1.58), 2300), "tete", p_tete)
# lèvre inférieure mobile, posée sur la fente
lev = lambda dz: courbe([face(crane, x, 1.055 + dz + .22 * max(abs(x) - .16, 0) ** 1.3 + .02 * np.cos(x * 9), -.012) for x in np.linspace(-.375, .375, 11)], [.004, .012, .017, .020, .022, .023, .022, .020, .017, .012, .004])
P.piece("levre_b", mailler(lev(-.017), (-.42, -.52, .96), (.42, .0, 1.2), 420), "machoire", lambda p, n, L: mel(L["ventre"] * A(.93, .86, .7), L["peau"], .15))
P.piece("levre_h", mailler(lev(.017), (-.42, -.52, .98), (.42, .0, 1.22), 420), "tete", lambda p, n, L: mel(L["peau"], L["peau2"], .25))
oeil(P, sc, .130, ouvert=44, penche=2, gros=.66, pup=.40, fente=1.5, paup="peau", regard=(-.10, .0), sx=.97)
# --- seau casque, de travers, anse sous le menton
RS = rot(-12, 9, 0); CS = A(.02, .14, 1.415); KS = 1.2
pr = [(0, .275), (.12, .278), (.150, .268), (.158, .25), (.205, .02), (.226, .012), (.232, -.008), (.222, -.022), (.200, -.014), (.140, .23), (0, .235)]
def p_seau(p, n, L): q = (p - CS) @ RS; a = np.arctan2(q[:, 1], q[:, 0]); c = mel(L["zinc"], L["zinc2"], ss(-.2, 1, np.sin(a * 3 + 1.2 * np.sin(q[:, 2] * 14))) * .4); c = mel(c, L["zinc2"], ss(.007, .003, np.abs(np.abs(q[:, 2] - .15) - .045)) * .75); r = bruit(q, 26, 8); c = mel(c, L["rouille"], ss(.42, .6, r + .35 * ss(.06, -.02, q[:, 2]))); return c * (1 - .45 * (np.linalg.norm(q[:, :2], axis=1) < .2 - .2 * (q[:, 2] - .02) - .006)[:, None])
P.piece("seau", tour([(a * KS, b * KS) for a, b in pr], 22, CS, RS), "extra_1", p_seau, mat=.75)
bos = CS + RS @ A(-.15, -.12, .17); P.piece("cabosse", mailler(ell(tuple(bos), (.045, .045, .05)), bos - .08, bos + .08, 80), "extra_1", p_seau, mat=.75)
P.piece2("rivet", bille(CS + A(.262, -.02, .055), (.018, .026, .026), 9, 6), "extra_1", "zinc2", mat=.8)
anse = courbe([(.29, .11, 1.43), (.415, .04, 1.26), (.415, -.05, 1.05), (.28, -.20, .925), (0, -.27, .895), (-.28, -.20, .925), (-.415, -.05, 1.05), (-.405, .04, 1.30), (-.235, .11, 1.50)], [.013] * 9)
P.piece("anse", mailler(anse, (-.5, -.36, .82), (.5, .16, 1.58), 700), "tete", "zinc2", mat=.7, occ=.7)
# --- corps rebondi
cp = corps(P, ((0, -.01, .62), (.375, .335, .285)), ((0, .02, .82), (.32, .27, .17)), bras=(.088, .076, .070), jambes=(.135, .11, .085), k=.07)
def p_corps(p, n, L): x, y, z = p[:, 0], p[:, 1], p[:, 2]; c = mel(L["peau"], L["peau2"], ss(-.1, .3, y) * .45); c = taches(p, c, L); return mel(c, L["ventre"], ss(.07, -.05, y + .5 * np.clip(np.abs(x) - .22, 0, 1)) * (np.abs(x) < .36))
P.piece("corps", mailler(cp, (-.70, -.42, .03), (.70, .42, 1.06), 1700), OS_CORPS, p_corps)
fut = coquille(cp, .024, lambda p: np.maximum(p[..., 2] - .545 - .03 * np.sin(p[..., 0] * 5), .30 + .12 * ss(.10, .03, np.abs(p[..., 0])) - p[..., 2]), .014)
def p_short(p, n, L): c = mel(L["short"], L["short"] * .68, ss(.48, .3, p[:, 2])); c = mel(c, L["short"] * 1.35, ss(.520, .526, p[:, 2] - .03 * np.sin(p[:, 0] * 5)) + ss(.335, .328, p[:, 2])); q = np.maximum(np.abs(p[:, 0] - .19), np.abs(p[:, 2] - .43)) if False else np.hypot(p[:, 0] - .19, p[:, 2] - .435); m = (p[:, 1] < 0); c = mel(c, L["piece"], ss(.066, .060, q) * m); return mel(c, L["ventre"], ss(.006, .003, np.abs(q - .052)) * m * (np.sin(np.arctan2(p[:, 2] - .435, p[:, 0] - .19) * 12) > 0))
P.piece("short", mailler(fut, (-.48, -.42, .24), (.48, .42, .62), 900), OS_CORPS, p_short)
br = [];
for s in (1, -1):
    dv = [face(cp, s * x, z, .012) for x, z in ((.215, .52), (.225, .66), (.20, .80), (.17, .90))]; der = [(s * .16, .20, .93), (s * .12, .305, .82), (s * .05, .345, .66), (-s * .10, .335, .54)]
    P.piece("bretelle", tube(dv + [(s * .165, -.02, 1.0)] + der, [.036] * 9, 8, 3, plat=.34, haut=(0, -1, .01) if False else (0, .01, 1)) if False else mailler(I(.005, gonfle(cp, .020), (lambda s: lambda p: np.abs(np.abs(p[..., 0] - s * np.where(p[..., 1] < 0, .215 - .10 * np.clip(p[..., 2] - .7, 0, 1), .16 - np.clip(.93 - p[..., 2], 0, 1) * .62)) - .0) - .033)(s)) if True else None, (-.45, -.42, .48), (.45, .42, 1.06), 480), ["torse", "bassin"], "bret", mat=.2)
    b0 = A(*face(cp, s * .213, .555, .026)); P.piece("bouton", bille(b0, (.030, .014, .030), 11, 7), ["torse", "bassin"], "bouton", mat=.85)
f, b, h = poing(P, .125, gros=1.1); P.piece2("main", mailler(f, b, h, 560), "main_{c}", lambda p, n, L: mel(L["peau"], L["palme"], ss(.10, .20, np.linalg.norm(p * A(1, 1, 1) - A(*P.J["poignet"]) * np.where(p[:, :1] < 0, A(-1, 1, 1), 1), axis=1)) * .75))
def pied_g():
    C = A(*P.J["cheville"]); f = [ell((C[0], .045, .075), (.095, .12, .075))]
    for a, L_ in ((-24, .30), (4, .35), (32, .30)): r = np.radians(a); b = (C[0] + np.sin(r) * L_, .05 - np.cos(r) * L_, .04); f += [cone((C[0], .02, .06), b, .055, .034), ell(b, (.050, .052, .040))]
    pal = I(.01, ell((C[0] + .012, -.115, .02), (.165, .19, .034)), plan((0, 0, .004), (0, 0, -1))); return I(.012, U(.03, *f, pal), plan((0, 0, .004), (0, 0, -1)))
P.piece2("pied", mailler(pied_g(), (.02, -.44, -.02), (.56, .22, .2), 620), "pied_{c}", lambda p, n, L: mel(L["peau"], L["palme"], ss(-.02, -.24, p[:, 1])))
# --- pipe à bulles : gros fourneau de bois cerclé de laiton, tuyau recourbé jusqu'à la bouche
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z)); B = A(0, -.36, .10)
fourneau = [(0, -.155), (.09, -.150), (.145, -.10), (.168, -.02), (.160, .07), (.138, .125), (.158, .145), (.160, .170), (.142, .178), (.118, .165), (.108, .09), (0, .06)]
P.piece("fourneau", tour(fourneau, 20, O + B), "arme", lambda p, n, L: (lambda q: mel(mel(mel(L["bois"], L["bois2"], ss(.1, .9, np.sin(q[:, 2] * 60 + 2.2 * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 2))) * .6), L["laiton"], ss(.122, .128, q[:, 2])), L["bois2"] * .5, (np.linalg.norm(q[:, :2], axis=1) < .118) * (q[:, 2] > .05)))(p - O - B), mat=.5)
P.piece("eau", mailler(ell(tuple(O + B + A(0, 0, .135)), (.112, .112, .035)), O + B + A(-.13, -.13, .08), O + B + A(.13, .13, .19), 130), "arme", lambda p, n, L: np.clip(L["bulle"] * 1.05, 0, 1), emi=.45, mat=.9, occ=.2)
for c, r in (((.045, -.02, .20), .062), ((-.055, .02, .185), .045), ((.0, .05, .215), .040), ((-.01, -.035, .275), .034)): P.piece("bulle", bille(O + B + A(*c), r, 12, 8), "arme", (lambda c, r: lambda p, n, L: mel(np.clip(L["bulle"] * 1.1 + .08, 0, 1), L["bulle"] * A(.55, .72, .95), ss(.2, -.8, n[:, 2] + n[:, 0] * -.4)))(c, r), emi=.35, mat=1.0, occ=.15, dens=.7)
tuyau = courbe([X(0, -.30, -.01), X(0, -.18, -.035), X(0, .0, 0), X(.03, .14, .10), X(.07, .20, .26), X(.10, .17, .36)], [.050, .042, .038, .034, .030, .026])
P.piece("tuyau", mailler(tuyau, X(-.1, -.38, -.12), X(.2, .28, .44), 520), "arme", lambda p, n, L: mel(L["bois2"], L["laiton"], ss(.02, .012, np.abs((p - O)[:, 2] - .19)) + ss(.018, .010, np.abs((p - O)[:, 1] + .20))), mat=.5)
P.piece("bec", mailler(ell(X(.105, .155, .38), (.038, .046, .022)), X(.03, .08, .33), X(.18, .24, .43), 90), "arme", "laiton", mat=.8)
P.ressorts = ["extra_1"]

an = Anim(P, dict(main_d=(-.31, -.30, .68), main_g=(.47, -.24, .58), arme=(-4, 0, 26), prise=0, torse=(3, 0, -5), tete=(-10, 0, 5), pied_g=(.02, -.02, 0, 0, 20), pied_d=(-.02, .03, 0, 0, 22)), prise_g=O + A(0, -.33, -.07), coude=(.9, .35, -.5), genou=(.65, -1, 0))
# elle avance par bonds, les deux pattes ensemble
an.course(T=.50, foulee=.62, appui=.36, haut=.24, rebond=.12, penche=14, bond=True, bassin=.0, buste=16, tangue=10, plus={"*etire": lambda t: A(1 + .075 * np.cos(PI2 * (t / .5 - .18) + np.pi + .7)), "extra_1": onde((13, 0, 3), .5, .35), "pied_g": A(.0, 0, 0, 0, 10), "pied_d": A(0, 0, 0, 0, 10)})
an.clip("tir", .52, {"tete": cles((0, (4, 0, 0)), (.05, (15, 0, -3)), (.16, (9, 0, -2)), (.52, (0, 0, 0))), "torse": cles((0, (-7, 0, 0)), (.05, (11, 0, 6)), (.2, (6, 0, 4)), (.52, (0, 0, 0))), "main_d": cles((0, (.02, .05, .10)), (.05, (.10, -.05, .17)), (.22, (.08, -.03, .13)), (.52, (0, 0, 0))), "arme": som(cles((0, (-6, 0, -14)), (.05, (-26, 0, -26)), (.24, (-20, 0, -24)), (.52, (0, 0, 0))), ressort(.06, (-16, 0, 0), 5, 8)), "paupiere": cles((0, (.2, .2)), (.05, (.72, .72)), (.25, (.3, .3)), (.52, (0, 0))), "machoire": cles((0, 0), (.05, 9), (.2, 3), (.52, 0)), "*etire": cles((0, .95), (.06, 1.05), (.18, .98), (.52, 1)), "extra_1": ressort(.06, (-16, 0, 4), 4, 6)})
saut = {"pied_g": A(.08, .30, .10, 66, 16), "pied_d": A(-.08, .34, .12, 66, 16), "bassin": A(0, 0, .02, 16, 0, 0), "torse": A(-6, 0, 0), "tete": A(-12, 0, 0), "main_g": A(.14, -.02, .16), "main_d": A(-.10, .0, .12), "prise": A(-1), "machoire": A(12), "extra_1": A(-10, 0, 0)}
an.clip("super", .34, {k: cles((0, v * 0), (.15, v * (-.05 if k in ("bassin",) else .0)), (.26, v), (.34, v)) for k, v in saut.items()} | {"bassin": cles((0, (0,) * 6), (.14, (0, .03, -.20, 14, 0, 0)), (.24, (0, 0, .06, 16, 0, 0)), (.34, saut["bassin"])), "*etire": cles((0, 1), (.13, .78), (.24, 1.24), (.34, 1.12))})
an.clip("super_boucle", .6, {k: (lambda v: lambda t: v)(v) for k, v in saut.items()} | {"*etire": lambda t: A(1.08 + .02 * np.sin(PI2 * t / .6)), "pied_g": lambda t: saut["pied_g"] + A(0, .05 * np.sin(PI2 * t / .6), 0, 0, 0), "pied_d": lambda t: saut["pied_d"] - A(0, .05 * np.sin(PI2 * t / .6), 0, 0, 0)}, True)
an.clip("super_fin", .46, {k: cles((0, v), (.06, v * .1), (.46, v * 0)) for k, v in saut.items() if k != "bassin"} | {"bassin": cles((0, (0, 0, .02, 16, 0, 0)), (.08, (0, .02, -.19, 18, 0, 0)), (.24, (0, 0, .03, -4, 0, 0)), (.46, (0,) * 6)), "*etire": cles((0, 1.1), (.07, .68), (.19, 1.12), (.32, .96), (.46, 1))})
# Émote : flexions rebondies de grenouille, les bras en vague, un saut au dernier temps
def geste_emote():   # noms locaux : rien de la peinture n'est masqué
    TE = 2.0; tb = .5; ff = lambda t, d=0.0: .5 - .5 * np.cos(PI2 * (t / tb - d)); co = lambda t, d=0.0: np.sin(PI2 * (t / (2 * tb) - d)); vo = lambda t: float(np.sin(np.pi * np.clip((t - 1.58) / .34, 0, 1)))
    emote(an, TE, {"bassin": lambda t: A(.05 * co(t), 0, -.13 * ff(t) + .17 * vo(t), 6 * ff(t), 7 * co(t), 8 * co(t, .05)), "torse": lambda t: A(5 * ff(t, .1) - 6 * vo(t), -7 * co(t, .06), -6 * co(t, .1)), "tete": lambda t: A(-6 * ff(t, .12) + 4 - 6 * vo(t), 9 * co(t, .12), 0), "pied_g": lambda t: A(.05, 0, .19 * vo(t), 40 * vo(t), 12), "pied_d": lambda t: A(-.05, 0, .19 * vo(t), 40 * vo(t), 12),
        "prise": A(-1), "=main_g": lambda t: A(.62 + .05 * co(t, .2), -.14, .84 + .20 * co(t, .12) + .12 * vo(t)), "=main_d": lambda t: A(-.58 + .05 * co(t, .2), -.20, .80 - .17 * co(t, .12) + .12 * vo(t)), "poing_g": lambda t: A(0, -30 * co(t, .28), 0), "=arme": lambda t: A(-34 - 14 * co(t, .2) - 14 * vo(t), 0, -10), "extra_1": lambda t: A(-15 * ff(t, .25) + 6, 0, 14 * co(t, .2)), "extra_2": lambda t: A(-14 * ff(t, .1), 0, 0),
        "paupiere": lambda t: A(.30, .30) * ff(t, .1) + A(.9, .9) * vo(t), "sourcil": lambda t: A(.010 + .010 * vo(t), -5, 0), "machoire": lambda t: A(3 + 6 * ff(t, .1) + 14 * vo(t)), "*etire": lambda t: A(1.02 - .08 * ff(t, .03) + .09 * vo(t))})
geste_emote()
gestes_base(an, 1.15, attente=2.8, leve=(-.44, -.16, 1.18), joie=1.3, plus={"attente": {"*etire": lambda t: A(1 + .018 * np.sin(PI2 * t / 1.4))}, "menu": {"machoire": cles((0, 0), (1.5, 0), (1.62, 14), (2.0, 12), (2.2, 0), (4.2, 0)), "*etire": lambda t: A(1 + .018 * np.sin(PI2 * t / 1.4)), "extra_1": ressort(1.6, (-14, 0, 6), 4, 5)}})
if __name__ == "__main__": livrer(P, an)
