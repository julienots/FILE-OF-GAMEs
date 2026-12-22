"""Cerf élaphe, biche (et base de l'Écho). Garrot 1,25 m."""
import numpy as np
from sculpt import *
from canid import body, bones, Sculpt
V = np.array
J = dict(pelvis=(0, 1.120, .460), lumbar=(0, 1.120, .160), thorax=(0, 1.090, -.180), neck1=(0, 1.050, -.440), neck2=(0, 1.300, -.600), head=(0, 1.590, -.770),
    jaw=(0, 1.540, -.830), tail1=(0, 1.130, .655), tail2=(0, 1.060, .715), tail3=(0, 1.000, .730), tail4=(0, .950, .735),
    scap=(.080, 1.200, -.300), hum=(.140, .850, -.480), rad=(.145, .690, -.300), can=(.120, .395, -.350), fpaw=(.118, .112, -.350), ftip=(.118, 0, -.405),
    fem=(.105, 1.010, .470), tib=(.150, .775, .300), met=(.118, .500, .560), hpaw=(.118, .122, .520), htip=(.118, 0, .465))
def T(p): return V((p[0] * 1.45, .70 + (p[1] - .49) * 1.95, .013 + p[2] * 1.44))

class Head:
    """Repère de tête : origine à la nuque, museau vers -Z, incliné de 'pitch' degrés."""
    def __init__(s, o, pitch, k=1.):
        a = np.radians(pitch); s.o = V(o, float); s.k = k; c, q = np.cos(a), np.sin(a); s.R = V([[1, 0, 0], [0, c, -q], [0, q, c]]) * k
    def __call__(s, *p): return s.o + s.R @ V(p, float)
    def local(s, P): return (P - s.o) @ s.R / s.k ** 2

def head(S, H, stag=True):
    b = 'head'; k = H.k; rc = lambda a, c, ra, rb, **kw: S.rc(H(*a), H(*c), ra * k, rb * k, **{'bone': b, 'k': .03, **kw})
    rc((0, .012, -.015), (0, .018, -.090), .058, .056, n=(1, 0, 0), f=.92, k=.05)
    rc((0, .010, -.10), (0, -.006, -.215), .047, .034, n=(1, 0, 0), f=.88)
    rc((0, -.004, -.21), (0, -.018, -.325), .0315, .0255, n=(1, 0, 0), f=.98, k=.02)
    rc((0, -.028, -.20), (0, -.034, -.322), .0260, .0215, n=(1, 0, 0), f=1.15, k=.012)
    rc((-.006, -.014, -.342), (.006, -.014, -.342), .0190, .0190, k=.006, mat='nose')
    rc((0, -.028, -.338), (0, -.036, -.330), .0125, .0120, k=.006, mat='nose', n=(1, 0, 0), f=1.3)
    rc((0, -.050, -.060), (0, -.056, -.180), .036, .0225, n=(1, 0, 0), f=1.0, k=.03, bone='jaw'); rc((0, -.056, -.18), (0, -.055, -.305), .0215, .0145, n=(1, 0, 0), f=1.1, k=.008, bone='jaw')
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z); e = 'ear_l' if s < 0 else 'ear_r'
        rc(q(.026, -.040, -.045), q(.026, -.040, -.110), .038, .030, k=.03)                                                  # masséter
        rc(q(.040, -.004, -.120), q(.026, -.018, -.215), .0125, .0100, k=.02)                                               # crête faciale
        rc(q(.034, .050, -.098), q(.050, .036, -.112), .014, .013, k=.018)                                                   # arcade
        rc(q(.062, .016, -.122), q(.060, .016, -.120), .0165, .0165, k=.010, op=-1)
        rc(q(.0425, .016, -.1165), q(.0420, .016, -.1160), .0205, .0205, k=.001, mat='eye')
        rc(q(.044, .034, -.139), q(.059, .031, -.099), .0062, .0062, k=.006); rc(q(.044, -.001, -.137), q(.058, -.001, -.100), .0052, .0050, k=.008)
        rc(q(.042, .012, -.142), q(.036, .004, -.165), .0040, .0025, k=.005, op=-1)                                         # larmier
        rc(q(.0125, -.011, -.360), q(.0185, -.016, -.344), .0058, .0048, k=.003, mat='nose', op=-1)
        rc(q(.0225, -.046, -.325), q(.0350, -.044, -.215), .0026, .0034, k=.005, op=-1)
        # oreille en feuille, cornet ouvert vers l'avant
        a, m, t = V(q(.045, .034, .004)), V(q(.104, .080, .012)), V(q(.176, .122, .010)); fn = V((.25 * s, .1, -1.)); fn = H.R @ fn
        rc(a, q(.062, .046, .006), .020, .018, k=.02, bone=e, mat='ear')
        rc(q(.066, .050, .008), m, .020, .034, n=fn, f=.30, k=.012, bone=e, mat='ear'); rc(m, t, .034, .005, n=fn, f=.30, k=.012, bone=e, mat='ear')
        rc(q(.074, .054, -.012), m + V((0, 0, -.018)), .012, .026, n=fn, f=.5, k=.008, bone=e, op=-1); rc(m + V((0, 0, -.018)), m * .3 + t * .7 + V((0, 0, -.012)), .026, .009, n=fn, f=.5, k=.008, bone=e, op=-1)
        if stag: rc(q(.028, .062, -.052), q(.036, .090, -.044), .0195, .0180, k=.018)

def antlers(S, H, scale=1., var=0., seed=1, r0=.0175, extra=0, mat='antler'):
    """Bois : meule perlée, merrain, andouillers (maître, surandouiller, chevillure, empaumure). Rend les pointes."""
    rng = np.random.RandomState(seed); tips = []; k = scale
    for s in (-1, 1):
        w = lambda: rng.normal(0, var, 3) if var else 0
        o = V((.036 * s, .090, -.044)); P = [o]
        for p in ((.085, .185, .010), (.190, .340, .075), (.285, .520, .070), (.325, .690, .010), (.300, .830, -.040)): P.append(o + (V((p[0] * s, p[1], p[2])) - o) * k + w())
        C = spline(P, 8); n = len(C) - 1; r = lambda u: r0 * k * (1.12 - .62 * u)
        S.tube([H(*p) for p in P], [r(u) * H.k for u in np.linspace(0, 1, 6)], 8, k=.012, mat=mat, bone='head')
        S.rc(H(*(o + V((0, -.004, 0)))), H(*(o + V((.003 * s, .008, 0)))), r0 * k * 1.45 * H.k, r0 * k * 1.3 * H.k, k=.006, mat=mat, bone='head')
        def tine(u, d, L, bend, rr=.72):
            a = C[int(u * n)]; d = V((d[0] * s, d[1], d[2]), float) + w() * 2 if var else V((d[0] * s, d[1], d[2]), float); d /= np.linalg.norm(d); L *= k * (1 + rng.uniform(-.25, .25) * (var > 0)); b = V((bend[0] * s, bend[1], bend[2]))
            m = a + d * L * .5 + b * L * .10; t = a + d * L * .92 + b * L * .42; q = r(u) * rr * H.k
            S.tube([H(*a), H(*m), H(*t)], [q, q * .74, q * .16], 7, k=.014, mat=mat, bone='head'); tips.append(H(*t))
        tine(.04, (.25, .25, -1), .27, (0, .9, 0), .85); tine(.17, (.35, .35, -1), .21, (0, .9, 0), .7); tine(.45, (.25, .55, -1), .23, (0, .8, .1), .75)
        tine(.78, (.75, .7, .35), .19, (0, .6, 0), .85); tine(.84, (-.1, .75, -.8), .18, (0, .5, 0), .8); tine(.94, (.6, .9, -.2), .14, (0, .4, 0), .9)
        for i in range(extra): tine(rng.uniform(.3, .95), (rng.uniform(-.4, 1), rng.uniform(.2, 1), rng.uniform(-1, .8)), rng.uniform(.10, .26), (0, .7, 0), .7)
        tips.append(H(*C[-1])); S.rc(H(*C[-2]), H(*(C[-1] + (C[-1] - C[-3]) * 1.6)), r(1) * H.k, .002, k=.004, mat=mat, bone='head')
    return tips

def deer(stag=True):
    S = Sculpt(); j = dict(J); g = 1. if stag else .90; H = Head(j['head'], -32, 1. if stag else .94); j['ear'] = tuple(H(.050, .038, .004)); j['jaw'] = tuple(H(0, -.030, -.050))
    body(S, j, False, T, rs=1.52 * (1. if stag else .95), rl=1.12, foot='hoof')
    m = 1. if stag else .80
    S.tube([(0, 1.02, -.34), (0, 1.07, -.46), (0, 1.28, -.60), (0, 1.47, -.70), (0, 1.585, -.775)], [.185 * m, .175 * m, .128 * m, .092 * (m + .05), .070], n=(1, 0, 0), f=.70, k=.08, bone='neck1')
    if stag: S.tube([(0, .93, -.50), (0, 1.10, -.60), (0, 1.32, -.69), (0, 1.47, -.755)], [.10, .105, .085, .055], n=(1, 0, 0), f=.75, k=.07, bone='neck1')     # fanon d'hiver
    for s in (-1, 1):
        X = lambda *p: V((p[0] * s, p[1], p[2]))
        S.mus(X(.070, 1.00, -.50), X(.045, 1.52, -.765), .042 * m, .45, X(.030, -.03, -.03), .5, k=.05, bone='neck1'); S.mus(X(.030, 1.20, -.33), X(.030, 1.58, -.720), .042 * m, .5, X(.02, 0, 0), .5, k=.05, bone='neck1')
        S.mus(X(.060, 1.12, -.42), X(.045, 1.55, -.750), .038 * m, .5, X(.034, -.02, 0), .45, k=.05, bone='neck2')
    head(S, H, stag)
    S.tube([(0, 1.135, .60), (0, 1.110, .690), (0, 1.030, .735), (0, .955, .742)], [.045, .040, .034, .010], 6, k=.03, bone='tail1', mat='tail', n=(1, 0, 0), f=1.2)
    S.J = j; S.H = H; return S
