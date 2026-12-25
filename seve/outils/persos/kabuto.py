"""Kabuto, scarabée rhinocéros samouraï : corne immense, armure laquée, élytres dans le dos et en plastron, nodachi au fourreau (iaido)."""
from atelier_d import *
FIN[0] = .50
P = Legende("kabuto", 1.90); Legende.reflet = .5
RM = .106; u_ = norm(A(.11, -.12, -.16)); a_ = norm(A(0, -1, 0) - u_ * -u_[1]); l_ = np.cross(u_, a_); PM = A(.47, -.06, .54); PA = (PM + u_ * RM * .75 + a_ * RM * .80) * A(-1, 1, 1)
squelette(P, bassin=.50, torse=.62, cou=.95, sommet=1.50, epaule=(.21, .0, .90), coude=(.36, .06, .70), poignet=tuple(PM), main=.155, hanche=(.115, .01, .47), genou=(.145, -.06, .285), cheville=(.155, .035, .105), pointe=.215,
    oeil=(.100, -.170, 1.185), sourcil=(.10, -.25, 1.28), oreille=((.170, -.165, 1.255), (.40, -.30, 1.46)), machoire=((0, -.06, 1.075), (0, -.24, 1.01)), arme=tuple(PA), canon=(0, -.95, .11))
B = P.p_arme
# nodachi : la lame suit y = -s ; au fourreau, elle part vers l'arrière gauche et remonte du bout
CB = lambda s: .16 * np.sign(s) * (s / 1.15) ** 2 * (np.asarray(s) > 0); DS = norm(A(.30, .90, -.27)); S0 = A(.205, -.219, .705); RS = vers((0, -1, 0), DS, (0, 0, 1), (.10, 0, 1)); FOU = lambda s, x=0., z=0.: RS @ A(x, -s, float(CB(s)) + z) + S0
P.ose("extra_1", tuple(FOU(.17)), tuple(FOU(.55)), "torse")
P.ose2("aile", (.055, .165, 1.000), (.13, .26, .50), "torse"); P.ose2("aile_bas", (.05, .150, .985), (.10, .19, .60), "torse"); P.ose2("aile_bout", (.10, .19, .60), (.13, .20, .22), "aile_bas")
P.palettes = [
    dict(laq=hexa("2a1518"), laq2=hexa("0d070c"), laq3=hexa("6e2a26"), rouge=hexa("e8361e"), rouge2=hexa("8e1414"), or_=hexa("ffc845"), or2=hexa("a8641a"), peau=hexa("8a4a2c"), peau2=hexa("4a2218"), crin=hexa("ff9a3c"), crin2=hexa("b8481a"), iris=hexa("ffb21e"), blanc=hexa("fff8ec"), cil=hexa("14080c"), tissu=hexa("3a2f5c"), tissu2=hexa("1c1634"), lame=hexa("eef4fa"), lame2=hexa("8a9ab4"), lum=hexa("ff7a1e"), lum2=hexa("ffe08a"), memb=hexa("ffb45a"), memb2=hexa("c8541c"), gorge=hexa("4a0a10"), dent=hexa("ffe9b0"), tabi=hexa("f4ead8"), corde=hexa("d8b070"), motif=0),
    dict(laq=hexa("f4f7fb"), laq2=hexa("bccde4"), laq3=hexa("ffffff"), rouge=hexa("2a55c8"), rouge2=hexa("142a78"), or_=hexa("ffd056"), or2=hexa("b87a1c"), peau=hexa("6f8fc4"), peau2=hexa("31508e"), crin=hexa("fffdf4"), crin2=hexa("b4c4dc"), iris=hexa("3a86ff"), blanc=hexa("ffffff"), cil=hexa("101c44"), tissu=hexa("2448a8"), tissu2=hexa("12256a"), lame=hexa("fff4d0"), lame2=hexa("c8a860"), lum=hexa("ffc22e"), lum2=hexa("fff0a8"), memb=hexa("cfe6ff"), memb2=hexa("5a8ae0"), gorge=hexa("162058"), dent=hexa("ffe08a"), tabi=hexa("ffffff"), corde=hexa("ffd056"), motif=1),
    dict(laq=hexa("12a05a"), laq2=hexa("0a3a5c"), laq3=hexa("9cff6a"), rouge=hexa("c81e9a"), rouge2=hexa("5a0f6e"), or_=hexa("ff9a5e"), or2=hexa("a83a4a"), peau=hexa("5a3a8c"), peau2=hexa("2a1a52"), crin=hexa("ff6ac8"), crin2=hexa("9a2a9a"), iris=hexa("8aff3a"), blanc=hexa("f8fff4"), cil=hexa("120a2c"), tissu=hexa("4a1a78"), tissu2=hexa("220a44"), lame=hexa("e0fff4"), lame2=hexa("5ac8b0"), lum=hexa("4affc0"), lum2=hexa("e0ffe8"), memb=hexa("9affe0"), memb2=hexa("7a4ae0"), gorge=hexa("2a0a3c"), dent=hexa("e8ffd0"), tabi=hexa("d8c8ff"), corde=hexa("ff9a5e"), motif=2)]
SYM = lambda p: p * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)
GR = semis((-1.3, -1.3, -.1), (1.3, 1.6, 2.2), .185, 4)
def fente(p): return craquelures(p + .012 * np.stack([np.sin(p[:, 1] * 41), np.sin(p[:, 2] * 37), np.sin(p[:, 0] * 43)], 1), GR, .0105)
def laque(p, n, L, k=0., u=None, v=None):
    """La laque de chaque habillage : jais poudré d'or, porcelaine fêlée réparée à l'or, carapace irisée."""
    h = ss(-.7, .9, n[:, 2])
    if L["motif"] == 0:
        c = mel(L["laq2"], L["laq"], h * .8); c = mel(c, L["laq3"], ss(.35, 1., h) * .55 + k * .3); nu = bruit(p, 9., 3) * .5 + bruit(p, 23., 5) * .3; gr = bruit(p, 210., 9); return mel(c, L["or_"], ss(.30, .62, nu) * ss(.15, .7, gr) * .55)
    if L["motif"] == 1:
        c = mel(L["laq2"], L["laq"], h); c = mel(c, L["laq3"], ss(.5, 1., h) * .6)
        if u is None: u, v = np.arctan2(p[:, 0], -p[:, 1] + .02) * 3.2, p[:, 2] * 9.
        c = mel(c, L["rouge"], damas(u, v) * .82); f, co, b = fente(p); c = mel(c, L["or2"], b * .35); return mel(mel(c, L["or_"], f), L["lum2"], co)
    t = .5 + .5 * np.sin(p[:, 2] * 7.5 + n[:, 0] * np.sign(p[:, 0]) * 2.2 + n[:, 2] * 2.4 + bruit(p, 6., 2) * .5 + k); c = mel(L["laq"], L["laq2"], ss(.55, .05, t)); c = mel(c, L["laq3"], ss(.62, .95, t) * .85); c = mel(c, L["rouge"], ss(.10, .0, t) * .55); return mel(c, L["or_"], ss(.45, .9, -n[:, 2]) * .45)
def lum_l(p, L): return fente(p)[0] * .85 if L["motif"] == 1 else 0. * p[:, 0]
dor = lambda n, L: mel(L["or_"], L["or2"], ss(.45, -.6, n[:, 2]) * .75)
def lacets(u, v, n, L, c, haut=3, larg=9.):
    """Lamelles cousues : bord doré, rangées de lacets croisés."""
    w = v * haut; f = w % 1.0; c = mel(c, L["laq2"] * .7, ss(.10, .0, f) * .8); c = mel(c, dor(n, L), ss(.80, .86, f)); x = np.abs(((u * larg) % 1) - .5); la = ss(.32, .24, x) * ss(.10, .18, f) * ss(.74, .66, f) * (.75 + .25 * np.sin(f * 40)); return mel(c, mel(L["rouge"], L["rouge2"], ss(.15, .30, x) * .7 + ss(.5, .1, f) * .3), la)
# ---------------------------------------------------------------- tête
sc = (.100, -.170, 1.185); crane = U(.05, ell((0, -.005, 1.190), (.222, .212, .200)), ell((0, -.055, 1.070), (.165, .160, .115)), ell((0, .02, .99), (.12, .115, .09)))
tete = S(.014, crane, miroir(ell(sc, (.090, .094, .098))))
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["peau"], L["peau2"], ss(.3, -.7, n[:, 2]) * .7 + ss(.12, .24, y) * .4); r = np.hypot((x - .10), z - 1.185); c = mel(c, L["peau2"] * .75, ss(.135, .095, r) * .75); c = mel(c, np.clip(L["peau"] * 1.35 + .05, 0, 1), ss(.05, .02, np.hypot(x * 1.2, z - 1.16)) * .6)
    return mel(c, L["gorge"], (y < -.10) * ss(1.066, 1.058, z) * ss(1.00, 1.01, z) * ss(.135, .12, x))
P.piece("tete", mailler(tete, (-.32, -.32, .86), (.32, .30, 1.44), 1150), "tete", p_tete, mat=.6)
oeil(P, sc, .091, ouvert=30, penche=24, gros=.70, pup=.36, paup="peau", regard=(-.06, .02), sx=.95, tris=110, sous=False)
P.piece2("sourcil", colle(*[feuille(A(.022 + .036 * i, -.285 + .010 * i, 1.243 + .017 * i), (.75 + .10 * i, -.22, .42 + .16 * i), (0, -1, .25), .155 - .010 * i, .62, plie=.25, pas=.42, ep=.13) for i in range(4)]), "sourcil_{c}", lambda p, n, L, q: mel(mel(L["crin"], L["crin2"], ss(.9, .1, q[:, 1]) * .8), L["crin2"], ss(.3, .9, np.sin(q[:, 0] * 60)) * .4), mat=.2, occ=.5)
# demi-masque : lèvre d'or, crocs, mâchoire qui s'ouvre
levre = lambda p: 1.062 - .055 * np.clip(np.abs(p[..., 0]) - .02, 0, 1) ** 1.0 + .010 * np.cos(np.clip(np.abs(p[..., 0]) * 24, 0, np.pi))
cm = U(.03, gonfle(crane, .020), ell((0, -.225, 1.105), (.045, .040, .034)))
cm = S(.01, cm, gonfle(crane, -.030))
def taille(f, k, *r):
    for x in r: f = I(k, f, x)
    return f
mh = (lambda p: p[..., 2] - (1.128 - .30 * np.clip(np.sqrt(p[..., 0] ** 2 + .0004) - .03, 0, 1)), lambda p: levre(p) - p[..., 2], lambda p: p[..., 1] + .02 - .5 * np.clip(1.10 - p[..., 2], 0, 1))
mb = (lambda p: p[..., 2] - levre(p) + .007, lambda p: .975 - p[..., 2], lambda p: p[..., 1])
def p_men(p, n, L):
    c = mel(L["rouge"], L["rouge2"], ss(.5, -.8, n[:, 2]) * .85); z = p[:, 2]; x = np.abs(p[:, 0]); c = mel(c, dor(n, L), ss(.016, .009, np.abs(z - levre(p)))); ri = ss(.004, .0022, np.abs(np.hypot(x - .02, z - 1.13) - .075)) + ss(.004, .0022, np.abs(np.hypot(x - .02, z - 1.13) - .10)); return mel(c, L["rouge2"] * .6, np.clip(ri, 0, 1) * (z > 1.05))
P.piece("menpo", mailler(taille(cm, .008, *mh), (-.24, -.32, .95), (.24, .08, 1.17), 520), "tete", p_men, mat=.95)
P.piece("mentonniere", mailler(taille(S(.01, gonfle(crane, .024), gonfle(crane, -.02)), .014, mb[0], mb[2]), (-.24, -.32, .92), (.24, .08, 1.09), 380), "machoire", p_men, mat=.95)
P.piece2("croc", tube([(.058, -.222, 1.075), (.062, -.234, 1.045), (.056, -.236, 1.012)], [.015, .012, .002], 5, 2), "tete", "dent", mat=.8)
P.piece2("croc_bas", tube([(.088, -.200, 1.018), (.094, -.216, 1.055), (.090, -.216, 1.088)], [.015, .012, .002], 5, 2), "machoire", "dent", mat=.8)
P.piece2("moustache", colle(*[feuille(A(.022 + .012 * i, -.252 + .004 * i, 1.092 - .006 * i), d, (0, -1, .3), l, .50, plie=.2, courbe_=-.25, pas=.36, ep=.12) for i, (d, l) in enumerate((((1, -.18, .10), .20), ((1, -.10, -.35), .19), ((.75, -.08, -.8), .14)))]), "tete", lambda p, n, L, q: mel(mel(L["crin"], L["crin2"], ss(.7, .0, q[:, 1]) * .8), L["crin2"], ss(.3, .9, np.sin(q[:, 0] * 60)) * .35), mat=.2, occ=.5)
# casque : bol nervuré, visière, couvre-nuque à trois lames, oreillettes à blason
HA = lambda p: np.arctan2(p[:, 0], -p[:, 1])
bol = I(.012, U(.02, ell((0, .005, 1.255), (.262, .262, .222)), tore((0, .005, 1.292), .240, .020, (0, -.12, 1))), lambda p: 1.292 - .30 * np.clip(p[..., 1] + .06, 0, .32) - p[..., 2])
def p_bol(p, n, L):
    a = HA(p); r = np.hypot(p[:, 0], p[:, 1]); c = laque(p, n, L, u=a * 2.6, v=p[:, 2] * 8); f = np.abs((a / PI2 * 14 + .5) % 1 - .5); c = mel(c, dor(n, L), ss(.075, .045, f * np.clip(r / .2, .3, 1.3)) * ss(.05, .08, r)); c = mel(c, dor(n, L), np.maximum(ss(1.322, 1.312, p[:, 2] + .30 * np.clip(p[:, 1] + .06, 0, .32)), ss(.062, .055, r) * (p[:, 2] > 1.4)))
    d = np.hypot(((a / PI2 * 14) % 1 - .5) * r * .45, (p[:, 2] - 1.375)); return mel(c, L["or_"], ss(.013, .009, d))
P.piece("casque", mailler(bol, (-.32, -.32, 1.16), (.32, .34, 1.52), 1000), "tete", p_bol, mat=1.0, lumi=lambda p, n, L: lum_l(p, L))
VI = contour_lisse([(-1, 0, 0), (-.72, .62), (-.35, .92), (0, 1.12, 0), (.35, .92), (.72, .62), (1, 0, 0), (.5, -.12), (0, -.15), (-.5, -.12)], 3)
P.piece("visiere", voile(VI, lambda q: np.stack([np.sin(q[:, 0] * 1.10) * (.250 + .062 * q[:, 1]), .005 - np.cos(q[:, 0] * 1.10) * (.250 + .075 * q[:, 1]), 1.312 - .004 * q[:, 1]], 1), ep=.012, bord=.2, pas=.30), "tete", lambda p, n, L, q: mel(mel(L["rouge"], L["rouge2"], ss(.5, -.5, n[:, 2]) * .7), dor(n, L), ss(.16, .09, q[:, 2])), mat=1.0)
RECT = contour_lisse([(-1, 0, 0), (1, 0, 0), (1.04, .5), (.97, 1.0, 0), (.5, 1.03), (0, 1.045), (-.5, 1.03), (-.97, 1.0, 0), (-1.04, .5)], 3)
def nuque(q): a = q[:, 0] * 2.18; v = q[:, 1]; e = .016 * ((v * 3) % 1); r = .258 + .150 * v + e; return np.stack([np.sin(a) * r, .005 + np.cos(a) * r * .98, 1.262 - .190 * v ** 1.15 - .05 * np.cos(a) * (.35 + .65 * v)], 1)
P.piece("couvre_nuque", voile(RECT, nuque, ep=.012, bord=.06, pas=.145, pas_bord=.12), "tete", lambda p, n, L, q: np.where((q[:, 3] < .5)[:, None], L["rouge2"] * .8, 1) * np.where((q[:, 3] < .5)[:, None], 1, lacets(q[:, 0], q[:, 1] * .97, n, L, laque(p, n, L, u=q[:, 0] * 6, v=q[:, 1] * 3), 3, 12.)), mat=.9)
DIS = contour_lisse([(np.sin(a), np.cos(a)) for a in np.linspace(0, PI2, 10, endpoint=False)], 2)
def plaque(c, nn, rx, rz, e=.014, ha=(0, 0, 1), C=DIS, pas=.42, bombe=.12):
    nn = norm(A(*nn)); w = norm(np.cross(A(*ha), nn)); h = np.cross(nn, w); return voile(C, lambda q: A(*c) + w * q[:, :1] * rx + h * q[:, 1:2] * rz - nn * bombe * rx * (q[:, :1] ** 2 + q[:, 1:2] ** 2), ep=e, bord=.35, pas=pas)
def mon(q):   # blason : la corne fourchue dans un cercle
    x, y = q[:, 0], q[:, 1]; return np.minimum(trait(np.abs(x), y, (0, -.55, 0, .12), (0, .12, .34, .45), (.34, .45, .22, .62), (.34, .45, .54, .52)), np.abs(np.hypot(x, y) - .78) * 1.2)
P.piece2("oreillette", plaque((.292, -.185, 1.215), (.45, -1, .10), .082, .092), "tete", lambda p, n, L, q: mel(mel(laque(p, n, L), dor(n, L), ss(.16, .10, q[:, 2])), L["or_"], ss(.10, .065, mon(q)) * (q[:, 3] < 2)), mat=1.0)
# la corne : départ au front, montée vers l'avant, double fourche ; petite corne arrière penchée au-dessus du casque
CO = U(.022, courbe([(0, -.195, 1.360), (0, -.330, 1.395), (0, -.485, 1.480), (0, -.605, 1.620), (0, -.655, 1.780)], [.082, .066, .054, .047, .042], ((1, 0, 0), .92)), miroir(courbe([(0, -.650, 1.745), (.060, -.672, 1.835), (.150, -.690, 1.905), (.215, -.670, 1.985)], [.040, .036, .030, .006])), miroir(courbe([(.120, -.684, 1.885), (.200, -.725, 1.910), (.270, -.760, 1.965)], [.028, .024, .005])))
CO2 = U(.018, courbe([(0, .130, 1.420), (0, .085, 1.545), (0, -.040, 1.625), (0, -.150, 1.640)], [.062, .046, .036, .028], ((1, 0, 0), .9)), miroir(courbe([(0, -.130, 1.640), (.050, -.190, 1.655), (.085, -.250, 1.695)], [.027, .023, .004])))
def lon_c(p): return ss(.20, .72, -p[:, 1]) * .5 + ss(1.45, 1.95, p[:, 2]) * .5
def p_corne(p, n, L):
    t = lon_c(p); c = laque(p, n, L, k=t); x = np.abs(p[:, 0]); s = -p[:, 1] * .8 + p[:, 2]; c = mel(c, L["laq2"], ss(.6, .95, np.sin(s * 88)) * (t < .55) * .5); c = mel(c, mel(L["rouge"], L["or_"], ss(.62, .95, t)), ss(.50, .74, t)); return mel(c, mel(L["lum"], L["lum2"], t), vei_c(p, n) * .95)
def vei_c(p, n): t = lon_c(p); z = .010 + .010 * np.sin((p[:, 2] - p[:, 1]) * 26); return ss(.0085, .0045, np.abs(np.abs(p[:, 0]) - z * (p[:, 2] < 1.80) - (p[:, 2] >= 1.80) * 9)) * (n[:, 2] - n[:, 1] * .4 > .05) * ss(.02, .10, t) * ss(1.80, 1.76, p[:, 2])
c0 = A(0, -.215, 1.350); ZC = lambda p: c0 + (p - c0) / 1.34
P.piece("corne", mailler(lambda p: CO(ZC(p)) * 1.34, (-.44, -1.05, 1.18), (.44, -.02, 2.28), 1300), "tete", lambda p, n, L: p_corne(ZC(p), n, L), lumi=lambda p, n, L: (lambda p: np.maximum(np.maximum(vei_c(p, n), ss(.86, 1.0, lon_c(p)) * .45), lum_l(p, L) * (lon_c(p) < .5)))(ZC(p)), mat=1.0)
P.piece("corne_arriere", mailler(CO2, (-.14, -.30, 1.34), (.14, .24, 1.74), 420), "tete", lambda p, n, L: mel(laque(p, n, L), L["or_"], ss(-.10, -.20, p[:, 1]) * .9), mat=1.0, lumi=lambda p, n, L: lum_l(p, L) * (p[:, 1] > -.1))
P.piece("base_corne", mailler(I(.008, gonfle(U(.02, ell((0, .005, 1.255), (.262, .262, .222))), .022), lambda p: np.hypot(p[..., 0], (p[..., 2] - 1.372) * .9) - .100 + (p[..., 1] > 0) * 9), (-.14, -.34, 1.24), (.14, -.10, 1.50), 260), "tete", lambda p, n, L: dor(n, L), mat=1.0)
# antennes à massue feuilletée
P.piece2("antenne", colle(tube([(.170, -.165, 1.250), (.255, -.205, 1.300), (.330, -.250, 1.385)], [.017, .012, .011], 6, 3), *[feuille((.325, -.247, 1.375), d, (0, -1, .4), .125, .75, plie=.05, courbe_=.05, pas=.42, ep=.12) for d in ((.35, -.35, 1), (.75, -.35, .75), (1.0, -.30, .30))]), "oreille_{c}", lambda p, n, L, q: mel(L["laq2"], L["rouge"], ss(.1, .7, q[:, 1])), mat=.7)
# ---------------------------------------------------------------- corps
cp = corps(P, ((0, .01, .62), (.180, .150, .150)), ((0, .0, .83), (.205, .155, .150)), bras=(.074, .064, .054), jambes=(.110, .078, .058), k=.05, plus=(cone((0, .0, .92), (0, .0, 1.02), .11, .10), miroir(ell((.128, -.012, .405), (.128, .128, .125)))))
def rdo(p): x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; return np.maximum.reduce([.668 - z, z - (.975 - .75 * np.clip(.075 - x, 0, 1) * (y < 0)), x - .172 - .35 * np.clip(.86 - z, -.05, .2)])
def p_corps(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["tissu"], L["tissu2"], ss(.4, -.7, n[:, 2]) * .7); br = x > .23; u, v = np.where(br, y * 11, np.arctan2(p[:, 0] - .13 * np.sign(p[:, 0]), -y) * 1.6), z * 10.5; d = damas(u, v); c = mel(c, L["or_"] if L["motif"] != 1 else L["blanc"], d * .60); pl = ss(.5, 1., np.sin(np.arctan2(x - .13, -y) * 9)) * (z < .52); c = mel(c, L["tissu2"] * .6, pl * .5); return mel(c, L["peau2"], ss(.96, .98, z) * (x < .15))
P.piece("corps", mailler(rentre(cp, rdo, .016), (-.60, -.26, .06), (.60, .26, 1.10), 1350), OS_CORPS, p_corps, mat=.25)
# plastron : deux élytres jointes sur la poitrine, sillons ponctués, blason
do = gonfle(U(.012, miroir(ell((.088, -.012, .835), (.122, .165, .185))), ell((0, .02, .83), (.19, .150, .17))), .008)
ro = lambda p: np.maximum.reduce([.672 - .03 * ss(.10, .0, np.abs(p[..., 0])) * (p[..., 1] < 0) - p[..., 2], p[..., 2] - (.985 - .55 * np.clip(.085 - np.abs(p[..., 0]), 0, 1) * (p[..., 1] < 0)), np.abs(p[..., 0]) - .196])
def p_do(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = laque(p, n, L, u=np.arctan2(p[:, 0], -y) * 3, v=z * 8.5); si = np.min([np.abs(x - k * (1 - 1.1 * (z - .80) ** 2 * 6)) for k in (.052, .098, .142)], 0); c = mel(c, L["laq2"] * .5, ss(.006, .003, si) * (y < 0) * .8); c = mel(c, L["or_"], ss(.006, .004, np.hypot(si, ((z * 28) % 1 - .5) / 28)) * (y < 0)); c = mel(c, L["lum"], ss(.0075, .004, x) * (y < 0) * (z < .90)); return mel(c, dor(n, L), ss(.014, .009, np.abs(ro(p) + .006)))
P.piece("plastron", mailler(I(.010, do, ro), (-.26, -.24, .62), (.26, .24, 1.03), 900), "torse", p_do, mat=1.0, lumi=lambda p, n, L: np.maximum(ss(.0075, .004, np.abs(p[:, 0])) * (p[:, 1] < 0) * (p[:, 2] < .90) * .9, lum_l(p, L)))
bm = sur(do, 0, .905, .010); P.piece("blason", plaque(bm, (0, -1, .32), .062, .062, .014), "torse", lambda p, n, L, q: mel(mel(L["rouge2"], L["lum"], ss(.12, .07, mon(q))), dor(n, L), ss(.70, .76, np.hypot(q[:, 0], q[:, 1]))), lumi=lambda p, n, L, q: ss(.12, .07, mon(q)) * (np.hypot(q[:, 0], q[:, 1]) < .7) * .9, mat=1.0)
# crin roux du col (le duvet du scarabée)
cl = []
for i in range(13): a = PI2 * (i + .5) / 13; w = A(np.sin(a), -np.cos(a), 0); cl.append(feuille(A(np.sin(a) * .100, -np.cos(a) * .095, .985), w + A(0, 0, -.15 - .35 * (i % 2)), w * .3 + A(0, 0, 1), .118 + .02 * (i % 2), .85, pas=.42, courbe_=.30, plie=.12, ep=.10))
P.piece("crin", colle(*cl), "torse", lambda p, n, L, q: mel(mel(L["crin2"] * .55, L["crin2"], ss(.1, .9, q[:, 1])), L["crin"], ss(.3, .9, np.sin(q[:, 0] * 50)) * .35), mat=.15)
# obi, corde tressée, noeud
def bande(f, c, z0, z1, e, n=22, rond=.35):
    """Ceinture posée sur la forme f : anneau bombé de n secteurs autour de c."""
    a = np.linspace(0, PI2, n, endpoint=False); D = np.stack([np.sin(a), -np.cos(a), 0 * a], 1); V = []
    for z, k in ((z0, -.012), (z0 + (z1 - z0) * .12, e * .85), ((z0 + z1) / 2, e), (z1 - (z1 - z0) * .12, e * .85), (z1, -.012)): c_ = A(c[0], c[1], z); V.append(c_ + D * (rayon(f, c_, D, .32) + k)[:, None])
    V = np.vstack(V); F = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + j) for i in range(4) for j in range(n)] + [(i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(4) for j in range(n)]; F = np.array(F); N = normales(V, F)
    if (N[2 * n:3 * n] * D).sum() < 0: F = F[:, ::-1]; N = -N
    return V, F, N
P.piece("obi", bande(cp, (0, .01), .608, .692, .028), "bassin", lambda p, n, L: (lambda a: mel(mel(L["rouge"], L["rouge2"], ss(.4, -.6, n[:, 2]) * .7), L["or_"], np.maximum(damas(a * 3.0, p[:, 2] * 13 + .2) * .75, ss(.030, .035, np.abs(p[:, 2] - .650)))))(HA(p)), mat=.4)
P.piece("corde_obi", mailler(U(.010, coquille(cp, .045, lambda p: np.abs(p[..., 2] - .652) - .016, .012), miroir(ell((.030, -.200, .652), (.036, .026, .030)))), (-.28, -.27, .60), (.28, .26, .71), 330), "bassin", lambda p, n, L: mel(L["corde"], L["or2"], ss(.2, .9, np.sin(HA(p) * 34 + p[:, 2] * 170)) * .65), mat=.3)
P.piece2("pompon", colle(tube([(.020, -.215, .645), (.040, -.235, .590), (.050, -.245, .545)], [.012, .012, .012], 5, 2), tour([(.004, .030), (.020, .022), (.022, .0), (.034, -.070), (.004, -.074)], 7, (.052, -.247, .530))), (["bassin", "cuisse_{c}"], .12), lambda p, n, L, q: mel(mel(L["corde"], L["rouge"], ss(.535, .528, p[:, 2])), L["rouge2"], ss(.2, .9, np.sin(p[:, 0] * 420)) * ss(.535, .528, p[:, 2]) * .5), mat=.2)
# jupe de plaques
def p_jup(p, n, L, q): return np.where((q[:, 3] < .5)[:, None], lacets(q[:, 0] * .5, q[:, 1] * .97, n, L, laque(p, n, L, u=q[:, 0] * 1.4 + 9 * np.round(p[:, 0] * 5), v=q[:, 1] * 2.4), 3, 5.), L["rouge2"] * .8)
for a, w, h, os_ in ((24, .44, .215, "g"), (-24, .44, .215, "d"), (76, .42, .225, "g"), (-76, .42, .225, "d"), (128, .42, .23, "g"), (-128, .42, .23, "d"), (180, .44, .22, None)):
    a = np.radians(a); f = lambda q, a=a, w=w, h=h: (lambda b, r: np.stack([np.sin(b) * r, .01 - np.cos(b) * r * .86, .660 - h * q[:, 1]], 1))(a + q[:, 0] * w * (1 - .10 * q[:, 1]), .212 + .125 * q[:, 1] ** .85 + .012 * ((q[:, 1] * 3) % 1))
    P.piece("jupe", voile(RECT, f, ep=.011, bord=.08, pas=.36, pas_bord=.42), (lambda o: (lambda V: (lambda k: [("bassin", 1 - k * .62), (f"cuisse_{o}", k * .62)])(ss(.66, .48, V[:, 2]))))(os_) if os_ else "bassin", p_jup, mat=.9)
# épaulières carrées, larges, bien visibles d'en haut
so = A(.205, .0, 1.010); sd = norm(A(.80, .0, -.72)); sn = norm(A(.72, 0, .80))
P.piece2("epauliere", voile(RECT, lambda q: so + A(0, 1, 0) * q[:, :1] * (.140 + .012 * q[:, 1:2]) + sd * q[:, 1:2] * .275 + sn * (.050 - .055 * q[:, :1] ** 2 + .030 * np.sin(q[:, 1:2] * np.pi) + .014 * ((q[:, 1:2] * 4) % 1)), ep=.013, bord=.07, pas=.215, pas_bord=.20), lambda V: (lambda k: [("torse", 1 - k), ("bras_{c}", k)])(.30 + .45 * ss(.22, .36, V[:, 0])), lambda p, n, L, q: np.where((q[:, 3] < .5)[:, None], lacets(q[:, 0] * .5, q[:, 1] * .98, n, L, laque(p, n, L, u=q[:, 0] * 1.6, v=q[:, 1] * 3), 4, 7.), L["rouge2"] * .8), mat=.95)
# ---------------------------------------------------------------- bras, mains, jambes, pieds
M = PM
def ax(p): return (SYM(p) - M) @ u_
def p_brac(p, n, L): s = ax(p); c = laque(p, n, L, u=s * 14, v=np.arctan2(p[:, 1], p[:, 2] - .6) * 1.5); c = mel(c, L["laq2"] * .6, ss(.45, .9, np.cos(s * 95)) * .7); return mel(c, dor(n, L), np.maximum(ligne(np.abs(s + .085) - .072, .010), ss(.8, .92, np.cos(s * 95 + np.pi)) * .8))
cb = cone(tuple(M - u_ * .22), tuple(M + u_ * .05), .074, .096)
P.piece2("brassard", mailler(taille(S(.008, cb, lambda p: cb(p) + .035), .010, plan(M + u_ * .012, u_), plan(M - u_ * .172, -u_)), M - .26, M + .12, 440), "avant_bras_{c}", p_brac, mat=1.0)
f_, b_, h_ = poing(P, RM, doigts=3, gros=1.04, long=1.02)
def p_main(p, n, L): s = ax(p); q = SYM(p) - M; d = q @ a_; c = mel(L["peau"], L["peau2"], ss(.4, -.8, n[:, 2]) * .7 + ss(.10, .02, s) * .3); c = mel(c, laque(p, n, L), ss(.02, .0, d) * ss(.012, .02, s)); return mel(c, dor(n, L), ss(.007, .004, np.abs(d - .010)) * ss(.02, .03, s) * .9)
P.piece2("main", mailler(f_, b_ - .06, h_ + .04, 720), "main_{c}", p_main, mat=.7)
C = A(*P.J["cheville"]); Gn = A(*P.J["genou"])
P.piece2("jambiere", mailler(I(.010, U(.02, cone(tuple(Gn + A(0, -.004, -.015)), tuple(C + A(0, -.004, .015)), .098, .078), ell(tuple(Gn + A(0, -.055, .010)), (.068, .050, .066))), lambda p: np.maximum(.118 - p[..., 2], p[..., 2] - .352)), (.0, -.24, .08), (.30, .16, .40), 460), "jambe_{c}", lambda p, n, L: (lambda a, z: mel(mel(laque(p, n, L, u=a * 1.6, v=z * 9), L["laq2"] * .5, ss(.006, .003, np.abs(np.sin(a * 4)) * .1) * (z < .27) * .7), dor(n, L), np.maximum.reduce([ligne(z - .127, .010), ligne(z - .262, .008), ss(.014, .009, np.abs(np.hypot(np.abs(p[:, 0]) - Gn[0], z - .297) - .040)) * (p[:, 1] < -.05)])))(np.arctan2(np.abs(p[:, 0]) - .15, -p[:, 1] - .02), p[:, 2]), mat=1.0)
f_, b_, h_ = pied(P, .092, .175, .088, 2, .022)
def p_pied(p, n, L): z = p[:, 2]; y = p[:, 1]; c = mel(L["tabi"], L["tabi"] * A(.72, .68, .74), ss(.3, -.6, n[:, 2])); x = np.abs(p[:, 0]) - C[0] - .005; c = mel(c, L["corde"], ss(.022, .016, z)); c = mel(c, L["or2"], ss(.022, .016, z) * ss(.2, .9, np.sin(y * 190)) * .5); c = mel(c, L["rouge"], np.maximum(ss(.012, .007, np.abs(np.abs(x) - .55 * (y + .175)) * (y > -.18)) * (y < -.04), ss(.012, .008, np.abs(z - .075 + .2 * (y - .03))) * (y > -.045)) * (z > .018)); return c
P.piece2("pied", mailler(f_, b_, h_, 560), (["jambe_{c}", "pied_{c}"], .04), p_pied, mat=.25)
# ---------------------------------------------------------------- élytres et ailes
EC, ER = A(.100, .085, .735), A(.150, .215, .330)
ely = I(.010, S(.008, ell(tuple(EC), tuple(ER)), ell(tuple(EC), tuple(ER - .020))), lambda p: np.maximum.reduce([.115 - .35 * (p[..., 2] - .8) * 0 - p[..., 1], .0045 - p[..., 0]]))
def d_ely(p): x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; v = (1.06 - z) / .65; w = np.sqrt(np.clip(1 - ((z - EC[2]) / ER[2]) ** 2, .02, 1)); return x / (.25 * w + .004), v
def r_ely(p):   # gravure lumineuse : la corne fourchue, répétée le long de l'élytre
    u, v = d_ely(p); q = np.stack([(u - .50) * 1.6, (.42 - v) * 2.9], 1); return np.minimum(trait(q[:, 0], q[:, 1], (-.05, -.85, -.05, .10), (-.05, .10, .34, .42), (.34, .42, .22, .66), (.34, .42, .56, .52), (-.05, .10, -.40, .42), (-.40, .42, -.28, .66), (-.40, .42, -.62, .52)), 9)
def p_ely(p, n, L):
    u, v = d_ely(p); de = ((p * A(1, 1, 1) - EC * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)) * n).sum(1) > 0; c = laque(p, n, L, k=.6, u=u * 2.2 + 3 * (p[:, 0] > 0), v=v * 5.5); si = np.abs((u * 5) % 1 - .5) / 5; c = mel(c, L["laq2"] * .45, ss(.022, .010, si) * ss(.04, .10, v) * ss(.99, .90, v) * .75)
    c = mel(c, L["or_"], ss(.020, .012, np.hypot(si, ((v * 17) % 1 - .5) / 17 * 1.1)) * ss(.06, .10, v)); c = mel(c, L["lum"], ss(.075, .045, r_ely(p))); c = mel(c, L["lum2"], ss(.030, .012, r_ely(p)) * .7); c = mel(c, dor(n, L), np.maximum(ss(.060, .040, u), ss(.128, .121, p[:, 1]))); return np.where(de[:, None], c, mel(L["rouge"], L["rouge2"], ss(.2, .9, np.sin(v * 40)) * .6))
P.piece2("elytre", mailler(ely, (-.03, .06, .36), (.30, .34, 1.12), 900), "aile_{c}", p_ely, mat=1.0, lumi=lambda p, n, L: np.maximum(ss(.075, .045, r_ely(p)), lum_l(p, L)) * ((((p - EC * np.where(p[:, :1] < 0, A(-1, 1, 1), 1)) * n).sum(1)) > 0) * .95)
AIL = contour_lisse([(0, 0, 0), (.13, .10), (.20, .36), (.21, .66), (.12, .93), (0, 1.02), (-.08, .90), (-.10, .55), (-.07, .20)], 4)
def p_ail(p, n, L, q): u, v, d = q[:, 0], q[:, 1], q[:, 2]; ve = np.min([np.abs(u - k * np.sin(np.clip(v * 1.4, 0, 1.6))) for k in (-.05, .02, .09, .155)], 0); ce = np.abs(((v * 7 + u * 5) % 1) - .5) / 7; c = mel(L["memb"], L["memb2"], ss(.2, 1., v) * .5 + ss(.05, .0, d) * .4); c = mel(c, L["blanc"], ss(.30, .05, np.abs(((v * 3 + u * 6) % 1) - .5)) * .35); return mel(c, L["memb2"] * .55, np.maximum(ss(.010, .005, ve), ss(.006, .003, ce) * .8))
P.piece2("aile", voile(AIL, lambda q: A(.05, .150, .985) + A(1, 0, .06) * q[:, :1] * .80 + A(.10, .055, -1) * q[:, 1:2] * .80, ep=.004, bord=.05, pas=.13), lambda V: (lambda k: [("aile_bas_{c}", 1 - k), ("aile_bout_{c}", k)])(ss(.70, .48, V[:, 2])), p_ail, mat=.6, lumi=lambda p, n, L, q: .35 + .5 * ss(.05, .0, q[:, 2]), occ=.2)
# ---------------------------------------------------------------- nodachi et fourreau
Y = lambda s, x=0., z=0.: tuple(B + A(x, -s, float(CB(s)) + z))
def p_tsu(p, n, L): s = -(p[:, 1] - B[1]); a = np.arctan2(p[:, 2] - B[2], np.abs(p[:, 0] - B[0])); lo = np.abs(((s * 16) % 1) - .5) * 2; d = np.abs(lo - np.abs(np.sin(a))) ; c = mel(L["blanc"], L["corde"], .4); c = mel(c, mel(L["rouge"], L["rouge2"], ss(.3, -.6, n[:, 2]) * .7), ss(.42, .30, np.abs(((s * 16 + np.sign(p[:, 2] - B[2]) * .5 * np.cos(a)) % 1) - .5) * 1.25)); return mel(c, dor(n, L), np.maximum(ss(-.150, -.158, s), ss(.118, .126, s)))
P.piece("poignee", tube([Y(-.180), Y(-.165), Y(-.05), Y(.06), Y(.150)], [.022, .030, .027, .027, .029], 8, 3, .72, (1, 0, 0)), "arme", p_tsu, mat=.4)
P.piece("garde", tour([(.0, -.013), (.066, -.013), (.074, -.006), (.074, .006), (.066, .013), (.0, .013)], 12, Y(.152), rot(90)), "arme", lambda p, n, L: (lambda r, a: mel(dor(n, L), L["laq2"], ss(.050, .046, r) * ss(.030, .034, r) * ss(.2, .5, np.cos(a * 4))))(np.hypot(p[:, 0] - B[0], p[:, 2] - B[2]), np.arctan2(p[:, 0] - B[0], p[:, 2] - B[2])), mat=1.0)
LA = contour_lisse([(-.030, .16, 0), (.030, .16, 0), (.029, .55), (.027, .95), (.024, 1.10, 0), (-.008, 1.165), (-.029, 1.190, 0), (-.029, .95), (-.030, .55)], 4)
ham = lambda q: q[:, 0] + .014 - .0055 * np.sin(q[:, 1] * 62) - .003 * np.sin(q[:, 1] * 151)
P.piece("lame", voile(LA, lambda q: B + np.stack([np.zeros(len(q)), -q[:, 1], CB(q[:, 1]) + q[:, 0] * 1.05], 1), ep=.0075, bord=.03, pas=.05, pas_bord=.075), "arme", lambda p, n, L, q: mel(mel(mel(L["lame2"], L["lame"], ss(.030, .004, q[:, 0])), L["lame"], ss(.0, -.008, ham(q))), L["lum2"], ss(.005, .002, np.abs(ham(q))) * .8), lumi=lambda p, n, L, q: ss(.004, -.010, ham(q)) * .55 + ss(.005, .002, np.abs(ham(q))) * .4, mat=1.0, occ=.3)
SP = [tuple(FOU(s)) for s in (.168, .20, .45, .70, .95, 1.17, 1.215)]
def s_fou(p): return -((p - S0) @ RS)[:, 1]
P.piece("fourreau", tube(SP, [.040, .042, .040, .038, .037, .036, .012], 8, 3, .66, tuple(RS @ A(1, 0, 0))), "extra_1", lambda p, n, L: (lambda s: mel(mel(laque(p, n, L, u=s * 7, v=np.arctan2(n[:, 0], n[:, 2]) * .5), mel(L["rouge"], L["rouge2"], ss(.3, .9, np.sin(s * 210)) * .6), ss(.010, .004, np.abs(np.abs(s - .33) - .035) - .016)), dor(n, L), np.maximum.reduce([ss(.205, .197, s), ss(1.115, 1.125, s), ligne(s - .62, .010), ligne(s - .90, .010)])))(s_fou(p)), mat=1.0, lumi=lambda p, n, L: lum_l(p, L))
ko = FOU(.33); P.piece("sageo", colle(tube([tuple(ko + A(.02, 0, -.02)), tuple(ko + A(.045, -.01, -.09)), tuple(ko + A(.040, .02, -.17))], [.012, .011, .010], 5, 2), tour([(.004, .02), (.018, .014), (.020, .0), (.030, -.060), (.004, -.064)], 7, tuple(ko + A(.040, .02, -.18)))), "extra_1", "rouge", mat=.2)
P.ressorts = ["oreille_g", "oreille_d"]
#GESTES
bt_ = A(*P.os["torse"][0]); FO0 = A(0, 0, 0, 0, 0, 0); HS = A(0, 0, 0)
recule = lambda b, r=(0, 0, 0): A(*(DS * b), *r)
KB = .16 / 1.15 ** 2; GL = lambda sl, b=0.: S0 + DS * b + RS @ A(0, sl, KB * sl * sl); RL = lambda sl: RS @ rot(np.degrees(2 * KB * sl))   # la lame courbe glisse le long de l'arc du fourreau
def sab(*k, tors=None):   # bras droit : épaule (-.21, 0, .90), portée .57
    """Clés du sabre : (t, glissée hors du fourreau, recul du fourreau) ou (t, poignée, pointe, dos de la lame), dans le bassin si tors est donné, sinon dans le buste."""
    G, R = [], []
    for x in k:
        if len(x) == 3 and np.ndim(x[1]) == 0: G.append((x[0], GL(x[1], x[2]))); R.append((x[0], RL(x[1]))); continue
        T = rot(*tors(x[0])) if tors else np.eye(3); G.append((x[0], bt_ + T.T @ (A(*x[1]) - bt_))); R.append((x[0], T.T @ vers((0, -1, 0), x[2], (0, 0, 1), x[3])))
    return {"=main_d": cles(*G), "=arme": clesR(*R)}
REST = {"=main_d": S0, "=arme": RS, "=extra_1": FO0}
GT = A(6, 0, 20); HT = A(-10, 0, -19)
an = AnimD(P, dict(torse=GT, tete=HT, main_d=S0, main_g=(.36, -.13, .72), arme=RS, prise=(1, 0), bassin=(0, 0, -.045, 0, 0, 0), pied_g=(.035, .085, 0, 0, 24), pied_d=(-.025, -.075, 0, 0, 8)), coude=(.85, .55, -.35))
_clip = an.clip; an.clip = lambda n, d, p, b=False, ips=60: _clip(n, d, p, b, ips=ips)   # 60 images par seconde : la lame reste dans l'axe du fourreau
an.sabre = dict(pouce=-l_, saya=(FOU(.262), -DS), bas=.115)
md = lambda tors, *k: {"=torse": cles(*[(t, v) for t, v in tors])}
def tete_m(tors, f): return lambda t: rot(*tors(t)).T @ Rm(f(t))
FERM = (0, 0, 0); ouvre = lambda f: {"aile": lambda t: A(20, -58, 16) * f(t), "=aile_bas": lambda t: (lambda k: rot(6 * k, -86 * k, 20 * k) @ rot(0, 0, 64 * min(k, 1)))(max(f(t), 0) ** 1.3), "aile_bout": lambda t: A(0, -16, 0) * f(t)}
AI = {}   # ouverture des élytres par geste : les ailes ne se déplient (échelle) que quand elles s'ouvrent
def ailes(nom, f): g = lambda t: float(np.atleast_1d(f(t))[0]); AI[nom] = g; return ouvre(g)
# --- course : ruée d'iaido, buste plongé, le sabre reste au fourreau, prêt à sortir
TC = .40; w2 = lambda d, h=2: (lambda t: np.sin(PI2 * (h * t / TC - d)))
an.course(T=TC, foulee=.60, appui=.33, haut=.17, rebond=.045, penche=20, roulis=5, lacet=9, bassin=-.03, plus={**REST, "pied_g": A(-.02, -.085, 0, 0, -16), "pied_d": A(.015, .075, 0, 0, -2), **ouvre(lambda t: .10 + .035 * w2(.1)(t)), "=extra_1": lambda t: A(0, 0, 0, 0, 0, 0)})
# --- tir : coupe éclair de gauche à droite, tenue, puis la lame rentre
TR_ = cles((0, (9, 0, 40)), (.0333, (10, 0, 26)), (.0667, (8, 0, -6)), (.10, (6, 0, -30)), (.17, (4, 0, -40)), (.27, (4, 0, -36)), (.40, (8, 0, 12)), (.47, (8, 0, 22)), (.60, GT))
TT = .60; BK = cles((0, 0), (.0333, .05), (.05, .16), (.0667, .10), (.12, .03), (.34, .0), (.4167, .16), (.45, 0), (TT, 0))
SBT = sab((0, .0, 0), (.0333, .10, .05), (.05, .36, .16), (.0667, (-.06, -.50, .90), (.52, -.85, .05), (.85, .52, .1)), (.10, (-.44, -.40, .94), (-.82, -.56, .08), (.56, -.82, .1)), (.17, (-.60, -.14, .98), (-.84, .46, .22), (-.46, -.86, .2)), (.27, (-.585, -.16, .96), (-.84, .42, .22), (-.42, -.86, .2)), (.3333, (-.32, -.42, 1.02), (-.05, -.62, .78), (-.2, .7, .6)), (.375, (-.02, -.46, .93), (.90, -.10, .40), (-.35, .1, .9)), (.4167, .36, .16), (.45, 0, 0), (TT, 0, 0), tors=TR_)
an.clip("tir", TT, {**SBT, "=torse": TR_, "=tete": tete_m(TR_, cles((0, (4, 0, 0)), (.0667, (2, 0, 0)), (.27, (4, 0, -4)), (TT, GT + HT))), "=extra_1": lambda t: recule(BK(t)[0], (0, 0, 0)), "bassin": cles((0, (0, .04, -.03, 4, 0, 10)), (.0667, (0, -.05, -.05, 6, 0, -4)), (.17, (0, -.05, -.05, 4, 0, -10)), (.27, (0, -.045, -.05, 4, 0, -8)), (TT, (0,) * 6)), "paupiere": cles((0, (.25, .25)), (.0667, (0, 0)), (.3, (.1, .1)), (.42, (.6, .6)), (.50, (.6, .6)), (TT, (0, 0))), "sourcil": cles((0, (-.008, 10, 0)), (.3, (-.006, 8, 0)), (TT, (0, 0, 0))), "machoire": cles((0, 0), (.05, 20), (.17, 14), (.35, 0), (TT, 0)), "oreille": som(ressort(.0333, (-30, -10, 0), 5, 7), ressort(.4667, (12, 0, 0), 5, 9)), **ouvre(lambda t: float(.22 * np.clip(t / .06, 0, 1) * np.exp(-max(0, t - .1) * 9)))})
# --- Mille coupes : il se tasse, jaillit, puis se fige sabre presque rentré ; le clac vient dans super_fin
RG = dict(torse=A(17, 0, 24), tete=A(13, 0, -18), bassin=A(0, .02, -.115, 6, 0, 4), pied_g=A(.03, .15, 0, 34, 6), pied_d=A(-.02, -.10, 0, 0, 4), sl=.26, bk=.07)
TS = .40; TOS = cles((0, GT), (.10, (24, 0, 48)), (.1333, (22, 0, 30)), (.1667, (20, 0, -6)), (.20, (16, 0, -32)), (.25, (14, 0, -40)), (.33, (14, 0, 6)), (TS, RG["torse"])); BS = cles((0, 0), (.10, 0), (.1333, .16), (.1667, .10), (.22, .0), (.32, .0), (.3667, .17), (TS, RG["bk"]))
SBS = sab((0, 0, 0), (.10, .05, 0), (.1333, .38, .16), (.1667, (-.06, -.52, .84), (.52, -.85, .02), (.85, .52, .1)), (.20, (-.46, -.38, .90), (-.84, -.54, .06), (.54, -.84, .1)), (.25, (-.59, -.10, .98), (-.78, .58, .24), (-.58, -.78, .2)), (.30, (-.30, -.42, 1.02), (-.05, -.62, .78), (-.2, .7, .6)), (.3333, (-.02, -.46, .92), (.90, -.10, .40), (-.35, .1, .9)), (.3667, .38, .17), (TS, RG["sl"], RG["bk"]), tors=TOS)
an.clip("super", TS, {**SBS, "=torse": TOS, "=tete": tete_m(TOS, cles((0, GT + HT), (.10, (8, 0, 0)), (.1667, (0, 0, 0)), (.27, (2, 0, -4)), (TS, RG["torse"] + RG["tete"]))), "=extra_1": lambda t: recule(BS(t)[0], (0, 0, 0)), "bassin": cles((0, (0,) * 6), (.10, (0, .08, -.13, 12, 0, 12)), (.1667, (0, -.10, -.09, 12, 0, -4)), (.25, (0, -.08, -.10, 8, 0, -10)), (TS, RG["bassin"])), "pied_g": cles((0, (0,) * 5), (.10, (0, 0, 0, 10, 0)), (.1667, (.0, .08, .02, 46, 0)), (.22, (.02, .13, .02, 40, 4)), (.28, RG["pied_g"]), (TS, RG["pied_g"])), "pied_d": cles((0, (0,) * 5), (.10, (0,) * 5), (.14, (0, -.10, .06, -8, 0)), (.18, RG["pied_d"]), (TS, RG["pied_d"])),
    "machoire": cles((0, 0), (.10, 2), (.1667, 26), (.26, 18), (.36, 0), (TS, 0)), "sourcil": cles((0, (0, 0, 0)), (.1, (-.012, 14, 0)), (.3, (-.008, 10, 0)), (TS, (-.010, 6, 0))), "paupiere": cles((0, (0, 0)), (.10, (.45, .45)), (.15, (0, 0)), (.30, (.1, .1)), (TS, (1, 1))), "oreille": cles((0, (0, 0, 0)), (.10, (18, 0, 0)), (.19, (-40, -14, 0)), (.30, (-6, 0, 0)), (TS, (14, 6, 0))), **ailes("super", cles((0, 0), (.10, .0), (.18, .95), (.26, .70), (.38, 0), (TS, 0)))})
TB = 1.0; sb = lambda t, d=0., h=1: np.sin(PI2 * (h * t / TB - d))
an.clip("super_boucle", TB, {**sab((0, RG["sl"], RG["bk"]), (TB, RG["sl"], RG["bk"])), "=torse": lambda t: RG["torse"] + A(1.1 * sb(t), 0, 0), "=tete": lambda t: RG["tete"] + A(-.8 * sb(t, .1), 0, 0), "=extra_1": recule(RG["bk"]), "bassin": lambda t: RG["bassin"] + A(0, 0, -.006 * sb(t), 0, 0, 0), "pied_g": RG["pied_g"], "pied_d": RG["pied_d"], "paupiere": A(1, 1), "sourcil": A(-.010, 6, 0), "oreille": lambda t: A(14 + 5 * sb(t, .2), 6 + 2 * sb(t, .3), 0)}, True)
TF = .80; TOF = cles((0, RG["torse"]), (.05, RG["torse"] + A(-2, 0, 3)), (.0833, RG["torse"] + A(6, 0, -2)), (.14, RG["torse"] + A(3, 0, 0)), (.30, RG["torse"] + A(2, 0, 0)), (.46, (-4, 0, 14)), (.60, (8, 0, 21)), (TF, GT)); BF = cles((0, RG["bk"]), (.05, RG["bk"] + .02), (.0833, 0), (TF, 0)); stand = cles((0, 1), (.30, 1), (.48, -.12), (.62, .05), (TF, 0)); sd_ = lambda t: float(stand(t)[0])
an.clip("super_fin", TF, {**sab((0, RG["sl"], RG["bk"]), (.05, RG["sl"] + .03, RG["bk"] + .02), (.0833, 0, 0), (TF, 0, 0)), "=torse": TOF, "=tete": cles((0, RG["tete"]), (.05, RG["tete"] + A(-3, 0, 0)), (.0833, RG["tete"] + A(6, 0, 0)), (.16, RG["tete"]), (.30, RG["tete"] + A(-4, 0, 0)), (.46, (-14, 0, -15)), (.62, (0, 0, -19)), (TF, HT)), "=extra_1": lambda t: recule(BF(t)[0]), "bassin": lambda t: RG["bassin"] * sd_(t) + ressort(.07, (0, 0, -.022, 0, 0, 0), 6, 10)(t), "pied_g": cles((0, RG["pied_g"]), (.32, RG["pied_g"]), (.41, (.02, .07, .07, 20, 3)), (.50, (0,) * 5), (TF, (0,) * 5)), "pied_d": cles((0, RG["pied_d"]), (.46, RG["pied_d"]), (.54, (-.01, -.05, .04, 10, 0)), (.62, (0,) * 5), (TF, (0,) * 5)),
    "paupiere": cles((0, (1, 1)), (.0833, (1, 1)), (.13, (.0, .0)), (.6, (0, 0)), (TF, (0, 0))), "sourcil": cles((0, (-.010, 6, 0)), (.0833, (-.012, 12, 0)), (.14, (.008, 10, 0)), (.5, (.0, 4, 0)), (TF, (0, 0, 0))), "machoire": cles((0, 0), (.40, 0), (.48, 14), (.62, 3), (TF, 0)), "oreille": som(cles((0, (14, 6, 0)), (.07, (14, 6, 0)), (.3, (0, 0, 0)), (TF, (0, 0, 0))), ressort(.0833, (-34, -16, 0), 5, 6)), **ailes("super_fin", cles((0, 0), (.0667, 0), (.13, 1.06), (.20, .94), (.34, .98), (.52, .10), (.60, 0), (TF, 0)))})
# --- émote « kenbu » : deux frappes de pied de sumo, moulinet, pose de kabuki (la tête roule), puis la lame rentre
TE = 2.4; TOE = cles((0, GT), (.20, (2, -13, 8)), (.38, (13, 0, 4)), (.48, (6, 0, 2)), (.64, (2, 13, -4)), (.82, (13, 0, 4)), (.95, (8, 0, 22)), (1.06, (4, 0, -20)), (1.20, (-4, 0, 6)), (1.36, (6, 0, 4)), (1.50, (-10, 0, -18)), (1.86, (-10, 0, -18)), (2.02, (6, 0, 0)), (2.16, (9, 0, 26)), (2.26, GT + A(4, 0, 2)), (TE, GT)); BE = cles((0, 0), (.86, 0), (.95, .16), (1.05, .04), (1.2, 0), (2.0, 0), (2.11, .16), (2.20, 0), (TE, 0))
SBE = sab((0, 0, 0), (.86, 0, 0), (.95, .38, .16), (1.0, (-.05, -.50, .92), (.60, -.78, .10), (.78, .6, .1)), (1.06, (-.40, -.38, .97), (-.80, -.56, .20), (.56, -.80, .1)), (1.14, (-.42, -.14, 1.18), (-.60, .70, .38), (-.7, -.6, .2)), (1.24, (-.30, -.20, 1.26), (.30, .60, .74), (-.8, .5, 0)), (1.36, (-.34, -.40, 1.10), (.25, -.90, .36), (.9, .25, .3)), (1.50, (-.60, -.12, 1.14), (-.70, -.30, .65), (-.5, .8, -.1)), (1.86, (-.60, -.12, 1.15), (-.70, -.30, .65), (-.5, .8, -.1)), (1.97, (-.32, -.42, 1.02), (-.05, -.62, .78), (-.2, .7, .6)), (2.04, (-.02, -.46, .93), (.90, -.10, .40), (-.35, .1, .9)), (2.11, .36, .16), (2.20, 0, 0), (TE, 0, 0), tors=TOE)
an.clip("emote", TE, {**SBE, "=torse": TOE, "=tete": tete_m(TOE, cles((0, GT + HT), (.20, (0, 9, 6)), (.38, (6, 0, 0)), (.64, (0, -9, -6)), (.82, (6, 0, 0)), (1.2, (-6, 0, 0)), (1.42, (4, 10, 14)), (1.52, (-8, 18, 10)), (1.62, (12, 4, 0)), (1.72, (2, -16, -12)), (1.80, (-9, -3, 2)), (1.90, (-8, 0, 0)), (2.16, (12, 0, 4)), (TE, GT + HT))), "=extra_1": lambda t: recule(BE(t)[0], (0, 0, 0)),
    "bassin": cles((0, (0,) * 6), (.20, (.085, 0, .025, 0, 9, 0)), (.36, (0, 0, -.02, 0, 0, 0)), (.41, (0, 0, -.12, 8, 0, 0)), (.50, (0, 0, -.06, 4, 0, 0)), (.64, (-.085, 0, .025, 0, -9, 0)), (.80, (0, 0, -.02, 0, 0, 0)), (.85, (0, 0, -.12, 8, 0, 0)), (.98, (0, 0, -.06, 4, 0, 0)), (1.2, (0, 0, .03, -3, 0, 0)), (1.42, (0, 0, -.02, 0, 0, 0)), (1.52, (0, .01, -.11, 2, 0, -6)), (1.86, (0, .01, -.105, 2, 0, -6)), (2.05, (0, 0, -.02, 0, 0, 0)), (2.22, (0, 0, -.035, 3, 0, 0)), (TE, (0,) * 6)),
    "pied_d": cles((0, (0,) * 5), (.08, (0,) * 5), (.22, (-.12, .06, .19, 8, 14)), (.29, (-.12, .06, .18, 6, 14)), (.37, (-.07, .07, 0, 0, 12)), (1.30, (-.07, .07, 0, 0, 12)), (1.40, (-.10, .02, .10, 6, 20)), (1.48, (-.12, -.03, 0, 0, 26)), (2.0, (-.12, -.03, 0, 0, 26)), (2.10, (-.05, -.01, .05, 8, 10)), (2.18, (0,) * 5), (TE, (0,) * 5)), "pied_g": cles((0, (0,) * 5), (.52, (0,) * 5), (.66, (.10, -.02, .19, 8, 4)), (.73, (.10, -.02, .18, 6, 4)), (.81, (.05, -.05, 0, 0, 0)), (1.90, (.05, -.05, 0, 0, 0)), (1.99, (.02, -.02, .04, 8, 0)), (2.07, (0,) * 5), (TE, (0,) * 5)),
    "prise": cles((0, (0, 0)), (1.22, (0, 0)), (1.40, (-1, 0)), (1.90, (-1, 0)), (2.06, (0, 0)), (TE, (0, 0))), "=main_g": cles((0, (.36, -.13, .72)), (1.25, (.36, -.13, .72)), (1.36, (.22, -.36, .86)), (1.50, (.40, -.40, 1.00)), (1.86, (.40, -.40, 1.01)), (2.05, (.36, -.16, .74)), (TE, (.36, -.13, .72))), "poing_g": cles((0, FERM), (1.3, FERM), (1.5, (-62, 0, 10)), (1.86, (-62, 0, 10)), (2.0, FERM), (TE, FERM)),
    "machoire": cles((0, 0), (.36, 0), (.42, 20), (.56, 2), (.80, 0), (.86, 20), (1.0, 4), (1.45, 0), (1.55, 14), (1.86, 12), (2.0, 0), (TE, 0)), "paupiere": cles((0, (0, 0)), (1.3, (0, 0)), (1.45, (.8, .8)), (1.74, (.5, .5)), (1.80, (0, 0)), (2.08, (0, 0)), (2.2, (.9, .9)), (2.32, (0, 0)), (TE, (0, 0))), "sourcil": cles((0, (0, 0, 0)), (.3, (-.006, 8, 0)), (.9, (-.006, 8, 0)), (1.5, (.012, 12, 0)), (1.86, (.012, 12, 0)), (2.1, (0, 0, 0)), (TE, (0, 0, 0))), "oreille": som(ressort(.38, (24, 8, 0), 5, 7), ressort(.82, (24, 8, 0), 5, 7), ressort(1.5, (-24, -10, 0), 4, 5), ressort(2.2, (12, 0, 0), 5, 14)), **ailes("emote", cles((0, 0), (1.36, 0), (1.52, 1.05), (1.62, .95), (1.86, 1.), (2.06, 0), (TE, 0)))}, True)
# --- gestes communs
AT = 3.2; W_ = 1.1; TV = 1.3 + .2 * W_; VO = lambda t: float(ss(.24, .42, t) * ss(TV - .02, TV - .28, t)); PC = lambda t: ss(1.90, 1.98, t) * ss(2.36, 2.30, t)   # le pouce fait jaillir la garde, puis la relâche
MV = sab((0, (-.42, -.20, 1.18), (-.30, -.30, .90), (0, .8, .3)), (TV * .15, (-.46, -.20, .80), (-.60, -.70, .30), (0, .3, .9)), (TV * .32, (-.47, -.17, 1.25), (-.22, -.10, .97), (0, .9, .1)), (TV * .45, (-.47, -.17, 1.24), (-.24, -.12, .96), (0, .9, .1)), (TV * .66, (-.44, -.22, 1.08), (-.40, -.45, .80), (0, .8, .4)), (TV * .82, (-.42, -.18, 1.22), (-.28, -.22, .93), (0, .9, .2)), (TV, (-.42, -.20, 1.18), (-.30, -.30, .90), (0, .8, .3)))
BM = cles((0, 0), (2.44, 0), (2.56, .16), (2.7, 0), (3.40, 0), (3.54, .16), (3.64, .03), (3.80, .03), (3.8667, 0), (4.2, 0)); MM = sab((0, 0, 0), (2.44, 0, 0), (2.56, .38, .16), (2.65, (-.08, -.48, .92), (.62, -.75, .20), (.6, .4, .6)), (2.75, (-.28, -.45, .99), (-.30, -.62, .72), (0, .7, .7)), (2.86, (-.26, -.46, 1.00), (.10, -.42, .90), (.2, .9, .4)), (3.22, (-.25, -.46, 1.01), (.16, -.40, .90), (.9, .4, 0)), (3.36, (-.20, -.46, 1.0), (.05, -.62, .78), (-.1, .7, .6)), (3.45, (-.02, -.46, .93), (.90, -.10, .40), (-.35, .1, .9)), (3.54, .36, .16), (3.64, .16, .03), (3.80, .15, .03), (3.8667, 0, 0), (4.2, 0, 0))
vf = lambda t: .10 + .92 * VO(t)
gestes_base(an, W_, attente=AT, leve=(-.33, -.14, 1.36), joie=.9, plus={
    "attente": {**REST, "=main_d": lambda t: GL(.035 * PC(t)), "=arme": lambda t: RL(.035 * PC(t)), "=extra_1": FO0, "oreille": som(ressort(1.92, (-14, -6, 0), 5, 7), lambda t: A(3 * np.sin(PI2 * t / AT * 3), 0, 0)), "sourcil": lambda t: A(-.006, 9, 0) * PC(t), **ouvre(lambda t: .035 + .03 * np.sin(PI2 * t / AT * 2 - .6) + .10 * np.exp(-((t - 2.34) / .05) ** 2))},
    "touche": {**REST, **ouvre(lambda t: abs(float(ressort(.0, .34, 5, 8)(t)[0])))}, "depot": {**REST, "prise": cles((0, (0, 0)), (.08, (0, 0)), (.38, (0, 0)), (.5, (0, 0))), "main_d": A(0, 0, 0)},
    "victoire": {**MV, "=extra_1": lambda t: A(0, 0, 0, 4 * np.sin(PI2 * t / TV * 2), 0, 0), **ailes("victoire", vf)},
    "defaite": {**REST, "=torse": som(lambda t: A(24, 0, 12), onde((3.2, 0, 0), 2.6, .1)), "=tete": som(lambda t: A(16, 0, -11), onde((3, 0, 8), 2.6, .2)), "=main_g": A(.36, -.22, .56), **ouvre(lambda t: -.06)},
    "ko": {"=main_d": cles((0, S0), (.10, S0 - DS * .06), (.28, (-.40, -.20, 1.14)), (.55, (-.52, .02, .84)), (1, (-.52, .04, .82))), "=arme": clesR((0, RS), (.10, RS), (.28, vers((0, -1, 0), (-.4, -.75, .5), (0, 0, 1), (0, .5, .8))), (.55, vers((0, -1, 0), (-.55, -.15, .82), (0, 0, 1), (-.3, .95, 0))), (1, vers((0, -1, 0), (-.58, -.05, .80), (0, 0, 1), (-.3, .95, 0)))), "=extra_1": cles((0, FO0), (.10, FO0), (.26, (.02, 0, 0, 0, 8, -58)), (.44, (.03, 0, .02, 0, 14, -92)), (.6, (.03, 0, .02, 0, 10, -84)), (1, (.03, 0, .02, 0, 10, -86))), **ailes("ko", cles((0, 0), (.12, .5), (.30, .85), (.45, .42), (.6, .34), (1, .36)))},
    "apparition": {**REST, "=torse": cles((0, (0, 0, 20)), (.28, (28, 0, 24)), (.46, (-2, 0, 18)), (.8, GT)), "=tete": cles((0, (4, 0, -18)), (.3, (10, 0, -20)), (.5, (-10, 0, -18)), (.8, HT)), **ailes("apparition", cles((0, .95), (.18, 1.0), (.28, .62), (.40, .75), (.62, 0), (.8, 0)))},
    "menu": {**REST, **MM, "=extra_1": lambda t: recule(BM(t)[0], (0, 0, 0)), "torse": som(ressort(3.8667, (5, 0, 0), 5, 14)), "oreille": ressort(3.8667, (-24, -10, 0), 5, 12), **ouvre(lambda t: .04 + .025 * np.sin(PI2 * 3 * t / 4.2) + .30 * float(ss(3.86, 3.92, t) * ss(4.16, 3.96, t)))}})
for c in an.clips:
    f = AI.get(c)
    for x in "gd": escamote(an, c, "aile_bas_" + x, (lambda t, f=f: float(np.clip(.02 + 1.6 * f(t), .02, 1))) if f else (lambda t: .02))
if __name__ == "__main__":
    hal = [("tete", A(0, -.82, 2.05), .28, 0), ("tete", A(0, -.46, 1.50), .18, 0), ("arme", A(*Y(.70)), .22, 0), ("arme", A(*Y(1.05)), .16, 0), ("torse", bm, .13, 0)] + [("aile_" + c, A((.12 if c == "g" else -.12), .30, .80), .20, 0) for c in "gd"]
    livrer_d(P, an, halos=hal, couleurs=[["ff7a1e"], ["ffc22e"], ["4affc0"]], force=.9, rythme=2.0, sonde=U(.05, ell((0, .01, .66), (.18, .15, .13)), ell((0, .0, .85), (.20, .155, .14))))
    print("poignée hors d'atteinte :", round(getattr(an, "ecart", 0) * 100, 1), "cm")
