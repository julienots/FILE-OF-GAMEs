"""Marteau, combat, foudre, corps. python effets_1.py [préfixes de noms]"""
import sys
from base import *
ANV = [f"idio:Anvil/Anvil_Hit{i}_v3_rr1_Mid" for i in (1, 2, 3)]; FREIN = ["idio:Brake Drum/BrakeDrum1_Hammer_v3_rr1_Mid", "idio:Brake Drum/BrakeDrum1_Susp_v3_rr1_Mid", "idio:Brake Drum/BrakeDrum2_Hammer3_v3_rr1_Mid", "idio:Brake Drum/BrakeDrum2_Hammer1_v2_rr1_Mid"]
GEANT = ["geant:mallet/EthnicLargeMallet_hit_ff_1", "geant:mallet/EthnicLargeMallet_hit_ff_2", "geant:sticks/EthnicLargeSticks_hit_fff_1", "geant:hand/EthnicLargeHand_hit_ff_1"]; GC = ["peau:Bass Drum 2/bassdrum_hit_ff", "peau:Bass Drum 1/BDrumNew_hit_v7_rr1_Sum", "peau:Bass Drum 1/BDrumNew_hit_v7_rr2_Sum"]
GONG = ["perc:gongHit_fff", "idio:Gong 2/hit_full2_loudest_ST.mp3", "perc:gongHit_f"]; CLAQ = [f"idio:Slapstick/slapstick_rr{i}" for i in (1, 2, 3)]
GRAV = [f"mal:pas_pierre_{i}" for i in range(1, 7)]; TERRE = [f"mal:pas_terre_{i}" for i in range(1, 7)]; CHAIR = [f"mal:chair_{i}" for i in range(1, 5)]; BRIS = ["oeuf:bois_brise_1", "oeuf:bois_brise_2", "maln:bois_brise_1", "maln:bois_brise_2"]; EAU = [f"mal:eclaboussure_{i}" for i in (1, 2, 3)]
def Eg(p, a=0., b=None, r=1., tau=.75): return fond(E(p, a, b, r), tau)[:N(tau * 6)]
S = lambda L, r=1.: [E(p, r=r) for p in L]
def clac(s, d=.03, tau=.004, lo=900, hi=12000): return F(bruit(d, s), lo, hi) * np.exp(-T(d) / tau) / 2.5
def pierre(f, s, d=.35, tau=.035):
    """Bloc de roche : beaucoup de modes serrés, très amortis, excités par un choc de bruit ; aucune note."""
    r = G(("pi", s)); k = np.sort(np.exp(r.uniform(0, 2.6, 26))); x = modes(d, f * k, tau * r.uniform(.25, 1., 26) / (1 + .12 * k), r.uniform(.3, 1., 26) / k ** .35, s); n = len(x); return x * .22 + F(r.standard_normal(n), f * .8, min(9000, f * 14)) * np.exp(-np.arange(n) / SR / (tau * .45)) * .55
def os_(d, k, s, f=(700, 3200)):
    """Craquements d'os : grappe de résonances sèches, très courtes."""
    r = G(("os", s)); o = Z(d); t = 0.
    for i in range(k): fr = r.uniform(*f); m = modes(.09, [fr, fr * 1.62, fr * 2.41, fr * .52], [.006, .004, .003, .011], [1, .7, .5, .8], (s, i)); m[:200] += F(r.standard_normal(200), 1200, 9000) * np.exp(-np.arange(200) / 40) * .5; mets(o, m, t, r.uniform(.35, 1.)); t += r.exponential(.018) + .003
    return o / np.abs(o).max()
def eboulis(d, n, s, tau=.5, r=(.35, .95), gros=5, f=(90, 420)):
    """Pluie de gravats : grains de vrais graviers ralentis, blocs qui rebondissent."""
    q = G(("eb", s)); o = grains(Z(d), S(GRAV) + S(TERRE), np.clip(q.exponential(tau, n), 0, d - .1), s, r, (.03, .14), (.12, .8))
    for i in range(gros):
        t = min(d - .5, q.exponential(tau)); fr = q.uniform(*f); g = q.uniform(.3, .9)
        for k in range(4): mets(o, pierre(fr * (1 + .1 * k), (s, i, k), .3, .03) + .0, t, g * .55 * .55 ** k); t += .16 * .72 ** k * q.uniform(.7, 1.3)
    return o
def sub(d=1.2, f0=105, f1=36, tau=.33, g=.55): return corps_tel(coup_grave(d, f0, f1, tau * .62), g) * .8
DUREES = {"tonnerre": 10, "eclair_loin": 8, "eclair": 5.5, "ultime_impact": 9.4, "ultime_silence": 5, "transfo_6": 7.5, "transfo": 6.5, "ciel": 9, "jugement": 8, "jotunn_mort": 7.5, "heimdall_cor": 9, "varg_hurle": 8, "pilier": 7, "colosse": 8, "arme": 7.5, "trou_noir_fin": 7.5, "nidhogg": 5.5, "serpent": 6, "regard_cri": 7, "ui_mort": 7, "onde": 4.5, "impact_sol": 4.5, "einherjar": 7, "explosion": 5, "supersonique": 5, "pas_": 1.4, "poing": .9, "chair": .8, "ui_choix": 2., "ui_valide": .8, "ui_retour": .8, "ui_ouvre": 1.3, "ui_ferme": .9, "marteau_coup": 1.8, "marteau_lancer": 1.8, "marteau_souffle": .9}
def ec(nom, x, i=None, **k):
    """Durée plafonnée avec un fondu : une queue qui traîne occupe une voix du mélangeur pour rien."""
    dm = next((v for c, v in DUREES.items() if nom.startswith(c)), 4.8)
    if not k.get("loop") and x.shape[-1] > N(dm): x = x[..., :N(dm)].copy(); m = N(min(1.2, dm * .35)); x[..., -m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    return ecrit(nom + (f"_{i+1}" if i is not None else ""), x, **k)
# --- Marteau ---
def marteau_lancer():
    for i in range(3):
        d = .75; t = T(d); w = vent(d, C(d, (0, 260), (.12, 1500 + 200 * i), (.75, 320), exp=True), .75, C(d, (0, 0), (.09, 1), (.3, .35), (.75, 0)), ("l", i)); g = osc(C(d, (0, 95), (.1, 150), (.75, 48))) * C(d, (0, 0), (.07, 1), (.7, 0))
        m = fond(E(FREIN[1], r=.42 + .04 * i), .22, .03); e = gresille(d, C(d, (0, 0), (.1, .8), (.6, 0)), i); ec("marteau_lancer", salle(somme((w, 0, 1.), (corps_tel(g), 0, .22), (m, .03, .3), (e, 0, .18)), "bois", .22), i, gain=5)
def marteau_vol():
    P = 2.; f = .4; d = P + f; t = T(d); rot = .5 + .5 * np.sin(PI2 * 9 * t); a = .25 + .75 * rot ** 2.2
    w = vent(d, 480 + 520 * rot, .6, a, "vol") + .5 * vent(d, 2400 + 900 * rot, .4, a ** 2, "vol2"); h = sum(np.sin(PI2 * fr * t + k) * g for k, (fr, g) in enumerate(((73.5, 1), (110, .5), (147, .4), (221.5, .25), (368, .12)))) * (.55 + .45 * rot); g = gresille(d, .35 + .5 * rot, "vol", 98)
    ec("marteau_vol", boucle(u(w) + u(corps_tel(h, .3)) * .22 + np.tanh(3 * u(g)) * .16, f), loop=True, gain=3)
def marteau_retour():
    P = 1.6; f = .4; d = P + f; t = T(d); o = Z(d); m_ = Z(d)
    for k in range(7):          # montée sans fin (Shepard) : une octave par tour
        v = k + t / P; fr = 45 * 2 ** v; g = np.exp(-.5 * ((v - 3.1) / 1.25) ** 2); m_ += (np.sin(PI2 * np.cumsum(fr) / SR) + .6 * np.sin(PI2 * np.cumsum(fr * 2.76) / SR) + .4 * np.sin(PI2 * np.cumsum(fr * 5.4) / SR)) * g; o += vent(d, fr * 3, .3, g, ("ret", k))
    puls = .82 + .18 * np.sin(PI2 * 5 * t); ec("marteau_retour", boucle((u(o) + .16 * u(m_)) * puls + np.tanh(3 * u(gresille(d, .7, "ret"))) * .2, f), loop=True, gain=4)
def marteau_attrape():
    for i in range(3):
        a = E(ANV[i], r=.36 + .05 * i); b = E(FREIN[i % 2], r=.5 + .03 * i); g = fond(E(GONG[i], b=6, r=.62), .9)
        x = somme((clac(("att", i)), 0, 1.), (E(CLAQ[i], r=.6), 0, .75), (fond(a, .5), 0, .85), (b, .001, .6), (g, 0, .3), (sub(1.6, 130, 33, .42), 0, 1.25), (E(GEANT[i], r=.6), 0, .8), (gresille(.7, C(.7, (0, 1), (.7, 0)), ("att", i)), .02, .35), (tonnerre(3., 40, ("att", i)), .03, .3))
        ec("marteau_attrape", salle(x, "vallee", .28), i, impact=True, gain=9)
def marteau_coup():
    for i in range(4):
        a = E(ANV[i % 3], r=.3 + .04 * i); x = somme((clac(("mc", i), tau=.003), 0, .9), (E(GEANT[i], r=.62 + .05 * i), 0, 1.), (sub(1., 120 - 8 * i, 38, .24), 0, 1.2), (fond(a, .13), 0, .38), (E(CHAIR[i], r=.72), .002, .85), (os_(.2, 6, ("mc", i)), .006, .42), (F(E(FREIN[2], r=.4), 200), 0, .25), (E("oeuf:devore_%d" % (i % 3 + 1), .1, .5, r=.7), .03, .22))
        ec("marteau_coup", salle(sature(x, 1.6), "piece", .2, bas=140), i, impact=True, gain=7)
def marteau_pierre():
    for i in range(4):
        x = somme((clac(("mp", i), tau=.005, lo=500), 0, 1.), (E(ANV[i % 3], r=.42 + .05 * i) , 0, .45), (pierre(140 + 25 * i, ("mp", i), .5, .06), 0, .7), (sub(1.1, 110, 34, .26), 0, 1.2), (E(GEANT[i], r=.55), 0, .6), (eboulis(1.6, 70, ("mp", i), .28, gros=4), .03, .55), (F(bruit(.25, ("p", i)), 300, 3500) * dec(.25, .05), 0, .28))
        ec("marteau_pierre", salle(sature(x, 1.4), "temple", .13, bas=120), i, impact=True, gain=7)
def marteau_souffle():
    for i in range(4):
        d = .62 + .05 * i; p = .24 + .02 * i; a = C(d, (0, 0), (p * .55, .25), (p, 1), (p * 1.45, .3), (d, 0)) ** 1.3; w = vent(d, C(d, (0, 180), (p, 1050 + 130 * i), (d, 220), exp=True), .7, a, ("ms", i)); b = vent(d, C(d, (0, 70), (p, 190), (d, 60), exp=True), .5, a, ("msb", i)); m = osc(C(d, (0, 180), (p, 310), (d, 150))) * a * .1
        ec("marteau_souffle", somme((w, 0, 1.), (corps_tel(b, .4), 0, .9), (m, 0, .25)), i, gain=4)
def poing():
    for i in range(4): ec("poing", salle(sature(somme((clac(("po", i), tau=.003, lo=700, hi=7000), 0, .7), (E(CLAQ[i % 3], r=.5 + .05 * i), 0, .4), (E(CHAIR[i], r=.85), 0, .8), (E(GEANT[3 - i], r=.8 + .05 * i), 0, .8), (sub(.7, 135 - 6 * i, 48, .15), 0, 1.), (os_(.12, 3, ("po", i)), .004, .22)), 1.6), "piece", .14, bas=160), i, impact=True, gain=6)
def parade():
    for i in range(2): x = somme((clac(("pa", i)), 0, .8), (E(FREIN[i * 2], r=.7 + .08 * i), 0, .8), (E(ANV[i], r=.55), 0, .6), (sub(.7, 140, 55, .14), 0, .8), (E(GEANT[i], r=.8), 0, .4)); ec("parade", salle(x, "temple", .16), i, impact=True, gain=6)
def parade_parfaite():
    for i in range(2):
        f = (587.3, 659.3)[i]; d = 3.2; c = modes(d, [f * k for k in (1, 2.003, 2.76, 4.07, 5.4, 6.8, 8.9)], [1.3, .9, .7, .45, .3, .2, .12], [.8, .5, 1., .5, .6, .4, .3], ("pp", i)); c *= 1 + .25 * np.sin(PI2 * 5.3 * T(d)); b = E("idio:Tubular Bells 1/chimes_%s_ff_rr%d" % (("D4", 2), ("E4", 2))[i], b=4)
        ec("parade_parfaite", salle(somme((clac(("pp", i), lo=2500), 0, .8), (E(ANV[2 - i], r=.8), 0, .7), (c, .002, .5), (b, .002, .35), (sub(1., 120, 44, .3), 0, .8), (etincelles(.6, np.sort(G(i).exponential(.12, 40)).clip(0, .5), i), 0, .35)), "cathedrale", .32), i, impact=True, gain=5)
def execution():
    for i in range(2):
        x = somme((clac(("ex", i)), .0, .8), (E(CHAIR[i], r=.6), 0, 1.), (os_(.5, 14, ("ex", i), (450, 2300)), .02, .8), (E("oeuf:machoire_claque_%d" % (i + 1), r=.8), 0, .5), (E(GEANT[i], r=.5), .0, 1.), (sub(1.8, 115, 30, .5), 0, 1.3), (E("mal:devore_%d" % (i + 1), .1, 1.3, r=.7), .14, .5), (E(ANV[i], r=.28), .0, .4), (Eg(GC[0], b=3, r=.8), .0, .6))
        ec("execution", salle(sature(x, 1.6), "crypte", .25, bas=130), i, impact=True, gain=8)
def os_brise():
    for i in range(3): x = somme((os_(.45, 9 + 3 * i, ("ob", i)), 0, 1.), (E(BRIS[i], b=.7, r=1.5), .004, .35), (E(CHAIR[i], r=1.1), 0, .35), (sub(.4, 150, 70, .08), 0, .4)); ec("os_brise", salle(x, "piece", .18), i, impact=True, gain=6)
def chair():
    for i in range(4): x = somme((E(CHAIR[i], r=.8 + .06 * i), 0, 1.), (E("mal:devore_%d" % (i % 3 + 1), .3 + .3 * i, .9 + .3 * i, r=.85), .02, .45), (sub(.5, 110, 50, .1), 0, .5), (F(bruit(.2, ("c", i)), 300, 2500) * dec(.2, .03), 0, .12)); ec("chair", x, i, impact=True, gain=5)
def saisir():
    for i in range(2): x = somme((E("mal:paille_%d" % (i + 1), r=.6), 0, .5), (E(CHAIR[i + 1], r=1.1), .03, .6), (E(CLAQ[i], r=.42), .03, .3), (sub(.6, 100, 52, .13), .03, .8), (E("mal:craquement_%d" % (1 + i), .2, .9, r=.8), .1, .3)); ec("saisir", salle(x, "piece", .12), i, impact=True, gain=5)
def esquive():
    for i in range(2): d = .5; a = C(d, (0, 0), (.1, 1), (.26, .35), (d, 0)); ec("esquive", somme((vent(d, C(d, (0, 300), (.13, 900 + 250 * i), (d, 260), exp=True), .8, a, ("es", i)), 0, 1.), (E("mal:paille_%d" % (3 - i), r=.75), .02, .28), (E(TERRE[i], r=.7), .05, .35), (sub(.35, 90, 55, .08), .12, .4)), i, gain=4)
# --- Foudre ---
def dechire(d, s, tau=.05):
    """Le claquement de tissu qui se déchire juste avant la foudre proche."""
    q = G(("de", s)); n = N(d); dens = np.linspace(.02, .5, n) ** 1.5; x = (q.random(n) < dens) * q.standard_normal(n); return F(x, 1200, 15000) * np.linspace(.15, 1, n) ** 2
def eclair():
    for i in range(5):
        c = dechire(.05 + .012 * i, i); k = len(c) / SR; b = F(bruit(.5, ("ecb", i)), 700, 16000) * dec(.5, .035) ; b2 = F(bruit(.9, ("ecc", i)), 150, 2500) * dec(.9, .11); tn = tonnerre(5., 14 + 10 * i, ("ec", i), haut=2200)
        x = somme((c / np.abs(c).max(), 0, .5), (np.sign(b) * np.abs(b) ** .6 , k, .55), (b2, k, .42), (np.tanh(6 * tn), k, .8), (np.tanh(2.5 * F(tn, None, 900)), k + .004, .8), (sub(1.6, 150, 32, .4), k, 1.1), (gresille(1.1, C(1.1, (0, 1), (.25, .5), (1.1, 0)), ("ec", i), 110), k, .4), (E(CLAQ[i % 3], r=.75), k, .6), (E(f"mal:tonnerre_{i % 2 + 1}", .7 + .3 * (i % 2), 6, r=.9 + .06 * i), k + .12, .4))
        ec("eclair", salle(sature(x, 1.8), "vallee", .3), i, impact=True, gain=9)
def eclair_loin():
    for i in range(3): tn = tonnerre(8., 420 + 260 * i, ("el", i)); x = somme((np.tanh(3 * tn), 0, .9), (F(dechire(.12, ("el", i)), None, 4000), 0, .12), (E(f"mal:tonnerre_{i % 2 + 1}", .8, r=.92 + .08 * i), .1, .55), (sub(1.5, 80, 34, .5), .02, .4)); ec("eclair_loin", salle(x, "vallee", .55), i, gain=6)
def tonnerre_proche():
    for i in range(3): tn = tonnerre(8., 70 + 40 * i, ("tp", i), haut=4200, branches=7); x = somme((np.tanh(4 * tn), 0, 1.), (F(np.tanh(5 * F(tn, None, 260)), None, 500), 0, .9), (sub(2.6, 95, 26, .9), .0, 1.1), (Eg(GC[0], b=7, r=.55), 0, .8), (E(f"mal:tonnerre_{i % 2 + 1}", .7 + .3 * (i % 2), r=.7), .05, .7)); ec("tonnerre_proche", salle(sature(x, 1.5), "vallee", .45), i, impact=True, gain=8)
def tonnerre_loin():
    for i in range(5): tn = tonnerre(11., 1500 + 700 * i, ("tl", i), haut=4500, branches=8, pas=9); x = somme((np.tanh(2 * tn), 0, .9), (E(f"mal:tonnerre_{i % 2 + 1}", r=.62 + .07 * i), .3 + .4 * i, .5), (F(bruit(9., ("tl", i)), 25, 120) * C(9., (0, 0), (2 + .5 * i, 1), (9, 0)), 0, .25)); ec("tonnerre_loin", salle(F(x, None, 700), "gouffre", .5), i, gain=5)
def arc():
    for i in range(5):
        d = .22 + .11 * i; q = G(("arc", i)); e = np.interp(T(d), np.linspace(0, d, 9), q.random(9) ** .8 * np.linspace(1, .3, 9)); e[-N(.04):] *= np.linspace(1, 0, N(.04)); x = somme((np.tanh(9 * u(gresille(d, .15 + e, ("arc", i), 118 + 9 * i, 1500))), 0, .8), (F(bruit(.05, ("a", i)), 2500, 15000) * dec(.05, .005), 0, .35), (modes(.12, [420 + 90 * i, 1130, 2250], [.02, .012, .008], [1, .7, .4], i), 0, .12)); ec("arc", salle(x, "seche", .15), i, impact=True, gain=5)
def arc_boucle():
    P, f = 4., .5; d = P + f; q = G("ab"); e = .35 + .65 * np.interp(T(d), np.arange(0, d + .1, .07), q.random(len(np.arange(0, d + .1, .07))) ** 1.5); ec("arc_boucle", boucle(np.tanh(5 * u(gresille(d, e, "ab", 100, 1400))) + .05 * F(bruit(d, "abh"), 3500, 12000) * e, f), loop=True, gain=6)
def orage_boucle():
    P, f = 24., 2.; d = P + f; q = G("or"); x = F(bruit(d, "or1"), 24, 110) * (.35 + .65 * lfo(d, (1, 2, 3, 5), "o1")) * .9; o = Z(d)
    for i in range(7): tn = tonnerre(8., 900 + 500 * (i % 4), ("ob", i)); mets(o, np.tanh(2.5 * tn), 1. + 2.6 * i + q.uniform(0, .8), .28 + .3 * q.random())
    x = corps_tel(x, .3) + o + vent(d, 260 + 160 * lfo(d, (1, 3, 4), "o2"), .7, .3 + .5 * lfo(d, (2, 3, 7), "o3"), "ow") * .35 + F(gresille(d, .5 * lfo(d, (3, 5, 8, 13), "o4") ** 3, "ob", 100, 500), 800) * .15; ec("orage_boucle", boucle(salle(x, "vallee", .4, queue=False), f), loop=True, gain=5)
def tornade_boucle():
    P, f = 8., 1.; d = P + f; t = T(d); rot = .5 + .5 * np.sin(PI2 * 2.5 * t); r2 = .5 + .5 * np.sin(PI2 * 1.25 * t + 1); x = vent(d, 160 + 130 * rot, .55, .7 + .3 * rot, "t1") * 1. + vent(d, 520 + 480 * r2, .45, .35 + .65 * r2, "t2") * .8 + vent(d, 1700 + 900 * rot, .4, .15 + .5 * rot, "t3") * .4 + corps_tel(F(bruit(d, "t4"), 26, 85), .4) * (.7 + .3 * rot) * .8
    o = grains(Z(d), S(GRAV) + S(BRIS[:2]), G("tg").uniform(0, d - .2, 170), "tg", (.4, 1.2), (.03, .12), (.1, .7)); e = gresille(d, .7 * rot ** 3, "tor", 105); ec("tornade_boucle", boucle(x + .5 * o + .16 * e, f), loop=True, gain=5)
def impact_sol():
    for i in range(3): x = somme((clac(("is", i), tau=.007, lo=300, hi=6000), 0, .8), (sub(2.4, 120, 27, .62), 0, 1.4), (Eg(GC[i], b=5, r=.6), 0, .9), (E(GEANT[i], r=.42), 0, .9), (pierre(85 + 12 * i, ("is", i), .6, .08), 0, .5), (eboulis(3., 150, ("is", i), .55, gros=9), .05, .75), (F(bruit(1.2, ("is", i)), 60, 900) * dec(1.2, .22), 0, .35), (tonnerre(3., 45, ("is", i)), .0, .35)); ec("impact_sol", salle(sature(x, 1.6), "vallee", .22, bas=120), i, impact=True, gain=8)
def onde():
    for i in range(3):
        d = 2.2; t = T(d); w = vent(d, C(d, (0, 2600), (.25, 700), (1.4, 150), (d, 80), exp=True), .8, C(d, (0, .2), (.05, 1), (.5, .45), (d, 0)), ("on", i)); h = osc(C(d, (0, 210 - 20 * i), (.3, 62), (d, 34), exp=True)) * C(d, (0, 1), (1.2, .3), (d, 0)); x = somme((w, 0, 1.), (corps_tel(h, .6), 0, .4), (fond(E(GONG[i], b=4, r=.5), .8), 0, .3), (gresille(1.4, C(1.4, (0, .9), (1.4, 0)), ("on", i)), 0, .3), (clac(("on", i)), 0, .5)); ec("onde", salle(x, "vallee", .3), i, impact=True, gain=6)
def explosion():
    for i in range(3):
        d = 3.; t = T(d); b = np.tanh(6 * F(bruit(d, ("xp", i)), 30, 1100 - 200 * i) * np.exp(-t / .28)); x = somme((clac(("xp", i), tau=.006, lo=400), 0, 1.), (b, 0, .8), (F(bruit(d, ("xq", i)), 1200, 9000) * np.exp(-t / .09), 0, .35), (F(bruit(d, ("xr", i)), 40, 260) * np.exp(-t / .8), 0, .8), (sub(2.4, 130, 26, .7), 0, 1.3), (tonnerre(3.5, 25, ("xp", i)), 0, .6), (eboulis(2.8, 110, ("xp", i), .7, gros=6), .15, .5), (E(GEANT[i], r=.45), 0, .6)); ec("explosion", salle(sature(x, 1.8), "vallee", .3), i, impact=True, gain=9)
def gravats():
    for i in range(4): x = eboulis(1.7 + .2 * i, 60 + 15 * i, ("gv", i), .35 + .05 * i, (.4, 1.1), 6, (110, 600)); ec("gravats", salle(x, "piece", .16), i, impact=True, gain=6)
def bois_casse():
    for i in range(3): r = G(("bc", i)); x = somme((E(BRIS[i], r=.7), 0, 1.), (E(BRIS[3 - i], r=.52), .02, .7), (E("mal:craquement_3", r=.8 + .1 * i), 0, .6), (E(CLAQ[i], r=.5), 0, .5), (sub(.8, 115, 45, .16), 0, .7), (E("mal:craquement_%d" % (1 + i % 2), .3, 2., r=.6), .12, .35), *[(E(BRIS[k % 4], .1, .4, r=r.uniform(.8, 1.4)), r.uniform(.15, .8), r.uniform(.1, .35)) for k in range(6)]); ec("bois_casse", salle(x, "bois", .2), i, impact=True, gain=7)
def pierre_casse():
    for i in range(3): x = somme((clac(("pc", i), tau=.006, lo=500), 0, .9), (pierre(170 + 40 * i, ("pc", i), .5, .05), 0, .8), (pierre(95 + 10 * i, ("pd", i), .5, .07), .01, .6), (E("oeuf:machoire_claque_%d" % (i + 1), r=.6), 0, .25), (sub(1., 105, 36, .22), 0, .9), (E(BRIS[i], r=.45), 0, .4), (eboulis(2.2, 130, ("pc", i), .4, gros=9), .02, .9)); ec("pierre_casse", salle(sature(x, 1.3), "temple", .14, bas=130), i, impact=True, gain=7)
def pilier_tombe():
    for i in range(2):
        gr = vite(E("mal:craquement_4", r=.38), 1.); gr = gr[:N(1.7)] * C(len(gr[:N(1.7)]) / SR + 1e-4, (0, .2), (1.6, 1))[:len(gr[:N(1.7)])]; x = somme((gr, 0, .5), (eboulis(1.6, 40, ("pt", i), .9, gros=3), 0, .35), (vent(1.6, C(1.6, (0, 90), (1.5, 380)), .7, C(1.6, (0, 0), (1.45, 1), (1.6, .1)), i), 0, .5)); z = 1.45
        for k, (dt, g) in enumerate(((0, 1.), (.34, .55), (.62, .3))): x = somme((x, 0, 1.), (sub(2.6, 100, 25, .6), z + dt, 1.5 * g), (Eg(GC[k], b=5, r=.5), z + dt, 1. * g), (E(GEANT[k], r=.38), z + dt, g), (pierre(70 + 15 * k, ("pt", i, k), .7, .1), z + dt, .7 * g), (eboulis(3.4, int(170 * g), ("pt2", i, k), .7, gros=12), z + dt, .9 * g))
        ec("pilier_tombe", salle(sature(x, 1.7), "temple", .22, bas=90), i, gain=7)
# --- Corps ---
def pas(nom, n, src, r, extra=None, tau=.09, g=.9, sg=.9):
    for i in range(n):
        q = G((nom, i)); a = E(src[i % len(src)], r=r * q.uniform(.93, 1.07)); b = E(src[(i + 2) % len(src)], r=r * .8); tal = somme((a, 0, 1.), (b, .055 + .03 * q.random(), .4), (sub(.5, q.uniform(82, 98), 44, tau, .7), 0, sg), (E(GEANT[3], r=q.uniform(.5, .6)), 0, .55), (E("mal:pas_lourd_%d" % (i % 4 + 1), r=.95), 0, .5), (E(FREIN[1], r=q.uniform(.9, 1.3)), .03 + .05 * q.random(), .025))
        ec(nom, salle(tal if extra is None else somme((tal, 0, 1.), *extra(i)), "seche", .1), i, impact=True, gain=5)
def pas_pierre(): pas("pas_pierre", 5, GRAV, .68, lambda i: [(pierre(150 + 20 * i, ("ps", i), .2, .02), 0, .3)])
def pas_boue(): pas("pas_boue", 5, CHAIR, .62, lambda i: [(E("mal:devore_%d" % (i % 3 + 1), .2 + .25 * i, .6 + .25 * i, r=.6), .05, .4), (E(TERRE[i], r=.55), 0, .4)], sg=.75)
def pas_neige():
    def ex(i): q = G(("pn", i)); d = .3; o = grains(Z(d), S(TERRE), np.sort(q.beta(1.5, 2, 70) * .22), ("pn", i), (.7, 1.5), (.008, .03), (.15, .7)); return [(o, 0, .9), (F(bruit(.28, ("pn", i)), 700, 4200) * C(.28, (0, 0), (.03, 1), (.14, .5), (.28, 0)), 0, .16)]
    pas("pas_neige", 5, TERRE, .6, ex, sg=.7)
def pas_eau(): pas("pas_eau", 4, ["mal:pas_eau_1", "mal:pas_eau_2", "mal:pas_eau_3", "mal:pas_eau_1"], .68, lambda i: [(E(EAU[i % 3], b=1.2, r=.75), .01, .5)], sg=.7)
def saut():
    for i in range(2): d = .8; ec("saut", salle(somme((sub(.7, 70, 120, .16), 0, 1.), (E(GRAV[i], r=.6), 0, .5), (vent(d, C(d, (0, 200), (.2, 1100), (d, 300), exp=True), .8, C(d, (0, .1), (.12, 1), (d, 0)), ("sa", i)), .02, .7), (eboulis(.7, 22, ("sa", i), .12, gros=1), .02, .4), (E(GEANT[3], r=.55), 0, .7)), "seche", .1), i, impact=True, gain=5)
def atterrit():
    for i in range(3): ec("atterrit", salle(somme((E(GRAV[i], r=.55), 0, .7), (E(GRAV[i + 2], r=.48), .05, .5), (sub(.9, 100, 38, .2), 0, 1.2), (E(GEANT[i], r=.5), 0, .8), (eboulis(1., 35, ("at", i), .18, gros=2), .02, .5), (E(FREIN[1], r=.8), .02, .05)), "piece", .13, bas=140), i, impact=True, gain=6)
def atterrit_lourd():
    for i in range(2): ec("atterrit_lourd", salle(sature(somme((clac(("al", i), lo=300, tau=.006), 0, .6), (sub(1.8, 112, 28, .5), 0, 1.4), (Eg(GC[i], b=4, r=.6), 0, .9), (E(GEANT[i], r=.42), 0, .9), (pierre(100, ("al", i), .5, .06), 0, .5), (eboulis(2.4, 110, ("al", i), .4, gros=7), .03, .75), (E(ANV[i], r=.35), .0, .14)), 1.5), "vallee", .16, bas=120), i, impact=True, gain=8)
def vol_boucle():
    P, f = 8., 1.; d = P + f; x = vent(d, 420 + 260 * lfo(d, (2, 3, 5), "v1"), .8, .6 + .4 * lfo(d, (3, 4, 7), "v2"), "vb") + .5 * vent(d, 1900 + 700 * lfo(d, (1, 4, 6), "v3"), .5, .3 + .7 * lfo(d, (2, 5, 9), "v4"), "vc") + .7 * corps_tel(F(bruit(d, "vd"), 30, 95), .4); fl = np.abs(np.sin(PI2 * 5.5 * T(d) + 2 * lfo(d, (2, 3), "v5"))) ** 6; x += .5 * vent(d, 700., .9, fl * (.3 + .7 * lfo(d, (1, 3), "v6")), "cape"); ec("vol_boucle", boucle(x, f), loop=True, gain=4)
def supersonique():
    tn = np.tanh(7 * F(tonnerre(4., 20, "sup", haut=900, branches=0), None, 5000)); m = N(.12); nw = np.concatenate([np.linspace(1, -1, m), np.zeros(N(.2))]); x = somme((vent(.35, C(.35, (0, 200), (.35, 3500), exp=True), .6, C(.35, (0, 0), (.33, 1), (.35, 0)), "su"), 0, .5), (F(nw, None, 4000), .33, 1.), (F(nw, None, 3000), .45, .9), (sub(2., 140, 28, .5), .33, 1.4), (tn, .33, .8), (Eg(GC[0], b=5, r=.6), .33, .8), (vent(2., C(2., (0, 3000), (2, 160), exp=True), .7, C(2., (0, 1), (2, 0)), "sv"), .4, .7)); ec("supersonique", salle(sature(x, 2.), "vallee", .4), gain=8)
TABLE = {k: v for k, v in list(globals().items()) if callable(v) and getattr(v, "__module__", "") == "__main__" and k in """marteau_lancer marteau_vol marteau_retour marteau_attrape marteau_coup marteau_pierre marteau_souffle poing parade parade_parfaite execution os_brise chair saisir esquive eclair eclair_loin tonnerre_proche tonnerre_loin arc arc_boucle orage_boucle tornade_boucle impact_sol onde explosion gravats bois_casse pierre_casse pilier_tombe pas_pierre pas_boue pas_neige pas_eau saut atterrit atterrit_lourd vol_boucle supersonique""".split()}
if __name__ == "__main__": lance(TABLE, sys.argv[1:])
