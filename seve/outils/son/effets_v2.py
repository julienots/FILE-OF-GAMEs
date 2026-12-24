"""Effets de Sève 2.0 : huit héros, sept modes, objets et faune, cosses surprises. Même atelier que effets.py, mêmes niveaux.
Usage : effets_v2.py [nom...]. Sortie : son/sfx/*.wav, et .ogg au-delà d'une demi-seconde (poids)."""
import sys, os, subprocess, numpy as np, base, effets
from base import *
from effets import son, inst, coup_sourd, souffle, feuilles, eau, r, SORTIE
S = effets.S; S.clear()  # le registre ne garde que les nouveaux noms
G = lambda i, *l: base.RNG.choice(l) if i is None else l[i]

# ---------- Ateliers ----------
def etincelle(d, dens=90, fmin=1800, fmax=9000, pts=None):
    """Arc électrique : claquements irréguliers et ronflement haché."""
    n = int(d * SR); w = courbe(d, pts or [(0, 1), (d, 0)]); imp = (base.RNG.random(n) < dens / SR * np.maximum(w, 0)) * base.RNG.standard_normal(n) * 4; h = modes(.03, [(fmin * r(.9, 1.1), .003, 1), (fmin * 1.9, .002, .8), (fmax * .6, .0015, .7), (fmax, .001, .5)]); a = fftconvolve(imp, h)[:n]
    f = 95 * (1 + .5 * filtre(bruit(d), None, 60, 1) * 12); z = np.sign(np.sin(2 * np.pi * np.cumsum(np.clip(f, 40, 260)) / SR)); z = filtre(z * bruit(d), 700, 7000); return a + .28 * z * np.maximum(w, 0) * (base.RNG.random(n // 300 + 1) > .35).repeat(300)[:n]
def tonnerre(d, f=52): x = filtre(rose(d), 30, 900) * courbe(d, [(0, 0), (.004, 1), (.12, .55), (.3, .75), (.55, .3), (d, 0)]); return sature(x * .5 + coup_sourd(f, d, .3) * .8, 2.2)
def flamme(d, pts, e): x = rose(d); return sature(balaye(x, pts, .7), 1.6) * e * (1 + .35 * filtre(bruit(d), None, 22, 1) * 20)
def lame(d, f, dc=.08): return modes(d, [(f, dc, 1), (f * 1.52, dc * .8, .7), (f * 2.31, dc * .6, .5), (f * 3.17, dc * .4, .35), (f * 4.6, dc * .25, .2)])
def plume(d, f0, f1): return souffle(d, [(0, f0), (d * .35, f1), (d, f0 * .7)], 2.2)
def battement(n, pas, f=280, a=.8):
    y = np.zeros(1)
    for i in range(n): y = mets(y, mix((bande(bruit(.12), f * r(.85, 1.15), .9) * env(.12, .015, .028), 0, 1), (feuilles(.1, 6), 0, .3)), i * pas, a ** i)
    return y
def envers(x): return x[::-1].copy()
def choeur(notes, d, att=.25): x = inst(52, notes, d); return x * np.minimum(T(len(x) / SR) / att, 1)[:len(x)]

# ---------- Noisette : bois sec, mèche, ricochet ----------
@son("noisette_tir", -13, 3)
def _():
    y = np.zeros(1)
    for i in (0, 1): f = r(500, 560) * (1 + .22 * i); y = mets(y, mix((bois(.16, f, .022), 0, 1), (goutte(.1, f * .9, f * 1.9, .018), 0, .45), (coup_sourd(150, .1, .022), 0, .5)), .062 * i, 1 - .12 * i)
    return mix(y, (grains(.34, 45, 3500, 9500, (.0015, .005), [(0, .5), (.08, 1), (.34, 0)], 4), .01, .4), (souffle(.2, [(0, 1800), (.2, 4200)], 1.8, env(.2, .01, .05)), .02, .4))
@son("noisette_super", -10)
def _():
    d = 1.5; y = grains(d, 150, 3000, 9500, (.0015, .006), [(0, .3), (.4, 1), (d, .1)], 4) * .5; y = mets(y, mix((bois(.3, 240, .05), 0, .8), (sature(coup_sourd(95, .3, .07), 2), 0, .9), (grains(.3, 26, 400, 1800, (.004, .012), None, 2), 0, .8)))
    for i in range(8): f = r(700, 1000) * (1 + .05 * i); t = .1 + .075 * i; y = mets(y, osc(.42, [(0, f), (.28, f * 2.5), (.42, f * 2.7)]) * env(.42, .02, .13), t, .16); y = mets(y, bois(.12, r(420, 760), .02), t, .6)
    return espace(y, .5, .16)
# ---------- Nacre : conque et eau ----------
def conque(d, f, a=1.0): x = osc(d, [(0, f * .86), (.07, f), (d, f * .97)], "scie"); e = env(d, .035, d * .28, d * .2); return a * filtre(x, 150, 1700) * e * (1 + .06 * np.sin(2 * np.pi * 5.5 * T(d)))
@son("nacre_tir", -13, 3)
def _():
    y = np.zeros(1)
    for i in range(6): f = r(520, 900); y = mets(y, goutte(.12, f, f * 1.9, .02), .017 * i, 1 - .09 * i)
    return espace(mix((y, 0, .8), (conque(.2, r(300, 325)), 0, .55), (balaye(bruit(.32), [(0, 1500), (.07, 4200), (.32, 1600)], 1) * env(.32, .008, .075), 0, .9), (coup_sourd(130, .12, .03), 0, .4)), .25, .12)
@son("nacre_super", -10)
def _(): d = 1.3; return espace(mix((conque(d, 196), 0, 1), (conque(d, 294.5), .05, .5), (balaye(bruit(d), [(0, 400), (.5, 1500), (d, 3200)], .8) * T(d) ** 1.3 * courbe(d, [(0, 1), (d - .2, 1), (d, 0)]), 0, .8), (eau(d, 34, 350, 1500, [(0, .2), (.8, 1), (d, .3)]), 0, .3)), 1, .24)
@son("nacre_vague", -9)
def _(): d = 1.7; return espace(mix((balaye(bruit(d), [(0, 260), (.45, 900), (.8, 2900), (d, 700)], .7) * courbe(d, [(0, 0), (.5, .8), (.75, 1), (1.1, .5), (d, 0)]), 0, 1), (filtre(rose(d), 45, 260) * np.sin(np.pi * T(d) / d), 0, .5), (sature(coup_sourd(60, .6, .14), 2), .62, .8), (eau(d, 80, 280, 1900, [(0, .1), (.7, 1), (d, .3)]), 0, .4)), .7, .18)
# ---------- Suie : plumes, lames, ombre ----------
@son("suie_tir", -13, 3)
def _():
    y = np.zeros(1)
    for i in range(3): y = mets(y, mix((plume(.16, 2400 + 500 * i, 6200), 0, 1), (lame(.14, r(2300, 2700) * (1 + .13 * i), .02), .012, .28), (bande(bruit(.05), 900, 1) * env(.05, .001, .01), 0, .6)), .042 * i, 1 - .1 * i)
    return mix(y, (coup_sourd(170, .1, .025), 0, .4))
@son("suie_super", -11)
def _():
    d = 1.1; return espace(mix((envers(espace(plume(.5, 900, 3500), .6, .8)[:int(.6 * SR)]), 0, .8), (osc(d, [(0, 420), (.55, 70), (d, 55)]) * env(d, .1, .3), 0, .7), (battement(6, .07, 420), .3, .7), (bande(rose(d), 520, .8) * env(d, .2, .22), 0, .35), (voix([(0, 210, 0, "r"), (.08, 240, .7, "a"), (.3, 170, 0, "o")], 1, -8, .8, .6, croasse=40), .42, .4)), .9, .3)
@son("suie_reapparait", -11)
def _(): return espace(mix((battement(3, .05, 600), 0, .8), (plume(.2, 1800, 7000), .08, 1), (lame(.5, 2093, .1), .15, .5), (sature(coup_sourd(105, .25, .05), 2), .15, .9), (bande(bruit(.12), 1500, .8) * env(.12, .001, .02), .15, .8)), .45, .16)
# ---------- Tisse : aiguille et fil ----------
@son("tisse_tir", -14, 3)
def _(): f = r(3000, 3300); return espace(mix((lame(.3, f, .05), 0, .5), (souffle(.18, [(0, 6500), (.18, 2600)], 3, env(.18, .002, .04)), 0, 1), (corde(.3, r(640, 700), .984, .7) * env(.3, .001, .07), .012, .7), (bois(.08, 1100, .009), 0, .6)), .3, .12)
@son("tisse_super", -11)
def _():
    d = 1.0; n = int(d * SR); ph = np.cumsum(courbe(d, [(0, 26), (.55, 95), (d, 40)])) / SR; z = fftconvolve((np.diff(np.floor(ph), prepend=0) > 0).astype(float), modes(.03, [(1900, .005, 1), (3300, .004, .7), (5200, .003, .4)]))[:n]
    return espace(mix((z * env(d, .02, .3, .4), 0, .8), (corde(d, 330, .996, .6) * env(d, .001, .25), 0, .6), (osc(.8, [(0, 330), (.6, 1150), (.8, 1250)], "tri") * env(.8, .03, .2), .02, .25), (souffle(d, [(0, 1500), (.5, 5200), (d, 2500)], 1.8), 0, .6), (lame(.4, 2637, .09), .02, .35)), .5, .16)
@son("tisse_attrape", -11)
def _():
    y = np.zeros(1)
    for i in range(7): y = mets(y, mix((plume(.1, 1500 + 260 * i, 3800 + 300 * i), 0, 1), (corde(.09, 420 * 1.09 ** i, .98, .6), 0, .4)), .058 * i, .6 + .06 * i)
    return espace(mix(y, (sature(coup_sourd(120, .22, .045), 2), .42, 1), (goutte(.16, 520, 240, .035), .42, .7), (feuilles(.2, 14), .42, .4)), .3, .12)
# ---------- Sylve : bois vivant et lumière ----------
@son("sylve_tir", -13, 3)
def _():
    k = int(r(0, 3)); y = np.zeros(1)
    for i, m in enumerate(((74, 81, 86), (76, 81, 88), (78, 81, 90))[k]): y = mets(y, inst(46, [(0, m, .3, 104)], .7), .045 * i, 1)
    return espace(mix((y, 0, 2), (bois(.2, 330, .035), 0, .9), (souffle(.35, [(0, 2500), (.12, 7000), (.35, 4200)], 2, env(.35, .02, .08)), 0, .5), (verre(.4, 2349 if k == 0 else 2637, .06), .03, .12), (coup_sourd(140, .12, .03), 0, .4)), .7, .22)
@son("sylve_super", -9, stereo=True, ogg=True)
def _():
    d = 2.2; return espace(mix((inst(60, [(0, 50, .5, 108), (0, 57, .5, 104), (.32, 57, 1.3, 112), (.32, 62, 1.3, 112)], d), 0, 1.6), (choeur([(.1, 62, 1.6, 92), (.1, 69, 1.6, 92), (.3, 74, 1.4, 96)], d), 0, 1.1), (inst(46, [(.32 + .05 * i, m, 1, 86) for i, m in enumerate((62, 69, 74, 78, 81, 86, 90))], d), 0, 1.3), (effets.grince(1, [(0, 30), (.5, 85), (1, 45)]), .05, .12), (sature(coup_sourd(58, .6, .16), 2.2), .3, .7), (feuilles(1.4, 110, 1, [(0, 0), (.4, 1), (1.4, 0)]), .1, .22)), 1.4, .28, stereo=True)
@son("sylve_racines", -9)
def _():
    d = 1.35; y = np.zeros(1)
    for i in range(7): y = mets(y, mix((sature(coup_sourd(r(70, 95), .25, .05), 2), 0, .8), (bois(.25, r(130, 260), .045), 0, .8), (grains(.25, 18, 350, 2800, (.005, .018), [(0, 1), (.25, 0)], 2), 0, .7)), .085 * i, .6 + .06 * i)
    return espace(mix(y, (norme(effets.grince(d, [(0, 60), (.6, 190), (d, 70)])), 0, .4), (effets.craque(d, 26, 420), 0, .5)), .5, .16)
# ---------- Orage : foudre ----------
@son("orage_tir", -12, 3)
def _(): d = .36; f = r(1500, 1800); return espace(mix((norme(etincelle(d, 700, 2200, 9500, [(0, 1), (.1, .6), (d, 0)])), 0, .9), (osc(.16, [(0, f), (.05, f * .35), (.16, 150)], "scie") * env(.16, .001, .035), 0, .6), (sature(coup_sourd(115, .2, .04), 2), 0, .7), (lame(.2, 3100, .03), .05, .12)), .35, .12)
@son("orage_super", -10)
def _(): d = 1.2; m = T(d) / d; return espace(mix((norme(etincelle(d, 900, 1800, 9000, [(0, .1), (.9, 1), (d, 0)])), 0, .7), (osc(d, [(0, 70), (1, 520), (d, 700)], "scie") * m ** 1.4 * courbe(d, [(0, 1), (1.05, 1), (d, 0)]) * (1 + .5 * np.sin(2 * np.pi * np.cumsum(6 + 26 * m) / SR)), 0, .32), (filtre(rose(d), 35, 220) * np.sin(np.pi * m) , 0, .5), (inst(47, [(.055 * i, 38, .1, 50 + 3 * i) for i in range(20)], d), 0, 1)), .8, .2)
@son("orage_frappe", -8.5, stereo=True, ogg=True)
def _(): d = 2.0; return espace(mix((bande(bruit(.12), 2600, .5) * env(.12, .0004, .018), 0, 1.6), (norme(etincelle(.5, 1100, 2000, 10000, [(0, 1), (.15, .5), (.5, 0)])), 0, .9), (tonnerre(d, 58), .004, 1), (bande(rose(1.2), 420, .6) * env(1.2, .01, .25), .01, .35), (sature(coup_sourd(62, .7, .16), 3), 0, 1), (grains(.8, 50, 500, 4500, (.004, .018), [(0, 1), (.8, 0)], 2), .04, .5)), 1.3, .24, stereo=True)
# ---------- Brasero : lave et ventre ----------
@son("brasero_tir", -14, 3)
def _(): d = .5; return mix((flamme(d, [(0, 500), (.1, 1500), (d, 700)], env(d, .04, .13, .08)), 0, 1), (grains(d, 45, 1500, 8000, (.002, .008), [(0, .6), (.15, 1), (d, 0)], 4), 0, .5), (coup_sourd(85, .3, .07), 0, .6))
@son("brasero_super", -10)
def _(): d = 1.0; return espace(mix((voix([(0, 120, 0, "o"), (.12, 170, 1, "O"), (.45, 260, 1, "a"), (.8, 330, 0, "E")], .72, -6, .3, .7, .5, .03, larg=1.3, sat=2), 0, .8), (flamme(d, [(0, 250), (.5, 1800), (d, 3000)], env(d, .3, .2)), 0, .8), (grains(d, 80, 1500, 8000, (.002, .008), [(0, .2), (.5, 1), (d, .1)], 4), 0, .4), (coup_sourd(70, .5, .12), .05, .6)), .6, .18)
@son("brasero_envol", -10)
def _(): d = 1.2; return espace(mix((sature(coup_sourd(75, .4, .09), 2.4), 0, 1), (flamme(d, [(0, 400), (.35, 2600), (d, 900)], env(d, .02, .3)), 0, .8), *[(bande(bruit(.2), 210 + 30 * i, .9) * env(.2, .03, .05), .12 + .16 * i, 1.1 - .2 * i) for i in range(5)], (osc(.9, [(0, 160), (.9, 620)], "tri") * env(.9, .05, .25), 0, .2)), .7, .18)
@son("brasero_impact", -8.5, stereo=True, ogg=True)
def _(): d = 1.9; return espace(mix((sature(coup_sourd(44, 1.1, .26), 3), 0, 1.2), (sature(filtre(rose(d), 40, 3200) * env(d, .001, .2), 1.8), 0, .7), (flamme(1.5, [(0, 1800), (.4, 900), (1.5, 500)], env(1.5, .03, .4)), .08, .6), (pierre(.5, 150, .07), 0, .7), (grains(d, 120, 350, 5000, (.004, .025), [(0, 1), (.5, .5), (d, 0)], 2.5), .03, .7)), 1.1, .22, stereo=True)
# ---------- Séléné : lune, poudre, verre ----------
@son("selene_tir", -14, 3)
def _():
    d = .7; y = np.zeros(1); k = r(.985, 1.015)
    for i, f in enumerate((987.77, 1318.5)): v = f * k * (1 + .006 * np.sin(2 * np.pi * 7 * T(d))); y = mets(y, mix((np.sin(2 * np.pi * np.cumsum(v) / SR) * env(d, .006, .13), 0, .6), (verre(d, f * 2, .12), 0, .28), (osc(.2, [(0, f / 2), (.2, f / 4)]) * env(.2, .002, .04), 0, .5)), .075 * i, 1 - .15 * i)
    return espace(mix(y, (souffle(.45, [(0, 5000), (.2, 8000), (.45, 4500)], 2), 0, .3)), 1, .28)
@son("selene_super", -10, stereo=True, ogg=True)
def _():
    d = 2.2; n = [(i * .07, m, 1.5, 92 - 3 * i) for i, m in enumerate((95, 91, 88, 83, 79, 76, 71))]; return espace(mix((inst(8, n, d), 0, 1.6), (inst(14, [(.5, 52, 1.6, 96), (.5, 59, 1.6, 84)], d), 0, 1.2), (choeur([(.2, m, 1.7, 90) for m in (64, 71, 76, 79)], d, .4), 0, 1.3), (osc(1.4, [(0, 330), (1, 62), (1.4, 55)]) * env(1.4, .05, .4), .1, .6), (battement(5, .09, 520, .85), 0, .4)), 1.9, .34, stereo=True)
@son("selene_eclipse", -10, stereo=True, ogg=True)
def _():
    d = 3.0; a = courbe(d, [(0, 0), (.5, 1), (1.8, .8), (d, 0)]); return espace(mix((inst(89, [(0, m, 2.6, 92) for m in (52, 59, 64, 71, 76, 78)], d) * a, 0, 2.2), (osc(d, [(0, 330), (.35, 110), (d, 110)], "tri") * a * (1 + .25 * np.sin(2 * np.pi * 1.6 * T(d))), 0, .16), (inst(14, [(.02, 52, 2.5, 110), (.02, 64, 2.5, 80)], d), 0, 1.6), (anche(d) * a, 0, .3), *[(verre(.9, f, .2), t, .12) for f, t in ((1975, .5), (2637, .85), (1480, 1.3), (2349, 1.8), (2960, 2.2))]), 2.2, .34, stereo=True)
def anche(d): return norme(balaye(bruit(d), [(0, 300), (1.2, 700), (d, 280)], 4))

# ---------- Voix des huit nouveaux ----------
V = dict(
 noisette=dict(taille=1.32, pente=-7.5, souffle=.1, tremble=.014, nez=.2, sat=1.4), nacre=dict(taille=1.08, pente=-8.5, souffle=.12, tremble=.012, vib=(.008, 6), sat=1.2), suie=dict(taille=1.02, pente=-5.5, souffle=.16, grogne=.45, tremble=.02, nez=.45, croasse=52, larg=.9, sat=1.8), tisse=dict(taille=1.12, pente=-10, souffle=.2, tremble=.006, vib=(.012, 6.5), nez=.35, larg=.8),
 sylve=dict(taille=.82, pente=-6.5, souffle=.15, tremble=.006, vib=(.008, 4.5), larg=1.1), orage=dict(taille=1.05, pente=-6, souffle=.14, grogne=.3, tremble=.014, sat=1.7), brasero=dict(taille=.9, pente=-6.5, souffle=.18, grogne=.5, tremble=.018, larg=1.2, sat=1.7), selene=dict(taille=1.12, pente=-13, souffle=.2, tremble=.004, vib=(.014, 5.2)))
P = dict(
 noisette=dict(choix=[(0, 520, 0, "i"), (.02, 640, 1, "i"), (.07, 610, .1, "i"), (.1, 720, 1, "E"), (.16, 690, .1, "i"), (.19, 880, 1, "a"), (.33, 980, 0, "i")], joie=[(0, 700, 0, "i"), (.02, 840, 1, "i"), (.06, 820, .05, "i"), (.09, 880, 1, "i"), (.13, 860, .05, "i"), (.16, 940, 1, "i"), (.2, 900, .1, "e"), (.24, 1120, 1, "a"), (.42, 980, 0, "E")], ko=[(0, 980, 0, "i"), (.02, 1120, 1, "i"), (.12, 820, .9, "E"), (.2, 620, .5, "a"), (.26, 660, .7, "o"), (.46, 330, 0, "u")], super=[(0, 480, 0, "9"), (.05, 600, 1, "a"), (.16, 640, .15, "r"), (.2, 760, 1, "a"), (.32, 780, .15, "r"), (.36, 1020, 1, "a"), (.62, 900, 0, "E")]),
 nacre=dict(choix=[(0, 380, 0, "y"), (.04, 430, 1, "i"), (.14, 400, .3, "u"), (.22, 540, 1, "O"), (.42, 600, 0, "a")], joie=[(0, 470, 0, "i"), (.04, 560, 1, "i"), (.12, 520, .2, "u"), (.18, 700, 1, "u"), (.45, 780, .6, "u"), (.55, 720, 0, "o")], ko=[(0, 640, 0, "a"), (.03, 720, 1, "a"), (.2, 520, .8, "O"), (.3, 430, .3, "u"), (.36, 460, .5, "u"), (.6, 260, 0, "u")], super=[(0, 330, 0, "u"), (.08, 400, 1, "o"), (.28, 620, 1, "a"), (.55, 680, .8, "a"), (.72, 560, 0, "O")]),
 suie=dict(choix=[(0, 250, 0, "r"), (.03, 290, 1, "a"), (.15, 250, .1, "r"), (.21, 330, 1, "a"), (.38, 260, 0, "E")], joie=[(0, 300, 0, "a"), (.02, 350, 1, "a"), (.09, 320, .05, "a"), (.13, 350, 1, "a"), (.2, 320, .05, "a"), (.24, 400, 1, "a"), (.42, 330, 0, "a")], ko=[(0, 420, 0, "a"), (.02, 480, 1, "a"), (.2, 330, .9, "a"), (.5, 170, 0, "O")], super=[(0, 190, 0, "m"), (.06, 220, .7, "r"), (.2, 250, .5, "9"), (.3, 390, 1, "a"), (.55, 280, 0, "a")]),
 tisse=dict(choix=[(0, 300, 0, "m"), (.05, 340, .8, "m"), (.16, 320, .3, "i"), (.24, 420, 1, "i"), (.5, 350, 0, "i")], joie=[(0, 420, 0, "i"), (.03, 470, 1, "i"), (.1, 440, .1, "i"), (.14, 500, 1, "i"), (.22, 460, .1, "i"), (.27, 560, 1, "i"), (.55, 470, 0, "y")], ko=[(0, 560, 0, "i"), (.03, 680, 1, "i"), (.25, 520, .9, "E"), (.55, 260, 0, "9")], super=[(0, 290, 0, "i"), (.06, 330, .8, "i"), (.24, 360, .6, "r"), (.36, 540, 1, "a"), (.6, 600, .7, "i"), (.72, 520, 0, "i")]),
 sylve=dict(choix=[(0, 118, 0, "u"), (.1, 147, 1, "o"), (.32, 147, .8, "a"), (.42, 185, .9, "O"), (.8, 165, 0, "u")], joie=[(0, 147, 0, "o"), (.08, 175, 1, "o"), (.26, 175, .3, "a"), (.36, 220, 1, "a"), (.8, 208, 0, "O")], ko=[(0, 210, 0, "a"), (.05, 235, 1, "a"), (.35, 165, .9, "O"), (.95, 90, 0, "u")], super=[(0, 110, 0, "o"), (.1, 147, 1, "O"), (.4, 220, 1, "a"), (.85, 233, .8, "a"), (1.1, 185, 0, "O")]),
 orage=dict(choix=[(0, 230, 0, "r"), (.05, 260, .7, "r"), (.18, 290, .7, "r"), (.24, 440, 1, "a"), (.42, 520, 0, "a")], joie=[(0, 400, 0, "i"), (.03, 520, 1, "a"), (.13, 480, .1, "r"), (.18, 620, 1, "a"), (.42, 700, 0, "E")], ko=[(0, 620, 0, "i"), (.03, 760, 1, "i"), (.14, 640, .9, "a"), (.32, 440, .7, "O"), (.55, 230, 0, "u")], super=[(0, 250, 0, "r"), (.08, 300, .8, "r"), (.22, 520, 1, "a"), (.45, 720, 1, "a"), (.66, 640, 0, "a")]),
 brasero=dict(choix=[(0, 200, 0, "m"), (.04, 235, .9, "m"), (.14, 215, .2, "o"), (.19, 300, 1, "o"), (.28, 260, .1, "u"), (.33, 330, 1, "a"), (.5, 280, 0, "O")], joie=[(0, 260, 0, "a"), (.03, 310, 1, "a"), (.1, 280, .05, "o"), (.15, 330, 1, "a"), (.23, 300, .05, "o"), (.28, 400, 1, "a"), (.52, 340, 0, "O")], ko=[(0, 380, 0, "a"), (.03, 440, 1, "a"), (.2, 300, .9, "O"), (.38, 250, .3, "u"), (.44, 280, .6, "u"), (.7, 150, 0, "u")], super=[(0, 170, 0, "r"), (.08, 210, 1, "O"), (.3, 330, 1, "a"), (.62, 300, .9, "a"), (.85, 200, 0, "O")]),
 selene=dict(choix=[(0, 440, 0, "u"), (.08, 494, 1, "u"), (.28, 494, .7, "i"), (.4, 659, 1, "a"), (.8, 640, 0, "u")], joie=[(0, 587, 0, "a"), (.05, 659, 1, "a"), (.18, 650, .25, "e"), (.26, 784, 1, "a"), (.42, 770, .3, "u"), (.5, 880, .8, "u"), (.85, 860, 0, "u")], ko=[(0, 784, 0, "a"), (.05, 880, 1, "a"), (.3, 659, .8, "O"), (.85, 392, 0, "u")], super=[(0, 392, 0, "u"), (.1, 494, .9, "o"), (.4, 740, 1, "a"), (.85, 784, .8, "a"), (1.1, 700, 0, "u")]))
def voix_heros(n, q):
    def f():
        y = voix(P[n][q], **V[n]); D = len(y) / SR
        if n == "noisette" and q in ("choix", "joie"): y = mix(y, (bois(.07, 1150, .01), D + .02, .45), (bois(.07, 1350, .01), D + .09, .35))
        if n == "nacre": y = mix(y, (eau(D, 5, 500, 1500), 0, .12))
        if n == "suie": y = mix(y, (battement(2, .06, 700), D * .85, .25))
        if n == "tisse": y = mix(y, (corde(.35, {"choix": 880, "joie": 988, "ko": 587, "super": 1175}[q], .985, .7), D * .75, .16))
        if n == "sylve": w = [(t, f_ * 1.498, a * .8, v) for t, f_, a, v in P[n][q]]; y = mix((y, 0, 1), (voix(w, 1.0, -9, .14, vib=(.01, 5)), .015, .6), (effets.grince(D, [(0, 40), (D, 60)]), 0, .015)); return espace(filtre(y, 190, None, 1), 1.1, .28)
        if n == "orage": y = mix(y, (norme(etincelle(min(.25, D), 350, 2600, 9500)), D * (.45 if q == "super" else .7), .14))
        if n == "brasero": y = mix(y, (grains(D, 14, 1500, 7000, (.002, .007), None, 4), 0, .16))
        if n == "selene": w = [(t, f_ * 1.006, a, v) for t, f_, a, v in P[n][q]]; y = mix((y, 0, 1), (voix(w, 1.2, -14, .3, vib=(.012, 4.6)), .02, .5), (inst(8, [(0, {"choix": 88, "joie": 91, "ko": 83, "super": 95}[q], .5, 74)], .9), .05, .35)); return espace(y, 1.2, .3)
        return espace(y, .3, .1)
    return f
for n in P:
    for q in P[n]: S[f"{n}_voix_{q}"] = (voix_heros(n, q), -13 if q != "choix" else -14, 1, {})

# ---------- Modes : la Noix ----------
@son("noix_prise", -12)
def _(): return espace(mix((bois(.3, 250, .05), 0, 1), (coup_sourd(110, .2, .05), 0, .7), (inst(12, [(.03, 69, .15, 104), (.11, 74, .4, 112)], .8), 0, 1.6), (verre(.4, 1760, .08), .1, .12)), .4, .16)
@son("noix_lance", -11, 2)
def _(): return mix((souffle(.42, [(0, 350), (.16, 1900), (.42, 800)], 1.1), 0, 1), (bois(.2, r(300, 340), .03), .07, .7), (osc(.35, [(0, 240), (.35, 520)], "tri") * env(.35, .04, .1), .02, .25))
@son("noix_rebond", -13, 3)
def _(): f = r(215, 260); return espace(mix((bois(.25, f, .045), 0, 1), (sature(coup_sourd(120, .16, .035), 1.8), 0, .8), (bois(.1, f * 3.1, .012), 0, .4), (feuilles(.15, 6), .01, .3)), .25, .1)
@son("but", -9, stereo=True, ogg=True)
def _():
    d = 2.8; k = [(.36, m, 1.6, 104) for m in (50, 62, 66, 69, 74)]; return espace(mix((bois(.5, 130, .09), 0, 1), (sature(coup_sourd(55, .8, .2), 2.6), 0, 1), (inst(61, [(0, 69, .1, 104), (.12, 74, .1, 108), (.24, 78, .1, 110)] + [(.36, m, 1.3, 112) for m in (62, 69, 74, 81)], d), 0, 1.3), (inst(48, k, d), 0, .9), (inst(12, [(.36 + .05 * i, m, .3, 100 - 4 * i) for i, m in enumerate((74, 78, 81, 86, 90, 93))], d), 0, 1), (inst(0, [(.36, 49, 1.4, 88)], d, True), 0, .5), (feuilles(1.8, 150, 1, [(0, .2), (.4, 1), (1.8, 0)]), 0, .25)), 1.4, .24, stereo=True)
@son("but_contre", -10, stereo=True, ogg=True)
def _():
    d = 2.0; return espace(mix((bois(.5, 115, .1), 0, 1), (sature(coup_sourd(52, .8, .2), 2.4), 0, .9), (inst(57, [(.12, 65, .3, 96), (.44, 62, .3, 94), (.76, 58, .8, 92)], d), 0, 1), (inst(71, [(.12, 77, .3, 90), (.44, 74, .3, 88), (.76, 70, .8, 86)], d), 0, .8), (effets.craque(.7, 12, 420, [(0, 1), (.7, 0)]), .02, .4)), 1, .22, stereo=True)
# ---------- L'Escargot ----------
@son("escargot_marche", -22, 4)
def _(): d = .5; f = r(150, 190); return mix((balaye(bruit(d), [(0, 260), (.25, r(520, 700)), (d, 280)], 2.4) * np.sin(np.pi * T(d) / d) ** 1.4, 0, 1), (goutte(.2, f, f * 2.1, .04), r(.08, .2), .5), (goutte(.14, f * 2.2, f * 3.6, .02), r(.26, .34), .3))
@son("escargot_mange", -10, 2)
def _():
    y = np.zeros(1)
    for i in range(3): y = mets(y, mix((bande(bruit(.16), r(650, 950), 1) * env(.16, .006, .03), 0, 1), (effets.craque(.14, 9, 700), 0, .8), (goutte(.12, 200, 380, .03), .03, .6), (feuilles(.14, 14), 0, .5)), .19 * i, 1 - .1 * i)
    return espace(mix(y, (voix([(0, 95, 0, "m"), (.1, 118, .8, "m"), (.35, 90, 0, "m")], .6, -9, .15, .3), .52, .5)), .3, .1)
# ---------- Le Cercle de lune ----------
@son("cercle_bouge", -13)
def _(): d = 1.4; n = [(i * .06, m, .8, 80 + 3 * i) for i, m in enumerate((69, 74, 76, 81, 86, 88))]; return espace(mix((inst(11, n, d), 0, 1.6), (inst(8, n, d), 0, .9), (souffle(1.0, [(0, 700), (.5, 3200), (1, 1200)], 1.8), 0, .3), (osc(.9, [(0, 220), (.45, 440), (.9, 330)]) * env(.9, .1, .2), 0, .2)), 1.1, .26)
@son("cercle_tient", -17)
def _(): return espace(mix((inst(11, [(0, 74, .3, 92)], .6), 0, 1.6), (verre(.4, 1174.66, .09), 0, .16), (goutte(.1, 520, 700, .02), 0, .2)), .5, .18)
@son("cercle_pris", -10, stereo=True, ogg=True)
def _(): d = 2.2; return espace(mix((inst(11, [(0, 62, 1.4, 104), (.08, 69, 1.4, 100), (.16, 74, 1.4, 104), (.24, 78, 1.4, 108), (.4, 86, 1.4, 112)], d), 0, 1.6), (inst(46, [(.03 * i, m, 1.2, 84) for i, m in enumerate((62, 66, 69, 74, 78, 81, 86, 90))], d), 0, 1.2), (choeur([(.1, m, 1.5, 88) for m in (62, 69, 74)], d, .2), 0, .9), (coup_sourd(65, .5, .13), 0, .5)), 1.6, .28, stereo=True)
# ---------- Les Couronnes ----------
@son("couronne_prise", -12)
def _(): return espace(mix((lame(.5, 1864, .12), 0, .35), (lame(.5, 2349, .14), .07, .4), (inst(9, [(.07, 86, .4, 100), (.15, 93, .5, 104)], 1), 0, 1.4), (inst(108, [(0, 74, .3, 100), (.07, 81, .4, 104)], .9), 0, 1.6)), .6, .2)
@son("couronne_perdue", -13)
def _():
    y = np.zeros(1)
    for i, t in enumerate((0, .17, .3, .39, .45, .49)): y = mets(y, lame(.3, 1980 * r(.96, 1.04), .06), t, .8 ** i)
    return espace(mix((y, 0, .5), (osc(.4, [(0, 520), (.4, 196)], "tri") * env(.4, .006, .13), 0, .5), (coup_sourd(130, .12, .03), 0, .4)), .4, .16)
# ---------- La Brume ----------
@son("brume_avance", -11, stereo=True, ogg=True)
def _():
    d = 3.0; a = np.sin(np.pi * T(d) / d) ** .8; return espace(mix((balaye(bruit(d), [(0, 220), (1.4, 700), (d, 260)], 1.6) * a, 0, .8), (inst(44, [(0, 50, 2.7, 84), (0, 57, 2.7, 80), (.7, 58, 2, 88)], d) * a, 0, 1.2), (inst(58, [(.1, 38, 1.1, 100), (1.3, 34, 1.3, 104)], d), 0, .9), (voix([(0, 146, 0, "u"), (.5, 155, .7, "o"), (1.6, 147, .7, "u"), (2.4, 130, 0, "u")], .8, -12, .7, vib=(.02, 4.5)), .3, .3)), 1.9, .32, stereo=True)
@son("brume_brule", -16, 3)
def _(): d = .42; return mix((balaye(bruit(d), [(0, 1100), (.1, 3000), (d, 1500)], 1.4) * env(d, .015, .1), 0, 1), (grains(d, 30, 1500, 6500, (.003, .01), None, 4), 0, .5), (goutte(.18, 170, 110, .05), 0, .6))
@son("elimine", -11)
def _(): return espace(mix((sature(coup_sourd(66, .6, .14), 2.4), 0, 1), (inst(60, [(.04, 57, .25, 104), (.3, 50, .9, 108)], 1.8), 0, 1.2), (inst(47, [(.04, 45, .3, 100), (.3, 38, .8, 112)], 1.8), 0, .9), (feuilles(.9, 60, 1, [(0, .4), (.3, 1), (.9, 0)]), 0, .3)), 1, .24)
@son("dernier_debout", -8, stereo=True, ogg=True)
def _():
    d = 4.0; th = [(.0, 69, .2, 104), (.2, 74, .2, 106), (.4, 76, .2, 108), (.6, 78, .55, 114), (1.15, 81, .35, 114), (1.5, 83, .2, 110), (1.7, 86, 1.9, 120)]; h_ = [(.6, m, .9, 100) for m in (50, 57, 62, 66)] + [(1.7, m, 2, 112) for m in (38, 50, 57, 62, 66, 69, 74)]
    return espace(mix((inst(61, th, d), 0, 1.5), (inst(60, [(t, m - 12, l, v) for t, m, l, v in th], d), 0, 1), (inst(48, h_, d), 0, 1.1), (inst(47, [(.6, 38, .5, 110)] + [(1.25 + .055 * i, 45, .1, 60 + 6 * i) for i in range(8)] + [(1.7, 38, 1.5, 122)], d), 0, 1.1), (choeur([(1.7, m, 2, 104) for m in (62, 66, 69, 74)], d, .01), 0, 1), (inst(0, [(.6, 49, 1, 80), (1.7, 49, 2, 104)], d, True), 0, .6), (inst(9, th[3:], d), 0, .6), (feuilles(2, 160, 1, [(0, .2), (.3, 1), (2, 0)]), 1.7, .2)), 1.7, .26, stereo=True)

# ---------- Monde ----------
@son("ressort", -13, 2)
def _(): k = r(.95, 1.05); return espace(mix((osc(.55, [(0, 230 * k), (.06, 150 * k), (.3, 560 * k), (.55, 760 * k)]) * env(.55, .003, .16) * (1 + .5 * np.sin(2 * np.pi * np.cumsum(courbe(.55, [(0, 34), (.55, 13)])) / SR)), 0, 1), (goutte(.2, 170, 480, .05), 0, .7), (sature(coup_sourd(105, .18, .04), 1.8), 0, .7), (souffle(.4, [(0, 700), (.4, 3000)], 1.5), .03, .3)), .3, .1)
@son("terrier_entre", -13)
def _(): d = .6; return mix((grains(d, 60, 350, 2600, (.005, .016), [(0, 1), (.35, .8), (d, 0)], 2), 0, .8), (osc(.5, [(0, 480), (.5, 110)]) * env(.5, .01, .16), .02, .5), (balaye(bruit(d), [(0, 1800), (d, 250)], 1.2) * env(d, .02, .18), 0, .7), (coup_sourd(85, .2, .05), .3, .5))
@son("terrier_sort", -13)
def _(): d = .6; return mix((osc(.32, [(0, 120), (.32, 620)]) * env(.32, .03, .1), 0, .5), (goutte(.18, 260, 720, .04), .16, .8), (grains(d, 60, 400, 3400, (.004, .014), [(0, .3), (.18, 1), (d, 0)], 2), 0, .8), (sature(coup_sourd(105, .2, .045), 2), .16, .8))
@son("fruit_apparait", -16)
def _(): return espace(mix((goutte(.2, 330, 820, .045), 0, .8), (feuilles(.35, 26, 1, [(0, .3), (.08, 1), (.35, 0)]), 0, .4), (inst(108, [(.06, 78, .2, 88), (.13, 85, .4, 92)], .8), 0, 1.4)), .5, .2)
@son("fruit_pris", -13)
def _(): return espace(mix((bande(bruit(.09), 1300, 1) * env(.09, .001, .016), 0, .9), (eau(.15, 5, 500, 1300), 0, .4), (inst(12, [(.02, 74, .1, 104), (.08, 78, .1, 106), (.14, 81, .1, 108), (.2, 86, .35, 112)], .9), 0, 1.6), (inst(9, [(.2, 98, .4, 80)], .9), 0, .5)), .5, .18)
@son("lapin", -20, 3)
def _():
    y = np.zeros(1)
    for i in range(4): y = mets(y, mix((coup_sourd(r(140, 180), .08, .018), 0, .8), (feuilles(.09, 8), 0, .6)), .105 * i, 1 - .15 * i)
    return mix(y, (voix([(0, 1300, 0, "i"), (.02, 1500, 1, "i"), (.07, 1250, 0, "i")], 1.7, -9, .15), 0, .35))
@son("oiseau_envol", -17, 3)
def _():
    y = battement(9, r(.058, .072), r(520, 720), .88); f = r(3600, 4600)
    for i in range(3): y = mets(y, osc(.06, [(0, f * 1.12), (.06, f * .85)]) * np.sin(np.pi * T(.06) / .06), .03 + .1 * i, .3)
    return mix(y, (feuilles(.3, 22, 1, [(0, 1), (.3, 0)]), 0, .4))
@son("grenouille", -17, 3)
def _():
    a = r(.9, 1.15); y = voix([(0, 190 * a, 0, "O"), (.03, 215 * a, 1, "O"), (.13, 230 * a, .9, "E"), (.16, 230 * a, .05, "E"), (.2, 235 * a, 1, "O"), (.36, 260 * a, 0, "E")], .85, -6, .03, 0, croasse=r(36, 46), larg=.8); return mix(y, (goutte(.2, 420, 900, .035), .42, .5), (eau(.2, 5, 500, 1500), .43, .3))

# ---------- Interface : cosses surprises ----------
@son("coffre_tombe", -10.5)
def _():
    y = np.zeros(1)
    for t, g_ in ((.0, 1), (.26, .45), (.4, .2)): y = mets(y, mix((bois(.4, 165, .08), 0, 1.3), (bois(.25, 430, .03), 0, .7), (sature(coup_sourd(76, .3, .07), 2.4), 0, .7), (grains(.3, 26, 700, 4500, (.004, .014), [(0, 1), (.3, 0)], 2), 0, .5)), t, g_)
    return espace(mix(y, (feuilles(.7, 46, 1, [(0, 1), (.7, 0)]), .01, .35)), .6, .16)
@son("coffre_secoue", -12, 3)
def _():
    y = np.zeros(1)
    for i in range(5): y = mets(y, mix((bois(.14, r(230, 330), .03), 0, .9), (grains(.09, 9, 1500, 5000, (.003, .009), None, 3), 0, .7), (coup_sourd(115, .1, .025), 0, .4)), .068 * i + r(0, .01), (.6, 1, .8, .95, .6)[i])
    return espace(mix(y, (inst(8, [(.05, int(G(None, 86, 88, 90, 93)), .3, 60)], .7), 0, .5)), .4, .14)
@son("coffre_ouvre", -9, stereo=True, ogg=True)
def _():
    d = 2.4; n = [(.14 + .04 * i, m, 1.4, 82 + 2 * i) for i, m in enumerate((62, 66, 69, 74, 78, 81, 86, 90, 93, 98))]; return espace(mix((bois(.4, 180, .06), 0, 1), (bois(.2, 520, .02), .015, .8), (effets.craque(.35, 14, 500, [(0, 1), (.35, 0)]), 0, .6), (sature(coup_sourd(75, .4, .1), 2), 0, .8), (inst(46, n, d), 0, 1.7), (inst(9, n[4:], d), 0, .6), (souffle(1.3, [(0, 1200), (.5, 7500), (1.3, 5000)], 1.6), .08, .3), (inst(48, [(.16, m, 1.4, 86) for m in (62, 69, 74, 78)], d), 0, .8), (feuilles(1.2, 70, 1, [(0, .4), (.3, 1), (1.2, 0)]), .05, .2)), 1.4, .26, stereo=True)
@son("carte_commun", -14)
def _(): return espace(mix((plume(.14, 1800, 4800), 0, .5), (inst(108, [(.07, 74, .2, 98), (.15, 81, .5, 104)], .9), 0, 1.8), (bois(.1, 600, .014), .07, .5)), .4, .16)
@son("carte_rare", -12)
def _(): n = [(.07 + .075 * i, m, .5, 96 + 4 * i) for i, m in enumerate((74, 78, 81, 86))]; return espace(mix((plume(.16, 1800, 5500), 0, .5), (inst(108, n, 1.4), 0, 1.4), (inst(11, n, 1.4), 0, 1.4), (inst(9, [(.295, 98, .6, 84)], 1.4), 0, .7), (coup_sourd(95, .2, .05), .07, .5)), .8, .22)
@son("carte_epique", -10, stereo=True, ogg=True)
def _():
    d = 2.6; k = .34; n = [(.05 * i, m, .5, 84 + 4 * i) for i, m in enumerate((59, 66, 71, 74, 78, 83))]; return espace(mix((envers(espace(plume(.3, 1500, 7000), .5, .8)[:int(k * SR)]), 0, .5), (inst(46, n, d), 0, 1.5), (inst(61, [(k, m, 1.2, 108) for m in (59, 66, 71, 74)], d), 0, 1.1), (inst(48, [(k, m, 1.7, 104) for m in (47, 59, 66, 71, 74, 78)], d), 0, 1.1), (inst(9, [(k, 90, .2, 100), (k + .14, 95, .2, 104), (k + .28, 98, 1, 108)], d), 0, 1), (sature(coup_sourd(55, .8, .18), 2.4), k, .9), (inst(0, [(k, 49, 1.4, 92)], d, True), 0, .5)), 1.5, .26, stereo=True)
@son("carte_legendaire", -9.5, stereo=True, ogg=True)
def _():
    """Montée retenue, un silence, puis le thème du jeu en grand : l'éclat tombe à 1,20 s."""
    d = 6.2; k = 1.2; m = T(1.05) / 1.05
    mont = mix((inst(44, [(0, 57, 1.05, 70), (0, 64, 1.05, 76), (.35, 69, .7, 90), (.7, 73, .35, 104)], 1.05) * (.15 + .85 * m), 0, 1.6), (balaye(bruit(1.05), [(0, 300), (1.05, 7000)], 1.2) * m ** 2.2, 0, .7), (inst(47, [(.04 * i, 45, .06, 40 + 3 * i) for i in range(26)], 1.05), 0, 1), (inst(46, [(.55 + .035 * i, p, .4, 60 + 3 * i) for i, p in enumerate((57, 61, 64, 69, 73, 76, 81, 85, 88, 93, 97, 100, 105))], 1.05), 0, 1.1)); mont[-int(.03 * SR):] *= np.linspace(1, 0, int(.03 * SR))
    th = [(k, 81, .26, 116), (k + .28, 86, .26, 118), (k + .56, 88, .26, 120), (k + .84, 90, .62, 124), (k + 1.5, 93, 2.2, 127)]; bas = [(t, n - 12, l, v) for t, n, l, v in th]
    ac = [(k, n, .8, 112) for n in (38, 50, 57, 62, 66, 69, 74)] + [(k + .84, n, .62, 114) for n in (43, 55, 59, 62, 67, 71)] + [(k + 1.5, n, 2.9, 122) for n in (38, 50, 57, 62, 66, 69, 74, 78)]
    pluie = np.zeros(1)
    for i in range(30): pluie = mets(pluie, verre(.7, float(440 * 2 ** ((int(G(None, 86, 90, 93, 98, 102, 105)) - 69) / 12)), r(.08, .22)), k + 1.6 + r(0, 2.4), r(.2, 1) * (1 - i / 45))
    return espace(mix((mont, 0, .75), (sature(coup_sourd(44, 1.4, .34), 3), k, 1.5), (bande(bruit(.2), 1800, .5) * env(.2, .0005, .04), k, .9), (inst(61, bas, d), 0, 1.7), (inst(60, bas, d), 0, 1.1), (inst(73, th, d), 0, .8), (inst(9, th, d), 0, .9), (inst(48, ac, d), 0, 1.4), (choeur(ac, d, .01), 0, 1.6), (inst(14, [(k, 62, 2, 116), (k + 1.5, 69, 3, 116), (k + 1.5, 74, 3, 110)], d), 0, 1.3), (inst(47, [(k, 38, 1, 124)] + [(k + 1.02 + .045 * i, 45, .06, 70 + 5 * i) for i in range(10)] + [(k + 1.5, 38, 2, 127)], d), 0, 1.3), (inst(0, [(k, 49, 2, 108), (k + 1.5, 57, 3, 112)], d, True), 0, .7), (inst(46, [(k + 1.5 + .045 * i, p, 1.5, 96 - i) for i, p in enumerate((50, 57, 62, 66, 69, 74, 78, 81, 86, 90, 93, 98, 102))], d), 0, 1.3), (pluie, 0, .16), (sature(coup_sourd(41, 1.6, .4), 2.5), k + 1.5, 1.2)), 2.4, .3, stereo=True)
@son("ambre", -15, 2)
def _(): k = int(r(0, 2)); return espace(mix((verre(.7, (1480, 1661)[k], .16), 0, .5), (verre(.6, (2217, 2489)[k], .12), .055, .35), (inst(11, [(0, (78, 80)[k], .4, 92), (.055, (85, 87)[k], .5, 88)], 1), 0, 1.2), (bois(.08, 1500, .008), 0, .3)), .7, .24)
@son("palier", -11)
def _(): d = 1.6; n = [(0, 69, .12, 100), (.1, 74, .12, 104), (.2, 78, .12, 106), (.3, 81, .7, 114)]; return espace(mix((inst(12, n, d), 0, 1.5), (inst(9, n, d), 0, .8), (inst(61, [(.3, m, .5, 98) for m in (62, 69, 74)], d), 0, .8), (inst(46, [(.3 + .03 * i, m, .8, 80) for i, m in enumerate((74, 78, 81, 86, 90))], d), 0, 1), (coup_sourd(90, .25, .06), .3, .5)), .9, .22)
@son("succes", -10, stereo=True, ogg=True)
def _(): d = 2.6; n = [(0, 74, .14, 104), (.15, 74, .1, 98), (.25, 78, .14, 106), (.4, 81, .2, 110), (.62, 86, 1.4, 118)]; return espace(mix((inst(61, [(t, m - 12, l, v) for t, m, l, v in n], d), 0, 1.3), (inst(12, n, d), 0, 1.2), (inst(9, n, d), 0, .8), (inst(48, [(.62, m, 1.5, 106) for m in (50, 62, 66, 69, 74)], d), 0, 1), (inst(0, [(.62, 49, 1.4, 92)], d, True), 0, .5), (sature(coup_sourd(60, .6, .15), 2), .62, .7), (feuilles(1.4, 80, 1, [(0, .2), (.6, 1), (1.4, 0)]), .1, .2)), 1.4, .24, stereo=True)
@son("emote", -15, 3)
def _(): k = r(.94, 1.06); return espace(mix((goutte(.16, 420 * k, 1100 * k, .04), 0, 1), (osc(.26, [(0, 880 * k), (.1, 1320 * k), (.26, 1180 * k)]) * env(.26, .02, .07), .06, .35), (bois(.08, 700 * k, .012), 0, .5)), .3, .12)
@son("bulle", -19, 3)
def _(): f = r(480, 580); return mix((goutte(.1, f, f * 1.7, .022), 0, 1), (bois(.05, 900, .007), 0, .35))
@son("message", -16)
def _(): return espace(mix((inst(108, [(0, 78, .15, 92), (.1, 85, .4, 98)], .8), 0, 1.6), (goutte(.1, 700, 1050, .02), 0, .3)), .5, .18)
@son("arrive", -14)
def _(): return espace(mix((feuilles(.35, 30, 1, [(0, .3), (.12, 1), (.35, 0)]), 0, .4), (coup_sourd(120, .12, .03), .1, .6), (inst(12, [(.1, 69, .12, 100), (.2, 76, .4, 106)], .9), 0, 1.6), (inst(75, [(.2, 81, .3, 88)], .9), 0, .5)), .5, .18)
@son("equipe_prete", -11)
def _(): d = 1.7; return espace(mix((inst(12, [(0, 62, .1, 106), (.13, 66, .1, 108), (.26, 69, .1, 110), (.39, 74, .6, 116), (.39, 78, .6, 112)], d), 0, 1.6), (inst(61, [(.39, m, .6, 104) for m in (62, 66, 69, 74)], d), 0, 1), (inst(0, [(.0, 39, .1, 80), (.13, 39, .1, 84), (.26, 39, .1, 88), (.39, 39, .1, 104)], d, True), 0, .7), (sature(coup_sourd(72, .4, .1), 2), .39, .7)), .8, .2)

def fabrique(nom):
    f, niv, var, k = S[nom]; o = 0; d = 0
    for i in range(var):
        base.graine(f"{nom}{i}"); lourd = k.get("ogg") or var == 1; x = finit(f(), niv - 3, -2.4 if lourd else -1.5, .06 if k.get("stereo") else .02); p = f"{SORTIE}/{nom}" + (f"_v{i + 1}" if var > 1 else "") + ".wav"; d = len(x) / SR
        for v in (p, p[:-3] + "ogg"):
            if os.path.exists(v): os.remove(v)
        if k.get("ogg") or var == 1 and d > .55: t = f"{CACHE}/{nom}.wav"; b = np.zeros((128,) + x.shape[1:]); sf.write(t, np.concatenate([b, x, b, b]), SR, "FLOAT"); p = p[:-3] + "ogg"; subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", t, "-c:a", "libvorbis", "-q:a", "4" if x.ndim == 2 else "5", p], check=True)
        else: sf.write(p, x, SR, "PCM_16")
        o += os.path.getsize(p)
    return nom, d, o
if __name__ == "__main__":
    from multiprocessing import Pool
    noms = sys.argv[1:] or list(S); os.makedirs(SORTIE, exist_ok=True); tot = 0
    with Pool(2) as p:
        for n, d, o in p.imap_unordered(fabrique, noms): tot += o; print(f"{n}:{d:.2f}", end=" ", flush=True)
    print(f"\n{len(noms)} noms, {tot / 1e6:.2f} Mo")
