"""Tentacule d'Abysse : il perce le sol, se cabre, fouette vers l'avant (-Y ; +Z dans Godot) et rentre. 2,6 m."""
from atelier_m import *
import abysse as K
from abysse import P as PA, p_tent, l_tent
P = Mythe("tentacule", 2.60); P.reflet = .5; NB = 9; H = 2.62
xy = lambda z: (.055 * np.sin(z * 2.6), .06 * np.sin(z * 1.9 + .5) - .03)
pts = [(*xy(H * i / NB), H * i / NB) for i in range(NB + 1)]; P.ose("racine", (0, 0, -.7), (0, 0, -.4), None); P.ose("pied", (0, 0, -.7), pts[0], "racine")
for i in range(NB): P.ose(f"t{i + 1}", pts[i], pts[i + 1], "pied" if i == 0 else f"t{i}")
P.chaines["t"] = [f"t{i + 1}" for i in range(NB)]; P.palettes = [PA.palettes[0]]
lp = [(0, -.02, -.70), (0, -.02, -.30)] + pts; rs = [.30, .285] + [.262, .240, .214, .188, .160, .130, .098, .066, .038, .010]
W = P.poids_chaine("t", "pied", .5)
P.piece("tentacule", langue(lp, rs, 14, 4, .95, (0, 1, 0)), W, p_tent(2.1), lumi=l_tent(2.1), mat=.8)
P.piece("ventouses", ventouses(lp, rs, 17, -1, haut=(0, 1, 0), t0=.24, t1=.985, plat=.95, taille=.33, seg=7), W, lambda p, n, L, q: mel(L["vent"], L["dessous"] * .6, q[:, 0]), mat=.6)
# bourrelets clairs au bord des ventouses et crête dorsale de petits barbillons lumineux
for k, z in enumerate(np.linspace(.35, 2.1, 7)): x, y = xy(z); r = float(np.interp(z, [p[2] for p in lp], rs)); P.piece("barbillon", langue([(x, y + r * .85, z), (x, y + r * 1.25, z + .06), (x, y + r * 1.42, z + .17 - .01 * k)], [r * .22, r * .15, .003], 5, 2, 1), W, lambda p, n, L, q: mel(L["clair"], L["lum"], ss(.2, .8, q[:, 0])), lumi=lambda p, n, L, q: ss(.2, .8, q[:, 0]) * .95, mat=.7)
D = .90; z_ = cles((0, -3.0), (.055, -1.25), (.115, .16), (.17, -.04), (.24, 0), (.62, 0), (.74, -.95), (.86, -2.75), (D, -3.1)); tour_ = cles((0, -70), (.12, -10), (.3, 0), (.62, 0), (D, 80))
# flexion par segment : enroulé en perçant, cabré en arrière, fouet qui se propage du pied vers la pointe, retour enroulé
def flex(j):
    u = j / (NB - 1); r = .030 * j   # l'onde monte le long du tentacule
    return cles((0, 6 + 10 * u), (.07 + r * .3, 26 * u), (.15 + r * .4, -4 - 7 * u), (.27 + r * .30, -9 - 13 * u), (.335 + r * .55, 17 + 9 * u * (1 - u)), (.42 + r * .55, 20 - 14 * u), (.50 + r * .45, 9 - 16 * u), (.60 + r * .30, 7 + 16 * u), (.74 + .1 * u, 12 + 26 * u), (D + .2, 14 + 30 * u))
fx_ = [flex(j) for j in range(NB)]; cote = lambda j: (lambda t: 5 * np.sin(PI2 * (t / .36) - .8 * j) * ss(0, .1, t) * (1 - .5 * ss(.6, .9, t)))
def jaillit(t):
    e = float(cles((0, 1.12), (.09, 1.16), (.16, .94), (.24, 1.0), (.33, 1.0), (.40, 1.06), (.50, 1), (D, 1))(t)[0]); r = {"racine": (rot(0, 0, float(tour_(t)[0])), A(0, 0, float(z_(t)[0])), A(1 / e ** .5, 1, 1) * 0 + 1)}
    for j in range(NB): r[f"t{j + 1}"] = (rot(float(fx_[j](t)[0]), cote(j)(t) * (.4 + .6 * j / NB), 0), A(0, 0, 0), 1.0)
    return r
if __name__ == "__main__": livrer_decor(P, dict(jaillit=(D, jaillit)), force=1.0, rugueux=.32)
