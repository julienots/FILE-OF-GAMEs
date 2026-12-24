"""Voix du héros sans paroles, créatures, boss, CELUI QUI REGARDE. python effets_2.py [préfixes]. Les chuchotements partent des voix déjà faites (voix.py d'abord)."""
import sys
import effets_1 as e1
from effets_1 import *
def g(d, f, voy, a, s, **k): return gorge(d, C(d, *f, exp=True), voy, C(d, *a), s, **k)
def chuchote(x, s=0, bas=1.):
    """Garde la bouche, remplace les cordes vocales par du souffle."""
    r = G(("ch", s)); f, t, Zx = signal.stft(x, SR, nperseg=1024, noverlap=768); M = uniform_filter1d(np.abs(Zx), 9, axis=0)
    if bas != 1.: M = np.array([np.interp(f / bas, f, c, right=0) for c in M.T]).T
    M *= (f[:, None] / 900 + .2) ** .6; return u(F(signal.istft(M * np.exp(1j * r.uniform(0, PI2, M.shape)), SR, nperseg=1024, noverlap=768)[1], 150, 10000))
def voixde(i): x = decode(AUDIO + f"/voix/{i}.ogg")[0]; return x / np.abs(x).max()
def souffle_humide(d, a, s, fc=900): q = G(("sh", s)); return vent(d, fc, .9, a, ("sh", s)) * (1 + .7 * np.tanh(4 * F(q.standard_normal(N(d)), 20, 60) * 5))
def fry(d, debut, fin, voy, s, taille=1., irr=.35):
    """Cliquetis de gorge : impulsions séparées, chacune résonne dans la bouche."""
    q = G(("fry", s)); o = Z(d); t = .01
    while t < d - .05: v = debut + (fin - debut) * t / d; k = 90; y = q.standard_normal(k) * np.exp(-np.arange(k) / 12); mets(o, y, t, q.uniform(.4, 1.)); t += max(.006, (1 / v) * (1 + irr * q.standard_normal()))
    y = bouche(o, voy, taille, larg=.7); return y / np.abs(y).max()
# --- Thor sans paroles
def thor(x, r=1.): x = vite(x, r) if r != 1. else x; x = sature(x, 1.5); return cloche(cloche(x, 2700, 4, .8), 150, 3)
def effort():
    L = [("mal:mort_3", 0, .42, .84), ("mal:mort_2", 0, .42, .62), ("mal:attaque2_2", 0, .62, .84), ("mal:mort_3", 0, .36, .74), ("mal:mort_2", 0, .36, .54)]
    for i, (p, a, b, r) in enumerate(L): x = E(p, a, b, r=r); d = len(x) / SR; x = fond(x, d * .7) ; f0 = 118 - 6 * i; y = g(d, [(0, f0), (d * .3, f0 * 1.25), (d, f0 * .75)], [(0, "eu"), (.4, "an"), (1, "eu")], [(0, 0), (.03, 1), (d * .5, .7), (d, 0)], ("ef", i), rauque=.55, souffle=.5, taille=.9); ec("effort", salle(thor(somme((x, 0, 1.), (y, 0, .4))), "piece", .08), i, gain=5, impact=True, grave=-6)
def cri_guerre():
    for i in range(3):
        d = 1.7 + .25 * i; f = 128 + 10 * i; y = g(d, [(0, f * .8), (.18, f * 1.5), (d * .6, f * 1.62), (d, f * .8)], [(0, "o"), (.15, "a"), (.75, "a"), (1, "o")], [(0, 0), (.06, .9), (d * .65, 1), (d, 0)], ("cg", i), rauque=.75, souffle=.45, sous=.35, taille=.88, voix=2, ecart=.006); z = E("mal:attaque2_2", 0, 1.2, r=(.62, .68, .58)[i]); w = E("mal:attaque1_2", 0, 1.3, r=(.5, .56, .47)[i])
        ec("cri_guerre", salle(sature(thor(somme((y, 0, .85), (z, .02, .9), (w, .05, .4))), 2.), "vallee", .3), i, gain=7, grave=-5)
def douleur():
    L = [("mal:mort_2", .60), ("mal:attaque2_2", .92), ("mal:mort_3", .92)]
    for i, (p, r) in enumerate(L): x = E(p, 0, .7, r=r); d = len(x) / SR; y = g(d, [(0, 175), (d * .2, 165), (d, 95)], [(0, "an"), (1, "eu")], [(0, 0), (.02, 1), (d, 0)], ("do", i), rauque=.6, souffle=.6, taille=.9); ec("douleur", salle(thor(somme((fond(x, .35), 0, 1.), (y, 0, .35))), "piece", .08), i, gain=5, impact=True, grave=-6)
def souffle_heros():
    P, f = 7., .6; d = P + f; o = Z(d)
    for k in range(3): t = .15 + k * P / 2; mets(o, souffle_humide(1.15, C(1.15, (0, 0), (.45, .8), (1.0, .3), (1.15, 0)), ("in", k), 1500) * .55, t); mets(o, souffle_humide(1.7, C(1.7, (0, 0), (.2, 1), (.9, .4), (1.7, 0)), ("ex", k), 620) + .25 * g(1.7, [(0, 88), (1.7, 70)], [(0, "eu"), (1, "o")], [(0, 0), (.2, .6), (1.2, .1), (1.7, 0)], ("exv", k), rauque=.7, souffle=1.2, taille=.9), t + 1.45)
    o = o[:N(d)]; o[-N(f):] = o[:N(f)]; ec("souffle_heros", boucle(bouche(o, [(0, "eu"), (1, "eu")], .9) + .4 * o, f), loop=True, gain=2, grave=-8)
# --- Draugr : guerrier noyé dans sa propre gorge
def draugr_idle():
    for i in range(4): d = 2.3 + .3 * i; y = g(d, [(0, 62), (d * .4, 74 - 4 * i), (d, 48)], [(0, "o"), (.5, "eu"), (1, "ou")], [(0, 0), (d * .3, 1), (d * .7, .5), (d, 0)], ("di", i), rauque=1., souffle=1.1, sous=.7, taille=.84); k = fry(d, 34, 15, [(0, "o"), (1, "eu")], ("di", i), .85); s = E(("mal:rale0_1", "mal:rale4_2", "mal:rale3_1", "mal:rale4_1")[i], 0, d, r=.8); ec("draugr_idle", salle(somme((y, 0, .6), (k, .1, .5), (s, 0, .65), (E("mal:devore_%d" % (i % 3 + 1), .2, 1.4, r=.6), .4, .12)), "crypte", .2), i, gain=5, grave=-4)
def draugr_attaque():
    for i in range(3): d = 1.1 + .1 * i; y = g(d, [(0, 80), (.15, 150 + 12 * i), (d, 62)], [(0, "o"), (.3, "a"), (1, "eu")], [(0, 0), (.05, 1), (d * .6, .8), (d, 0)], ("da", i), rauque=1., souffle=.9, sous=.6, taille=.82); ec("draugr_attaque", salle(sature(somme((y, 0, .8), (E(("mal:attaque4_1", "mal:attaque0_2", "mal:attaque3_2")[i], 0, 1.3, r=.88), 0, .9), (fry(.7, 45, 20, [(0, "a"), (1, "o")], ("da", i), .85), .5, .3)), 1.8), "crypte", .2), i, gain=7, grave=-3)
def draugr_mort():
    for i in range(3): d = 2.1; y = g(d, [(0, 135), (.3, 110), (d, 38)], [(0, "a"), (.5, "o"), (1, "ou")], [(0, 0), (.04, 1), (1.2, .5), (d, 0)], ("dm", i), rauque=1., souffle=1.2, sous=.8, taille=.83); ec("draugr_mort", salle(somme((y, 0, .8), (E(("mal:attaque4_2", "mal:mort_3", "mal:attaque7_1")[i], 0, 1.3, r=.72), 0, .8), (fry(1.4, 40, 7, [(0, "o"), (1, "ou")], ("dm", i), .8), .9, .5), (os_(.4, 7, ("dm", i)), 1.25, .35), (sub(.7, 95, 42, .15), 1.3, .7), (E(CHAIR[i], r=.7), 1.3, .4)), "crypte", .24), i, gain=6, grave=-3)
# --- Spectres : la parole à l'envers
def spectre_murmure():
    for i in range(4):
        a = chuchote(voixde(("v10", "v06", "m01", "v16")[i])[::-1], i, 1.05); b = chuchote(voixde(("v15", "m01", "v18", "e02")[i])[::-1], i + 9, .86); n = N(3.4); a, b = a[N(.2):n], b[N(.4):n]; h = E("vcsl:Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow/glass%s_Main" % ("1_D#4_Slow_1", "2_F#4_Slow_1", "1_D#4_Slow_1", "3_A#4_Slow_1")[i], 1, 5, r=.5 + .04 * i) if True else 0
        x = somme((a / np.abs(a).max(), 0, .8), (b / np.abs(b).max(), .22, .55), (h[:n], 0, .06), (E("mal:murmure_%d" % (i % 3 + 1), 0, 3, r=1.06), 0, .10)); e = C(len(x) / SR + 1e-3, (0, 0), (.6, 1), (2.6, 1), (len(x) / SR, 0))[:len(x)]; ec("spectre_murmure", salle(x * e, "gouffre", .4, bas=250), i, gain=4, grave=-8)
def spectre_attaque():
    for i in range(2): d = 1.3; y = g(d, [(0, 420), (.25, 860 + 90 * i), (d, 330)], [(0, "i"), (.4, "a"), (1, "ou")], [(0, 0), (.22, 1), (d, 0)], ("sa", i), rauque=.8, souffle=1.4, sous=.2, taille=1.1, voix=3, ecart=.03); inv = salle(E("mal:cri_%d" % (3 + i), 0, .8, r=.8), "crypte", .8)[::-1][-N(.8):]; ec("spectre_attaque", salle(somme((inv, 0, .5), (y, .55, .7), (E("mal:cri_%d" % (3 + i), r=.72), .75, .7), (vent(1.6, C(1.6, (0, 400), (.8, 3000), (1.6, 500), exp=True), .5, C(1.6, (0, 0), (.8, 1), (1.6, 0)), ("sp", i)), 0, .5)), "crypte", .4, bas=200), i, gain=6, grave=-6)
def spectre_mort():
    for i in range(2): d = 2.4; y = g(d, [(0, 620), (.2, 700), (d, 150)], [(0, "a"), (.5, "eu"), (1, "ou")], [(0, 0), (.05, 1), (d, 0)], ("sm", i), rauque=.7, souffle=1.8, taille=1.05, voix=4, ecart=.05); gl = E("mal:mue", .3 + i, 3.2 + i, r=1.6); ec("spectre_mort", salle(somme((y, 0, .8), (E("mal:cri_4", r=.6), 0, .5), (gl, .3, .12), (F(bruit(d, ("sm", i)), 3000, 12000) * C(d, (0, 0), (.4, .1), (d, 0)), 0, .5)), "gouffre", .5, bas=200), i, gain=5, grave=-6)
# --- Jotunn
def jotunn_pas():
    for i in range(3): ec("jotunn_pas", salle(sature(somme((sub(2.2, 85, 24, .5), 0, 1.4), (E("mal:geant_pas_%d" % (i % 2 + 1), r=.9), 0, .7), (Eg(GC[i], b=4, r=.52), 0, .9), (E(GEANT[i], r=.4), 0, .7), (E(GRAV[i], r=.35), .0, .5), (eboulis(1.8, 60, ("jp", i), .35, gros=5), .06, .5), (E("mal:craquement_2", .3, 1.2, r=.5), .02, .12)), 1.4), "vallee", .2, bas=100), i, impact=True, gain=7)
def geant_(nom, i, d, f, voy, a, ech, r=.6, t=.55, sal=("vallee", .3), k=1.9, plus=()):
    """Géant : trois gueules enregistrées ralenties suivent la courbe d'intensité ; la gorge calculée ne fait que les lier."""
    y = g(d, f, voy, a, (nom, i), rauque=1., souffle=1.6, sous=.75, taille=t, voix=3, ecart=.05, larg=1.3); q = G((nom, i, "e")); o = Z(d); L = ["mal:rale7_2", "mal:geant", "mal:rale6_1", "mal:rale4_1", "mal:attaque4_1", "mal:attaque0_2"]; e = C(d, *a)
    for j, p in enumerate([ech] + list(q.permutation([x for x in L if x != ech])[:2])): x = E(p, 0, d * r * 1.5, r=r * (1, 1.12, .84)[j]); x = np.pad(x, (0, max(0, N(d) - len(x))))[:N(d)]; x = x / (np.sqrt(uniform_filter1d(x ** 2, N(.3))) + .06); mets(o, x * e, .05 * j, (.5, .3, .3)[j])
    return ec(nom, salle(sature(somme((o, 0, 1.), (y, 0, .42), (F(o, 1400) , 0, .8), *plus), k), *sal), i, gain=7, grave=-3, aigu=-10)
def jotunn_cri():
    for i in range(3): geant_("jotunn_cri", i, 2.6 + .3 * i, [(0, 48), (.5, 86 + 8 * i), (1.8, 78), (2.6, 42)], [(0, "ou"), (.25, "a"), (.7, "o"), (1, "ou")], [(0, 0), (.25, 1), (1.9, .9), (2.6 + .3 * i, 0)], ("mal:geant", "mal:attaque4_1", "oeuf:rugit_2")[i], (.95, .45, .62)[i])
def jotunn_mort():
    for i in range(2): geant_("jotunn_mort", i, 3.6, [(0, 95), (.6, 70), (3.6, 24)], [(0, "a"), (.4, "o"), (1, "ou")], [(0, 0), (.1, 1), (2., .6), (3.6, 0)], ("mal:geant", "oeuf:rugit_3")[i], (.7, .55)[i], plus=[(sub(3., 80, 22, .7), 3.1, 1.3), (Eg(GC[0], b=5, r=.5), 3.1, 1.), (eboulis(2.6, 140, ("jm", i), .5, gros=9), 3.15, .7)])
# --- Varg
def varg_grogne():
    for i in range(3): d = 1.9 + .3 * i; y = g(d, [(0, 58), (d * .5, 78 + 6 * i), (d, 55)], [(0, "r"), (.5, "eu"), (1, "r")], [(0, 0), (.3, .8), (d * .7, 1), (d, 0)], ("vg", i), rauque=1., souffle=.8, sous=.5, taille=.95); ec("varg_grogne", salle(somme((y, 0, .7), (E("mal:chien_%d" % (i + 1), 0, 1.5, r=.62), .05, .8), (E("mal:attaque6_1", 0, 1.2, r=.55), .2, .35), (E("mal:devore_1", .4, 1.2, r=.8), .5, .1)), "bois", .16), i, gain=5, grave=-5)
def varg_attaque():
    for i in range(3): d = .85; y = g(d, [(0, 110), (.1, 210 + 20 * i), (d, 85)], [(0, "eu"), (.3, "a"), (1, "r")], [(0, 0), (.03, 1), (d, 0)], ("va", i), rauque=1., souffle=.8, sous=.5, taille=1.); ec("varg_attaque", salle(sature(somme((y, 0, .8), (E("mal:chien_%d" % (1 + 2 * (i % 2)), .02 + .5 * (i // 2), 1.1, r=.72), 0, .9), (E("mal:attaque5_2", 0, .9, r=.6), 0, .4), (E("oeuf:machoire_claque_%d" % (i + 1), r=1.3), .42, .5), (os_(.05, 2, ("va", i), (1200, 3600)), .42, .35)), 1.7), "bois", .16), i, impact=True, gain=7, grave=-5)
def varg_mort():
    for i in range(2): d = 1.7; y = g(d, [(0, 420), (.12, 560 - 60 * i), (.7, 260), (d, 90)], [(0, "i"), (.3, "eu"), (1, "ou")], [(0, 0), (.02, 1), (.8, .5), (d, 0)], ("vm", i), rauque=.6, souffle=.6, sous=.3, taille=1.05); ec("varg_mort", salle(somme((y, 0, .7), (E("mal:mort_4", r=.7 - .06 * i), 0, .7), (E("mal:chien_2", 0, 1.4, r=.55), .15, .6), (fry(.9, 30, 8, [(0, "eu"), (1, "ou")], ("vm", i), .9), .9, .35), (sub(.6, 100, 48, .12), 1.2, .7), (E(TERRE[i], r=.6), 1.2, .5)), "bois", .2), i, gain=6, grave=-5)
def varg_hurle():
    for i in range(2):
        d = 5.2; h = lambda k, s, dt: gorge(d, C(d, (0, 170 * k), (.45, 262 * k), (.52, 372 * k), (1.2, 428 * k), (2.6, 410 * k), (3.7, 352 * k), (d, 205 * k), exp=True) * (1 + .006 * F(bruit(d, ("vf", s)), None, 6) * 40 + .006 * np.sin(PI2 * 5.1 * T(d) + dt) * C(d, (0, 0), (2, 1), (d, 1.6))), [(0, "ou"), (.25, "o"), (.7, "ou"), (1, "ou")], C(d, (0, 0), (.6, .7), (1.3, 1), (3.6, .85), (d, 0)), ("vh", i, s), rauque=.34, souffle=.5, sous=.2, taille=.95, larg=.9)
        x = somme((h(1. + .06 * i, 1, 0), 0, 1.), (h(.79, 2, 1), .9, .32), (h(1.26, 3, 2), 1.5, .22), (E("mal:chien_1", 0, 1.4, r=.6), 0, .16)); ec("varg_hurle", salle(x, "vallee", .75, sec=.65, bas=180), i, gain=3, grave=-10)
# --- Rampant
def rampant_clic():
    for i in range(4): d = .9 + .35 * i; ec("rampant_clic", salle(somme((fry(d, (9, 24, 13, 38)[i], (30, 11, 34, 9)[i], [(0, ("eu", "o", "i", "a")[i]), (1, ("a", "eu", "o", "eu")[i])], ("rc", i), 1.1, .28), 0, 1.), (E("mal:rale1_1", .1, .1 + d * .8, r=.9), 0, .3), (E("mal:devore_2", .3 + .3 * i, .8 + .3 * i, r=.9), .2, .12)), "crypte", .22, bas=200), i, gain=3, grave=-10)
def rampant_cri():
    for i in range(2): d = 1.2; y = g(d, [(0, 300), (.1, 680 + 110 * i), (.5, 520), (d, 240)], [(0, "eu"), (.2, "i"), (.7, "a"), (1, "eu")], [(0, 0), (.03, 1), (.7, .8), (d, 0)], ("rq", i), rauque=1., souffle=1., sous=.7, taille=1.2, voix=2, ecart=.04); ec("rampant_cri", salle(sature(somme((y, 0, .8), (E("mal:cri_%d" % (1 + i), 0, 1.2, r=.86), 0, .7), (fry(.6, 60, 22, [(0, "i"), (1, "eu")], ("rq", i), 1.15), .75, .5)), 1.8), "crypte", .3, bas=160), i, gain=7, grave=-8)
def rampant_mort():
    for i in range(2): d = 1.5; y = g(d, [(0, 640), (d, 130)], [(0, "i"), (.5, "eu"), (1, "ou")], [(0, 0), (.02, 1), (d, 0)], ("rm", i), rauque=1., souffle=1.2, sous=.7, taille=1.15); ec("rampant_mort", salle(somme((y, 0, .7), (E("mal:cri_%d" % (2 + i), 0, .8, r=.66), 0, .7), (fry(1.3, 34, 5, [(0, "eu"), (1, "o")], ("rm", i), 1.05), .5, .7), (os_(.25, 6, ("rm", i), (900, 3800)), .1, .4), (E(CHAIR[i], r=.9), .75, .5)), "crypte", .26, bas=120), i, gain=6, grave=-7)
# --- Boss
def cor_fele(d, notes, s, crack=.5):
    """Cor de guerre fêlé : cor d'harmonie et trombone graves, hauteur qui cède, partiels qui se dédoublent, air qui fuit."""
    A = E("vsco:Brass/F Horn/sus/MOHorn_sus_C1_v3_1", 0, 5); B = E("vsco:Brass/Tenor Trombone/sus/tenortbn_sus_A#0_v2_1", 0, 5); q = G(("cor", s)); n = N(d); tt = T(d); dr = C(d, *notes, exp=True) * (1 + .012 * F(q.standard_normal(n), None, 5) * 45 * C(d, (0, .3), (d, 1.6)))
    def tenu(x, r): k = x[N(.35):N(2.6)]; k = boucle(k, .3); att = x[:N(.35)]; y = np.concatenate([att] + [k] * int(d * 2.2 / (len(k) / SR) + 2)); return vite(y, r)[:n]
    a = tenu(A, dr); b = tenu(B, dr * 1.1225); c = tenu(A, dr * (1.028 + .02 * np.sin(PI2 * .9 * tt))); m = min(map(len, (a, b, c))); x = sature(a[:m] + .5 * b[:m] + crack * .7 * c[:m], 1.7); e = C(d, (0, 0), (.25, .8), (d * .7, 1), (d, 0))[:m]; fu = vent(d, 1900, .8, .25, ("co", s))[:m]; return (x * (1 - .3 * crack * np.clip(F(q.standard_normal(m), None, 9) * 60, 0, 1)) + fu * .1) * e
def heimdall_cor(): ec("heimdall_cor", salle(somme((cor_fele(5.6, [(0, .82), (.5, 1.), (3.4, 1.), (4.1, .93), (5.6, .70)], 1, .3), 0, 1.), (sub(3., 70, 34, .9), .1, .4), (g(5., [(0, 60), (2, 66), (5, 48)], [(0, "ou"), (1, "o")], [(0, 0), (1.5, .6), (5, 0)], "hc", rauque=.8, souffle=1., taille=.7), .3, .06)), "cathedrale", .3), gain=5, grave=-3)
def heimdall_cri():
    for i in range(3): d = 1.9 + .4 * i; y = g(d, [(0, 75), (.3, 138 + 14 * i), (d * .7, 120), (d, 60)], [(0, "ou"), (.3, "a"), (.7, "o"), (1, "ou")], [(0, 0), (.12, 1), (d * .7, .9), (d, 0)], ("hc", i), rauque=.9, souffle=.7, sous=.6, taille=.74, voix=2, ecart=.01); m = modes(.5, [155, 311, 468, 803, 1161, 1740, 2410], [.06] * 7, [1, .9, .8, .9, .7, .5, .4], i); m /= np.sqrt((m ** 2).sum()); z = signal.fftconvolve(y, m)[:len(y)]; ec("heimdall_cri", salle(sature(somme((y, 0, .7), (z / np.abs(z).max(), 0, .5), (E(("mal:attaque0_2", "oeuf:rugit_1", "mal:attaque4_1")[i], 0, d * .7, r=.66), 0, .7), (cor_fele(d, [(0, 1.3), (d * .4, 1.5), (d, 1.)], i + 5, .8), .05, .22), (E("idio:Brake Drum/BrakeDrum1_Bowed_rr2_Mid", 1, 4, r=.7), 0, .14)), 1.9), "cathedrale", .36), i, gain=7, grave=-3)
def mere_cri():
    for i in range(3):
        d = 2.6; ys = [(g(d, [(0, 240 * k), (.5, 560 * k), (1.5, 500 * k), (d, 230 * k)], [(0, "ou"), (.3, "a"), (.8, "an"), (1, "ou")], [(0, 0), (.4, .8), (1.6, 1), (d, 0)], ("mc", i, j), rauque=.5, souffle=.7, sous=.25, taille=1.05 * k ** .2, voix=2, ecart=.02), .04 * j, w) for j, (k, w) in enumerate(((1., .7), (.5, .55), (1.51 + .03 * i, .35), (1.88, .22)))]
        ec("mere_cri", salle(sature(somme(*ys, (E("oeuf:homme_effroi_2", .15, 2.4, r=1.12), .1, .35), (E("mal:hurlement", .1, 2.6, r=.8), 0, .3), (E("mal:cri_5", r=.5), .1, .25)), 1.5), "bois", .5, bas=160), i, gain=6, grave=-7)
def mere_corde():
    for i in range(3): p = ("mal:porte_2", "mal:craquement_1", "mal:craquement_4")[i]; x = E(p, .1, 2.4, r=(.5, .62, .55)[i]); y = E("maln:grince_bois_%d" % (i + 1), r=.55); ec("mere_corde", salle(somme((x, 0, .7), (F(y, None, 3500), .3 + .2 * i, .5), (E("mal:paille_%d" % (i + 1), r=.5), .1, .4), (E("mal:paille_%d" % (3 - i), r=.4), 1.1, .3), (sub(.6, 80, 45, .12), .9, .35)), "bois", .3), i, gain=4, grave=-6)
def broie(d, s, a): return grains(Z(d), S(GRAV), np.sort(G(("br", s)).uniform(0, d - .15, int(d * 85))), ("br", s), (.25, .6), (.06, .2), (.2, .8)) * a
def hrungnir_cri():
    for i in range(3): d = 3.2; geant_("hrungnir_cri", i, d, [(0, 38), (.6, 68 + 6 * i), (2., 62), (d, 30)], [(0, "ou"), (.3, "a"), (.7, "o"), (1, "ou")], [(0, 0), (.3, 1), (2.2, .9), (d, 0)], ("oeuf:rugit_1", "mal:geant", "oeuf:rugit_3")[i], (.5, .72, .46)[i], .44, ("vallee", .4), 2.4, plus=[(broie(d, i, C(d, (0, 0), (.5, 1), (2.4, .8), (d, 0))), 0, .5), (sub(2.5, 60, 26, .8), .1, .6)])
def hrungnir_pas():
    for i in range(2): ec("hrungnir_pas", salle(sature(somme((sub(3., 78, 21, .75), 0, 1.6), (Eg(GC[i], b=6, r=.42), 0, 1.), (E("mal:geant_pas_%d" % (i + 1), r=.62), 0, .7), (E(GEANT[i], r=.32), 0, .8), (pierre(60, ("hp", i), .9, .14), 0, .7), (eboulis(3., 170, ("hp", i), .6, r=(.25, .7), gros=12, f=(60, 260)), .05, .75)), 1.6), "vallee", .28, bas=80), i, impact=True, gain=8)
def serpent_cri():
    for i in range(3):
        d = 3.4; rb = vite(E("peau:Bass Drum 2/bassdrum_rub12", 0, 6), 1.5 + .3 * i)[:N(d)]; hs = vent(d, C(d, (0, 1200), (.8, 5200), (d, 1800), exp=True), .6, C(d, (0, 0), (.5, .7), (2, 1), (d, 0)), ("se", i)) * (1 + .6 * np.sin(PI2 * (17 + 3 * i) * T(d))); y = g(d, [(0, 44), (.7, 118 + 10 * i), (2., 92), (d, 40)], [(0, "ou"), (.3, "eu"), (.7, "a"), (1, "ou")], [(0, 0), (.4, 1), (2.3, .9), (d, 0)], ("sc", i), rauque=1., souffle=.7, sous=.6, taille=.5, voix=3, ecart=.03, larg=1.1)
        ec("serpent_cri", salle(sature(somme((y, 0, .8), (rb, 0, .5), (hs, 0, .45), (E(("oeuf:rugit_2", "mal:rale7_2", "oeuf:rugit_1")[i], 0, 3, r=.7), 0, .6), (E("perc:susCymb1-bow-%d" % (i + 1), .2, 3, r=.45), .1, .22), (E(EAU[i], r=.5), .1, .3)), 1.8), "gouffre", .32, bas=100), i, gain=7, grave=-3)
def serpent_eau():
    for i in range(2): d = 4.2; x = somme((E(EAU[i], r=.42), 0, .9), (E(EAU[2 - i], r=.36), .18, .8), (E("mal:pas_eau_3", r=.35), 0, .9), (sub(2.4, 90, 26, .6), .02, 1.2), (vent(d, C(d, (0, 500), (.4, 1500), (d, 420), exp=True), 1., C(d, (0, .1), (.3, 1), (1.4, .5), (d, 0)), ("ea", i)), 0, .8), (grains(Z(d), S(EAU), np.sort(.4 + G(i).exponential(.8, 90)).clip(0, d - .2), i, (.5, 1.2), (.05, .2), (.1, .7)), 0, .7)); ec("serpent_eau", salle(x, "vallee", .25), i, gain=6, grave=-2)
def nidhogg_cri():
    for i in range(3): d = 3.; y = g(d, [(0, 70), (.35, 176 + 22 * i), (1.6, 150), (d, 55)], [(0, "o"), (.25, "a"), (.7, "eu"), (1, "ou")], [(0, 0), (.12, 1), (1.9, .9), (d, 0)], ("nc", i), rauque=1., souffle=.9, sous=.8, taille=.6, voix=3, ecart=.05); ec("nidhogg_cri", salle(sature(somme((y, 0, .7), (E("oeuf:rugit_%d" % (i + 1), .1, 3.2, r=.82), 0, .9), (E("vcsl:Aerophones/Lip Aerophones/Didgeridoo/Didgeridoo1_Phrase5_Main", .0, 2.4, r=.8), .05, .35), (E("mal:cri_%d" % (i + 1), r=.42), .1, .4), (fry(1.2, 55, 14, [(0, "a"), (1, "o")], ("nc", i), .7), 2.1, .35)), 2.2), "gouffre", .3, bas=110), i, gain=8, grave=-3)
def nidhogg_souffle():
    for i in range(2): d = 3.4; a = C(d, (0, 0), (.5, .25), (.7, 1), (2.6, .9), (d, 0)); x = somme((vent(d, C(d, (0, 250), (.7, 900), (d, 380), exp=True), 1.1, a, ("ns", i)), 0, 1.), (vent(d, 3400., .7, a ** 2, ("nt", i)) * (1 + .8 * np.tanh(3 * F(bruit(d, ("nu", i)), 12, 40) * 6)), 0, .5), (F(bruit(d, ("nv", i)), 30, 140) * a, 0, 1.2), (grains(Z(d), S(BRIS), .7 + np.sort(G(("ng", i)).uniform(0, 2.3, 60)), i, (.8, 1.8), (.01, .05), (.1, .5)), 0, .5), (g(d, [(0, 60), (.8, 85), (d, 50)], [(0, "o"), (1, "a")], [(0, 0), (.6, 1), (2.6, .8), (d, 0)], ("nw", i), rauque=1., souffle=1., taille=.55), 0, .4)); ec("nidhogg_souffle", salle(sature(x, 1.8), "gouffre", .25, bas=110), i, gain=6, grave=-2)
# --- CELUI QUI REGARDE
def nappe_regard(P, s):
    """Matière commune à tout ce qui le concerne : peau de grosse caisse frottée, étirée, et verre."""
    x = etire(E("peau:Bass Drum 2/bassdrum_rub10", 0, 5, r=.6), 6, s=s); y = etire(E("perc:susCymb1-bow-1", 1, 6, r=.35), 5, s=(s, 1)); n = N(P); f = lambda a: u(np.tile(a, int(n / len(a)) + 2)[N(.5):N(.5) + n]); return f(x) + .35 * f(y)
def regard_respire():
    P, f = 14., 1.5; d = P + f; o = nappe_regard(d, "rr"); t = T(d); ph = (t % (P / 2)) / (P / 2); a = np.where(ph < .42, np.sin(np.pi * ph / .84) ** 2, np.where(ph < .5, 1 - (ph - .42) * 9, np.maximum(0, .28 - (ph - .5) * .1) * 0 + .8 * np.exp(-(ph - .5) * 5) + .03)); fc = np.where(ph < .5, 180 + 900 * ph, 620 * np.exp(-(ph - .5) * 3) + 100)
    x = u(vent(d, gaussian_filter1d(fc, 900), .9, gaussian_filter1d(a, 600), "rr")) + .55 * o * (.25 + .75 * a) + .5 * u(corps_tel(F(bruit(d, "rs"), 26, 60), .5)) * a; th = chuchote(voixde("v09"), 3, .7); th = np.pad(th, (0, N(d)))[:N(d)]; ec("regard_respire", boucle(salle(x + .07 * th * a, "gouffre", .5, queue=False), f), loop=True, gain=3, grave=0, aigu=-16)
def regard_present():
    # très discrets et faux : un marteau tinte à l'envers, un pas de trop, une respiration de Thor à côté de la note
    a = E(ANV[0], b=2, r=.5)[::-1]; a = somme((F(a, 300, 5000), 0, .8), (E("vcsl:Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow/glass1_D#4_Slow_1_Main", 1, 5, r=.47)[:N(4)] * C(4, (0, 0), (2.4, 1), (4, 0)), 0., .16)); ec("regard_present", salle(a, "gouffre", .5, sec=.4), 0, gain=0, grave=-6)
    b = somme((F(E(GRAV[0], r=.52), None, 1800), 0, .6), (F(E(GRAV[0], r=.52), None, 1500), .62, .5), (F(E(GRAV[0], r=.50), None, 1300), 1.31, .42), (sub(.5, 70, 42, .1), 1.31, .3)); ec("regard_present", salle(b, "crypte", .5, sec=.5), 1, gain=0, grave=-4)
    v = voixde("t03"); y = vite(chuchote(v, 1, .8), np.linspace(.9, .62, int(len(v) * 1.35))); c = somme((y, 0, .7), (F(vite(v, .7), 100, 900), .06, .10)); ec("regard_present", salle(c, "crypte", .4, sec=.6), 2, gain=0, grave=-8)
def regard_cri():
    for i in range(3):
        d = 3.6; V = [voixde(k) for k in (("t08", "v14", "h02", "m02", "g02", "e03", "o01"), ("t09", "v16", "h01", "m01", "g01", "e02", "o02"), ("t10", "v18", "h03", "m02", "g02", "e01", "o04"))[i]]; o = Z(d)
        for k, v in enumerate(V): r = np.linspace(1.1, .35, N(d) // 1) * (.7 + .13 * k); y = vite(np.tile(v[::-1] if k % 2 else v, 6), r)[:N(d)]; mets(o, u(y), 0, .5)
        e = C(d, (0, 0), (.15, 1), (2.4, 1), (d, 0)); y = g(d, [(0, 90), (.5, 230 + 30 * i), (1.5, 160), (d, 34)], [(0, "i"), (.3, "a"), (.6, "ou"), (.8, "a"), (1, "ou")], [(0, 0), (.1, 1), (2.6, 1), (d, 0)], ("rg", i), rauque=1., souffle=.8, sous=.9, taille=.42, voix=4, ecart=.09); inv = salle(o[:N(1.)], "gouffre", .9)[::-1][-N(1.4):]
        ec("regard_cri", salle(sature(somme((inv, 0, .25), (o * e, 1.2, 1.), (y, 1.2, .8), (E("mal:geant", r=.5), 1.2, .5), (E(GONG[1], b=6, r=.33), 1.2, .4), (sub(3.5, 90, 20, 1.), 1.2, 1.2), (E("mal:cri_5", r=.3), 1.2, .35)), 2.2), "gouffre", .4, bas=90), i, gain=7, grave=-1)
def regard_oeil():
    for i in range(3): d = 3.2; x = somme((E("oeuf:machoire_ouvre_%d" % (i % 2 + 1), r=.5 + .06 * i), 0, .7), (E("mal:devore_%d" % (i + 1), .2, 1.6, r=.45), .1, .5), (E("mal:mue", 1 + i, 3 + i, r=.6), .1, .35), (nappe_regard(d, ("ro", i)) * C(d, (0, 0), (1.3, 1), (d, 0)), 0, 1.), (E("perc:susCymb1-bow-%d" % (i + 1), .3, 2.6, r=.5), .5, .16), (sub(2.4, 62, 30, .8), 1.05, .9), (chuchote(voixde(("r10", "t02" if False else "v02", "t12")[i])[::-1], i, .6), .6, .5)); ec("regard_oeil", salle(x, "gouffre", .4), i, gain=5, grave=0)
NOMS = "effort cri_guerre douleur souffle_heros draugr_idle draugr_attaque draugr_mort heimdall_cri heimdall_cor spectre_murmure spectre_attaque spectre_mort jotunn_pas jotunn_cri jotunn_mort varg_grogne varg_attaque varg_mort varg_hurle rampant_clic rampant_cri rampant_mort mere_cri mere_corde hrungnir_cri hrungnir_pas serpent_cri serpent_eau nidhogg_cri nidhogg_souffle regard_respire regard_present regard_cri regard_oeil".split()
if __name__ == "__main__": lance({k: globals()[k] for k in NOMS}, sys.argv[1:])
