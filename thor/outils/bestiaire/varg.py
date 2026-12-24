"""4. VARG : loup galeux et affamé. Modèle « loup » du développeur, amaigri, écorché sur un flanc, oreille arrachée, gueule de charogne."""
from humain import *
import pickle
S = 2048; NOM = "loup"; full = source(NOM); mid = moyen(NOM); K = 1.5 / .478 / full.V[:, 1].max() * .5218; ks = K; full.V *= .5218 / full.V[:, 1].max(); mid.V *= .5218 / mid.V[:, 1].max()
G_ = np.array([1., 1., 1.]); FL = np.array([-.075, .350, .015])
def cotes(p):
    """Côtes : bandes inclinées sur les flancs."""
    a = np.abs(p[:, 0]); q = (p[:, 2] + .30 * (p[:, 1] - .35)) / .0245; z = sm(-.085, -.05, p[:, 2]) * sm(.155, .12, p[:, 2]) * sm(.255, .28, p[:, 1]) * sm(.435, .405, p[:, 1]) * sm(.030, .045, a); r = np.cos(q * 2 * np.pi); return z, np.sign(r) * np.abs(r) ** .6
def plaie(p): return sm(1.05, .70, np.linalg.norm((p - FL) / [.09, .046, .066], axis=1) + (fbm(p, 24, 5, 5) - .5) * 1.9) * (p[:, 0] < -.02)
def gale(p): return sm(.53, .60, fbm(p, 9, 4, 21) + .10 * sm(.36, .28, p[:, 1]) + .07 * sm(.40, .47, p[:, 2]) - .05 * sm(.44, .47, p[:, 1]))
def sculpte(m):
    p = m.V.copy(); N = m.normales(); x, y, z = p.T; a = np.abs(x); V = p.copy(); tronc = sm(.215, .24, y) * sm(-.27, -.22, z) * sm(.26, .20, z)
    V[:, 1] += .052 * np.exp(-((z + .055) / .075) ** 2) * sm(.36, .245, y) * sm(.115, .095, a) * sm(.215, .235, y) # ventre avalé
    V[:, 0] -= x * (.24 * np.exp(-((z + .115) / .055) ** 2) * sm(.42, .36, y) * sm(.24, .29, y) + .06 * tronc) # creux du flanc
    zr, r = cotes(p); pl = plaie(p); D = zr * (.0042 * r - .0035) * (1 - pl) + pl * zr * (.0050 * r - .0075) - pl * .002
    for sg in (1, -1): # membres décharnés : amincis entre les articulations
        for c0, c1, f in (((.060, .235, .150), (.060, .10, .165), .16), ((.085, .235, -.19), (.085, .16, -.30), .16), ((.078, .13, -.31), (.110, .05, -.29), .14)):
            c0, c1 = np.array(c0) * [sg, 1, 1], np.array(c1) * [sg, 1, 1]; t, d = seg(p, c0, c1); k = np.sin(np.pi * np.clip(t, 0, 1)) ** .7 * sm(.05, .03, d) * f; V -= (p - c0 - t[:, None] * (c1 - c0)) * k[:, None]
    ver = np.exp(-(x / .012) ** 2) * sm(.41, .44, y) * sm(-.27, -.22, z) * sm(.12, .02, z); D += ver * .009 * (.35 + .65 * np.cos(z / .030 * 2 * np.pi))
    ha = np.exp(-(np.linalg.norm((p - [0, .425, -.235]) * [1, 1, 1] - np.stack([np.sign(x) * .052, 0 * x, 0 * x], 1), axis=1) / .022) ** 2); D += ha * .008 # hanches saillantes
    orb = np.exp(-(np.linalg.norm(np.stack([a, y, z], 1) - [.031, .425, .437], axis=1) / .013) ** 2); D -= orb * .0025; D += -.004 * np.exp(-(np.linalg.norm((np.stack([a, y, z], 1) - [.040, .385, .425]) / [1, 1.2, 1.4], axis=1) / .02) ** 2) # joues creuses
    m.V = V + N * D[:, None]; return m
def oreille(P): return np.where((P[:, 1] > .47) & (P[:, 0] > .02), (P - [.080, .496, .39]) @ norm(np.array([.55, 1., .15])) + (fbm(P, 90, 3, 6) - .5) * .02, -1.)
def finir(m): U = m.U; m = sculpte(m); m.V = m.V * K; return m
yeux = [np.array([s * .031, .425, .440]) for s in (1, -1)]
sm_ = sculpte(mid.copie()); cp = couper(sm_, oreille); cp = boucher(cp, lambda V: V[:, 1] > .45); hs = sculpte(full)
L_ = [((0, .39, .42), .085, 1.75), ((0, .33, .45), .05, 1.25)] + [((s * .063, .018, .235), .05, 1.35) for s in (1, -1)] + [((s * .115, .018, -.25), .05, 1.35) for s in (1, -1)]; bas = decimer_l(cp, 8300, L_)
# mèches collées : échine, encolure, queue
rng = np.random.default_rng(7); Nb = cp.normales(); L = []; pris = []; cand = np.nonzero(((cp.V[:, 1] > .44) & (cp.V[:, 2] > -.28) & (cp.V[:, 2] < .33) & (Nb[:, 1] > .5)) | ((cp.V[:, 2] < -.32) & (rng.random(len(cp.V)) < .3)) | ((cp.V[:, 2] > .22) & (cp.V[:, 2] < .36) & (cp.V[:, 1] < .33) & (Nb[:, 1] < -.1)))[0]
for i in rng.permutation(cand):
    if len(L) >= 74: break
    p = cp.V[i]
    if pris and np.min(np.linalg.norm(np.array(pris) - p, axis=1)) < .021: continue
    pris.append(p); n = Nb[i]; lo = rng.uniform(.042, .078) * (1.25 if p[1] < .33 and p[2] > 0 else 1); d = norm(n * .22 + [0, -.30 if p[1] < .33 else -.02, -.9] + rng.normal(size=3) * .22); r = rng.uniform(.0042, .0072); L.append(meche([p - n * .004 - d * .010, p + d * lo * .5 + n * .0015, p + norm(d + [0, -.12, 0]) * lo - n * .003], [r * .8, r, 0], .38, 3, n))
mech = unir(L)
for m_ in (bas, hs, mech): m_.V = m_.V * K
P = [("corps", bas, None), ("meches", mech, None)]; print({n: len(b) for n, b, _ in P}, sum(len(b) for _, b, _ in P))
def gros(V): k = np.exp(-(np.linalg.norm(V / K - [0, .385, .43], axis=1) / .085) ** 4); return V + (V - np.array([0, .385, .43]) * K) * (k * .75)[:, None]
t = assembler(P, S, gros, .02, .5); C_ = cuire(Mail(bas.V, bas.T, t.m.U[:len(bas.T)]), S, hs, {k: TMP + "/%s_%s.png" % (NOM, k) for k in ("col", "nor", "orm")}, ("nor", "col", "orm"), .03); nr = t.prendre(C_["nor"]); k = np.abs(nr).sum(1) > .05; t.nor[k & (t.piece == 0)] = nr[k & (t.piece == 0)] * 2 - 1; src = lin(t.prendre(C_["col"]))
pp = t.P; p = pp / K; n = t.N; c1 = t.est("corps"); me = t.est("meches"); x, y, z = p.T; lum = src @ np.array([.3, .59, .11], np.float32); sat = (src.max(1) - src.min(1)) / np.maximum(src.max(1), 1e-3); b1, b2, b3 = fbm(p, 7, 4, 1), fbm(p, 26, 4, 2), fbm(p, 110, 3, 3)
# pelage : gris de cendre sale, trempé, presque noir sur l'échine
bou = c1 * sm(.37, .40, z) * (y < .37) * sm(.30, .55, sat) * (src[:, 0] > src[:, 2] * 1.35); base = np.clip(lum / .30, .05, 1.9)
t.pose(np.ones_like(x), "4b4641", .78); t.al *= (.25 + .85 * base * c1 + .45 * me)[:, None]; t.pose(sm(.40, .47, y + (b1 - .5) * .10) * sm(.40, .30, z) * .75, "121112", .6); t.pose(sm(.5, .7, b1) * .55, "28221d", .5); t.pose(sm(.24, .05, y) * .5, "191512", .55); t.pose(me * .55, "2e2b27", .85); ff = fbm(p * [1, 1, .18], 190, 3, 8); t.al *= (.65 + .7 * ff)[:, None]; t.h += (ff - .5) * .004
# gale : peau nue, rosâtre et grise, croûtes
ga = c1 * gale(p) * sm(.455, .435, z + .05 * (y > .41)) * (1 - bou); ga = np.maximum(ga, c1 * sm(.41, .45, z) * sm(.35, .37, y) * .5); t.pose(ga * .92, "4d413d", .45); t.pose(ga * sm(.4, .65, b2) * .7, "2f2a29", .5); t.pose(ga * sm(.60, .70, fbm(p, 60, 4, 12)) * .9, "2a0e0b", .3, h=.0015); t.pose(ga * craquelures(p, 40, .08, 13, .6) * .6, "1d0f0e", .4, h=-.0012); t.h += ga * (fbm(p, 75, 4, 14) - .5) * .004; t.pose(ga * (cellules(p, 95, 5)[0] < .16) * .7, "8a6a55", .35, h=.0014)
# flanc ouvert : côtes à nu
pl = c1 * plaie(p); zr, r = cotes(p); t.pose(sm(.02, .45, pl), "3a0b0a", .18, h=-.002); t.pose(sm(.4, .8, pl) * sm(.1, -.5, r), "100304", .15, h=-.004); os_ = sm(.40, .85, pl) * sm(.35, .8, r) * sm(.30, .48, b2 + .08 - .5 * (fbm(p, 45, 3, 41) - .5)); t.pose(os_, "5e4f3d", .42, h=.003); t.pose(os_ * sm(.45, .7, b3) * .8, "2c1a12", .35); t.pose(os_ * sm(.8, 1., r) * .35, "8a7a5e", .4); t.pose(sm(.02, .2, pl) * sm(.45, .25, pl), "170405", .25)
# tête : museau écorché, babines retroussées, naseau noir
mu = c1 * sm(.425, .455, z) * sm(.33, .345, y); t.pose(mu * sm(.45, .62, b2 + .1) * .8, "33201d", .32); t.pose(c1 * np.exp(-(np.linalg.norm((p - [0, .362, .485]) / [1.3, .9, 1], axis=1) / .016) ** 4), "070606", .18); lev = c1 * sm(.018, .006, np.abs(y - (.327 + .28 * (z - .40)))) * sm(.36, .39, z) * (1 - bou) * (lum < .25)
t.pose(bou, "3b0d0d", .16); t.pose(bou * sm(.10, .03, lum), "0b0203", .2); de = c1 * sm(.37, .39, z) * (y < .337 - .15 * (z - .41)) * (y > .275) * sm(.28, .42, lum) * sm(.45, .25, sat) * (np.abs(x) < .036); t.pose(de, "a8926a", .22); t.pose(de * sm(.45, .7, b3) * .6, "4a2c14", .3); t.pose(lev * .5, "16090a", .2)
bv = c1 * sm(.40, .44, z) * sm(.34, .29, y) * sm(.45, .65, fbm(p * [1, .3, 1], 60, 3, 15)); t.pose(bv * .7, "2b0606", .14)
Xa = np.stack([np.abs(x), y, z], 1); jau = c1 * sm(.35, .6, sat) * (src[:, 0] > src[:, 2] * 3.) * (np.linalg.norm(Xa - [.031, .425, .437], axis=1) < .03); oc = np.average(Xa, axis=0, weights=jau + 1e-9); print("oeil", oc.round(4), jau.sum()); do = np.linalg.norm(Xa - oc, axis=1)
t.pose(c1 * sm(.021, .010, do) * .9, "0a0607", .3); ey = c1 * np.maximum(jau, sm(.0085, .0065, do)) * sm(.012, .009, do); t.pose(ey, "b9c2bd", .06); t.pose(ey * sm(.0022, .0012, do) * .6, "5f6a68", .06); t.yeux = ey * (.85 - .4 * sm(.003, .001, do)); t.pose(c1 * sm(.012, .009, do) * (1 - ey) * .8, "2c0a0a", .2)
gr = c1 * sm(.022, .012, y) * sm(.45, .25, lum) * ((z > .245) | ((z < -.215) & (z > -.26))); t.pose(gr * .9, "0b0a09", .3)
t.pose(sm(.65, .25, t.ao) * .8, "060505", .7); t.pose(sm(.10, .0, y) * .55, "100d0a", .4); cv = np.clip(t.courbure(2), -1, 1); t.pose(sm(.2, .7, cv) * .20 * (1 - pl), "6b625a"); t.pose(sm(.2, .7, -cv) * .4, "070606"); t.ru = np.clip(np.maximum(t.ru, me * .74) - .16 * (1 - me) * sm(.5, .7, fbm(p, 6, 3, 25)), .06, .95)
t.fiss = np.clip(c1 * craquelures(p, 14, .05, 31, .5) * sm(.45, .6, b1) + pl * .6, 0, 1); t.runes = np.zeros_like(x); t.al *= .95; t.ecrire("varg", None, None, 1024, 512)
# --- squelette
o = Os(); J = lambda *q: np.array(q, float) * K; V = bas.V
o("bassin", "", J(0, .405, -.20), J(0, .41, -.27)); o("dos1", "bassin", J(0, .405, -.18), J(0, .405, -.08)); o("dos2", "dos1", J(0, .405, -.08), J(0, .40, .03)); o("dos3", "dos2", J(0, .40, .03), J(0, .39, .20)); o("cou1", "dos3", J(0, .395, .21), J(0, .405, .29)); o("cou", "cou1", J(0, .405, .29), J(0, .415, .365)); o("tete", "cou", J(0, .415, .365), J(0, .39, .47)); o("machoire", "tete", J(0, .345, .375), J(0, .295, .445)); o.miroir("oreille_g", "tete", J(.062, .462, .372), J(.085, .515, .392))
for i, (a, b) in enumerate(zip([(.418, -.275), (.365, -.335), (.295, -.385), (.225, -.435)], [(.365, -.335), (.295, -.385), (.225, -.435), (.155, -.485)])): o("queue%d" % i, "queue%d" % (i - 1) if i else "bassin", J(0, *a), J(0, *b))
def ce(q, d, r): return centrer(V, J(*q), d, r * K)
ge, ho, pb = ce((.088, .245, -.170), (0, .8, -.6), .055), ce((.080, .150, -.312), (.1, -.7, .3), .035), ce((.108, .035, -.285), (.1, -.9, .3), .035); co, ca, pa = ce((.062, .235, .150), (0, 1, 0), .045), ce((.058, .088, .163), (0, 1, 0), .03), ce((.060, .038, .193), (0, .9, -.4), .035)
o.miroir("cuisse_g", "bassin", J(.055, .372, -.225), ge); o.miroir("tibia_g", "cuisse_g", ge, ho); o.miroir("canon_g", "tibia_g", ho, pb); o.miroir("pied_g", "canon_g", pb, np.array([pb[0] * 1.03, .012 * K, -.222 * K]))
o.miroir("omo_g", "dos3", J(.040, .425, .115), J(.058, .305, .205)); o.miroir("bras_g", "omo_g", J(.058, .305, .205), co); o.miroir("avant_g", "bras_g", co, ca); o.miroir("canona_g", "avant_g", ca, pa); o.miroir("patte_g", "canona_g", pa, np.array([pa[0] * 1.03, .012 * K, .258 * K]))
print("articulations", {k: (o[k][1] / K).round(3).tolist() for k in ("cuisse_g", "tibia_g", "canon_g", "pied_g", "bras_g", "avant_g", "canona_g", "patte_g")})
q = V / K; tet = q[:, 2] > .33; I = {}
for s, sg in (("g", 1), ("d", -1)):
    au = q[:, 0] * sg < -.004
    for x_ in ("cuisse", "tibia", "canon", "pied", "omo", "bras", "avant", "canona", "patte"): I[x_ + "_" + s] = au | (q[:, 2] > .30)
    I["oreille_" + s] = ~((q[:, 1] > .455) & (q[:, 0] * sg > .035) & (q[:, 2] > .33))
    for x_ in ("cuisse", "tibia"): I[x_ + "_" + s] = I[x_ + "_" + s] | (q[:, 2] > -.08)
for s, sg in (("g", 1), ("d", -1)):
    ven = (q[:, 1] > .205) & (q[:, 2] < .105); I["avant_" + s] = I["avant_" + s] | (q[:, 1] > .268) | ven; I["canona_" + s] = I["canona_" + s] | (q[:, 1] > .2); I["patte_" + s] = I["patte_" + s] | (q[:, 1] > .1); I["bras_" + s] = I["bras_" + s] | (q[:, 2] < .10) | (np.abs(q[:, 0]) < .030) | (q[:, 1] > .40)
gul = q[:, 1] - (.327 + .28 * (q[:, 2] - .40)); I["machoire"] = (q[:, 2] < .368) | (gul > .004); I["tete"] = (q[:, 2] > .400) & (gul < -.012)
for i in range(4): I["queue%d" % i] = q[:, 2] > -.24
W1 = poids(bas, o, .0085 * K, I, 4.5, .018 * K, 5); W = np.zeros((len(t.m.V), len(o))); W[:len(V)] = W1; i0 = len(V); W[i0:] = transport(t.m.V[i0:], V, W1, 3) if len(t.m.V) - i0 == len(mech.V) else 0
# chaque mèche suit le point où elle est plantée
kk = 7
for i in range(i0, len(W), kk): W[i:i + kk] = W[i:i + 3].mean(0)
print("mèche", len(L[0].V)); pickle.dump(dict(m=t.m, W=W, os=o, K=K), open(TMP + "/varg.pkl", "wb"))
