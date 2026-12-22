"""L'Écorché : loup géant sans peau (os, muscles, tendons, mâchoire décrochée)."""
import sys; from build import *; import canid
from canid import J as J0, body, neck

J = dict(J0); J.pop('ear', None)
J.update(head=(0, .845, -.505), jaw=(0, .828, -.560), tail1=(0, .690, .400), tail2=(0, .640, .520), tail3=(0, .540, .640), tail4=(0, .420, .740))
HK = 1.24     # crâne démesuré

def skull():
    """Crâne de canidé : crête sagittale, arcades, orbites, fosse nasale, dents carnassières ; mandibule à part (os 'jaw')."""
    S = Sculpt(); o = np.array(J['head']); H = lambda x, y, z: np.array((x, y, z)) * HK + o; r = lambda x: x * HK
    def rc(a, b, ra, rb, k=.01, **kw): S.rc(H(*a), H(*b), r(ra), r(rb), k=k, **kw)
    def tube(p, rad, seg=8, **kw): S.tube([H(*q) for q in p], [r(x) for x in rad], seg, **kw)
    B = dict(mat='bone', bone='head')
    rc((0, .018, -.030), (0, .022, -.085), .037, .034, **B)
    rc((0, .052, -.004), (0, .058, -.075), .011, .006, k=.008, n=(1, 0, 0), f=.35, **B)                      # crête sagittale
    rc((-.034, .030, .004), (.034, .030, .004), .009, .009, k=.010, n=(0, 0, 1), f=.6, **B)                   # crête nuchale
    rc((0, .004, -.09), (0, .000, -.150), .030, .026, k=.02, **B)
    tube([(0, .026, -.105), (0, .013, -.150), (0, .002, -.205), (0, -.004, -.258)], [.024, .0165, .0135, .0105], k=.012, **B)  # chanfrein concave
    tube([(0, -.012, -.130), (0, -.016, -.200), (0, -.020, -.262)], [.0265, .0190, .0140], k=.012, n=(1, 0, 0), f=1.05, **B)
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z)
        rc(q(.016, .036, -.098), q(.034, .029, -.104), .015, .0065, k=.012, **B)                                 # processus postorbitaire
        tube([q(.036, -.002, -.045), q(.060, -.004, -.070), q(.060, -.006, -.105), q(.040, -.008, -.140)], [.0085, .0085, .0095, .0125], k=.008, n=(0, 1, 0), f=1.35, **B)   # arcade zygomatique
        rc(q(.021, .009, -.140), q(.018, .000, -.215), .010, .008, k=.012, **B)
        tube([q(.030, -.024, -.110), q(.026, -.028, -.165), q(.0165, -.030, -.230), q(.0115, -.030, -.268)], [.0085, .0090, .0085, .0080], k=.008, **B)   # arcade dentaire
        rc(q(.0175, -.022, -.235), q(.017, -.030, -.250), .0095, .0085, k=.008, **B)                              # racine du croc
        S.rc(H(*q(.040, .012, -.119)), H(*q(.030, .010, -.112)), r(.0195), r(.0165), k=.004, op=-1)                 # orbite
        S.rc(H(*q(.046, .020, -.060)), H(*q(.044, -.030, -.075)), r(.0125), r(.012), k=.008, op=-1)                 # fosse temporale
        S.rc(H(*q(.0235, -.002, -.158)), H(*q(.0230, -.002, -.162)), r(.0035), r(.0030), k=.003, op=-1)
        rc(q(.030, .010, -.1130), q(.0302, .010, -.1132), .0145, .0145, k=.0008, mat='eye', bone='head')           # œil sans paupière
        # muscles temporal et masséter, lambeaux
        S.mus(H(*q(.018, .050, -.020)), H(*q(.046, .008, -.086)), r(.024), .4, np.array(q(.010, .008, 0)), .3, n=(s, .6, 0), f=.6, k=.004, mat='muscle', bone='head')
        S.mus(H(*q(.030, .030, .000)), H(*q(.044, .000, -.078)), r(.020), .4, np.array(q(.012, 0, .004)), .3, n=(s, .3, 0), f=.6, k=.004, mat='muscle', bone='head')
        S.mus(H(*q(.056, -.008, -.092)), H(*q(.044, -.052, -.046)), r(.0165), .5, np.array(q(.006, 0, .004)), .4, n=(1, 0, 0), f=.65, k=.004, mat='muscle', bone='head')
    S.rc(H(0, .000, -.292), H(0, -.006, -.258), r(.0125), r(.0095), k=.004, op=-1)                                 # ouverture nasale
    rc((0, -.004, -.262), (0, -.012, -.255), .0012, .0012, k=.001, **B)
    def tooth(a, b, ra, bone, bend=(0, 0, 0), rt=.0008):
        a, b = np.array(a), np.array(b); m = (a + b) / 2 + np.array(bend); S.tube([H(*a), H(*m), H(*b)], [r(ra), r(ra * .78), r(rt)], 5, k=.0015, mat='tooth', bone=bone)
    rng = np.random.RandomState(4)
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z)
        tooth(q(.0165, -.030, -.252), q(.0190, -.066, -.256), .0068, 'head', q(.003, 0, -.005))                      # crocs
        for i in range(3): tooth(q(.0030 + .0042 * i, -.034, -.276 + .0025 * i), q(.0032 + .0046 * i, -.049 - .003 * i, -.279 + .002 * i), .0030, 'head')
        for i, (z, L, w) in enumerate(((-.232, .012, .0035), (-.214, .015, .0042), (-.194, .017, .0048), (-.170, .024, .0066), (-.148, .017, .0066), (-.130, .012, .0060))):
            x = np.interp(z, [-.27, -.23, -.165, -.11], [.0115, .0165, .0265, .031]); tooth(q(x, -.031, z), q(x + .001, -.031 - L * 1.15, z - .002), w, 'head')
            if i > 2: tooth(q(x, -.031, z + .007), q(x, -.031 - L * .75, z + .007), w * .8, 'head')
    # --- mandibule (fermée à la sculpture ; l'os 'jaw' la laisse pendre)
    D = dict(mat='bone', bone='jaw'); y0 = -.070
    for s in (-1, 1):
        q = lambda x, y, z: (x * s, y, z)
        rc(q(.034, -.018, -.056), q(.046, -.018, -.056), .0070, .0070, k=.006, **D)
        rc(q(.042, -.018, -.058), q(.041, -.052, -.062), .0110, .0140, k=.010, n=(1, 0, 0), f=.55, **D)
        rc(q(.044, -.020, -.072), q(.044, .010, -.078), .0110, .0055, k=.008, n=(1, 0, 0), f=.4, **D)
        rc(q(.040, -.060, -.056), q(.044, -.062, -.040), .0075, .0040, k=.006, **D)
        tube([q(.041, -.054, -.068), q(.036, -.066, -.110), q(.026, -.070, -.165), q(.0145, -.069, -.225), q(.0065, -.064, -.262)], [.0130, .0135, .0120, .0105, .0095], k=.008, n=(1, 0, 0), f=.72, **D)
        tooth(q(.0125, -.058, -.250), q(.0150, -.026, -.264), .0062, 'jaw', q(.004, 0, -.003))
        for i in range(3): tooth(q(.0026 + .0034 * i, -.056, -.266 + .002 * i), q(.0028 + .0036 * i, -.044, -.270 + .002 * i), .0026, 'jaw')
        for z, L, w in ((-.228, .012, .0035), (-.208, .015, .0042), (-.186, .017, .0048), (-.158, .023, .0068), (-.134, .015, .0062), (-.116, .010, .0050)):
            x = np.interp(z, [-.25, -.22, -.165, -.11], [.0125, .0150, .0260, .0360]); tooth(q(x, -.059, z), q(x + .001, -.059 + L * 1.1, z - .003), w, 'jaw')
        # muscle déchiré entre arcade et mandibule
        S.mus(H(*q(.052, -.010, -.098)), H(*q(.044, -.058, -.072)), r(.0085), .5, np.array(q(.004, 0, 0)), .4, k=.003, mat='muscle', bone='head')
    rc((0, -.063, -.262), (0, -.070, -.235), .0085, .0070, k=.010, **D)
    S.tube([H(0, -.050, -.080), H(0, -.054, -.140), H(.004, -.052, -.200), H(.010, -.048, -.245)], [r(.015), r(.016), r(.0135), r(.007)], 8, k=.004, n=(0, 1, 0), f=.55, mat='tongue', bone='jaw')
    S.rc(H(0, -.040, -.030), H(0, -.052, -.078), r(.024), r(.018), k=.012, mat='deep', bone='head')
    return S

def tail(S):
    P = spline([J['tail1'], J['tail2'], J['tail3'], J['tail4'], (0, .31, .81)], 5); n = len(P) - 1
    for i in range(n):
        u = i / n; b = f'tail{min(4, 1 + int(u * 4))}'; r = .017 * (1 - u) + .0045; a = P[i] * .86 + P[i + 1] * .14; c = P[i] * .14 + P[i + 1] * .86
        S.rc(a, c, r * .72, r * .66, k=.004, mat='bone', bone=b); S.rc(P[i] - (0, 0, 0), P[i] + (P[i + 1] - P[i]) * .16, r * 1.05, r * 1.0, k=.004, mat='bone', bone=b)
        S.rc(P[i], P[i] + np.array((0, r * 2.0, r * .8)), r * .5, r * .22, k=.004, mat='bone', bone=b)
        for s in (-1, 1): S.rc(P[i] + (s * r * .8, -r * .2, 0), P[i + 1] + (s * r * .7, -r * .2, 0), r * .36, r * .32, k=.004, mat='tendon' if i % 3 else 'muscle', bone=b)

def disp(h):
    """Fibres, veines, fascias, déchirures."""
    P, M = h.P0, h.M; g = lambda k: M.get(k, np.zeros(len(P)))
    fib = lic(P, h.F, .0065, .05, 13, 3); d = (fib - .5) * .0040 * g('muscle')
    d += (lic(P, h.F, .0035, .03, 9, 8) - .5) * .0016 * g('tendon'); v = ridge(P, (26, 26, 17), 5, 1); d += ss(.90, .985, v) * .0016 * g('muscle')
    b = fbm(P, 60, 9, 4); d += (b - .5) * .0022 * g('bone') - ss(.62, .75, fbm(P, 120, 3, 2)) * .0009 * g('bone')
    d += (fbm(P, 45, 21, 3) - .5) * .008 * g('deep'); d += (fbm(P, 9, 2, 3) - .5) * .008 * (g('muscle'))
    return d

def shade(c):
    P = c.P0; M = c.M; g = lambda k: M.get(k, np.zeros(len(P))); n = len(P); cav = np.clip(c.cav, 0, 1); hi = np.clip(-c.cav, 0, 1)
    f1 = lic(P, c.F, .0042, .06, 15, 3); f2 = lic(P, c.F, .0022, .03, 11, 13); big = fbm(P, 7, 31, 4); mid = fbm(P, 28, 32, 4)
    mus = lerp(srgb('2a090b')[None], srgb('6e221d')[None], ss(.3, .75, f1 * .6 + f2 * .25 + mid * .25)); mus = lerp(mus, srgb('3a0c12')[None], ss(.45, .7, big) * .7)
    fas = ss(.60, .80, f1 * .55 + f2 * .35 + fbm(P, 15, 40, 3) * .35 - .12); mus = lerp(mus, srgb('8f6a5e')[None], fas * .5)                 # aponévrose
    ten = np.maximum(ss(.20, .05, c.T), ss(.76, .94, c.T)) * ss(.35, .6, f2 * .5 + mid * .6); tc = lerp(srgb('94735f')[None], srgb('d2bea2')[None], f1)
    mus = lerp(mus, tc, ten * .85)
    fat = ss(.60, .72, fbm(P, 17, 50, 4)) * ss(.0, .45, c.cav2 + .25); mus = lerp(mus, lerp(srgb('a5824a')[None], srgb('d3b67c')[None], mid), fat * .55)
    v = ridge(P, (26, 26, 17), 5, 1); mus = lerp(mus, srgb('2a0c1c')[None], ss(.91, .98, v) * .75)
    bone = lerp(srgb('766347')[None], srgb('bfae8b')[None], ss(.25, .75, mid * .6 + big * .4)); bone = lerp(bone, srgb('4a2a1c')[None], ss(.05, .7, cav + .25 * (fbm(P, 60, 61, 3) - .45)) * .85)
    bone = lerp(bone, srgb('5c1512')[None], ss(.52, .68, fbm(P, 11, 62, 4)) * .55); bone = lerp(bone, srgb('efe4c8')[None], hi * .35)
    crack = ss(.955, .99, ridge(P, 21, 63, 2)); bone = lerp(bone, srgb('30180f')[None], crack * .7)
    tooth = lerp(srgb('cdbb8a')[None], srgb('efe6cb')[None], hi * .6 + .3 * mid); tooth = lerp(tooth, srgb('3e1c10')[None], ss(0, .6, cav) * .9); tooth = lerp(tooth, srgb('6a1512')[None], ss(.55, .7, fbm(P, 40, 64, 3)) * .5)
    deep = lerp(srgb('1c0406')[None], srgb('4e1214')[None], mid); eye = np.tile(srgb('c9c2ae'), (n, 1)); ton = lerp(srgb('5a1a20')[None], srgb('8e3a3c')[None], mid)
    claw = lerp(srgb('1a1310')[None], srgb('4d3c2c')[None], hi); pad = np.tile(srgb('2a1512'), (n, 1))
    col = sum(g(k)[:, None] * x for k, x in (('muscle', mus), ('tendon', tc), ('bone', bone), ('tooth', tooth), ('deep', deep), ('eye', eye), ('tongue', ton), ('claw', claw), ('pad', pad), ('skin', mus)))
    rough = g('muscle') * (.30 + .18 * mid) + g('tendon') * .36 + g('bone') * (.52 + .2 * mid) + g('tooth') * .30 + g('deep') * .28 + g('eye') * .08 + g('tongue') * .25 + g('claw') * .4 + g('pad') * .6
    # yeux : iris et pupille par rayon dans l'axe du regard
    glow = np.zeros(n)
    if g('eye').max() > .1:
        o = np.array(J['head'])
        for s in (-1, 1):
            e = np.array((.030 * s, .010, -.113)) * HK + o; ax = np.array((.72 * s, .10, -.68)); ax /= np.linalg.norm(ax); d = P - e; d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9; k = (d * ax).sum(1)
            m = g('eye') * (P[:, 0] * s > 0); iris = ss(.80, .86, k) * m; pup = ss(.955, .972, k) * m
            col = lerp(col, srgb('c06a18')[None], iris); col = lerp(col, srgb('0a0403')[None], pup); glow += iris * (1 - pup); col = lerp(col, srgb('8a1a14')[None], m * (1 - iris) * ss(.86, .96, ridge(P, 90, 70, 2)) * .8)
    # sang qui stagne, extrémités noircies
    bl = ss(.50, .72, fbm(P * np.array((1, .45, 1)), 13, 80, 4) + .25 * cav) * (1 - g('eye')) * (1 - .6 * g('tooth')); col = lerp(col, srgb('33060a')[None], bl * .7); rough = rough * (1 - .45 * bl)
    low = ss(.16, .0, P[:, 1]); col = lerp(col, srgb('1d120d')[None], low * .6 * ss(.3, .6, mid)); rough = rough + low * .15
    col = col * (.55 + .45 * c.ao[:, None]) * (1 - .35 * cav[:, None])
    h = (f1 - .5) * .0022 * g('muscle') + (f2 - .5) * .0010 * (g('muscle') + g('tendon')) + (fbm(P, 130, 90, 3) - .5) * .0012 * g('bone')
    return dict(rgb=col, rough=rough, glow=glow, height=h)

SC = 1.95
def pose(v):
    """Échelle, dos voûté, encolure tendue."""
    q = v * SC; z = q[:, 2]; u = ss(.55, 1.2, q[:, 1]); q[:, 1] += (.09 * np.exp(-((z - .12) / .40) ** 2) + .10 * np.exp(-((z + .45) / .30) ** 2)) * u; return q

def make(out, tex=1024):
    S = Sculpt(); S.slim = .88; body(S, J, True); neck(S, J, True); tail(S)
    # boyaux qui pendent du flanc ouvert
    rng = np.random.RandomState(2)
    for i in range(5):
        a = np.array((rng.uniform(-.03, .03), .56, .06 + .035 * i)); S.tube([a, a + (rng.uniform(-.02, .02), -.05 - .03 * rng.rand(), .02), a + (rng.uniform(-.03, .03), -.02, .05 + .02 * rng.rand())], [.012, .015, .011], 8, k=.005, mat='deep', bone='spine')
    B = canid.bones(J); h = np.array(J['head'])
    parts = [Part('corps', S, .0026, 9600, [((.09, .02, -.29), .09, 1.35), ((-.09, .02, -.29), .09, 1.35), ((.09, .02, .32), .09, 1.35), ((-.09, .02, .32), .09, 1.35)], disp),
             Part('crane', skull(), .0016, 5000, [], disp, boost=1.75)]
    return assemble('ecorche', parts, B, shade, out, tex, place=Place(pose), aores=.012, aoreach=.16, tm=.0025, tb=.022)

if __name__ == '__main__': make(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1024)
