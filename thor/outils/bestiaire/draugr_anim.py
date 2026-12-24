"""Gestes du draugr : cadavre lourd, articulations cassées, à-coups. La jambe droite traîne."""
from humain import *
import pickle
d = pickle.load(open(TMP + "/draugr.pkl", "rb")); m, W, o, mb = d["m"], d["W"], d["os"], d["mb"]; H = 1.95
def recul(P, G, X): # la jupe reste hors des cuisses
    return P
def hors_cuisses(q, G, X):
    for s in "gd":
        a, b = X["cuisse_" + s], X["tibia_" + s]; u, dd = seg(q, a, b); r = .092 - .02 * u; c = a + (b - a) * u
        if dd < r: q = c + (q - c) * (r / max(dd, 1e-6))
    return q
def hors_buste(q, G, X):
    for a, b, r in ((X["dos2"], X["cou"], .135), (X["cou"], X["tete"], .075)):
        u, dd = seg(q, a, b); c = a + (b - a) * u
        if dd < r: q = c + (q - c) * (r / max(dd, 1e-6))
    return q
R = [dict(os=[k + "0", k + "1"], raide=70, raide2=24, frein=6, gravite=6., vent=.9, col=hors_cuisses) for k in ("jav", "jar", "jgg", "jdd")] + [dict(os=[k + "0", k + "1", k + "2"], raide=26, raide2=8, frein=5, gravite=9., vent=.5, col=hors_buste) for k in ("chg", "chd", "chr")]
r = Rig(o, mb, PARTAGE, R, {"bras": .0, "nuq": .06, "bd.bw": .05, "bg.bw": .06, "bg.bd": .04, "machoire": .05, "bg.bc": .03}, H); r.souffle = SOUFFLE
# posture : bassin de travers, épaule droite tirée par la hache, tête pendante
B0 = {"y": -.045, "bassin.x": 6, "bassin.z": -3, "bassin.y": -8, "dos.x": 20, "dos.z": 5, "dos.y": 4, "nuq.x": -6, "nuq.z": 11, "nuq.y": 5, "machoire.x": 9, "bd.bf": 6, "bd.ba": 13, "bd.bc": 20, "bd.ep": -7, "bd.epf": 6, "bd.bd": 1.12, "bd.bp": 10, "bg.bf": 24, "bg.ba": 9, "bg.bc": 46, "bg.bw": 26, "bg.ep": 4, "bg.epf": 14, "bg.bd": .42, "bg.bp": 25, "jg.z": .10, "jg.x": .02, "jg.l": 9, "jd.z": -.10, "jd.x": -.03, "jd.l": -24, "jd.k": -6}
r.base = B0; C = {}
def clip(n, K, impacts=(), pas=(), boucle=False, D=None, vie=0., **k):
    F = r.cles(K, D, boucle, vie); C[n] = dict(R=r.animer(F, boucle), boucle=boucle, impacts=list(impacts), pas=list(pas), **k)
# attente : pantin tenu par un fil, spasme de la tête
clip("idle", [(0, {}), (.9, {"dos.x": 22, "nuq.z": 14, "bassin.z": -4, "x": .012, "bg.bc": 50}), (1.55, {"nuq.z": 13, "nuq.x": -4}), (1.68, {"nuq.z": -4, "nuq.y": -14, "nuq.x": -12, "machoire.x": 15, "bg.bd": .8}), (1.80, {"nuq.z": 3, "nuq.y": -8, "bg.bd": .35}), (2.6, {"nuq.z": 6, "nuq.y": -10, "machoire.x": 8, "x": -.012, "dos.x": 19}), (3.6, {"=": {}})], boucle=True, vie=1.)
def marche(D, L, app, haut, traine, q0, bal, incl):
    F, v, P = pas_bipede(D, L, app, haut, .46, -12, 34, traine=(0, traine), larg=.02); n = len(F) - 1
    for i, f in enumerate(F):
        u = 2 * math.pi * i / n; b = dict(B0); b.update(q0); jl = {k: b.get(k, 0) for k in ("jg.l", "jd.l", "jg.x", "jd.x", "jd.k")}
        for k, a in f.items(): b[k] = a + (jl.get(k, 0) if k in jl else 0)
        # boiterie : chute brutale sur la jambe morte, rattrapage lent
        ch = math.exp(-((((i / n) - .60) % 1 + .5) % 1 - .5) ** 2 / .006); b["y"] = -.055 - .040 * ch + .014 * math.cos(2 * u); b["x"] = .030 * math.sin(u) + .018 * ch * -1; b["bassin.z"] = -3 + 6 * math.sin(u + .3) - 5 * ch; b["bassin.y"] = -8 + 9 * math.cos(u); b["dos.y"] = 4 - 15 * math.cos(u - .25); b["dos.x"] = incl + 5 * ch + 2 * math.sin(2 * u); b["dos.z"] = 5 - 7 * math.sin(u + .1) + 6 * ch; b["nuq.x"] = b.get("nuq.x", 0) + 6 * ch * 1 - 3 * math.sin(2 * u - .6); b["nuq.z"] = 11 + 8 * math.sin(u - .5) - 9 * ch; b["nuq.y"] = 5 - 6 * math.sin(u - .3)
        b["bg.bf"] += bal * math.cos(u - .5); b["bg.bc"] += bal * .6 * math.cos(u - 1.1); b["bd.bf"] += -bal * .35 * math.cos(u - .4); b["bd.bc"] += 5 * math.cos(u - 1); b["machoire.x"] = 10 + 7 * ch; F[i] = b
    return F, v, P
for n, a in (("marche", (1.36, .62, .60, .10, .85, {}, 14, 20)), ("course", (.70, .98, .40, .20, .25, {"bassin.x": 14, "nuq.x": -26, "bg.bf": 62, "bg.bc": 40, "bg.bd": .25, "bg.ba": 14, "bd.bf": -14, "bd.bc": 58, "bd.ba": 24, "machoire.x": 22, "y": -.09}, 20, 26))):
    F, v, P = marche(*a); C[n] = dict(R=r.animer(F, True, (0, 0, -v * 2.2)), boucle=True, impacts=[], pas=P, vitesse=v)
# taille descendante en diagonale : lève trop haut, bascule, s'effondre sur son arme
clip("attaque1", [(0, {}), (.22, {"dos.y": -14, "bassin.y": -14, "bd.bf": 60, "bd.ba": 40, "bd.bc": 70, "nuq.y": 14}), (.62, {"y": -.02, "z": -.05, "bassin.x": -4, "bassin.y": -26, "dos.x": -12, "dos.y": -30, "dos.z": -8, "bd.bf": 168, "bd.ba": 26, "bd.bc": 78, "bd.bw": -22, "bd.ep": 16, "bg.bf": 58, "bg.ba": 26, "bg.bc": 50, "nuq.x": -16, "nuq.y": 30, "machoire.x": 26, "jg.p": 0}), (.72, {"dos.y": -33, "bd.bf": 172}), (.86, {"y": -.13, "z": .13, "bassin.x": 16, "bassin.y": 14, "dos.x": 34, "dos.y": 26, "dos.z": 10, "bd.bf": 62, "bd.ba": 2, "bd.bc": 22, "bd.bw": 24, "bd.ep": -4, "bd.epf": 24, "jg.z": .40, "jg.y": .0, "jd.p": 26, "nuq.x": -20, "nuq.y": -10, "bg.bf": -20, "bg.bc": 60}), (.98, {"y": -.17, "dos.x": 44, "dos.y": 38, "bd.bf": 26, "bd.ba": -14, "bd.bw": 12, "machoire.x": 14}), (1.22, {"y": -.16, "dos.x": 42, "dos.y": 36, "nuq.x": -8, "bg.bf": 6}), (1.75, {"=": {}})], impacts=[.86], pas=[.84])
# revers horizontal, tout le corps part avec le fer
clip("attaque2", [(0, {}), (.52, {"y": -.09, "bassin.y": 30, "dos.y": 46, "dos.x": 16, "dos.z": 8, "bd.bf": 72, "bd.ba": -34, "bd.bc": 74, "bd.bv": 40, "bd.bp": -40, "bd.bw": -20, "bg.bf": 40, "bg.ba": 40, "bg.bc": 30, "nuq.y": -40, "machoire.x": 20, "jd.p": 20}), (.62, {"bassin.y": 33, "dos.y": 50}), (.78, {"y": -.12, "z": .06, "bassin.y": -16, "dos.y": -26, "dos.x": 22, "dos.z": -8, "bd.bf": 78, "bd.ba": 52, "bd.bc": 14, "bd.bv": 20, "bd.bw": 10, "nuq.y": 14, "bg.bf": 10, "bg.ba": 30}), (.92, {"bassin.y": -34, "dos.y": -46, "dos.z": -14, "bd.bf": 46, "bd.ba": 84, "bd.bc": 18, "nuq.y": 30, "jg.p": 0}), (1.15, {"bassin.y": -30, "dos.y": -40, "dos.x": 28, "bd.bf": 20, "bd.ba": 50, "y": -.14}), (1.65, {"=": {}})], impacts=[.76], pas=[.7])
clip("touche", [(0, {}), (.07, {"dos.x": -10, "dos.y": 22, "dos.z": -12, "nuq.x": 24, "nuq.z": -22, "z": -.06, "bg.bf": 50, "bg.ba": 40, "bg.bc": 20, "bd.ba": 34, "machoire.x": 28, "y": -.06, "bassin.y": 6}), (.20, {"dos.x": 6, "dos.y": 12, "nuq.x": -20, "nuq.z": 4, "z": -.09, "jd.z": -.22}), (.55, {"=": {}})])
# mort : les genoux lâchent, le buste tombe, il s'écrase face contre terre
clip("mort", [(0, {}), (.12, {"dos.x": -14, "nuq.x": 20, "machoire.x": 32, "bg.bf": 40, "bg.ba": 40}), (.42, {"y": -.26, "bassin.x": 4, "dos.x": 2, "dos.z": 10, "nuq.x": -24, "bd.bf": 30, "bd.bc": 40, "jg.p": 24, "jd.p": 30, "jg.z": .0, "jd.z": -.16}), (.78, {"y": -.54, "z": .02, "bassin.x": 6, "dos.x": 12, "dos.z": -6, "nuq.x": 26, "jg.p": 62, "jd.p": 64, "jg.z": -.16, "jd.z": -.24, "bg.bf": 10, "bg.ba": 24, "bg.bc": 24, "bd.bf": 8, "bd.ba": 30, "bd.bc": 24}), (.98, {"y": -.55, "bassin.x": 14, "dos.x": 24, "nuq.x": 20}), (1.34, {"y": -.845, "z": .36, "bassin.x": 84, "bassin.y": 0, "bassin.z": 0, "dos.x": 6, "dos.y": 4, "dos.z": 2, "nuq.x": -8, "nuq.y": 40, "nuq.z": 0, "jg.p": 148, "jd.p": 152, "jg.z": -.89, "jd.z": -.83, "jg.y": .035, "jd.y": .035, "jg.k": 75, "jd.k": -80, "jg.l": 14, "jd.l": -20, "bg.bf": 120, "bg.ba": 44, "bg.bc": 60, "bd.bf": 96, "bd.ba": 62, "bd.bc": 34, "bg.bw": 0}), (1.42, {"y": -.825, "dos.x": 2, "nuq.x": -14}), (1.55, {"y": -.85, "dos.x": 6, "nuq.x": -6, "machoire.x": 18}), (2.4, {})], impacts=[1.34])
# apparition : sort de terre, main d'abord
clip("apparait", [(0, {"=": {"y": -1.75, "bassin.x": 0, "dos.x": 10, "bg.bf": 172, "bg.bc": 12, "bg.ba": 4, "bg.bd": 0., "bd.bf": -14, "bd.bc": 4, "nuq.x": 20, "jg.y": -1.75, "jd.y": -1.75, "jg.p": 40, "jd.p": 40, "jg.z": .02, "jd.z": -.02}}), (.45, {"y": -1.42, "jg.y": -1.42, "jd.y": -1.42, "bg.bd": .1}), (.62, {"bg.bd": .95, "bg.bw": 40}), (1.05, {"y": -1.05, "jg.y": -1.05, "jd.y": -1.05, "bg.bf": 110, "bg.bc": 70, "bg.bd": .4, "dos.x": 34, "nuq.x": -20, "machoire.x": 26}), (1.30, {"nuq.z": -16}), (1.85, {"y": -.55, "z": .02, "jg.y": -.30, "jd.y": -.50, "bg.bf": 60, "bg.bc": 60, "bassin.x": 24, "dos.x": 44, "nuq.x": -36, "bd.bf": 24, "bd.bc": 20}), (2.35, {"y": -.36, "jg.y": 0, "jg.z": .22, "jg.p": 0, "jd.y": -.12, "jd.p": 50, "jd.z": -.24}), (2.75, {"y": -.20, "jd.y": 0, "jd.p": 20, "dos.x": 40, "nuq.x": -26}), (3.1, {"nuq.z": 20, "nuq.x": -10}), (3.6, {"=": {}})], impacts=[.62, 2.35])
clip("rage", [(0, {}), (.45, {"y": -.16, "dos.x": 46, "nuq.x": 22, "bg.bf": 50, "bg.bc": 80, "bd.bf": 40, "bd.bc": 70, "bd.ba": 20, "bg.bd": 1., "bassin.x": 14}), (.60, {"dos.x": 48}), (.85, {"y": .0, "bassin.x": -6, "dos.x": -26, "nuq.x": -34, "nuq.z": 0, "nuq.y": 0, "machoire.x": 40, "bg.bf": 10, "bg.ba": 62, "bg.bc": 36, "bg.bd": .1, "bd.bf": 0, "bd.ba": 66, "bd.bc": 28, "bg.ep": 10, "bd.ep": 8, "bg.bw": -20})] + [(.85 + .11 * i, {"nuq.y": 7 * (-1) ** i, "nuq.x": -34 + 3 * (i % 2), "dos.x": -26 + 2.5 * (i % 2), "machoire.x": 40 - 6 * (i % 2)}) for i in range(1, 9)] + [(2.3, {"=": {}})], impacts=[.85])
f = dict(taille=1.95); ecrire_glb("draugr", m, W, r, C, f, dict(main_d="main_d", main_g="main_g", tete="tete", dos="dos3"))
