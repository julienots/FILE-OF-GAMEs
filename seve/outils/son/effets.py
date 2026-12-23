"""Tous les effets de Sève. Usage : effets.py [nom...]. Sortie : seve/son/sfx/*.wav (16 bits, 44,1 kHz)."""
import sys, os, numpy as np, base
from base import *
S = {}
_inst = base.inst
def inst(*a, **k): return norme(_inst(*a, **k), .4)  # niveau connu pour doser les mélanges
def son(nom, niveau=-14, var=1, **k):
    def d(f): S[nom] = (f, niveau, var, k); return f
    return d
r = lambda a, b: base.RNG.uniform(a, b)
def coup_sourd(f=90, d=.25, dc=.07, a=1.0): return a * osc(d, [(0, f * 2.4), (.03, f), (d, f * .7)]) * env(d, .001, dc)
def souffle(d, pts, q=1.2, e=None): x = balaye(bruit(d), pts, q); return x * (e if e is not None else np.sin(np.pi * np.minimum(T(d) / d, 1)) ** 1.5)
def feuilles(d, n, a=1.0, pts=None): return a * (grains(d, n, 2200, 9000, (.004, .016), pts, 2.2) + .5 * grains(d, n // 2, 900, 3000, (.006, .025), pts, 2))
def eau(d, n, fmin=300, fmax=1500, pts=None):
    y = np.zeros(int(d * SR)); L = len(y); w = None
    if pts: w = np.maximum(courbe(d, pts), 0); w /= w.sum()
    for _ in range(n):
        f = np.exp(r(np.log(fmin), np.log(fmax))); t = (base.RNG.choice(L, p=w) if w is not None else base.RNG.integers(L)) / SR; y = mets(y, goutte(.16, f, f * r(1.3, 2.2), r(.012, .045), r(.2, 1)), t)
    return y
def oiseau_bois(notes, prog=12, d=None): return inst(prog, notes, d)
# --- Tirs ---
@son("braise_tir", -12, 3)
def _():
    d = .42; return espace(mix(sature(coup_sourd(105, .3, .06), 2), (bande(bruit(d), 700, .7) * env(d, .001, .045), 0, .8), (souffle(d, [(0, 3500), (.1, 1400), (d, 500)], .9, env(d, .003, .09)), 0, .7), (grains(d, 55, 1800, 8000, (.002, .007), [(0, 1), (.12, .7), (d, 0)], 4), .01, .5), (bois(.2, 310, .025), 0, .5)), .25, .12)
@son("pic_tir", -14, 3)
def _():
    d = .22; f = r(560, 640); return mix((corde(d, f, .985, .6) * env(d, .0005, .05), 0, .8), (souffle(d, [(0, 5200), (d, 2200)], 2, env(d, .004, .04)), .004, 1.1), (bois(.12, 900, .012), 0, .6))
@son("mousse_tir", -11, 3)
def _():
    d = .5; return espace(mix((souffle(.16, [(0, 300), (.12, 900), (.16, 700)], 1), 0, .5), (sature(coup_sourd(62, .45, .1), 2.4), .07, 1.2), (pierre(.3, 210, .035), .07, .8), (grains(.35, 40, 400, 2600, (.004, .014), [(0, 1), (.35, 0)], 2), .08, .5)), .3, .12)
@son("glouk_tir", -13, 3)
def _():
    f = r(230, 280); return mix((goutte(.3, f, f * 2.6, .07), 0, 1), (goutte(.2, f * 1.9, f * 3.4, .03), .05, .5), (bande(bruit(.12), 480, 1.3) * env(.12, .004, .03), 0, .6), (eau(.3, 9, 500, 1600, [(0, 1), (.3, 0)]), .05, .35), (bois(.12, 260, .02), 0, .4))
@son("motte_tir", -13, 3)
def _():
    y = np.zeros(1)
    for i in range(3): y = mets(y, mix((souffle(.13, [(0, 1500), (.05, 4200), (.13, 1800)], 1.6), 0, 1), (modes(.12, [(2900 + 330 * i, .025, .16), (4730, .018, .1), (6200, .012, .08)]), .03, .8)), .022 * i, 1 - .2 * i)
    return mix(y, (coup_sourd(120, .16, .03), .03, .45))
@son("hulotte_tir", -12, 3)
def _():
    d = .4; return espace(mix((bande(bruit(d), 420, 1.5) * env(d, .001, .025), 0, 1.4), (osc(.12, [(0, 520), (.05, 260), (.12, 200)]) * env(.12, .001, .025), 0, .9), (souffle(d, [(0, 6500), (.1, 3600), (d, 1700)], 3, env(d, .006, .09)), 0, .9), (bois(.15, 520, .018), 0, .5)), .5, .16)
@son("luce_tir", -15, 3)
def _():
    d = .38; f = 1174.7; v = 1 + .004 * np.sin(2 * np.pi * 31 * T(d)); x = np.sin(2 * np.pi * np.cumsum(f * v * courbe(d, [(0, 1.5), (.03, 1), (d, .985)])) / SR); return espace(mix((x * env(d, .003, .08), 0, .55), (verre(.4, f * 2, .09), 0, .4), (osc(d, [(0, f / 2 * 1.4), (.04, f / 2)], "tri") * env(d, .004, .06), 0, .4), (souffle(d, [(0, 9000), (d, 4000)], 2, env(d, .002, .05)), 0, .4)), .5, .2)
@son("aman_tir", -14, 3)
def _():
    d = .6; return mix((sature(osc(.16, [(0, 210), (.06, 120), (.16, 90)]) * env(.16, .002, .04), 1.5), 0, .9), (souffle(d, [(0, 500), (.08, 1700), (d, 600)], .8, env(d, .012, .13)), 0, 1), (grains(d, 70, 3000, 9500, (.002, .006), [(0, 1), (.2, .6), (d, 0)], 3), .02, .3), (goutte(.2, 180, 330, .03), .01, .5))
# --- Supers ---
@son("braise_super", -10)
def _():
    d = 1.15; return espace(mix((sature(coup_sourd(70, .5, .13), 2.5), 0, 1), (sature(balaye(rose(d), [(0, 300), (.18, 2600), (d, 500)], .8), 1.8) * env(d, .05, .3), 0, .9), (grains(d, 170, 1500, 8000, (.002, .008), [(0, .4), (.3, 1), (d, 0)], 4), 0, .6), (osc(d, [(0, 140), (.25, 420), (d, 180)], "scie") * env(d, .04, .16), 0, .12)), .6, .18)
@son("pic_super", -11)
def _():
    d = 1.0; y = np.zeros(int(d * SR))
    for i in range(13): t = .02 + .9 * (i / 13) ** .85; y = mets(y, mix((bois(.14, r(380, 700), .02), 0, .6), (coup_sourd(r(95, 130), .12, .03), 0, .6)), t, 1 - .04 * i)
    return espace(mix(y, (balaye(bruit(d), [(0, 700), (.5, 2400), (d, 900)], 1.1) * env(d, .06, .35) * (1 + .7 * np.sin(2 * np.pi * 15 * T(d))), 0, .5), (corde(.5, 330, .99, .55), 0, .4)), .35, .12)
@son("mousse_super", -9)
def _():
    d = 1.3; v = voix([(0, 85, 0, "o"), (.08, 120, 1, "O"), (.35, 128, 1, "a"), (.75, 95, .8, "O"), (1.05, 70, 0, "o")], .62, -6, .35, .8, .5, .03, larg=1.4, sat=2.2); return espace(mix((v, 0, .9), (sature(coup_sourd(48, .9, .25), 2.5), .06, 1), (rose(d) * env(d, .05, .22) * .25, 0, 1), (pierre(.5, 140, .07), .06, .5)), .9, .22)
@son("glouk_super", -10)
def _():
    d = .5; return espace(mix((osc(d, [(0, 130), (.32, 620), (d, 900)]) * env(d, .01, .16) * (1 + .3 * np.sin(2 * np.pi * 24 * T(d))), 0, .8), (goutte(.25, 200, 700, .06), 0, .8), (souffle(d, [(0, 400), (.3, 2200), (d, 1200)], 1.2), 0, .6), (bande(bruit(.2), 300, 1) * env(.2, .003, .05), 0, .7)), .4, .12)
@son("glouk_plouf", -9)
def _():
    d = 1.1; return espace(mix((sature(coup_sourd(66, .5, .11), 2.4), 0, 1), (balaye(bruit(d), [(0, 3800), (.12, 1500), (d, 700)], .7) * env(d, .003, .16), 0, .9), (eau(d, 60, 250, 1700, [(0, .3), (.15, 1), (d, .05)]), .03, .5)), .5, .16)
@son("motte_super", -10)
def _():
    d = 1.2; y = np.zeros(int(d * SR))
    for i in range(16): y = mets(y, mix((bande(bruit(.09), r(350, 900), 1) * env(.09, .004, .025), 0, 1), (coup_sourd(r(70, 100), .1, .03), 0, .7)), .065 * i, .5 + .5 * np.sin(np.pi * (i + 1) / 17))
    return mix(y, (grains(d, 150, 500, 4200, (.004, .015), [(0, .5), (.5, 1), (d, .1)], 2), 0, .7), (filtre(rose(d), 40, 160) * np.sin(np.pi * T(d) / d), 0, .5))
@son("motte_sortie", -9)
def _():
    d = .9; return espace(mix((sature(coup_sourd(58, .5, .12), 2.6), 0, 1), (balaye(bruit(.5), [(0, 500), (.1, 1900), (.5, 700)], .8) * env(.5, .004, .09), 0, .8), (grains(d, 110, 350, 3600, (.005, .02), [(0, 1), (.3, .5), (d, .05)], 2), .02, .8), (pierre(.3, 260, .03), 0, .5)), .4, .14)
@son("hulotte_super", -10)
def _():
    d = 1.4; b = bruit(d); return espace(mix((balaye(b, [(0, 350), (.25, 1700), (.6, 1100), (d, 350)], 1.1) * env(d, .14, .35, .1), 0, 1), (balaye(b, [(0, 900), (.3, 4200), (d, 900)], 5) * env(d, .18, .25), 0, .5), (filtre(rose(d), 40, 200) * env(d, .1, .3), 0, .4), *[(bande(bruit(.12), 260, 1) * env(.12, .02, .03), .09 * i, .8) for i in range(3)]), .8, .2)
@son("luce_super", -12, stereo=True)
def _():
    n = [(i * .055, m, 1.2, 90 - 3 * i) for i, m in enumerate((74, 78, 81, 86, 90, 93))]; d = 2; return espace(mix((inst(8, n, d), 0, 2.2), (inst(46, n, d), 0, 1.6), (inst(89, [(0, 62, 1, 80), (0, 69, 1, 80), (0, 78, 1, 70)], d), 0, 1.6), (norme(souffle(1.2, [(0, 3000), (.6, 9000), (1.2, 5000)], 2)), 0, .06)), 1.4, .3, stereo=True)
@son("aman_super", -11)
def _():
    d = .9; return espace(mix((osc(.35, [(0, 90), (.2, 210), (.35, 300)]) * env(.35, .02, .1), 0, .8), (goutte(.3, 140, 420, .06), .16, .9), (sature(osc(.14, [(0, 330), (.14, 480)]) * env(.14, .002, .03), 1.5), .22, .7), (bois(.3, 180, .05), .02, .7), (grains(d, 60, 500, 3500, (.005, .02), [(0, 1), (d, 0)], 2), 0, .5), (inst(12, [(.22, 74, .3, 90), (.3, 81, .3, 80)], .9), 0, 1.2)), .5, .16)
@son("rejeton_tir", -17, 2)
def _(): return mix((goutte(.14, 300, 620, .025), 0, 1), (bande(bruit(.12), 1500, 1) * env(.12, .002, .025), 0, .5))
# --- Combat ---
@son("impact", -12, 4)
def _():
    d = .2; return mix((sature(coup_sourd(r(125, 165), .16, .035), 1.8), 0, 1), (bande(bruit(d), r(900, 1500), .8) * env(d, .0006, .018), 0, .9), (feuilles(.18, 12, 1, [(0, 1), (.18, 0)]), .005, .5))
@son("impact_mur", -15, 4)
def _(): return mix((pierre(.18, r(420, 640), .018), 0, .9), (grains(.25, 16, 900, 5000, (.002, .009), [(0, 1), (.25, 0)], 2.5), .004, .6), (coup_sourd(150, .1, .02), 0, .4))
@son("ko", -9, 2)
def _():
    d = 1.0; return espace(mix((sature(coup_sourd(72, .5, .13), 2.4), 0, 1), (bande(bruit(.25), 1100, .7) * env(.25, .001, .04), 0, .7), (feuilles(d, 110, 1, [(0, 1), (.35, .7), (d, 0)]), .02, .8), (osc(.5, [(0, 660), (.4, 165), (.5, 150)], "tri") * env(.5, .004, .16), .03, .25), (bois(.3, 190, .05), 0, .6)), .7, .2)
@son("retour", -14)
def _(): return espace(mix((souffle(.7, [(0, 500), (.5, 4200), (.7, 5000)], 1.6), 0, .5), (inst(108, [(.25, 69, .5, 90), (.33, 74, .5, 95), (.41, 81, .8, 100)], 1.4), 0, 2.5), (feuilles(.6, 30, 1), .2, .25)), .8, .22)
@son("explosion", -8, 2)
def _():
    d = 1.4; return espace(mix((sature(coup_sourd(50, .9, .2), 3), 0, 1), (sature(filtre(rose(d), 40, 2600) * env(d, .001, .16), 1.5), 0, .5), (grains(d, 70, 300, 3500, (.006, .03), [(0, 1), (.5, .5), (d, 0)], 2), .05, .6)), .9, .2)
@son("bouclier", -13)
def _(): return espace(mix((bois(.4, 240, .09), 0, .9), (inst(11, [(0, 62, .6, 80), (.03, 69, .6, 80), (.06, 74, .6, 70)], 1), 0, 1.6), (osc(.5, [(0, 110), (.12, 330), (.5, 300)]) * env(.5, .03, .12), 0, .4)), .6, .2)
@son("soin", -16)
def _(): return espace(mix((inst(10, [(0, 86, .5, 80), (.06, 90, .5, 76), (.12, 93, .7, 80)], 1.1), 0, 1.8), (inst(79, [(0, 74, .35, 70)], .8), 0, .6), (eau(.3, 5, 900, 1800), 0, .12)), .9, .28)
@son("super_pret", -13)
def _(): return espace(mix((inst(12, [(0, 74, .2, 105), (.08, 81, .2, 108), (.16, 86, .5, 115)], 1), 0, 2), (inst(8, [(.16, 98, .6, 80)], 1), 0, 1), (souffle(.4, [(0, 1500), (.4, 7000)], 2), 0, .12)), .7, .22)
@son("sans_munition", -18, 2)
def _(): return mix((bois(.09, r(480, 540), .012), 0, 1), (bois(.09, 390, .012), .05, .7))
@son("brulure", -17, 2)
def _(): d = .5; return mix(grains(d, 40, 1800, 8000, (.002, .006), None, 4), (souffle(d, [(0, 900), (.2, 1800), (d, 700)], 1), 0, .5))
@son("etourdi", -15)
def _(): return espace(mix(*[(inst(112, [(0, 84 + k, .1, 80)], .5), .09 * i, 1) for i, k in enumerate((0, 5, 0, 5))], (osc(.5, [(0, 700), (.5, 400)]) * env(.5, .02, .15) * np.sin(2 * np.pi * 9 * T(.5)), 0, .15)), .4, .15)
# --- Sève ---
@son("goutte_prise", -15, 3)
def _(): return espace(mix((goutte(.2, 700, 1500, .035), 0, .7), (inst(108, [(.015, 86, .3, 95)], .7), 0, 3), (verre(.3, 2349.3, .05), .015, .15)), .3, .14)
@son("goutte_depot", -13)
def _(): return espace(mix((inst(12, [(0, 62, .3, 112)], .9), 0, 2.2), (inst(108, [(0, 74, .4, 100)], .9), 0, 2.4), (goutte(.18, 420, 880, .03), 0, .4), (verre(.4, 1174.66, .08), 0, .1)), .5, .16)
@son("goutte_tombe", -16, 3)
def _(): f = r(380, 480); return mix((goutte(.2, f, f * 1.9, .035), 0, 1), (goutte(.15, f * 1.6, f * 2.6, .02), .055, .5), (bande(bruit(.08), 800, 1) * env(.08, .001, .015), 0, .5))
@son("source_jet", -14, 2)
def _():
    d = .95; return espace(mix((goutte(.35, 130, 420, .09), 0, 1), (souffle(d, [(0, 400), (.12, 2300), (d, 900)], .9, env(d, .03, .16)), .05, .7), (eau(d, 30, 400, 1900, [(0, .1), (.2, 1), (d, .1)]), .05, .45), (coup_sourd(85, .2, .05), 0, .6)), .5, .16)
@son("cosse_coup", -14, 3)
def _(): return mix((bois(.2, r(230, 280), .035), 0, 1), (coup_sourd(140, .12, .03), 0, .6), (grains(.14, 8, 1500, 5000), 0, .4))
@son("cosse_casse", -11, 2)
def _():
    d = .6; return espace(mix((bois(.3, 210, .04), 0, 1), (bois(.2, 460, .02), .012, .7), (grains(d, 45, 700, 6000, (.003, .012), [(0, 1), (.15, .5), (d, 0)], 2.5), 0, .9), (sature(coup_sourd(110, .2, .05), 2), 0, .7), (eau(d, 10, 500, 1500, [(0, 0), (.1, 1), (d, .1)]), .03, .5)), .4, .14)
@son("arbre_stade", -11, stereo=True)
def _():
    d = 2.6; g = np.zeros(int(1.3 * SR))
    for i in range(26): g = mets(g, bois(.12, r(160, 520), .02), 1.1 * (i / 26) ** .8, r(.2, .7))
    n = [(.25 + .09 * i, m, 1.4, 88 + 3 * i) for i, m in enumerate((62, 66, 69, 74, 78, 81, 86))]; return espace(mix((g, 0, .28), (feuilles(1.6, 130, 1, [(0, .1), (.8, 1), (1.6, 0)]), .1, .2), (inst(12, n, d), 0, 1.9), (inst(46, n, d), 0, 1.7), (inst(48, [(.3, 50, 1.5, 80), (.3, 62, 1.5, 85), (.5, 69, 1.4, 85), (.7, 78, 1.2, 85)], d), 0, 1.4), (coup_sourd(55, .6, .16), .1, .35)), 1.3, .25, stereo=True)
@son("arbre_fleur", -10, stereo=True)
def _():
    d = 5.0; a = [(.0 + .06 * i, m, 2, 85 + 2 * i) for i, m in enumerate((50, 57, 62, 66, 69, 74, 78, 81, 86, 90, 93, 98))]; k = [(.8, m, 3, 98) for m in (50, 57, 62, 66, 69, 74)]; th = [(1.0, 81, .22, 100), (1.22, 86, .22, 104), (1.44, 88, .22, 106), (1.66, 90, .5, 112), (2.1, 93, 1.6, 118)]
    return espace(mix((inst(46, a, d), 0, 1.8), (inst(48, k, d), 0, 1.2), (inst(60, [(.8, 62, 2.6, 88), (.8, 69, 2.6, 88)], d), 0, .7), (inst(73, th, d), 0, 1.5), (inst(9, th, d), 0, 1.0), (inst(12, th, d), 0, 1.3), (feuilles(3, 260, 1, [(0, 0), (.8, 1), (3, 0)]), .1, .2), (sature(coup_sourd(48, 1, .25), 2), .8, .5), (inst(0, [(.8, 49, 2, 80)], d, True), 0, .5), (souffle(.85, [(0, 400), (.85, 6000)], 1.2, T(.85) ** 2), 0, .5)), 2, .28, stereo=True)
@son("arbre_coup", -12, 3)
def _(): return espace(mix((bois(.4, r(125, 150), .07), 0, 1), (sature(coup_sourd(88, .25, .05), 2), 0, .8), (feuilles(.4, 26, 1, [(0, 1), (.4, 0)]), .02, .4), (bois(.15, 420, .015), 0, .4)), .4, .12)
# --- Partie ---
@son("pas_herbe", -24, 4, )
def _(): d = .13; return mix((bande(bruit(d), r(700, 1100), .8) * env(d, .012, .022), 0, 1), (feuilles(d, 7, 1), 0, .6), (coup_sourd(110, .08, .015), 0, .4))
@son("herbe_entree", -19, 2)
def _(): d = .45; return mix(feuilles(d, 55, 1, [(0, .4), (.15, 1), (d, 0)]), (souffle(d, [(0, 2500), (.2, 4500), (d, 3000)], 1), 0, .4))
@son("compte", -13)
def _(): return espace(mix((inst(12, [(0, 62, .2, 115)], .5), 0, 2), (inst(115, [(0, 74, .1, 90)], .4), 0, 1), (coup_sourd(110, .15, .04), 0, .4)), .4, .14)
@son("partez", -11, stereo=True)
def _(): return espace(mix((inst(12, [(0, m, .5, 118) for m in (62, 69, 74, 78)], 1.4), 0, 1.7), (inst(61, [(0, 62, .35, 100), (0, 66, .35, 100), (0, 69, .35, 100), (0, 74, .35, 105)], 1.2), 0, .8), (sature(coup_sourd(65, .5, .12), 2), 0, .7), (inst(0, [(0, 49, 1, 85)], 1.6, True), 0, .5)), .9, .2, stereo=True)
@son("crue", -10, stereo=True)
def _():
    d = 2.8; return espace(mix((inst(69, [(0, 57, .5, 105), (.5, 62, 1.6, 112)], d), 0, .8), (inst(60, [(0, 57, .5, 105), (0, 45, .5, 100), (.5, 62, 1.6, 115), (.5, 50, 1.6, 110)], d), 0, 1), (inst(47, [(.5 + .07 * i, 38, .1, 60 + 4 * i) for i in range(12)] + [(0, 38, .5, 110)], d), 0, 1), (balaye(bruit(d), [(0, 300), (1.2, 1700), (d, 500)], .8) * np.sin(np.pi * T(d) / d), 0, .35), (eau(d, 60, 300, 1500), 0, .2)), 1.6, .25, stereo=True)
@son("dix_secondes", -13)
def _(): return espace(mix(*[(mix((inst(115, [(0, 76 + k, .1, 110)], .4), 0, 1.2), (inst(13, [(0, 81 + k, .1, 110)], .4), 0, 1.4)), .17 * i, 1) for i, k in enumerate((0, 0, 5))]), .4, .15)
@son("vague", -10, stereo=True)
def _():
    d = 3; return espace(mix((inst(47, [(0, 38, 1, 118), (.35, 38, 1, 95), (.7, 38, 2, 124)], d), 0, 1.4), (inst(58, [(0, 38, .3, 100), (.35, 38, .3, 90), (.7, 41, 1.4, 112), (.7, 34, 1.4, 108)], d), 0, 1), (inst(44, [(0, 62, 2, 70), (0, 65, 2, 70), (.7, 68, 1.6, 85)], d), 0, .7), (bois(.5, 95, .12), .7, .5)), 1.7, .28, stereo=True)
# --- Les Secs : bois mort ---
def craque(d, n, f, pts=None):
    y = np.zeros(int(d * SR)); L = len(y); w = None
    if pts: w = np.maximum(courbe(d, pts), 0); w /= w.sum()
    for _ in range(n): t = (base.RNG.choice(L, p=w) if w is not None else base.RNG.integers(L)) / SR; y = mets(y, bois(.1, f * r(.6, 2.2), r(.006, .02)), t, r(.15, 1))
    return y
def grince(d, pts, g=1.0):
    """Bois qui grince : adhérence-glissement, impulsions qui excitent des modes."""
    f = courbe(d, pts, True) * (1 + .12 * filtre(bruit(d), None, 14, 1) * 25); ph = np.cumsum(np.maximum(f, 8)) / SR; imp = (np.diff(np.floor(ph), prepend=0) > 0) * (1 + .4 * bruit(d)); h = modes(.06, [(430, .012, 1), (790, .01, .8), (1340, .008, .7), (2250, .006, .5), (3400, .004, .3)]); return g * fftconvolve(imp, h)[:len(ph)] * np.sin(np.pi * T(d) / d) ** .6
@son("sec_rampant_cri", -14, 2)
def _(): return espace(mix((norme(grince(.38, [(0, 160), (.15, 330), (.38, 210)])), 0, .8), (voix([(0, 420, 0, "E"), (.05, 640, 1, "i"), (.2, 520, .7, "E"), (.32, 380, 0, "e")], 1.25, -5, .4, .7, .5, .04, sat=2), 0, .5), (craque(.35, 9, 700), 0, .4)), .3, .12)
@son("sec_rampant_attaque", -13, 2)
def _(): return mix((bois(.1, 820, .012), 0, 1), (bois(.1, 640, .014), .035, 1), (souffle(.15, [(0, 1500), (.08, 3600), (.15, 2000)], 1.4), 0, .7), (craque(.2, 6, 900), .02, .4))
@son("sec_rampant_ko", -12, 2)
def _(): return espace(mix((craque(.45, 22, 520, [(0, 1), (.45, .05)]), 0, .8), (coup_sourd(130, .2, .04), 0, .6), (grains(.6, 45, 900, 6000, (.003, .012), [(0, 1), (.6, 0)]), 0, .5), (souffle(.5, [(0, 1500), (.5, 400)], 1, env(.5, .01, .15)), .03, .4)), .35, .12)
@son("sec_cracheur_cri", -14, 2)
def _(): return espace(mix((norme(grince(.6, [(0, 60), (.3, 130), (.6, 75)])), 0, .8), (voix([(0, 210, 0, "9"), (.1, 280, 1, "E"), (.4, 230, .8, "9"), (.58, 160, 0, "u")], .95, -5, .6, .8, .5, .05, croasse=28, sat=2), 0, .55)), .4, .14)
@son("sec_cracheur_attaque", -13, 2)
def _(): return mix((bande(bruit(.16), 700, 1) * env(.16, .001, .025), 0, 1), (osc(.1, [(0, 420), (.1, 170)]) * env(.1, .001, .025), 0, .7), (souffle(.3, [(0, 5000), (.3, 2200)], 2.5, env(.3, .005, .06)), .01, .7), (bois(.12, 560, .015), 0, .6))
@son("sec_cracheur_ko", -12, 2)
def _(): return espace(mix((craque(.75, 26, 420, [(0, .6), (.3, 1), (.75, .05)]), 0, .8), (bois(.4, 240, .06), .33, .9), (coup_sourd(95, .3, .07), .34, .8), (grains(.5, 30, 900, 5000, (.003, .012), [(0, 1), (.5, 0)]), .34, .5)), .4, .14)
@son("sec_colosse_cri", -11, 2)
def _(): return espace(mix((voix([(0, 60, 0, "o"), (.12, 88, 1, "O"), (.5, 78, 1, "o"), (.95, 52, 0, "u")], .55, -5, .25, .9, .5, .05, larg=1.5, sat=2.5), 0, .9), (norme(grince(.9, [(0, 28), (.4, 60), (.9, 30)])), 0, .5), (coup_sourd(52, .5, .15), .05, .5)), .7, .18)
@son("sec_colosse_attaque", -10, 2)
def _(): return espace(mix((souffle(.26, [(0, 180), (.2, 700), (.26, 500)], 1), 0, .6), (sature(coup_sourd(54, .5, .12), 2.6), .17, 1.1), (bois(.3, 110, .06), .17, .8), (grains(.5, 45, 300, 2500, (.006, .02), [(0, 1), (.5, 0)], 2), .18, .6)), .5, .14)
@son("sec_colosse_ko", -10)
def _(): return espace(mix((craque(1, 34, 240, [(0, .5), (.45, 1), (1, .1)]), 0, .8), (sature(coup_sourd(50, .7, .17), 2.5), .5, 1), (bois(.5, 105, .09), .5, .8), (grains(.8, 60, 400, 3500, (.005, .02), [(0, 1), (.8, 0)], 2), .5, .7)), .6, .16)
@son("grand_sec_cri", -8, stereo=True)
def _():
    d = 2.4; v = voix([(0, 48, 0, "u"), (.2, 72, 1, "o"), (.7, 98, 1, "a"), (1.4, 74, .9, "O"), (2.2, 42, 0, "u")], .45, -4.5, .3, .9, .5, .05, larg=1.6, sat=3); w = voix([(0, 130, 0, "o"), (.3, 196, .8, "a"), (1.2, 175, .8, "O"), (2.1, 98, 0, "u")], .8, -7, .2, .4, .5, .03, (.02, 6)); return espace(mix((v, 0, 1), (w, .05, .35), (norme(grince(d, [(0, 20), (1, 55), (d, 18)])), 0, .45), (sature(coup_sourd(40, 1.2, .35), 2), .15, .7), (craque(d, 30, 200), 0, .25)), 1.8, .28, stereo=True)
@son("grand_sec_attaque", -8, 2)
def _(): return espace(mix((souffle(.4, [(0, 120), (.32, 520), (.4, 400)], .9), 0, .7), (sature(coup_sourd(42, .9, .2), 3), .28, 1.2), (bois(.6, 82, .1), .28, .9), (craque(.7, 22, 260, [(0, 1), (.7, 0)]), .28, .5), (grains(.9, 70, 250, 2600, (.008, .03), [(0, 1), (.9, 0)], 2), .29, .7)), .8, .18)
@son("grand_sec_ko", -8, stereo=True)
def _():
    d = 3.2; v = voix([(0, 90, 0, "a"), (.15, 105, 1, "a"), (.9, 70, .8, "O"), (1.9, 38, 0, "u")], .45, -5, .6, .8, .5, .05, larg=1.6, sat=2.5); return espace(mix((v, 0, .8), (craque(d, 80, 210, [(0, .3), (1.4, 1), (d, .05)]), 0, .8), (sature(coup_sourd(38, 1.4, .35), 3), 1.45, 1.2), (bois(.9, 74, .15), 1.45, .8), (grains(1.7, 130, 300, 4000, (.006, .025), [(0, 1), (1.7, 0)], 2), 1.45, .8)), 1.5, .24, stereo=True)
# --- Interface ---
@son("ui_clic", -19, 2)
def _(): return mix((bois(.08, 760, .012), 0, 1), (goutte(.07, 620, 980, .012), 0, .5))
@son("ui_retour", -19)
def _(): return mix((bois(.08, 620, .012), 0, 1), (goutte(.1, 780, 480, .018), .01, .5))
@son("ui_onglet", -20)
def _(): return mix((feuilles(.16, 14, 1, [(0, .4), (.05, 1), (.16, 0)]), 0, .8), (bois(.08, 880, .01), .03, .6))
@son("ui_achat", -13)
def _(): return espace(mix((inst(12, [(0, 74, .15, 100), (.07, 78, .15, 104), (.14, 81, .4, 110)], .9), 0, 2), (inst(108, [(.14, 86, .5, 100)], .9), 0, 2), (grains(.25, 14, 2500, 7000), .05, .25)), .5, .18)
@son("ui_refus", -16)
def _(): return mix((inst(12, [(0, 57, .1, 100), (.11, 53, .15, 100)], .5), 0, 2), (bois(.12, 200, .025), 0, .6), (bois(.12, 170, .025), .11, .6))
@son("ui_deblocage", -10, stereo=True)
def _():
    d = 3.4; a = [(.05 * i, m, 1.5, 84 + 3 * i) for i, m in enumerate((62, 66, 69, 74, 78, 81, 86))]; k = [(.42, m, 2, 100) for m in (50, 62, 66, 69, 74)]; return espace(mix((inst(46, a, d), 0, 1.8), (inst(61, k, d), 0, .8), (inst(48, k, d), 0, 1.1), (inst(9, [(.42, 86, .3, 105), (.58, 90, .3, 105), (.74, 93, 1.2, 112)], d), 0, 1.4), (inst(0, [(.42, 49, 1, 90)], d, True), 0, .6), (sature(coup_sourd(55, .8, .2), 2), .42, .6), (feuilles(1.6, 110, 1, [(0, 0), (.45, 1), (1.6, 0)]), 0, .2)), 1.6, .26, stereo=True)
@son("ui_petales", -16)
def _(): return espace(mix((inst(46, [(0, 86, .4, 95)], .8), 0, 2), (feuilles(.12, 6, 1), 0, .25), (inst(108, [(0, 98, .3, 70)], .6), 0, 1)), .5, .2)
@son("ui_compteur", -21)
def _(): return mix((inst(12, [(0, 86, .06, 90)], .16), 0, 1), (bois(.05, 1300, .006), 0, .3))
@son("texte", -25, 3)
def _(): return mix((bois(.05, r(850, 1050), .007), 0, 1), (feuilles(.05, 2, 1), 0, .3))
# --- Voix des héros ---
V = dict(
 braise=dict(taille=1.12, pente=-7, souffle=.1, tremble=.012, nez=.25, sat=1.4), pic=dict(taille=1.0, pente=-7, souffle=.22, grogne=.35, tremble=.02, nez=.5, sat=1.6), mousse=dict(taille=.66, pente=-7.5, souffle=.2, grogne=.55, tremble=.02, larg=1.3, sat=1.8), glouk=dict(taille=.78, pente=-6, souffle=.06, tremble=.01, larg=.8, croasse=34, sat=1.5),
 motte=dict(taille=1.22, pente=-8, souffle=.14, tremble=.02, nez=.6, sat=1.3), hulotte=dict(taille=.95, pente=-15, souffle=.12, tremble=.006, vib=(.012, 6), larg=.8), luce=dict(taille=1.45, pente=-11, souffle=.12, tremble=.008, vib=(.015, 8)), aman=dict(taille=.85, pente=-10, souffle=.35, grogne=.25, tremble=.03, vib=(.03, 6.5), larg=1.2))
P = dict(
 braise=dict(ko=[(0, 760, 0, "E"), (.03, 900, 1, "E"), (.2, 620, .8, "a"), (.42, 330, 0, "o")], joie=[(0, 520, 0, "i"), (.03, 760, 1, "a"), (.11, 700, .05, "e"), (.17, 640, .05, "i"), (.2, 960, 1, "a"), (.34, 880, 0, "e")], super=[(0, 420, 0, "i"), (.06, 560, 1, "a"), (.3, 860, 1, "a"), (.52, 760, 0, "E")], choix=[(0, 330, 0, "r"), (.05, 350, .6, "r"), (.16, 380, .5, "i"), (.2, 640, 1, "a"), (.32, 780, 0, "i")]),
 pic=dict(ko=[(0, 330, 0, "9"), (.03, 390, 1, "a"), (.18, 260, .8, "9"), (.4, 140, 0, "u")], joie=[(0, 190, 0, "m"), (.05, 210, .7, "m"), (.13, 190, .1, "9"), (.18, 280, 1, "E"), (.34, 240, 0, "9")], super=[(0, 170, 0, "r"), (.1, 210, .8, "r"), (.3, 330, 1, "a"), (.5, 280, 0, "E")], choix=[(0, 230, 0, "m"), (.03, 240, .9, "m"), (.12, 180, .7, "9"), (.24, 150, 0, "m")]),
 mousse=dict(ko=[(0, 130, 0, "O"), (.05, 150, 1, "a"), (.3, 105, .9, "O"), (.7, 62, 0, "u")], joie=[(0, 95, 0, "o"), (.05, 125, 1, "O"), (.15, 110, .15, "o"), (.21, 145, 1, "a"), (.42, 115, 0, "o")], super=[(0, 88, 0, "o"), (.1, 118, 1, "a"), (.5, 128, 1, "a"), (.85, 80, 0, "O")], choix=[(0, 78, 0, "m"), (.08, 92, 1, "m"), (.25, 100, .8, "o"), (.45, 72, 0, "u")]),
 glouk=dict(ko=[(0, 260, 0, "a"), (.03, 300, 1, "a"), (.25, 180, .9, "O"), (.55, 95, 0, "u")], joie=[(0, 190, 0, "o"), (.03, 210, 1, "o"), (.13, 200, .1, "u"), (.17, 260, 1, "E"), (.36, 330, 0, "i")], super=[(0, 150, 0, "u"), (.06, 170, 1, "o"), (.28, 240, 1, "a"), (.5, 330, 0, "E")], choix=[(0, 165, 0, "O"), (.03, 175, 1, "O"), (.12, 165, .15, "u"), (.16, 230, 1, "E"), (.3, 250, 0, "i")]),
 motte=dict(ko=[(0, 620, 0, "i"), (.02, 740, 1, "i"), (.14, 560, .7, "E"), (.36, 270, 0, "9")], joie=[(0, 420, 0, "i"), (.02, 520, 1, "i"), (.07, 500, .1, "i"), (.1, 540, 1, "i"), (.15, 520, .1, "i"), (.18, 660, 1, "E"), (.32, 580, 0, "i")], super=[(0, 330, 0, "9"), (.05, 420, 1, "E"), (.16, 460, .4, "r"), (.36, 640, 1, "i"), (.48, 600, 0, "i")], choix=[(0, 380, 0, "m"), (.03, 420, .8, "m"), (.1, 400, .1, "i"), (.13, 520, 1, "i"), (.24, 480, 0, "E")]),
 hulotte=dict(ko=[(0, 620, 0, "o"), (.03, 700, 1, "O"), (.2, 480, .9, "o"), (.5, 300, 0, "u")], joie=[(0, 400, 0, "u"), (.05, 440, 1, "u"), (.14, 420, .05, "u"), (.22, 520, .05, "u"), (.27, 560, 1, "u"), (.55, 500, 0, "u")], super=[(0, 380, 0, "u"), (.08, 420, .9, "u"), (.25, 640, 1, "o"), (.5, 700, .8, "O"), (.68, 560, 0, "u")], choix=[(0, 390, 0, "u"), (.06, 415, 1, "u"), (.22, 400, .1, "u"), (.27, 400, .1, "u"), (.33, 420, 1, "u"), (.62, 385, 0, "u")]),
 luce=dict(ko=[(0, 1100, 0, "i"), (.02, 1250, 1, "i"), (.16, 960, .8, "e"), (.42, 520, 0, "y")], joie=[(0, 880, 0, "i"), (.02, 1000, 1, "i"), (.07, 960, .1, "i"), (.1, 1120, 1, "i"), (.16, 1100, .1, "i"), (.19, 1320, 1, "E"), (.36, 1240, 0, "i")], super=[(0, 740, 0, "y"), (.06, 880, 1, "e"), (.25, 1175, 1, "a"), (.52, 1320, 0, "i")], choix=[(0, 820, 0, "y"), (.03, 900, .9, "i"), (.12, 1180, 1, "e"), (.28, 1050, 0, "i")]),
 aman=dict(ko=[(0, 210, 0, "O"), (.05, 240, 1, "O"), (.25, 170, .9, "o"), (.65, 88, 0, "u")], joie=[(0, 140, 0, "o"), (.04, 170, 1, "o"), (.12, 155, .1, "o"), (.17, 180, 1, "o"), (.26, 160, .1, "o"), (.31, 200, 1, "O"), (.5, 165, 0, "u")], super=[(0, 120, 0, "u"), (.1, 150, .9, "o"), (.35, 215, 1, "a"), (.62, 180, 0, "O")], choix=[(0, 125, 0, "m"), (.08, 140, .9, "m"), (.2, 165, 1, "o"), (.42, 120, 0, "u")]))
def _voix_heros(h, q):
    def f():
        if h == "hulotte" and q == "ko": return espace(mix((voix(P[h][q], .95, -6, .5, .5, .5, .03, sat=1.6), 0, 1)), .4, .12)
        y = voix(P[h][q], **V[h])
        if h == "luce": y = mix(y, (inst(10, [(.02, {"ko": 86, "joie": 93, "super": 90, "choix": 88}[q], .3, 80)], .8), 0, 1.2))
        if h == "pic" and q in ("choix", "joie"): y = mix((bande(bruit(.09), 1700, 1.2) * env(.09, .02, .02), 0, .35), (y, .06))
        if h == "aman": y = mix(y, (grains(len(y) / SR, 12, 3000, 8000, (.002, .006)), 0, .12))
        return espace(y, .3, .1)
    return f
for h in P:
    for q in P[h]: S[f"{h}_voix_{q}"] = (_voix_heros(h, q), -13 if q != "choix" else -14, 1, {})
def fabrique(nom):
    f, niv, var, k = S[nom]; out = []
    for i in range(var):
        base.graine(f"{nom}{i}"); x = finit(f(), niv - 3, -1.5, .06 if k.get("stereo") else .02); p = f"{SORTIE}/{nom}" + (f"_v{i + 1}" if var > 1 else "") + ".wav"; sf.write(p, x, SR, "PCM_16"); out.append(p)
    return nom, len(x) / SR
SORTIE = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../son/sfx"))
if __name__ == "__main__":
    from multiprocessing import Pool
    noms = sys.argv[1:] or list(S); os.makedirs(SORTIE, exist_ok=True)
    with Pool(4) as p:
        for n, d in p.imap_unordered(fabrique, noms): print(f"{n}:{d:.2f}", end=" ", flush=True)
    print(len(noms))
