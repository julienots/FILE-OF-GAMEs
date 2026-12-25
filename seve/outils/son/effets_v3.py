"""Effets de Sève 3.0 : dix héros, trois mythiques, carte mythique, salon et réseau. Même atelier que effets_v2.py, mêmes niveaux.
Usage : effets_v3.py [nom ou début de nom...]. Sortie : son/sfx/*.wav (sons courts à variantes), .ogg au-delà d'une demi-seconde (poids)."""
import sys, os, subprocess, numpy as np, base, effets
from base import *
import effets_v2 as v2
from effets import son, coup_sourd, souffle, feuilles, eau, r, SORTIE, craque, grince
from effets_v2 import etincelle, tonnerre, flamme, lame, plume, battement, envers, G
S = effets.S; S.clear()  # le registre ne garde que les nouveaux noms

# ---------- Ateliers ----------
def mix(*l):
    """Comme base.mix, mais on peut mêler mono et stéréo."""
    l = [e if isinstance(e, tuple) else (e,) for e in l]; y = np.zeros((1, 2) if any(e[0].ndim == 2 for e in l) else 1)
    for e in l: y = mets(y, e[0] if e[0].ndim == y.ndim else np.stack([e[0], e[0]], -1), *e[1:])
    return y
def inst(prog, notes, d=None, batterie=False, stereo=False):
    """Comme effets.inst, la coupe à d secondes se fait en fondu : pas de claquement en fin de note."""
    x = effets.inst(prog, notes, d, batterie, stereo=stereo); n = min(int(.07 * SR), len(x) // 3); f = np.cos(np.linspace(0, np.pi / 2, n)) ** 2; x[-n:] *= f if x.ndim == 1 else f[:, None]; return x
def choeur(notes, d, att=.25): x = inst(52, notes, d); return x * np.minimum(np.arange(len(x)) / SR / att, 1)
def scie(d, pts, a=1.0):
    """Lame dentée qui tourne : les dents hachent un bruit d'acier et de bois."""
    f = courbe(d, pts, True); ph = np.cumsum(f) / SR; dent = (np.diff(np.floor(ph), prepend=0) > 0).astype(float); z = fftconvolve(dent, modes(.02, [(1450, .004, 1), (2700, .003, .8), (4300, .002, .6), (6900, .0015, .4)]))[:len(ph)]
    return a * (norme(z) + .35 * norme(bande(bruit(d), 3200, 1.2) * (1 + np.sin(2 * np.pi * ph))) + .18 * np.sin(2 * np.pi * ph))
def soufflet(notes, d, v=104): return mix((inst(21, [(0, n, d, v) for n in notes], d + .15), 0, 1), (inst(22, [(0, n, d, v - 20) for n in notes[-1:]], d + .15), 0, .35))
def ailes(d, f, prof=.8):
    """Vol d'insecte : bourdon d'anche battu à la fréquence des ailes, un peu instable."""
    j = filtre(bruit(d), None, 9, 1); j /= j.std() + 1e-9; v = f * (1 + .025 * j) if np.ndim(f) == 0 else f * (1 + .025 * j[:len(f)]); ph = np.cumsum(v) / SR; y = sum(np.sin(2 * np.pi * k * ph + k) / k ** .75 for k in range(1, 15)); return filtre(y * (1 - prof / 2 + prof / 2 * np.sin(2 * np.pi * 23 * T(d))), 260, 5200)
def moteur(d, pts): f = courbe(d, pts, True); ph = np.cumsum(f) / SR; return filtre(sature(sum(np.sin(2 * np.pi * k * ph) / k for k in (1, 2, 3, 5, 8)), 2), 70, 2600)
def chaine(d, n, f=2300, pts=None):
    y = np.zeros(int(d * SR)); w = courbe(d, pts or [(0, 1), (d, .2)]); w = np.maximum(w, 0) / np.maximum(w, 0).sum()
    for _ in range(n): t = base.RNG.choice(len(w), p=w) / SR; y = mets(y, lame(.12, f * r(.75, 1.5), r(.01, .035)), t, r(.2, 1))
    return y
def givre(d, n=40, pts=None):
    """Cristaux de glace : petits verres aigus en pluie."""
    y = np.zeros(int(d * SR)); w = courbe(d, pts or [(0, 1), (d, 0)]); w = np.maximum(w, 0) / np.maximum(w, 0).sum()
    for _ in range(n): t = base.RNG.choice(len(w), p=w) / SR; y = mets(y, verre(.25, r(2600, 6200), r(.015, .07)), t, r(.15, 1))
    return y
def eau_noire(d, pts, e): x = rose(d); return sature(balaye(x, pts, 1.6), 1.5) * e * (1 + .4 * np.sin(2 * np.pi * np.cumsum(courbe(d, [(0, 3), (d, 7)])) / SR))
def hurlement(d, pts, taille=.72, g=1.0):
    """Le cri du loup : voix tenue qui glisse, doublée d'une ombre à la quinte et d'un souffle de givre."""
    v = dict(pente=-9, souffle=.22, tremble=.006, vib=(.012, 5), sat=1.4); o = [(t, f * 1.004, a, w) for t, f, a, w in pts]; q = [(t, f * 1.498, a * .7, w) for t, f, a, w in pts]
    return g * mix((voix(pts, taille, **v), 0, 1), (voix(o, taille * 1.08, **v), .03, .55), (voix(q, taille * 1.1, -14, .3, vib=(.014, 4.6)), .05, .28))
def bete(pts, taille=.6, grogne=.8, **k): return voix(pts, taille, -5.5, .3, grogne, .5, .03, larg=1.4, sat=2.2, **k)
def appel_rapace(d, f=2400): x = osc(d, [(0, f * .75), (d * .12, f * 1.12), (d * .5, f), (d, f * .62)]); y = x + .5 * osc(d, [(0, f * 1.5), (d * .12, f * 2.24), (d * .5, f * 2), (d, f * 1.24)]) + .5 * bande(bruit(d), f, 3); return y * env(d, .02, d * .3, d * .25) * (1 + .35 * np.sin(2 * np.pi * 38 * T(d)))
def grand_coup(f=46, d=1.2, dc=.28, g=2.8): return sature(coup_sourd(f, d, dc), g)
def bouche(x, t, d=.015): i = int(t * SR); n = int(d * SR); x = x.copy(); x[i - n:i] *= np.linspace(1, 0, n); x[i:] = 0; return x[:i + 10]

# ---------- Clapet : la scie et le rondin ----------
@son("clapet_tir", -13, 3)
def _(): k = r(.95, 1.05); d = .42; return espace(mix((bois(.2, 420 * k, .025), 0, .9), (scie(d, [(0, 90 * k), (.06, 260 * k), (d, 330 * k)]) * env(d, .008, .1, .06), 0, .8), (souffle(d, [(0, 1200), (.12, 3600), (d, 2000)], 1.6), 0, .4), (coup_sourd(130, .14, .03), 0, .5), (grains(.25, 18, 1500, 6000, (.002, .007), [(0, 1), (.25, 0)], 3), 0, .4)), .25, .1)
@son("clapet_revient", -15, 2)
def _():
    k = r(.96, 1.04); d = .5; return espace(mix((scie(d, [(0, 200 * k), (.34, 330 * k), (.42, 250 * k), (d, 70)]) * courbe(d, [(0, 0), (.3, .8), (.41, 1), (.44, .15), (d, 0)]), 0, .8), (souffle(.45, [(0, 900), (.4, 3000), (.45, 2200)], 1.8, courbe(.45, [(0, 0), (.38, 1), (.45, 0)])), 0, .5), (bois(.16, 560 * k, .02), .42, 1.1), (bois(.12, 900 * k, .012), .45, .6), (coup_sourd(140, .12, .03), .42, .7)), .25, .1)
@son("clapet_barrage", -10)
def _():
    y = np.zeros(1)
    for i in range(6): f = (190, 172, 205, 160, 182, 150)[i]; y = mets(y, mix((bois(.4, f, .07), 0, 1), (sature(coup_sourd(f * .45, .3, .06), 2), 0, .9), (grains(.22, 22, 350, 2600, (.004, .015), [(0, 1), (.22, 0)], 2), 0, .7), (bois(.1, f * 3.7, .012), .01, .5)), .085 * i + r(0, .012), .72 + .06 * i)
    return espace(mix(y, (norme(grince(.6, [(0, 45), (.3, 130), (.6, 60)])), .02, .25), (feuilles(.8, 50, 1, [(0, .5), (.5, 1), (.8, 0)]), 0, .3)), .5, .16)
@son("clapet_super", -10)
def _(): d = 1.0; return espace(mix((scie(d, [(0, 60), (.3, 300), (.7, 420), (d, 300)]) * courbe(d, [(0, .2), (.3, .8), (.7, 1), (d, 0)]), 0, .55), (inst(13, [(0, 62, .1, 104), (.1, 66, .1, 108), (.2, 69, .1, 110), (.3, 74, .4, 116)], d), 0, 1.5), (bois(.3, 210, .05), 0, .8), (bois(.3, 170, .06), .3, 1), (sature(coup_sourd(72, .5, .1), 2.4), .3, 1), (grains(.6, 60, 1200, 6000, (.002, .009), [(0, .4), (.3, 1), (.6, 0)], 3), .1, .5)), .6, .18)
# ---------- Zigzag : l'air fendu ----------
@son("zigzag_tir", -13, 3)
def _(): k = r(.94, 1.06); return mix((souffle(.2, [(0, 700 * k), (.08, 3800 * k), (.2, 1500)], 1.3), 0, 1), (sature(coup_sourd(125 * k, .16, .035), 2), .07, 1), (bande(bruit(.07), 1700, 1) * env(.07, .0008, .012), .07, 1.2), (bois(.1, 480 * k, .014), .07, .6), (osc(.18, [(0, 330 * k), (.18, 820 * k)], "tri") * env(.18, .01, .05), 0, .18))
@son("zigzag_ruee", -12, 3)
def _(): k = r(.94, 1.08); d = .4; return espace(mix((plume(.36, 900 * k, 6800 * k), 0, 1), (osc(.3, [(0, 300 * k), (.1, 1500 * k), (.3, 500 * k)], "scie") * env(.3, .006, .06), 0, .16), (norme(etincelle(.2, 260, 2600, 9000)), .02, .22), (sature(coup_sourd(110, .18, .04), 2), 0, .8), (bande(bruit(.08), 2300, .9) * env(.08, .001, .014), .16, .9), (bois(.1, 620 * k, .012), .16, .5)), .3, .12)
@son("zigzag_super", -10.5)
def _():
    d = 1.0; y = np.zeros(1)
    for i in range(9): y = mets(y, mix((coup_sourd(r(140, 190), .08, .016), 0, .9), (feuilles(.06, 5), 0, .5), (bois(.06, r(700, 900), .008), 0, .3)), .5 * (1 - .82 ** i) / .83, .5 + .05 * i)
    return espace(mix(y, (inst(9, [(0, 86, .1, 100), (.09, 86, .1, 104), (.24, 93, .5, 112)], d), 0, .7), (inst(56, [(.0, 74, .08, 104), (.09, 74, .08, 106), (.24, 81, .35, 114)], d), 0, 1.1), (plume(.7, 700, 7500), .25, .9), (osc(.6, [(0, 220), (.6, 1500)], "scie") * env(.6, .2, .12), .1, .14), (sature(coup_sourd(90, .3, .06), 2), .52, .8)), .5, .16)
# ---------- Musette : l'accordéon ----------
@son("musette_tir", -13, 3)
def _(): c = ((62, 69, 74), (64, 71, 76), (66, 74, 78))[int(r(0, 3))]; x = soufflet(c, .24); x = x * env((len(x) + .5) / SR, .008, .09, .1); return espace(mix((x, 0, 2), (coup_sourd(110, .16, .04), 0, .7), (souffle(.34, [(0, 500), (.1, 1900), (.34, 900)], 1), 0, .45), (bois(.06, 900, .007), 0, .5)), .4, .16)
@son("musette_super", -10)
def _():
    d = 1.5; w = np.linspace(.96, 1, int(.12 * SR)); return espace(mix((soufflet((50, 57, 62), .28), 0, 1.4), (soufflet((57, 62, 66, 69), .22), .3, 1.4), (soufflet((62, 66, 69, 74, 78), .75, 118), .55, 2), (inst(58, [(0, 38, .2, 110), (.55, 38, .6, 116)], d), 0, 1), (inst(0, [(.3, 39, .1, 96), (.55, 49, .8, 84), (.55, 36, .2, 116), (0, 36, .2, 110)], d, True), 0, .9), (souffle(.55, [(0, 300), (.5, 1600), (.55, 900)], 1.2), 0, .5), (inst(9, [(.55 + .06 * i, m, .4, 88) for i, m in enumerate((86, 90, 93, 98))], d), 0, .5)), .8, .2)
@son("musette_bal", -13, stereo=True, ogg=True)
def _():
    """Huit temps de valse musette, le temps du super : la fin retombe d'elle-même."""
    d = 3.4; u = .19; m = [(0, 81, 1), (1, 78, 1), (2, 81, 1), (3, 86, 2), (5, 85, 1), (6, 83, 1), (7, 79, 1), (8, 83, 1), (9, 88, 2), (11, 86, 1), (12, 85, 1), (13, 81, 1), (14, 85, 1), (15, 86, 2.6)]
    n = [(t * u, p, l * u * .92, 108) for t, p, l in m]; ac = [((62, 66, 69), 38), ((62, 67, 71), 43), ((61, 64, 69), 45), ((64, 67, 71), 40), ((61, 64, 69), 45), ((62, 66, 69), 38)]; ps = []; bs = []; kt = []
    for i, (c, b) in enumerate(ac): bs.append((i * 3 * u, b, u * .9, 108)); kt += [(i * 3 * u, 36, .1, 104), (i * 3 * u + u, 39, .1, 70), (i * 3 * u + 2 * u, 39, .1, 78)]; ps += [(i * 3 * u + q * u, p, u * .5, 88) for q in (1, 2) for p in c]
    return espace(mix((inst(21, n, d, stereo=True), 0, 1.6), (inst(21, ps, d, stereo=True), 0, .9), (inst(58, bs, d, stereo=True), 0, 1.1), (inst(0, kt, d, True, stereo=True), 0, .7), (inst(9, [(t, p + 12, l, 70) for t, p, l, _ in n], d, stereo=True), 0, .3)), .9, .2, stereo=True)
# ---------- Mélie : ailes et miel ----------
@son("melie_tir", -14, 3)
def _():
    d = .42; k = r(.95, 1.05); y = np.zeros(1)
    for i in range(3): e = .3; y = mets(y, norme(ailes(e, courbe(e, [(0, 250 * k), (.1, (420 + 45 * i) * k), (e, (360 + 40 * i) * k)]))) * env(e, .012, .08, .04), .05 * i, .7 - .08 * i)
    return mix(y, (bande(bruit(.12), 900, 1) * env(.12, .002, .02), 0, .9), (goutte(.14, 420 * k, 900 * k, .025), 0, .5), (coup_sourd(150, .1, .025), 0, .4))
@son("melie_abeille", -23, 3)
def _(): d = .5; k = r(.92, 1.1); return norme(ailes(d, courbe(d, [(0, 330 * k), (.2, 410 * k), (.35, 375 * k), (d, 430 * k)]))) * np.sin(np.pi * T(d) / d) ** .8
@son("melie_ruche", -12)
def _():
    d = 1.5; return espace(mix((bois(.3, 210, .045), 0, .9), (sature(coup_sourd(95, .3, .06), 2), 0, .9), (goutte(.35, 240, 130, .09), .02, .9), (eau(.6, 12, 220, 700, [(0, 1), (.6, .1)]), .04, .5), (norme(sum(ailes(d, r(230, 420)) for _ in range(5))) * courbe(d, [(0, 0), (.12, .2), (.45, 1), (1.1, .7), (d, 0)]), 0, .55), (grains(.3, 20, 600, 3000, (.003, .012), [(0, 1), (.3, 0)], 2), 0, .5)), .4, .14)
@son("melie_super", -10.5)
def _(): d = 1.3; return espace(mix((norme(sum(ailes(d, courbe(d, [(0, f), (.8, f * 1.9), (d, f * 1.5)])) for f in (210, 236, 262, 315))) * courbe(d, [(0, 0), (.6, .9), (.85, 1), (d, 0)]), 0, .55), (inst(11, [(.07 * i, m, .5, 92 + 3 * i) for i, m in enumerate((74, 78, 81, 85, 86, 90))], d), 0, 1.5), (souffle(1, [(0, 500), (.7, 2800), (1, 1200)], 1.2), 0, .5), (goutte(.4, 180, 420, .1), .45, .9), (sature(coup_sourd(85, .35, .08), 2), .45, .8)), .7, .2)
# ---------- Bricole : ferraille ----------
@son("bricole_tir", -12, 3)
def _(): k = r(.95, 1.06); return espace(mix((bande(bruit(.1), 1900, .8) * env(.1, .0005, .014), 0, 1.3), (lame(.22, 1250 * k, .03), 0, .5), (sature(osc(.14, [(0, 420 * k), (.03, 170), (.14, 110)]) * env(.14, .001, .03), 2), 0, 1), (souffle(.22, [(0, 5200), (.22, 1800)], 1.4, env(.22, .002, .045)), .005, .6), (bois(.08, 700, .009), 0, .4)), .22, .1)
@son("bricole_plante", -16, 2)
def _(): k = r(.95, 1.05); return espace(mix((bois(.14, 380 * k, .02), 0, 1), (lame(.35, 1700 * k, .06), 0, .45), (osc(.3, [(0, 74), (.3, 70)], "tri") * env(.3, .001, .06) * (1 + .8 * np.sin(2 * np.pi * 27 * T(.3))), 0, .5), *[(lame(.05, 3100 * k, .008), .16 + .1 * i, .3) for i in range(3)]), .25, .1)
@son("bricole_explose", -10.5, 3)
def _(): d = .55; k = r(.94, 1.06); return espace(mix((sature(coup_sourd(82 * k, .4, .08), 2.8), 0, 1), (bande(bruit(d), 1300, .5) * env(d, .0006, .05), 0, 1.2), (chaine(.5, 16, 2100, [(0, 1), (.25, .3), (.5, 0)]), .01, .35), (grains(d, 40, 700, 6000, (.003, .012), [(0, 1), (d, 0)], 2.5), .01, .6), (lame(.4, 720 * k, .07), 0, .35)), .4, .16)
@son("bricole_aimant", -11)
def _():
    d = 2.2; m = T(d) / d; tr = 1 + .6 * np.sin(2 * np.pi * np.cumsum(5 + 13 * m) / SR); return espace(mix((bois(.2, 300, .03), 0, .8), (lame(.5, 640, .12), 0, .5), (moteur(d, [(0, 60), (.4, 98), (1.6, 147), (d, 82)]) * tr * courbe(d, [(0, .2), (.3, 1), (1.8, .9), (d, 0)]), .02, .5), (osc(d, [(0, 440), (1.7, 760), (d, 300)], "tri") * tr * courbe(d, [(0, 0), (.4, 1), (1.7, 1), (d, 0)]), 0, .13), (chaine(d, 34, 2500, [(0, .1), (.7, 1), (1.8, .7), (d, 0)]), 0, .28), (balaye(bruit(d), [(0, 2400), (1.8, 500), (d, 300)], 1.5) * courbe(d, [(0, 0), (.4, .7), (1.7, 1), (d, 0)]), 0, .35)), .5, .15)
@son("bricole_super", -10.5)
def _():
    d = 1.0; y = np.zeros(1)
    for i in range(6): y = mets(y, mix((lame(.12, 1500 + 210 * i, .018), 0, .5), (bois(.08, 620 + 60 * i, .01), 0, .8)), .06 * i, .6 + .07 * i)
    return espace(mix(y, (moteur(.6, [(0, 50), (.5, 260), (.6, 210)]) * courbe(.6, [(0, .2), (.45, 1), (.6, 0)]), .05, .4), (inst(12, [(0, 62, .1, 96), (.12, 65, .1, 100), (.24, 68, .1, 104), (.4, 74, .4, 116)], d), 0, 1.3), (lame(.6, 587, .16), .4, .6), (sature(coup_sourd(80, .4, .09), 2.4), .4, 1), (norme(etincelle(.35, 420, 2200, 9000)), .4, .3)), .5, .17)
# ---------- Vesper : velours et ultrason ----------
def ultrason(d, f, n):  # train de clics glissés, comme un sonar qu'on entendrait enfin
    y = np.zeros(1)
    for i in range(n): e = .045; y = mets(y, osc(e, [(0, f * 1.7), (e, f)]) * np.sin(np.pi * T(e) / e) ** .7, i * d / n, .55 + .45 * i / n)
    return y
@son("vesper_tir", -14, 3)
def _(): k = r(.94, 1.06); d = .4; f = 1850 * k; return espace(mix((ultrason(.2, 2600 * k, 5), 0, .3), (osc(d, [(0, f * 1.6), (.07, f), (d, f * .5)]) * env(d, .004, .07) * (1 + .5 * np.sin(2 * np.pi * 55 * T(d))), .02, .5), (voix([(0, 520 * k, 0, "i"), (.03, 760 * k, 1, "i"), (.16, 600 * k, .7, "E"), (.28, 380 * k, 0, "E")], 1.2, -7, .35, .3, vib=(.02, 28)), .01, .5), (souffle(d, [(0, 5200), (d, 1500)], 1.6, env(d, .004, .08)), 0, .7), (coup_sourd(140, .14, .03), 0, .6)), .5, .2)
@son("vesper_boit", -17, 3)
def _(): k = r(.94, 1.07); return espace(mix((osc(.22, [(0, 260 * k), (.22, 640 * k)]) * env(.22, .02, .06), 0, .6), (balaye(bruit(.24), [(0, 900), (.18, 2600), (.24, 1500)], 3) * np.sin(np.pi * T(.24) / .24), 0, .8), (goutte(.14, 300 * k, 620 * k, .03), .13, .9), (inst(11, [(.1, 79, .25, 66)], .5), 0, .6)), .5, .2)
@son("vesper_nuee", -11, stereo=True, ogg=True)
def _():
    d = 2.4; y = np.zeros((int(d * SR), 2)); w = courbe(d, [(0, .4), (.4, 1), (1.6, .8), (d, 0)])
    for i in range(46): t = base.RNG.choice(len(w), p=w / w.sum()) / SR * .9; p = r(.1, .9); y = mets(y, battement(3, r(.045, .065), r(380, 900), .8)[:, None] * np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)]), t, r(.25, .8))
    for i in range(16): t = r(.05, 1.9); p = r(0, 1); y = mets(y, ultrason(.1, r(2400, 4200), 3)[:, None] * np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)]), t, r(.06, .17))
    x = mix((bande(rose(d), 460, .7) * courbe(d, [(0, .3), (.5, 1), (1.7, .7), (d, 0)]), 0, .4), (inst(44, [(0, 50, 2, 80), (0, 56, 2, 80), (.3, 62, 1.7, 84)], d) * courbe(d, [(0, .3), (.4, 1), (1.6, .8), (d, 0)]), 0, .9)); return espace(mix(y[:int(d * SR)], (np.stack([x, x], -1), 0, 1)), 1.1, .26, stereo=True)
@son("vesper_super", -10.5)
def _(): d = 1.3; return espace(mix((envers(espace(plume(.45, 700, 3000), .6, .8)[:int(.5 * SR)]), 0, .8), (inst(19, [(.0, 50, .4, 92), (.0, 56, .4, 92), (.42, 50, .7, 108), (.42, 57, .7, 104), (.42, 62, .7, 108), (.42, 65, .7, 104)], d), 0, 1.2), (battement(9, .055, 520, .93), .4, .8), (ultrason(.3, 3000, 7), .42, .25), (sature(coup_sourd(66, .6, .13), 2.4), .42, 1), (osc(.5, [(0, 620), (.5, 150)]) * env(.5, .02, .14), .42, .3)), 1.1, .28)
# ---------- Nuance : langue et peinture ----------
@son("nuance_tir", -13, 3)
def _(): k = r(.93, 1.07); return espace(mix((goutte(.14, 330 * k, 1500 * k, .035), 0, .9), (balaye(bruit(.22), [(0, 700), (.09, 3600), (.22, 900)], 2.2) * env(.22, .004, .05), 0, .7), (osc(.12, [(0, 900 * k), (.12, 260 * k)]) * env(.12, .002, .03), .1, .5), (bande(bruit(.07), 1500, 1) * env(.07, .0008, .011), .1, 1.4), (goutte(.12, 700 * k, 380 * k, .025), .12, .7), (coup_sourd(160, .1, .025), .1, .5)), .22, .1)
@son("nuance_copie", -11)
def _():
    d = 1.4; y = np.zeros(1)
    for i, m in enumerate((74, 78, 80, 84, 86, 90)): y = mets(y, inst((11, 10, 12, 14, 9, 11)[i], [(0, m, .35, 96)], .8), .07 * i, 1)
    return espace(mix((envers(y)[-int(.7 * SR):], 0, 1.1), (y, .42, 1.6), (osc(.9, [(0, 260), (.4, 1040), (.9, 520)], "tri") * env(.9, .1, .2), 0, .2), (eau(.7, 18, 350, 1600, [(0, .3), (.4, 1), (.7, .2)]), .1, .45), (balaye(bruit(d), [(0, 500), (.45, 5200), (d, 1500)], 2) * courbe(d, [(0, 0), (.45, 1), (d, 0)]), 0, .4), (sature(coup_sourd(95, .3, .06), 2), .42, .7)), .9, .24)
@son("nuance_super", -11)
def _(): d = 1.1; return espace(mix((goutte(.5, 160, 700, .14), 0, .8), (inst(108, [(0, 72, .12, 100), (.1, 76, .12, 102), (.2, 80, .12, 104), (.32, 84, .5, 112)], d), 0, 1.7), (inst(11, [(.32, 78, .6, 96), (.32, 82, .6, 92)], d), 0, 1), (eau(.6, 20, 400, 1900, [(0, .2), (.35, 1), (.6, .1)]), 0, .5), (souffle(.8, [(0, 600), (.4, 3800), (.8, 1500)], 1.4), 0, .5), (sature(coup_sourd(100, .3, .06), 2), .32, .8)), .8, .22)
# ---------- Rocaille : la pierre et le jardin ----------
@son("rocaille_tir", -11, 3)
def _(): k = r(.92, 1.08); d = .6; return espace(mix((sature(coup_sourd(64 * k, .5, .1), 2.6), 0, 1.1), (pierre(.35, 170 * k, .045), 0, 1), (pierre(.2, 420 * k, .02), .015, .5), (grains(d, 46, 250, 2200, (.006, .02), [(0, 1), (d, .1)], 2), 0, .7), (filtre(rose(d), 60, 420) * env(d, .03, .16), .02, .35)), .4, .14)
@son("rocaille_roule", -17, 2, ogg=True)
def _():
    d = 1.5; f = courbe(d, [(0, 15), (d, 9)]); ph = np.cumsum(f) / SR; y = np.zeros(int(d * SR))
    for i in np.where(np.diff(np.floor(ph), prepend=0) > 0)[0]: y = mets(y, mix((pierre(.12, r(120, 210), .025), 0, 1), (coup_sourd(r(60, 85), .12, .03), 0, .9)), i / SR + r(0, .012), r(.5, 1))
    return mix((y[:int(d * SR)] * courbe(d, [(0, 0), (.1, 1), (1.1, .8), (d, 0)]), 0, 1), (filtre(rose(d), 70, 520) * (1 + .5 * np.sin(2 * np.pi * ph)) * courbe(d, [(0, 0), (.15, 1), (1.1, .7), (d, 0)]), 0, .35), (grains(d, 70, 400, 3000, (.004, .014), [(0, .6), (.3, 1), (d, 0)], 2), 0, .45))
@son("rocaille_toupie", -11, stereo=True, ogg=True)
def _():
    d = 3.0; f = courbe(d, [(0, 2.5), (.5, 9), (2.4, 9), (d, 3)]); ph = np.cumsum(f) / SR; a = courbe(d, [(0, .2), (.35, 1), (2.4, .9), (d, 0)]); x = mix((balaye(bruit(d), [(0, 300), (.5, 1100), (2.4, 1000), (d, 300)], 1.1) * (1 + .8 * np.sin(2 * np.pi * ph)) * a, 0, .6), (filtre(rose(d), 50, 300) * (1 + .5 * np.sin(2 * np.pi * ph + 1)) * a, 0, .6), (norme(grince(d, [(0, 60), (.6, 170), (2.4, 160), (d, 50)])) * a, 0, .18), (inst(77, [(.1, 62, 2.4, 84)], d) * a, 0, .5))[:int(d * SR)]
    p = .5 + .32 * np.sin(np.pi * ph); y = np.stack([x * np.cos(p * np.pi / 2), x * np.sin(p * np.pi / 2)], -1) * 1.3; return espace(mix(y, (np.stack([mix((sature(coup_sourd(60, .5, .12), 2.4), 0, 1), (pierre(.4, 150, .05), 0, .8), (bois(.2, 210, .04), 0, .7))] * 2, -1), 0, 1)), .7, .18, stereo=True)
@son("rocaille_renvoie", -12, 3)
def _(): k = r(.93, 1.08); return espace(mix((pierre(.3, 520 * k, .04), 0, 1), (lame(.35, 1480 * k, .06), 0, .3), (bois(.12, 300 * k, .025), 0, .8), (osc(.3, [(0, 700 * k), (.3, 1700 * k)]) * env(.3, .004, .07), .01, .35), (grains(.2, 12, 1200, 5000, (.003, .01), [(0, 1), (.2, 0)], 3), 0, .5)), .35, .14)
@son("rocaille_super", -9, stereo=True, ogg=True)
def _():
    d = 2.2; return espace(mix((sature(coup_sourd(46, 1.1, .26), 2.8), .25, 1.1), (pierre(.6, 120, .09), .25, .9), (norme(grince(.5, [(0, 30), (.4, 90), (.5, 60)])), 0, .3), (inst(77, [(0, 57, .3, 100), (.27, 62, 1.5, 112)], d), 0, 1), (inst(60, [(.25, 50, 1.4, 104), (.25, 57, 1.4, 100)], d), 0, 1.1), (inst(107, [(.27 + .06 * i, m, 1, 92) for i, m in enumerate((62, 64, 69, 71, 74, 76, 81))], d), 0, 1.1), (inst(14, [(.25, 62, 1.8, 104)], d), 0, .8), (grains(1.2, 90, 200, 2600, (.006, .025), [(0, .2), (.3, 1), (1.2, 0)], 2), .05, .6), (eau(1.2, 16, 700, 2000), .4, .2)), 1.2, .24, stereo=True)
# ---------- Argus : lyre et lumière ----------
@son("argus_tir", -13, 3)
def _():
    k = int(r(0, 3)); y = np.zeros(1)
    for i, m in enumerate(((69, 74, 78, 81, 86), (71, 74, 79, 83, 86), (69, 73, 76, 81, 85))[k]): y = mets(y, mix((inst(46, [(0, m, .25, 104)], .5), 0, 1.6), (plume(.14, 2600 + 300 * i, 7200), .01, .35)), .026 * i, 1 - .08 * i)
    return espace(mix(y, (corde(.35, 220, .99, .5) * env(.35, .001, .07), 0, .7), (coup_sourd(135, .14, .035), 0, .6), (verre(.4, 2349, .07), .09, .12)), .6, .2)
@son("argus_rayon", -13, 3)
def _(): k = (1, 1.122, 1.335)[int(r(0, 3))]; d = .5; f = 880 * k; return espace(mix((osc(d, [(0, f * 2.2), (.05, f), (d, f * .92)], "scie") * env(d, .002, .09) * (1 + .3 * np.sin(2 * np.pi * 47 * T(d))), 0, .3), (verre(d, f * 2, .1), 0, .45), (souffle(d, [(0, 8500), (d, 3000)], 1.8, env(d, .002, .07)), 0, .6), (sature(coup_sourd(120, .2, .045), 2), 0, .7)), .6, .2)
@son("argus_roue", -9.5, stereo=True, ogg=True)
def _():
    """La traîne s'ouvre plume à plume, puis chaque œil s'allume."""
    d = 2.6; y = np.zeros((1, 2))
    for i in range(18): p = i / 17; w = np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)]); y = mets(y, plume(.16, 1500 + 160 * i, 4500 + 220 * i)[:, None] * w, .032 * i, .5); y = mets(y, verre(.6, 440 * 2 ** ((74 + (0, 2, 4, 7, 9, 12)[i % 6] + 12 * (i // 9) - 69) / 12), .14)[:, None] * w, .62 + .03 * i, .12)
    return espace(mix(y, (inst(46, [(.03 * i, m, 1, 84 + i) for i, m in enumerate((50, 57, 62, 66, 69, 74, 78, 81, 86, 90, 93, 98))], d, stereo=True), 0, 1.4), (inst(61, [(.58, m, 1.1, 106) for m in (62, 69, 74, 78)], d, stereo=True), 0, 1.1), (inst(48, [(.55, m, 1.5, 100) for m in (50, 62, 69, 74, 81)], d, stereo=True), 0, 1), (np.stack([choeur([(.5, m, 1.6, 96) for m in (69, 74, 78, 81)], d, .1)] * 2, -1), 0, 1), (np.stack([sature(coup_sourd(60, .8, .17), 2.4)] * 2, -1), .58, .8), (inst(0, [(.58, 49, 1.4, 80)], d, True, stereo=True), 0, .4)), 1.6, .28, stereo=True)
@son("argus_super", -10)
def _(): d = 1.4; return espace(mix((inst(56, [(0, 69, .1, 106), (.12, 74, .1, 108), (.24, 78, .1, 110), (.36, 81, .8, 116)], d), 0, 1.2), (inst(46, [(.36 + .025 * i, m, .8, 90) for i, m in enumerate((62, 69, 74, 78, 81, 86, 90, 93))], d), 0, 1.3), (inst(48, [(.36, m, .8, 100) for m in (50, 62, 66, 69)], d), 0, .9), (plume(.6, 1200, 6500), .1, .6), (corde(.6, 146.8, .995, .5), 0, .5), (sature(coup_sourd(75, .5, .1), 2.2), .36, .9)), 1, .24)
# ---------- Kabuto : laque et acier ----------
def acier(d, f, dc=.3): return modes(d, [(f, dc, 1), (f * 1.006, dc, .8), (f * 1.83, dc * .7, .6), (f * 2.76, dc * .55, .5), (f * 4.12, dc * .35, .35), (f * 5.9, dc * .2, .2)])
@son("kabuto_tir", -11.5, 3)
def _(): k = r(.95, 1.06); d = .5; return espace(mix((bois(.08, 1300 * k, .008), 0, .6), (souffle(.26, [(0, 1800), (.05, 9000), (.26, 3500)], 2.2, env(.26, .006, .045)), .015, 1.4), (acier(d, 2150 * k, .09), .03, .42), (osc(.12, [(0, 3600), (.12, 700)], "scie") * env(.12, .001, .02), .02, .2), (sature(coup_sourd(125, .16, .035), 2), .03, .8)), .5, .18)
@son("kabuto_clac", -13)
def _(): return espace(mix((souffle(.3, [(0, 2500), (.24, 5200), (.3, 6000)], 3, courbe(.3, [(0, 0), (.24, .5), (.27, 1), (.3, 0)])), 0, .45), (acier(.5, 3100, .1) * .3, .27, 1), (bois(.16, 760, .018), .275, 1.5), (bois(.1, 1500, .01), .278, 1), (sature(coup_sourd(150, .14, .03), 2), .275, .8)), 1.1, .26)
@son("kabuto_coupes", -9.5, stereo=True, ogg=True)
def _():
    """Le silence, puis toutes les coupes tombent à la fois."""
    d = 1.9; y = np.zeros((1, 2))
    for i in range(14): p = r(.05, .95); w = np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)]); y = mets(y, mix((souffle(.14, [(0, 2500), (.04, r(7000, 10000)), (.14, 3500)], 2, env(.14, .003, .025)), 0, 1.2), (acier(.5, r(1700, 3300), r(.05, .12)), .01, .35), (bande(bruit(.05), 1800, .8) * env(.05, .0006, .01), 0, .8))[:, None] * w, .034 * i + r(0, .012), .55 + .03 * i)
    f = mix((sature(coup_sourd(56, .9, .2), 3), 0, 1.3), (acier(1.2, 1175, .3), 0, .5), (acier(1.2, 1760, .22), 0, .35), (bande(bruit(.2), 2600, .5) * env(.2, .0005, .03), 0, 1.3), (inst(116, [(0, 45, .5, 122)], 1.2), 0, 1)); return espace(mix(y, (np.stack([f, f], -1), .5, 1)), 1.2, .24, stereo=True)
@son("kabuto_super", -9.5)
def _(): d = 1.5; return espace(mix((inst(116, [(0, 50, .2, 104), (.16, 50, .2, 108), (.3, 45, .8, 124)], d), 0, 1.4), (inst(77, [(.3, 69, .3, 112), (.55, 67, .7, 104)], d), 0, 1), (inst(107, [(.3, 57, .5, 104), (.36, 62, .5, 104), (.42, 63, .8, 108)], d), 0, .9), (acier(1.2, 1480, .35), .3, .3), (souffle(.6, [(0, 1500), (.35, 8000), (.6, 3000)], 2), .1, .6), (grand_coup(62, .7, .15), .3, .8)), 1, .22)
# ---------- Ignis : le feu et l'or ----------
@son("ignis_tir", -11.5, 3)
def _():
    d = .55; k = r(.95, 1.05); y = np.zeros(1)
    for i in range(5): y = mets(y, mix((souffle(.18, [(0, 1600), (.05, 5200 + 400 * i), (.18, 1800)], 1.6, env(.18, .004, .04)), 0, .8), (lame(.25, (1320 + 170 * i) * k, .035), .005, .16)), .018 * i, 1 - .08 * i)
    return espace(mix(y, (flamme(d, [(0, 500), (.07, 2600), (d, 800)], env(d, .012, .13, .03)), 0, 1.1), (sature(coup_sourd(88, .3, .06), 2.4), 0, .9), (grains(d, 45, 1800, 8000, (.002, .007), [(0, .8), (.2, 1), (d, 0)], 4), .02, .45)), .4, .15)
@son("ignis_super", -8.5, stereo=True, ogg=True)
def _():
    d = 2.8; k = .42; return espace(mix((appel_rapace(.75, 1900), 0, .5), (appel_rapace(.6, 2850), .06, .2), (flamme(d, [(0, 260), (k, 3200), (1.4, 1500), (d, 500)], courbe(d, [(0, .1), (k, 1), (1.3, .6), (d, 0)])), 0, .9), (grand_coup(48, 1.2, .3), k, 1.1), (inst(61, [(k, m, 1.6, 114) for m in (50, 57, 62, 66, 69)] + [(.0, 62, .18, 100), (.2, 69, .18, 106)], d), 0, 1.3), (choeur([(k, m, 1.8, 112) for m in (62, 66, 69, 74, 78)], d, .03), 0, 1.3), (inst(9, [(k + .05 * i, m, .5, 96) for i, m in enumerate((86, 90, 93, 98, 102))], d), 0, .6), (inst(47, [(k, 38, 1, 122)], d), 0, 1), (grains(d, 130, 1500, 8500, (.002, .008), [(0, .2), (k, 1), (d, 0)], 4), 0, .4), (battement(4, .24, 230, .85), k, .8)), 1.5, .26, stereo=True)
@son("ignis_vol", -11, stereo=True, ogg=True)
def _():
    d = 2.2; b = np.zeros(1)
    for i in range(4): b = mets(b, mix((flamme(.5, [(0, 300), (.14, 1500), (.5, 350)], env(.5, .06, .11)), 0, 1), (bande(bruit(.3), 190, .8) * env(.3, .05, .07), 0, 1.3)), .46 * i, 1 - .08 * i)
    x = mix(b, (filtre(rose(d), 90, 900) * np.sin(np.pi * T(d) / d), 0, .35), (grains(d, 90, 1600, 8000, (.002, .008), None, 4), 0, .35), (inst(52, [(0, 57, 1.9, 84), (0, 64, 1.9, 84)], d) * np.sin(np.pi * T(d) / d), 0, .7))[:int(d * SR)]; p = courbe((len(x) + .5) / SR, [(0, .2), (d, .8)])[:len(x)]; return espace(np.stack([x * np.cos(p * np.pi / 2), x * np.sin(p * np.pi / 2)], -1), .9, .2, stereo=True)
@son("ignis_oeuf", -11, stereo=True, ogg=True)
def _():
    """L'œuf de braise : il tombe, puis son cœur bat de plus en plus vite pendant les 2,5 s."""
    d = 2.6; y = mix((bouche(flamme(.6, [(0, 2500), (.5, 300), (.6, 200)], env(.6, .01, .2)), .59), 0, .7), (pierre(.4, 260, .06), .05, .6), (grand_coup(62, .5, .1), .05, .7), (inst(98, [(.05, 62, 1.5, 60)], d), 0, .5)); t = .55; i = 0
    while t < 2.45: g_ = .45 + .55 * t / 2.5; y = mets(y, mix((sature(coup_sourd(74, .2, .05), 2.4), 0, 1), (sature(coup_sourd(66, .2, .05), 2.4), .11, .7), (grains(.2, 10, 1800, 7000, (.002, .007), None, 4), 0, .35), (verre(.4, 440 * 2 ** ((62 + (0, 2, 4, 7, 9, 12)[min(i, 5)] + 12 - 69) / 12), .1), 0, .25)), t, g_); t += .5 * .84 ** i; i += 1
    return espace(mix(y, (flamme(d, [(0, 300), (d, 1300)], courbe(d, [(0, 0), (.5, .2), (2.4, 1), (d, 0)])), 0, .3), (craque(d, 26, 900, [(0, .1), (d, 1)]), 0, .3)), .9, .2, stereo=True)
@son("ignis_renait", -8, stereo=True, ogg=True)
def _():
    """Le grand moment : la coquille cède, un souffle, puis l'oiseau, la quinte et l'accord de ré majeur."""
    d = 4.4; k = .55; th = [(k, 74, .18, 116), (k + .2, 81, .18, 118), (k + .4, 86, .5, 122), (k + .95, 88, .22, 120), (k + 1.2, 90, 1.7, 126)]; bas = [(t, n - 12, l, v) for t, n, l, v in th]; ac = [(k, n, .9, 112) for n in (38, 50, 57, 62, 66, 69)] + [(k + 1.2, n, 2, 120) for n in (38, 50, 57, 62, 66, 69, 74, 78)]
    m = T(.5) / .5; av = mix((balaye(bruit(.5), [(0, 250), (.5, 6500)], 1.1) * m ** 2, 0, .8), (craque(.5, 22, 1100, [(0, .2), (.5, 1)]), 0, .8), (inst(47, [(.05 * i, 45, .06, 50 + 6 * i) for i in range(10)], .5), 0, .9)); av = bouche(av, .49)
    return espace(mix((av, 0, .8), (pierre(.4, 700, .04), .5, .8), (grand_coup(42, 1.5, .36, 3), k, 1.4), (bande(bruit(.25), 1700, .5) * env(.25, .0005, .04), k, 1), (flamme(3, [(0, 600), (.3, 3600), (1.2, 1700), (3, 500)], courbe(3, [(0, .3), (.2, 1), (1.2, .7), (3, 0)])), k, .8), (appel_rapace(.9, 2349), k + .3, .4), (inst(61, bas, d), 0, 1.5), (inst(60, bas, d), 0, 1), (inst(48, ac, d), 0, 1.3), (choeur(ac + [(t, n, l, v) for t, n, l, v in th], d, .01), 0, 1.6), (inst(9, th, d), 0, .8), (inst(14, [(k, 62, 1.5, 114), (k + 1.2, 69, 2.5, 114)], d), 0, 1.1), (inst(47, [(k, 38, 1, 124)] + [(k + .85 + .045 * i, 45, .06, 70 + 6 * i) for i in range(8)] + [(k + 1.2, 38, 2, 127)], d), 0, 1.2), (inst(0, [(k, 49, 2, 104), (k + 1.2, 57, 2, 110)], d, True), 0, .6), (inst(46, [(k + 1.2 + .04 * i, p, 1.3, 94) for i, p in enumerate((50, 57, 62, 66, 69, 74, 78, 81, 86, 90, 93, 98))], d), 0, 1.2), (grand_coup(44, 1.3, .32), k + 1.2, 1), (grains(3.2, 170, 1500, 9000, (.002, .008), [(0, 1), (3.2, 0)], 4), k, .35)), 2.1, .28, stereo=True)
# ---------- Abysse : l'eau noire ----------
@son("abysse_tir", -11.5, 3)
def _(): k = r(.93, 1.07); d = .6; return espace(mix((sature(coup_sourd(70 * k, .4, .08), 2.6), 0, 1), (goutte(.35, 95 * k, 330 * k, .08), 0, 1), (balaye(bruit(d), [(0, 260), (.1, 1700), (d, 400)], 1.2) * env(d, .01, .12), 0, 1), (eau(.5, 16, 250, 1100, [(0, 1), (.5, 0)]), .03, .5), (bete([(0, 60 * k, 0, "u"), (.05, 78 * k, 1, "o"), (.28, 58, 0, "u")], .5, .6), 0, .4)), .5, .18)
@son("abysse_tentacule", -11, 3)
def _():
    k = r(.93, 1.08); d = .85; return espace(mix((grains(.3, 34, 200, 1600, (.006, .02), [(0, .5), (.12, 1), (.3, 0)], 2), 0, .8), (sature(coup_sourd(58 * k, .5, .11), 2.8), .09, 1.1), (osc(.5, [(0, 70 * k), (.18, 230 * k), (.5, 120 * k)], "tri") * env(.5, .05, .12), .05, .5), (balaye(bruit(.55), [(0, 300), (.16, 2400), (.55, 500)], 1.3) * env(.55, .05, .12), .07, 1), (bande(bruit(.12), 1100, .8) * env(.12, .001, .02), .3, 1), (goutte(.2, 210 * k, 520 * k, .04), .3, .7), (eau(.5, 18, 300, 1500, [(0, 1), (.5, 0)]), .28, .5)), .5, .16)
@son("abysse_maelstrom", -9, stereo=True, ogg=True)
def _():
    """Trois secondes de tourbillon : la vitesse monte, le son tourne d'une oreille à l'autre."""
    d = 3.4; f = courbe(d, [(0, .8), (2.8, 4.2), (d, 4.5)]); ph = np.cumsum(f) / SR; a = courbe(d, [(0, 0), (.4, .7), (2.7, 1), (3.0, .9), (d, 0)]); x = (norme(balaye(bruit(d), [(0, 260), (2.9, 1500), (d, 350)], .9)) * (1 + .6 * np.sin(2 * np.pi * ph)) + .8 * norme(filtre(rose(d), 40, 300)) * (1 + .4 * np.sin(2 * np.pi * ph + 2)) + .4 * norme(eau(d, 90, 180, 900))[:int(d * SR)]) * a
    p = .5 + .4 * np.sin(2 * np.pi * ph / 2); y = np.stack([x * np.cos(p * np.pi / 2), x * np.sin(p * np.pi / 2)], -1); g = inst(53, [(.1, 38, 3, 104), (.1, 45, 3, 100), (1, 50, 2.2, 100), (1.8, 51, 1.4, 108)], d) * a[:int(d * SR)]; u = inst(58, [(0, 26 + 12, .7, 112), (1, 37, .8, 114), (2, 36, .9, 118)], d); z = osc(d, [(0, 52), (2.8, 104), (d, 60)], "tri") * a
    return espace(mix((y, 0, .8), *[(np.stack([q, q], -1), 0, h_) for q, h_ in ((g, 1.5), (u, 1.1), (z, .35), (sature(coup_sourd(45, .9, .2), 2.6), .9))]), 1.5, .26, stereo=True)
@son("abysse_recrache", -9.5, stereo=True, ogg=True)
def _(): d = 1.7; return espace(mix((bete([(0, 70, 0, "m"), (.06, 95, .7, "u"), (.16, 190, 1, "O"), (.4, 130, .8, "a"), (.7, 70, 0, "o")], .5, .8), 0, .8), (sature(coup_sourd(50, .9, .2), 3), .14, 1.2), (balaye(bruit(1.2), [(0, 500), (.1, 3400), (1.2, 500)], .8) * env(1.2, .02, .24), .13, 1.1), (eau(1.3, 70, 250, 1900, [(0, 1), (.4, .7), (1.3, 0)]), .15, .7), (goutte(.5, 90, 420, .12), .1, .9), (inst(47, [(.14, 38, 1, 120)], d), 0, .9)), 1.1, .22, stereo=True)
@son("abysse_super", -8.5, stereo=True, ogg=True)
def _():
    d = 2.8; k = .35; return espace(mix((bete([(0, 48, 0, "u"), (.15, 62, .9, "o"), (k, 88, 1, "O"), (1.1, 74, 1, "a"), (1.9, 46, 0, "u")], .46, .9), 0, .9), (inst(58, [(k, 29, 1.6, 122), (k, 36, 1.6, 116)], d), 0, 1.3), (inst(57, [(k, m, 1.5, 114) for m in (41, 48, 49)], d), 0, 1), (inst(53, [(k, m, 1.8, 112) for m in (41, 53, 60, 61)], d), 0, 1.2), (grand_coup(40, 1.5, .36), k, 1.2), (eau_noire(d, [(0, 200), (.6, 900), (d, 260)], courbe(d, [(0, .2), (.5, 1), (1.8, .5), (d, 0)])), 0, .7), (inst(14, [(k, 53, 2, 116)], d), 0, 1.1), (eau(d, 50, 180, 900, [(0, .4), (.6, 1), (d, .1)]), 0, .4)), 2, .3, stereo=True)
# ---------- Fenrir : givre et lune ----------
@son("fenrir_tir", -11, 3)
def _():
    k = r(.94, 1.07); y = np.zeros(1)
    for i in range(3): y = mets(y, mix((souffle(.15, [(0, 1100), (.05, 4600 + 500 * i), (.15, 1500)], 1.4), 0, 1.1), (lame(.2, (2300 + 380 * i) * k, .025), .025, .2)), .02 * i, 1 - .15 * i)
    return espace(mix(y, (bete([(0, 130 * k, 0, "r"), (.03, 175 * k, 1, "a"), (.13, 140 * k, .7, "O"), (.24, 95, 0, "r")], .66, .9), 0, .75), (sature(coup_sourd(92 * k, .25, .05), 2.6), .04, 1), (givre(.35, 14), .05, .3)), .4, .16)
@son("fenrir_faux", -9.5, 2)
def _(): k = r(.96, 1.05); d = 1.0; return espace(mix((souffle(.5, [(0, 400), (.2, 5200), (.5, 1200)], 1.1), 0, 1.3), (acier(.8, 830 * k, .22), .16, .45), (osc(.4, [(0, 180), (.18, 420), (.4, 90)], "scie") * env(.4, .08, .08), 0, .2), (grand_coup(58, .7, .15), .17, 1.1), (givre(.8, 46), .17, .55), (pierre(.3, 900 * k, .03), .17, .5)), .9, .24)
@son("fenrir_mord", -11.5, 3)
def _(): k = r(.92, 1.08); return espace(mix((bete([(0, 150 * k, 0, "r"), (.03, 210 * k, 1, "E"), (.1, 170 * k, .8, "a"), (.2, 100, 0, "r")], .7, .9), 0, .8), (bois(.1, 1050 * k, .01), .07, 1.2), (bois(.1, 720 * k, .012), .078, 1), (bande(bruit(.08), 900, 1) * env(.08, .001, .015), .07, 1.2), (sature(coup_sourd(120, .16, .035), 2.4), .07, .8), (givre(.25, 7), .08, .2)), .25, .1)
@son("fenrir_hurle", -10, stereo=True, ogg=True)
def _():
    d = 3.0; h1 = hurlement(d, [(0, 230, 0, "u"), (.12, 262, .6, "u"), (.55, 440, 1, "O"), (1.7, 466, .95, "o"), (2.3, 392, .6, "u"), (2.75, 294, 0, "u")]); h2 = hurlement(d, [(0, 200, 0, "u"), (.2, 220, .5, "u"), (.7, 349, 1, "o"), (1.6, 370, .8, "o"), (2.3, 262, 0, "u")], .8); y = np.zeros((int(d * SR) + SR, 2)); y = mets(y, h1[:, None] * np.array([.8, .7]), 0, 1); y = mets(y, h2[:, None] * np.array([.25, .8]), .42, .3); y = mets(y, h2[:, None] * np.array([.8, .2]), .75, .18)
    return espace(mix(y, (np.stack([souffle(d, [(0, 500), (1.2, 1500), (d, 600)], 1.8)] * 2, -1), 0, .2), (inst(52, [(.3, m, 2.2, 70) for m in (57, 62, 69)], d, stereo=True), 0, .4)), 2.6, .42, clair=4500, stereo=True)
@son("fenrir_super", -8.5, stereo=True, ogg=True)
def _():
    d = 3.2; k = .5; return espace(mix((bete([(0, 70, 0, "r"), (.15, 95, .8, "r"), (k, 190, 1, "a"), (1.1, 150, 1, "O"), (1.7, 80, 0, "r")], .55, 1.0), 0, 1), (hurlement(d, [(0, 190, 0, "u"), (k, 220, .3, "u"), (k + .4, 392, 1, "O"), (2.1, 415, .8, "o"), (2.8, 294, 0, "u")]), .1, .5), (chaine(.5, 26, 1500, [(0, .3), (.35, 1), (.5, 0)]), k - .15, .5), (grand_coup(43, 1.4, .33), k, 1.2), (givre(1.8, 90), k, .5), (inst(60, [(k, m, 1.8, 116) for m in (43, 50, 55, 58)], d), 0, 1.4), (choeur([(k, m, 2, 108) for m in (55, 58, 62, 67)], d, .04), 0, 1), (inst(47, [(.05 * i, 43, .06, 40 + 7 * i) for i in range(10)] + [(k, 38, 1.4, 124)], d), 0, 1.1), (inst(14, [(k, 55, 2, 108)], d), 0, .7), (bande(bruit(.2), 2000, .5) * env(.2, .0005, .035), k, .8)), 1.9, .3, stereo=True)

# ---------- Voix ----------
V = dict(
 clapet=dict(taille=1.05, pente=-6.5, souffle=.1, grogne=.12, tremble=.012, nez=.4, sat=1.5), zigzag=dict(taille=1.22, pente=-8, souffle=.3, tremble=.018, larg=.95, sat=1.3), musette=dict(taille=.82, pente=-7, souffle=.16, grogne=.25, tremble=.008, vib=(.012, 5), larg=1.15, sat=1.5), melie=dict(taille=1.28, pente=-8, souffle=.12, tremble=.01, vib=(.018, 7), croasse=86, sat=1.3),
 bricole=dict(taille=1.14, pente=-6, souffle=.14, grogne=.22, tremble=.02, nez=.35, larg=.9, sat=1.7), vesper=dict(taille=.96, pente=-10, souffle=.28, tremble=.005, vib=(.014, 5.6), larg=.85, sat=1.1), nuance=dict(taille=1.08, pente=-9, souffle=.16, tremble=.022, vib=(.02, 3.2), nez=.2, larg=.8), rocaille=dict(taille=.7, pente=-7.5, souffle=.26, grogne=.35, tremble=.02, vib=(.022, 4), larg=1.3, sat=1.6),
 argus=dict(taille=.98, pente=-5.5, souffle=.1, tremble=.005, vib=(.012, 6), nez=.45, larg=.9, sat=1.5), kabuto=dict(taille=.8, pente=-5.5, souffle=.2, grogne=.6, tremble=.012, larg=1.2, sat=2), ignis=dict(taille=.9, pente=-7, souffle=.2, tremble=.005, vib=(.012, 5), larg=1, sat=1.4), abysse=dict(taille=.5, pente=-6, souffle=.25, grogne=.7, tremble=.018, larg=1.5, sat=2.1), fenrir=dict(taille=.62, pente=-5.5, souffle=.3, grogne=.85, tremble=.025, larg=1.4, sat=2.2))
P = dict(
 clapet=dict(choix=[(0, 230, 0, "e"), (.02, 270, 1, "E"), (.09, 250, .1, "e"), (.13, 280, 1, "E"), (.2, 260, .1, "e"), (.24, 350, 1, "a"), (.4, 310, 0, "E")], joie=[(0, 300, 0, "e"), (.02, 340, 1, "e"), (.07, 320, .05, "e"), (.1, 350, 1, "e"), (.15, 330, .05, "e"), (.18, 380, 1, "E"), (.26, 350, .1, "e"), (.3, 450, 1, "a"), (.5, 390, 0, "E")], ko=[(0, 430, 0, "E"), (.03, 480, 1, "a"), (.18, 340, .9, "E"), (.3, 280, .3, "e"), (.36, 300, .7, "o"), (.6, 170, 0, "u")], super=[(0, 210, 0, "m"), (.05, 240, .8, "o"), (.18, 260, .2, "m"), (.23, 390, 1, "a"), (.5, 420, .9, "a"), (.64, 330, 0, "E")]),
 zigzag=dict(choix=[(0, 460, 0, "i"), (.02, 540, 1, "i"), (.07, 510, .05, "i"), (.1, 700, 1, "a"), (.22, 760, 0, "E")], joie=[(0, 560, 0, "u"), (.03, 640, 1, "u"), (.12, 900, 1, "i"), (.2, 820, .1, "i"), (.24, 700, 1, "u"), (.32, 980, 1, "i"), (.46, 900, 0, "i")], ko=[(0, 880, 0, "i"), (.02, 1020, 1, "i"), (.12, 760, .8, "E"), (.22, 520, .2, "a"), (.27, 560, .7, "9"), (.48, 300, 0, "u")], super=[(0, 400, 0, "a"), (.04, 480, 1, "a"), (.11, 460, .05, "a"), (.15, 540, 1, "a"), (.22, 520, .05, "a"), (.26, 820, 1, "i"), (.55, 900, .8, "i"), (.62, 800, 0, "i")]),
 musette=dict(choix=[(0, 140, 0, "m"), (.06, 165, .8, "m"), (.18, 165, .5, "o"), (.25, 220, 1, "O"), (.42, 196, .8, "a"), (.6, 165, 0, "o")], joie=[(0, 165, 0, "O"), (.04, 196, 1, "o"), (.14, 190, .15, "o"), (.19, 220, 1, "O"), (.29, 215, .15, "o"), (.34, 294, 1, "a"), (.7, 285, 0, "a")], ko=[(0, 260, 0, "a"), (.04, 294, 1, "O"), (.22, 208, .9, "O"), (.42, 160, .3, "o"), (.5, 175, .6, "u"), (.85, 98, 0, "u")], super=[(0, 147, 0, "e"), (.05, 165, 1, "e"), (.17, 165, .2, "m"), (.23, 220, 1, "a"), (.4, 220, .3, "o"), (.46, 294, 1, "a"), (.9, 294, .8, "a"), (1.05, 262, 0, "O")]),
 melie=dict(choix=[(0, 440, 0, "m"), (.05, 494, .9, "m"), (.16, 520, .7, "i"), (.24, 659, 1, "i"), (.42, 620, 0, "e")], joie=[(0, 587, 0, "i"), (.03, 659, 1, "i"), (.12, 640, .2, "m"), (.17, 740, 1, "i"), (.26, 720, .2, "m"), (.31, 880, 1, "i"), (.6, 860, 0, "i")], ko=[(0, 800, 0, "i"), (.04, 920, 1, "i"), (.18, 700, .8, "E"), (.36, 480, .6, "9"), (.65, 240, 0, "m")], super=[(0, 392, 0, "m"), (.1, 440, .9, "m"), (.26, 587, 1, "a"), (.42, 587, .3, "m"), (.48, 784, 1, "i"), (.8, 800, .6, "i"), (.88, 740, 0, "i")]),
 bricole=dict(choix=[(0, 330, 0, "i"), (.02, 390, 1, "E"), (.08, 360, .1, "r"), (.12, 330, .8, "r"), (.2, 350, .6, "r"), (.25, 470, 1, "a"), (.4, 420, 0, "E")], joie=[(0, 380, 0, "i"), (.02, 450, 1, "i"), (.07, 420, .05, "i"), (.1, 460, 1, "e"), (.15, 430, .05, "e"), (.18, 500, 1, "E"), (.24, 460, .05, "e"), (.27, 600, 1, "a"), (.48, 500, 0, "a")], ko=[(0, 560, 0, "a"), (.02, 660, 1, "a"), (.14, 480, .9, "E"), (.24, 400, .15, "r"), (.3, 430, .8, "r"), (.42, 300, .5, "O"), (.6, 180, 0, "u")], super=[(0, 280, 0, "r"), (.06, 320, .9, "r"), (.2, 350, .8, "r"), (.26, 540, 1, "a"), (.4, 520, .1, "r"), (.45, 640, 1, "i"), (.66, 580, 0, "i")]),
 vesper=dict(choix=[(0, 165, 0, "m"), (.08, 185, .8, "u"), (.26, 208, 1, "O"), (.5, 196, .8, "a"), (.78, 139, 0, "u")], joie=[(0, 196, 0, "a"), (.05, 220, 1, "a"), (.16, 208, .1, "a"), (.22, 233, 1, "a"), (.33, 220, .1, "a"), (.39, 277, 1, "a"), (.6, 262, .6, "a"), (.8, 208, 0, "O")], ko=[(0, 330, 0, "a"), (.04, 392, 1, "E"), (.25, 294, .9, "a"), (.5, 196, .5, "O"), (.85, 104, 0, "u")], super=[(0, 147, 0, "u"), (.1, 165, .8, "o"), (.32, 233, 1, "a"), (.6, 311, 1, "i"), (.85, 294, .5, "i"), (1.0, 220, 0, "u")]),
 nuance=dict(choix=[(0, 260, 0, "o"), (.06, 300, 1, "O"), (.2, 460, .9, "a"), (.36, 340, .9, "E"), (.55, 420, 0, "y")], joie=[(0, 300, 0, "u"), (.05, 420, 1, "u"), (.18, 600, 1, "y"), (.32, 440, 1, "a"), (.5, 660, .9, "i"), (.66, 600, 0, "y")], ko=[(0, 620, 0, "a"), (.04, 720, 1, "y"), (.2, 420, 1, "O"), (.36, 500, .7, "a"), (.7, 190, 0, "u")], super=[(0, 240, 0, "u"), (.1, 320, 1, "O"), (.3, 640, 1, "a"), (.46, 480, 1, "E"), (.66, 760, .9, "i"), (.82, 700, 0, "i")]),
 rocaille=dict(choix=[(0, 78, 0, "m"), (.12, 92, .9, "m"), (.35, 98, .7, "o"), (.5, 123, 1, "O"), (.95, 98, 0, "u")], joie=[(0, 98, 0, "o"), (.07, 110, 1, "o"), (.2, 104, .15, "o"), (.28, 117, 1, "O"), (.42, 110, .15, "o"), (.5, 131, 1, "a"), (.72, 123, .5, "O"), (1.0, 98, 0, "o")], ko=[(0, 147, 0, "a"), (.06, 165, 1, "O"), (.4, 117, .9, "O"), (.75, 82, .5, "u"), (1.2, 58, 0, "u")], super=[(0, 73, 0, "o"), (.12, 87, 1, "o"), (.4, 131, 1, "a"), (.85, 147, 1, "a"), (1.2, 104, 0, "O")]),
 argus=dict(choix=[(0, 440, 0, "i"), (.05, 523, 1, "i"), (.2, 784, 1, "a"), (.5, 740, .9, "O"), (.68, 494, 0, "o")], joie=[(0, 523, 0, "i"), (.04, 622, 1, "i"), (.12, 784, 1, "a"), (.24, 700, .1, "a"), (.29, 622, 1, "i"), (.38, 880, 1, "a"), (.72, 780, 0, "O")], ko=[(0, 830, 0, "a"), (.04, 988, 1, "a"), (.3, 740, .9, "O"), (.6, 440, .5, "o"), (.8, 262, 0, "u")], super=[(0, 392, 0, "i"), (.06, 494, 1, "i"), (.22, 740, 1, "a"), (.45, 730, .2, "a"), (.52, 587, 1, "i"), (.66, 880, 1, "a"), (1.05, 830, .7, "O"), (1.2, 620, 0, "o")]),
 kabuto=dict(choix=[(0, 165, 0, "o"), (.03, 196, 1, "O"), (.14, 180, .1, "o"), (.24, 220, 1, "a"), (.36, 165, 0, "a")], joie=[(0, 175, 0, "a"), (.03, 208, 1, "a"), (.11, 196, .05, "a"), (.17, 220, 1, "a"), (.25, 208, .05, "a"), (.31, 262, 1, "O"), (.58, 220, 0, "O")], ko=[(0, 294, 0, "a"), (.03, 330, 1, "a"), (.2, 233, .9, "O"), (.5, 110, 0, "u")], super=[(0, 131, 0, "m"), (.1, 147, .6, "m"), (.34, 156, .5, "e"), (.4, 294, 1, "a"), (.62, 330, 1, "a"), (.75, 233, 0, "a")]),
 ignis=dict(choix=[(0, 262, 0, "u"), (.1, 294, 1, "o"), (.36, 440, 1, "a"), (.8, 440, .8, "a"), (1.05, 392, 0, "O")], joie=[(0, 294, 0, "a"), (.06, 330, 1, "a"), (.22, 330, .3, "o"), (.3, 440, 1, "a"), (.5, 440, .4, "a"), (.58, 587, 1, "a"), (1.05, 580, 0, "i")], ko=[(0, 523, 0, "a"), (.05, 659, 1, "a"), (.35, 494, .9, "O"), (.7, 330, .5, "o"), (1.15, 196, 0, "u")], super=[(0, 220, 0, "o"), (.12, 294, 1, "O"), (.42, 440, 1, "a"), (.85, 587, 1, "a"), (1.3, 587, .7, "i"), (1.5, 494, 0, "a")]),
 abysse=dict(choix=[(0, 55, 0, "u"), (.12, 69, 1, "o"), (.4, 73, .8, "O"), (.6, 87, 1, "a"), (1.1, 55, 0, "u")], joie=[(0, 65, 0, "o"), (.06, 82, 1, "O"), (.2, 73, .1, "o"), (.3, 87, 1, "O"), (.46, 78, .1, "o"), (.55, 98, 1, "a"), (.85, 82, .6, "O"), (1.15, 58, 0, "u")], ko=[(0, 110, 0, "a"), (.06, 131, 1, "a"), (.4, 92, 1, "O"), (.85, 62, .6, "u"), (1.4, 41, 0, "u")], super=[(0, 49, 0, "m"), (.15, 62, 1, "u"), (.45, 98, 1, "O"), (.9, 117, 1, "a"), (1.3, 98, .8, "O"), (1.65, 52, 0, "u")]),
 fenrir=dict(choix=[(0, 85, 0, "r"), (.1, 98, 1, "r"), (.38, 110, .8, "r"), (.5, 165, 1, "a"), (.75, 131, .7, "O"), (.95, 87, 0, "r")], joie=[(0, 110, 0, "a"), (.05, 139, 1, "a"), (.17, 123, .1, "r"), (.24, 147, 1, "a"), (.36, 131, .1, "r"), (.44, 185, 1, "a"), (.8, 147, 0, "O")], ko=[(0, 262, 0, "i"), (.04, 330, 1, "E"), (.25, 220, 1, "a"), (.6, 131, .7, "O"), (1.1, 65, 0, "r")], super=[(0, 78, 0, "r"), (.12, 98, 1, "r"), (.35, 123, 1, "r"), (.5, 220, 1, "a"), (.95, 247, 1, "a"), (1.25, 147, .7, "O"), (1.5, 82, 0, "r")]))
def voix_heros(n, q):
    def f():
        p = P[n][q]; y = voix(p, **V[n]); D = len(y) / SR; dbl = lambda k, t=1.0, g=1.0: [(a, b * k, c * g, e) for a, b, c, e in p]
        if n == "clapet": y = mix(y, *[(bois(.07, 1500 - 160 * i, .008), D * (.92 if q != "ko" else .6) + .07 * i, .55) for i in range(3 if q == "joie" else 2)])
        if n == "zigzag": y = mix(y, *[(coup_sourd(170, .07, .014), D + .055 * i, .4) for i in range(4 if q == "joie" else 2 if q != "ko" else 1)], (souffle(D, [(0, 2500), (D, 5000)], 1.5), 0, .08))
        if n == "musette": c = {"choix": (57, 62), "joie": (62, 66, 69), "ko": (57, 60, 63), "super": (62, 66, 69, 74)}[q]; z = soufflet(c, D * .7); y = mix(y, (z * env((len(z) + .5) / SR, .05, .25, D * .35), D * .2, .5))
        if n == "melie": y = mix(y, (norme(ailes(D, courbe(D, [(a, b * .5) for a, b, _, _ in p] + [(D + 1, 250)]))) * np.sin(np.pi * T(D) / D) ** .6, 0, .16))
        if n == "bricole": y = mix(y, (lame(.3, {"choix": 1760, "joie": 2093, "ko": 880, "super": 2349}[q], .05), D * .9, .22), (bois(.06, 900, .008), D * .9 + .07, .3))
        if n == "vesper": y = mix((y, 0, 1), (voix(dbl(2.0), 1.1, -15, .4, vib=(.02, 5)), .02, .16), (ultrason(.12, 3300, 3), D * .85, .07)); return espace(y, 1.0, .24)
        if n == "nuance": y = mix(y, (goutte(.12, 420, 1200, .025), D * .95, .45), (eau(D, 4, 500, 1500), 0, .1))
        if n == "rocaille": y = mix((y, 0, 1), (norme(grince(D, [(0, 35), (D, 55)])), 0, .08), (grains(D, 24, 300, 1800, (.005, .016), None, 2), 0, .12), (eau(D, 4, 900, 1900), 0, .08)); return espace(y, .8, .2)
        if n == "argus": y = mix((y, 0, 1), (voix(dbl(1.006), 1.1, -7, .15, vib=(.01, 5.2), nez=.4), .012, .4)); y = mix(y, (inst(46, [(D * .7 + .035 * i, m, .4, 80) for i, m in enumerate((74, 78, 81, 86) if q != "ko" else (74, 70, 67))], D + .6), 0, .4)); return espace(y, .8, .22)
        if n == "kabuto": y = mix(y, (bois(.1, 820, .012), D * .95, .7), (acier(.3, 2900, .05), D * .95 + .01, .12)); return espace(y, .55, .16)
        if n == "ignis":  # voix double à la quinte, octave de feu, cri de rapace
            y = mix((y, 0, 1), (voix(dbl(.5), .72, -7, .2, .3, vib=(.01, 4.5)), .01, .5), (voix(dbl(1.498), 1.05, -11, .2, vib=(.013, 5.5)), .02, .35), (flamme(D, [(0, 500), (D * .5, 1800), (D, 700)], np.sin(np.pi * T(D) / D)), 0, .22), (grains(D, 22, 1800, 8000, (.002, .007), None, 4), 0, .22))
            if q in ("super", "ko", "choix"): y = mix(y, (appel_rapace(.5 if q != "super" else .8, {"super": 2600, "choix": 2100, "ko": 1700}[q]), D * .5, .14))
            return espace(filtre(y, 110, None, 1), 1.5, .3)
        if n == "abysse":  # deux gorges, des bulles, le fond de l'eau
            y = mix((y, 0, 1), (voix(dbl(1.5), .62, -8, .2, .5, vib=(.02, 3.5)), .02, .45), (voix(dbl(3.01), .9, -14, .3), .03, .14), (eau(D, 14, 150, 700), 0, .22), (goutte(.3, 90, 300, .07), D * .8, .35)); y = y * (1 + .22 * np.sin(2 * np.pi * 6.5 * T(len(y) / SR + .01)[:len(y)])); return espace(filtre(y, 70, 5200, 1), 1.6, .32, clair=3000)
        if n == "fenrir":
            y = mix((y, 0, 1), (voix(dbl(.5), .5, -5, .3, .8, larg=1.5, sat=2), .01, .45), (givre(D + .3, 16, [(0, .2), (D, 1), (D + .3, 0)]), 0, .16))
            if q in ("joie", "super", "choix"): z = {"joie": .5, "super": .9, "choix": .55}[q]; y = mix(y, (hurlement(z + .5, [(0, 220, 0, "u"), (.15, 262, .8, "u"), (z * .6, 415, 1, "O"), (z, 392, .7, "o"), (z + .4, 277, 0, "u")]), D * .72, .42))
            return espace(y, 1.4, .28, clair=4500)
        return espace(y, .3, .1)
    return f
for n in P:
    for q in P[n]: S[f"{n}_voix_{q}"] = (voix_heros(n, q), {"ignis": -11.5, "abysse": -11.5, "fenrir": -11.5}.get(n, -13) - (q == "choix"), 1, {})

# ---------- La carte mythique ----------
@son("carte_mythique", -8.5, stereo=True, ogg=True)
def _():
    """Le cœur bat, tout se tait ; un éclat, puis les trois mythiques parlent l'un après l'autre et le thème de Sève éclate. L'éclat tombe à 2,00 s."""
    d = 9.6; k = 2.0; u = .30; st = lambda x: np.stack([x, x], -1)
    coeur = mix(*[(mix((grand_coup(52, .5, .1), 0, 1), (grand_coup(46, .5, .1), .17, .75)), t, g_) for t, g_ in ((0, .55), (.62, .75), (1.16, 1))])
    m = T(1.88) / 1.88; mont = mix((inst(53, [(0, 38, 1.8, 90), (0, 45, 1.8, 90), (.6, 50, 1.2, 96), (1.2, 53, .6, 104), (1.2, 56, .6, 104)], 1.88) * (.25 + .75 * m), 0, 1.5), (inst(44, [(.6, 62, 1.2, 84), (.6, 68, 1.2, 84), (1.2, 74, .6, 104), (1.2, 80, .6, 104)], 1.88) * m, 0, 1.3), (balaye(bruit(1.88), [(0, 200), (1.88, 8500)], 1.3) * m ** 3, 0, .9), (osc(1.88, [(0, 55), (1.88, 440)], "tri") * m ** 2, 0, .22), (inst(47, [(.8 + .04 * i, 38, .06, 34 + 3.4 * i) for i in range(26)], 1.88), 0, 1)); mont = bouche(mix((mont, 0, 1), (coeur, 0, .75))[:int(1.9 * SR)], 1.84, .03)
    # à l'éclat : ré mineur, un hurlement, un cri de feu, un grondement d'eau ; puis le majeur
    j = k + 1.65; th = [(j, 81, u, 118), (j + u, 86, u, 120), (j + 2 * u, 88, u, 122), (j + 3 * u, 90, 2 * u, 125), (j + 5 * u, 93, u, 122), (j + 6 * u, 95, u, 124), (j + 7 * u, 98, 3.0, 127)]; bas = [(t, n - 12, l, v) for t, n, l, v in th]; grave = [(t, n - 24, l, v) for t, n, l, v in th]
    ac = [(k, n, 1.5, 116) for n in (26, 38, 50, 57, 62, 65, 69)] + [(j, n, 3 * u, 114) for n in (38, 50, 57, 62, 66, 69, 74)] + [(j + 3 * u, n, 2 * u, 116) for n in (43, 55, 59, 62, 67, 71, 74)] + [(j + 5 * u, n, 2 * u, 118) for n in (45, 57, 61, 64, 69, 73)] + [(j + 7 * u, n, 3.4, 124) for n in (26, 38, 50, 57, 62, 66, 69, 74, 78, 81)]
    f = j + 7 * u; pluie = np.zeros((1, 2))
    for i in range(44): p = r(0, 1); pluie = mets(pluie, verre(.8, float(440 * 2 ** ((int(G(None, 86, 90, 93, 98, 102, 105, 110)) - 69) / 12)), r(.08, .25))[:, None] * np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)]), f + .05 + r(0, 2.8), r(.2, 1) * (1 - i / 60))
    I = lambda prog, n, bat=False: inst(prog, n, d, bat, stereo=True)
    return espace(mix((st(mont), 0, .7), *[(st(x), t, g_) for x, t, g_ in ((grand_coup(38, 1.9, .5, 3.2), k, 1.7), (bande(bruit(.3), 1500, .4) * env(.3, .0005, .05), k, 1.1), (tonnerre(1.8, 46), k, .6), (hurlement(1.5, [(0, 220, 0, "u"), (.2, 294, .8, "u"), (.55, 440, 1, "O"), (1.1, 440, .8, "o"), (1.5, 330, 0, "u")]), k + .15, .5), (appel_rapace(.8, 2349), k + .55, .3), (bete([(0, 50, 0, "u"), (.15, 73, 1, "o"), (.7, 73, 1, "O"), (1.2, 48, 0, "u")], .46, .9), k + .3, .4), (flamme(1.6, [(0, 700), (.3, 3000), (1.6, 600)], courbe(1.6, [(0, .4), (.3, 1), (1.6, 0)])), k, .35), (grand_coup(44, 1.2, .3), j, .9), (grand_coup(37, 2.4, .6, 3), f, 1.7), (bande(bruit(.25), 2200, .5) * env(.25, .0005, .05), f, .8), (choeur(ac + bas, d, .01), 0, 2.1))],
        (I(61, bas), 0, 1.6), (I(60, grave), 0, 1.3), (I(56, bas), 0, .7), (I(73, th), 0, .7), (I(9, th), 0, .9), (I(48, ac), 0, 1.5), (I(57, [(t, n, l, v) for t, n, l, v in ac if n < 52]), 0, .8), (I(14, [(k, 50, 1.6, 120), (j, 62, 2, 112), (f, 62, 3.4, 120), (f, 69, 3.4, 116), (f, 74, 3.4, 112)]), 0, 1.2), (I(47, [(k, 38, 1.4, 127), (j, 38, .8, 118)] + [(j + 5 * u + .04 * i, 45, .06, 60 + 4 * i) for i in range(15)] + [(f, 38, 2.4, 127)]), 0, 1.4), (I(116, [(k, 40, 1, 124), (f, 40, 1, 127), (f + .3, 45, .5, 104), (f + .45, 45, .5, 110), (f + .6, 40, 1, 120)]), 0, 1), (I(0, [(k, 49, 2, 112), (j, 57, 1.6, 100), (f, 49, 3, 116), (f, 57, 3, 112)], True), 0, .8), (I(46, [(f + .035 * i, p, 1.8, 98) for i, p in enumerate((38, 45, 50, 57, 62, 66, 69, 74, 78, 81, 86, 90, 93, 98, 102))]), 0, 1.4), (pluie, 0, .17)), 2.8, .32, stereo=True)
# ---------- Salon et réseau ----------
@son("joueur_arrive", -13)
def _(): d = 1.0; return espace(mix((bois(.1, 620, .014), 0, .9), (bois(.1, 700, .014), .09, .9), (inst(108, [(.2, 77, .14, 100), (.31, 81, .14, 104), (.42, 84, .5, 110)], d), 0, 1.8), (inst(11, [(.42, 84, .5, 92), (.42, 89, .5, 84)], d), 0, .8), (feuilles(.3, 16, 1, [(0, .4), (.2, 1), (.3, 0)]), .2, .25)), .5, .18)
@son("joueur_part", -15)
def _(): d = .9; return espace(mix((inst(108, [(0, 84, .14, 96), (.11, 81, .14, 92), (.24, 74, .5, 88)], d), 0, 1.7), (plume(.28, 3200, 900), .02, .3), (bois(.14, 260, .03), .3, .8), (coup_sourd(120, .14, .035), .3, .5)), .5, .18)
@son("pret", -12)
def _(): d = .8; return espace(mix((bois(.12, 420, .02), 0, 1), (sature(coup_sourd(130, .16, .035), 2), 0, .7), (inst(12, [(.0, 77, .1, 108), (.09, 84, .4, 114)], d), 0, 1.7), (inst(9, [(.09, 96, .3, 86)], d), 0, .5), (inst(0, [(.0, 39, .1, 78)], d, True), 0, .4)), .4, .16)
@son("trouve", -11, stereo=True, ogg=True)
def _(): d = 1.9; n = [(0, 72, .1, 104), (.09, 72, .1, 104), (.2, 77, .12, 108), (.32, 81, .12, 112), (.46, 84, .9, 118)]; return espace(mix((inst(108, n, d), 0, 1.5), (inst(61, [(t, m - 12, l, v) for t, m, l, v in n], d), 0, 1.1), (inst(9, n, d), 0, .7), (inst(48, [(.46, m, 1.1, 100) for m in (53, 60, 65, 69, 72)], d), 0, .9), (inst(46, [(.46 + .03 * i, m, .9, 84) for i, m in enumerate((65, 69, 72, 77, 81, 84, 89))], d), 0, 1), (sature(coup_sourd(80, .4, .09), 2), .46, .8), (feuilles(1, 50, 1, [(0, .2), (.5, 1), (1, 0)]), .2, .2)), 1, .22, stereo=True)
@son("cherche", -25, boucle=True, ogg=True)
def _():
    """Boucle de 4 s, repliée sur elle-même : un sonar de kalimba, deux gouttes, presque rien."""
    d = 4.0; x = espace(mix((inst(108, [(0, 77, .5, 74), (1.0, 72, .4, 60), (2.0, 79, .5, 72), (3.0, 72, .4, 60)], 3.9), 0, 1.4), (inst(11, [(0, 65, 1.2, 60), (2.0, 67, 1.2, 60)], 3.9), 0, .9), (goutte(.14, 520, 900, .025), 1.5, .2), (goutte(.14, 620, 1080, .025), 3.5, .2), *[(bois(.05, 1100, .006), .5 * i + .25, .12) for i in range(8)]), 1.2, .3); L = int(d * SR); y = np.zeros(L)
    for i in range(0, len(x), L): q = x[i:i + L]; y[:len(q)] += q
    return y
@son("lien_perdu", -13)
def _(): d = 1.1; f = lambda t, m, g_: (inst(12, [(0, m, .16, 100)], .4), t, g_); return espace(mix(f(0, 74, 1.5), f(.16, 69, 1.4), f(.36, 63, 1.4), (osc(.5, [(0, 480), (.5, 150)], "tri") * env(.5, .01, .13) * (np.sin(2 * np.pi * 17 * T(.5)) > -.2), .34, .35), (corde(.4, 196, .985, .6) * env(.4, .001, .08), .36, .7), (coup_sourd(110, .2, .05), .36, .6)), .5, .18)
@son("lien_repris", -13)
def _(): d = 1.1; f = lambda t, m, g_: (inst(12, [(0, m, .2, 102)], .6), t, g_); return espace(mix(f(0, 69, 1.4), f(.13, 74, 1.4), f(.26, 81, 1.6), (inst(11, [(.26, 81, .6, 92), (.26, 86, .6, 88)], d), 0, 1), (osc(.3, [(0, 240), (.3, 720)], "tri") * env(.3, .08, .06), 0, .25), (coup_sourd(130, .16, .04), .26, .6), (bois(.08, 800, .01), .26, .5)), .5, .18)

def fabrique(nom):
    f, niv, var, k = S[nom]; o = 0; d = 0
    for i in range(var):
        base.graine(f"{nom}{i}")
        if k.get("boucle"): x = f(); x = telephone(np.tile(x - x.mean(), 2))[len(x):]; x *= 10 ** (niv / 20) / rms_max(x)
        else: x = finit(f(), niv - 3, -2.4 if k.get("ogg") or var == 1 else -1.5, .06 if k.get("stereo") else .02)
        p = f"{SORTIE}/{nom}" + (f"_v{i + 1}" if var > 1 else "") + ".wav"; d = len(x) / SR
        for v in (p, p[:-3] + "ogg"):
            if os.path.exists(v): os.remove(v)
        if k.get("ogg") or d > .55:  # un peu de silence devant et derrière : le codec ne rogne pas l'attaque (jamais pour une boucle)
            t = f"{CACHE}/{nom}.wav"; b = np.zeros((0 if k.get("boucle") else 128,) + x.shape[1:]); sf.write(t, np.concatenate([b, x, b, b]), SR, "FLOAT"); p = p[:-3] + "ogg"; subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", t, "-c:a", "libvorbis", "-q:a", "4" if x.ndim == 2 else "5", p], check=True)
        else: sf.write(p, x, SR, "PCM_16")
        o += os.path.getsize(p)
    return nom, d, o
if __name__ == "__main__":
    noms = [n for n in S if not sys.argv[1:] or any(n == a or n.startswith(a + "_") for a in sys.argv[1:])]; os.makedirs(SORTIE, exist_ok=True); tot = 0
    for n in noms: _, d, o = fabrique(n); tot += o; print(f"{n}:{d:.2f}", end=" ", flush=True)
    print(f"\n{len(noms)} noms, {tot / 1e6:.2f} Mo")
