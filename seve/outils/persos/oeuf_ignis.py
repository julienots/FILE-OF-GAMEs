"""Oeuf de braise d'Ignis (0,9 m) : coquille en plaques d'obsidienne et d'or, coeur de feu dessous, nid de rémiges. Clips attente (boucle) et eclosion."""
from atelier_m import *
from ignis import P as PI, GR
P = Mythe("oeuf_ignis", .90); P.reflet = .8; P.portee = .16; P.palettes = [dict(PI.palettes[0], coq=hexa("7a1226"), coq2=hexa("2c0714"), braise=hexa("ff7a10"), blanc_=hexa("fff3b0"))]
C = A(0, 0, .43); P.ose("racine", (0, 0, 0), (0, 0, .1), None); P.ose("corps", (0, 0, .06), (0, 0, .3), "racine"); P.ose("coeur", tuple(C), tuple(C + A(0, 0, .1)), "corps")
def oeuf(p): q = p - C; k = np.where(q[..., 2] > 0, .430, .355); r = np.sqrt((q[..., 0] / .315) ** 2 + (q[..., 1] / .315) ** 2 + (q[..., 2] / k) ** 2); return (r - 1) * .315
# plaques : cellules autour de graines régulières (spirale), jointes par des fentes
N = 15; i_ = np.arange(N) + .5; ph = np.arccos(1 - 2 * i_ / N); th = np.pi * (1 + 5 ** .5) * i_ + .5; GR_ = np.stack([np.cos(th) * np.sin(ph) * .315, np.sin(th) * np.sin(ph) * .315, np.cos(ph) * .40], 1) + C + np.random.default_rng(4).normal(size=(N, 3)) * .022
def cellule(i):
    def f(p):
        p2 = p + .010 * np.sin(p[..., [1, 2, 0]] * 46); d = np.stack([np.linalg.norm(p2 - g, axis=-1) for g in GR_], -1); a = d[..., i]; return np.max([(a ** 2 - d[..., j] ** 2) / (2 * np.linalg.norm(GR_[i] - GR_[j])) for j in range(N) if j != i], 0) + .0105
    return f
def p_coq(p, n, L):
    f, c, b = craquelures(p * 1.5 + .012 * np.sin(p[:, [1, 2, 0]] * 70), GR * .55 + A(0, 0, -.1), .010); d = oeuf(p); de = ss(-.022, -.010, d); c0 = mel(L["coq"], L["coq2"], ss(-.1, .9, bruit(p, 14, 2)) * .5 + ss(.5, -.7, n[:, 2]) * .45); c0 = mel(c0, np.clip(L["coq"] * 1.5 + .06, 0, 1), ss(.4, .95, n[:, 2]) * .5); g = bord_(p); c0 = mel(c0, L["or_"], ss(.030, .022, g) * ss(.010, .016, g) * .95); c0 = mel(c0, L["braise"], ss(.55, .95, f) * .85 * ss(.2, .6, bruit(p, 6, 8) + .3)); return mel(L["braise"], c0, de)
def bord_(p): d = np.sort(np.linalg.norm((p + .010 * np.sin(p[:, [1, 2, 0]] * 46))[:, None] - GR_[None], axis=2), 1); return (d[:, 1] - d[:, 0]) * .62
def l_coq(p, n, L): f, c, b = craquelures(p * 1.5 + .012 * np.sin(p[:, [1, 2, 0]] * 70), GR * .55 + A(0, 0, -.1), .010); return np.maximum((1 - ss(-.022, -.010, oeuf(p))), ss(.55, .95, f) * .8 * ss(.2, .6, bruit(p, 6, 8) + .3))
for i in range(N):
    g = GR_[i]; o = f"plaque_{i + 1}"; P.ose(o, tuple(g), tuple(g + norm(g - C) * .1), "corps")
    P.piece("plaque", mailler(I(.010, S(.006, oeuf, lambda p: oeuf(p) + .042), cellule(i)), g - .24, g + .24, 190, pas=.011), o, p_coq, lumi=l_coq, mat=.8)
P.piece("coeur", mailler(lambda p: oeuf(p) + .034, (-.34, -.34, .08), (.34, .34, .92), 320), "coeur", lambda p, n, L: mel(mel(L["braise"], L["coeur"], ss(-.3, .6, bruit(p, 9, 1))), L["blanc_"], ss(.3, .9, bruit(p, 15, 5)) * .7), lumi=.98, occ=.0)
# nid : rémiges de braise et cendres
for k in range(9):
    a = PI2 * k / 9 + .2; d = A(np.sin(a), -np.cos(a), 0); s = np.cross(A(0, 0, 1), d); l = .30 + .07 * (k % 3); P.ose(f"nid_{k + 1}", tuple(d * .16 + A(0, 0, .05)), tuple(d * .4 + A(0, 0, .1)), "racine")
    P.piece("nid", lame([d * .02 + A(0, 0, .03), d * .30 + A(0, 0, .045), d * (.30 + l * .55) + s * .05 + A(0, 0, .12), d * (.31 + l * .62) + s * .11 + A(0, 0, .30)], [(0, .06), (.45, .105), (.8, .070), (1, 0)], (0, 0, 1), 4, 7, .012, creux=.12, dents=.06), f"nid_{k + 1}", lambda p, n, L, q: mel(mel(mel(L["pl2"], L["pl"], ss(0, .4, q[:, 1])), L["feu"], ss(.35, .75, q[:, 1] + .3 * np.abs(q[:, 0]))), L["coeur"], np.maximum(ss(.8, 1, q[:, 1]), ss(.12, .05, np.abs(q[:, 0])) * ss(.2, .6, q[:, 1]))), lumi=lambda p, n, L, q: ss(.35, .9, q[:, 1] + .3 * np.abs(q[:, 0])) * .9)
for k, (x, y, h) in enumerate(((.0, .02, .24), (.07, -.03, .17), (-.07, -.01, .18))):
    P.ose(f"langue_{k + 1}", (x, y, .84), (x, y, .84 + h), "coeur"); P.piece("langue", langue([(x, y, .82), (x * 1.5, y, .86 + h * .3), (x * 1.3, y + .02, .86 + h * .7), (x * 1.7, y + .03, .88 + h)], [.04, .052, .030, .003], 7, 3, .8, (0, 1, 0)), f"langue_{k + 1}", lambda p, n, L, q: mel(mel(L["blanc_"], L["feu"], ss(.0, .55, q[:, 0])), L["feu2"], ss(.55, 1, q[:, 0])), lumi=.95, occ=.05)
TA = 1.6; I3 = np.eye(3); w = PI2 / TA; dirs = [norm(g - C) for g in GR_]
def attente(t):
    b = .5 + .5 * np.sin(w * t); c = max(0, np.sin(w * t)) ** 6; r = {"corps": (rot(2.2 * np.sin(w * t + .8), 2.8 * np.sin(w * t), 0), A(0, 0, .006 * b), A(1 + .012 * b, 1 + .012 * b, 1 + .020 * b)), "coeur": (I3, A(0, 0, 0), 1 + .025 * b)}
    for i, d in enumerate(dirs): r[f"plaque_{i + 1}"] = (I3, d * (.004 + .010 * b + .006 * c * np.sin(i * 2.4)), 1.0)
    for k in range(3): r[f"langue_{k + 1}"] = (rot(9 * np.sin(2 * w * t + k * 2), 9 * np.cos(2 * w * t + k * 1.7), 0), A(0, 0, 0), A(1, 1, 1 + .28 * np.sin(3 * w * t + k * 2.1)))
    for k in range(9): r[f"nid_{k + 1}"] = (rot(*(np.cross(A(0, 0, 1), A(np.sin(PI2 * k / 9 + .2), -np.cos(PI2 * k / 9 + .2), 0)) * -4 * np.sin(w * t - k * .7))), A(0, 0, 0), 1.0)
    return r
DE = .85; TB = .26; g_ = np.random.default_rng(9); ax = g_.normal(size=(N, 3)); vit = g_.uniform(2.6, 4.2, N)
def eclosion(t):
    tr = ss(0, .1, t) * (1 - ss(TB, TB + .03, t)); a = 5.5 * tr * np.sin(PI2 * 17 * t); s = float(cles((0, 1), (.14, .93), (TB - .02, 1.10), (TB + .08, 1.0), (DE, 1))(t)[0]); u = max(0, t - TB); r = {"corps": (rot(a * .5, a, 0), A(0, 0, 0), s), "coeur": (rot(0, 0, 200 * u), A(0, 0, .35 * ss(0, .3, u)), float(cles((0, 1), (.14, 1.02), (TB, 1.15), (TB + .09, 1.75), (TB + .30, .35), (TB + .38, .001), (DE, .001))(t)[0]))}
    for i, d in enumerate(dirs):
        v = d * A(1, 1, .75) * vit[i] + A(0, 0, 1.5); m = np.exp(-1.2 * u); x = v * u * m + A(0, 0, -5.2 * u * u); q = norm(ax[i]); th = 620 * u; K = np.array([[0, -q[2], q[1]], [q[2], 0, -q[0]], [-q[1], q[0], 0]]); th = np.radians(th); R = I3 + np.sin(th) * K + (1 - np.cos(th)) * K @ K; r[f"plaque_{i + 1}"] = (R, x + d * .03 * ss(0, TB, t), float(1 - .999 * ss(TB + .30, DE - .02, t)))
    for k in range(3): r[f"langue_{k + 1}"] = (rot(14 * np.sin(40 * t + k), 0, 0), A(0, 0, 0), A(1, 1, 1 + 1.2 * ss(.05, TB + .1, t)))
    for k in range(9): d = A(np.sin(PI2 * k / 9 + .2), -np.cos(PI2 * k / 9 + .2), 0); r[f"nid_{k + 1}"] = (rot(*(np.cross(A(0, 0, 1), d) * -(18 * tr * abs(np.sin(30 * t)) * .3 - 34 * ss(TB, TB + .1, t)) * -1)), d * .5 * u, float(1 - .999 * ss(TB + .32, DE, t)))
    return r
if __name__ == "__main__": livrer_decor(P, dict(attente=(TA, attente), eclosion=(DE, eclosion)), force=1.0, rugueux=.5)
