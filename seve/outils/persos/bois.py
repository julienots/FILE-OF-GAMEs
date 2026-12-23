"""Matière des Secs : écorce creusée, fentes rougeoyantes, échardes, orbites."""
from commun import *
def rides(p, f=14.0, ax=(1, 1, .28)):
    q = p * (A(*ax) * f); r1 = np.abs(np.sin(q[..., 0] + 1.3 * np.sin(q[..., 2] * .9) + .8 * np.sin(q[..., 1] * .7))); r2 = np.abs(np.sin(q[..., 1] * 1.1 + 1.2 * np.sin(q[..., 2] * .8 + 1) + .7 * np.sin(q[..., 0] * .8 + 2))); return np.minimum(r1, r2)
def ecorce(f, amp=.014, fr=14.0, ax=(1, 1, .28)): return lambda p: f(p) + amp * (1 - ss(0, .42, rides(p, fr, ax)))
def p_ecorce(fr=14.0, ax=(1, 1, .28), feu=.5, bas="ecorce2", ech=6.0):
    def g(p, n, L):
        r = rides(p, fr, ax); c = mel(L["ecorce"], L[bas], ss(.2, .9, bruit(p, ech, 11)) * .8); c = mel(c, L["clair"], ss(.55, .95, r) * .55); c = mel(c, L["noir"], ss(.30, .10, r)); m = ss(.05, .30, bruit(p, ech * .8, 23) - (1 - 2 * feu) * .6)
        c = mel(c, L["feu"], ss(.20, .10, r) * m); return mel(c, L["feu2"], ss(.09, .03, r) * m)
    return g
def creux(p, n, L): return L["noir"] * np.ones_like(p)
def braise_oeil(P, nom, c, r, os_, dur=0.0):
    c = A(*c); R3 = A(*np.broadcast_to(r, 3)); P.piece2(nom, bille(c, R3, 12, 8), os_, lambda p, n, L: mel(np.clip(L["feu2"] * 1.05, 0, 1), L["feu"], ss(.35, 1.0, np.hypot((np.abs(p[:, 0]) - c[0]) / R3[0], (p[:, 2] - c[2]) / R3[2]))), emi=1.25, occ=0)
def branche(pts, rs, amp=.0): return courbe(pts, rs)
PAL = dict(ecorce=hexa("5b4438"), ecorce2=hexa("3f2f2b"), clair=hexa("9a7f66"), noir=hexa("1d1314"), feu=hexa("ff6a12"), feu2=hexa("ffc24a"), mousse=hexa("7f7a55"), bois=hexa("c9a77e"))
GESTES_SEC = dict(sourcil=None)
