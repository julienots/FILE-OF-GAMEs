from gestes_plus import *
FIN[0] = .60   # budget de triangles
P = Perso("nacre", 1.74)
RB = rot(-9, 24, 0); CB = A(-.02, .375, 1.10)   # planche en travers du dos
squelette(P, bassin=.46, torse=.60, cou=.97, sommet=1.60, epaule=(.195, .01, .875), coude=(.35, .03, .71), poignet=(.46, -.03, .57), main=.16, hanche=(.13, .01, .42), genou=(.15, -.03, .25), cheville=(.165, .03, .09), pointe=.24,
    oeil=(.152, -.232, 1.315), sourcil=(.155, -.33, 1.46), oreille=((.29, .05, 1.36), (.40, .07, 1.46)), queue=[(0, .13, .42), (0, .36, .30), (0, .60, .21), (0, .88, .20)], machoire=((0, -.16, 1.10), (0, -.36, 1.06)),
    extra_1=("torse", (0, .20, .92), (0, .34, .62)), extra_2=("tete", (.02, -.06, 1.53), (.16, -.24, 1.70)), canon=(0, -.66, .085))
P.palettes = [   # nacre ; abysses ; corail
    dict(poil=hexa("7d5a48"), poil2=hexa("4c342f"), fonce=hexa("3a2628"), creme=hexa("f3dcc0"), nez=hexa("2a1a20"), iris=hexa("1f9fc4"), blanc=hexa("fffdf6"), cil=hexa("2a1a1e"), meche=hexa("ffd166"), meche2=hexa("e08a34"), chemise=hexa("18aebf"), chemise2=hexa("0c6f8e"), fleur=hexa("fff3d8"), coeur=hexa("ffc53a"), short=hexa("ff6a50"), short2=hexa("c23a48"), conque=hexa("ffb884"), conque2=hexa("c9523e"), rose=hexa("ff7f9a"), rose2=hexa("c83a72"), eau=hexa("4fe6f2"), planche=hexa("fff0d2"), bande=hexa("ff6a50"), bande2=hexa("18aebf"), corde=hexa("f2d9a8"), coquille=hexa("fff4e6"), langue=hexa("e8606a"), motif=0),
    dict(poil=hexa("2b5a86"), poil2=hexa("17315f"), fonce=hexa("10204a"), creme=hexa("8fe0e6"), nez=hexa("0c1230"), iris=hexa("ffb02e"), blanc=hexa("fffdf6"), cil=hexa("0a1434"), meche=hexa("5cffd0"), meche2=hexa("12a0a8"), chemise=hexa("2a1c56"), chemise2=hexa("170f38"), fleur=hexa("4ff0ff"), coeur=hexa("ff5fd0"), short=hexa("0f8f9a"), short2=hexa("0a4f68"), conque=hexa("8a6fe0"), conque2=hexa("43309a"), rose=hexa("5cffe0"), rose2=hexa("148fa8"), eau=hexa("7affea"), planche=hexa("1a1440"), bande=hexa("4ff0ff"), bande2=hexa("ff5fd0"), corde=hexa("5cffd0"), coquille=hexa("d6c9ff"), langue=hexa("ff7ab0"), motif=1),
    dict(poil=hexa("e2a9ae"), poil2=hexa("b8708c"), fonce=hexa("8a4468"), creme=hexa("f6dccf"), nez=hexa("7a3350"), iris=hexa("9a5fd8"), blanc=hexa("fffdf6"), cil=hexa("5a2440"), meche=hexa("ff6f8f"), meche2=hexa("c8326a"), chemise=hexa("ffe27a"), chemise2=hexa("f2a53c"), fleur=hexa("ff6f8f"), coeur=hexa("ffffff"), short=hexa("6fcfa4"), short2=hexa("2f8f7a"), conque=hexa("a4dccd"), conque2=hexa("3f9a94"), rose=hexa("ffb36a"), rose2=hexa("e0603a"), eau=hexa("a8f4ff"), planche=hexa("ff8fa6"), bande=hexa("fff4ea"), bande2=hexa("6fcfa4"), corde=hexa("8a5f4a"), coquille=hexa("ffd9e2"), langue=hexa("e8606a"), motif=2)]
def motifs(p, n, L, e=13.0):
    """Tissu : hibiscus (0), écailles de vague (1), étoiles de mer (2)."""
    a = np.arctan2(p[:, 0], -p[:, 1]); u, v = a * e * .19 + 40, p[:, 2] * e + 40; m = L["motif"]
    if m == 1:
        r = np.floor(v * 1.25); x = (u * 1.25 + .5 * (r % 2)) % 1 - .5; y = v * 1.25 - r; d = np.hypot(x, y - .05); return ss(.07, .03, np.abs(d - .50)) + ss(.06, .02, np.abs(d - .28)), d * 0
    iu, iv = np.floor(u), np.floor(v); h = np.sin(iu * 127.1 + iv * 311.7) * 43758.5; h -= np.floor(h); x, y = u - iu - .5 - (h - .5) * .16, v - iv - .5 - ((h * 7) % 1 - .5) * .16; an_ = np.arctan2(y, x) + h * 6.28; d = np.hypot(x, y)
    if m == 0: return ss(.03, -.03, d - .30 - .13 * np.abs(np.cos(an_ * 2.5)) ** .7 + .13), ss(.13, .08, d)
    return ss(.03, -.03, d - .20 - .15 * np.cos(an_ * 5)), ss(.07, .03, d)

# ---------------------------------------------------------------- tête large et plate de loutre
sc = (.152, -.232, 1.315)
crane = U(.10, ell((0, .01, 1.30), (.340, .295, .255)), miroir(ell((.17, -.08, 1.16), (.185, .185, .135))))
babines = miroir(ell((.072, -.295, 1.145), (.100, .100, .078)))
museau = U(.05, babines, ell((0, -.27, 1.20), (.085, .11, .075)))
touffes = miroir(U(.03, courbe([(.30, .0, 1.18), (.385, .04, 1.14), (.445, .09, 1.15)], [.08, .05, .010]), courbe([(.26, .02, 1.08), (.345, .07, 1.03), (.40, .13, 1.02)], [.075, .045, .010])))
bouche_ = courbe([(-.150, -.225, 1.120), (-.075, -.340, 1.066), (0, -.365, 1.092), (.080, -.340, 1.064), (.168, -.205, 1.140)], [.006, .013, .012, .015, .008]); cavite = ell((0, -.24, 1.075), (.075, .11, .030))
tete = S(.016, S(.03, U(.03, U(.05, U(.04, crane, museau), touffes), crane), miroir(ell(sc, (.118, .125, .134)))), bouche_, cavite)
def p_tete(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n, 30); c = mel(L["poil"], L["poil2"], ss(1.36, 1.56, z + .03 * m) * .7 + ss(.12, .32, y) * .4 + .14 * ss(.1, .8, m))
    cr = ss(1.245, 1.215, z - .12 * ss(.08, .30, x) + .05 * ss(.33, .45, x) + .008 * np.sin(x * 62)) * ss(.10, .02, y); c = mel(c, L["creme"], cr); c = mel(c, L["creme"] * A(1.02, .97, .95), ss(.02, -.01, babines(p)))
    c = mel(c, L["poil2"], (1 - ss(.030, .060, np.hypot(x - .150, (z - 1.455) * 1.6))) * (y < 0) * .0); c = mel(c, L["langue"] * A(1, .85, .85) + .12, (1 - ss(.02, .08, np.hypot(x - .268, (z - 1.17) * 1.3))) * (y < 0) * .40)
    if L["motif"] == 1: c = mel(c, L["fleur"], (etoiles(np.arctan2(p[:, 0], y) * 4, z * 14, 2, .55) * (z > 1.42)) + (1 - ss(.012, .018, np.hypot(x - .262, z - 1.215))) + (1 - ss(.009, .014, np.hypot(x - .295, z - 1.250))))
    for i in range(4): c = mel(c, L["fonce"], (1 - ss(.006, .011, np.hypot(x - .055 - .030 * (i % 2) - .02 * (i > 1), z - 1.150 + .024 * (i - 1.2)))) * (y < -.28) * .8)
    c = mel(c, L["cil"], ss(.008, -.003, bouche_(p)) * (y < -.18)); return mel(c, L["langue"] * .38, ss(.010, .0, cavite(p)))
P.piece("tete", mailler(tete, (-.50, -.46, .96), (.50, .38, 1.62), 2500), "tete", p_tete)
P.piece("truffe", mailler(U(.018, ell((0, -.385, 1.222), (.036, .034, .026)), miroir(ell((.030, -.375, 1.236), (.034, .032, .024)))), (-.09, -.44, 1.17), (.09, -.32, 1.28), 150), "tete", "nez", mat=.9)
mach = S(.010, U(.03, cone((0, -.14, 1.055), (0, -.275, 1.050), .085, .052), ell((0, -.17, 1.05), (.12, .09, .045))), ell((0, -.25, 1.088), (.066, .10, .028)))
P.piece("machoire", mailler(mach, (-.18, -.4, .94), (.18, -.02, 1.14), 320), "machoire", lambda p, n, L: mel(L["creme"], mel(L["langue"], L["langue"] * .5, ss(-.24, -.16, p[:, 1])), ss(.25, .6, n[:, 2]) * (np.hypot(p[:, 0] / .07, (p[:, 1] + .25) / .10) < 1.02)))
P.piece("dents", mailler(U(.004, *[boite((x, -.330, 1.072), (.020, .012, .020), .009, rot(-6, 0, 0)) for x in (-.021, .021)]), (-.07, -.38, 1.02), (.07, -.28, 1.12), 130), "tete", "blanc", mat=.8, occ=.35)
for s in (-1, 1):
    for i, dz in enumerate((.028, .0, -.030)): P.piece("moustache", tube([(s * .135, -.335, 1.150 + dz * .7), (s * .27, -.36, 1.155 + dz * 1.6), (s * .395, -.31, 1.145 + dz * 2.8)], [.0085, .007, .002], 4, 3), "tete", "creme", occ=.3)
oeil(P, sc, .126, ouvert=50, penche=3, sx=.94, gros=.66, pup=.36, regard=(-.08, .0), paup=lambda p, n, L: np.broadcast_to(L["poil"], p.shape))
P.piece2("cils", mailler(U(.004, *[courbe([(.262 - .02 * i, -.262, 1.375 + .022 * i), (.306 - .018 * i, -.288, 1.402 + .024 * i), (.330 - .012 * i, -.286, 1.436 + .020 * i)], [.013, .010, .003]) for i in range(2)]), (.18, -.36, 1.32), (.38, -.18, 1.52), 150), "paupiere_{c}", "cil")
sourcil(P, [(.072, 1.458), (.150, 1.492), (.240, 1.476)], [.014, .024, .009], sur=U(.02, tete, miroir(ell(sc, .134))), e=.012)
ore = S(.014, ell((.318, .045, 1.395), (.070, .045, .075), rot(0, 38, 14)), ell((.335, -.005, 1.405), (.040, .034, .046), rot(0, 38, 14)))
P.piece2("oreille", mailler(ore, (.2, -.06, 1.28), (.44, .14, 1.52), 230), (["tete", "oreille_{c}"], .04), lambda p, n, L: mel(mel(L["poil2"], L["poil"], .4), L["langue"] * .8 + .1, ss(.3, .7, -n[:, 1]) * (np.hypot(np.abs(p[:, 0]) - .335, p[:, 2] - 1.405) < .044) * .7))
# mèches blondies par le sel
mec = U(.018, courbe([(-.09, .02, 1.53), (-.03, -.10, 1.64), (.10, -.21, 1.665), (.20, -.24, 1.615)], [.085, .078, .048, .008]), courbe([(-.02, .06, 1.53), (.06, -.02, 1.67), (.19, -.10, 1.70), (.28, -.11, 1.655)], [.085, .070, .042, .008]), courbe([(-.10, .08, 1.51), (-.06, .10, 1.63), (.03, .08, 1.71)], [.085, .058, .010]), courbe([(-.08, -.04, 1.50), (-.03, -.21, 1.575), (.06, -.31, 1.565), (.12, -.32, 1.525)], [.065, .052, .032, .007]), courbe([(-.13, .02, 1.51), (-.19, .0, 1.61), (-.20, -.07, 1.665)], [.065, .042, .008]), courbe([(.02, .14, 1.50), (.03, .22, 1.58), (.0, .28, 1.59)], [.07, .045, .008]))
P.piece("meches", mailler(mec, (-.30, -.40, 1.36), (.36, .34, 1.78), 900), (["tete", "extra_2"], .06), lambda p, n, L: mel(mel(L["meche2"], L["meche"], ss(1.50, 1.62, p[:, 2])), L["meche"] * 1.15 + .06, ss(.3, .9, np.sin((p[:, 1] + p[:, 0] * .5) * 70 + p[:, 2] * 20)) * .4), mat=.35)

# ---------------------------------------------------------------- corps
cp = corps(P, ((0, -.01, .58), (.195, .170, .185)), ((0, .0, .82), (.180, .145, .145)), bras=(.074, .064, .060), jambes=(.105, .085, .070), plus=(cone((0, .01, .90), (0, .0, 1.08), .105, .12),)); tor = U(.05, ell((0, -.01, .58), (.195, .170, .185)), ell((0, .0, .82), (.180, .145, .145)))
E_, C_, M_ = (A(*P.J[k]) for k in ("epaule", "coude", "poignet")); ub = norm(C_ - E_)
def rch(p):   # chemise ouverte, manches courtes
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); x, y, z = q[..., 0], q[..., 1], q[..., 2]; bras = x > .245
    bas_ = np.where(bras, -1, .505 - .045 * ss(-.05, .16, y) + .02 * np.sin(x * 30) - z); ouv = np.where(y < 0, .050 + .055 * ss(.62, .5, z) + .075 * ss(.80, .92, z) - x, -1); return np.maximum.reduce([bas_, ouv, (q - E_) @ ub - .165, z - .955])
def rsh(p): return np.maximum(p[..., 2] - .535, .285 + .012 * np.sin(np.arctan2(p[..., 1], np.abs(p[..., 0]) - .14) * 3) - p[..., 2])
che = coquille(cp, .034, rch, .014); sho = coquille(cp, .024, rsh, .012)
def p_corps(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = poils(p, n, 30); c = mel(L["poil"], L["poil2"], ss(.2, .9, m) * .25 + ss(.02, .15, y) * .3); c = mel(c, L["creme"], ss(.135, .110, x - .015 * np.sin(z * 55)) * (y < 0) * (z > .3)); return mel(c, L["fonce"], ss(.21, .18, z + .01 * np.sin(np.arctan2(y, x - .15) * 6)))
P.piece("corps", mailler(rentre(rentre(cp, rch), rsh), (-.56, -.26, .03), (.56, .26, 1.14), 1650), OS_CORPS, p_corps)
def p_che(p, n, L):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; r = rch(p); c = mel(L["chemise"], L["chemise2"], ss(.80, .50, z) * .55); f, h = motifs(p, n, L); c = mel(c, L["fleur"], f * (r < -.02) * .95); c = mel(c, L["coeur"], h * (r < -.02)); c = mel(c, L["fleur"], ss(-.022, -.014, r) * .9); return mel(c, L["chemise2"] * .8, ss(.012, .004, cp(p)))
P.piece("chemise", mailler(che, (-.46, -.27, .40), (.46, .28, 1.02), 1250), OS_CORPS, p_che, mat=.15)
def p_sho(p, n, L):
    z = p[:, 2]; a = np.arctan2(p[:, 1], np.abs(p[:, 0]) - .13); c = mel(L["short"], L["short2"], ss(.44, .28, z) * .6); w = z - .355 - .018 * np.sin(a * 4); c = mel(c, L["fleur"], ss(.020, .015, np.abs(w))); return mel(c, L["fleur"] * .95, ss(.500, .507, z))
P.piece("short", mailler(sho, (-.34, -.27, .22), (.34, .27, .60), 820), OS_CORPS, p_sho, mat=.15)
P.piece("cordon", mailler(U(.006, *[courbe([(0, -.212, .525), (s * .035, -.232, .50), (s * .05, -.228, .43)], [.011, .010, .009]) for s in (-1, 1)], miroir(ell((.028, -.222, .535), (.026, .010, .016)))), (-.09, -.27, .39), (.09, -.18, .58), 150), "bassin", "corde")
# collier de coquillages
nk = [];
for i in range(9): a = np.radians(-72 + 18 * i); q = A(*face(U(.02, che, cp), np.sin(a) * .155, .885 - .115 * np.cos(a) ** 1.3, .012)); nk.append((q, i))
for q, i in nk:
    if i == 4: continue
    P.piece("perle", bille(q, (.026, .020, .024), 8, 6), "torse", ("coquille", "rose", "coquille", "eau", "", "eau", "coquille", "rose", "coquille")[i], mat=.8)
q = nk[4][0] + A(0, -.008, -.022)
def pect(p): d = p - q; a = np.arctan2(d[..., 0], d[..., 2] + .045); return ell(q, (.060, .020, .055))(p) + .004 * np.cos(a * 11)
P.piece("pectoral", mailler(pect, q - .08, q + .08, 240), "torse", lambda p, n, L: (lambda a, r: mel(mel(L["coquille"], L["rose"], ss(.05, .10, r)), L["rose2"], ss(-.5, -.95, np.cos(a * 11)) * .6))(np.arctan2(p[:, 0] - q[0], p[:, 2] - q[2] + .045), np.hypot(p[:, 0] - q[0], p[:, 2] - q[2] + .045)), mat=.8)
P.piece("collier", tube([tuple(k + A(0, .008, 0)) for k, _ in nk], [.008] * 9, 5, 2), "torse", "corde")
# membres
f, b, h = poing(P, .114); P.piece2("main", mailler(f, b, h, 560), "main_{c}", lambda p, n, L: mel(L["fonce"], L["poil2"], ss(.3, 1, n[:, 2]) * .5))
C = A(*P.J["cheville"]); pal = [ell((C[0], .03, .06), (.078, .09, .062))] + [courbe([(C[0], .0, .05), (C[0] + s * .055, -.12, .045), (C[0] + s * .095, -.235, .028)], [.055, .046, .034]) for s in (-1, 0, 1)] + [ell((C[0], -.13, .024), (.105, .105, .020))]
P.piece2("palme", mailler(I(.012, U(.018, *pal), plan((0, 0, .003), (0, 0, -1))), (.0, -.31, -.02), (.33, .16, .15), 460), "pied_{c}", lambda p, n, L: mel(mel(L["fonce"], L["poil2"], ss(.034, .055, p[:, 2]) * .7), L["fonce"] * .6, ss(.02, .008, p[:, 2])))
que = courbe([(0, .10, .47), (0, .22, .36), (0, .44, .265), (0, .68, .205), (0, .92, .215)], [.115, .115, .100, .072, .016], ((0, .3, 1), .72))
P.piece("queue", mailler(que, (-.18, -.0, .06), (.18, 1.0, .64), 520), ["bassin", "queue_1", "queue_2", "queue_3"], lambda p, n, L: (lambda m: mel(mel(L["poil"], L["poil2"], ss(.4, .85, p[:, 1]) + .15 * m), L["creme"], ss(.0, -.6, n[:, 2]) * .35 + (L["motif"] == 1) * ss(.3, .7, np.sin(p[:, 1] * 38)) * .0))(ss(0, .9, poils(p, n, 30))))
# ---------------------------------------------------------------- planche de surf en travers du dos
LB, WB = .76, .185; RL = (LB * LB + WB * WB) / (2 * WB)
def loc(p): q = (p - CB) @ RB; q = q.copy(); q[..., 1] = q[..., 1] - .13 * np.clip(q[..., 2] + .1, 0, 1) ** 2; return q
def pla(p):
    q = loc(p); lame = np.hypot(np.abs(q[..., 0]) + RL - WB, np.clip(q[..., 2] + .06, 0, 9) * 1.0 + np.clip(-(q[..., 2] + .06), 0, 9) * .62) - RL; d = np.maximum(lame, -.60 - q[..., 2]); a = d + .022; b = np.abs(q[..., 1]) - .022 + .022; return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - .024
def p_pla(p, n, L):
    q = loc(p); x, z = q[:, 0], q[:, 2]; c = mel(L["planche"], L["planche"] * .85, ss(.1, -.6, z)); dos = q[:, 1] > 0; s = 1.0
    v = z * .9 + np.abs(x) * .9; c = mel(c, L["bande"], ss(.008, -.004, np.abs(v - .30) - .055)); c = mel(c, L["bande2"], ss(.008, -.004, np.abs(v - .165) - .035)); w = x - .045 * np.sin(z * 9 + 1); c = mel(c, L["bande2"], ss(.02, .012, np.abs(w)) * (v < .10) * (z > -.55)); c = mel(c, L["bande"], ss(-.40, -.41, z) * ss(.016, .008, np.abs((z * 14) % 1 - .5) / 14 - .012) * .9)
    f, h = motifs(np.stack([x * 1.0, np.full_like(x, -.2), z], 1), n, L, 8.5); c = mel(c, L["fleur"] if L["motif"] else L["bande"], f * (v > .38) * .8); return mel(c, L["corde"] * .8, ss(.009, .004, np.abs(q[:, 1])) * (pla(p) > -.004) * .5)
P.piece("planche", mailler(pla, CB - A(.42, .30, .76), CB + A(.52, .36, .84), 900), "extra_1", p_pla, mat=.85)
for x, l in ((-.10, .06), (.10, .06), (0, .09)): k0 = CB + RB @ A(x, .020, -.42); P.piece("aileron", mailler(courbe([k0, k0 + RB @ A(x * .15, .06, -.02), k0 + RB @ A(x * .25, l + .01, -.060)], [.075, .052, .018], (RB @ A(1, 0, 0), .20)), k0 - .13, k0 + .16, 100), "extra_1", "bande", mat=.7)
nb = norm(A(.36, 0, .42)); ban = I(.006, gonfle(U(.02, tor, che), .012), lambda p: np.abs((p - A(-.01, 0, .72)) @ nb) - .017); ban = I(.006, ban, lambda p: np.abs(p[..., 0]) - .215)
P.piece("sangle", mailler(ban, (-.26, -.26, .46), (.26, .26, 1.0), 380), ["torse", "bassin"], lambda p, n, L: mel(L["corde"], L["corde"] * .6, ss(.0, .8, np.sin((p @ A(.75, .5, -.65)) * 150))))
# ---------------------------------------------------------------- conque-canon
O = P.p_arme; X = lambda x, y, z: tuple(O + A(x, y, z)); ZC = .085
def spire(p):
    q = p - A(*X(0, 0, ZC)); a = np.arctan2(q[..., 2], q[..., 0]); y = q[..., 1] + a / PI2 * .105; r = np.hypot(q[..., 0], q[..., 2]); Y = [-.42, -.30, -.20, -.10, .0, .10, .20, .30, .40, .47]; Rr = [.150, .190, .205, .190, .150, .112, .078, .048, .022, .002]
    e = np.interp(y, Y, Rr); u = (y / .105) % 1; e = e + .016 * np.clip(1 - np.abs(u - .35) / .35, 0, 1) * (e > .03) - .012 * np.exp(-((u - .92) / .10) ** 2); return (r - e) * .72
lev = U(.03, cone(X(0, -.36, ZC), X(0, -.55, ZC), .155, .235), ell(X(.13, -.49, ZC + .03), (.22, .11, .21), rot(0, 12, -14)))
def bord(p): q = p - A(*X(.03, 0, ZC)); a = np.arctan2(q[..., 2], q[..., 0]); return q[..., 1] + .60 + .022 * np.sin(a * 6 + 1) - .03 * np.cos(a)
trou = U(.05, ell(X(.02, -.60, ZC), (.150, .19, .140)), cone(X(0, -.40, ZC), X(.05, -.67, ZC + .005), .10, .20))
pointes = [courbe([X(np.cos(a) * .17, -.23, ZC + np.sin(a) * .17), X(np.cos(a) * .245, -.21, ZC + np.sin(a) * .245), X(np.cos(a) * .305, -.165, ZC + np.sin(a) * .305)], [.045, .032, .008]) for a in np.radians([-20, 25, 65, 105, 150, 195])]
con = S(.012, U(.025, S(.02, U(.04, spire, lev), lambda p: bord(p)), *pointes), trou)
def p_con(p, n, L):
    q = p - A(*X(0, 0, ZC)); a = np.arctan2(q[:, 2], q[:, 0]); y = q[:, 1] + a / PI2 * .105; u = (y / .105) % 1; c = mel(L["conque"], L["conque2"], ss(.60, .92, u) * .75 * (q[:, 1] > -.36)); c = mel(c, L["conque2"], ss(.45, .9, np.sin(a * 13 + 2 * np.sin(q[:, 1] * 30))) * ss(.3, .6, u) * .45); c = mel(c, L["coquille"], ss(.235, .29, np.hypot(q[:, 0], q[:, 2])) * (q[:, 1] > -.32) * .9)
    d = trou(p); c = mel(c, L["coquille"], ss(.055, .030, d) * (q[:, 1] < -.44)); r = mel(L["rose"], L["rose2"], ss(-.56, -.44, q[:, 1])); r = mel(r, L["coquille"], ss(.8, 1, np.sin(a * 16)) * .25); return mel(c, r, ss(.014, .004, d))
P.piece("conque", mailler(con, X(-.36, -.70, ZC - .36), X(.38, .52, ZC + .36), 2300), "arme", p_con, mat=.85)
P.piece("eau", mailler(U(.03, ell(X(.02, -.49, ZC), (.115, .045, .110)), ell(X(.05, -.52, ZC + .03), (.045, .035, .045)), ell(X(-.03, -.52, ZC - .035), (.035, .03, .035))), X(-.14, -.60, ZC - .15), X(.18, -.42, ZC + .15), 230), "arme", lambda p, n, L: np.clip(mel(L["eau"], L["eau"] * .75 + .25, ss(.2, .9, n[:, 2] - n[:, 1] * .4)), 0, 1), mat=1.0, emi=.75, occ=0)
P.ressorts = ["oreille_g", "oreille_d", "queue_1", "queue_2", "queue_3", "extra_1", "extra_2"]

# ---------------------------------------------------------------- gestes
an = AnimPlus(P, dict(main_d=(-.30, -.19, .64), main_g=(.18, -.30, .68), arme=(2, 0, 22), prise=1, torse=(-2, 0, -8), tete=(-8, 0, 7), pied_g=(.03, -.05, 0, 0, 12), pied_d=(-.03, .05, 0, 0, 18), paupiere=(.10, .10)), prise_g=O + A(.06, -.30, -.115))
an.course(T=.44, foulee=.56, appui=.34, haut=.125, rebond=.045, penche=11, roulis=8, lacet=12, bassin=-.045, plus={"arme": onde((3, 0, 5), .44), "extra_1": lambda t: A(-5 + 4 * np.sin(PI2 * t / .22 + 1), 5 * np.sin(PI2 * t / .44), 0), "extra_2": lambda t: A(-14 + 12 * np.sin(PI2 * t / .22 + 1.5), 0, 6 * np.sin(PI2 * t / .44)), "queue": A(8, 0, 0)})
# Jet : la conque se cale, crache à 0,067 s et la repousse d'un pas de buste
vm, va = A(.03, -.09, .08), A(-4, 0, -22)
an.clip("tir", .48, {"main_d": som(cles((0, vm * .7), (.033, vm), (.27, vm), (.48, (0, 0, 0))), ressort(.05, (0, .17, .05), 4.4, 8, .035)), "arme": som(cles((0, va * .7), (.033, va), (.27, va), (.48, (0, 0, 0))), ressort(.05, (-20, 0, 4), 4.4, 8, .045)), "torse": som(cles((0, (4, 0, 4)), (.033, (8, 0, 9)), (.27, (3, 0, 8)), (.48, (0, 0, 0))), ressort(.05, (-19, 0, -8), 4.2, 8, .045)), "tete": som(cles((0, (0, 0, 0)), (.04, (3, 0, -5)), (.27, (0, 0, -4)), (.48, (0, 0, 0))), ressort(.07, (12, -5, 6), 4.2, 8, .05)),
    "paupiere": cles((0, (.1, .1)), (.06, (.5, .7)), (.2, (.2, .3)), (.48, (0, 0))), "sourcil": cles((0, (0, 0, 0)), (.05, (-.012, 10, 0)), (.48, (0, 0, 0))), "machoire": cles((0, 0), (.07, 16), (.24, 6), (.48, 0)), "oreille": ressort(.05, (24, 0, 0), 4, 7), "extra_2": ressort(.05, (30, 0, 0), 3.6, 5), "extra_1": ressort(.05, (-10, 0, 0), 4, 6), "queue": ressort(.05, (-16, 0, 0), 4, 6)})
# Déferlante : elle s'enroule vers l'arrière, puis balaie en se fendant ; la vague part à 0,30 s
SB = .95
an.clip("super", SB, {"bassin": cles((0, (0,) * 6), (.20, (0, .07, -.11, 6, 0, -22)), (.30, (0, -.10, -.09, 10, 0, 12)), (.55, (0, -.09, -.08, 8, 0, 10)), (.72, (0, 0, .0, 0, 0, 0)), (SB, (0,) * 6)), "torse": cles((0, (0, 0, 0)), (.12, (6, 0, -18)), (.21, (15, 0, -38)), (.30, (4, 0, 14)), (.36, (-6, 0, 22)), (.55, (-3, 0, 17)), (SB, (0, 0, 0))), "tete": cles((0, (0, 0, 0)), (.21, (-12, 0, 34)), (.30, (-8, 0, -14)), (.55, (-6, 0, -14)), (SB, (0, 0, 0))),
    "main_d": cles((0, (0, 0, 0)), (.12, (-.06, .10, -.05)), (.21, (-.08, .20, -.12)), (.30, (.10, -.14, .10)), (.36, (.12, -.13, .17)), (.55, (.10, -.10, .13)), (SB, (0, 0, 0))), "arme": cles((0, (0, 0, 0)), (.21, (26, 0, -6)), (.30, (-2, 0, -26)), (.37, (-24, 0, -30)), (.46, (-10, 0, -30)), (.55, (-14, 0, -30)), (SB, (0, 0, 0))), "pied_g": cles((0, (0,) * 5), (.14, (0, .03, 0, 0, 0)), (.22, (.02, -.08, .10, 12, 0)), (.30, (.03, -.24, 0, 0, 0)), (.60, (.03, -.24, 0, 0, 0)), (.70, (.01, -.10, .07, 10, 0)), (.80, (0,) * 5), (SB, (0,) * 5)), "pied_d": cles((0, (0,) * 5), (.22, (0, .02, 0, 0, 0)), (.30, (0, .06, 0, 34, 0)), (.55, (0, .06, 0, 30, 0)), (.75, (0,) * 5), (SB, (0,) * 5)),
    "queue": cles((0, (0, 0, 0)), (.20, (10, 0, 30)), (.34, (-20, 0, -34)), (.55, (-10, 0, -20)), (.75, (4, 0, 8)), (SB, (0, 0, 0))), "oreille": cles((0, (0, 0, 0)), (.2, (-16, 0, 0)), (.33, (30, 0, 0)), (.6, (10, 0, 0)), (SB, (0, 0, 0))), "extra_1": cles((0, (0, 0, 0)), (.21, (-6, -8, 0)), (.34, (-16, 10, 0)), (.55, (-4, 0, 0)), (SB, (0, 0, 0))), "extra_2": cles((0, (0, 0, 0)), (.2, (-24, 0, 0)), (.33, (40, 0, 0)), (.5, (20, 0, 0)), (.72, (-10, 0, 0)), (SB, (0, 0, 0))),
    "machoire": cles((0, 0), (.2, 3), (.31, 26), (.55, 18), (SB, 0)), "sourcil": cles((0, (0, 0, 0)), (.2, (-.012, 12, 0)), (.55, (-.012, 12, 0)), (SB, (0, 0, 0))), "paupiere": cles((0, (0, 0)), (.2, (.3, .3)), (.32, (.05, .05)), (SB, (0, 0))), "*etire": cles((0, 1), (.21, .95), (.31, 1.04), (.45, 1), (SB, 1))})
# Émote : elle pose sa planche dans l'air et surfe une vague imaginaire, avec un saut
TE = 2.0; w1 = lambda t, d=0.0: np.sin(PI2 * (t / TE - d)); saut = cycle(TE, (.0, 0), (1.02, 0), (1.12, -.035), (1.34, .26), (1.56, 0), (1.64, -.03), (1.76, 0), (1.95, 0))
an.clip("emote", TE, {"racine": lambda t: A(.05 * w1(t, .1), 0, .185 + .045 * w1(t, .25) + saut(t)[0], 7 * w1(t, .05), 9 * w1(t, 0) - 14 * np.exp(-((t - 1.26) / .10) ** 2) + 9 * np.exp(-((t - 1.52) / .08) ** 2), -58 + 14 * w1(t, .3)), "bassin": lambda t: A(0, 0, -.10 - .03 * w1(t, .3) - .55 * np.minimum(saut(t)[0], 0) * -1 - .10 * np.exp(-((t - 1.10) / .07) ** 2) - .09 * np.exp(-((t - 1.66) / .07) ** 2), 6, -6 * w1(t, .05), 0), "torse": lambda t: A(8 - 5 * w1(t, .1), -9 * w1(t, .08), 22 + 10 * w1(t, .35)), "tete": lambda t: A(-14 + 4 * w1(t, .2), -6 * w1(t, .12), 28 + 6 * w1(t, .4)),
    "pied_g": A(.13, .05, 0, 0, -14), "pied_d": A(-.13, .0, 0, 0, -6), "prise": -1, "=main_g": lambda t: A(.47, -.10 + .05 * w1(t, .2), .96 + .13 * w1(t, .12) + .4 * max(saut(t - .05)[0], 0)), "=main_d": lambda t: A(-.45, -.10 - .05 * w1(t, .2), .84 - .11 * w1(t, .12) + .3 * max(saut(t - .05)[0], 0)), "=arme": lambda t: A(-26 + 12 * w1(t, .2), 0, -34 + 10 * w1(t, .3)), "poing_g": lambda t: A(-20, 30 * w1(2 * t % TE, .1), 0),
    "queue": lambda t: A(-26 + 12 * w1(t, .3), 0, 26 * w1(t, .25)), "queue_bout": lambda t: A(0, 0, 14 * w1(t, .38)), "extra_2": lambda t: A(-14 + 12 * w1(t, .3) + 60 * np.gradient([saut(t - .06)[0], saut(t)[0]])[0], 0, 0), "oreille": lambda t: A(10 * w1(t, .3), 0, 0), "machoire": lambda t: A(14 + 12 * np.exp(-((t - 1.35) / .16) ** 2)), "sourcil": lambda t: A(.014, -6, 0), "paupiere": cligne(.55, d=.2)}, True)
MP = np.stack([A(0, -1, 0), A(0, 0, -1), A(1, 0, 0)], 1)
def sous_pieds(t, W, p): R = W["racine"] @ MP @ RB.T; c = p["racine"] + W["racine"] @ A(.03, .02, -.045); return c - R @ (CB - P.os["extra_1"][0]), R
lache(an, "emote", "extra_1", sous_pieds)
gestes_base(an, 1.0, attente=2.8, leve=(-.38, -.14, 1.20), plus={"ko": {"main_g": cles((0, (0, 0, 0)), (.42, (0, 0, 0)), (.60, (.12, .30, -.06)), (.70, (.12, .24, -.04)), (.80, (.12, .30, -.06)), (1, (.12, .30, -.06))), "arme": cles((0, (0, 0, 0)), (.42, (0, 0, 0)), (.62, (0, 0, -62)), (1, (0, 0, -62)))}, "victoire": {"arme": A(-10, 0, 0)}, "menu": {"main_g": cles((0, (0, 0, 0)), (1.3, (0, 0, 0)), (1.65, (.22, .02, .50)), (2.35, (.22, .02, .50)), (2.8, (0, 0, 0)), (4.2, (0, 0, 0))), "prise": cles((0, 0), (1.2, 0), (1.45, -1), (2.5, -1), (2.8, 0), (4.2, 0)), "poing_g": cles((0, (0, 0, 0)), (1.55, (0, 0, 0)), (1.75, (-20, 34, 0)), (1.92, (-20, -30, 0)), (2.09, (-20, 34, 0)), (2.26, (-20, -30, 0)), (2.45, (0, 0, 0)), (4.2, (0, 0, 0))), "extra_2": som(onde((3, 0, 0), 1.4), ressort(1.6, (22, 0, 0), 3, 4))}, "touche": {"extra_2": ressort(.02, (34, 0, 0), 4, 5)}, "apparition": {"extra_2": ressort(.22, (-46, 0, 0), 4, 5), "extra_1": ressort(.22, (-14, 0, 0), 4, 5)}})
if __name__ == "__main__": livrer_plus(P, an)
