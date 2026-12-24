"""Gestes de Jörmungandr. Origine 5,5 m sous l'eau. Les 24 os suivent une courbe à longueur constante : quand le cou se détend, tout le corps glisse derrière lui."""
from humain import *
import pickle
d = pickle.load(open(TMP + "/serpent.pkl", "rb")); m, W, o = d["m"], d["W"], d["os"]; r = Rig(o, [], {}, [], {}, 16.); r.portant = False
BARBE = [dict(os=["barbe%s%d" % (c, i) for i in range(3)], raide=14, raide2=6, frein=3.5, gravite=22) for c in "ab"]
T0 = np.array([(-14, -3, -25), (-3, -1, -21), (4, -2, -17), (9.5, 3, -14), (12.5, 8.2, -9), (10.5, 3, -3.5), (5, -1.8, -1.5), (0, -1.2, -1.5)], float)
B0 = dict(n1x=-1.6, n1y=5., n1z=-1.5, n2x=-.6, n2y=10., n2z=-3., hx=0., hy=14., hz=2.5, ta=16., la=0., ro=0., mj=9., bo=1., ph=0.)
C = {}
def pose(q):
    g = q.get; H = np.array([g("hx"), g("hy"), g("hz")]); Gt = ry(g("la")) @ rx(g("ta")) @ rz(g("ro")); av = Gt @ np.array([0, 0, 1.]); T = T0.copy(); k = np.arange(len(T)); T[:, 1] += 1.1 * np.sin(g("ph") * TAU + k * 1.1) * (k > 1) * (k < 7); T[:, 0] += .7 * np.cos(g("ph") * TAU + k * .9) * (k < 7); T[3:6, 1] = -1 + (T[3:6, 1] + 1) * g("bo")
    c = lisse_courbe(np.r_[T, [[g("n1x"), g("n1y"), g("n1z")], [g("n2x"), g("n2y"), g("n2z")], H - av * 3.4, H]], 420); J = [H]; i = len(c) - 1
    for _ in range(24): # corde exacte de 2,5 m vers la queue
        D = np.linalg.norm(c[:i + 1] - J[-1], axis=1); k = np.nonzero(D >= 2.5)[0]
        if len(k) == 0: J.append(J[-1] + norm(c[0] - c[6]) * 2.5); i = 0; continue
        i = k[-1]; a, b = c[i], c[min(i + 1, len(c) - 1)]; da, db = D[i], np.linalg.norm(b - J[-1]); x = a + (b - a) * ((da - 2.5) / max(da - db, 1e-6) if da > db else 0); J.append(J[-1] + norm(x - J[-1]) * 2.5)
    J = np.array(J[::-1]); G, X = {}, {}; up = Gt @ np.array([0, 1., 0]); U = [None] * 24
    for k in range(23, -1, -1):
        e = norm(J[k + 1] - J[k]); up = up - e * (up @ e); w = .30 * (1 - abs(e[1])) ** 2; up = norm(norm(up) + w * (np.array([0, 1., 0]) - e * e[1])); up = norm(up - e * (up @ e)); U[k] = up; G["corps_%02d" % k] = np.stack([np.cross(up, e), up, e], 1); X["corps_%02d" % k] = J[k]
    X["tete"] = J[24]; G["tete"] = Gt; X["machoire"] = H + Gt @ (r.A["machoire"] - r.A["tete"]); G["machoire"] = Gt @ rx(g("mj"))
    for ch in "ab":
        p = "machoire"
        for i in range(3): n = "barbe%s%d" % (ch, i); G[n] = G["machoire"]; X[n] = X[p] + G[p] @ (r.A[n] - r.A[p]); p = n
    return G, X
TAU = 2 * math.pi
r.souffle = (("hx", .7, 1, 0.), ("hy", .5, 1, .3), ("la", 4., 1, .1), ("ro", 2.5, 1, .45), ("mj", 3., 2, .2), ("n2x", .5, 1, .85), ("ta", 2., 1, .6))
r.base = B0; r.retards = {"n1": .10, "n2": .05}
def clip(n, K, impacts=(), boucle=False, vie=0., tours=1, **k):
    F = r.cles(K, None, boucle, vie); N = len(F) - 1
    for i, q in enumerate(F): q["ph"] = tours * i / N if boucle else (i / IPS) * .16
    R = [pose(q) for q in F]; [r._ressort(c, R, F, boucle, np.zeros(3)) for c in BARBE]; C[n] = dict(R=R, boucle=boucle, impacts=list(impacts), pas=[], **k)
clip("idle", [(0, {}), (2., {"hx": 2.6, "la": -9, "ro": 6, "hy": 13.2, "n2x": 1.4}), (4., {"hx": .4, "la": 3, "hy": 14.6, "mj": 14}), (6., {"hx": -2.8, "la": 10, "ro": -7, "hy": 13.4, "n2x": -2.4}), (8., {"=": {}})], boucle=True, vie=1.)
clip("marche", [(0, {}), (1.2, {"hx": 3.4, "la": -14, "ro": 10, "hy": 12.4, "n2x": 2.8}), (2.4, {"hx": 0, "la": 0, "ro": 0}), (3.6, {"hx": -3.4, "la": 14, "ro": -10, "hy": 12.4, "n2x": -3.4}), (4.8, {"=": {}})], boucle=True, vie=.6, tours=2, vitesse=2.)
clip("course", [(0, {}), (.7, {"hx": 4.2, "la": -20, "ro": 14, "hy": 10.4, "hz": 6, "n2x": 3.8, "mj": 20}), (1.4, {"hx": 0, "la": 0, "ro": 0}), (2.1, {"hx": -4.2, "la": 20, "ro": -14, "hy": 10.4, "hz": 6, "n2x": -4.6}), (2.8, {"=": {}})], boucle=True, vie=.5, tours=2, vitesse=5.)
# morsure : tout le cou se replie en arrière, un temps mort, puis la détente
clip("attaque1", [(0, {}), (.55, {"hy": 16.5, "hz": -4., "ta": 8, "n2y": 12.5, "n2z": -7.5, "n1z": -4.5, "n1y": 6, "mj": 20, "ro": 8}), (.98, {"hy": 17.2, "hz": -5.4, "ta": 14, "n2z": -9., "mj": 44, "ro": 12}), (1.18, {"hy": 11., "hz": 12., "ta": 34, "n2y": 12.5, "n2z": 2., "n1z": 0, "mj": 56, "ro": 4}), (1.30, {"hy": 7.8, "hz": 20.5, "ta": 16, "n2y": 11., "n2z": 9., "n1y": 6.5, "n1z": 3., "mj": 48, "ro": 0}), (1.37, {"hy": 7.4, "hz": 21.2, "ta": 10, "mj": -2}), (1.55, {"ro": 22, "la": 12}), (1.75, {"ro": -20, "la": -12}), (1.95, {"ro": 10, "la": 5, "hz": 19}), (2.5, {"hy": 11.5, "hz": 9, "ta": 18, "n2y": 11.5, "n2z": 1., "ro": 0, "la": 0, "mj": 14}), (3.4, {"=": {}})], impacts=[1.33])
# la vague : elle se dresse, se jette de tout son long sur l'eau
clip("attaque2", [(0, {}), (.6, {"hy": 19, "hz": -1, "ta": -14, "n2y": 13.5, "n2z": -3.5, "mj": 22, "bo": 1.25}), (1.0, {"hy": 20.2, "hz": -2, "ta": -22, "mj": 34, "bo": 1.35}), (1.30, {"hy": 6.4, "hz": 17.5, "ta": 38, "n2y": 8.5, "n2z": 7.5, "n1y": 5., "n1z": 1.5, "mj": 26, "bo": .5}), (1.42, {"hy": 4.6, "hz": 18.5, "ta": 22, "n2y": 6.}), (1.75, {"hy": 5.4, "ta": 6, "bo": 1.2}), (2.3, {"hy": 9, "hz": 11, "ta": 8, "n2y": 10, "n2z": 2, "mj": 12}), (3.4, {"=": {}})], impacts=[1.34])
# le venin : la gorge se gonfle, elle crache en balayant
clip("attaque3", [(0, {}), (.55, {"hy": 15.6, "hz": -3, "ta": 30, "n2z": -6.5, "mj": 2, "n2y": 11.5}), (.95, {"hy": 16.4, "hz": -4, "ta": 36, "mj": 6, "n2z": -7.5}), (1.14, {"hy": 13., "hz": 9, "ta": 6, "mj": 52, "n2y": 11.5, "n2z": -.5}), (1.35, {"la": 13, "mj": 48}), (1.75, {"la": -15, "mj": 54, "hx": -.8}), (2.1, {"la": 6, "mj": 40}), (2.4, {"mj": 16, "la": 0}), (3.3, {"=": {}})], impacts=[1.14])
# elle plonge tête la première, puis ressort
clip("attaque4", [(0, {}), (.45, {"hy": 18.5, "hz": 0, "ta": -20, "n2y": 13, "mj": 24}), (.78, {"hy": 17.5, "hz": 6, "ta": 34, "n2y": 14.5, "n2z": .5, "mj": 12}), (1.08, {"hy": 6.5, "hz": 11.5, "ta": 78, "n2y": 13., "n2z": 5.5, "n1y": 6.5, "n1z": 1}), (1.45, {"hy": -8, "hz": 11, "ta": 88, "n2y": 5, "n2z": 9, "n1y": 4.5, "n1z": 4, "bo": .8}), (2.0, {"hy": -10, "hz": 4, "ta": 40, "n2y": -5, "n2z": 0, "n1y": -3, "n1z": -1, "bo": .2, "mj": 6}), (2.9, {"hy": -6, "ta": -62, "hz": 2, "n2y": -5, "n2z": -2}), (3.4, {"hy": 13, "ta": -58, "hz": 1.5, "n2y": 8.5, "n1y": 4, "mj": 44, "bo": .8}), (3.75, {"hy": 17, "ta": -16, "hz": 1.5, "n2y": 12, "mj": 36}), (4.8, {"=": {}})], impacts=[1.08])
clip("touche", [(0, {}), (.12, {"hx": 3.4, "hz": -1.5, "la": -24, "ro": 22, "mj": 40, "n2x": 1.6}), (.40, {"hx": 1.8, "la": -10, "ro": 8, "mj": 22}), (1.2, {"=": {}})])
clip("rage", [(0, {}), (.6, {"hy": 10.5, "hz": 1, "ta": 44, "n2y": 10.5, "n2z": -4, "mj": 0, "bo": .8}), (.95, {"hy": 10., "ta": 50}), (1.25, {"hy": 19.5, "hz": 1.5, "ta": -44, "n2y": 13, "n2z": -2.5, "mj": 58, "bo": 1.35})] + [(1.25 + .11 * i, {"ro": 7 * (-1) ** i, "mj": 58 - 8 * (i % 2), "la": 4 * (-1) ** (i // 2)}) for i in range(1, 14)] + [(2.95, {"ro": 0, "la": 0, "mj": 24, "ta": -8, "hy": 17}), (4.0, {"=": {}})], impacts=[1.25])
# la mort : raidie vers le ciel, elle bascule sur le flanc et s'enfonce
clip("mort", [(0, {}), (.35, {"hx": 3, "la": -20, "ro": 20, "mj": 46}), (1.0, {"hy": 20, "hx": 0, "hz": -1, "ta": -58, "n2y": 13.5, "mj": 60, "ro": -10, "la": 0, "bo": 1.3}), (1.9, {"hy": 20.6, "ta": -66, "ro": 6}), (2.3, {"hy": 19.4, "hx": 2, "ta": -30, "ro": 24, "mj": 40}), (3.0, {"hy": 6.6, "hx": 7.5, "hz": 12.5, "ta": 14, "la": 24, "ro": 76, "n2x": 4, "n2y": 8.6, "n2z": 5, "n1y": 5, "mj": 30, "bo": .8}), (3.2, {"hy": 7.4, "ro": 82}), (3.6, {"hy": 6.3, "ro": 86, "mj": 36}), (6.5, {"hy": 4.6, "ro": 92, "ta": 20, "n2y": 5., "n1y": 2.6, "bo": .35, "mj": 42})], impacts=[3.0])
clip("apparait", [(0, {"hy": -12, "hz": 3, "ta": -60, "n2y": -9, "n2z": 0, "n1y": -6, "n1z": -1, "bo": .0, "mj": 4}), (.55, {"hy": -5, "ta": -64}), (1.0, {"hy": 15, "ta": -62, "hz": 1.5, "n2y": 9, "n2z": -1.5, "n1y": 4, "mj": 34, "bo": .6}), (1.45, {"hy": 20.4, "ta": -40, "hz": 0, "n2y": 13, "n2z": -3}), (2.1, {"hy": 18.6, "ta": 24, "hz": 3, "mj": 8, "bo": 1.}), (2.6, {"hy": 17, "ta": 26, "hz": 1}), (2.95, {"hy": 14.5, "hz": 8, "ta": 4, "n2y": 12, "n2z": -.5, "mj": 58})] + [(2.95 + .12 * i, {"ro": 6 * (-1) ** i, "mj": 58 - 7 * (i % 2)}) for i in range(1, 11)] + [(4.4, {"ro": 0, "mj": 26}), (5.6, {"=": {}})], impacts=[2.95])
ecrire_glb("serpent", m, W, r, C, dict(taille=16.0, cadre=1.2, corps=60.0, eau=5.5), dict(tete="tete", dos="corps_20", gueule="machoire"))
