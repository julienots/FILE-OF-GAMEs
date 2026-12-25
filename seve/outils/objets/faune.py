"""Petites bêtes de l'arène : maillages à couleurs de sommet, articulés dans le nuanceur (objets/faune.gdshader).
UV = (partie, poids), UV2 = pivot. Repère de travail Blender (avant -Y), converti pour Godot (avant +Z).
Les couleurs sont claires : la teinte de chaque bête vient de l'instance."""
import importlib.util
from base import *
sp_ = importlib.util.spec_from_file_location("decor_formes", os.path.join(os.path.dirname(os.path.abspath(__file__)), "../decor/formes.py")); DF = importlib.util.module_from_spec(sp_); sp_.loader.exec_module(DF)

class Bete:
    def __init__(s, nom): s.nom, s.l = nom, []
    def mets(s, m, part, coul, poids=1.0, pivot=(0, 0), emi=0.0, f=None, occ=.6):
        """pivot : (hauteur, avant) en Godot, ou (|x|, hauteur) pour ce qui s'ouvre de côté. f : forme pour l'occlusion."""
        V, F, N = m; n = len(V); c = coul(V, N) if callable(coul) else np.broadcast_to(coul, (n, 3)); c = np.array(c, float)
        if f is not None:
            a = np.mean([np.clip(f(V + N * h) / h, 0, 1) for h in (.03, .06, .10)], 0); a = 1 - (1 - a) * occ; c = c * a[:, None] ** A(.8, 1, .85)
        c = c * (.80 + .20 * np.clip(N[:, 2] * .8 + .6, 0, 1))[:, None]; w = poids(V) if callable(poids) else np.full(n, float(poids)); p = pivot(V) if callable(pivot) else np.broadcast_to(A(*pivot), (n, 2))
        s.l.append((V, F, N, np.c_[np.clip(c, 0, 1), np.full(n, 1 - emi)], np.stack([np.full(n, float(part)), w], 1), p))
    def deux(s, m, part, coul, **k):
        """Côté gauche (+X) donné, l'autre en miroir."""
        s.mets(m, part, coul, **k); V, F, N = m; M = A(-1, 1, 1); s.mets((V * M, F[:, ::-1], N * M), part, coul, **k)
    def sortir(s, ech=1.0):
        P_, N, C, T, U, W, n = [], [], [], [], [], [], 0
        for v, f, no, c, u, w in s.l: P_.append(v); N.append(no); C.append(c); T.append(f + n); U.append(u); W.append(w); n += len(v)
        P_, N = np.vstack(P_), np.vstack(N); G = A([1, 0, 0], [0, 0, 1], [0, -1, 0]); m = DF.M(P_ @ G.T * ech, N @ G.T, np.vstack(C), np.vstack(T), np.vstack(U), np.vstack(W) * ech); print(s.nom, len(m.T), "tris", flush=True); return m
yeux = lambda b, c, r, part, pivot, **k: (b.deux(bille(c, r, 8, 6), part, lambda V, N: mel(A(.05, .03, .06), A(1, 1, 1), ss(.55, .7, N @ (A(.35, -.45, .8) / np.linalg.norm(A(.35, -.45, .8))))), pivot=pivot, **k))
def plaque(contour, nl, coul, ep=.0):
    """Aile plate : contour f(t) -> (bord d'attaque xyz, bord de fuite xyz)."""
    G = []
    for t in np.linspace(0, 1, nl): a, b = contour(t); G.append([a, a + (b - a) * .5 + A(0, 0, ep), b])
    G = np.array(G); V = G.reshape(-1, 3); F = []
    for i in range(nl - 1):
        for j in range(2): q = i * 3 + j; F += [(q, q + 1, q + 3), (q + 1, q + 4, q + 3)]
    F = np.array(F); N = normales(V, F)
    if N[:, 2].sum() < 0: F = F[:, ::-1]; N = -N
    return V, F, N

def lapin():
    b = Bete("lapin"); br, cl, bl, ro = A(.92, .84, .76), A(1, .96, .92), A(1, 1, 1), A(1, .85, .82); r = lambda V, N: mel(mel(br, br * .8, ss(.05, .3, V[:, 1]) * ss(.0, .6, N[:, 2])), bl, ss(.35, -.35, N[:, 2]) * .9)
    co = U(.05, ell((0, .055, .150), (.100, .150, .118)), ell((0, -.075, .150), (.080, .095, .092))); cu = miroir(ell((.068, .115, .108), (.052, .088, .088))); te = U(.03, ell((0, -.172, .266), (.080, .086, .080)), miroir(ell((.028, -.228, .242), (.044, .036, .036)))); f = U(.02, co, cu, te)
    b.mets(mailler(co, (-.2, -.25, 0), (.2, .27, .35), 130), 0, r, f=f); pc = (.262 - .05, .11)
    def tete(V, N): c = mel(br, bl, ss(-.205, -.255, V[:, 1]) * .9); c = mel(c, bl, ss(.28, .31, V[:, 2]) * 0); c = mel(c, bl, 1 - ss(.018, .034, np.hypot(np.abs(V[:, 0]) - .058, V[:, 2] - .276))); return c
    b.mets(mailler(te, (-.13, -.32, .15), (.13, -.05, .36), 140), 1, tete, pivot=pc, f=f)
    def oreille(): o = courbe([(.030, -.140, .315), (.044, -.118, .395), (.052, -.086, .490)], [.018, .036, .010], ((-.2, -1, .3), .42)); return mailler(o, (-.03, -.2, .28), (.13, -.02, .54), 50)
    b.deux(oreille(), 2, lambda V, N: mel(mel(br, br * .75, ss(.40, .50, V[:, 2])), ro, ss(.3, .7, -N[:, 1]) * (1 - ss(.45, .48, V[:, 2]))), pivot=(.318, .145), poids=lambda V: ss(.31, .47, V[:, 2]))
    yeux(b, (.064, -.200, .284), .0205, 1, pc); b.mets(bille((0, -.264, .254), (.013, .010, .009), 6, 4), 1, ro, pivot=pc)
    b.deux(mailler(U(.02, ell((.068, .115, .108), (.052, .088, .088)), ell((.074, .06, .026), (.030, .082, .026))), (0, -.05, -.01), (.16, .25, .23), 80), 4, r, pivot=(.14, -.12), f=f, occ=.4)
    b.deux(tube([(.040, -.115, .12), (.042, -.125, .05), (.042, -.150, .022)], [.034, .024, .028], 6, 1), 3, r, pivot=(.13, .11)); b.mets(bille((0, .205, .168), (.044, .042, .044), 8, 6), 5, bl, pivot=(.16, -.18)); return b.sortir(1.18)

def oiseau():
    b = Bete("oiseau"); d, v, bc, no = A(.92, .92, .95), A(1, 1, .97), A(1, .62, .16), A(.22, .20, .26); co = U(.04, ell((0, .01, .128), (.070, .108, .076), rot(-18)), ell((0, -.075, .205), (.058, .060, .055))); f = co
    def r(V, N): c = mel(d, v, ss(.25, -.35, N[:, 2]) + 0 * V[:, 0]); c = mel(c, no, ss(.225, .245, V[:, 2]) * .9); return mel(c, v, (1 - ss(.020, .032, np.hypot(V[:, 1] + .085, V[:, 2] - .196))) * (np.abs(V[:, 0]) > .03) * .9)
    b.mets(mailler(co, (-.12, -.18, .02), (.12, .17, .29), 170), 0, r, f=None); yeux(b, (.044, -.103, .212), .0125, 0, (0, 0)); b.mets(tube([(0, -.125, .203), (0, -.150, .198), (0, -.178, .190)], [.020, .014, .003], 6, 1), 0, bc)
    b.mets(feuille((0, .085, .120), (0, 1, .18), (0, 0, 1), .17, .036, creux=-.1, courbe=-.05, ep=.006, nl=4, nw=1), 5, lambda V, N: mel(d * .8, no, ss(.15, .24, V[:, 1])), pivot=(.12, -.09))
    al = plaque(lambda t: (A(.045 + .265 * t, -.060 + .10 * t ** 1.6, .165 + .02 * np.sin(np.pi * t)), A(.045 + .235 * t ** .9, .075 + .035 * np.sin(np.pi * t) + .055 * t, .150)), 6, None, .012)
    b.deux(al, 6, lambda V, N: mel(mel(d * .86, d, ss(.12, .05, V[:, 0])), no, np.maximum(ss(.22, .29, V[:, 0]), ss(.07, .11, V[:, 1]) * .7)), pivot=(.045, .160), poids=lambda V: ss(.04, .30, V[:, 0]))
    b.deux(tube([(.026, .015, .065), (.028, .010, .030), (.030, -.012, .006)], [.008, .006, .010], 5, 1), 4, bc, pivot=(.065, -.01)); return b.sortir(1.45)

def papillon():
    b = Bete("papillon"); no = A(.16, .11, .18); ex = lambda V, c: np.linalg.norm(V[:, :2] - c, axis=1)
    def av(t): return A(.008 + .150 * t, -.012 - .085 * np.sin(np.pi * min(1, t * .62)) , 0), A(.008 + .125 * t ** .8, .004 - .010 * t, 0)
    def ar(t): return A(.008 + .105 * t ** .8, .006 + .0 * t, -.002), A(.006 + .080 * t ** .9, .020 + .105 * np.sin(np.pi * (.12 + .58 * t)), -.002)
    def pe(V, N): u = V[:, 0] / .158; c = mel(A(1, .97, .9), A(1, 1, 1) * .92, ss(.2, .6, u)); c = mel(c, no, ss(.80, .97, u)); return mel(c, no, (np.arange(len(V)) % 3 == 0) * .8 * (V[:, 1] < -.01))
    def pa(V, N): c = mel(A(1, .93, .85), A(.96, .84, .84), ss(.02, .09, V[:, 0])); return mel(c, no, (np.arange(len(V)) % 3 == 2) * .85)
    w = lambda V: ss(.0, .12, V[:, 0]); b.deux(plaque(av, 6, None, .004), 6, pe, pivot=(.006, .0), poids=w); b.deux(plaque(ar, 5, None, .004), 7, pa, pivot=(.006, .0), poids=w)
    b.mets(tube([(0, -.045, .004), (0, .0, .002), (0, .055, -.006)], [.011, .013, .005], 5, 1), 0, no); b.deux(tube([(.004, -.05, .008), (.022, -.085, .026)], [.003, .004], 3, 2), 0, no); return b.sortir(1.55)

def libellule():
    b = Bete("libellule"); no = A(.12, .16, .20); c = lambda V, N: mel(A(.75, .95, 1), A(.35, .55, .8), (np.sin(V[:, 1] * 95) > .2) * .8); b.mets(tube([(0, -.075, 0), (0, -.03, .004), (0, .03, .0), (0, .16, .002), (0, .235, .008)], [.020, .024, .012, .010, .013], 6, 2), 5, c, pivot=(0, -.02), poids=lambda V: ss(.02, .24, V[:, 1]))
    b.deux(bille((.017, -.092, .006), .020, 7, 5), 0, A(.55, 1, .75)); ai = lambda V, N: mel(A(.92, 1, 1), A(.55, .85, .95), ss(.02, .2, V[:, 0]))
    for y0, dy, l, p in ((-.035, -.05, .205, 6), (-.010, .055, .185, 7)): b.deux(plaque(lambda t: (A(.01 + l * t, y0 + dy * t - .010 - .012 * np.sin(np.pi * t), .012), A(.01 + l * t * .97, y0 + dy * t + .010 + .022 * np.sin(np.pi * t ** .8), .012)), 5, None), p, ai, pivot=(.01, .012), poids=lambda V: ss(.0, .2, V[:, 0]))
    return b.sortir(1.35)

def grenouille():
    b = Bete("grenouille"); d, v, no = A(.80, .95, .62), A(1, 1, .86), A(.35, .55, .25); co = U(.04, ell((0, .01, .085), (.090, .120, .070), rot(-14)), ell((0, -.085, .115), (.082, .070, .055)), miroir(ell((.050, -.085, .165), (.030, .030, .030))))
    def r(V, N): c = mel(d, v, ss(.15, -.4, N[:, 2])); q = np.sin(V[:, 0] * 60 + 1) * np.sin(V[:, 1] * 55 + 2); c = mel(c, no, ss(.45, .6, q) * ss(.3, .7, N[:, 2]) * (V[:, 2] < .16)); return mel(c, no * .6, (1 - ss(.004, .010, np.abs(V[:, 2] - .104 + .10 * np.abs(V[:, 0])))) * (V[:, 1] < -.115) * .7)
    b.mets(mailler(co, (-.15, -.2, 0), (.15, .16, .22), 190), 0, r, f=co, occ=.3); b.mets(bille((0, -.100, .075), (.055, .045, .035), 9, 6), 8, v, pivot=(.08, .08)); b.deux(bille((.058, -.100, .172), .021, 8, 6), 0, lambda V, N: mel(A(1, .82, .25), A(.05, .03, .06), 1 - ss(.80, 1.0, np.arccos(np.clip(N @ (A(.75, -.6, .35) / np.linalg.norm(A(.75, -.6, .35))), -1, 1)))))
    b.deux(mailler(U(.015, ell((.095, .070, .055), (.034, .070, .040)), cone((.115, .02, .045), (.105, .115, .018), .018, .015), ell((.120, .065, .012), (.030, .058, .012))), (.03, -.06, -.01), (.18, .17, .12), 64), 4, r, pivot=(.06, -.11)); b.deux(tube([(.070, -.055, .075), (.095, -.070, .035), (.098, -.100, .010)], [.022, .015, .022], 6, 1), 3, r, pivot=(.07, .06)); return b.sortir(1.35)

def poisson():
    b = Bete("poisson"); bl, or_ = A(1, 1, 1), A(1, .45, .15); co = courbe([(0, -.20, 0), (0, -.10, 0), (0, .05, 0), (0, .20, 0)], [.030, .058, .052, .014], ((0, 0, 1), .8))
    def r(V, N): q = np.sin(V[:, 1] * 21 + 1.2) + .7 * np.sin(V[:, 0] * 45 + V[:, 1] * 12); return mel(mel(bl, or_, ss(.1, .5, q)), A(.75, .7, .85), ss(-.2, -.7, N[:, 2]))
    w = lambda V: ss(-.12, .30, V[:, 1]); b.mets(mailler(co, (-.09, -.26, -.08), (.09, .25, .08), 150), 5, r, poids=w); fi = lambda V, N: mel(or_, bl, ss(.05, .5, np.abs(V[:, 0]) * 8))
    b.deux(plaque(lambda t: (A(.004 + .065 * t, .19 + .11 * t, .004), A(.002, .215 + .05 * t * 0 + .02, .004)), 4, None), 5, fi, poids=w); b.deux(plaque(lambda t: (A(.035 + .080 * t, -.075 + .06 * t, .0), A(.035 + .055 * t, -.030 + .055 * t, .0)), 4, None), 6, fi, pivot=(.040, 0.0), poids=.12); b.mets(plaque(lambda t: (A(.0, -.08 + .20 * t, .035 + .05 * np.sin(np.pi * t)), A(.0, -.07 + .20 * t, .035)), 4, None), 5, or_, poids=w); b.deux(bille((.036, -.165, .016), .011, 6, 4), 5, A(.05, .03, .06), poids=w); return b.sortir(1.25)

def crabe():
    b = Bete("crabe"); d, v = A(1, .80, .68), A(1, .95, .88); co = U(.02, ell((0, 0, .098), (.135, .095, .058)), miroir(ell((.085, -.03, .100), (.055, .055, .042))))
    r = lambda V, N: mel(mel(d, v, ss(-.05, -.5, N[:, 2])), A(1, .78, .55), (np.sin(V[:, 0] * 48) * np.sin(V[:, 1] * 55 + 1) > .55) * .8 * (N[:, 2] > .4)); b.mets(mailler(co, (-.2, -.15, 0), (.2, .15, .19), 220), 0, r, f=co, occ=.2)
    b.deux(tube([(.040, -.070, .125), (.046, -.090, .175)], [.012, .011], 5, 2), 1, d, pivot=(.13, .07)); b.deux(bille((.047, -.094, .190), .021, 8, 6), 1, lambda V, N: mel(A(1, 1, 1), A(.05, .03, .06), 1 - ss(.62, .80, np.arccos(np.clip(N @ (A(.1, -.85, .5) / np.linalg.norm(A(.1, -.85, .5))), -1, 1)))), pivot=(.13, .07))
    pi = U(.012, cone((.125, -.055, .085), (.180, -.105, .100), .020, .026), S(.008, ell((.180, -.165, .108), (.044, .062, .036)), cone((.170, -.205, .108), (.178, -.262, .108), .010, .026))); b.deux(mailler(pi, (.07, -.26, .03), (.26, .0, .18), 130), 6, lambda V, N: mel(d, v, ss(-.17, -.22, V[:, 1]) * .7), pivot=(.125, .085), poids=lambda V: ss(.11, .17, V[:, 0]))
    for i, (y, ph) in enumerate(((-.030, .0), (.020, .5), (.065, .25))): b.deux(tube([(.105, y, .085), (.185, y * 1.35, .115), (.235, y * 1.7 + .01, .004)], [.016, .014, .005], 5, 1), 4, lambda V, N: mel(d, d * A(.8, .6, .6), ss(.17, .23, V[:, 0])), pivot=(.105, .085), poids=ph + .01)
    return b.sortir(1.35)

def lezard():
    b = Bete("lezard"); d, v, no = A(.90, .95, .70), A(1, 1, .85), A(.42, .40, .30); ep = [(0, -.235, .055), (0, -.175, .062), (0, -.120, .050), (0, -.02, .052), (0, .08, .046), (0, .20, .026), (0, .33, .016), (0, .44, .012)]; co = courbe(ep, [.022, .041, .030, .047, .038, .021, .012, .004], ((0, 0, 1), .8))
    def r(V, N): c = mel(d, v, ss(.0, -.5, N[:, 2])); c = mel(c, no, (np.sin(V[:, 1] * 62) > .35) * ss(.1, .5, N[:, 2]) * ss(.05, .015, np.abs(V[:, 0])) * .85); return mel(c, A(1, .70, .45), (1 - ss(.006, .012, np.abs(np.abs(V[:, 0]) - .024))) * (N[:, 2] > .2) * .6)
    b.mets(mailler(co, (-.08, -.28, 0), (.08, .46, .12), 260), 5, r, f=None); yeux(b, (.027, -.195, .080), .0115, 5, (0, 0))
    for y, s, ph in ((-.095, -1, .0), (.075, 1, .5)): b.deux(tube([(.026, y, .045), (.080, y + s * .020, .040), (.095, y - .030, .008), (.108, y - .052, .006)], [.017, .012, .009, .013], 5, 1), 4, lambda V, N: mel(d, no, ss(.06, .1, V[:, 0]) * .5), pivot=(.03, -y), poids=ph + .01)
    return b.sortir(1.35)

if __name__ == "__main__":
    m = {f.__name__: f() for f in (lapin, oiseau, papillon, libellule, grenouille, poisson, crabe, lezard)}; DF.glb(f"{SORTIE}/faune.glb", m)
    json.dump({n: len(x.T) for n, x in m.items()}, open(f"{SORTIE}/faune.json", "w"), indent=1)
