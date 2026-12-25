"""Champ de distance d'une arène : data/arenes/<id>_champ.bin (3 plans uint8 : murs, eau, herbe) et <id>.json."""
import json, numpy as np, sys
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as flou
from plans import P, complete, cellules, RACINE
N = 8; L, H = 40, 22; R_ARBRE, R_SOURCE = 1.55, 1.12     # mêmes valeurs dans scripts/arene.gd
def centre(i, k): 
    c = np.array(cellules(i, k)); return c
def groupes(i):
    g = {}
    a = centre(i, "A"); b = centre(i, "B")
    g["arbres"] = [a.mean(0).tolist()] + ([b.mean(0).tolist()] if len(b) else [])
    if i == "chene": g["arbres"] = [[0, 0]]; g["source"] = [0, -7.6]
    else: g["source"] = centre(i, "S").mean(0).tolist()
    un = sorted(centre(i, "1").tolist(), key=lambda p: (p[1], p[0]))
    if i == "chene": g["departs"] = [[[-3.5, 2.5], [0, 4], [3.5, 2.5]], [[-3.5, 2.5], [0, 4], [3.5, 2.5]]]
    else: g["departs"] = [[[s*17.6, -3.5], [s*13.6, 0], [s*17.6, 3.5]] for s in (-1, 1)]
    g["cosses"] = centre(i, "c").tolist()
    e = centre(i, "E"); g["entrees"] = e.tolist() if len(e) else []
    if i == "chene":
        g["entrees"] = [[-19, -10], [-19, 0], [-19, 6], [19, -10], [19, 0], [19, 6], [0, 10.2]]
    return g
def signe(m): return (edt(~m) - edt(m)) / N
def degage(p, d, r=1.0):
    """Point le plus proche où un cercle de rayon r tient, même décision des deux côtés."""
    s = 1 if p[0] > 0 else -1; y, x = np.nonzero(d > r); X = (x + .5)/N - L/2; Z = (y + .5)/N - H/2; k = np.argmin((X + abs(p[0]))**2 + (Z - p[1])**2); return [float(-s*X[k]), float(Z[k])]
def ecrire(i, mur, eau, herbe, nu=None):
    y, x = np.mgrid[0:H*N, 0:L*N]; b = np.minimum(np.minimum(x + .5, L*N - .5 - x), np.minimum(y + .5, H*N - .5 - y))/N; d = np.minimum(np.minimum(mur, eau), b)
    g = groupes(i); g["cosses"] = [degage(p, d) for p in g["cosses"]]; g["departs"] = [[degage(p, d) for p in l] for l in g["departs"]] if i != "chene" else g["departs"]
    q = lambda d: np.clip(np.round(d * 32 + 128), 0, 255).astype(np.uint8)
    open(f"{RACINE}/data/arenes/{i}_champ.bin", "wb").write(q(mur if nu is None else nu).tobytes() + q(eau).tobytes() + (herbe * 255).astype(np.uint8).tobytes())
    json.dump(dict(g, taille=[L, H], pas=N), open(f"{RACINE}/data/arenes/{i}.json", "w"))
def masque(i, car, s=.33):
    a = np.isin(np.array([list(l) for l in complete(i)]), list(car)).astype(float)
    m = np.kron(a, np.ones((N, N))); return flou(np.pad(m, 16, mode="edge"), s * N)[16:-16, 16:-16] > .5
def disque(p, r):
    y, x = np.mgrid[0:H*N, 0:L*N]; x = (x + .5) / N - L/2; y = (y + .5) / N - H/2
    return (x - p[0])**2 + (y - p[1])**2 < r*r
if __name__ == "__main__":
    for i in P:
        g = groupes(i); m = masque(i, "#bsr")
        for a in g["arbres"]: m |= disque(a, 1.5)
        m |= disque(g["source"], 1.0)
        ecrire(i, signe(m), signe(masque(i, "~")), masque(i, "g"))
