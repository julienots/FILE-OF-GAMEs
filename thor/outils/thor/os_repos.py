"""Position de repos de tous les os, avec les os ajoutés (barbe, natte, jupe, arme, cape)."""
import numpy as np; from base import *
_n = lambda v: v / np.linalg.norm(v)
def paume(H, s):
    """Repère de la paume : doigts F, vers l'index K, vers la paume N, centre de prise."""
    P = lambda n: H[n + "_" + s]; F = _n(P("middle_01") - P("hand")); K = P("index_01") - P("pinky_01"); K = _n(K - F * (K @ F)); N = np.cross(F, K); c = np.mean([P(d + "_03") for d in ("index", "middle", "ring")], 0); a = np.mean([P(d + "_01") for d in ("index", "middle", "ring")], 0); N = N if N @ (c - a) > 0 or abs(N @ (c - a)) < .004 and N @ (P("thumb_03") - P("hand")) > 0 else -N; return F, K, N, np.mean([P(d + "_01") for d in ("index", "middle", "ring", "pinky")], 0)
def repos(H0, b):
    H = {k: np.array(v, float) for k, v in H0.items() if k in BI}; D = {}
    for i, (y, z) in enumerate(((1.795, .150), (1.700, .175), (1.590, .185))): H["barbe_0%d" % (i + 1)] = np.array([0, y, z])
    for i, (y, z) in enumerate(((2.000, -.105), (1.890, -.150), (1.740, -.185))): H["natte_0%d" % (i + 1)] = np.array([0, y, z])
    for n, x, z in (("av", 0, .10), ("ar", 0, -.12), ("l", .16, 0), ("r", -.16, 0)): H["jupe_" + n] = np.array([x, 1.17, z])
    H["cape_l"], H["cape_r"] = np.array([.175, 1.775, -.03]), np.array([-.175, 1.775, -.03])
    for s in "lr": # le manche traverse le poing : Y vers l'index (tête du marteau du côté du pouce), Z vers le dos de la main
        F, K, N, c = paume(H0, s); H["arme_" + s] = c - F * .012 + N * .034; D["arme_" + s] = np.stack([np.cross(K, -N), K, -N], 1)
    return H, D
