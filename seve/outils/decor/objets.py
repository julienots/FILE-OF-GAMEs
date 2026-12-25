"""Objets de carte : champignons-ressorts, terriers, départs en solo. Cherche les meilleures places libres dans le champ
de distance, vérifie tout, écrit dans data/arenes/<id>.json. Tout est symétrique gauche-droite."""
import json, sys, numpy as np
from scipy.ndimage import label
from skimage.graph import MCP_Geometric
import plans
N = 8
# terriers : "axe" = un bout en haut, l'autre en bas, au milieu ; sinon x voulu d'une paire en miroir, et z voulu
TERRIERS = {"clairiere": (10, 5), "automne": (6.5, 8), "marais": "axe", "givre": (11, 0), "verger": "axe", "ruines": (13, -7), "canyon": "axe", "cendres": (8.5, 8), "lagon": (9, -8)}
def champ(i):
    """Murs (arbres et source compris), eau, herbe, bord, murs seuls : tableaux 176×320 en mètres."""
    b = np.frombuffer(open(f"{plans.RACINE}/data/arenes/{i}_champ.bin", "rb").read(), np.uint8).reshape(3, 176, 320); j = json.load(open(f"{plans.RACINE}/data/arenes/{i}.json"))
    y, x = np.mgrid[0:176, 0:320]; X, Z = (x + .5)/N - 20, (y + .5)/N - 11; nu = b[0]/32. - 4; m = nu.copy()
    for a in j["arbres"]: m = np.minimum(m, np.hypot(X - a[0], Z - a[1]) - 1.55)
    m = np.minimum(m, np.hypot(X - j["source"][0], Z - j["source"][1]) - 1.12); bord = np.minimum(20 - np.abs(X), 11 - np.abs(Z))
    return dict(mur=m, nu=nu, eau=b[1]/32. - 4, herbe=b[2] > 127, bord=bord, X=X, Z=Z, j=j)
def en(p): return min(175, max(0, int((p[1] + 11)*N))), min(319, max(0, int((p[0] + 20)*N)))
def marche(c, p, r=.55):
    """Distance à pied (m) depuis p pour un corps de rayon r."""
    d = np.minimum(np.minimum(c["mur"], c["eau"]/.75), c["bord"]); m = MCP_Geometric(np.where(d > r, 1.0, -1.0)); a, _ = m.find_costs([en(p)]); return a/N
def poser(i):
    f = f"{plans.RACINE}/data/arenes/{i}.json"; c = champ(i); j = c["j"]
    if i == "chene": j.update(ressorts=[], terriers=[], solos=[]); json.dump(j, open(f, "w")); return
    d = np.minimum(np.minimum(c["mur"], c["eau"]), c["bord"]); X, Z = c["X"], c["Z"]; pied = marche(c, j["departs"][0][1]); ok = (d > .85) & np.isfinite(pied) & ~c["herbe"]
    import sol; sent = sol.chemins(i, c["mur"], c["eau"]); s = lambda p: sent[int((p[1] + 11)*2) + 16, int((p[0] + 20)*2) + 16]
    loin = lambda p, l, r: all(np.hypot(p[0] - q[0], p[1] - q[1]) > r for q in l)
    fixes = j["cosses"] + j["departs"][0] + j["departs"][1]
    libre0 = np.minimum(c["nu"], c["eau"])      # on saute un mur, un ruisseau ou une coulée de lave
    # ressorts : au pied d'un mur, on retombe derrière ; note = détour évité à pied, hors des sentiers
    cand = [(X[a, b], Z[a, b]) for a in range(4, 176, 4) for b in range(4, 160, 4) if ok[a, b] and X[a, b] < -1.2]; choix = []
    for p in cand:
        a, b = en(p)
        if d[a, b] > 1.35 or s(p) > .45 or not loin(p, fixes, 1.6) or not loin(p, [j["source"]], 3.6) or not loin(p, j["arbres"], 3.4): continue
        w = marche(c, p)
        for t in np.arange(0, 6.28, .2618):
            for l in (4.4, 5.2, 6.0, 6.7):
                q = (p[0] + np.cos(t)*l, p[1] + np.sin(t)*l)
                if abs(q[0]) > 19 or abs(q[1]) > 10 or q[0] > -.9: continue
                e = en(q)
                if not ok[e] or d[e] < .9 or not loin(q, fixes, 1.0) or not loin(q, [j["source"]], 3.2) or not loin(q, j["arbres"], 3.0): continue
                k = np.linspace(0, 1, 30); v = np.array([libre0[en((p[0] + (q[0]-p[0])*u, p[1] + (q[1]-p[1])*u))] for u in k])
                if v.min() > -.35: continue
                choix.append((min(w[e] - l, 14) + 1.2*np.cos(t) - 1.5*s(p) - 3*sum(max(0, 1.9 - c["bord"][k_]) for k_ in ((a, b), e)), p, q))
    choix.sort(key=lambda t: -t[0]); pris = []
    for n, p, q in choix:
        if n < 1.5 and len(pris) >= 1: break
        if all(np.hypot(p[0]-a[0], p[1]-a[1]) > 5 and np.hypot(q[0]-b[0], q[1]-b[1]) > 3.5 and np.hypot(p[0]-b[0], p[1]-b[1]) > 1.8 and np.hypot(q[0]-a[0], q[1]-a[1]) > 1.8 for _, a, b in pris): pris.append((n, p, q))
        if len(pris) == 2: break
    r2 = lambda p: [round(float(p[0]), 3), round(float(p[1]), 3)]; mi = lambda p: [-p[0], p[1]]
    j["ressorts"] = [x for _, p, q in pris for x in ({"de": r2(p), "vers": r2(q)}, {"de": mi(r2(p)), "vers": mi(r2(q))})]
    occ = fixes + [x[k] for x in j["ressorts"] for k in ("de", "vers")]
    def proche(but, cond=lambda p: True, r=.95, ecart=1.5, l=occ):
        o = [(np.hypot(X[a, b] - but[0], Z[a, b] - but[1]), (X[a, b], Z[a, b])) for a in range(2, 176, 2) for b in range(2, 320, 2) if d[a, b] > r and np.isfinite(pied[a, b]) and cond((X[a, b], Z[a, b]))]
        for _, p in sorted(o):
            if loin(p, l, ecart): return p
        raise SystemExit(f"{i} : pas de place vers {but}")
    t = TERRIERS[i]
    if t == "axe": k = [proche((0, z), lambda p: abs(p[0]) < .07 and p[1]*z > 0 and abs(p[1]) > 4.5 and not c["herbe"][en(p)]) for z in (-9, 9)]; j["terriers"] = [[[0.0, r2(k[0])[1]], [0.0, r2(k[1])[1]]]]
    else: p = r2(proche((-t[0], t[1]), lambda p: p[0] < -4 and not c["herbe"][en(p)] and s(p) < .3 and abs(p[1]) > 3)); j["terriers"] = [[p, mi(p)]]
    pt = [q for t in j["terriers"] for q in t]
    ca = r2(proche((-17.8, -8.6), lambda p: p[0] < 0, l=pt + [x["de"] for x in j["ressorts"]])); cb = r2(proche((-17.8, 8.6), lambda p: p[0] < 0, l=pt + [x["de"] for x in j["ressorts"]]))
    # les deux derniers départs : aux pôles, ou une paire en haut ou en bas ; on garde ce qui reste le plus loin du centre
    so = []; mieux = 0; base = [ca, mi(ca), cb, mi(cb)]; dd = lambda a, b: np.hypot(a[0] - b[0], a[1] - b[1]); axe = lambda z: r2(proche((0, z), lambda p: abs(p[0]) < .07 and p[1]*z > 0 and abs(p[1]) > 4.5, l=pt)); cote = lambda x, z: (lambda p: [p, mi(p)])(r2(proche((x, z), lambda p: p[0] < -3.6 and p[1]*z > 0 and abs(p[1]) > 5, l=pt)))
    for f_ in (lambda: [[0.0, axe(-9.6)[1]], [0.0, axe(9.6)[1]]], *(lambda x=x, z=z: cote(x, z) for z in (-9.6, 9.6) for x in (-4.4, -5.6, -7))):
        try: q = f_() + base
        except SystemExit: continue
        n = min(np.hypot(*q[0]), np.hypot(*q[1]))
        if min(dd(a, b) for a in q for b in q if a is not b) >= 7 and n > mieux + .4: so, mieux = q, n
    if not so or min(np.hypot(a[0]-b[0], a[1]-b[1]) for a in so for b in so if a is not b) < 7: raise SystemExit(f"{i} : solos trop proches {so}")
    j["solos"] = so; json.dump(j, open(f, "w"))
def controle(i):
    c = champ(i); j = c["j"]; d = np.minimum(np.minimum(c["mur"], c["eau"]), c["bord"]); w = marche(c, j["departs"][0][1]); e = []
    pts = [(n, p) for x in j["ressorts"] for n, p in x.items()] + [("terrier", p) for t in j["terriers"] for p in t] + [("solo", p) for p in j["solos"]] + [("cosse", p) for p in j["cosses"]] + [("depart", p) for l in j["departs"] for p in l]
    for n, p in pts:
        if d[en(p)] < (.8 if n != "cosse" and n != "depart" else .55) or not np.isfinite(w[en(p)]): e.append((n, p, round(d[en(p)], 2)))
    # l'escargot : largeur du couloir d'un arbre à l'autre par le centre, sans la source
    g = np.minimum(np.minimum(c["nu"], c["eau"]), c["bord"]); A = np.hypot(c["X"] + 16, c["Z"]) < 3.4; larg = [r for r in np.arange(.6, 2.6, .05) if (lambda l: l[88, 160] > 0 and (l[A] == l[88, 160]).any())(label(g > r)[0])]
    r = np.hypot(c["X"], c["Z"]); print(f"{i:10s} ressorts", [(x["de"], x["vers"], round(float(marche(c, x["de"])[en(x["vers"])]), 1)) for x in j["ressorts"][::2]], "terriers", j["terriers"], "solos", j["solos"], "cosses", len(j["cosses"]), "| couloir %.1f m | centre libre %.2f m | ERREURS" % (2*max(larg, default=0), r[g < 0].min()), e)
if __name__ == "__main__":
    for i in sys.argv[1:] or plans.P: poser(i); controle(i)
