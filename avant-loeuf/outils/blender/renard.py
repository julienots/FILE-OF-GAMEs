"""Renard roux (Vulpes vulpes) : volume par champ de distances, maillage, depliage, cuisson, nappes de poils, squelette, export GLB.
Usage : python3.13 renard.py <dossier de sortie modeles/> [--brouillon] [--forme apercu.png]
Repere de travail : X droite, Y avant, Z haut, metres. Export : (x, z, -y), le renard regarde vers -Z. Moitie droite modelisee, puis miroir."""
import sys, os, json, struct, time
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage, sparse
V = lambda *a: np.array(a, np.float32)
rng = np.random.default_rng(7)
T0 = time.time()
def dit(*a): print("[%5.1fs]" % (time.time() - T0), *a, flush=True)

# ------------------------------------------------------------------ squelette (moitie droite, x >= 0)
AXE = {  # nom : (parent, position)
 "racine": (None, (0, 0, 0)), "bassin": ("racine", (0, -.200, .345)),
 "dos1": ("bassin", (0, -.115, .352)), "dos2": ("dos1", (0, -.030, .350)), "dos3": ("dos2", (0, .055, .348)),
 "cou1": ("dos3", (0, .140, .350)), "cou2": ("cou1", (0, .200, .388)), "tete": ("cou2", (0, .250, .428)),
 "queue1": ("bassin", (0, -.258, .345))}
AQ = np.radians(-24.); LQ = .084
for i in range(2, 6): AXE["queue%d" % i] = ("queue%d" % (i - 1), (0, -.258 - LQ * (i - 1) * np.cos(AQ), .345 + LQ * (i - 1) * np.sin(AQ)))
BOUT_QUEUE = (0, -.258 - LQ * 5 * np.cos(AQ), .345 + LQ * 5 * np.sin(AQ))
AV = [(.028, .120, .380), (.042, .192, .288), (.039, .118, .208), (.036, .131, .086), (.035, .146, .024), (.035, .188, .010)]
AR = [(.036, -.205, .322), (.050, -.146, .226), (.041, -.243, .122), (.039, -.226, .026), (.039, -.184, .010)]
for i, n in enumerate(["omoplate", "bras", "avantbras", "paturon", "patte"]):
    AXE[n + "_d"] = ("dos3" if i == 0 else ["omoplate", "bras", "avantbras", "paturon"][i - 1] + "_d", AV[i])
for i, n in enumerate(["cuisse", "jambe", "jarret", "pied"]):
    AXE[n + "_d"] = ("bassin" if i == 0 else ["cuisse", "jambe", "jarret"][i - 1] + "_d", AR[i])

# ------------------------------------------------------------------ repere de la tete, en mm : s vers la truffe, u vers le haut
PT = np.radians(-13.); H0 = V(0, .258, .436)
FT = V(0, np.cos(PT), np.sin(PT)); UT = V(0, -np.sin(PT), np.cos(PT))
def tete(x, y, z):
    dy, dz = y - H0[1], z - H0[2]
    return x * 1e3, (dy * FT[1] + dz * FT[2]) * 1e3, (dy * UT[1] + dz * UT[2]) * 1e3
def de_tete(p):  # (x,s,u) mm -> monde
    p = np.asarray(p, np.float32) * 1e-3
    return np.stack([p[..., 0], H0[1] + p[..., 1] * FT[1] + p[..., 2] * UT[1], H0[2] + p[..., 1] * FT[2] + p[..., 2] * UT[2]], -1)
GOND = (40., -12.); BAILLE = np.radians(26.)   # charniere (s,u) et ouverture du modele de travail
AXE["machoire"] = ("tete", tuple(de_tete((0, *GOND))))
AXE["oreille_d"] = ("tete", tuple(de_tete((27, 20, 28))))
S_ = [-8, 0, 8, 20, 35, 50, 62, 72, 80, 87, 95, 106, 119, 131, 140, 145.5, 149]
HAUT = [10, 22, 28.5, 33.5, 36, 34.5, 31, 26.5, 22.4, 19.4, 17.2, 15.2, 13.4, 12, 10.8, 8.4, 3]
BAS = [18, 28, 33, 36.5, 37, 35.5, 33.6, 31.8, 30, 28.4, 26.6, 24, 21.2, 17.8, 13.6, 9, 3]
LARG = [18, 29, 37, 43, 45, 42.5, 38, 33, 28.2, 24, 20.6, 17.8, 15.8, 14.2, 12.2, 9, 3.5]
CENT = [-4, -5, -6.5, -8, -9, -8, -6.5, -5, -4, -3.4, -3, -3, -2.6, -1.4, -.4, .4, 1]
from scipy.interpolate import PchipInterpolator as Pc
_f = {k: Pc(S_, v) for k, v in dict(h=HAUT, b=BAS, l=LARG, c=CENT).items()}
_g = np.linspace(-8, 149, 1601)
def tab(k, s): return np.interp(s, _g, _f[k](_g)).astype(np.float32)
LEVRE = Pc([60, 80, 88, 96, 106, 119, 133, 143, 152], [-10, -12.6, -13.8, -13.6, -12, -9.4, -6.8, -4.4, -3])
_lv = LEVRE(np.linspace(60, 152, 921))
def levre(s): return np.interp(s, np.linspace(60, 152, 921), _lv).astype(np.float32)
COIN = 48.   # rayon de la commissure autour de la charniere
def crane(x, s, u):
    h, b, l, c = tab("h", s), tab("b", s), tab("l", s), tab("c", s)
    dv = u - c; r = np.where(dv > 0, dv / (h - c), dv / (b + c))
    n = 2.15
    q = ((np.abs(x) / l) ** n + np.abs(r) ** n) ** (1 / n)
    d = (q - 1) * np.minimum(l, .5 * (h + b)) * .93
    return np.maximum(d, np.maximum(-8 - s, s - 149))
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def rc(x, y, z, a, b, ra, rb, ex=1.):  # cone arrondi, ex : aplatissement en x
    ax, ay, az = a; dx, dy, dz = (b[0] - ax) / ex, b[1] - ay, b[2] - az
    px, py, pz = (x - ax) / ex, y - ay, z - az
    t = np.clip((px * dx + py * dy + pz * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
    return (np.sqrt((px - t * dx) ** 2 + (py - t * dy) ** 2 + (pz - t * dz) ** 2) - (ra + (rb - ra) * t)) * min(1, ex)
def ell(x, y, z, c, r, inc=0.):  # ellipsoide incline dans le plan yz
    dx, dy, dz = x - c[0], y - c[1], z - c[2]; ca, sa = np.cos(inc), np.sin(inc)
    a, b = dy * ca + dz * sa, -dy * sa + dz * ca
    q = np.sqrt((dx / r[0]) ** 2 + (a / r[1]) ** 2 + (b / r[2]) ** 2)
    return (q - 1) * min(r)
# oeil : centre, repere local (e1 lateral vers l'arriere, e2 haut, e3 regard)
OEIL = np.array([22.5, 75.5, 12.8]); ROEIL = 8.6
_a, _b = np.radians(40.), np.radians(8.)
E3 = np.array([np.sin(_a) * np.cos(_b), np.cos(_a) * np.cos(_b), np.sin(_b)])
E1 = np.cross([0, 0, 1.], E3); E1 = -E1 / np.linalg.norm(E1); E2 = np.cross(E1, E3); E2 *= np.sign(E2[2])
_i = np.radians(24.)  # obliquite : coin interne bas
E1, E2 = E1 * np.cos(_i) + E2 * np.sin(_i), E2 * np.cos(_i) - E1 * np.sin(_i)
def amande(x, s, u, ouv=1.):  # <0 dans la fente des paupieres (mm)
    dx, ds, du = x - OEIL[0], s - OEIL[1], u - OEIL[2]
    a = dx * E1[0] + ds * E1[1] + du * E1[2]; b = dx * E2[0] + ds * E2[1] + du * E2[2]; c = dx * E3[0] + ds * E3[1] + du * E3[2]
    m = np.clip(1 - (np.abs(a) / 8.8) ** 2.2, 0, 1)
    haut, bas = 5.3 * m ** .8, 4.3 * m
    return np.maximum(np.where(b > 0, b - haut * ouv, -b - bas * ouv), (np.abs(a) - 8.8) * .8), a, b, c
# oreille : nappe parametrique epaissie
H_OR = 75.
def nappe_oreille(nv=90, nt=61):
    v, t = np.meshgrid(np.linspace(0, 1, nv), np.linspace(-1, 1, nt), indexing="ij")
    w = 27.5 * np.clip(1 - v ** 1.75, 0, 1) ** .86 * (1 - .16 * np.exp(-((v) / .12) ** 2))
    prof = (21 * (1 - v) ** 1.15 + 1.6) * np.clip(w / 25.5, 0, 1) ** .3
    ang = t * 1.28
    lat = w * np.sin(ang) / np.sin(1.28); rec = prof * (np.cos(ang) - np.cos(1.28)) / (1 - np.cos(1.28))
    # axes : haut penche dehors, ouverture vers avant-dehors
    pen = np.radians(22.); inc = np.radians(-6.)
    up = np.array([np.sin(pen), np.sin(inc), np.cos(pen)]); up /= np.linalg.norm(up)
    ouv = np.array([np.sin(np.radians(30)), np.cos(np.radians(30)), 0]); ouv -= up * ouv.dot(up); ouv /= np.linalg.norm(ouv)
    la = np.cross(ouv, up); la *= np.sign(la[0])
    base = np.array([28.5, 21., 17.])
    P = base + (v * H_OR)[..., None] * up + lat[..., None] * la - rec[..., None] * ouv + (4.5 * v * v)[..., None] * -ouv
    return P, v, t, up, la, ouv
PO, VO, TO, UPO, LAO, OUO = nappe_oreille()
_kdo = cKDTree(PO.reshape(-1, 3))
def oreille(x, s, u):
    sh = x.shape; P = np.stack([x, s, u], -1).reshape(-1, 3)
    d, i = _kdo.query(P, workers=-1, distance_upper_bound=14.)
    ok = np.isfinite(d); v = np.zeros(len(d)); v[ok] = VO.reshape(-1)[i[ok]]
    d = np.where(ok, d - (1.9 - .75 * v), 14.)
    return d.reshape(sh).astype(np.float32)

# ------------------------------------------------------------------ groupes de volumes : liste (fonction, boite, k)
YT = [-.272, -.262, -.245, -.215, -.17, -.12, -.06, 0, .06, .11, .155, .195, .225, .245, .252]
TH = [.328, .349, .362, .374, .381, .3835, .3835, .3835, .3845, .386, .381, .368, .350, .332, .320]
TB = [.318, .292, .274, .256, .251, .2545, .249, .237, .224, .216, .218, .233, .255, .282, .312]
TL = [.004, .022, .034, .043, .0475, .0480, .050, .0530, .056, .0565, .0535, .047, .037, .021, .004]
_t = {k: Pc(YT, v) for k, v in dict(h=TH, b=TB, l=TL).items()}; _gy = np.linspace(-.272, .252, 2000)
def tronc(x, y, z):
    h, b, l = (np.interp(y, _gy, _t[k](_gy)).astype(np.float32) for k in "hbl")
    c = b + (h - b) * .53; dv = z - c; r = np.where(dv > 0, dv / (h - c), dv / (c - b))
    # section en oeuf : dos plus etroit, ventre rond
    lz = l * (1 - .13 * np.clip(r, 0, 1) ** 2 - .10 * np.clip(-r, 0, 1) ** 2)
    q = ((np.abs(x) / lz) ** 2.15 + np.abs(r) ** 2.15) ** (1 / 2.15)
    d = (q - 1) * np.minimum(l, (h - b) * .5) * .92
    return np.maximum(d, np.maximum(-.272 - y, y - .252))
RQ = Pc([0, .06, .16, .30, .45, .60, .74, .86, .95, 1.0], [.019, .0235, .034, .0455, .0515, .0520, .0465, .0345, .0185, .003])
_rq = RQ(np.linspace(0, 1, 500))
def queue(x, y, z):
    a = AXE["queue1"][1]; d = [BOUT_QUEUE[i] - a[i] for i in range(3)]; L2 = d[1] ** 2 + d[2] ** 2
    t = np.clip(((y - a[1]) * d[1] + (z - a[2]) * d[2]) / L2, -.02, 1)
    r = np.interp(t, np.linspace(0, 1, 500), _rq).astype(np.float32)
    return (np.sqrt(x ** 2 + (y - a[1] - t * d[1]) ** 2 + (z - a[2] - t * d[2]) ** 2) - r) * .93
def P(j, dx=0, dy=0, dz=0): return (j[0] + dx, j[1] + dy, j[2] + dz)
def boite(*pts, m=.05):
    a = np.array(pts); return a.min(0) - m, a.max(0) + m
def prim(a, b, ra, rb, k, ex=1.): return (lambda x, y, z: rc(x, y, z, a, b, ra, rb, ex), boite(a, b, m=max(ra, rb) * 1.2 + k * 1.15), k)
def epl(c, r, inc, k): return (lambda x, y, z: ell(x, y, z, c, r, inc), boite(c, m=max(r) + k * 1.15), k)
def orteils(c, avant):  # patte ovale, quatre doigts serres, les deux du milieu en avant
    x0, y0 = c[0], c[1]; L = []
    L.append(prim((x0, y0 - .002, .0165), (x0, y0 + .017, .0150), .0125, .0122, .005, 1.1))
    for dx, dyb, dyt, r in [(-.0102, .004, .0225, .0062), (-.0040, .012, .0325, .0064), (.0040, .012, .0325, .0064), (.0102, .004, .0225, .0062)]:
        L.append(prim((x0 + dx * .8, y0 + dyb, .0150), (x0 + dx, y0 + dyt, .0082), r + .0016, r, .0028))
    L.append(prim((x0, y0 - .002, .0085), (x0, y0 + .010, .0065), .0085, .0075, .003, 1.2))  # coussinet
    return L
A, B = AV, AR
G = {
 "tronc": [(tronc, ((0, -.31, .16), (.10, .29, .44)), .01),
   prim((0, .100, .305), (0, .232, .398), .062, .0455, .030, .88),   # encolure
   prim((0, .165, .300), (0, .262, .392), .050, .0365, .030, .92)],  # gorge et collerette
 "queue": [(queue, ((-.01, -.70, .10), (.09, -.18, .44)), .022)],
 "avant": [epl((.044, .150, .318), (.020, .046, .074), np.radians(28), .022),          # epaule
   prim(P(A[1], -.004, -.004), P(A[2], .000, .006, .008), .034, .0225, .020, .72),     # bras
   prim(P(A[1], 0, -.045, .010), P(A[2], .001, -.006, .010), .030, .0150, .018, .62),  # triceps
   prim(P(A[2], 0, .001, .002), P(A[3], 0, .000, .002), .0178, .0092, .012, .88),   # avant-bras
   prim(P(A[2], 0, -.010, .008), P(A[2], 0, -.002, -.02), .0110, .0090, .008, .8),     # olecrane
   prim(P(A[3], 0, .0015, .008), P(A[3], 0, .002, -.004), .0086, .0088, .004),             # carpe
   prim(P(A[3], 0, -.0075, -.004), P(A[3], 0, -.0085, -.010), .0052, .0042, .005),     # pisiforme
   prim(P(A[3], 0, 0, .002), P(A[4], 0, .001, -.002), .0092, .0112, .003, 1.05)] + orteils(A[4], True),
 "arriere": [epl((.043, -.196, .296), (.031, .058, .066), np.radians(-25), .024),      # croupe
   prim(P(B[0], .004, .004, -.012), P(B[1], -.004, -.006, .006), .046, .0285, .024, .62),   # cuisse avant
   prim(P(B[0], .003, -.032, -.018), P(B[1], -.004, -.045, -.012), .040, .0225, .022, .60),  # fessier, ischio
   prim(P(B[1], -.002, -.004, 0), P(B[2], 0, .004, .004), .0250, .0096, .016, .76),      # jambe
   prim(P(B[1], -.004, -.030, -.014), P(B[2], 0, -.0035, .010), .0165, .0062, .014, .7),    # mollet, tendon d'Achille
   prim(P(B[2], 0, .004, .004), P(B[2], 0, -.0045, .0045), .0100, .0078, .008, .9),         # pointe du jarret
   prim(P(B[2], 0, .003, .002), P(B[3], 0, .001, -.002), .0096, .0108, .004, .98)] + orteils(B[3], False),
}
def champ_tete(x, y, z, k=1.):  # gueule ouverte de BAILLE
    X, s, u = tete(x, y, z)
    F = crane(X, s, u)
    # joues en pointe, arcades, truffe
    F = smin(F, rc(X, s, u, (26, 46, -12), (42, 14, -18), 19, 13), 20)
    F = smin(F, rc(X, s, u, (8, 70, 17), (19, 60, 22), 10, 10), 12)
    cs, sn = np.cos(BAILLE), np.sin(BAILLE); ds, du = s - GOND[0], u - GOND[1]
    s2, u2 = GOND[0] + ds * cs - du * sn, GOND[1] + ds * sn + du * cs    # antecedent, machoire fermee
    F2 = crane(X, s2, u2); r = np.sqrt(ds * ds + du * du)
    lv, lv2 = levre(s), levre(s2); lg = tab("l", s); lg2 = tab("l", s2)
    dev = r - COIN - 2.5 * (1 - np.abs(X) / 26)            # devant la commissure
    haut = smax(F, np.minimum(dev, lv - u), 2.4)
    # palais et bouche creuse
    dedans = np.maximum(np.abs(X) - (lg - 4.6), np.maximum(s - 138, r * -1 + 22))
    haut = smax(haut, -np.maximum(dedans, np.maximum(u - (lv + 5.5), GOND[1] - 40 - u)), 1.5)
    bas = smax(F2 , np.maximum(u2 - lv2, np.maximum(s2 - 136, 46 - s2)), 2.4)
    fond = 3.2 + np.clip((120 - s2) * .05, 0, 2); ded2 = np.maximum(np.abs(X) - (lg2 - 5.4), np.maximum(s2 - 127, 22 - r))
    bas = smax(bas, -np.maximum(ded2, lv2 - fond - u2), 1.5)
    F = smin(haut, bas, 2.2)
    creux = np.maximum(np.maximum(dedans, u - (lv + 5.5)), -(u2 - (lv2 - fond)))   # vide entre palais et plancher
    F = smax(F, -creux, 1.2)
    # truffe
    F = smin(F, ell(X, s, u, (0, 144.5, 4), (7.8, 6.2, 6.8)), 1.6)
    F = smax(F, -ell(X, s, u, (4.5, 149.8, 3.4), (1.9, 3.4, 1.7)), .8)
    # paupieres
    e = np.sqrt((X - OEIL[0]) ** 2 + (s - OEIL[1]) ** 2 + (u - OEIL[2]) ** 2)
    F = smin(F, np.maximum(e - (ROEIL + 1.7), 0 * e - 50), 5.5)
    am, _, _, c = amande(X, s, u)
    F = smax(F, -np.maximum(np.maximum(am, 1 - c), e - 16), .7)
    F = np.maximum(F, -(e - ROEIL + .5))
    F = smin(F, oreille(X, s, u), 6.0)
    return F * 1e-3
G["tete"] = [(champ_tete, ((-.01, .215, .300), (.10, .425, .585)), .020)]

def champ(x, y, z, groupes=("tronc", "queue", "avant", "arriere", "tete")):
    """champ evalue sur une grille rectiligne (axes 1D)"""
    F = np.full((len(x), len(y), len(z)), .08, np.float32)
    for g in groupes:
        for fn, (lo, hi), k in G[g]:
            sl = tuple(slice(np.searchsorted(a, lo[i]), np.searchsorted(a, hi[i])) for i, a in enumerate((x, y, z)))
            if any(q.stop <= q.start for q in sl): continue
            X, Y, Z = np.meshgrid(x[sl[0]], y[sl[1]], z[sl[2]], indexing="ij")
            F[sl] = smin(F[sl], fn(X, Y, Z).astype(np.float32), k)
    return F
def axe(*segs):  # (debut, fin, pas)...
    L = [np.arange(a, b, p) for a, b, p in segs]; return np.unique(np.concatenate(L).round(6)).astype(np.float32)
def maille(brouillon=False):
    from skimage.measure import marching_cubes
    f = 1.7 if brouillon else 1.
    x = axe((0, .066, .0011 * f), (.066, .12, .0022 * f))
    y = axe((-.68, -.24, .003 * f), (-.24, -.17, .0016 * f), (-.17, .11, .0025 * f), (.11, .20, .0014 * f), (.20, .245, .002 * f), (.245, .42, .0010 * f))
    z = axe((-.004, .045, .0012 * f), (.045, .30, .0022 * f), (.30, .56, .0010 * f))
    F = champ(x, y, z); dit("champ", F.shape)
    p, t, _, _ = marching_cubes(F, 0.)
    p = np.stack([np.interp(p[:, i], np.arange(len(a)), a) for i, a in enumerate((x, y, z))], -1)
    # gradient lisse aux sommets
    from scipy.interpolate import RegularGridInterpolator as RGI
    g = RGI((x, y, z), F, bounds_error=False, fill_value=None); n = np.zeros_like(p); e = .0011
    for i in range(3):
        d = np.zeros(3); d[i] = e; q = p + d; r = p - d
        if i == 0: r[:, 0] = np.abs(r[:, 0])
        n[:, i] = g(q) - g(r)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    a = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    if (a * n[t[:, 0]]).sum() < 0: t = t[:, ::-1]
    p[:, 0] = np.where(p[:, 0] < 1e-5, 0, p[:, 0]); n[p[:, 0] == 0, 0] = 0
    # plus grand morceau seulement
    m = sparse.coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (len(p),) * 2)
    _, c = sparse.csgraph.connected_components(m, directed=False); k = np.bincount(c).argmax()
    garde = c == k; idx = np.cumsum(garde) - 1; t = idx[t[garde[t].all(1)]]
    dit("maillage dense", garde.sum(), len(t), "morceaux", c.max() + 1); return p[garde], n[garde], t

def apercu(fichier, P_, T_, vues, taille=(900, 620), couleurs=None, ech=24):
    import bpy
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    me = bpy.data.meshes.new("a"); me.from_pydata(P_.tolist(), [], T_.tolist()); me.shade_smooth()
    o = bpy.data.objects.new("a", me); sc.collection.objects.link(o)
    ma = bpy.data.materials.new("m"); ma.use_nodes = True; bs = ma.node_tree.nodes["Principled BSDF"]; bs.inputs["Roughness"].default_value = .6
    bs.inputs["Base Color"].default_value = (.5, .42, .35, 1); me.materials.append(ma)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .55, .6, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .5; sc.world = w
    l = bpy.data.lights.new("s", "SUN"); l.energy = 3; lo = bpy.data.objects.new("s", l); lo.rotation_euler = (.7, .5, .6); sc.collection.objects.link(lo)
    sc.render.engine = "CYCLES"; sc.cycles.samples = ech; sc.cycles.use_denoising = False; sc.render.resolution_x, sc.render.resolution_y = taille
    from PIL import Image
    ims = []
    for i, (pos, cib, foc) in enumerate(vues):
        c = bpy.data.cameras.new("c"); c.lens = foc; co = bpy.data.objects.new("c", c); co.location = pos
        co.rotation_euler = (Vector(cib) - Vector(pos)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(co); sc.camera = co
        sc.render.filepath = "%s_%d.png" % (fichier[:-4], i); bpy.ops.render.render(write_still=True); ims.append(Image.open(sc.render.filepath).convert("RGB"))
    n = 2; W, H = taille; pl = Image.new("RGB", (W * n, H * ((len(ims) + 1) // n)))
    for i, im in enumerate(ims): pl.paste(im, (i % n * W, i // n * H))
    pl.save(fichier)
VUES = [((2.6, -.02, .30), (0, -.1, .25), 75), ((1.1, 1.6, .5), (0, .05, .26), 62), ((.32, .85, .50), (0, .32, .425), 85), ((.65, .36, .44), (0, .33, .42), 85), ((0, 1.5, .42), (0, .2, .28), 70), ((.9, -1.5, .6), (0, -.1, .25), 60)]
if "--forme" in sys.argv:
    p, n, t = maille("--brouillon" in sys.argv)
    q = p * [-1, 1, 1]; m = len(p)
    apercu(sys.argv[sys.argv.index("--forme") + 1], np.vstack([p, q]), np.vstack([t, t[:, ::-1] + m]), VUES); dit("apercu"); sys.exit()

# ------------------------------------------------------------------ appartenance aux os
def dist_seg(p, a, b):
    a, b = np.asarray(a), np.asarray(b); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * d, axis=1), t
def champ_pts(p, g):
    F = np.full(len(p), .08, np.float32)
    for fn, (lo, hi), k in G[g]:
        m = ((p >= np.array(lo)) & (p <= np.array(hi))).all(1)
        if m.any(): q = p[m]; F[m] = smin(F[m], fn(q[:, 0], q[:, 1], q[:, 2]), k)
    return F
sig = lambda x: 1 / (1 + np.exp(-np.clip(x, -40, 40)))
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
OS = ["racine", "bassin", "dos1", "dos2", "dos3", "cou1", "cou2", "tete", "machoire"] + ["queue%d" % i for i in range(1, 6)]
OS += [n + c for c in "_g _d".split() for n in ("oreille", "omoplate", "bras", "avantbras", "paturon", "patte", "cuisse", "jambe", "jarret", "pied")]
IO = {n: i for i, n in enumerate(OS)}
POS = np.array([AXE[n.replace("_g", "_d")][1] for n in OS], float)
for i, n in enumerate(OS):
    if n.endswith("_g"): POS[i, 0] *= -1
PAR = [-1 if AXE[n.replace("_g", "_d")][0] is None else IO[AXE[n.replace("_g", "_d")][0][:-2] + n[-2:] if AXE[n.replace("_g", "_d")][0].endswith("_d") else AXE[n.replace("_g", "_d")][0]] for n in OS]
def doux(p, segs, h):  # partition douce selon la distance aux segments
    D = np.stack([dist_seg(p, a, b)[0] for a, b in segs], 1); h = np.asarray(h)
    W = np.exp(-(D - D.min(1, keepdims=True)) / h); return W / W.sum(1, keepdims=True)
def parties(p):
    """part de chaque region (0..1) en un point : tete, queue, avant, arriere, tronc"""
    d = {g: champ_pts(p, g) for g in ("queue", "avant", "arriere")}
    x, y, z = p.T; T = tronc(x, y, z); T = np.where((p[:, 1] < -.30) | (p[:, 1] > .29), .08, T)
    for fn, _, k in G["tronc"][1:]: T = smin(T, fn(x, y, z), k)
    m = (y > .2) & (z > .30); H = np.full(len(p), .08); H[m] = champ_tete(x[m], y[m], z[m])
    X, s, u = tete(x, y, z)
    te = sig((T - H) / .004 + (s - 4) / 7) * sig((s + 12 + .3 * u) / 5.)
    qu = sig((np.minimum(T, d["arriere"]) - d["queue"]) / .006) * ss(-.235, -.275, y) * ss(.05, .09, z)
    av = sig((np.minimum(T, .03) - d["avant"]) / .010) * (y > .0) * ss(.40, .36, z); ar = sig((np.minimum(T, .03) - d["arriere"]) / .010) * (y < -.06) * ss(.385, .345, z)
    av = np.maximum(av, ss(.205, .185, z) * (y > 0)); ar = np.maximum(ar, ss(.225, .19, z) * (y < -.05) * (1 - qu))
    te = np.where(s > 45, 1, te); av *= 1 - te; ar *= 1 - qu
    return te, qu, av, ar, np.clip(1 - te - qu - av - ar, 0, 1)
def poids_os(p, t):
    """poids par sommet du maillage dense (gueule ouverte), lisses sur la surface"""
    te, qu, av, ar, tr = parties(p); W = np.zeros((len(p), len(OS)), np.float32); J = lambda n: AXE[n][1]
    ch = ["bassin", "dos1", "dos2", "dos3", "cou1", "cou2"]; seg = [(J(a), J(b)) for a, b in zip(ch, ch[1:] + ["tete"])]
    seg[0] = ((0, -.26, .345), seg[0][1]); w = doux(p * [0, 1, 1], seg, .016) * tr[:, None]
    for i, n in enumerate(ch): W[:, IO[n]] += w[:, i]
    q = [J("queue%d" % i) for i in range(1, 6)] + [BOUT_QUEUE]; w = doux(p, list(zip(q, q[1:])), .012) * qu[:, None]
    for i in range(5): W[:, IO["queue%d" % (i + 1)]] += w[:, i]
    for chn, pts, m in ((("omoplate", "bras", "avantbras", "paturon", "patte"), AV, av), (("cuisse", "jambe", "jarret", "pied"), AR, ar)):
        w = doux(p, list(zip(pts, pts[1:])), [.012, .009, .005, .004, .003][-len(chn):]) * m[:, None]
        for i, n in enumerate(chn): W[:, IO[n + "_d"]] += w[:, i]
    # tete : oreille, machoire selon l'angle autour de la charniere
    X, s, u = tete(*p.T); ds, du = s - GOND[0], u - GOND[1]; r = np.hypot(ds, du)
    do, io = _kdo.query(np.stack([X, s, u], 1), workers=-1); vo = VO.reshape(-1)[io]
    wo = ss(7, 2.5, do) * ss(.03, .22, vo)
    a = np.arctan2(du, ds); al = np.arctan2(levre(np.clip(s, 60, 149)) - GOND[1], np.maximum(s - GOND[0], 20))
    wj = ss(0, BAILLE, al - a) * ss(-4, 22, ds) * (a > -2.6)
    dv = r > COIN + 1.5; wj = np.where(dv & (s > 60), (al - a > BAILLE * .5).astype(float), wj)
    W[:, IO["oreille_d"]] += te * wo; W[:, IO["machoire"]] += te * (1 - wo) * wj; W[:, IO["tete"]] += te * (1 - wo) * (1 - wj)
    W /= W.sum(1, keepdims=True) + 1e-9
    e = np.r_[t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]; n = len(p)
    A_ = sparse.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr(); A_ = ((A_ + A_.T) > 0).astype(np.float32)
    A_ = sparse.diags(1 / np.maximum(np.asarray(A_.sum(1)).ravel(), 1)) @ A_
    li = np.where(dv & (s > 60), 0, 1.) * np.where(z_bas(p), .5, 1.)
    for _ in range(60): W = W + (li * .6)[:, None] * (A_ @ W - W)
    return W / W.sum(1, keepdims=True)
def z_bas(p): return p[:, 2] < .13
def ferme(p, W, n=None):  # referme la gueule : le modele de repos a la bouche close
    c, sn = np.cos(BAILLE + .045), np.sin(BAILLE + .045); g = np.array(AXE["machoire"][1]); w = W[:, IO["machoire"]][:, None]
    R = np.array([[1, 0, 0], [0, c, -sn], [0, sn, c]])
    q = (p - g) @ R.T + g; q = p * (1 - w) + q * w
    if n is None: return q
    m = n * (1 - w) + (n @ R.T) * w; return q, m / (np.linalg.norm(m, axis=1, keepdims=True) + 1e-9)

# ------------------------------------------------------------------ bruit et robe
_perm = rng.random((64, 64, 64)).astype(np.float32)
def bruit(p, f):  # valeur -1..1
    q = p * f + 100.; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                o = o + _perm[(i[:, 0] + a) % 64, (i[:, 1] + b) % 64, (i[:, 2] + c) % 64] * np.abs(1 - a - t[:, 0]) * np.abs(1 - b - t[:, 1]) * np.abs(1 - c - t[:, 2])
    return o * 2 - 1
def fbm(p, f, n=3): return sum(bruit(p + 3.1 * i, f * 2 ** i) * .5 ** i for i in range(n)) / 1.75
C = lambda *a: np.array(a, float) / 255
ROUX, ROUX_S, FLANC, PALE, BLANC, GRIS = C(148, 85, 48), C(104, 64, 42), C(160, 105, 67), C(188, 152, 118), C(224, 214, 200), C(138, 120, 104)
NOIR, FAUVE = C(33, 28, 26), C(155, 96, 57)
def mel(a, b, m): return a + (b - a) * np.clip(m, 0, 1)[:, None]
def oreille_info(X, s, u, n):
    d, i = _kdo.query(np.stack([X, s, u], 1), workers=-1); v = VO.reshape(-1)[i]; t = TO.reshape(-1)[i]
    nl = np.stack([n[:, 0], n[:, 1] * FT[1] + n[:, 2] * FT[2], n[:, 1] * UT[1] + n[:, 2] * UT[2]], 1)
    # normale de la nappe, tournee vers l'ouverture
    Nn = np.cross(np.gradient(PO, axis=1), np.gradient(PO, axis=0)); Nn /= np.linalg.norm(Nn, axis=-1, keepdims=True) + 1e-9
    Nn *= np.sign((Nn * OUO).sum(-1, keepdims=True)); return d, v, t, (nl * Nn.reshape(-1, 3)[i]).sum(1)
def robe(p, n):
    """couleur sRGB 0..1 de la robe au point p (repos, gueule close) ; renvoie aussi rugosite et longueur de poil relative"""
    te, qu, av, ar, tr = parties(p); x, y, z = p.T; ax = np.abs(x); N1 = fbm(p, 38); N2 = fbm(p + 7, 120, 2)
    h = np.interp(y, _gy, _t["h"](_gy)); b = np.interp(y, _gy, _t["b"](_gy)); rr = (z - b) / (h - b) * 2 - 1
    # tronc : dos sombre, flancs clairs, ventre blanc
    c = mel(np.tile(FLANC, (len(p), 1)), ROUX, ss(-.1, .55, rr + N1 * .18)); c = mel(c, ROUX_S, ss(.45, .95, rr + N1 * .18) * .85)
    c = mel(c, PALE, ss(-.10, -.70, rr + N1 * .20)); c = mel(c, BLANC, ss(-.72, -1.02, rr + N1 * .12) * .92)
    c = mel(c, GRIS, ss(.02, -.10, y) * ss(-.7, .1, rr) * ss(.9, .5, rr) * (.42 + .30 * N1))             # arriere-train givre
    c = mel(c, ROUX_S, np.exp(-((y - .10 - .02 * N1) / .035) ** 2) * ss(-.2, .8, rr) * .45)                # croix des epaules
    cl = (y - .10) * .62 - (z - .335) * .78                                                                  # face avant du cou : bavette
    c = mel(c, BLANC, ss(.030, .062, cl + N1 * .010 - ax * .35) * ss(.13, .19, y + (.33 - z) * .35))
    # membres
    rx = mel(np.tile(ROUX, (len(p), 1)), FAUVE, .5 + N1); rx = mel(rx, PALE, ss(-.2, -.8, n[:, 0]) * .8 * (z > .10))
    ca = mel(rx, NOIR, ss(.215, .135, z + N1 * .022 - n[:, 1] * .022)); ci = mel(rx, PALE, ss(-.3, -.9, n[:, 1]) * ss(.30, .2, z) * .5)
    ci = mel(ci, NOIR, ss(.185, .105, z + N1 * .020 - n[:, 1] * .030) * .96); ci = mel(ci, C(120, 72, 42), ss(.13, .08, np.abs(z - .10)) * ss(-.2, -.9, n[:, 1]) * .45)
    # queue
    a = np.array(AXE["queue1"][1]); d = np.array(BOUT_QUEUE) - a; t = ((p - a) @ d) / (d @ d); hq = np.where(True, n[:, 2], 0)
    cq = mel(np.tile(C(158, 98, 58), (len(p), 1)), C(112, 78, 56), ss(-.1, .9, hq + N1 * .5) * .75); cq = mel(cq, C(196, 150, 108), ss(-.2, -.9, hq) * .55)
    cq = mel(cq, NOIR, np.exp(-((t - .17) / .05) ** 2) * ss(.3, .9, hq) * .6); cq = mel(cq, C(80, 56, 42), ss(.55, .84, t + N1 * .05) * .55)
    cq = mel(cq, C(234, 228, 218), ss(.845, .885, t + N1 * .035))
    # tete
    X, s, u = tete(x, y, z); X = np.abs(X); m1 = fbm(p + 3, 160, 2)
    ch = mel(np.tile(FAUVE, (len(p), 1)), ROUX, ss(-4, 18, u) * .7); ch = mel(ch, C(150, 92, 56), ss(76, 100, s) * ss(2, 12, u) * .55)
    ch = mel(ch, C(186, 132, 90), np.exp(-(((X - 15) / 6) ** 2 + ((s - 71) / 8) ** 2)) * ss(16, 24, u) * .35)
    lb = np.interp(s, [-10, 5, 25, 45, 62, 78, 92, 104, 118, 135, 149], [-13, -13, -13.5, -13, -10, -9, -5, -1.5, .5, 1, 0])
    ch = mel(ch, BLANC, ss(2.2, -2.2, u - lb + m1 * 2.5) * .98)
    dm, tm = dist_seg(np.stack([X, s, u], 1), (17, 88, 4), (13.5, 112, -2.5)); ch = mel(ch, C(58, 38, 30), ss(6.5, 1.5, dm + m1 * 1.5) * .72)
    am, *_ = amande(X, s, u); eo = np.sqrt((X - OEIL[0]) ** 2 + (s - OEIL[1]) ** 2 + (u - OEIL[2]) ** 2)
    pr = eo < 15; ch = mel(ch, NOIR * .7, ss(1.4, .4, am + m1 * .3) * pr); dl, _ = dist_seg(np.stack([X, s, u], 1), (17.5, 83.5, 8.5), (16, 91, 4)); ch = mel(ch, NOIR, ss(3, 1., dl) * .85)
    lv = levre(np.clip(s, 60, 149)); ch = mel(ch, NOIR, ss(1.5, .4, np.abs(u - lv)) * ss(90, 104, s) * .85)
    for k, (s0, u0) in enumerate([(s0, u0) for u0 in (-7, -3.6, -.4) for s0 in (112, 118, 124, 130)]):
        q = np.hypot(s - s0 - (k % 3) * .9, u - u0 - (s0 - 121) * .16); ch = mel(ch, C(60, 48, 42), ss(.95, .35, q) * (X > 5) * .75)
    dt = ell(X, s, u, (0, 144.5, 4), (7.8, 6.2, 6.8)); tr_ = ss(1., .2, dt); ch = mel(ch, C(22, 19, 20), tr_)
    # bouche
    dc = crane(X, s, u); inn = ss(-1.9, -2.9, dc) * (s > 62) * (s < 141) * (np.abs(u - lv) < 8) * (dt > .5) * ~((u < lv - .8) & (s > 126)); rose = mel(np.tile(C(112, 54, 52), (len(p), 1)), C(56, 25, 25), ss(112, 74, s)); rose = mel(rose, C(48, 28, 28), ss(116, 130, s))
    ch = mel(ch, rose, inn)
    do, vo, to, ins = oreille_info(X, s, u, n); eo_ = ss(5.5, 2.8, do) * (vo > .02)
    dos_o = mel(np.tile(FAUVE, (len(p), 1)), C(27, 22, 21), ss(.20, .46, vo + m1 * .06)); ino = mel(np.tile(C(206, 184, 164), (len(p), 1)), C(238, 230, 218), ss(.30, .75, np.abs(to) + m1 * .12) * .9)
    ino = mel(ino, C(128, 94, 82), ss(.50, .1, vo) * ss(.60, .2, np.abs(to)) * .65); ino = mel(ino, C(84, 64, 55), ss(.93, 1., np.abs(to)) * ss(.3, .6, vo) * .5)
    co = np.where(ins[:, None] > 0, ino, dos_o); ch = ch + (co - ch) * eo_[:, None]
    o = c * tr[:, None] + ca * av[:, None] + ci * ar[:, None] + cq * qu[:, None]; o = o / np.maximum(tr + av + ar + qu, 1e-6)[:, None]
    # raccord tete-cou : la joue blanche file dans la bavette
    o = o + (ch - o) * te[:, None]; mou = np.maximum(tr_, .55 * inn) * te
    o = o * (1 + .16 * N2 * (1 - mou) + .10 * N1 * (1 - mou))[:, None]
    rug = .82 - .50 * tr_ * te - .45 * inn * te
    return np.clip(o, 0, 1), rug, mou, dict(te=te, qu=qu, av=av, ar=ar, tr=tr, eo=eo_ * te, ins=ins, vo=vo, to=to, s=s, X=X, u=u, rr=rr, t=t, am=np.where(pr, am, 9), n1=N1)
def sens(p, n):
    """sens du poil : vecteur unitaire tangent"""
    te, qu, av, ar, tr = parties(p); x, y, z = p.T; o = np.zeros_like(p); X, s, u = tete(x, y, z)
    k = lambda *a: np.stack([np.broadcast_to(np.asarray(i, float), len(p)) for i in a], 1); f = ss(.10, .22, y)
    tq = k(.10, -1, -.32 - .25 * ss(.36, .28, z)); gorge = ss(.35, .9, n[:, 1] - .6 * n[:, 2]); tq = tq + (k(.25, -.75, -.9) - tq) * f[:, None]; tq = tq + (k(.12, -.15, -1) - tq) * (f * gorge)[:, None]
    d = np.array(BOUT_QUEUE) - AXE["queue1"][1]; d /= np.linalg.norm(d)
    o += tq * tr[:, None] + k(.05, -.22, -1) * av[:, None] + k(.05, -.50, -1) * ar[:, None] + k(*d) * qu[:, None]
    L = k(np.where(X > 12, .42 + .40 * ss(45, 15, s), .12), 0, 0) - FT * (1 - .1 * f)[:, None] - UT * (.12 + .35 * ss(5, -20, u))[:, None]
    do, vo, to, ins = oreille_info(np.abs(X), s, u, n); eo = ss(5.5, 2.8, do); up = UPO[1] * FT + UPO[2] * UT; up = up + np.array([UPO[0], 0, 0]); la = np.array([LAO[0], 0, 0]) + LAO[1] * FT + LAO[2] * UT
    Lo = up[None] - la[None] * (to * np.where(ins > 0, .55, -.1))[:, None]; L = L + (Lo - L) * eo[:, None]; o = o * (1 - te[:, None]) + L * te[:, None]
    o -= n * (o * n).sum(1, keepdims=True); return o / (np.linalg.norm(o, axis=1, keepdims=True) + 1e-6)

# ------------------------------------------------------------------ allegement, depliage, cuisson
import bpy
from PIL import Image, ImageDraw
SORTIE = sys.argv[1]; RES = 1024
def allege(p, t, cible, imp=None, uv=None, facteur=1.):
    """decimation par effondrement de Blender ; imp : importance 0..1 par sommet, uv : par coin"""
    me = bpy.data.meshes.new("d"); me.from_pydata(p.tolist(), [], t.tolist())
    if uv is not None: me.uv_layers.new(name="uv").data.foreach_set("uv", uv.reshape(-1).astype(np.float32))
    o = bpy.data.objects.new("d", me); bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = cible / len(t); m.use_collapse_triangulate = True
    if imp is not None:
        g = o.vertex_groups.new(name="i")
        for k in range(21): g.add(np.nonzero(np.round(imp * 20) == k)[0].tolist(), 1 - k / 20, "REPLACE")
        m.vertex_group = "i"; m.vertex_group_factor = facteur
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q = ev.to_mesh(); q.calc_loop_triangles()
    P2 = np.zeros(len(q.vertices) * 3, np.float32); q.vertices.foreach_get("co", P2); T2 = np.zeros(len(q.loop_triangles) * 3, np.int32); q.loop_triangles.foreach_get("vertices", T2)
    U2 = None
    if uv is not None:
        L = np.zeros(len(q.loop_triangles) * 3, np.int32); q.loop_triangles.foreach_get("loops", L); a = np.zeros(len(q.loops) * 2, np.float32); q.uv_layers[0].data.foreach_get("uv", a); U2 = a.reshape(-1, 2)[L]
    P2 = P2.reshape(-1, 3); T2 = T2.reshape(-1, 3); o.to_mesh_clear(); bpy.data.objects.remove(o)
    b = np.abs(P2[:, 0]) < 4e-4; P2[b, 0] = 0; return P2, T2, U2
def deplie(p, t, ech):
    import xatlas
    c = np.array([0, .28, .40]); q = c + (p - c) * ech[:, None]
    lo, hi = 800., 4200.; ok = None   # plus forte densite de texels qui tient dans une planche carree
    for _ in range(9):
        d = (lo + hi) / 2; at = xatlas.Atlas(); at.add_mesh(q.astype(np.float32), t.astype(np.uint32)); co = xatlas.ChartOptions(); co.max_cost = 5.; co.straightness_weight = 3.
        po = xatlas.PackOptions(); po.resolution = RES; po.padding = 5; po.bilinear = True; po.rotate_charts = True; po.bruteForce = True; po.texels_per_unit = d; at.generate(co, po)
        if at.atlas_count == 1 and max(at.width, at.height) <= RES: ok = at; lo = d
        else: hi = d
    at = ok
    vm, idx, uv = at[0]; dit("depliage", at.chart_count, "ilots, texels/m %d" % lo, at.width, at.height, "occupation %.2f" % at.utilization)
    return vm, idx.astype(np.int32), uv * [at.width, at.height] / RES
def pose_texels(uv, t):  # -> pour chaque texel : triangle, barycentriques
    ti = np.full((RES, RES), -1, np.int32); ba = np.zeros((RES, RES, 3), np.float32); q = uv * RES
    for k, (a, b, c) in enumerate(t):
        A_, B_, C_ = q[a], q[b], q[c]; lo = np.maximum(np.floor(np.minimum(np.minimum(A_, B_), C_) - 1), 0).astype(int); hi = np.minimum(np.ceil(np.maximum(np.maximum(A_, B_), C_) + 1), RES).astype(int)
        if (hi <= lo).any(): continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5); d = (B_[0] - A_[0]) * (C_[1] - A_[1]) - (C_[0] - A_[0]) * (B_[1] - A_[1])
        if abs(d) < 1e-9: continue
        v = ((X - A_[0]) * (C_[1] - A_[1]) - (C_[0] - A_[0]) * (Y - A_[1])) / d; w = ((B_[0] - A_[0]) * (Y - A_[1]) - (X - A_[0]) * (B_[1] - A_[1])) / d; u = 1 - v - w
        m = (np.minimum(np.minimum(u, v), w) > -1e-3); s = (slice(lo[1], hi[1]), slice(lo[0], hi[0])); m &= ti[s] < 0
        ti[s][m] = k; ba[s][m] = np.stack([u, v, w], -1)[m]
    return ti, ba
def lic(bru, dx, dy, m, n):  # integrale de convolution le long du sens du poil
    H = RES; y0, x0 = np.nonzero(m); acc = bru[y0, x0].copy(); pds = np.ones(len(y0))
    for sg in (1, -1):
        x, y = x0 + .5, y0 + .5; x = x.astype(float); y = y.astype(float); viv = np.ones(len(x), bool)
        for i in range(n):
            xi, yi = np.clip(x.astype(int), 0, H - 1), np.clip(y.astype(int), 0, H - 1); x += dx[yi, xi] * sg * viv; y += dy[yi, xi] * sg * viv
            xi, yi = np.clip(x.astype(int), 0, H - 1), np.clip(y.astype(int), 0, H - 1); viv &= m[yi, xi]; k = (1 - (i / n) ** 2) * viv; acc += bru[yi, xi] * k; pds += k
    o = np.zeros((H, H)); o[y0, x0] = acc / np.sqrt(pds) ; v = o[m]; o[m] = np.clip((v - v.mean()) / (v.std() * 4) + .5, 0, 1); return o
def cuit(P0, N0, uv, t):
    ti, ba = pose_texels(uv, t); m = ti >= 0; k = ti[m]; b = ba[m]; dit("texels", m.mean())
    p = np.einsum("ij,ijk->ik", b, P0[t[k]]); n = np.einsum("ij,ijk->ik", b, N0[t[k]]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    c, rug, mou, inf = robe(p, n); D = sens(p, n); dit("robe cuite")
    e1, e2 = P0[t[:, 1]] - P0[t[:, 0]], P0[t[:, 2]] - P0[t[:, 0]]; u1, u2 = uv[t[:, 1]] - uv[t[:, 0]], uv[t[:, 2]] - uv[t[:, 0]]; de = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]; de = np.where(np.abs(de) < 1e-14, 1e-14, de)[:, None]
    Tu, Tv = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) / de, (e2 * u1[:, :1] - e1 * u2[:, :1]) / de
    a, b_, d_ = (Tu[k] ** 2).sum(1), (Tu[k] * Tv[k]).sum(1), (Tv[k] ** 2).sum(1); r1, r2 = (D * Tu[k]).sum(1), (D * Tv[k]).sum(1); q = a * d_ - b_ ** 2 + 1e-12
    fu, fv = (r1 * d_ - r2 * b_) / q, (r2 * a - r1 * b_) / q; l = np.hypot(fu, fv) + 1e-12; dx = np.zeros((RES, RES)); dy = dx.copy(); dx[m] = fu / l; dy[m] = fv / l
    g = rng.standard_normal((RES, RES)); fin = lic(g, dx, dy, m, 9); moy = lic(ndimage.gaussian_filter(g[::-1], 1.0), dx, dy, m, 26); gros = lic(ndimage.gaussian_filter(g.T, 2.6), dx, dy, m, 34); dit("poils cuits")
    lon = np.zeros((RES, RES)); lon[m] = np.clip(1 - inf["te"] * ss(20, 60, inf["s"]) - ss(.16, .07, p[:, 2]) * (inf["av"] + inf["ar"]), 0, 1); mo = np.zeros((RES, RES)); mo[m] = mou
    h = fin * (.75 - .35 * lon) + moy * (.25 + .15 * lon) + gros * .35 * lon; h = np.where(m, h, .5)
    co = np.zeros((RES, RES, 3)); co[m] = c; f = (h - .5) * (1 - mo); clair = co.max(-1); co = co * (1 + f * .95)[..., None] + (np.maximum(f - .12, 0) * .28 * (1 - lon * .2) * ss(.12, .3, clair))[..., None]
    # moustaches : pores ; truffe : grain
    gr = ndimage.gaussian_filter(rng.standard_normal((RES, RES)), 1.3); gr /= gr.std(); h2 = h * (1 - mo) * 1.0 + gr * .10 * mo
    j = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True); co = co[j[0], j[1]]; h2 = h2[j[0], j[1]]; mo = mo[j[0], j[1]]
    hs = ndimage.gaussian_filter(h2, .55); gx = ndimage.sobel(hs, 1) / 8; gy = ndimage.sobel(hs, 0) / 8; F_ = 3.4; nn = np.stack([-gx * F_, -gy * F_, np.ones_like(gx)], -1); nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
    im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
    im(co).save(SORTIE + "/renard_couleur.png"); im(np.stack([nn[..., 0] * .5 + .5, nn[..., 1] * .5 + .5, mo], -1)).save(SORTIE + "/renard_relief.png")
    return p, n
def tangentes(p, n, uv, t):
    e1, e2 = p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]; u1, u2 = uv[t[:, 1]] - uv[t[:, 0]], uv[t[:, 2]] - uv[t[:, 0]]; d = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]; d = np.where(np.abs(d) < 1e-14, 1e-14, d)[:, None]
    Tu = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) / d; Tv = (e2 * u1[:, :1] - e1 * u2[:, :1]) / d; a = np.zeros_like(p); b = np.zeros_like(p); ar_ = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True)
    for i in range(3): np.add.at(a, t[:, i], Tu / (np.linalg.norm(Tu, axis=1, keepdims=True) + 1e-9) * ar_); np.add.at(b, t[:, i], Tv / (np.linalg.norm(Tv, axis=1, keepdims=True) + 1e-9) * ar_)
    a -= n * (a * n).sum(1, keepdims=True); a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9; w = np.sign((np.cross(n, a) * b).sum(1)); w[w == 0] = 1; return np.c_[a, w]

# ------------------------------------------------------------------ planche de meches (alpha + teinte) : 4 x 2 cases
def planche():
    K = 4; c = 256; IM = np.zeros((c * 2, c * 4, 4), np.float32); r = np.random.default_rng(11)
    for q in range(8):
        W = c * K; al = Image.new("L", (W, W), 0); te_ = Image.new("L", (W, W), 128); da, dt = ImageDraw.Draw(al), ImageDraw.Draw(te_)
        if q == 7:  # moustaches
            for i in range(7):
                x0 = W * (.5 + (i - 3) * .045); dx = W * (i - 3) * .125; co = W * r.uniform(-.03, .03); L = r.uniform(.78, .98); pts = [(x0 + dx * v ** 1.2 + co * np.sin(v * 3), W * (1 - v * L)) for v in np.linspace(0, 1, 24)]
                for (a, b, v) in zip(pts, pts[1:], np.linspace(0, 1, 23)): da.line([a, b], fill=255, width=max(3, int(8 * (1 - v)))); dt.line([a, b], fill=128, width=14)
        else:
            n = [74, 66, 80, 60, 70, 56, 96][q]; nb = [5, 4, 6, 3, 5, 4, 9][q]; cl = (np.arange(nb) + r.uniform(.25, .75, nb)) / nb; hl = r.uniform(.78, .97, nb); larg = [13, 14, 12, 14, 13, 14, 10][q]
            for i in range(n):
                x0 = r.uniform(.07, .93); k = np.argmin(np.abs(cl - x0) + r.uniform(0, .10, nb)); bord = 1 - .42 * abs(x0 * 2 - 1) ** 2.2
                L = hl[k] * bord * (1 - .66 * r.random()) ; x1 = .5 + (cl[k] - .5) * .92 + (x0 - cl[k]) * r.uniform(.25, .95) + r.normal(0, .028); co = r.normal(0, .04); g = int(np.clip(r.normal(128, 24), 60, 215)); hz = r.random(); g = 40 if hz < .12 else 235 if hz > .92 else g; v = np.linspace(0, 1, 14)
                X = (x0 + (x1 - x0) * v ** 1.25 + co * np.sin(v * np.pi)) * W; v0 = r.uniform(0, .20) ** 1.2; Y = (1 - v0 - v * (min(L, .985) - v0)) * W; w = larg * (np.clip(1 - v, 0, 1) ** .62) * np.clip(v * 9 + .25, 0, 1) * r.uniform(.7, 1.15) * .5 + .4
                pol = list(zip(X - w, Y)) + list(zip(X + w, Y))[::-1]; da.polygon(pol, fill=255); dt.polygon(pol, fill=g)
        a = np.asarray(al.resize((c, c), Image.BOX), np.float32) / 255; g = np.asarray(te_.resize((c, c), Image.BOX), np.float32) / 255
        v = 1 - (np.arange(c) + .5)[:, None] / c; s = (slice(q // 4 * c, (q // 4 + 1) * c), slice(q % 4 * c, (q % 4 + 1) * c))
        j = ndimage.distance_transform_edt(a < .5, return_distances=False, return_indices=True); g = g[j[0], j[1]]; IM[s] = np.stack([g, np.broadcast_to(v, g.shape), g * 0 + .5, a], -1)
        IM[s][:3, :, 3] = 0; IM[s][:, :2, 3] = 0; IM[s][:, -2:, 3] = 0
    Image.fromarray((np.clip(IM, 0, 1) * 255 + .5).astype(np.uint8)).save(SORTIE + "/renard_poils.png")

# ------------------------------------------------------------------ nappes de poils
def longueur(p, n, f):
    """longueur du poil en mm (0 : ras) et densite relative"""
    y, z = p[:, 1], p[:, 2]; ar_ = ss(.1, -.7, n[:, 1])
    lt = 27 + 7 * ss(-.45, -.9, f["rr"]) + 12 * ss(.14, .20, y) + 4 * ss(.5, 1, f["rr"])
    la = np.interp(z, [.07, .10, .16, .21, .27, .34], [0, 6, 9, 16, 23, 27]) * (1 + .4 * ar_); lr = np.interp(z, [.10, .13, .18, .23, .28, .35], [0, 6, 12, 22, 28, 30]) * (1 + .5 * ar_)
    lq = np.interp(f["t"], [0, .1, .25, .5, .8, 1], [24, 34, 52, 62, 58, 44]); s = f["s"]; lh = np.interp(s, [-10, 6, 22, 40, 56, 70, 80, 84], [46, 46, 36, 17, 9, 6.5, 5, 0]); lh = lh * (1 - .45 * ss(5, 22, f["u"]) * (s > 5))
    lh = np.where(f["am"] < 4.2, 0, lh); eo = f["eo"] > .4; bord = np.abs(f["to"])
    lo = np.where(f["ins"] > 0, np.where(((bord > .45) & (bord < .86)) | (f["vo"] < .16), 17 * (1 - .55 * f["vo"]), 0), np.where(f["vo"] < .25, 11, 0)); lo = np.where(f["vo"] > .97, 0, lo)
    l = lt * f["tr"] + la * f["av"] + lr * f["ar"] + lq * f["qu"] + np.where(eo, 0, lh) * f["te"]; return np.where(eo, lo, l)
def seme(P_, N_, W_, T_, nb, graine, ech_l=1.):
    r = np.random.default_rng(graine); a, b, c = P_[T_[:, 0]], P_[T_[:, 1]], P_[T_[:, 2]]; ar_ = np.linalg.norm(np.cross(b - a, c - a), axis=1); M = 90000
    k = r.choice(len(T_), M, p=ar_ / ar_.sum()); u = r.random((M, 2)); u = np.where(u.sum(1, keepdims=True) > 1, 1 - u, u); w = np.c_[1 - u.sum(1), u]
    mix = lambda A_: np.einsum("ij,ijk->ik", w, A_[T_[k]]); p, n, W = mix(P_), mix(N_), mix(W_); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    _, _, mou, f = robe(p, n); L = longueur(p, n, f) * (mou < .2); L = np.where((L < 4.5) | (p[:, 2] < .075), 0, L); ok = L > 0
    p, n, W, L = p[ok], n[ok], W[ok], L[ok]; f = {q: v[ok] for q, v in f.items()}
    esp = (3.2 + L * .30) * np.where(f["eo"] > .4, .72, 1) * np.where(f["qu"] > .5, .80, 1) * np.where((f["te"] > .5) & (f["s"] > 25), .9, 1) * 1e-3
    # tirage de Poisson a rayon variable, reglage du rayon pour atteindre le compte voulu
    tr_ = cKDTree(p); lo, hi = .4, 4.
    for _ in range(9):
        g = np.sqrt(lo * hi); mort = np.zeros(len(p), bool); pris = []
        for i in range(len(p)):
            if mort[i]: continue
            pris.append(i); mort[tr_.query_ball_point(p[i], esp[i] * g)] = True
        lo, hi = (g, hi) if len(pris) > nb else (lo, g)
    i = np.array(pris); return p[i], n[i], W[i], L[i] * ech_l, {q: v[i] for q, v in f.items()}, r
def nappes(P_, N_, W_, T_, nb, graine, ech_l=1., courbe=True, elargi=1.):
    p, n, W, L, f, r = seme(P_, N_, W_, T_, nb, graine, ech_l); m = len(p); D = sens(p, n); L = L * 1e-3 * r.uniform(.8, 1.2, m); eo = f["eo"] > .4
    a = r.normal(0, .20, m)[:, None]; D = D * np.cos(a) + np.cross(n, D) * np.sin(a)
    lev = np.radians(np.where(eo, 24, np.where(f["qu"] > .5, 19, np.where((f["te"] > .5) & (f["s"] > 25), 13, 16))) * r.uniform(.6, 1.35, m)); lev += np.radians(9) * ss(12, -6, f["s"]) * f["te"]
    cl, sl = np.cos(lev)[:, None], np.sin(lev)[:, None]; dr = D * cl + n * sl; roul = r.normal(0, .30, m)[:, None]; cote = np.cross(D, n); cote = cote * np.cos(roul) + np.cross(dr, cote) * np.sin(roul)
    w = np.clip(L * .80, .006, .032) * np.where(eo, .75, 1) * elargi; c0, _, _, _ = robe(p, n); b1 = p + D * L[:, None] * .7; _, j = _kd_dense.query(b1); c1, _, _, _ = robe(P_[j], N_[j])
    pal = r.normal(1, .045, m)[:, None]; c0, c1 = np.clip(c0 * pal, 0, 1), np.clip(c1 * pal, 0, 1); ret = r.random(m) < .5
    case = np.where(eo | ((f["te"] > .5) & (f["s"] > 40)), 6, r.integers(0, 6, m)); deux = courbe & ((L > .034) | (f["qu"] > .5)); O = dict(p=[], n=[], uv=[], c=[], W=[], t=[]); k = 0; ao = f["ao"] if "ao" in f else None
    for i in range(m):
        rg = [0, .5, 1] if deux[i] else [0, 1]; x0, y0 = case[i] % 4 / 4, case[i] // 4 / 2; a, b = (x0 + .004, x0 + .246); a, b = (b, a) if ret[i] else (a, b); ch = -n[i] * L[i] * .10 + np.array([0, 0, -.06]) * L[i]
        for v in rg:
            q = p[i] - n[i] * .0012 + dr[i] * L[i] * v + ch * (v * v if deux[i] else 0)
            for sg, U in ((-1, a), (1, b)):
                O["p"].append(q + cote[i] * sg * w[i] * .5 * (1 - .12 * v)); O["n"].append(n[i] * .8 + cote[i] * sg * .30 + D[i] * .12 * v); O["uv"].append((U, y0 + (1 - v) * .498 + .001)); O["c"].append(c0[i] + (c1[i] - c0[i]) * v); O["W"].append(W[i])
        for s in range(len(rg) - 1): q = k + s * 2; O["t"] += [(q, q + 1, q + 3), (q, q + 3, q + 2)]
        k += len(rg) * 2
    O = {q: np.array(v) for q, v in O.items()}; O["n"] /= np.linalg.norm(O["n"], axis=1, keepdims=True); return O
def moustaches():
    O = dict(p=[], n=[], uv=[], c=[], W=[], t=[]); w = np.zeros(len(OS)); w[IO["tete"]] = 1; k = 0
    for (x, s, u), d, L, la in [((13.5, 116, -4), (.86, -.42, -.18), 62, 40), ((13, 122, -3), (.90, -.28, .10), 54, 34)]:
        d = np.array(d) / np.linalg.norm(d); la_ = np.cross(d, [1, 0, 0]); la_ /= np.linalg.norm(la_); q = np.array([x, s, u])
        for v in (0, 1):
            for sg in (-1, 1): O["p"].append(de_tete(q + d * L * v - np.array([0, 0, 7.]) * v * (L > 30) + la_ * sg * la * .5)); O["n"].append((0, 0, 1)); O["uv"].append((.754 + .242 * (sg > 0), .999 - .498 * v)); O["c"].append((.16, .13, .12)); O["W"].append(w)
        O["t"] += [(k, k + 1, k + 3), (k, k + 3, k + 2)]; k += 4
    return {q: np.array(v, float) if q != "t" else np.array(v) for q, v in O.items()}

# ------------------------------------------------------------------ yeux, dents, langue, griffes
def tube(pts, ray, cot, ex=(1, 1), nor=None):  # tube a rayon variable, pointe fermee
    pts = np.array(pts, float); P_, N_, T_ = [], [], []; n = len(pts)
    for i in range(n):
        d = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]; d /= np.linalg.norm(d); a = np.cross(d, [1, 0, 0] if abs(d[0]) < .8 else [0, 1, 0]); a /= np.linalg.norm(a); b = np.cross(d, a)
        for k in range(cot): g = 2 * np.pi * k / cot; e = a * np.cos(g) * ex[0] + b * np.sin(g) * ex[1]; P_.append(pts[i] + e * ray[i]); N_.append(e + d * .2)
    for i in range(n - 1):
        for k in range(cot): a, b = i * cot + k, i * cot + (k + 1) % cot; T_ += [(a, b, b + cot), (a, b + cot, a + cot)] if ray[i + 1] > 1e-6 else [(a, b, a + cot)]
    return np.array(P_), np.array(N_), np.array(T_)
def divers():
    """retourne (yeux, reste) : sommets monde, moitie droite"""
    L = []; ld = lambda s: float(tab("l", np.float32(s))); lv = lambda s: float(levre(np.float32(s))); iv, dc = C(222, 208, 176), C(178, 150, 104)
    def aj(P_, N_, T_, c, os, bas=None): P3 = de_tete(P_); N3 = N_[:, :1] * [1, 0, 0] + N_[:, 1:2] * FT + N_[:, 2:] * UT; L.append((P3, N3, T_, c, os))
    def dent(x, s, b, h, r, sens_, os, rec=2., cot=5, inc=0.):
        p = [(x, s, b), (x + inc * .4, s - rec * .25, b + sens_ * h * .5), (x + inc, s - rec, b + sens_ * h)]; P_, N_, T_ = tube(p, [r, r * .72, 1e-7], cot, (1, 1)); aj(P_, N_, T_, np.linspace(0, 1, 3).repeat(cot)[:, None] * (iv - dc) + dc, os)
    dent(7.6, 130, lv(130) + 4.4, 9.4, 1.9, -1, "tete", 2.6, 6, .6)
    for x, h in ((1.5, 4.8), (3.9, 4.8), (6.0, 5.6)): dent(x, 135.4 - x * .35, lv(135) + 3.4, h - .4, 1.25, -1, "tete", .6, 4)
    for s, h, r in ((122, 4.8, 1.6), (114, 5.6, 2.1), (106, 6.0, 2.5), (97, 6.6, 3.4), (89, 4.8, 2.8)): dent(ld(s) - 5.9, s, lv(s) + 3.4, h, r, -1, "tete", 1.0, 4)
    dent(5.8, 126, lv(126) - 3.4, 8.0, 1.7, 1, "machoire", 1.8, 6, .6)
    for x, h in ((1.2, 3.6), (3.2, 3.8), (4.9, 4.2)): dent(x, 128.4 - x * .3, lv(128) - 3.2, h - .5, 1.0, 1, "machoire", .3, 4)
    for s, h, r in ((119, 3.8, 1.5), (111, 4.6, 2.0), (103, 5.2, 2.3), (94, 6.2, 3.2), (86, 4.4, 2.6)): dent(ld(s) - 7.3, s, lv(s) - 3.6, h, r, 1, "machoire", .8, 4)
    # langue (demi, bord au plan median)
    P_, N_, T_ = [], [], []; st = [(62, 9, -.5), (76, 9.5, .3), (90, 9.2, .8), (104, 8, .9), (116, 6.6, .5), (123, 4.4, -.2), (126, .6, -1.)]
    for s, w, h in st:
        for x, dz, nx in ((0, 1.0, 0), (.55, 1.7, .1), (1, .2, .9), (.6, -1.6, .3)): P_.append((x * w, s, lv(s) - 1.2 + h * .6 + dz)); N_.append((nx, 0, 1 if dz > 0 else -.6))
    for i in range(len(st) - 1):
        for k in range(3): a = i * 4 + k; T_ += [(a, a + 1, a + 5), (a, a + 5, a + 4)]
    aj(np.array(P_), np.array(N_, float), np.array(T_), np.tile(C(188, 92, 92), (len(P_), 1)) * np.where(np.arange(len(P_)) % 4 == 0, .78, 1)[:, None], "machoire")
    # griffes
    for pt, os in ((AV[4], "patte_d"), (AR[3], "pied_d")):
        for dx, dy in ((-.0102, .0265), (-.0040, .0365), (.0040, .0365), (.0102, .0265)):
            q = np.array([pt[0] + dx, pt[1] + dy, .0088]); P_, N_, T_ = tube([q, q + [0, .0055, -.0005], q + [0, .0105, -.0050]], [.0019, .0014, 1e-7], 4); L.append((P_, N_, T_, np.tile(C(52, 44, 40), (len(P_), 1)), os))
    R = dict(p=[], n=[], uv=[], c=[], W=[], t=[]); k = 0
    for P3, N3, T_, c, os in L:
        w = np.zeros((len(P3), len(OS))); w[:, IO[os]] = 1; a = np.cross(P3[T_[:, 1]] - P3[T_[:, 0]], P3[T_[:, 2]] - P3[T_[:, 0]]); T_ = T_ if (a * N3[T_[:, 0]]).sum() > 0 else T_[:, ::-1]
        R["p"].append(P3); R["n"].append(N3 / (np.linalg.norm(N3, axis=1, keepdims=True) + 1e-9)); R["uv"].append(np.zeros((len(P3), 2))); R["c"].append(c); R["W"].append(w); R["t"].append(T_ + k); k += len(P3)
    return {q: np.concatenate(v) for q, v in R.items()}
def yeux(na, nr):
    P_, N_, U_, T_ = [OEIL + E3 * (ROEIL + .55)], [E3], [(.5, .5)], []; am_ = np.radians(74)
    for i in range(1, nr + 1):
        a = am_ * i / nr
        for k in range(na):
            g = 2 * np.pi * k / na; d = E3 * np.cos(a) + (E1 * np.cos(g) + E2 * np.sin(g)) * np.sin(a); bom = .55 * np.exp(-(a / .52) ** 4); P_.append(OEIL + d * (ROEIL + bom)); N_.append(d); r = np.sin(a) * .5; U_.append((.5 + r * np.cos(g), .5 - r * np.sin(g)))
    for k in range(na): T_.append((0, 1 + k, 1 + (k + 1) % na))
    for i in range(nr - 1):
        for k in range(na): a, b = 1 + i * na + k, 1 + i * na + (k + 1) % na; T_ += [(a, a + na, b + na), (a, b + na, b)]
    P_, N_, T_ = np.array(P_), np.array(N_), np.array(T_); a = np.cross(P_[T_[:, 1]] - P_[T_[:, 0]], P_[T_[:, 2]] - P_[T_[:, 0]]); T_ = T_ if (a * N_[T_[:, 0]]).sum() > 0 else T_[:, ::-1]
    w = np.zeros((len(P_), len(OS))); w[:, IO["tete"]] = 1; return dict(p=de_tete(P_), n=N_[:, :1] * [1, 0, 0] + N_[:, 1:2] * FT + N_[:, 2:] * UT, uv=np.array(U_), c=np.ones((len(P_), 3)), W=w, t=T_)

# ------------------------------------------------------------------ assemblage et GLB
MIR = np.array([IO[n[:-2] + {"_g": "_d", "_d": "_g"}[n[-2:]]] if n[-2:] in ("_g", "_d") else IO[n] for n in OS])
def miroir(o):
    q = dict(o); q["p"] = o["p"] * [-1, 1, 1]; q["n"] = o["n"] * [-1, 1, 1]; q["W"] = o["W"][:, MIR]; q["t"] = o["t"][:, ::-1]
    if "tg" in o: q["tg"] = o["tg"] * [-1, 1, 1, -1]
    return q
def joint(*L):
    k = np.cumsum([0] + [len(o["p"]) for o in L]); r = {q: np.concatenate([o[q] for o in L]) for q in L[0] if q != "t"}; r["t"] = np.concatenate([o["t"] + a for o, a in zip(L, k)]); return r
def occlusion(obs, P_, T_, nr=56):
    from mathutils.bvhtree import BVHTree
    b = BVHTree.FromPolygons(P_.tolist(), T_.tolist()); i = np.arange(nr) + .5; ph = np.arccos(1 - 2 * i / nr); th = np.pi * (1 + 5 ** .5) * i; S = np.stack([np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)], 1)
    for o in obs:
        a = np.zeros(len(o["p"]))
        for j, (p, n) in enumerate(zip(o["p"], o["n"])):
            d = S[(S @ n) > .05]; q = p + n * .004; a[j] = sum(b.ray_cast(q.tolist(), e.tolist(), .30)[0] is None for e in d) / max(len(d), 1)
        o["c"] = np.c_[o["c"], .22 + .78 * a]
def ecrit_glb(obs, f):
    B_ = bytearray(); bv, ac = [], []; conv = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1).astype("<f4")
    def acc(a, typ, comp, cible=None, norm=False, mm=False):
        while len(B_) % 4: B_.append(0)
        d = a.tobytes(); bv.append({"buffer": 0, "byteOffset": len(B_), "byteLength": len(d), **({"target": cible} if cible else {})}); B_.extend(d)
        e = {"bufferView": len(bv) - 1, "componentType": comp, "count": len(a), "type": typ, **({"normalized": True} if norm else {})}
        if mm: e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        ac.append(e); return len(ac) - 1
    po = conv(POS); nd = []
    for i, n in enumerate(OS): q = po[i] - (po[PAR[i]] if PAR[i] >= 0 else 0); e = [j for j in range(len(OS)) if PAR[j] == i]; nd.append({"name": n, "translation": q.astype(float).tolist(), **({"children": e} if e else {})})
    ib = np.tile(np.eye(4, dtype="<f4"), (len(OS), 1, 1)); ib[:, 3, :3] = -po; ibm = acc(ib.reshape(-1, 16), "MAT4", 5126); me = []
    for nom, o in obs.items():
        k = np.argsort(-o["W"], 1)[:, :4]; w = np.take_along_axis(o["W"], k, 1); w = np.where(w < .01, 0, w); w /= w.sum(1, keepdims=True); k = np.where(w > 0, k, 0)
        at = {"POSITION": acc(conv(o["p"]), "VEC3", 5126, 34962, mm=True), "NORMAL": acc(conv(o["n"] / (np.linalg.norm(o["n"], axis=1, keepdims=True) + 1e-9)), "VEC3", 5126, 34962), "TEXCOORD_0": acc(o["uv"].astype("<f4"), "VEC2", 5126, 34962),
              "COLOR_0": acc((np.clip(o["c"], 0, 1) * 255 + .5).astype("u1"), "VEC4", 5121, 34962, True), "JOINTS_0": acc(k.astype("u1"), "VEC4", 5121, 34962), "WEIGHTS_0": acc(w.astype("<f4"), "VEC4", 5126, 34962)}
        if "tg" in o: at["TANGENT"] = acc(np.c_[conv(o["tg"][:, :3]), o["tg"][:, 3:].astype("<f4")].astype("<f4"), "VEC4", 5126, 34962)
        me.append({"name": nom, "primitives": [{"attributes": at, "indices": acc(o["t"].astype("<u2").reshape(-1), "SCALAR", 5123, 34963)}]}); nd.append({"name": nom, "mesh": len(me) - 1, "skin": 0})
    while len(B_) % 4: B_.append(0)
    js = json.dumps({"asset": {"version": "2.0", "generator": "renard.py"}, "scene": 0, "scenes": [{"nodes": [0] + list(range(len(OS), len(nd)))}], "nodes": nd, "meshes": me, "skins": [{"joints": list(range(len(OS))), "inverseBindMatrices": ibm, "skeleton": 0}], "accessors": ac, "bufferViews": bv, "buffers": [{"byteLength": len(B_)}]}).encode()
    js += b" " * (-len(js) % 4); open(f, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(B_)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(B_), b"BIN\0") + bytes(B_))

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); br = "--brouillon" in sys.argv
    p, n, t = maille(br); W = poids_os(p, t); q, m = ferme(p, W, n); dit("poids"); kd = cKDTree(p); _kd_dense = cKDTree(q)
    X, s, u = tete(*p.T); te = parties(p)[0]; eo = np.linalg.norm(np.stack([X, s, u], 1) - OEIL, axis=1)
    imp = .20 + .30 * te + .45 * (eo < 14) + .28 * te * (s > 90) + .30 * (p[:, 2] < .05) + .12 * ((p[:, 2] < .2) & (p[:, 2] >= .05)) + .25 * W[:, IO["oreille_d"]]
    P1, T1, _ = allege(p, t, 1560, np.clip(imp, 0, 1)); _, j = kd.query(P1); dit("allege", len(P1), len(T1))
    vm, T1, uv = deplie(P1, T1, 1 + .55 * te[j]); j = j[vm]; P1 = P1[vm]; W1 = W[j]; Q1, N1_ = ferme(P1, W1, n[j]); N1_[P1[:, 0] == 0, 0] = 0
    corps = dict(p=Q1, n=N1_, uv=uv, c=np.ones((len(Q1), 3)), W=W1, t=T1, tg=tangentes(Q1, N1_, uv, T1))
    if "--sans-texture" not in sys.argv: cuit(Q1, N1_, uv, T1); planche(); dit("textures")
    # lointain : meme depliage
    P2, T2, U2 = allege(P1, T1, 440, None, uv[T1]); P2 = P2[T2].reshape(-1, 3); U2 = U2.reshape(-1, 2); cle = np.round(np.c_[P2 * 1e5, U2 * 4096]).astype(int); _, i1, inv = np.unique(cle, axis=0, return_index=True, return_inverse=True); P2, U2, T2 = P2[i1], U2[i1], inv.reshape(-1, 3)
    _, j = kd.query(P2); Q2, N2_ = ferme(P2, W[j], n[j]); N2_[P2[:, 0] == 0, 0] = 0; loin = dict(p=Q2, n=N2_, uv=U2, c=np.ones((len(Q2), 3)), W=W[j], t=T2, tg=tangentes(Q2, N2_, U2, T2))
    na = [nappes(q, m, W, t, 960, g) for g in (1, 2)]; nl = [nappes(q, m, W, t, 175, g, 1.25, False, 2.0) for g in (3, 4)]; mo = moustaches(); dit("nappes")
    O = {"proche_corps": joint(corps, miroir(corps)), "proche_poils": joint(na[0], mo, miroir(na[1]), miroir(mo)), "loin_corps": joint(loin, miroir(loin)), "loin_poils": joint(nl[0], miroir(nl[1]))}
    dv = divers(); y1, y2 = yeux(16, 4), yeux(8, 2); O["proche_divers"] = joint(dv, miroir(dv)); O["proche_yeux"] = joint(y1, miroir(y1)); O["loin_yeux"] = joint(y2, miroir(y2))
    for k in ("proche_corps", "loin_corps"):  # la peau sous les nappes est dans l'ombre du poil
        a = O[k]; b_ = a["p"] * [np.where(True, 1, 1), 1, 1]; b_[:, 0] = np.abs(b_[:, 0]); nn = a["n"].copy(); nn[a["p"][:, 0] < 0, 0] *= -1; _, _, mou, f_ = robe(b_, nn); a["c"] = np.repeat((1 - .30 * ss(5, 20, longueur(b_, nn, f_)))[:, None], 3, 1)
    occlusion([O[k] for k in ("proche_corps", "proche_poils", "loin_corps", "loin_poils")], O["proche_corps"]["p"], O["proche_corps"]["t"])
    for k in ("proche_corps", "proche_poils", "loin_corps", "loin_poils"): o = O[k]; e_ = np.maximum(o["W"][:, IO["oreille_d"]], o["W"][:, IO["oreille_g"]]); o["c"][:, 3] = np.maximum(o["c"][:, 3], .85 * ss(.2, .8, e_))
    for k in ("proche_divers", "proche_yeux", "loin_yeux"): O[k]["c"] = np.c_[O[k]["c"], np.ones(len(O[k]["p"]))]
    ecrit_glb(O, SORTIE + "/renard.glb"); T_ = {k: len(o["t"]) for k, o in O.items()}; dit(T_, "proche", sum(v for k, v in T_.items() if k[0] == "p"), "loin", sum(v for k, v in T_.items() if k[0] == "l"), "octets", os.path.getsize(SORTIE + "/renard.glb"))
