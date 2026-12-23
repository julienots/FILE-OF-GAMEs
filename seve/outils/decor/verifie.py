"""Vérifie les champs livrés : symétrie, points libres, accès partout avec un corps de 0,55 m, passages de 2 m."""
import json, numpy as np
from scipy.ndimage import label
import plans
for i in plans.P:
    j = json.load(open(f"{plans.RACINE}/data/arenes/{i}.json")); b = np.frombuffer(open(f"{plans.RACINE}/data/arenes/{i}_champ.bin", "rb").read(), np.uint8).reshape(3, 176, 320); m = (b[0]/32. - 4); e = (b[1]/32. - 4); y, x = np.mgrid[0:176, 0:320]; bord = np.minimum(np.minimum(x + .5, 319.5 - x), np.minimum(y + .5, 175.5 - y))/8; d = np.minimum(np.minimum(m, e), bord)
    at = lambda p, a: a[min(175, int((p[1] + 11)*8)), min(319, int((p[0] + 20)*8))]; o = []
    for r in (.55, .95):
        la, n = label(d > r); k = at(j["departs"][0][1], la); pts = j["departs"][0] + j["departs"][1] + j["cosses"] + [[np.clip(a, -18.8, 18.8), np.clip(c, -9.8, 9.8)] for a, c in j["entrees"]]
        rate = [p for p in pts if at(p, la) != k]; seul = ((la != k) & (la > 0)).sum()/64
        for a in j["arbres"] + [j["source"]]:
            yy, xx = np.nonzero(la == k); dd = np.hypot(xx/8 - 20 - a[0], yy/8 - 11 - a[1]).min()
            if dd > 1.55 + r + .3: rate.append(("loin", a, round(dd, 2)))
        o.append(f"rayon {r}: ratés {rate} zones isolées {seul:.1f} m²")
    print(i, f"obstacles {(np.minimum(m, e) < 0).mean():.0%} herbe {(b[2] > 0).mean():.0%} asymétrie {np.abs(d - d[:, ::-1]).max():.2f} |", " | ".join(o))
