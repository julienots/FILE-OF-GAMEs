"""Ambiances des cinq cartes de Sève 2.0, posées sur l'anneau de ambiances.py (32 s, boucle exacte). Usage : ambiances_v2.py [id...]"""
import sys, numpy as np, base, ambiances
from base import *
from ambiances import N, L, pose, anneau, houle, vent, feuillage, oiseaux, bulles, grillon, fin, r
def ruisseau(y, g, n=420):
    """Filet d'eau : fond doux et gouttelettes serrées, en flux et reflux."""
    y += g * .3 * anneau(500, 2600, .8) * houle(6, .6); bulles(y, n, g * .55, 420, 2100)
def bourdon(d, f): t = T(d); x = osc(d, [(0, f), (d * .5, f * 1.08), (d, f * .94)], "scie"); return filtre(x, 150, 1800) * np.sin(np.pi * t / d) ** 1.5 * (1 + .3 * np.sin(2 * np.pi * 21 * t))
def cigale(y, f, g, pan, debut, d):
    t = T(d); x = np.sin(2 * np.pi * f * t) * (.5 + .5 * np.sign(np.sin(2 * np.pi * 47 * t))) * (.6 + .4 * np.sin(2 * np.pi * 5.5 * t)) + .5 * bande(bruit(d), f * 1.1, 6); pose(y, x * np.sin(np.pi * t / d) ** .7, debut, g, pan)
def verger():
    y = vent(.14) + feuillage(.12); ruisseau(y, .26, 420); oiseaux(y, 30, .5, [0, 1, 1, 2, 3])
    for _ in range(5): pose(y, bourdon(r(1.6, 3), r(170, 230)), r(0, N), r(.05, .11), r(-1, 1))
    for i in range(4): pose(y, espace(inst(77, [(0, int(base.RNG.choice([79, 81, 86])), .5, 40)], 1.4), 2, .8, 5000), N * (i + r(.1, .7)) / 4, .1, r(-.7, .7), .4)
    return y
def ruines():
    y = vent(.08, 100, 600) + .05 * anneau(3000, 9000, .4) * houle(5, .4); bulles(y, 50, .22, 500, 1700)
    for i in range(16): pose(y, espace(goutte(.3, r(700, 1500), r(1600, 2600), .03), 2.4, .9, 5000), N * (i + r(0, .9)) / 16, r(.15, .4), r(-.9, .9))
    for i in range(7):  # oiseaux de jungle : sifflet qui monte, puis trilles
        f = r(1300, 1900); q = mix((osc(.34, [(0, f), (.25, f * 1.7), (.34, f * 1.5)]) * np.sin(np.pi * T(.34) / .34), 0, 1), (osc(.2, [(0, f * 1.7), (.2, f * 1.2)]) * np.sin(np.pi * T(.2) / .2), .42, .8), (osc(.2, [(0, f * 1.7), (.2, f * 1.2)]) * np.sin(np.pi * T(.2) / .2), .66, .6)); pose(y, espace(q, 2, .8, 4500), N * (i + r(.1, .8)) / 7, r(.08, .22), r(-.9, .9), r(.1, .5))
    oiseaux(y, 9, .22, [1, 3])
    for i in range(3):
        a = r(.85, 1.1); q = np.zeros(1)
        for k in range(6): q = mets(q, voix([(0, 300 * a, 0, "u"), (.05, 420 * a + 25 * k, 1, "u"), (.17, 330 * a, 0, "o")], 1, -10, .15), .23 * k, .4 + .1 * k)
        pose(y, espace(q, 2.4, 1, 2600), N * (i + r(.1, .7)) / 3, .16, r(-.8, .8), .6)
    cigale(y, 5200, 0.05, -.6, 3, 9); cigale(y, 4700, .045, .7, 18, 10); return y
def canyon():
    y = vent(.34, 130, 700, .34)
    for c, d, p, f in ((2, 7, -.7, 5900), (11, 6, .6, 6300), (21, 8, .1, 5700)): cigale(y, f, .07, p, c, d)
    for i in range(4):  # rapace : cri qui tombe, loin
        f = r(2300, 2700); q = osc(1.1, [(0, f * .8), (.12, f), (.6, f * .86), (1.1, f * .62)]) * np.sin(np.pi * T(1.1) / 1.1) ** .6 * (1 + .3 * np.sin(2 * np.pi * 28 * T(1.1))); pose(y, espace(q, 3, 1, 4000), N * (i + r(.1, .8)) / 4, r(.09, .2), r(-.8, .8), .4)
    for _ in range(14): pose(y, espace(grains(.6, 9, 500, 2600, (.003, .012), [(0, 1), (.6, 0)], 3), 2.2, .7, 4000), r(0, N), r(.15, .5), r(-1, 1), r(.1, .5))
    for _ in range(9): pose(y, grains(1.4, 60, 2500, 7500, (.004, .012), [(0, 0), (.6, 1), (1.4, 0)], 2), r(0, N), r(.05, .14), r(-1, 1))
    grillon(y, 5100, 2.1, .04, .8, .5); return y
def cendres():
    y = vent(.13, 110, 600, .05) + .035 * anneau(45, 160, 1) * houle(4, .5)
    for _ in range(230): pose(y, grains(.05, 2, 1200, 7000, (.0015, .006), None, 4), r(0, N), abs(base.RNG.normal(0, .3)), r(-1, 1))
    for _ in range(22): pose(y, espace(mix((bois(.12, r(500, 1100), .012)), (grains(.2, 10, 1500, 7000, (.002, .006), [(0, 1), (.2, 0)], 4), .005, .7)), .8, .3), r(0, N), r(.15, .45), r(-.9, .9), r(0, .4))
    for _ in range(38): f = r(70, 150); pose(y, espace(goutte(.4, f, f * r(1.6, 2.4), r(.05, .1)), .8, .4, 1800), r(0, N), r(.12, .4), r(-.8, .8), .5)
    for _ in range(9): pose(y, balaye(bruit(1.5), [(0, 500), (.7, 1100), (1.5, 450)], 1) * np.sin(np.pi * T(1.5) / 1.5) ** 2, r(0, N), r(.1, .22), r(-1, 1))
    oiseaux(y, 5, .16, [3, 1]); m = 5 * y.std(); return m * np.tanh(y / m)  # la vie revient ; aucun craquement ne saute aux oreilles
def lagon():
    y = .1 * anneau(150, 900, 1.2) * houle(4, .4)
    for i in range(5):  # vagues : montée, déferlement, retrait
        d = r(6, 7.2); t = N * (i + r(0, .25)) / 5; e = [(0, 0), (d * .32, .75), (d * .42, 1), (d * .62, .45), (d, 0)]
        for c in (-.8, .8): pose(y, balaye(bruit(d), [(0, 260), (d * .4, 1500), (d * .6, 2600), (d, 1100)], .6) * courbe(d, e) ** 1.4, t + r(0, .3), r(.5, .8), c)
        pose(y, grains(d * .5, 150, 2500, 8500, (.003, .012), [(0, 1), (d * .5, 0)], 2.5), t + d * .45, .1, r(-.4, .4))
    y += .1 * anneau(2600, 7500, .4) * houle(6, .1) ** 2  # palmes
    for i in range(5):  # mouettes
        f = r(900, 1150); q = np.zeros(1)
        for k in range(int(r(2, 5))): q = mets(q, voix([(0, f * .8, 0, "i"), (.06, f * 1.25, 1, "a"), (.3, f * .85, 0, "E")], 1.35, -6, .1, .15, nez=.4), .34 * k, r(.6, 1))
        pose(y, espace(q, 1.8, .8, 4500), N * (i + r(.1, .8)) / 5, r(.12, .28), r(-.9, .9), .5)
    bulles(y, 60, .16, 350, 1500); oiseaux(y, 5, .16, [3]); return y
if __name__ == "__main__":
    for n in sys.argv[1:] or ["verger", "ruines", "canyon", "cendres", "lagon"]: base.graine(n); fin(n, globals()[n](), -30.5 if n in ("lagon", "cendres") else -31); print(n, end=" ", flush=True)
