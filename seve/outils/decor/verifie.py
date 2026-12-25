"""Vérifie les champs livrés : symétrie, points libres, accès partout avec un corps de 0,55 m et de 0,95 m. verifie.py [arènes...]
Le champ livré ne contient ni les arbres ni la source : objets.champ les ajoute comme le fait le jeu."""
import sys, numpy as np
from scipy.ndimage import label
import plans, objets
for i in sys.argv[1:] or plans.P:
    c = objets.champ(i); j = c["j"]; m, e = c["mur"], c["eau"]; d = np.minimum(np.minimum(m, e), c["bord"]); o = []
    for r in (.55, .95):
        la, n = label(d > r); at = lambda p: la[objets.en(p)]; k = at(j["departs"][0][1]); pts = j["departs"][0] + j["departs"][1] + j["cosses"] + [[np.clip(a, -18.8, 18.8), np.clip(b, -9.8, 9.8)] for a, b in j["entrees"]]
        rate = [p for p in pts if at(p) != k]; seul = ((la != k) & (la > 0)).sum()/64; yy, xx = np.nonzero(la == k)
        for a in j["arbres"] + [j["source"]]:
            dd = np.hypot(xx/8 - 20 - a[0], yy/8 - 11 - a[1]).min()
            if dd > 1.55 + r + .3: rate.append(("loin", a, round(dd, 2)))
        o.append(f"rayon {r}: ratés {rate} zones isolées {seul:.1f} m²")
    print(i, f"obstacles {(np.minimum(c['nu'], e) < 0).mean():.0%} herbe {c['herbe'].mean():.0%} asymétrie {np.abs(d - d[:, ::-1]).max():.2f} |", " | ".join(o))
