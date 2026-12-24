"""Gestes de Níðhöggr : il rampe, ventre au sol, tiré par les coudes ; la tête chasse, la queue balaie."""
from humain import *
import pickle
d = pickle.load(open(TMP + "/nidhogg.pkl", "rb")); m, W, o, vb = d["m"], d["W"], d["os"], d["vb"]; A = {n: v[1] for n, v in o.items()}; mb = []; TAU = 2 * math.pi
for s, sg in (("g", 1), ("d", -1)):
    dd = norm(o["main_" + s][2] - o["main_" + s][1]); pa = np.array([0, -1., 0]); pa = norm(pa - dd * (pa @ dd)); cx = np.cross(dd, pa); mb.append(dict(type="bras", n="b" + s, os=[x + "_" + s for x in ("clav", "bras", "avant", "main", "doigts")], paume=pa, sol=.42, bout=2.3, n0=norm(np.cross(A["avant_" + s] - A["bras_" + s], A["main_" + s] - A["avant_" + s])), doigts={"doigts_" + s: (cx, 70.)}))
    a, t = A["pied_" + s], A["orteil_" + s]; mb.append(dict(type="ik", n="j" + s, os=[x + "_" + s for x in ("cuisse", "tibia", "pied", "orteil")], orteil=True, pole=(.70 * sg, .75, .45), talon=(a[0], 0, a[2] - .15), pointe=(t[0], 0, t[2] + .15), vrille=False))
P = {"dos.x": {"dos1.x": .35, "dos2.x": .35, "dos3.x": .3}, "dos.y": {"dos1.y": .35, "dos2.y": .35, "dos3.y": .3}, "dos.z": {"dos1.z": .35, "dos2.z": .35, "dos3.z": .3}, "nuq.x": {"cou0.x": .35, "cou1.x": .30, "cou2.x": .15, "tete.x": .20}, "nuq.y": {"cou0.y": .3, "cou1.y": .3, "cou2.y": .2, "tete.y": .2}, "nuq.z": {"cou1.z": .2, "cou2.z": .3, "tete.z": .5}, "gu": {"machoire.x": 1.}, "ail": {"aile0_g.z": 1., "aile0_d.z": -1., "aile1_g.z": .6, "aile1_d.z": -.6}, "qy": {"queue%d.y" % i: x for i, x in enumerate((.25, .25, .2, .15, .15))}, "qx": {"queue%d.x" % i: x for i, x in enumerate((.3, .3, .2, .1, .1))}}
def sol(q, G, X): q = q.copy(); q[1] = max(q[1], .30); return q
r = Rig(o, mb, P, [dict(os=["queue%d" % i for i in range(5)], raide=70, raide2=26, frein=6, gravite=4, col=sol)], {"nuq": .06, "gu": .02, "ail": .06}, 4.5); r.portant = False; Y0 = -vb + .10
r.souffle = (("dos.x", 1.2, 2, 0.), ("nuq.y", 2.5, 1, .3), ("nuq.x", 1.6, 2, .15), ("gu", 2.2, 2, .1), ("ail", 3., 2, .4), ("y", .05, 2, .55), ("qy", 6., 1, .2))
def main(s, x, y, z, **k): n = "b" + s; sg = 1 if s == "g" else -1; return {n + ".ik": 1., n + ".x": x * sg, n + ".y": y, n + ".z": z, **{n + "." + a: b for a, b in k.items()}}
B0 = {"y": Y0, "cou0.x": -30, "cou1.x": -16, "cou2.x": 22, "tete.x": 22, "gu": -6, "bg.ba": 104, "bd.ba": 104, "bg.bc": 80, "bd.bc": 80, "bg.bd": .15, "bd.bd": .15, **main("g", 2.0, .42, 3.7), **main("d", 2.05, .42, 3.1), "jg.z": -.2, "jd.z": .25, "jg.x": .1, "jd.x": -.1}
r.base = B0; C = {}
def tourne(F):
    def fin(i, G, X):
        a = F[i].get("tour", 0.)
        if abs(a) < 1e-6: return
        R = ry(a)
        for n in list(G): G[n] = R @ G[n]; X[n] = R @ X[n]
    return fin
def ajoute(n, F, impacts=(), pas=(), boucle=False, **k): C[n] = dict(R=r.animer(F, boucle, fin=tourne(F)), boucle=boucle, impacts=list(impacts), pas=list(pas), **k)
def clip(n, K, impacts=(), pas=(), boucle=False, vie=0., **k): ajoute(n, r.cles(K, None, boucle, vie), impacts, pas, boucle, **k)
clip("idle", [(0, {}), (1.2, {"nuq.y": 16, "nuq.z": 9, "gu": 2}), (1.9, {"nuq.y": 19, "nuq.x": 9, "gu": -10}), (2.9, {"nuq.y": -8, "nuq.x": 12, "nuq.z": -8, "ail": 6}), (3.1, {"ail": -5}), (3.3, {"ail": 7}), (4.0, {"nuq.y": -18, "nuq.x": -4, "gu": 9, "ail": 0}), (5.4, {"=": {}})], boucle=True, vie=1.)
def allure(D, L, app, haut, ph, q0, ond, vz):
    N = int(round(D * IPS)); F = []; v = L / (app * D); PA = sorted((p % 1) * D for p in ph.values())
    for i in range(N + 1):
        u = i / N; a = TAU * u; b = dict(B0); b.update(q0)
        for n, p in ph.items():
            x = (u - p) % 1.; sg = 1 if n[1] == "g" else -1
            if x < app: z = L / 2 - L * x / app; y = 0.
            else: e = (x - app) / (1 - app); z = -L / 2 + L * e * e * (3 - 2 * e); y = haut * math.sin(math.pi * e) ** .8
            if n[0] == "a": b.update(main(n[1], 2.0 + .35 * y / haut, .42 + y, 3.45 + z)); b["b" + n[1] + ".bd"] = .1 + .5 * y / haut
            else: b["j" + n[1] + ".z"] = z * .92; b["j" + n[1] + ".y"] = y * .6; b["j" + n[1] + ".x"] = sg * (.1 + .3 * y / haut); b["j" + n[1] + ".p"] = 24 * y / haut
        b["bassin.y"] = ond * math.sin(a); b["dos.y"] = -1.7 * ond * math.sin(a + .2); b["nuq.y"] = 1.1 * ond * math.sin(a + .1); b["bassin.z"] = .45 * ond * math.cos(a); b["dos.z"] = -.7 * ond * math.cos(a); b["y"] = b["y"] + .09 * math.cos(2 * a + .6) + .05; b["nuq.x"] = b.get("nuq.x", 0) + 5 * math.cos(2 * a); b["qy"] = -2.6 * ond * math.sin(a - .8); b["ail"] = b.get("ail", 0) + 5 * math.sin(2 * a); b["gu"] = b["gu"] + 4 * math.sin(2 * a + 1); F.append(b)
    return F, v, PA
F, v, PA = allure(1.5, 2.3, .60, .55, dict(jd=0., ad=.24, jg=.5, ag=.74), {}, 9, 0); ajoute("marche", F, pas=PA, boucle=True, vitesse=v)
F, v, PA = allure(.80, 2.9, .42, .75, dict(jd=0., ag=.08, jg=.5, ad=.58), {"cou0.x": -16, "cou1.x": -8, "cou2.x": 12, "tete.x": 10, "gu": 14, "ail": -14}, 13, 0); ajoute("course", F, pas=PA, boucle=True, vitesse=v)
# il claque : le cou se replie, puis part comme un piège
clip("attaque1", [(0, {}), (.55, {"z": -.9, "y": Y0 + .15, "cou0.x": -74, "cou1.x": -40, "cou2.x": 58, "tete.x": 44, "gu": 14, "ail": 20}), (.80, {"z": -1.1, "cou0.x": -80, "gu": 30, "nuq.z": 10}), (.98, {"z": .7, "y": Y0 + .1, "cou0.x": 0, "cou1.x": 4, "cou2.x": 4, "tete.x": -8, "gu": 36, "nuq.z": 0, "ail": -18}), (1.05, {"z": 1.0, "cou0.x": 6, "cou1.x": 8, "gu": -14}), (1.22, {"nuq.z": 34, "nuq.y": 12}), (1.40, {"nuq.z": -36, "nuq.y": -14}), (1.58, {"nuq.z": 20, "nuq.y": 6}), (1.8, {"nuq.z": 0, "nuq.y": 0, "z": .5}), (2.6, {"=": {}})], impacts=[1.03])
# coup de queue : tour complet sur lui-même
clip("attaque2", [(0, {}), (.70, {"tour": 34, "y": Y0 + .1, "qy": -46, "qx": 6, "nuq.y": 24, "dos.y": 16, "ail": 14, "gu": 6}), (.88, {"tour": 38, "qy": -54}), (1.12, {"tour": -120, "y": Y0 + .55, "qy": 40, "dos.y": -14, "nuq.y": -26, "ail": 34, "gu": 20}), (1.36, {"tour": -270, "qy": 52, "y": Y0 + .45}), (1.62, {"tour": -356, "y": Y0 + .08, "qy": 24, "ail": 4}), (1.85, {"tour": -360, "qy": 34, "dos.y": 0, "nuq.y": 0, "gu": 0}), (2.8, {"tour": -360, "=": {"tour": -360.}})], impacts=[1.16], pas=[1.62])
# souffle : la gorge se charge, puis il balaie
clip("attaque3", [(0, {}), (.6, {"y": Y0 + .3, "z": -.5, "dos.x": -8, "cou0.x": -62, "cou1.x": -30, "cou2.x": 34, "tete.x": 48, "gu": -14, "ail": 24}), (.95, {"cou0.x": -68, "gu": -12, "ail": 32}), (1.12, {"dos.x": 2, "cou0.x": -26, "cou1.x": -10, "cou2.x": 14, "tete.x": 16, "gu": 34, "z": .3, "ail": -10}), (1.4, {"nuq.y": 20}), (1.9, {"nuq.y": -24, "gu": 38}), (2.35, {"nuq.y": 12, "gu": 32}), (2.6, {"nuq.y": 0, "gu": 6}), (3.4, {"=": {}})], impacts=[1.12])
# charge : il se ramasse, puis se rue à plat ventre
ch = [(0, {}), (.6, {"z": -.8, "y": Y0 + .05, "cou0.x": -8, "cou1.x": 0, "cou2.x": 6, "tete.x": 4, "gu": 8, "ail": 34, **main("g", 1.9, .42, 2.6), **main("d", 1.95, .42, 2.3)}), (.88, {"z": -1.05, "gu": 18})]
for i in range(6): s, q = ("g", "d") if i % 2 == 0 else ("d", "g"); ch.append((1.05 + .20 * i, {"z": .5, "y": Y0 + (.34 if i % 2 else .12), "dos.y": 12 * (-1) ** i, "bassin.y": -8 * (-1) ** i, "nuq.y": -10 * (-1) ** i, "qy": 26 * (-1) ** i, "gu": 32, "ail": -26, **main(s, 1.9, .42, 4.5), **main(q, 2.3, .9, 2.4), "j%s.z" % s: -.9, "j%s.z" % q: .9, "j%s.y" % q: .4, "j%s.y" % s: 0.}))
clip("attaque4", ch + [(2.3, {"y": Y0 + .1, "z": .2, "gu": -10, "nuq.y": 0, "dos.y": 0, "bassin.y": 0, "jg.y": 0, "jd.y": 0}), (3.1, {"=": {}})], impacts=[1.05], pas=[1.05, 1.25, 1.45, 1.65, 1.85, 2.05])
clip("touche", [(0, {}), (.12, {"z": -.5, "nuq.x": -26, "nuq.z": -28, "nuq.y": 18, "dos.y": 8, "gu": 28, "ail": 26}), (.40, {"nuq.z": 10, "nuq.y": 4, "gu": 8}), (1.0, {"=": {}})])
clip("rage", [(0, {}), (.55, {"y": Y0 - .02, "cou0.x": 10, "cou1.x": 6, "tete.x": 10, "nuq.x": 8, "gu": -14, "ail": -18}), (.85, {"nuq.x": 12}), (1.15, {"y": Y0 + 1.1, "z": -.5, "bassin.x": -16, "dos.x": -26, "nuq.x": 0, "cou0.x": -46, "cou1.x": -22, "cou2.x": 10, "tete.x": 4, "gu": 38, "ail": 52, "qx": -14, **main("g", 2.3, 1.9, 3.6, bd=.0), **main("d", 2.4, 1.7, 3.3, bd=.0)})] + [(1.15 + .11 * i, {"nuq.z": 9 * (-1) ** i, "gu": 38 - 7 * (i % 2), "ail": 52 - 12 * (i % 2)}) for i in range(1, 13)] + [(2.75, {"nuq.z": 0, "gu": 20, "ail": 30}), (3.05, {"=": {"gu": 10, "y": Y0 - .02}}), (3.9, {"=": {}})], impacts=[1.15, 3.05])
clip("mort", [(0, {}), (.3, {"nuq.x": -34, "nuq.z": 24, "gu": 38, "ail": 40, "y": Y0 + .4}), (.9, {"nuq.z": -26, "nuq.y": 20, "bassin.z": -10, "dos.z": -8}), (1.4, {"nuq.x": -40, "nuq.y": -10, "nuq.z": 10, "y": Y0 + .6, "gu": 40}), (2.0, {"y": Y0 + .05, "bassin.z": 22, "dos.z": 26, "nuq.x": 34, "nuq.z": 18, "gu": 18, "ail": -20, **main("g", 2.7, .42, 3.4, bd=.5), **main("d", 1.0, .42, 4.2, bd=.6), "jg.x": .5}), (2.35, {"cou0.x": 14, "cou1.x": 12, "cou2.x": 6, "tete.x": 2, "nuq.x": 16, "nuq.z": 44, "gu": 26}), (2.5, {"nuq.x": 11}), (2.7, {"nuq.x": 15}), (4.4, {"nuq.z": 58, "gu": 32, "ail": -34, "bg.bd": .9, "bd.bd": .9, "y": Y0 - .06})], impacts=[2.1, 2.38])
clip("apparait", [(0, {"y": Y0 - .05, "cou0.x": 12, "cou1.x": 8, "cou2.x": 10, "tete.x": 4, "nuq.y": 78, "dos.y": 30, "gu": -14, "ail": -34, "qy": 60, **main("g", 1.5, .42, 2.9, bd=.8), **main("d", 1.4, .42, 3.0, bd=.8)}), (.8, {}), (1.1, {"ail": -14}), (1.25, {"ail": -30}), (1.9, {"nuq.y": 40, "nuq.z": 24, "dos.y": 14, "qy": 20}), (2.4, {**main("g", 2.2, .42, 3.8, bd=.1)}), (2.9, {**main("d", 2.2, .42, 3.4, bd=.1), "nuq.y": 0, "nuq.z": 0, "dos.y": 0, "cou0.x": -30, "cou1.x": -16, "cou2.x": 22, "tete.x": 22, "gu": 4}), (3.3, {"nuq.x": -20, "y": Y0 + .5, "gu": 38, "ail": 48})] + [(3.3 + .12 * i, {"nuq.z": 7 * (-1) ** i, "gu": 38 - 7 * (i % 2)}) for i in range(1, 9)] + [(4.5, {"nuq.z": 0, "gu": 12}), (5.3, {"=": {}})], impacts=[3.3], pas=[2.4, 2.9])
ecrire_glb("nidhogg", m, W, r, C, dict(taille=4.5, cadre=1.6, longueur=14.0), dict(main_d="main_d", main_g="main_g", tete="tete", dos="dos2", gueule="machoire", queue="queue4"))
