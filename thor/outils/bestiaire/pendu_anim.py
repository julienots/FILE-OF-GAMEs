"""Gestes du pendu : un pendule. Tout part de la corde ; les membres traînent, la nuque est rompue. À la mort, la corde lâche."""
from humain import *
import pickle
d = pickle.load(open(TMP + "/pendu.pkl", "rb")); m, W, o, KN, LC = d["m"], d["W"], d["os"], d["KN"], d["LC"]; H = 2.2; mb = []; A = {n: v[1] for n, v in o.items()}
for s in "gd":
    dd = norm(o["main_" + s][2] - o["main_" + s][1]); pa = d["paumes"][s]; pa = norm(pa - dd * (pa @ dd)); cx = np.cross(dd, pa); mb.append(dict(type="bras", n="b" + s, os=[x + "_" + s for x in ("clav", "bras", "avant", "main", "doigtsa", "doigtsb", "pouce")], paume=pa, sol=.05, bout=2.1, doigts={"doigtsa_" + s: (cx, 60.), "doigtsb_" + s: (cx, 80.), "pouce_" + s: (norm(np.cross(pa, dd) * -.6 + cx * .4), 30.)}))
P = dict(PARTAGE); P["nuq.x"] = {"cou.x": .6, "tete.x": .4}; P["nuq.y"] = {"cou.y": .4, "tete.y": .6}; P["nuq.z"] = {"cou.z": .55, "tete.z": .45}
for s in "gd": P["p" + s] = {"pied_%s.x" % s: .8, "orteil_%s.x" % s: .3}
def plancher(q, G, X): q = q.copy(); q[1] = max(q[1], .02); return q
r = Rig(o, mb, P, [dict(os=["pan%s%d" % (k, i) for i in range(2)], raide=26, raide2=10, frein=4, gravite=7, col=plancher) for k in "agd"], {"cuisse": .10, "tibia": .16, "pg": .20, "pd": .20, "nuq": .06, "bg": .05, "bd": .05}, H); r.portant = False
YA = 2.75 # ancrage au-dessus du noeud
B0 = {"y": .20, "bassin.x": 2, "dos.x": 3, "cou.x": 4, "nuq.x": 24, "nuq.z": 44, "nuq.y": 14, "bg.bf": 5, "bg.ba": 8, "bg.bc": 9, "bg.bd": .35, "bd.bf": 2, "bd.ba": 9, "bd.bc": 13, "bd.bd": .42, "cuisse_g.x": -4, "tibia_g.x": 10, "cuisse_d.x": 2, "tibia_d.x": 14, "pg": 42, "pd": 46}
r.base = B0; C = {}
r.souffle = (("px", 1.4, 1, 0.), ("pz", 1.8, 1, .25), ("nuq.z", 2., 1, .4), ("bg.bf", 2.5, 1, .2), ("bd.bf", 2.5, 1, .35), ("vr", 3., 1, .1))
def penduler(F):
    def fin(i, G, X):
        q = F[i].get; la = q("la", 0.); c = np.array([0, YA + .8, 0]); R = rx(q("px", 0.)) @ rz(q("pz", 0.)) @ ry(q("vr", 0.))
        for n in list(G): G[n] = R @ G[n]; X[n] = c + R @ (X[n] - c)
        k = X["corde0"]; haut = c + [0, 1.4, 0]; e = norm(haut - k); p = k # la corde reste tendue vers l'ancrage, ou tombe quand elle lâche
        for j in range(5):
            f_ = norm(np.array([math.sin(j * 1.7 + 1) * .9, -.25, math.cos(j * 1.7 + 1) * .9])); dj = norm(e * (1 - la) + f_ * la + 1e-6); y = p[1] + dj[1] * LC / 5
            if y < .03 and la > 0: dj = norm(np.array([dj[0], 0, dj[2]]) + 1e-6); dj = norm(dj + [0, (.03 - p[1]) / (LC / 5), 0])
            n = "corde%d" % j; G[n] = entre(np.array([0, 1., 0]), dj); X[n] = p; p = p + dj * LC / 5
    return fin
def clip(n, K, impacts=(), pas=(), boucle=False, vie=0., **k): F = r.cles(K, None, boucle, vie); C[n] = dict(R=r.animer(F, boucle, fin=penduler(F)), boucle=boucle, impacts=list(impacts), pas=list(pas), **k)
def b(s, bf, ba, bc, bd=.3, **k): return {"b%s.%s" % (s, x): v for x, v in dict(bf=bf, ba=ba, bc=bc, bd=bd, **k).items()}
def jam(cg, tg, cd, td): return {"cuisse_g.x": cg, "tibia_g.x": tg, "cuisse_d.x": cd, "tibia_d.x": td}
clip("idle", [(0, {}), (1.2, {"vr": 14, "pz": 1.5}), (2.4, {"vr": 5, "bd.bd": .1}), (2.55, {"nuq.y": -16, "bd.bd": .7, "cuisse_d.x": -14}), (2.75, {"nuq.y": 12, "bd.bd": .3, "cuisse_d.x": 4}), (3.8, {"vr": -14, "pz": -1.5}), (5.0, {"=": {}})], boucle=True, vie=1.)
clip("marche", [(0, {"=": dict(B0, **{"px": 7, "bassin.x": 5, "nuq.x": 10, **jam(8, 16, 12, 22), **b("g", 22, 10, 14), **b("d", 10, 12, 20)})}), (.8, {"pz": 5, "vr": 9, "px": 9, **b("g", 30, 12, 12), **jam(14, 20, 6, 16)}), (1.6, {"pz": 0, "vr": 0, "px": 6}), (2.4, {"pz": -5, "vr": -9, "px": 9, **b("d", 26, 12, 16), **jam(6, 14, 16, 26)}), (3.2, {"=": dict(B0, **{"px": 7, "bassin.x": 5, "nuq.x": 10, **jam(8, 16, 12, 22), **b("g", 22, 10, 14), **b("d", 10, 12, 20)})})], boucle=True, vie=.6, vitesse=1.7)
K0 = dict(B0, **{"px": 24, "bassin.x": 10, "dos.x": 8, "nuq.x": -6, "nuq.z": 36, **jam(16, 24, 24, 34), **b("g", 82, 8, 16, .1), **b("d", 74, 10, 24, .15)})
clip("course", [(0, {"=": K0}), (.3, {"pz": 5, "vr": 7, **b("g", 90, 6, 10, .0), **jam(26, 32, 14, 24)}), (.6, {"pz": 0, "vr": 0, "px": 27}), (.9, {"pz": -5, "vr": -7, **b("d", 86, 6, 12, .0), **jam(14, 22, 28, 38)}), (1.2, {"=": K0})], boucle=True, vie=.5, vitesse=6.6)
# il part en arrière comme une balançoire, puis revient, une main ouverte
clip("attaque1", [(0, {}), (.40, {"px": 30, "vr": -26, "dos.y": -18, "bassin.x": 8, **b("d", 116, 46, 70, .0), **b("g", 40, 20, 30, .1), **jam(26, 40, 32, 50), "nuq.x": 6}), (.52, {"px": 33, **b("d", 124, 50, 76, .0)}), (.68, {"px": -24, "vr": 22, "dos.y": 24, "dos.x": 16, "nuq.x": 16, **b("d", 74, 2, 4, .1), **b("g", 10, 26, 30), **jam(-28, 8, -14, 10)}), (.80, {"px": -30, "vr": 40, **b("d", 52, -24, 16, .5)}), (1.05, {"px": -8, "vr": 24, **jam(-6, 12, 0, 16)}), (1.35, {"px": 6, "vr": 4}), (1.7, {"=": {}})], impacts=[.68])
# il enserre : les deux bras se referment, il étrangle
clip("attaque2", [(0, {}), (.45, {"px": 26, "dos.x": -12, "nuq.x": -10, **b("g", 78, 74, 20, .0), **b("d", 82, 78, 24, .0), **jam(20, 30, 28, 44)}), (.60, {"px": 29}), (.80, {"px": -16, "dos.x": 18, "nuq.x": 26, "nuq.z": 20, **b("g", 82, 2, 26, .35), **b("d", 88, 0, 30, .35), **jam(-50, 70, -42, 66)}), (.90, {**b("g", 84, -14, 44, .95), **b("d", 90, -16, 48, .95)}), (1.05, {"nuq.z": -20, "px": -13}), (1.18, {"nuq.z": 24}), (1.31, {"nuq.z": -12}), (1.5, {"nuq.z": 30, "px": -4, **b("g", 60, 14, 34, .5), **b("d", 60, 16, 38, .5), **jam(-14, 26, -8, 24)}), (2.0, {"=": {}})], impacts=[.82])
clip("touche", [(0, {}), (.09, {"px": 20, "vr": -30, "nuq.x": -16, "nuq.z": -20, **b("g", 60, 40, 30, .0), **b("d", 40, 46, 20, .0), **jam(-20, 30, -8, 26)}), (.30, {"px": 10, "vr": 24, "nuq.z": 50}), (.55, {"px": -6, "vr": -10}), (.85, {"=": {}})])
clip("rage", [(0, {}), (.35, {"nuq.z": 10, "nuq.x": 40, **b("g", 40, 4, 120, .9), **b("d", 40, 4, 120, .9), **jam(-60, 90, -52, 84), "y": .34}), (.60, {"y": .38}), (.80, {"nuq.x": -34, "nuq.z": 0, "nuq.y": 0, "dos.x": -26, **b("g", 40, 78, 14, .0), **b("d", 40, 80, 14, .0), **jam(12, 14, 20, 22), "y": .26})] + [(.80 + .08 * i, {"nuq.z": 24 * (-1) ** i, "vr": 9 * (-1) ** i, "px": 4 * (-1) ** (i // 2)}) for i in range(1, 13)] + [(1.95, {"vr": 0, "px": 0}), (2.5, {"=": {}})], impacts=[.80])
YB = A["bassin"][1]
clip("mort", [(0, {}), (.12, {"px": 14, "nuq.x": -20, **b("g", 50, 50, 20, .0), **b("d", 60, 40, 20, .0)}), (.42, {"y": .24, "px": -4, "nuq.x": -28, **jam(-30, 40, -20, 34)}), (.50, {"la": .35, "y": .20}), (.72, {"la": .75, "y": -.34, "px": 0, **jam(-62, 104, -54, 98), "pg": 14, "pd": 16, "dos.x": 20, "nuq.x": 34, **b("g", 24, 40, 30, .1), **b("d", 30, 36, 30, .1)}), (.86, {"y": -.42, "bassin.x": 14, "dos.x": 30}), (1.20, {"y": .16 - YB, "z": .30, "bassin.x": 82, "dos.x": 4, "nuq.x": 0, "nuq.z": 46, "la": 1., **jam(2, 12, 10, 26), "pg": 50, "pd": 52, **b("g", 120, 34, 30, .2), **b("d", 34, 40, 60, .3)}), (1.30, {"y": .19 - YB}), (1.42, {"y": .155 - YB}), (2.6, {"bg.bd": .7, "bd.bd": .75, "nuq.z": 54})], impacts=[.74, 1.2])
# il tombe des branches ; la corde le retient d'un coup sec
clip("apparait", [(0, {"=": dict(B0, **{"y": 3.6, **b("g", 150, 20, 20, .0), **b("d", 146, 24, 24, .0), **jam(-6, 10, 4, 14), "nuq.x": -30, "nuq.z": 10})}), (.12, {"y": 3.3}), (.46, {"y": .0, "nuq.x": -36}), (.54, {"y": -.03, "nuq.x": 52, "nuq.z": 50, **b("g", 30, 60, 20, .0), **b("d", 24, 64, 20, .0), **jam(-34, 50, -22, 44)}), (.74, {"y": .36, **b("g", 6, 20, 14), **b("d", 4, 22, 14)}), (.94, {"y": .14, "vr": 30, **jam(-4, 10, 2, 14)}), (1.12, {"y": .24, "vr": 20}), (1.6, {"y": .20, "vr": -20, "nuq.x": 30}), (2.0, {"nuq.z": 10, "nuq.x": -6}), (2.4, {"vr": 0}), (2.8, {"=": {}})], impacts=[.5])
ecrire_glb("pendu", m, W, r, C, dict(taille=2.2, cadre=1.7, flotte=True), dict(main_d="main_d", main_g="main_g", tete="tete", dos="dos3"))
