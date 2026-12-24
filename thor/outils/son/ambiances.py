"""Ambiances stéréo en boucle parfaite (tout est posé sur un cercle : les queues de réverbération reviennent au début). python ambiances.py [préfixes]"""
import sys
from effets_2 import *
from verifier import CIBLES
class Tour:
    def __init__(s, d): s.d = d; s.n = N(d); s.x = np.zeros((2, s.n))
    def pose(s, x, t, g=1., pan=0.):
        i = int(t * SR) % s.n; th = (pan + 1) * np.pi / 4; x = x[:s.n * 2].copy(); x[:300] *= np.linspace(0, 1, 300)
        for c, w in enumerate((np.cos(th), np.sin(th))):
            y = x * g * w * 1.2; j = i
            while len(y): m = min(len(y), s.n - j); s.x[c, j:j + m] += y[:m]; y = y[m:]; j = 0
    def fond(s, forme, g, seed, larg=.8, mod=None):
        """Bruit périodique, voies en partie indépendantes. mod : périodes entières de l'ondulation."""
        m = periodique(s.d, forme, (seed, "m"))
        for c in (0, 1): y = m * (1 - larg) + periodique(s.d, forme, (seed, c)) * larg; s.x[c] += y * g * (1 if mod is None else lfo(s.d, mod, (seed, c), .12))
    def nappe(s, x, g, mod=None, seed=0, dec_=.5):
        """Matière bouclée par fondu, décalée d'une demi-boucle entre gauche et droite."""
        k = max(1, int(np.ceil((s.n + N(1.5)) / len(x)))); y = np.tile(boucle(x, min(1., len(x) / SR / 4)), k + 1)[:s.n + N(2)]; y = u(boucle(y, 2.)[:s.n])
        for c in (0, 1): s.x[c] += np.roll(y, int(c * dec_ * s.n * .37)) * g * (1 if mod is None else lfo(s.d, mod, (seed, c), .1))
    def salle(s, nom, wet, sec=1.): s.x = salle_boucle(s.x, nom, wet, sec)
    def sort(s, nom, q=2, gain=3, **k): ecrit(nom, s.x, loop=True, q=q, gain=gain, **{"grave": 0, "aigu": -18, "cible": CIBLES[nom][1], **k})
def bande(lo, hi, p=2): return lambda f: 1 / np.sqrt(1 + (lo / f) ** (2 * p)) / np.sqrt(1 + (f / hi) ** (2 * p))
def rose(lo, hi): b = bande(lo, hi); return lambda f: b(f) / np.sqrt(f)
def goutte(q, f=(900, 4200)): d = .07; t = T(d); f0 = np.exp(q.uniform(*np.log(f))); return np.sin(PI2 * np.cumsum(f0 * (1 + 1.6 * t / d * q.random())) / SR) * np.exp(-t / q.uniform(.004, .018)) * np.minimum(1, t / .0008) + F(q.standard_normal(len(t)), 1500, 9000) * np.exp(-t / .0025) * .7
def pluie_grains(tr, n, s, g=(.02, .22), f=(900, 5200)):
    q = G(s); L = [goutte(q, f) for _ in range(90)]
    for _ in range(n): tr.pose(L[q.integers(90)], q.uniform(0, tr.d), q.uniform(*g) ** 1.6 * 2, q.uniform(-1, 1))
def amb_pluie():
    a = Tour(36.); a.fond(rose(500, 9000), .045, "p1", 1., (1, 2, 5)); a.fond(rose(180, 1400), .025, "p2", .9, (1, 3, 4)); a.fond(bande(30, 120), .014, "p3", .6, (1, 2)); a.nappe(E("mal:pluie", serre=False), .10, None, 1); pluie_grains(a, 9000, "pg", (.05, .36)); q = G("pl")
    for k in range(40): a.pose(E("mal:pas_eau_1", 0, .18, r=q.uniform(1.1, 2.)), q.uniform(0, 36), q.uniform(.04, .12), q.uniform(-1, 1))
    for k in range(2): a.pose(np.tanh(2 * tonnerre(11., 2600 + 900 * k, ("ap", k), 4500, 8, 9.)), 6 + 17 * k, .16, (-.5, .6)[k])
    a.salle("bois", .12); a.sort("amb_pluie", 3, aigu=-1)
def siffle_vent(tr, s, n, f=(300, 900), g=.05):
    q = G(s)
    for _ in range(n): d = q.uniform(4, 9); f0 = np.exp(q.uniform(*np.log(f))); c = f0 * 2 ** np.interp(T(d), np.arange(int(d * 50) + 2) / 50, gaussian_filter1d(q.standard_normal(int(d * 50) + 2), 25) * 3.); tr.pose(vent(d, c, .07, np.hanning(N(d)), (s, _)), q.uniform(0, tr.d), g * q.uniform(.4, 1), q.uniform(-.9, .9))
def amb_vent():
    a = Tour(40.); a.nappe(E("mal:vent", serre=False)[:N(39)], .17, (1, 2, 3), 2); a.fond(rose(120, 900), .12, "v1", .9, (2, 3, 5)); a.fond(bande(28, 90), .06, "v2", .5, (1, 3)); a.fond(rose(1500, 6000), .03, "v3", 1., (3, 4, 7)); siffle_vent(a, "vs", 11, g=.22); a.salle("vallee", .16); a.sort("amb_vent", 2)
def amb_foret():
    a = Tour(48.); q = G("fo"); a.fond(rose(90, 600), 0.0425, "f1", .9, (1, 2, 4)); a.fond(rose(1800, 7000), 0.0110, "f2", 1., (2, 3, 7)); a.fond(bande(28, 80), .02, "f3", .4, (1, 2)); siffle_vent(a, "fs", 6, (240, 620), .14)
    for k in range(13): a.pose(F(E("mal:craquement_%d" % (k % 4 + 1), r=q.uniform(.45, .8)), 60, 3500), q.uniform(0, 48), q.uniform(.12, .38), q.uniform(-1, 1))
    for k in range(4): a.pose(E("maln:grince_bois_%d" % (k % 3 + 1), r=q.uniform(.4, .6)), 4 + 12 * k + q.uniform(0, 5), .16, q.uniform(-1, 1))
    for k in range(3): a.pose(F(E("mal:corbeau_%d" % (k + 1), r=.85), 350, 2600), 9 + 16 * k + q.uniform(0, 4), .12, (-.8, .7, .1)[k])
    for k in range(3): c = chuchote(voixde(("m02", "v10", "m01")[k])[::-1], k, .9); a.pose(c * np.hanning(len(c)), 2 + 15.5 * k, .06, (.9, -.9, .5)[k])
    a.pose(E("mal:devore_1", .4, .9, r=.5), 30.5, .08, -.4); a.salle("bois", .4); a.salle("vallee", .12); a.sort("amb_foret", 2)
def amb_blizzard():
    a = Tour(36.); a.nappe(E("mal:bourrasque", serre=False), .13, (1, 2, 3), 3); a.nappe(E("mal:vent", 5, 38, r=1.25, serre=False), .13, (2, 3), 4); a.fond(rose(300, 2200), .13, "b1", .95, (2, 3, 5, 7)); a.fond(rose(3000, 11000), .06, "b2", 1., (3, 5, 8)); a.fond(bande(28, 100), .08, "b3", .5, (1, 2, 5)); siffle_vent(a, "bs", 14, (420, 1500), .28); a.salle("vallee", .14); a.sort("amb_blizzard", 2, aigu=-10)
def amb_ocean():
    a = Tour(44.); q = G("oc"); a.fond(rose(60, 500), .06, "o1", .8, (4, 5)); a.fond(bande(26, 80), .035, "o2", .4, (2, 4))
    for k in range(5):
        d = 12.; e = C(d, (0, 0), (3.2, .5), (4.4, 1), (6, .55), (d, 0)) ** 1.4; t0 = k * 44 / 5 + q.uniform(-1, 1); p = q.uniform(-.5, .5); a.pose(vent(d, C(d, (0, 220), (4.2, 750), (d, 260), exp=True), 1.1, e, ("oc", k)), t0, 1.1, p); a.pose(vent(d, C(d, (0, 1500), (4.6, 4200), (d, 2400), exp=True), .8, np.roll(e, N(.6)) ** 2, ("od", k)), t0, .4, -p); a.pose(sub(3., 70, 28, .9), t0 + 4.2, .22, p); a.pose(E(EAU[k % 3], r=.42), t0 + 4.1, .3, -p)
    a.nappe(E("isk:b_mer", serre=False), .06, (5,), 5); siffle_vent(a, "ow", 5, (260, 600), .16); q = G("om")
    for k in range(3): v = chuchote(voixde(("e02", "v16", "e03")[k])[::-1], k + 3, .62); a.pose(v * np.hanning(len(v)), 5 + 14 * k, .05, (-.7, .7, 0)[k])
    a.salle("vallee", .16); a.sort("amb_ocean", 2, aigu=-12)
def amb_racines():
    a = Tour(52.); q = G("ra"); a.fond(bande(26, 70), .022, "r1", .4, (1, 2, 3)); a.fond(rose(70, 260), .010, "r2", .8, (1, 3))
    for k in range(17): a.pose(goutte(q, (420, 1500)), q.uniform(0, 52), q.uniform(.12, .4), q.uniform(-1, 1))
    for k in range(6): a.pose(F(E("mal:craquement_%d" % (k % 4 + 1), r=q.uniform(.25, .42)), 40, 1400), q.uniform(0, 52), q.uniform(.2, .5), q.uniform(-1, 1))
    for k in range(3): a.pose(etire(E("mal:plainte_%d" % (k + 1), 0, 2, r=.6), 3, s=k), 3 + 17 * k, .16, (-.6, .6, 0)[k])
    for k in range(3): a.pose(F(fry(1.3, 13, 24, [(0, "eu"), (1, "i")], ("ar", k), 1.1), 500), 11 + 15.3 * k, .10, (-.95, .9, .4)[k]); a.pose(F(broie(1.1, ("ab", k), np.hanning(N(1.1))), 700, 6000), 20 + 13 * k, .10, (.9, -.8, .6)[k])
    a.salle("gouffre", .7, .7); a.sort("amb_racines", 2, gain=4)
def amb_vide():
    a = Tour(56.); z = lambda p, r, k, s: etire(E(p, .5, 9, r=r), k, s=s); a.nappe(z("idio:Gong 2/hit_full2_loudest_ST.mp3", .3, 3, 1), .13, (1, 2), 1); a.nappe(z("perc:susCymb1-bow-1", .33, 4, 2), .05, (1, 3), 2); a.nappe(z("vcsl:Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow/glass1_D#4_Slow_1_Main", .236, 3, 3), .035, (2, 3), 3); a.nappe(z("vcsl:Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow/glass2_F#4_Slow_1_Main", .2809, 3, 4), .03, (1, 4), 4); a.fond(bande(24, 60), .03, "vd", .4, (1, 2)); a.fond(rose(2000, 9000), .002, "ve", 1., (2, 5)); q = G("vi")
    for k in range(4): a.pose(E("mal:cloche", 0, 6, r=.35)[::-1], 5 + 13 * k + q.uniform(0, 4), .12, q.uniform(-.8, .8)); a.pose(sub(4., 52, 24, 1.6), 1 + 14 * k, .16, 0)
    a.salle("gouffre", .6, .8); a.sort("amb_vide", 2)
def amb_sanctuaire():
    a = Tour(48.); W = "vcsl:Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow/glass%s"; z = lambda p, r, k, s: etire(E(p, .5, 9, r=r), k, s=s); a.nappe(z(W % "1_D#4_Slow_1_Main", .944, 2, 1), .040, (1, 3), 1); a.nappe(z(W % "3_A#4_Slow_1_Main", .944, 2, 2), .030, (2, 3), 2); a.nappe(z("idio:Vibraphone/Bowed/Vibes_bowed_D4_rr1_Main", .5, 2, 3), .09, (1, 2), 3); a.nappe(z(CLOC, .5, 4, 4), .06, (1, 2, 4), 4); a.fond(rose(60, 300), .012, "s1", .7, (1, 3)); a.fond(rose(2500, 9000), .003, "s2", 1., (1, 2)); hes = [0, 1.5, 3.0, 4.5, 6.4, 7.9, 9.0]; q = G("sa")
    for r_ in range(4): # le temps hésite : un battement régulier qui se trompe
        for k, h in enumerate(hes): a.pose(F(E("mal:cloche", 0, .5, r=2.2), 200, 3000), r_ * 12 + h, .05 + .02 * (k % 2), .5 * (-1) ** k)
    for k in range(4): a.pose(E(CLOC, .5, 3.5, r=(1., .75, 1.1225, .5)[k])[::-1], 6 + 12 * k, .14, q.uniform(-.7, .7))
    a.salle("cathedrale", .6, .8); a.sort("amb_sanctuaire", 2)
CLOC = "idio:Tubular Bells 1/chimes_D3_ff_rr1"
def amb_grondement():
    a = Tour(40.); q = G("gd"); a.fond(bande(26, 75), .10, "g1", .4, (1, 2, 3)); a.fond(rose(70, 260), .07, "g2", .8, (1, 3, 4)); a.nappe(etire(E("peau:Bass Drum 2/bassdrum_roll_mp", 1, 8, r=.6), 2, s=2), .10, (1, 2), 2); a.nappe(etire(E("peau:Bass Drum 2/bassdrum_rub12", 0, 6, r=.5), 3, s=3), .07, (2, 3), 3)
    for k in range(4): a.pose(np.tanh(2 * tonnerre(11., 2800 + 700 * k, ("gd", k), 4500, 9, 10.)), 2 + 10 * k + q.uniform(0, 3), .20, q.uniform(-.7, .7))
    for k in range(3): a.pose(F(E("mal:geant", 0, 7, r=.4), None, 400), 6 + 13 * k, .05, (-.6, .6, 0)[k])
    a.salle("gouffre", .35); a.sort("amb_grondement", 2, grave=3)
NOMSA = "amb_pluie amb_vent amb_foret amb_blizzard amb_ocean amb_racines amb_vide amb_sanctuaire amb_grondement".split()
if __name__ == "__main__": lance({k: globals()[k] for k in NOMSA}, sys.argv[1:])
