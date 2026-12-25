"""Musette, blaireau accordéoniste : masque noir et blanc, casquette de titi, gilet, bretelles, foulard de bal
et un énorme accordéon de bois vivant dont les soufflets poussent des feuilles."""
from atelier_c import *
FIN[0] = .62
P = PersoC("musette", 1.80)
squelette(P, bassin=.54, torse=.68, cou=1.08, sommet=1.62, epaule=(.262, .01, .97), coude=(.42, .04, .80), poignet=(.515, -.03, .635), main=.16, hanche=(.145, .0, .50), genou=(.165, -.045, .30), cheville=(.172, .045, .095), pointe=.25,
    oeil=(.125, -.215, 1.375), sourcil=(.13, -.30, 1.50), oreille=((.225, .03, 1.52), (.28, .04, 1.66)), machoire=((0, -.14, 1.175), (0, -.36, 1.13)), arme=None, canon=(0, -.66, .84))
P.ose("queue_1", (0, .20, .56), (0, .36, .62), "bassin")
PR = {"g": prise(P, "g", (-.18, -1, .12), (-1, .18, 0)), "d": prise(P, "d", (.18, -1, .12), (1, .18, 0))}; OFF = A(-.150, -.085, .0); MG = A(*P.J["poignet"]); BG = MG + PR["g"].T @ OFF; BD = BG * A(-1, 1, 1)
P.ose("arme", BD, BD + A(0, -.2, 0), "main_d"); P.ose("extra_2", BG, BG + A(0, -.2, 0), "main_g")
P.palettes = [   # bal musette ; fête des morts ; boule à facettes
    dict(poil=hexa("8a8391"), poil2=hexa("57505f"), blanc_=hexa("fdf6ea"), noir=hexa("2a2530"), nez=hexa("1f1a22"), iris=hexa("c9812c"), blanc=hexa("fffdf6"), cil=hexa("1d1820"), langue=hexa("e8606a"), chem=hexa("fbf0dc"), chem2=hexa("cdbba0"), gil=hexa("2f6b4a"), gil2=hexa("16392c"), liser=hexa("e9c46a"), pant=hexa("6a4a3a"), pant2=hexa("3f2a24"), casq=hexa("a63446"), casq2=hexa("5f1c30"), foul=hexa("e63e35"), foul2=hexa("fff0d0"), soul=hexa("4a2c22"), sem=hexa("e0bd84"), boite=hexa("c4352f"), boite2=hexa("6e1420"), souf=hexa("3f8f4a"), souf2=hexa("f3dd9a"), or_=hexa("ffcf55"), touche=hexa("fff8e8"), feu=hexa("5fb040"), feu2=hexa("2c6b33"), fleur=hexa("ffd84a"), coeur=hexa("d8642a"), motif=0),
    dict(poil=hexa("37303f"), poil2=hexa("1d1824"), blanc_=hexa("fffaf0"), noir=hexa("17131c"), nez=hexa("17131c"), iris=hexa("ff8a1e"), blanc=hexa("fffdf6"), cil=hexa("17131c"), langue=hexa("e0407a"), chem=hexa("e8348a"), chem2=hexa("8e1a5e"), gil=hexa("1c1826"), gil2=hexa("0e0b14"), liser=hexa("ff9a1e"), pant=hexa("1c1826"), pant2=hexa("0e0b14"), casq=hexa("1c1826"), casq2=hexa("0e0b14"), foul=hexa("18b7b0"), foul2=hexa("ffe04a"), soul=hexa("8a2f8f"), sem=hexa("ffb02e"), boite=hexa("15a7a8"), boite2=hexa("0a5470"), souf=hexa("ff8a1e"), souf2=hexa("e8348a"), or_=hexa("ffe04a"), touche=hexa("fffaf0"), feu=hexa("e8348a"), feu2=hexa("8e1a5e"), fleur=hexa("ff9a1e"), coeur=hexa("ffe04a"), motif=1),
    dict(poil=hexa("d9a441"), poil2=hexa("94602a"), blanc_=hexa("fff4d8"), noir=hexa("5a1f7a"), nez=hexa("3a1252"), iris=hexa("ff4fb0"), blanc=hexa("fffdf6"), cil=hexa("35104a"), langue=hexa("ff6fa0"), chem=hexa("7a2fd0"), chem2=hexa("40157c"), gil=hexa("e8ecf6"), gil2=hexa("8f9cc4"), liser=hexa("ff4fb0"), pant=hexa("fff6fb"), pant2=hexa("c8b4dc"), casq=hexa("dfe6f5"), casq2=hexa("7f8dba"), foul=hexa("ff4fb0"), foul2=hexa("ffd84a"), soul=hexa("ffc93a"), sem=hexa("ff4fb0"), boite=hexa("4a2fd8"), boite2=hexa("201270"), souf=hexa("ff4fb0"), souf2=hexa("5fe8ff"), or_=hexa("e8f2ff"), touche=hexa("bff8ff"), feu=hexa("5fe8ff"), feu2=hexa("2a8ad8"), fleur=hexa("ffd84a"), coeur=hexa("ff4fb0"), motif=2)]
def pelage(p, n, L, c, e=30, k=1.0): m = poils(p, n, e); c = mel(c, L["poil2"], ss(.15, .9, m) * .40 * k); return mel(c, np.minimum(c * 1.2 + .05, 1), ss(-.2, -.9, m) * .30)
def facettes(a, b, L, pas=.022):
    """Miroirs de boule à facettes : chaque carreau a sa lumière."""
    i, j = np.floor(a / pas), np.floor(b / pas); h = np.abs(np.sin(i * 12.9 + j * 78.2) * 43758.5) % 1; g = np.maximum(np.abs((a / pas) % 1 - .5), np.abs((b / pas) % 1 - .5)); c = L["gil2"] * (.55 + .75 * h)[:, None]; c = mel(c, L["gil"], ss(.45, .9, h)); c = mel(c, L["liser"], (h > .90) * .8); c = mel(c, L["souf2"], ((h > .80) & (h < .87)) * .7); return mel(c, L["gil2"] * .35, ss(.41, .47, g))
def fleurette(x, z, c, r, L, n=6, a="fleur", b="coeur", C=None):
    d = np.hypot(x - c[0], z - c[1]); t = np.arctan2(z - c[1], x - c[0]); R = r * (.74 + .26 * np.abs(np.cos(t * n / 2))); C = mel(C, L[a], ss(R * 1.06, R * .94, d)); C = mel(C, L[a] * .6, ss(R * 1.06, R * .94, d) * trait(((t * n / PI2) % 1) - .5, .09) * ss(.3 * r, .5 * r, d) * 0); return mel(C, L[b], ss(r * .34, r * .28, d))
# ---------------------------------------------------------------- tête : long museau, joues touffues
sc = (.125, -.215, 1.375); r_o = .098
crane = U(.08, ell((0, .01, 1.375), (.275, .255, .245)), miroir(ell((.15, -.04, 1.27), (.165, .175, .130)))); mus = U(.05, cone((0, -.18, 1.285), (0, -.405, 1.225), .118, .072), miroir(ell((.048, -.385, 1.205), (.058, .072, .054))))
tou = miroir(U(.02, *[courbe([a, tuple((A(*a) + A(*b)) / 2 + A(.02, 0, .012)), b], [.072, .048, .007]) for a, b in (((.23, .0, 1.31), (.375, .07, 1.265)), ((.21, -.01, 1.245), (.335, .05, 1.165)), ((.15, .0, 1.19), (.235, .04, 1.075)))])); nuq = U(.02, *[courbe([(x, .19, 1.26), (x * 1.3, .27, 1.19), (x * 1.6, .30, 1.10)], [.075, .05, .008]) for x in (-.13, .0, .13)])
bouche_ = courbe([(-.150, -.205, 1.245), (-.100, -.330, 1.180), (-.045, -.435, 1.158), (0, -.452, 1.170), (.045, -.435, 1.158), (.105, -.325, 1.184), (.165, -.195, 1.262)], [.004, .010, .010, .010, .010, .012, .005]); fente_ = cone((0, -.452, 1.170), (0, -.462, 1.225), .009, .007); cavite = ell((0, -.27, 1.155), (.085, .15, .034))
tete = S(.014, S(.03, U(.05, U(.05, crane, mus), tou, nuq), miroir(ell(sc, (.094, .100, .105)))), bouche_, fente_, cavite)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n); c = np.broadcast_to(L["blanc_"], p.shape); c = mel(c, L["blanc_"] * A(.80, .78, .86), ss(.1, .9, m) * .3); c = mel(c, L["poil"], ss(.13, .22, y + .03 * m)); c = pelage(p, n, L, c, k=.55)
    b0 = np.interp(y, [-.46, -.38, -.28, -.15, .1, .3], [.055, .050, .052, .055, .075, .09]); b1 = np.interp(y, [-.46, -.38, -.28, -.15, .1, .3], [.056, .075, .150, .215, .245, .27]); zz = np.interp(y, [-.42, -.25, -.1, .2], [1.225, 1.275, 1.285, 1.25])
    c = mel(c, L["noir"], ss(b0 - .006, b0 + .006, x + .006 * m) * ss(b1 + .008, b1 - .008, x + .008 * m) * ss(zz - .012, zz + .012, z + .01 * m)); c = mel(c, L["langue"], ss(.085, .02, np.hypot(x - .225, (z - 1.265) * 1.2)) * (y < .02) * .40)
    for i in range(4): c = mel(c, L["noir"], (1 - ss(.005, .009, np.hypot(x - .055 - .020 * (i % 2), z - 1.205 + .016 * (i - 1.5)))) * (y < -.34) * .7)
    if L["motif"] == 1:   # crâne de sucre : pétales autour des yeux, volutes, dents dessinées
        X, Z = x - .128, z - 1.375; d = np.hypot(X, Z); t = np.arctan2(Z, X); R = .125 + .024 * np.abs(np.cos(t * 4.5)); f = y < -.03; c = mel(c, L["blanc_"], (z > 1.2) * (x < .30) * (y < .10) * .95); c = mel(c, L["fleur"], ss(R + .004, R - .004, d) * f); c = mel(c, L["noir"], ss(.128, .120, d) * f); c = mel(c, L["foul"], ss(.013, .010, np.hypot(((t * 9 / PI2) % 1 - .5) * .10, d - .156)) * f)
        c = np.array(c); 
        for (a, b, r) in ((0, 1.515, .040), (.0, 1.565, .022)): c = fleurette(p[:, 0], z, (a, b), r, L, 6, "chem", "coeur", C=c) * f[:, None] + c * (~f)[:, None]
        for s_ in (0, 1): u = x - .215 - .045 * s_; w = z - 1.235 - .05 * s_; c = mel(c, L["foul"] if s_ else L["chem"], ss(.018, .014, np.hypot(u, w)) * f)
        c = mel(c, L["noir"], trait(z - 1.232 + .1 * x, .004) * (x > .06) * (x < .17) * f * .0 + trait(np.abs(z - 1.186) - .0, .016) * trait(((x + .2) / .024) % 1 - .5, .16) * (y < -.20) * (x > .03) * .9)
    c = mel(c, L["cil"], ss(.004, -.004, np.minimum(bouche_(p), fente_(p))) * (y < -.15) * .9); return mel(c, L["langue"] * .35, ss(.008, .0, cavite(p)))
P.piece("tete", mailler(tete, (-.44, -.52, 1.02), (.44, .36, 1.66), 2500), "tete", p_tete)
P.piece("truffe", mailler(U(.02, ell((0, -.462, 1.262), (.062, .042, .040)), ell((0, -.470, 1.235), (.030, .032, .028))), (-.09, -.53, 1.18), (.09, -.39, 1.32), 230), "tete", lambda p, n, L: mel(L["nez"], L["nez"] * .5 + .25, ss(.4, .9, n[:, 2]) * .5), mat=.95)
mach = S(.008, U(.04, cone((0, -.12, 1.155), (0, -.345, 1.110), .100, .060), ell((0, -.18, 1.145), (.120, .11, .05))), ell((0, -.27, 1.170), (.074, .13, .034)))
P.piece("machoire", mailler(mach, (-.18, -.45, 1.0), (.18, .02, 1.25), 320), "machoire", lambda p, n, L: mel(pelage(p, n, L, np.broadcast_to(L["blanc_"], p.shape), k=.3), mel(L["langue"], L["langue"] * .5, ss(-.27, -.17, p[:, 1])), ss(.25, .6, n[:, 2]) * (np.hypot(p[:, 0] / .078, (p[:, 1] + .27) / .13) < 1.02)))
P.piece("crocs", mailler(miroir(cone((.052, -.392, 1.168), (.055, -.398, 1.128), .015, .005)), (-.09, -.44, 1.10), (.09, -.36, 1.20), 70), "tete", "blanc", mat=.8)
yeux(P, sc, r_o, ouvert=47, penche=8, gros=.70, pup=.38, paup=lambda p, n, L: pelage(p, n, L, np.broadcast_to(L["noir"], p.shape), k=.4))
sourcil(P, [(.050, 1.480), (.125, 1.530), (.215, 1.500)], [.015, .027, .009], lambda p, n, L: pelage(p, n, L, np.broadcast_to(L["blanc_"] if L["motif"] != 1 else L["chem"], p.shape), k=.5), sur=U(.02, tete, miroir(ell(sc, .105))), e=.012)
ore = S(.012, ell((.262, .035, 1.555), (.078, .042, .088), rot(0, 24, 0)), ell((.268, -.012, 1.560), (.050, .030, .058), rot(0, 24, 0)))
P.piece2("oreille", mailler(ore, (.15, -.05, 1.42), (.39, .11, 1.68), 300), "oreille_{c}", lambda p, n, L: (lambda d: mel(mel(pelage(p, n, L, np.broadcast_to(L["noir"], p.shape), k=.4), L["blanc_"], ss(.068, .080, d)), L["langue"] * .75, ss(.045, .038, d) * (n[:, 1] < 0)))(np.hypot(np.abs(p[:, 0]) - .262, p[:, 2] - 1.560)))
# casquette de titi à huit côtes
HC = A(.0, .02, 1.565); RH = rot(9, 5, -4); hq = lambda p: (p - HC) @ RH
cal = I(.02, U(.05, ell(HC + RH @ A(0, .005, .055), (.232, .240, .078), RH), ell(HC + RH @ A(0, -.10, .035), (.185, .150, .055), RH)), plan(HC + RH @ A(0, 0, -.005), RH @ A(0, 0, -1))); visi = I(.010, S(.006, ell(HC + RH @ A(0, -.165, -.020), (.170, .160, .062), RH), ell(HC + RH @ A(0, -.160, -.046), (.166, .154, .060), RH)), lambda p: hq(p)[..., 1] + .155)
def p_cas(p, n, L):
    q = hq(p); a = np.arctan2(q[:, 0], -q[:, 1]); r = np.hypot(q[:, 0], q[:, 1])
    if L["motif"] == 2: return facettes(a * .16, np.where(q[:, 2] > .09, r, q[:, 2] * 1.0 + .3), L, .026)
    c = mel(L["casq"], L["casq2"], ss(.07, -.01, q[:, 2]) * .6)
    if L["motif"] == 0: g, f = tartan(q[:, 0], q[:, 1], .075); c = mel(c, L["casq2"], g * .55); c = mel(c, L["liser"], f * .5)
    c = mel(c, L["casq2"] * .6, trait((a * 8 / PI2) % 1 - .5, .022) * ss(.03, .07, r)); c = mel(c, L["casq2"] * .7, ss(.012, .006, q[:, 2]))
    if L["motif"] == 1: c = mel(c, L["liser"], trait(q[:, 2] - .012, .005)); c = mel(c, L["blanc_"], ss(.5, .44, np.abs(((a * 8 / PI2 + .5) % 1) - .5) * 2 + np.abs(q[:, 2] - .075) * 14))
    return c
P.piece("casquette", mailler(cal, HC - A(.28, .30, .08), HC + A(.28, .30, .20), 560), "tete", p_cas, mat=.12)
P.piece("visiere", mailler(visi, HC - A(.24, .36, .13), HC + A(.24, -.05, .08), 280), "tete", lambda p, n, L: mel(L["casq2"] * 1.1, L["liser"], ss(.92, .97, np.hypot(hq(p)[:, 0] / .170, (hq(p)[:, 1] + .165) / .160)) * .8), mat=.3)
P.piece("bouton", bille(HC + RH @ A(0, .0, .134), (.026, .026, .016), 10, 6), "tete", "liser", mat=.5)
# fleur piquée à la casquette
fo = HC + RH @ A(.165, -.150, .055); fn = norm(RH @ A(.72, -.66, .30)); fe = base(fn, A(0, 0, 1)); P.piece("oeillet", colle(*[feuille(fo + fn * .01, fe[:, 1] * np.cos(a) + fe[:, 2] * np.sin(a) + fn * .45, fn, L=.066, l=1.5, courbe_=.15) for a in np.arange(7) * PI2 / 7]), "tete", lambda p, n, L, q: mel(L["fleur"], L["coeur"], ss(.45, .0, q[:, 1]))); P.piece("pistil", bille(fo + fn * .022, .017, 8, 5), "tete", "coeur")
# ---------------------------------------------------------------- corps rebondi
ve, po = ((0, -.015, .655), (.272, .238, .225)), ((0, .012, .93), (.245, .185, .175)); cp = corps(P, ve, po, bras=(.088, .076, .070), jambes=(.125, .108, .098), k=.055)
E_, C_, M_ = (A(*P.J[k]) for k in ("epaule", "coude", "poignet")); ua = norm(M_ - C_); ub = norm(C_ - E_)
def reg_p(p): q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); return np.maximum.reduce([q[..., 2] - .625 - .02 * ss(0, -.2, q[..., 1]), .155 - q[..., 2], np.where(q[..., 0] > .33, .1, -1)])
def reg_g(p): q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); x, y, z = q[..., 0], q[..., 1], q[..., 2]; return np.maximum.reduce([.575 + .055 * ss(.02, -.12, y) * ss(.16, .02, x) * 0 - .05 * ss(0, -.15, y) * trait(x - .06, .05) - z, np.where((y < 0) & (z > .80), .42 * (z - .80) + .018 - x, np.where(y < 0, .012 - x, -1)), x - .305, .112 - np.linalg.norm(q - E_ - ub * .055, axis=-1), z - 1.075])
def p_corps(p, n, L):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1); x, y, z = q.T; av = (q - C_) @ ua; c = mel(L["chem"], L["chem2"], ss(.3, .9, bruit(p, 12, 3)) * .25 + ss(.75, .60, z) * .4); bo = trait(x, .012) * (y < 0) * (z > .6); c = mel(c, L["chem2"], bo * .6)
    if L["motif"] == 0: c = mel(c, L["foul"], trait(((x * np.where(x > .27, .6, 1) + np.where(x > .27, z * .8, 0)) / .055) % 1 - .5, .06) * .55)
    if L["motif"] == 2: c = mel(c, L["liser"], ss(.2, .8, np.sin(z * 60 + 3 * np.sin(p[:, 0] * 22))) * .35)
    pe = pelage(p, n, L, mel(L["poil"], L["noir"], ss(-.02, .10, av) * .75)); c = mel(c, pe, ss(-.012, -.004, av) * (x > .33)); return mel(c, L["pant2"], ss(.62, .60, z) * (x < .33))
P.piece("corps", mailler(rentre(rentre(cp, reg_p, .02), reg_g, .026), (-.60, -.32, .06), (.60, .32, 1.16), 1500), OS_CORPS, p_corps)
def p_pant(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = mel(L["pant"], L["pant2"], ss(.50, .20, z) * .45 + ss(.3, .9, bruit(p, 14, 8)) * .3)
    if L["motif"] == 0: g, f = tartan(p[:, 0] + .4 * p[:, 1], z, .095); c = mel(c, L["pant2"], g * .55); c = mel(c, L["liser"], f * .35)
    if L["motif"] == 1: X = x - .165; os_ = np.minimum(np.maximum(np.abs(X) - .022, np.abs(z - .335) - .12), np.minimum.reduce([np.hypot(X - s * .024, z - .335 - k * .115) - .030 for s in (-1, 1) for k in (-1, 1)])); c = mel(c, L["blanc_"], ss(.004, -.002, os_) * (y < .0))
    if L["motif"] == 2: c = mel(c, L["liser"], trait(np.abs(p[:, 1]) - .0, .016) * (x > .2) + trait(z - .20, .010) + trait(z - .235, .005))
    c = mel(c, L["pant2"] * .8, trait(z - .195, .004) + trait(x - .235 + .1 * (z - .4), .003) * (y < 0) * .7); return mel(c, L["pant2"] * .6, trait(x, .004) * (z > .45) * .8)
bas = miroir(cone((.170, -.02, .30), (.176, .035, .165), .125, .140)); P.piece("pantalon", mailler(I(.012, gonfle(U(.05, cp, bas), .020), reg_p), (-.38, -.32, .10), (.38, .34, .70), 980), OS_CORPS, p_pant, mat=.05)
def p_gil(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; r = reg_g(p); c = mel(L["gil"], L["gil2"], ss(.90, .58, z) * .5 + ss(.2, .9, bruit(p, 20, 4)) * .2)
    if L["motif"] == 2: c = facettes(np.arctan2(p[:, 0], -y) * .24, z, L, .028)
    if L["motif"] == 0: c = mel(c, L["gil2"], trait((ang(p) * .24 / .03) % 1 - .5, .16) * .55)
    if L["motif"] == 1:
        for i, (a, b, r_, k) in enumerate(((.13, .74, .052, "chem"), (.17, .88, .036, "fleur"), (.075, .64, .034, "foul"))): c = fleurette(x, z, (a, b), r_, L, 7, k, "or_", C=c)
        c = mel(c, L["feu2"] * .0 + L["foul"], trait(x - .15 - .03 * np.sin(z * 30), .004) * (z < .86) * .8)
        X, Z = p[:, 0], z - .84; bk = y > 0; d = np.hypot(X, Z * .92); cr = np.minimum(d - .100, np.maximum(np.abs(X) - .055, np.abs(Z + .10) - .045)); c = mel(c, L["blanc_"], ss(.004, -.004, cr) * bk); c = mel(c, L["fleur"], ss(.040, .036, np.hypot(np.abs(X) - .042, Z + .005)) * bk); c = mel(c, L["gil"], ss(.030, .026, np.hypot(np.abs(X) - .042, Z + .005)) * bk + ss(.014, .010, np.hypot(X, Z + .058)) * bk + trait((X / .022) % 1 - .5, .10) * (np.abs(Z + .115) < .022) * (np.abs(X) < .05) * bk)
    c = mel(c, L["liser"], ss(-.018, -.012, r) * (1 if L["motif"] != 2 else .9)); po_ = np.maximum(np.abs(x - .13) - .045, np.abs(z - .68) - .006); return mel(c, L["gil2"] * .6, ss(.004, 0, po_) * (y < 0) * (L["motif"] == 0))
P.piece("gilet", mailler(coquille(cp, .031, reg_g, .010), (-.36, -.32, .50), (.36, .30, 1.12), 1000), OS_CORPS, p_gil, mat=.25)
P.piece2("manche", mailler(U(.012, *[tore(C_ - ua * d, r, .026, tuple(ua)) for d, r in ((.012, .070), (-.018, .074))]), C_ - .15, C_ + .15, 300), (["bras_{c}", "avant_bras_{c}"], .06), lambda p, n, L: mel(L["chem"], L["chem2"], ss(.2, .9, np.sin((cote(p, C_) @ ua) * 190)) * .5))
P.piece("foulard", mailler(U(.016, tore((0, .005, 1.075), .150, .046, (0, -.22, 1), 1.0), ell((0, -.175, 1.035), (.040, .034, .034)), *[courbe([(0, -.185, 1.03), (s * .05, -.225, .985), (s * .085, -.225, .925)], [.016, .034, .012], ((0, 1, .2), .5)) for s in (-1, 1)]), (-.24, -.30, .88), (.24, .22, 1.17), 620), "torse", lambda p, n, L: mel(mel(L["foul"], L["foul"] * .55, ss(.3, .9, np.sin(ang(p) * 14 + p[:, 2] * 40)) * .4), L["foul2"], ss(.55, .45, np.hypot((ang(p) * .17 / .042) % 1 - .5, (p[:, 2] / .042) % 1 - .5) * 2)))
P.piece("queue", mailler(U(.02, courbe([(0, .19, .57), (0, .30, .60), (0, .40, .70)], [.085, .078, .012]), courbe([(.03, .24, .58), (.05, .34, .63), (.07, .40, .67)], [.05, .04, .008]), courbe([(-.03, .24, .58), (-.05, .34, .62), (-.07, .39, .65)], [.05, .04, .008])), (-.16, .10, .45), (.16, .46, .76), 260), (["bassin", "queue_1"], .06), lambda p, n, L: pelage(p, n, L, mel(L["poil"], L["blanc_"], ss(.32, .37, p[:, 1]))))
main_c(P, .112, 3, 600, peint=lambda p, n, L: pelage(p, n, L, mel(L["noir"], L["poil"], ss(-.2, 1, n[:, 2]) * .30), k=.5))
# souliers de bal
C = A(*P.J["cheville"]); so = I(.012, U(.03, ell((C[0] + .006, -.105, .070), (.100, .168, .080)), ell((C[0], C[1] + .015, .080), (.092, .100, .094)), cone((C[0], C[1], .12), (C[0], C[1], .19), .085, .092)), plan((0, 0, .003), (0, 0, -1))); sm = I(.006, U(.03, ell((C[0] + .006, -.105, .030), (.108, .176, .060)), ell((C[0], C[1] + .015, .03), (.096, .104, .06))), lambda p: np.maximum(p[..., 2] - .030, .003 - p[..., 2]))
def p_so(p, n, L): q = cote(p, C); c = mel(L["soul"], L["soul"] * .55, ss(.15, .03, p[:, 2]) * .5 + usure(p, 16, 3) * .2); c = mel(c, L["blanc_"] if L["motif"] == 0 else L["sem"], ss(.006, -.004, np.hypot(q[:, 0] / 1.0, (p[:, 1] + .02) / 1.6) - .058) * (p[:, 2] > .05) * (p[:, 1] < .03)); c = mel(c, L["sem"], ss(.036, .030, p[:, 2])); c = mel(c, L["soul"] * .35, trait(p[:, 2] - .036, .004)); return mel(c, L["soul"] * .4, trait((p[:, 1] / .032) % 1 - .5, .12) * (np.abs(q[:, 0]) < .035) * (p[:, 1] > -.12) * (p[:, 1] < .02) * (p[:, 2] > .08))
P.piece2("soulier", mailler(so, (.03, -.33, .0), (.32, .19, .23), 520), (["jambe_{c}", "pied_{c}"], .04), p_so, mat=.75)
# ---------------------------------------------------------------- l'accordéon
HX, HY, HZ = .062, .128, .205; XI = BG[0] - HX + .012; NP = 9
def caisse(c, m):
    f = S(.006, U(.012, boite(c, (HX, HY, HZ), .040), *[tore(c + A(m * .058, 0, k * .10), .030, .012, (1, 0, 0)) for k in (-1, 1)]), boite(c + A(m * .02, -HY - .03, 0), (.036, .040, HZ - .045), .01)); return f
def p_caisse(p, n, L, m):
    q = p - (BG if m > 0 else BD); x, y, z = q[:, 0] * m, q[:, 1], q[:, 2]; v = fil_bois(p, (0, 0, 1), 60, 3); c = mel(L["boite"], L["boite2"], v * .35 + ss(.0, -.2, z) * .4); cor = np.maximum(np.abs(y) / HY, np.abs(z) / HZ)
    if L["motif"] == 2: c = mel(c, L["souf2"], etoiles_sur(q, n, 11) * .9)
    c = mel(c, L["or_"], trait(np.maximum(np.abs(y) - HY + .03, np.abs(z) - HZ + .03), .006) * (np.abs(n[:, 0]) > .6)); d = np.hypot(y, z); t = np.arctan2(z, y); c = mel(c, L["or_"], ss(.004, -.002, d - .062 - .016 * np.cos(t * 6)) * (n[:, 0] * m > .6)); c = mel(c, L["boite2"], ss(.030, .026, d) * (n[:, 0] * m > .6)); c = mel(c, L["fleur"], ss(.018, .014, d) * (n[:, 0] * m > .6))
    c = mel(c, L["or_"], (np.abs(x - HX + .012) < .009) * (np.abs(n[:, 0]) < .5) * .9); f = (y < -HY + .045) & (np.abs(x - .02) < .040) & (np.abs(z) < HZ - .04)
    if m < 0:   # clavier
        k = (z + HZ) / .040; t_ = mel(L["touche"], L["touche"] * .72, ss(.03, -.03, x)); t_ = mel(t_, L["boite2"] * .5, trait(k % 1 - .5, .40) * 0 + ss(.44, .48, np.abs(k % 1 - .5))); t_ = mel(t_, L["noir"], ss(.22, .18, np.abs((k + .5) % 1 - .5)) * (x > .018) * (np.floor(k + .5) % 4 > 0)); return np.where(f[:, None], t_, c)
    b = np.hypot(((x - .02) / .026 + .5) % 1 - .5, (z / .034) % 1 - .5); return np.where(f[:, None], mel(L["boite2"] * .7, L["touche"], ss(.34, .28, b)), c)
for m, c, o in ((-1, BD, "arme"), (1, BG, "extra_2")): P.piece("caisse", mailler(caisse(c, m), c - A(.12, .18, .25), c + A(.12, .18, .25), 520), o, lambda p, n, L, m=m: p_caisse(p, n, L, m), mat=.6)
def soufflet():
    K = 12; a = (np.arange(K) + .5) / K * PI2; e = lambda s: np.sign(s) * np.abs(s) ** .42; Y, Z = e(np.cos(a)), e(np.sin(a)); V = []; n = 2 * NP + 1
    for i in range(n): r = .010 if i % 2 else -.022; V += [np.stack([np.full(K, -XI + 2 * XI * i / (n - 1)), BG[1] + Y * (HY - .004 + r), BG[2] + Z * (HZ - .006 + r)], 1)]
    F = [t for i in range(n - 1) for j in range(K) for t in ((i * K + j, i * K + (j + 1) % K, (i + 1) * K + j), (i * K + (j + 1) % K, (i + 1) * K + (j + 1) % K, (i + 1) * K + j))]; V, F = np.vstack(V), np.array(F); N = normales(V, F)
    if ((V - A(0, BG[1], BG[2])) * N * A(0, 1, 1)).sum() < 0: F = F[:, ::-1]; N = -N
    return V, F, N
def w_souf(V): k = np.clip((V[:, 0] + XI) / (2 * XI), 0, 1); return [("arme", 1 - k), ("extra_2", k)]
def p_souf(p, n, L):
    k = (p[:, 0] + XI) / (2 * XI) * NP; f = np.abs(k % 1 - .5) * 2; c = mel(L["souf"], L["souf"] * .42, ss(.35, .95, f)); c = mel(c, L["souf2"], ss(.22, .10, f)); return mel(c, L["or_"], ss(.30, .15, f) * (np.abs(np.abs(p[:, 2] - BG[2]) - HZ + .01) < .03) * .8)
P.piece("soufflet", soufflet(), w_souf, p_souf, occ=.35, mat=.1)
FE = lambda p, n, L, q: mel(mel(L["feu2"], L["feu"], ss(.0, .7, q[:, 1])), np.minimum(L["feu"] * 1.35 + .08, 1), nervures(q) * .6)
for m, c, o in ((-1, BD, "arme"), (1, BG, "extra_2")):
    h = c + A(0, .0, HZ - .01); P.piece("feuillage", colle(*[feuille(h + A(m * a, b, 0), (m * (a * 5 + .35), b * 4 - .15, 1.0), (m * .3, -1, .5), L=l, l=1.25) for a, b, l in ((.02, -.07, .150), (-.02, .02, .185), (.03, .07, .150), (-.03, -.05, .115))]), o, FE); g = h + A(m * .01, -.085, .010); gn = norm(A(m * .2, -.8, .6)); ge = base(gn, A(0, 0, 1))
    P.piece("corolle", colle(*[feuille(g, ge[:, 1] * np.cos(a) + ge[:, 2] * np.sin(a) + gn * .4, gn, L=.070, l=1.5, courbe_=.1) for a in np.arange(6) * PI2 / 6]), o, lambda p, n, L, q: mel(L["fleur"], L["coeur"], ss(.5, .05, q[:, 1]))); P.piece("pistil", bille(g + gn * .014, .019, 8, 5), o, "coeur")
for i, k in enumerate((.22, .42, .62, .80)): x = -XI + 2 * XI * k; P.piece("pousse", feuille(A(x, BG[1] - .02 + .05 * (-1) ** i, BG[2] + HZ - .012), (.25 * (-1) ** i, -.3, 1), (0, -1, .4), L=.135, l=1.2), (lambda V, k=k: [("arme", np.full(len(V), 1 - k)), ("extra_2", np.full(len(V), k))]), FE)
P.a_part = {k: A(0, -1.4, 0) for k in ("caisse", "soufflet", "feuillage", "corolle", "pousse")}; P.ressorts = ["queue_1", "oreille_g", "oreille_d"]
# ---------------------------------------------------------------- gestes : tout passe par l'écart des deux mains
G0 = A(.300, -.335, .825); an = AnimC(P, dict(main_g=G0, main_d=G0 * A(-1, 1, 1) + A(0, 0, .02), arme=(0, 7, 5), extra_2=(0, -7, -5), torse=(-3, 0, -7), tete=(-5, 3, 6), pied_g=(.04, -.06, 0, 0, 14), pied_d=(-.04, .05, 0, 0, 20)), absolus=["arme", "extra_2"], paumes=PR, coude=(.95, .55, -.45))
def ec(f, haut=lambda t: 0.0, av=lambda t: 0.0, ev=lambda t: 0.0, nom="", lev=lambda t: 0.0):
    """Écart f(t) du soufflet, levée, avancée, éventail (caisses qui s'ouvrent), bascule d'un côté."""
    v = lambda g, t: float(np.atleast_1d(g(t))[0]); return {"main_g": lambda t: A(v(f, t), v(av, t), v(haut, t) + v(lev, t)), "main_d": lambda t: A(-v(f, t), v(av, t), v(haut, t) - v(lev, t)), "arme": lambda t: A(0, v(ev, t), 0), "extra_2": lambda t: A(0, -v(ev, t), 0)}
TC = .44; an.course(T=TC, foulee=.58, appui=.34, haut=.17, rebond=.058, penche=12, roulis=9, lacet=9, bassin=-.05, plus={**ec(lambda t: .012 + .022 * np.sin(PI2 * 2 * t / TC + .6), lambda t: -.010 + .028 * np.sin(PI2 * 2 * t / TC + .3), lambda t: -.01, lambda t: 5 * np.sin(PI2 * 2 * t / TC), lev=lambda t: .035 * np.sin(PI2 * t / TC))})
# Tir : le soufflet pincé s'ouvre d'un coup sec, la note part au plus large (0,067 s), puis il se referme en rebondissant
TT = .62; an.clip("tir", TT, {**ec(cles((0, -.085), (.022, -.075), (.067, .150), (.10, .175), (.19, .135), (.33, -.050), (.40, -.030), (.49, .012), (TT, 0)), cles((0, .02), (.067, .07), (.14, .08), (.33, -.02), (.45, .01), (TT, 0)), cles((0, .04), (.067, -.07), (.13, -.07), (.33, .02), (TT, 0)), cles((0, -8), (.067, 16), (.12, 24), (.20, 18), (.34, -8), (.47, 3), (TT, 0))),
    "torse": cles((0, (9, 0, 4)), (.025, (8, 0, 4)), (.067, (-11, 0, 0)), (.13, (-14, 0, 0)), (.33, (7, 0, 0)), (.46, (-2, 0, 0)), (TT, (0, 0, 0))), "tete": cles((0, (8, 0, -3)), (.067, (-7, 0, 0)), (.14, (-13, 0, 0)), (.34, (6, 0, 0)), (.48, (-2, 0, 0)), (TT, (0, 0, 0))), "bassin": cles((0, (0, .03, -.05, 4, 0, 0)), (.067, (0, -.05, .01, -3, 0, 0)), (.15, (0, -.04, .01, -3, 0, 0)), (.34, (0, .01, -.03, 2, 0, 0)), (TT, (0,) * 6)),
    "machoire": cles((0, 0), (.067, 22), (.18, 18), (.32, 2), (TT, 0)), "sourcil": cles((0, (-.008, 10, 0)), (.067, (.020, -6, 0)), (.2, (.020, -6, 0)), (.36, (0, 0, 0)), (TT, (0, 0, 0))), "paupiere": cles((0, (.45, .45)), (.067, (0, 0)), (TT, (0, 0))), "oreille": ressort(.05, (-24, 6, 0), 4, 6), "*etire": cles((0, .95), (.075, 1.05), (.2, 1.01), (.34, .97), (.48, 1.01), (TT, 1))})
# Grand bal : il tasse le soufflet, bondit en tournant, l'ouvre en arc au-dessus de la tête (impact à 0,42 s) et le fait respirer en mesure
SB = 1.15; an.clip("super", SB, {**ec(cles((0, 0), (.18, -.100), (.28, -.095), (.42, .195), (.52, .165), (.62, .195), (.74, .150), (.90, -.06), (1.02, .015), (SB, 0)), cles((0, 0), (.18, -.10), (.28, -.02), (.42, .10), (.52, .13), (.62, .10), (.76, .10), (.92, -.05), (1.03, .01), (SB, 0)), cles((0, 0), (.18, .06), (.42, .04), (.74, .04), (.90, .0), (SB, 0)), cles((0, 0), (.18, -12), (.42, 34), (.52, 26), (.62, 34), (.76, 26), (.92, -8), (SB, 0))),
    "racine": cles((0, (0,) * 6), (.20, (0, 0, 0, 0, 0, 34)), (.24, (0, 0, .02, 0, 0, 20)), (.36, (0, 0, .30, 0, 0, -180)), (.46, (0, 0, .0, 0, 0, -352)), (.52, (0, 0, 0, 0, 0, -362)), (.60, (0, 0, 0, 0, 0, -360)), (SB, (0, 0, 0, 0, 0, -360))), "bassin": cles((0, (0,) * 6), (.18, (0, .04, -.17, 16, 0, 0)), (.25, (0, 0, .02, 0, 0, 0)), (.36, (0, 0, 0, 0, 0, 0)), (.47, (0, .02, -.14, 4, 0, 0)), (.57, (.03, 0, .0, -4, 3, 0)), (.67, (-.03, 0, -.07, -2, -3, 0)), (.78, (0, 0, .0, 0, 0, 0)), (.92, (0, 0, -.06, 5, 0, 0)), (SB, (0,) * 6)),
    "torse": cles((0, (0, 0, 0)), (.18, (24, 0, 12)), (.30, (6, 0, -6)), (.42, (-14, 0, 0)), (.57, (-15, 6, 0)), (.67, (-12, -6, 0)), (.78, (-10, 0, 0)), (.92, (10, 0, 0)), (1.04, (-2, 0, 0)), (SB, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.18, (-6, 0, -16)), (.30, (0, 0, 12)), (.42, (-16, 0, 0)), (.57, (-14, 10, 0)), (.67, (-14, -10, 0)), (.80, (-8, 0, 0)), (.94, (6, 0, 0)), (SB, (0, 0, 0))),
    "pied_g": cles((0, (0,) * 5), (.20, (.03, 0, 0, 0, 0)), (.26, (.02, 0, .02, 34, 0)), (.36, (-.03, -.02, .16, 10, 0)), (.46, (.07, -.02, 0, 0, 6)), (.88, (.07, -.02, 0, 0, 6)), (.96, (.03, -.01, .05, 4, 2)), (1.05, (0,) * 5), (SB, (0,) * 5)), "pied_d": cles((0, (0,) * 5), (.20, (-.03, 0, 0, 0, 0)), (.26, (-.02, 0, .02, 34, 0)), (.36, (.03, .02, .10, 34, 0)), (.46, (-.07, .0, 0, 0, 6)), (.80, (-.07, .0, 0, 0, 6)), (.88, (-.03, .0, .05, 4, 2)), (.97, (0,) * 5), (SB, (0,) * 5)),
    "machoire": cles((0, 0), (.18, 3), (.42, 28), (.74, 24), (.90, 4), (SB, 0)), "sourcil": cles((0, (0, 0, 0)), (.18, (-.010, 14, 0)), (.42, (.028, -8, 0)), (.76, (.024, -6, 0)), (SB, (0, 0, 0))), "paupiere": cles((0, (0, 0)), (.18, (.5, .5)), (.36, (.2, .2)), (.44, (.75, .75)), (.72, (.75, .75)), (.86, (0, 0)), (SB, (0, 0))), "oreille": som(ressort(.24, (26, 8, 0), 3, 5), ressort(.46, (-26, 6, 0), 4, 5)), "*etire": cles((0, 1), (.18, .90), (.30, 1.07), (.42, 1.04), (.47, .90), (.57, 1.04), (.67, .97), (.78, 1.02), (.92, .97), (SB, 1))})
# Émote « java » : hanche, talon, hanche, pointe ; le soufflet respire en mesure et la tête suit
TE = 2.4; w = lambda n, t, d=0.0: np.sin(PI2 * n * (t / TE - d)); bt = lambda t, d=0.0: np.cos(PI2 * 4 * (t / TE - d))
def tal(m):
    def f(t): u = (t / TE * 2 + (0 if m > 0 else .5)) % 1; h = np.sin(np.pi * u / .5) if u < .5 else 0; return A(m * .05 * h, -.17 * h, .085 * h * abs(np.cos(np.pi * u / .5)) + .012 * h, -32 * h * (np.sin(np.pi * u / .5) > .25) * ss(.25, .6, h), 10 * h)
    return f
an.clip("emote", TE, {**ec(lambda t: .055 + .095 * w(2, t, .05), lambda t: .02 + .02 * bt(t, .1), lambda t: -.02, lambda t: 10 + 13 * w(2, t, .08), lev=lambda t: .055 * w(1, t, .1)), "bassin": lambda t: A(-.050 * w(2, t, -.01), 0, -.045 + .026 * bt(t, .12), 2, -5 * w(2, t), 7 * w(1, t)), "torse": lambda t: A(1.5 + 3 * bt(t, .15), 6 * w(2, t, .04), 9 * w(1, t, .05)), "tete": lambda t: A(-3 - 5 * bt(t, .18), -11 * w(2, t, .09), 12 * w(1, t, .08)),
    "pied_g": tal(1), "pied_d": tal(-1), "oreille": lambda t: A(11 * bt(t, .3), 6 * w(2, t, .2), 0), "machoire": lambda t: A(12 + 8 * bt(t, .1)), "paupiere": lambda t: A(.12, .12) + A(.62, .62) * ss(.2, .9, w(1, t, .1)), "sourcil": lambda t: A(.012 + .010 * bt(t), -5, 5 * w(1, t)), "*etire": lambda t: A(1 + .016 * bt(t, .14))}, True)
calme = {"=arme": lambda t: A(0, 7, 5), "=extra_2": lambda t: A(0, -7, -5)}; J = 1.3 + .2 * 1.2
def pose_(f, h, a, e): v = lambda g, t: float(np.atleast_1d(g(t))[0]); return {"=main_g": lambda t: G0 + A(v(f, t), v(a, t), v(h, t)), "=main_d": lambda t: (G0 + A(v(f, t), v(a, t), v(h, t))) * A(-1, 1, 1), "=arme": lambda t: A(0, 7 + v(e, t), 5), "=extra_2": lambda t: A(0, -7 - v(e, t), -5)}
z0 = lambda t: 0.0; u_ = lambda *k: cles(*[(a * J, b) for a, b in k])
gestes_base(an, 1.2, attente=2.8, leve=(-.36, -.2, 1.2), joie=1.0, plus={
    "attente": {**pose_(lambda t: .022 + .022 * np.sin(PI2 * t / 1.4), lambda t: .008 * np.sin(PI2 * t / 1.4 - 1), z0, lambda t: 4 * np.sin(PI2 * t / 1.4 - .3)), "pied_d": lambda t: A(0, 0, 0, 0, 0) + A(0, 0, 0, -13, 0) * max(0, np.sin(PI2 * 2 * t / 1.4)) * ss(0, .2, t)},
    "menu": {**pose_(cles((0, .02), (.5, .07), (1.0, -.02), (1.5, .08), (2.0, -.02), (2.5, .06), (3.1, -.03), (3.7, .05), (4.2, .02)), lambda t: .012 * np.sin(PI2 * 2 * t / 4.2), z0, cles((0, 0), (.5, 9), (1.0, -5), (1.5, 11), (2.0, -5), (2.5, 8), (3.1, -5), (3.7, 6), (4.2, 0))), "pied_d": lambda t: A(0, 0, 0, -14, 0) * max(0, np.sin(PI2 * 7 * t / 4.2))},
    "victoire": {**pose_(u_((0, .06), (.15, -.09), (.33, .19), (.45, .17), (.64, -.05), (.82, .11), (1, .06)), u_((0, .02), (.15, -.09), (.33, .13), (.47, .12), (.66, -.05), (.82, .06), (1, .02)), u_((0, 0), (.33, .05), (.66, 0), (1, 0)), u_((0, 8), (.15, -10), (.33, 32), (.47, 28), (.66, -8), (.82, 14), (1, 8)))},
    "defaite": {**pose_(lambda t: -.055 + .012 * np.sin(PI2 * t / 2.6), lambda t: -.15 + .01 * np.sin(PI2 * t / 2.6), lambda t: .02, lambda t: -16)}, "apparition": {**pose_(cles((0, .15), (.2, .13), (.30, -.085), (.46, .06), (.62, -.01), (.8, 0)), cles((0, .20), (.2, .17), (.30, -.07), (.48, .03), (.8, 0)), z0, cles((0, 30), (.2, 26), (.30, -10), (.48, 8), (.8, 0)))},
    "touche": {"=arme": A(0, 7, 5), "=extra_2": A(0, -7, -5)}, "ko": {"racine": cles((0, (0,) * 6), (.24, (0,) * 6), (.36, (0, 0, .13, 0, 0, 0)), (.46, (0, 0, .07, 0, 0, 0)), (1, (0, 0, .03, 0, 0, 0))), **pose_(cles((0, 0), (.12, .06), (.30, .19), (.46, .10), (.55, .16), (.70, .12), (1, .11)), cles((0, 0), (.12, .04), (.34, .16), (.50, -.06), (1, -.08)), cles((0, 0), (.3, -.02), (.5, .04), (1, .045)), cles((0, 0), (.3, 26), (.5, 8), (.6, 20), (1, 14)))},
    "depot": {**pose_(cles((0, 0), (.10, -.07), (.24, .15), (.38, -.02), (.5, 0)), cles((0, 0), (.24, -.05), (.5, 0)), cles((0, 0), (.10, .05), (.24, -.07), (.5, 0)), cles((0, 0), (.10, -8), (.24, -24), (.40, 4), (.5, 0)))}})
if __name__ == "__main__": livrer_c(P, an, traverse=[("accordéon", ("caisse", "soufflet"), U(.04, tete, cp), "torse", .015), ("accordéon", ("caisse", "soufflet"), tete, "tete", .015)])
