"""Thor : peau, tatouages, cicatrices, plastron, ceinture, mailles, brassards, laine, bottes. Chaque fonction renvoie des pièces."""
from atelier import *; from corps_thor import corps_thor; import motifs as mo; from functools import lru_cache
def dmax(*a): o = a[0]; [o := np.maximum(o, x) for x in a[1:]]; return o
def dmin(*a): o = a[0]; [o := np.minimum(o, x) for x in a[1:]]; return o
class Mesures:
    def __init__(s, b):
        H = b.H; s.b = b; s.H = H; s.cou = H["neck_01"][1]; s.ep = H["upperarm_l"][1]; s.xe = H["upperarm_l"][0]; s.taille = H["spine_01"][1]; s.hanche = H["thigh_l"][1]; s.genou = H["calf_l"][1]; s.chev = H["foot_l"][1]; s.oeil = H["oeil_l"]
        V = b.V[:b.nb]; t = np.abs(V[:, 0]) < .10; ys = np.linspace(s.hanche - .05, s.cou, 30); zc = [V[t & (np.abs(V[:, 1] - y) < .02)][:, 2] for y in ys]; s.zc = lambda y: np.interp(y, ys, [(z.min() + z.max()) / 2 for z in zc])
        s.A = [H["upperarm_l"], H["lowerarm_l"], H["hand_l"], H["middle_bout_l"]]; s.J = [H["thigh_l"], H["calf_l"], H["foot_l"]]; s.LA = [np.linalg.norm(b_ - a) for a, b_ in zip(s.A, s.A[1:])]; s.LJ = [np.linalg.norm(b_ - a) for a, b_ in zip(s.J, s.J[1:])]
    def _axe(s, P, L):
        """Paramètre le long d'une ligne brisée, distance à l'axe, angle autour (0 : dehors, positif vers l'avant)."""
        Q = np.array(P, np.float64); Q[..., 0] = np.abs(Q[..., 0]); best = None
        for i in range(len(L) - 1):
            a, d = L[i], L[i + 1] - L[i]; t = ((Q - a) @ d) / (d @ d); tc = np.clip(t, 0 if i else -9, 1 if i < len(L) - 2 else 9); r = Q - (a + tc[..., None] * d); D = np.linalg.norm(r, axis=-1); u = d / np.linalg.norm(d); e = np.array([1., 0, 0]) - u * u[0]; e /= np.linalg.norm(e); g = np.cross(e, u); g = g if g[2] > 0 else -g; ph = np.arctan2(r @ g, r @ e)
            if best is None: best = [i + tc, D, ph]
            else: c = D < best[1]; best = [np.where(c, i + tc, best[0]), np.where(c, D, best[1]), np.where(c, ph, best[2])]
        return best
    def bras(s, P):
        t, D, ph = s._axe(P, s.A); d = norm(s.A[1] - s.A[0]); Q = np.abs(P[..., 0]); hors = (Q - s.xe) * d[0] + (P[..., 1] - s.ep) * d[1]; return np.where((hors > -.12) & (Q > s.xe * .62) & (D < .19), t, -9), ph, D
    def jambe(s, P): t, D, ph = s._axe(P, s.J); return np.where(P[..., 1] < s.hanche + .10, t, -9), ph, D
    def avant(s, P): return P[..., 2] - s.zc(P[..., 1])
b = corps_thor(); M = Mesures(b); H = b.H; X_ = np.abs; Vp = mls(b.V, b.tris(garde=(b.V[:, 1] > 1.2) & (b.V[:, 1] < 1.85) & (X_(b.V[:, 0]) < .40))[0], .034, 4)
cote = lambda P: np.where(P[..., 0] > 0, 1, -1)
# --- Champs (négatif dedans) ---------------------------------------------------------------------------------------------------
def tbras(P): return M.bras(P)[0]
def d_bras(P):
    Q = np.array(P, np.float64); Q[..., 0] = np.abs(Q[..., 0]); a, d = M.A[0], M.A[1] - M.A[0]; t = np.clip(((Q - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(Q - a - t[..., None] * d, axis=-1)
def ep_(P, t0): t = tbras(P); return np.where(t > -5, (t - t0) * .3, -1.)
def f_plastron(P):
    x, y = X_(P[..., 0]), P[..., 1]; bas = 1.392 + .30 * np.maximum(x - .02, 0) - .10 * np.maximum(x - .15, 0); haut = 1.615 + .95 * np.maximum(x - .012, 0); return dmax(bas - y, y - np.minimum(haut, 1.80), .006 - M.avant(P) + .25 * np.maximum(0, y - 1.62), .142 - .35 * np.maximum(0, y - 1.62) - d_bras(P))
def f_dorsale(P):
    x, y = X_(P[..., 0]), P[..., 1]; return dmax(1.385 + .22 * x - y, y - 1.80, x - .225, M.avant(P) + .034, .150 - .4 * np.maximum(0, y - 1.62) - d_bras(P))
def f_col(P):
    x, y, z = X_(P[..., 0]), P[..., 1], P[..., 2]; av = np.maximum(M.avant(P), 0); r = np.hypot(P[..., 0] * .92, z - .0); return dmax(1.665 + .55 * av - .10 * np.maximum(x - .2, 0) - y, y - 1.835 - .10 * np.maximum(-M.avant(P), 0), r - .315, .062 - x - 2.5 * np.maximum(0, .075 - M.avant(P)), ep_(P, .34))
def f_brassard(P): t, ph, _ = M.bras(P); return np.where(t < -5, .2, dmax((1.13 - .035 * np.cos(ph) - t), t - 1.90 - .03 * np.cos(ph)) * M.LA[1])
ceint_y = lambda cz: .035 * sm(-.2, .9, cz)
def f_ceinture(P): x = X_(P[..., 0]); y = P[..., 1]; c = 1.222 - .035 * sm(-.05, .12, M.avant(P)); return dmax(X_(y - c) - .058, np.where(tbras(P) > .3, .1, -1))
def bas_jupe(P): return P[..., 1] - 1.20
# --- Matières --------------------------------------------------------------------------------------------------------------------
@lru_cache(None)
def trame(n, R=512):
    y, x = np.meshgrid((np.arange(R) + .5) / R, (np.arange(R) + .5) / R, indexing="ij")
    if n == "serge": K = 24; o = .5 + .5 * np.sin((x * K + y * K) * 2 * np.pi); o = o * (.7 + .3 * np.sin((x - y) * K * 2 * np.pi))
    elif n == "laine": K = 20; o = (.5 + .5 * np.sin(x * K * 2 * np.pi + .8 * np.sin(y * K * 4 * np.pi))) * (.5 + .5 * np.abs(np.sin(y * K * 2 * np.pi)))
    else:
        g = np.random.default_rng(4); p = g.random((520, 2)); from scipy.spatial import cKDTree
        q = np.stack([x, y], -1).reshape(-1, 2); d, _ = cKDTree(p, boxsize=1).query(q, 2); o = sm(0, .015, (d[:, 1] - d[:, 0]).reshape(R, R)) * (.8 + .2 * np.asarray(g.random((R, R))))
    return o.astype(np.float32)
def cuir(t, m, coul="2a1b12", clair="5a3b26", ru=.52, taille=.07, h=.00035):
    r = triplan(trame("cuir"), t.P, t.N, taille); g = fbm(t.P, 13., 4, 2); v = crete(t.P, 26., 3, 8); k = np.clip(.25 + .8 * (g - .5) * 2 * .5 + .45 * r, 0, 1); c = rgb(coul) * (1 - k[..., None]) + rgb(clair) * k[..., None]; u = sm(.60, .85, v); t.pose(m, c); t.pose(m * u * .25, clair); t.pose(m, ru=ru + .16 * (1 - r) - .12 * g, me=0.); t.h += m * (r * h + u * .0002); return t
def fer(t, m, coul="35373b", ru=.46, forge=1., rouille=.35, me=.92):
    """Fer sombre forgé : traces de marteau, brossage, piqûres, rouille au creux."""
    g = triplan(photo("metal"), t.P, t.N, .16); b1 = bruit(t.P, 62., 7); b2 = fbm(t.P, 24., 3, 5); r = fbm(t.P * np.array([1, .18, 1], np.float32), 300., 2, 3); pi = sm(.70, .80, bruit(t.P, 420., 9)) * sm(.45, .6, b2); c = rgb(coul)[None, None] * (1 + .55 * (g - 1) + .7 * (b2 - .5))[..., None]; t.pose(m, c); t.pose(m, ru=ru + .28 * (b2 - .5) + .10 * (r - .5) + .2 * pi, me=me); t.h += m * (forge * ((b1 - .5) * .0016 + (b2 - .5) * .0010) + (r - .5) * .00010 - pi * .0004)
    k = sm(.50, .72, fbm(t.P, 11., 4, 71)) * m * rouille; t.pose(k, rgb("5a2f18") * (.6 + .8 * g)[..., None]); t.ru = np.clip(t.ru + .3 * k, .05, 1); t.me = t.me * (1 - .75 * k); return t
def or_(t, m, coul="8a6a34", ru=.34): b2 = fbm(t.P, 30., 3, 15); t.pose(m, rgb(coul)[None, None] * (.75 + .5 * b2)[..., None]); t.pose(m, ru=ru + .3 * (b2 - .5), me=1.); return t
def plan(im, u, v):
    """Lecture d'une image de motif en (u, v) de 0 à 1 ; 0 dehors."""
    import cv2
    R, L = im.shape; return cv2.remap(im, (np.asarray(u, np.float32) * L - .5), (np.asarray(v, np.float32) * R - .5), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
def bande(im, u, v): return plan(np.concatenate([im, im[:, :8]], 1), (np.asarray(u) % 1) * im.shape[1] / (im.shape[1] + 8), v)
@lru_cache(None)
def motif(n):
    H_, K = dict(dragons=lambda: mo.dragons(1536), medaillon=lambda: mo.medaillon(1024), tresse=lambda: mo.tresse(256, 1024), double=lambda: mo.tresse_double(256, 1024))[n](); import cv2
    f = lambda a, s: cv2.GaussianBlur(a.astype(np.float32), (0, 0), s); s = dict(dragons=2.2, medaillon=2.6, tresse=2.2, double=2.)[n]; e = np.clip((f(K, s) - f(K, s * .35)) * 3.2 * (K < .5), 0, 1); return f(H_, .8), f(K, 1.), e
def aura(K, s=46):
    """Halo doux autour des brins : la gravure se fond dans la tôle."""
    import cv2; return np.clip(cv2.GaussianBlur(K.astype(np.float32), (0, 0), s) * 3.0, 0, 1)
def grave(t, m, Hm, Km, Em, h=.0020, fond=.55, lueur=1.):
    """Brins en relief sur un fond creusé ; la lueur loge dans le trait qui les borde."""
    t.h += m * (Hm * h - (1 - Km) * h * .35); t.al *= (1 - m * (1 - Km) * fond)[..., None]; t.al *= (1 + .5 * m * sm(.7, 1., Hm))[..., None]; t.ru = np.clip(t.ru + m * ((1 - Km) * .22 - Hm * .10), .05, 1); t.ao *= 1 - .45 * m * (1 - Km) * sm(0, .6, Em + .3); t.ma[..., 0] = np.maximum(t.ma[..., 0], m * Em * lueur); return t
def runes_sur(t, u, v, mot, h, trait, prof=.0012, lueur=1., m=1., encre=None):
    """Runes le long de u (mètres), hauteur h (mètres), v = 0 au bas de la ligne ; répétées."""
    S, L = mo.segments_runes(mot, 1., .42); L += .42; Uu = (u / h) % L; Vv = v / h; ok = (Vv > -.2) & (Vv < 1.2); d = np.full(u.shape, 9., np.float32); d[ok] = mo.dist_segs(Uu[ok], Vv[ok], S) * h; k = sm(trait, trait * .45, d) * m
    if encre is None: t.h -= k * prof; t.al *= (1 - .6 * k)[..., None]; t.ao *= 1 - .4 * k; t.ma[..., 0] = np.maximum(t.ma[..., 0], k * lueur)
    return k
def rivets(t, D, s, pas, r=.0058, h=.0022, coul="8d9196", marge=.0, m=1.):
    """Têtes de rivets posées à la distance D = 0 d'un bord, espacées de pas le long de l'abscisse s."""
    q = np.hypot((s / pas) % 1 * pas - pas / 2, D); k = np.sqrt(np.clip(1 - (q / r) ** 2, 0, 1)) * m; t.h += k * h; c = sm(r * 1.05, r * .85, q) * m; t.pose(c * .75, coul, .34, 1.); t.ao *= 1 - .5 * np.exp(-((q - r * 1.15) / (r * .22)) ** 2) * m; t.al *= (1 - .45 * np.exp(-((q - r * 1.15) / (r * .22)) ** 2) * m)[..., None]
# --- Peau ----------------------------------------------------------------------------------------------------------------------------
def cicatrice(t, pts, l=.0022, prof=.0009, coul="d9a493", sutures=0):
    """Balafre le long de points 3D : bourrelet pâle, sillon au centre, points de suture."""
    pts = cr(np.array(pts), 40); from scipy.spatial import cKDTree; m = t.C.copy(); a, b_ = pts.min(0) - .02, pts.max(0) + .02; m &= ((t.P > a) & (t.P < b_)).all(-1)
    if not m.any(): return
    P = t.P[m] + .0016 * (np.stack([bruit(t.P[m], 160., 3 + i) for i in range(3)], -1) - .5); d, i = cKDTree(cr(pts, 400)).query(P); u = i / 399.; w = l * (.35 + .65 * np.sin(np.pi * np.clip(u, .02, .98)) ** .5); D = np.zeros(t.h.shape, np.float32); D[m] = np.exp(-(d / w) ** 2); B = np.zeros_like(D); B[m] = np.exp(-((d - w * 1.7) / (w * .7)) ** 2)
    if sutures: S = np.zeros_like(D); q = (u * sutures) % 1; S[m] = np.exp(-((q - .5) / .10) ** 2) * (d < w * 3.6); t.pose(S * .35, "b06a5c"); t.h += S * .0003
    t.pose(D * .80, coul); t.pose(B * .35, "a85a4c"); t.h += -D * prof + B * prof * .55; t.ru = t.ru - .18 * D
def poils_peints(t, dens, n, lon, dirf, coul, g=1, larg=1, force=.8, relief=.0002):
    """Poils tracés un à un dans l'espace uv, suivant une direction 3D."""
    from PIL import ImageDraw
    R = t.R; ys, xs = np.nonzero(t.C & (dens > .02))
    if not len(ys): return np.zeros(t.h.shape, np.float32)
    r = np.random.default_rng(g); i = r.integers(0, len(ys), n); i = i[r.random(n) < dens[ys[i], xs[i]]]; y, x = ys[i], xs[i]; P = t.P; f = lambda a, e: np.roll(a, -2, e) - np.roll(a, 2, e); Pu, Pv = f(P, 1)[y, x] / 4, f(P, 0)[y, x] / 4; d = dirf(P[y, x]) if callable(dirf) else np.broadcast_to(np.asarray(dirf, float), (len(y), 3)); d = d + r.normal(0, .28, d.shape); a, b_, c = (Pu * Pu).sum(1), (Pu * Pv).sum(1), (Pv * Pv).sum(1); e, g_ = (Pu * d).sum(1), (Pv * d).sum(1); de = a * c - b_ * b_ + 1e-16; vx, vy = (e * c - g_ * b_) / de, (g_ * a - e * b_) / de; l = np.sqrt(vx ** 2 * a + 2 * vx * vy * b_ + vy ** 2 * c) + 1e-9; L_ = lon * r.uniform(.5, 1.2, len(y)); im = Image.new("L", (R, R)); dr = ImageDraw.Draw(im)
    for q in range(len(y)):
        px, py = vx[q] / l[q] * L_[q], vy[q] / l[q] * L_[q]
        if math.hypot(px, py) < 46: dr.line((x[q], y[q], x[q] + px, y[q] + py), int(r.integers(110, 255)), larg)
    w = np.asarray(im, np.float32) / 255 * t.C; t.pose(w * force, coul); t.h += w * relief; return w
def peau(t):
    R = t.R; src = [image(MH + "textures/skin_%s.jpg" % n, "RGB", R) for n in ("middleage_caucasian_male", "old_caucasian_male")]; import cv2; a = src[0] * .45 + src[1] * .55; P, N = t.P, t.N; x, y, z = X_(P[..., 0]), P[..., 1], P[..., 2]; e = M.oeil; vis = (z > e[2] - .06) & (y > 1.78)
    g = a.mean(-1); fl = cv2.GaussianBlur(g, (0, 0), 6.); pore = (g - fl) / np.maximum(fl, .02); crn = (y > 1.90) & (z < .13 - .4 * np.maximum(0, y - 2.0)); a = a * (1 - .25 * np.abs(pore)[..., None]); a = a * .80 + g[..., None] * .20 * np.array([1.12, .98, .88]); t.al = (a * np.array([.60, .505, .455]) * (.88 + .24 * fbm(P, 7., 4, 3))[..., None]).astype(np.float32)
    ro = sm(.50, .68, fbm(P, 16., 4, 12)); t.al *= 1 + ro[..., None] * np.array([.10, -.05, -.07], np.float32)
    t.h = (np.clip(pore, -.6, .6) * .00050 + (fbm(P, 700., 2, 1) - .5) * .00022 + (crete(P, 300., 2, 4) - .5) * .00012).astype(np.float32)
    gras = np.exp(-((x / .030) ** 2 + ((y - e[1] + .005) / .06) ** 2)) * vis; lev = np.exp(-((x / .027) ** 2 + ((y - 1.868) / .010) ** 2)) * vis; t.ru = (.56 + .12 * (fbm(P, 60., 3, 2) - .5) - .12 * gras - .10 * lev).astype(np.float32)
    # Visage : orbites creusées, nez et pommettes rougis par le froid, rides
    o = np.exp(-(((x - e[0]) / .024) ** 2 + ((y - e[1] - .003) / .016) ** 2)) * vis; t.al *= (1 - .40 * o)[..., None] * np.where(o[..., None] > .02, np.array([1.02, .96, .97]), 1); nz = np.exp(-((x / .018) ** 2 + ((y - 1.925) / .022) ** 2)) * vis + .6 * np.exp(-(((x - .058) / .024) ** 2 + ((y - 1.935) / .018) ** 2)) * vis; t.al *= 1 + np.clip(nz, 0, 1)[..., None] * np.array([.16, -.10, -.12], np.float32)
    ri = 0
    for k, yy in enumerate((2.022, 2.034, 2.047)): ri = ri + np.exp(-((y - yy - .004 * np.sin(x * 60 + k) - .10 * x * x / .06) / .0013) ** 2) * sm(.070, .045, x) * vis * (.9 - .2 * k)
    for k, (xx, c_) in enumerate(((.0095, .9), (.005, .4))): ri = ri + c_ * np.exp(-((x - xx - .10 * (y - 1.998)) / .0014) ** 2) * np.exp(-((y - 1.999) / .013) ** 2) * vis
    for k in range(4): v = (y - e[1]) - (.30 - .22 * k) * (x - e[0] - .022); ri = ri + .8 * np.exp(-(v / .0011) ** 2) * sm(e[0] + .022, e[0] + .028, x) * sm(e[0] + .048, e[0] + .036, x) * vis
    t.h -= ri * .0011; t.al *= (1 - .32 * np.clip(ri, 0, 1))[..., None]
    # Muscles : sillons abdominaux, dentelés, pectoraux, veines des bras
    f = M.avant(P) > .02; s_ = 0
    if True:
        c1 = np.exp(-(x / .0100) ** 2); c2 = np.exp(-((x - .088 - .10 * (y - 1.36)) / .012) ** 2); hz = sum(np.exp(-((y - yy - .10 * (x - .04)) / .0130) ** 2) * sm(.012, .025, x) * sm(.092, .080, x) for yy in (1.300, 1.356, 1.412)); s_ = np.clip(c1 + .8 * c2 + .9 * hz, 0, 1.2) * f * sm(1.24, 1.27, y) * sm(1.50, 1.45, y); t.h -= s_ * .0040; t.al *= (1 - .10 * np.clip(s_, 0, 1))[..., None]
        de = sum(np.exp(-(((y - yy) + .9 * (x - .165)) / .0110) ** 2) for yy in (1.40, 1.437, 1.474)) * np.exp(-((x - .175) / .035) ** 2) * (M.avant(P) > -.05); t.h -= de * .0026; t.al *= (1 - .07 * np.clip(de, 0, 1))[..., None]
    tb, ph, _ = M.bras(P); q = P + .022 * np.stack([fbm(P, 22., 2, 21 + i) - .5 for i in range(3)], -1); ve = np.abs(fbm(q * np.array([1, .55, 1], np.float32), 15., 2, 31) - .5); zv = sm(.35, .75, tb) * (tb > -5) * (.4 + .6 * sm(-.4, .5, np.cos(ph - .6))); v = sm(.020, .004, ve) * zv; t.h += v * .0011; t.al *= 1 - v[..., None] * np.array([.10, .035, .0], np.float32)
    # Poitrine et avant-bras velus, barbe naissante, racines des cheveux
    ch = np.exp(-((x / .085) ** 2 + ((y - 1.63) / .075) ** 2)) * f + .8 * np.exp(-(x / .014) ** 2) * f * sm(1.25, 1.28, y) * sm(1.5, 1.4, y) + .30 * f * (y > 1.25) * (y < 1.7); poils_peints(t, np.clip(ch, 0, 1) * .8, 9000, .015, lambda p: np.stack([-np.sign(p[:, 0]) * .5, np.full(len(p), -1.), np.full(len(p), .1)], 1), "6a3418", 5, 1, .45); poils_peints(t, (tb > .75) * (tb < 2.35) * .75, 16000, .013, lambda p: np.stack([np.sign(p[:, 0]) * .5, np.full(len(p), -.8), np.full(len(p), .2)], 1), "7a4222", 6, 1, .38)
    # Encre, puis balafres par-dessus
    k = tatouages(t); en = sm(.35, .75, fbm(P, 55., 3, 41)) * .25; t.al = t.al * (1 - (k * (.86 - en))[..., None]) + rgb("161c24") * (k * (.86 - en))[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], k); t.ru = t.ru + .05 * k
    s1 = e[0]; cicatrice(t, [(-s1 - .010, 2.030, .17), (-s1 - .004, 2.004, .172), (-s1 + .002, 1.990, .17)], .0024, .0013); cicatrice(t, [(-s1 + .010, 1.955, .16), (-s1 - .006, 1.930, .158), (-s1 - .020, 1.902, .145), (-s1 - .026, 1.880, .135)], .0030, .0014, sutures=7); cicatrice(t, [(.050, 1.948, .15), (.063, 1.938, .14), (.076, 1.932, .122)], .0018, .0010)
    cicatrice(t, [(-.10, 1.455, .16), (-.04, 1.40, .17), (.03, 1.345, .165), (.085, 1.315, .14)], .0046, .0024, sutures=13); cicatrice(t, [(.03, 1.70, .10), (.055, 1.655, .13), (.05, 1.61, .16)], .0036, .0018); cicatrice(t, [(.06, 1.42, .17), (.075, 1.395, .165), (.10, 1.385, .15)], .0036, .0020)
    A = M.A
    for sg, t0, a0, da, lo in ((1, .55, .5, .5, .10), (-1, .30, .9, -.4, .12), (-1, .72, .2, .3, .07), (1, 1.0, .9, .1, .06)):
        u = norm(A[1] - A[0]); c0 = A[0] + (A[1] - A[0]) * t0; e1 = np.array([1., 0, 0]) - u * u[0]; e1 = norm(e1); e2 = np.cross(e1, u); e2 = e2 if e2[2] > 0 else -e2; pts = []
        for w in np.linspace(-1, 1, 5): a_ = a0 + da * w; pts.append((c0 + u * lo * .5 * w + .085 * (np.cos(a_) * e1 + np.sin(a_) * e2)) * [sg, 1, 1])
        m = b.V[:b.nb]; pts = [m[np.argmin(((m - p) ** 2).sum(1))] * .3 + np.array(p) * .7 for p in pts]; cicatrice(t, pts, .0036, .0020, sutures=9 if lo > .09 else 0)
    # Crâne : couleur des racines sous les mèches
    ra = sm(1.965, 1.985, y) * sm(.135, .105, z + .55 * np.maximum(0, y - 2.02) - .0) + sm(1.89, 1.91, y) * sm(.03, .0, z); ra = np.maximum(ra, sm(2.038, 2.050, y + .25 * np.maximum(0, x - .03))); ra = np.clip(ra, 0, 1) * (y > 1.86) * (1 - np.exp(-((x - .088) / .02) ** 2 - ((y - 1.945) / .035) ** 2 - ((z - .03) / .03) ** 2)); t.pose(ra * .88, rgb("4a2010") * (.6 + .8 * bruit(P, 500., 3))[..., None], .75)
    lb = np.interp(x, [0, .022, .034, .050, .070, .086, .1], [1.848, 1.851, 1.874, 1.892, 1.910, 1.955, 1.960]); ba = sm(.004, -.012, y - lb + .006 * (fbm(P, 90., 3, 5) - .5)) * sm(.045, .065, z) * sm(1.80, 1.815, y); mo_ = sm(.036, .028, x + .8 * np.maximum(0, 1.882 - y)) * sm(1.876, 1.881, y) * sm(1.897, 1.891, y) * vis; ba = np.maximum(ba, mo_); poils_peints(t, ba, 60000, .010, lambda p: np.stack([np.sign(p[:, 0]) * .2, np.full(len(p), -1.), np.full(len(p), .1)], 1), '3a1a0c', 9, 2, .8); t.pose(ba * .55, '46200f', .75)
    t.cavites(.004, .35); t.d2 = None
def tatouages(t):
    """Masque d'encre 0 à 1 : bras entiers, épaules, haut des mains."""
    P = t.P; tb, ph, D = M.bras(P); g = P[..., 0] > 0; O = np.zeros(t.h.shape, np.float32); ok = tb > -5; u = ph / (2 * np.pi) + .5
    def tresse_(t0, t1, rep, im="tresse", cote_=None, plein=True):
        nonlocal O
        L = M.LA[0]; v = (tb - t0) / (t1 - t0); Hm, Km, _ = motif(im); k = bande(Km, u * rep, np.clip(v, 0, 1)) * (v > 0) * (v < 1); r = bande(Hm, u * rep, np.clip(v, 0, 1)); k = k * sm(.30, .55, r) # la gorge entre les brins reste en peau
        li = np.maximum(sm(.0024, .0014, np.abs(tb - t0 + .012) * L), sm(.0024, .0014, np.abs(tb - t1 - .012) * L)); k = np.maximum(k, li); O = np.maximum(O, k * ok * (1 if cote_ is None else (g if cote_ > 0 else ~g)))
    tresse_(.60, .75, 3, "tresse", 1); tresse_(.44, .60, 3, "double", -1); tresse_(.955, 1.04, 4, "tresse")
    # Runes en couronnes
    for t0, h, mot, c in ((.80, .030, mo.THUNRAZ, 1), (.655, .034, mo.MELDUNJAZ, -1), (.79, .026, mo.FUTHARK, -1)):
        tour = np.round(.46 / (mo.segments_runes(mot, h, .42)[1] + .42 * h)) if mot is not mo.FUTHARK else 1; S, L = mo.segments_runes(mot, 1., .42); L += .42; U = u * tour * L; V = (t0 + h / M.LA[0] - tb) * M.LA[0] / h; q = ok & (V > -.15) & (V < 1.15) & (g if c > 0 else ~g); d = np.full(O.shape, 9., np.float32); ec = .46 / (tour * L); d[q] = mo.dist_segs(U[q] % L, V[q], S) * min(h, ec); O = np.maximum(O, sm(.0032, .0018, d))
    # Épaule droite : triquetra dans son anneau de runes ; épaule gauche : les deux serpents
    n = norm(np.array([.80, .28, .42])); c = H["upperarm_l"] + np.array([.045, -.035, .0]); a1 = norm(np.cross([0, 1., 0], n)); a2 = np.cross(n, a1); Q = P * np.array([1, 1, 1]); Qa = np.stack([X_(P[..., 0]), P[..., 1], P[..., 2]], -1) - c; U, V, prof = Qa @ a1, Qa @ a2, Qa @ n; dev = prof > .01
    r = .072; Hm, Km, _ = motif("medaillon"); k = plan(Km * sm(.3, .55, Hm), U / (2 * r) + .5, V / (2 * r) + .5) * dev * ~g; ra = np.hypot(U, V); an = np.arctan2(U, V); k = np.maximum(k, (sm(.0024, .0014, np.abs(ra - .080)) + sm(.0024, .0014, np.abs(ra - .113))) * dev * ~g); S, L = mo.segments_runes(mo.FUTHARK, 1., .40); L += .40; q = dev & ~g & (ra > .08) & (ra < .115); d = np.full(O.shape, 9., np.float32); d[q] = mo.dist_segs((an[q] / (2 * np.pi) % 1) * L, (ra[q] - .0855) / .0225, S) * .0225; k = np.maximum(k, sm(.0028, .0015, d)); O = np.maximum(O, k)
    r = .098; Hm, Km, _ = motif("dragons"); k = plan(Km * sm(.25, .5, Hm), U / (2 * r) + .5, V / (2.3 * r) + .52) * dev * g; O = np.maximum(O, k)
    # Colonne de runes au dos des mains et sur les phalanges, bandes au poignet
    return O * (1 - .0)
def yeux(t): pass
# --- Pièces ------------------------------------------------------------------------------------------------------------------------------
def pieces_peau():
    V = b.V; L = []; tb = tbras(V); pl = np.minimum(f_plastron(V), f_dorsale(V)); fc = f_col(V); fb = f_brassard(V)
    def g_tete(V): return (V[:, 1] > 1.755) & (X_(V[:, 0]) < .19) & (tb < -.0) & (fc > -.030)
    p = corps(b, g_tete, "tete", peint=peau, R=2048, tris=4700, texel=2.1); e = M.oeil; d = np.linalg.norm((p.V - [0, 1.93, .16]) * [1, .8, .8], axis=1); p.dens = np.clip(1.15 - d / .15, 0, 1) * (p.V[:, 2] > .07); L.append(p)
    def g_tr(V): return (V[:, 1] > 1.225) & (tb < 1.22) & (pl > -.050) & (fc > -.035) & ~(g_tete(V) & (V[:, 1] > 1.80))
    p = corps(b, g_tr, "torse", peint=peau, R=2048, tris=5200, texel=.95); L.append(p); p = corps(b, lambda V: (tb > 1.80), "mains", peint=peau, R=2048, tris=3000, texel=1.0); L.append(p)
    # Yeux : iris gris-bleu cerclé ; dents
    P, T, U, W, _ = ajuste(b, "proxies/eyes_low-poly.pack")
    def oeil(t):
        a = image(MH + "textures/eyes_ice.png", "RGB", t.R); g = a.mean(-1, keepdims=True); u, v = t.uv[..., 0], t.uv[..., 1]; r = np.minimum(np.hypot(u - .7057, v - .7029), np.hypot(u - .2914, v - .2986)) / .1128; w = sm(1.08, .98, r)[..., None]; a = a * (1 - w) + g * np.array([.62, .88, 1.10]) * .85 * w; a = a * (1 - .8 * np.exp(-((r - 1.) / .10) ** 2))[..., None]; bl = sm(1.05, 1.15, r)[..., None]; a = a * (1 - bl) + a * np.array([.80, .70, .66]) * (1 - .35 * sm(1.2, 2.4, r))[..., None] * bl; t.al = a.astype(np.float32); t.ru[:] = .10; t.ma[..., 2] = sm(1.04, .9, r) * (.35 + .65 * sm(.25, .5, r)); t.h[:] = 0
    L.append(Piece("yeux", P, T, U, W, oeil, None, 512, 2.0)); P, T, U, W, _ = ajuste(b, "proxies/teeth_teeth_base.pack")
    def dents(t): t.al = image(MH + "textures/teeth_teeth_base.png", "RGB", t.R) * np.array([.62, .55, .44], np.float32); t.ru[:] = .35
    q = Piece("dents", P, T, U, W, dents, 420, 512, .20); L.append(q); return L
def pieces_armure():
    L = []
    def peint_plastron(avant):
        def f(t):
            P = t.P; x, y = P[..., 0], P[..., 1]; fer(t, 1., "33353a"); d = -t.d; tour = np.arctan2(x, y - 1.55) * .20
            if avant:
                Hm, Km, Em = motif("dragons"); u, v = x / .305 + .5, (y - 1.412) / .232; m = sm(.020, .026, d) * (u > 0) * (u < 1) * (v > 0) * (v < 1); grave(t, m * plan(aura(Km), u, v), plan(Hm, u, v), plan(Km, u, v), plan(Em, u, v), .0034, .62)
            else:
                Hm, Km, Em = motif("medaillon"); u, v = x / .23 + .5, (y - 1.50) / .23 + .5; m = sm(.02, .026, d) * (np.hypot(u - .5, v - .5) < .5); grave(t, m, plan(Hm, u, v), plan(Km, u, v), plan(Em, u, v), .0024, .5)
            t.rainure(d - .0195, .0014, .0016); t.h += .0016 * sm(.0185, .0165, d) * sm(.001, .004, d); bd = sm(.0185, .0165, d); or_(t, bd * .0, "6b5228"); rivets(t, d - .0098, tour, .034); t.usure(t.d + .003, .0030, "8f9399", .75); t.usure(d - .0185, .002, "9ea2a8", .5)
            for q in (((-.12, 1.60), (.05, 1.49)), ((.03, 1.46), (.13, 1.43)), ((.09, 1.63), (.12, 1.52)), ((-.15, 1.50), (-.09, 1.45))): k = mo.dist_segs(x, y, [(*q[0], *q[1])]) + .0009 * (bruit(P, 300., 3) - .5); s = np.exp(-(k / .0011) ** 2); t.h -= s * .0016; t.pose(s * .7, "a9adb3", .3, 1.)
            t.cavites(.004, .55); t.salir(.40, "15110d")
        return f
    relief = lambda V: .004 * np.exp(-((X_(V[:, 0]) - .095) / .075) ** 2 - ((V[:, 1] - 1.565) / .055) ** 2) + .004 * np.exp(-(V[:, 0] / .010) ** 2)
    L.append(plaque(b, "plastron", f_plastron, .013, .006, sub=3, V=Vp, lissage=8, bosse=relief, pose=.006, peint=peint_plastron(True), tris=1600, R=2048, texel=1.15)); L.append(plaque(b, "dorsale", f_dorsale, .013, .006, sub=2, V=Vp, lissage=8, pose=.006, peint=peint_plastron(False), tris=900, R=2048, texel=.75))
    def sangles(P): x, y = X_(P[..., 0]), P[..., 1]; h = np.minimum(X_(y - 1.475), X_(y - 1.545)) - .014; return dmax(h, X_(M.avant(P) + .012) - .085, .12 - d_bras(P))
    def p_sangle(t): cuir(t, 1., "20140d", "4a2f1e", .5); t.rainure(np.abs(t.d + .0045), .0008, .0007); q = X_(M.avant(t.P) - .012); k = sm(.014, .012, q); fer(t, k * sm(.009, .0105, q), "55585e", .35); t.h += .003 * k * sm(.009, .0105, q); t.salir(.35)
    L.append(plaque(b, "sangles", sangles, .006, .002, sub=2, lissage=10, pose=.004, peint=p_sangle, tris=420, texel=.8))
    # Brassards de fer sur manchon de cuir
    def p_brassard(t):
        P = t.P; tb, ph, D = M.bras(P); d = -t.d; u = ph / (2 * np.pi) + .5; L1 = M.LA[1]; fer(t, 1., "33353a"); s = ph * .058
        for v0, h_, rep, im in ((1.20, .032, 3, "tresse"), (1.76, .026, 3, "double")): Hm, Km, Em = motif(im); v = (tb - v0) * L1 / h_; m = (v > 0) * (v < 1) * 1.; grave(t, m, bande(Hm, u * rep, v), bande(Km, u * rep, v), bande(Em, u * rep, v), .0020, .5); [t.rainure((tb - v0) * L1 - q, .0011, .0013) for q in (-.003, h_ + .003)]
        v = (tb - 1.35) * L1; mot = mo.THUNRAZ if 1 else 0; S, Lr = mo.segments_runes(mo.FUTHARK[3:9], .044, .30, True); dx = s - .0; q = (np.abs(dx) < .04); k = np.full(t.h.shape, 9., np.float32); 
        for c, mm in ((0, mo.THUNRAZ), (np.pi * .62, ["o", "d", "i", "n"]), (-np.pi * .62, ["w", "i", "g", "a", "z"])): S, Lr = mo.segments_runes(mm, .020, .32, True); dp = ((ph - c + np.pi) % (2 * np.pi) - np.pi) * .058; z = np.abs(dp) < .03; k[z] = np.minimum(k[z], mo.dist_segs(dp[z], -(v[z] + .004), S))
        k = sm(.0026, .0012, k); t.h -= k * .0016; t.al *= (1 - .6 * k)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], k); t.h += .0014 * sm(.010, .008, d) * sm(.0008, .003, d); t.usure(t.d + .003, .0028, "8f9399", .75); fe = np.abs(np.cos(ph / 1) + 1) * .058; t.rainure(np.where(np.cos(ph) < 0, np.abs(np.sin(ph)) * .058, 1.), .0012, .0018); rivets(t, np.where(np.cos(ph) < 0, np.abs(np.sin(ph)) * .058 - .011, 1.), v + .2, .036, .0048); t.cavites(.004, .55); t.salir(.42, "15110d")
    L.append(plaque(b, "brassard", f_brassard, .009, .004, sub=2, lissage=10, bosse=lambda V: .010 * sm(1.32, 1.13, tbras(V)) + .004 * sm(1.80, 1.90, tbras(V)), pose=.007, peint=p_brassard, tris=1500, R=2048, texel=1.05))
    def manchon(P): t, ph, _ = M.bras(P); return np.where(t < -5, .2, dmax(np.minimum(X_(t - 1.10), X_(t - 1.925)) * M.LA[1] - .022))
    def p_manchon(t): cuir(t, 1., "1d120b", "49301f"); tb, ph, _ = M.bras(t.P); t.h += .0010 * np.sin(tb * M.LA[1] * 520 + 2 * fbm(t.P, 20., 2, 3)); t.salir(.3)
    L.append(plaque(b, "manchon", manchon, .005, .003, sub=1, lissage=6, pose=.002, peint=p_manchon, tris=700, texel=.7))
    # Ceinture large, plaques et cuir repoussé
    def p_ceinture(t):
        P = t.P; d = -t.d; x = P[..., 0]; an = np.arctan2(P[..., 0], M.avant(P)); s = an * .185; cuir(t, 1., "24160d", "55351f", .46); Hm, Km, Em = motif("tresse"); c = 1.222 - ceint_y(norm(P * np.array([1, 0, 1]))[..., 2]); v = (P[..., 1] - c) / .066 + .5; m = (v > 0) * (v < 1) * 1.; grave(t, m, bande(Hm, s / .264, v), bande(Km, s / .264, v), bande(Em, s / .264, v), .0022, .45, .8); [t.rainure(np.abs(P[..., 1] - c) - q, .0010, .0012) for q in (.0365, .040)]; pt = np.abs(np.abs(P[..., 1] - c) - .0505); q = np.hypot((s / .0075) % 1 * .0075 - .00375, pt * .9); t.pose(sm(.0022, .0012, q) * .8, "8a7350", .7); t.h += .0005 * sm(.0022, .0012, q)
        for a0 in (-2.4, -1.75, -1.1, 1.1, 1.75, 2.4, np.pi): # plaques de fer rivetées
            w = ((an - a0 + np.pi) % (2 * np.pi) - np.pi) * .185; k = dmax(np.abs(w) - .026, np.abs(P[..., 1] - c) - .046); z = sm(.0008, -.0008, k); t.h = t.h * (1 - z); fer(t, z, "3a3c41", .42); t.h += z * (.0032 - .0015 * sm(-.004, 0, k)); S, Lr = mo.segments_runes([mo.FUTHARK[int((a0 + 3) * 3.7) % 24]], .050, .3); kk = sm(.0032, .0016, mo.dist_segs(w + .013, P[..., 1] - c + .025, S)) * z; t.h -= kk * .0018; t.al *= (1 - .6 * kk)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], kk); t.usure(np.where(z > .2, k + .002, 1.), .0025, "b4b8be", .9)
            rivets(t, np.abs(np.abs(P[..., 1] - c) - .038), np.abs(w) - .018 + .5, 1., .0042, .0018)
        t.cavites(.004, .5); t.salir(.35)
    prof = [(1.272, -.030), (1.285, .002), (1.286, .012), (1.281, .017), (1.250, .020), (1.222, .021), (1.194, .021), (1.165, .020), (1.160, .016), (1.161, .006)]; n = 48; aa = np.arange(n) / n * 2 * np.pi; G = np.empty((len(prof), n, 3))
    for i, (y, m_) in enumerate(prof):
        for j in range(1): c, D, r = enveloppe(np.clip(y, 1.17, 1.28), m_ + .004, n); r0 = enveloppe(1.222, m_ + .004, n)[2]; r = r * .55 + r0 * .45 if y > 1.222 else r; G[i] = np.stack([D[:, 0] * r, y - ceint_y(D[:, 1]) * np.ones(n), c[1] + D[:, 1] * r], 1)
    v, T, U = oriente(*grille(G, (0, 0), (1, 1), True)); W = poids_un(len(v), "pelvis") * .6 + poids_un(len(v), "spine_01") * .4; p = Piece("ceinture", v, T, U, W, p_ceinture, None, 2048, 1.1); p.d = -np.minimum(1.286 - v[:, 1] - ceint_y(norm(v * [1, 0, 1])[:, 2]), v[:, 1] + ceint_y(norm(v * [1, 0, 1])[:, 2]) - 1.160); L.append(p); return L
def anneau(C, R, r, n=28, m=8, axe=(0, 0, 1), torsade=0, aplati=1.):
    """Anneau de métal ; torsade : nombre de tours d'une corde de fer."""
    axe = norm(np.asarray(axe, float)); a = norm(np.cross(axe, [.31, .9, .2])); c = np.cross(axe, a); G = np.empty((n, m, 3))
    for i in range(n):
        f = i / n * 2 * np.pi; e = a * np.cos(f) + c * np.sin(f)
        for j in range(m): g = j / m * 2 * np.pi; k = 1 + (.22 * np.cos(3 * g + torsade * f) if torsade else 0); G[i, j] = np.asarray(C) + e * (R + r * k * np.cos(g)) + axe * r * k * np.sin(g) * aplati
    G = np.concatenate([G, G[:1]]); return oriente(*grille(G, (0, 0), (1, 1), True), None) if True else None
def disque(C, n, R, prof, seg=36, haut=(0, 1, 0)):
    """Solide de révolution bombé : prof = [(rayon relatif, hauteur)]. uv planes (le motif se lit de face)."""
    n = norm(np.asarray(n, float)); a = np.asarray(haut, float); a = norm(a - n * (a @ n)); c = np.cross(a, n); V, U = [], []
    for r, h in prof:
        for j in range(seg): f = j / seg * 2 * np.pi; V.append(np.asarray(C) + (c * np.sin(f) + a * np.cos(f)) * r * R + n * h); q = r * .49 if r <= 1 else .49; U.append((.5 + q * np.sin(f), .5 + q * np.cos(f)))
    T = []
    for i in range(len(prof) - 1):
        for j in range(seg): k = (j + 1) % seg; p, q, r_, s = i * seg + j, i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j; T += [(p, r_, q), (p, s, r_)]
    V, T, U = np.array(V), np.array(T), np.array(U); o = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]) @ n; T = T if o.sum() > 0 else T[:, ::-1]; return V, T, U[T]
def pieces_metal():
    """Boucle de ceinture, broches de la cape, anneau de serment."""
    L = []; V = b.V[:b.nb]; q = V[(X_(V[:, 0]) < .03) & (X_(V[:, 1] - 1.187) < .03)]; zf = q[:, 2].max()
    def p_boucle(t):
        u, v = t.uv[..., 0] - .5, t.uv[..., 1] - .5; r = np.hypot(u, v) / .49; fer(t, 1., "3f4146", .40, .6, .25); Hm, Km, Em = motif("medaillon"); m = (r < .66) * 1.; grave(t, m, plan(Hm, u / .66 + .5, v / .66 + .5), plan(Km, u / .66 + .5, v / .66 + .5), plan(Em, u / .66 + .5, v / .66 + .5), .0026, .55); S, Lr = mo.segments_runes(mo.FUTHARK, 1., .45); Lr += .45; an = np.arctan2(u, v) / (2 * np.pi) % 1; d = mo.dist_segs(an * Lr, (r - .735) / .15, S) * .15 * .075; k = sm(.0019, .0009, d) * (r > .68); t.h -= k * .0014; t.al *= (1 - .6 * k)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], k); [t.rainure((r - x) * .075, .0010, .0012) for x in (.70, .915)]; t.usure((r - .97) * .075, .004, "b8bcc2", .9); t.cavites(.003, .55); t.salir(.3)
    v, T, U = disque((0, 1.187, zf + .018), (0, .10, 1), .075, [(1.0, 0), (1.0, .010), (.95, .016), (.70, .017), (.66, .014), (.4, .018), (.0, .021)], 40); L.append(Piece("boucle", v, T, U, poids_un(len(v), "pelvis") * .7 + poids_un(len(v), "spine_01") * .3, p_boucle, None, 1024, 1.6))
    def p_broche(t): p_boucle(t)
    for s in (1, -1):
        C = np.array([s * .150, 1.728, 0.]); q = V[(np.hypot(V[:, 0] - C[0], V[:, 1] - C[1]) < .025) & (V[:, 2] > 0)]; C[2] = q[:, 2].max() + .050; v, T, U = disque(C, (s * .30, .30, 1), .042, [(1.0, -.010), (1.0, .004), (.93, .008), (.70, .009), (.66, .007), (.0, .012)], 26); L.append(Piece("broche", v, T, U, poids_un(len(v), "spine_03") * .75 + poids_un(len(v), "clavicle_" + "lr"[s < 0]) * .25, p_broche, None, 512, 1.2))
    a, d = H["upperarm_l"], H["lowerarm_l"]; c = a + (d - a) * .885; u = norm(d - a)
    def p_ann(t): fer(t, 1., "6e6a60", .32, .2, .2); t.cavites(.003, .5)
    for s in (1,):
        Vb = b.V[:b.nb]; tb, ph, D = M.bras(Vb); z = X_(tb - .885) < .035; cc = Vb[z & (Vb[:, 0] > 0)].mean(0); rr = np.linalg.norm((Vb[z & (Vb[:, 0] > 0)] - cc) - ((Vb[z & (Vb[:, 0] > 0)] - cc) @ u)[:, None] * u, axis=1); v, T, U = anneau(cc, np.percentile(rr, 88) + .006, .0085, 30, 8, u, 9); v2, T2, U2 = anneau(cc - u * .017, np.percentile(rr, 88) + .006, .006, 30, 6, u, 0)
        for A in ((v, T, U), (v2, T2, U2)): L.append(Piece("anneau", *A, poids_proches(b, A[0], 8), p_ann, None, 512, .9))
    return L
def enveloppe(y, marge, n=72, P=None):
    """Contour convexe des hanches et des cuisses à la hauteur y -> rayon par angle."""
    V = b.V[:b.nb]; q = V[(X_(V[:, 1] - y) < .022) & (tbras(V) < -5)]; a = np.arange(n) / n * 2 * np.pi; D = np.stack([np.sin(a), np.cos(a)], 1); c = np.array([0, .005]); s = ((q[:, [0, 2]] - c) @ D.T).max(0) + marge; r = np.empty(n)
    for i in range(n): k = D @ D[i]; r[i] = (s[k > .05] / k[k > .05]).min()
    r = np.convolve(np.r_[r[-4:], r, r[:4]], np.ones(5) / 5, "same")[4:-4]; return c, D, r
def poids_jupe(V, y0, y1):
    """Bassin en haut ; plus bas, quatre os de pan et un peu de cuisse."""
    a = np.arctan2(V[:, 0], V[:, 2]); k = sm(y0, y1, V[:, 1]); W = np.zeros((len(V), len(BONES))); W[:, BI["pelvis"]] = 1 - k; f = lambda c: np.clip(np.cos(a - c), 0, 1) ** 2
    for n, c in (("jupe_av", 0), ("jupe_ar", np.pi), ("jupe_l", np.pi / 2), ("jupe_r", -np.pi / 2)): W[:, BI[n]] = k * f(c)
    return W / W.sum(1, keepdims=True)
def pieces_jupe():
    L = []; n = 60; k_ = 9; ys = np.linspace(1.195, .835, k_); G = np.empty((k_, n, 3))
    for i, y in enumerate(ys):
        c, D, r = enveloppe(y, -.002 + .058 * (i / (k_ - 1)) ** .8, n); a = np.arange(n) / n * 2 * np.pi; r = r + .010 * (i / (k_ - 1)) * np.sin(a * 9 + .6) + .005 * (i / (k_ - 1)) * np.sin(a * 17 + 2); G[i] = np.stack([c[0] + D[:, 0] * r, np.full(n, y) + (.012 * np.sin(a * 7 + 1) + .010 * np.sin(a * 13)) * (i / (k_ - 1)) ** 3 + .03 * np.cos(a) * -(i / (k_ - 1)) * 0, c[1] + D[:, 1] * r], 1)
    V, T, U = grille(G, (0, 0), (4, 1), True); V, T, U = oriente(V, T, U); per = 1.35 / 4; haut = .40; q4 = np.floor(U[..., 0].mean(1)); U[..., 0] -= q4[:, None]; mai = q4 == 0; N0 = normales(V, T)
    def p_maille(t):
        """Cotte de mailles : anneaux rivetés entrelacés, dessinés dans l'espace déroulé."""
        u, v = t.uv[..., 0] * per, t.uv[..., 1] * haut; pas = per / 16; lig = np.floor(v / (pas * .72)); o = np.zeros(t.h.shape, np.float32); D_ = np.full(t.h.shape, 9., np.float32)
        for k in (-1, 0, 1):
            j = lig + k; cx = (np.floor(u / pas - .5 * (j % 2)) + .5 + .5 * (j % 2)) * pas; cy = (j + .5) * pas * .72
            for q in (-1, 0, 1): dx, dy = u - cx - q * pas, v - cy; r = np.hypot(dx, dy * 1.05); e = np.abs(r - pas * .46); z = np.sqrt(np.clip(1 - (e / (pas * .15)) ** 2, 0, 1)); h = z * (1 + (.35 if True else 0) * np.sign(dx) * (1 if 1 else 0) * np.clip(np.abs(dx) / (pas * .46), 0, 1)); o = np.maximum(o, h); D_ = np.minimum(D_, e)
        o = np.clip(o / 1.3, 0, 1); g = fbm(t.P, 12., 4, 3); t.al[:] = rgb("070707"); t.ru[:] = .85; c = rgb("a4a7ac") * (.45 + 1.0 * g)[..., None]; t.al = t.al * (1 - o[..., None]) + c * o[..., None] ; t.ru = .85 - .48 * o; t.me = sm(.15, .4, o); t.h += o * .0022; t.ao *= .35 + .65 * o; k = sm(.5, .7, fbm(t.P, 7., 4, 71)) * .55 * o; t.pose(k, "7a4526"); t.salir(.3, "120e0a")
    p = Piece("mailles", V, T, U, poids_jupe(V, 1.16, .93), p_maille, None, 1024, 1.0); p.maitre = mai; p.N = N0; L.append(p)
    # Lanières de cuir sous les mailles : pans séparés, plus longs, l'avant et l'arrière fendus
    nl = 14; mm_ = []; V_, T_, U_, W_ = [], [], [], []; r_ = np.random.default_rng(5)
    for k in range(nl):
        a0 = (k + .5) / nl * 2 * np.pi; lar = 2 * np.pi / nl * .56; bas = .735 + r_.uniform(-.02, .03) - .03 * (np.cos(a0) > .8); ys2 = np.linspace(.93, bas, 5); G2 = np.empty((5, 5, 3))
        for i, y in enumerate(ys2):
            c, D, r = enveloppe(max(y, .80), .006 + .024 * min(1, (1.2 - y) / .4), n); aa = np.arange(n) / n * 2 * np.pi
            for j, q in enumerate(np.linspace(-1, 1, 5)): a = a0 + q * lar * (1 if i < 4 else (.72 if abs(q) == 1 else 1)); rr = np.interp(a % (2 * np.pi), np.r_[aa, 2 * np.pi], np.r_[r, r[0]]) - (.004 if k % 2 else -.003) + .006 * (1 - q * q); G2[i, j] = (np.sin(a) * rr, y - (.022 * (1 - q * q) if i == 4 else 0), .005 + np.cos(a) * rr)
        for face in (0, 1):
            kk = k % 4; v, tt, uu = grille(G2, (kk / 4 + .004, 0), ((kk + 1) / 4 - .004, .5)); mm_.append(np.full(len(tt), k < 4)); nn = normales(v, tt); d_ = (nn * (v - [0, 0, 0]) * [1, 0, 1]).sum(); tt, uu = (tt, uu) if (d_ > 0) == (face == 0) else (tt[:, ::-1], uu[:, ::-1]); v = v - (norm(v * [1, 0, 1]) * .005 if face else 0); uu = uu + ([0, .5] if face else 0); V_.append(v); T_.append(tt); U_.append(uu); W_.append(poids_jupe(v, 1.16, .93))
    v, T2, U2, W2 = ensemble(list(zip(V_, T_, U_, W_)))
    def p_lan(t):
        cuir(t, 1., "26170e", "5a3922", .52, .09); u, w = (t.uv[..., 0] * 4) % 1, t.uv[..., 1] % .5 * 2; ex = t.uv[..., 1] < .5; e = np.minimum(u, 1 - u) * .075; t.rainure(np.where(ex, e - .008, 1), .0010, .0010); s = w * .20; q = np.hypot((s / .008) % 1 * .008 - .004, e - .0115); t.pose(sm(.002, .001, q) * ex * .7, "8a7350"); rivets(t, np.where(ex, (u - .5) * .075, 1.), s, .042, .0065, .0024); t.al *= (.55 + .45 * ex)[..., None]; t.cavites(.004, .4); t.salir(.5)
    q = Piece("lanieres", v, T2, U2, W2, p_lan, None, 1024, .85); q.maitre = np.concatenate(mm_); L.append(q)
    # Envers des mailles
    q = Piece("envers", V - norm(V * [1, 0, 1]) * .004, T[:, ::-1], U[:, ::-1], p.W, lambda t: (p_maille(t), t.al.__imul__(.4)), None, 256, .25); q.maitre = mai; q.V[:, 1] += .001; L.append(q); return L
def pieces_jambes():
    L = []; V = b.V
    def g_p(V): return (V[:, 1] < 1.10) & (V[:, 1] > .40) & (tbras(V) < -5)
    p = corps(b, g_p, "pantalon", peint=None, R=2048, tris=2300, texel=.62); subdivise(p, 2); p.V = lisse(p.V, p.T, 10); N = normales(p.V, p.T); P = p.V.astype(np.float32); t, ph, _ = M.jambe(P)
    pl = lambda P: np.sin((P[..., 1] * 1. + .10 * np.abs(P[..., 0]) * np.sin(M.jambe(P)[1] * 1.5) + .030 * fbm(P, 9., 2, 3)) * 120 + 5 * fbm(P, 11., 3, 8)); zone = lambda P: np.exp(-((P[..., 1] - .60) / .075) ** 2) + .9 * np.exp(-((P[..., 1] - .485) / .05) ** 2) + .25; gf = lambda P: zone(P) * (.6 + .8 * fbm(P, 8., 2, 77)) * (.5 + .5 * pl(P)) ** 1.4; p.V = p.V + N * ((.012 + .012 * gf(P)) * sm(.48, .56, P[:, 1]) - .004 * sm(.54, .50, P[:, 1]))[:, None]
    def p_laine(t): P = t.P; r = triplan(trame("laine"), P, t.N, .13); g = fbm(P, 10., 4, 3); k = gf(P); c = rgb("221d1a") * (1 - r[..., None]) + rgb("4a4038") * r[..., None]; t.al = c * (.65 + .7 * g)[..., None] * (.72 + .45 * np.clip(k, 0, 1))[..., None]; t.ru[:] = .93; t.h += r * .0006 + (fbm(P, 60., 3, 9) - .5) * .0016; bo = sm(.62, .45, P[..., 1]) * .5; t.pose(bo, "2a2018"); t.cavites(.006, .35); t.salir(.4, "1a1510")
    p.peint = p_laine; L.append(p)
    # Bottes : chausson épais d'un seul cuir, semelle, tige haute, lanières croisées sur fourrure
    P, T, U, W, _ = ajuste(b, "proxies/shoes_shoes02.pack"); import scipy.sparse as sp; from scipy.sparse.csgraph import connected_components as cc
    _, l = cc(sp.coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 0]], np.r_[T[:, 1], T[:, 2]])), (len(P),) * 2), False); haut = np.array([P[l == q][:, 1].max() if (l == q).any() else 9 for q in range(l.max() + 1)]); z = haut[l[T[:, 0]]] < .20; q = Piece("chausson", P, T[z], U[z], W, None, 1500, 1024, .85).compacte(); subdivise(q, 1); N = normales(q.V, q.T); V0 = q.V.copy(); y = V0[:, 1] - V0[:, 1].min(); lip = sm(.034, .030, y); q.V = q.V + N * (.006 + .004 * sm(.03, .08, y))[:, None] + N * [1, 0, 1] * (lip * .009)[:, None]; y = q.V[:, 1] - q.V[:, 1].min() - .008; q.V[:, 1] = np.maximum(0, y) * 1.12; chausson = q
    def g_b(V): return (V[:, 1] < .60) & (V[:, 1] > .03) & (tbras(V) < -5) & (V[:, 2] < .19)
    p = corps(b, g_b, "tige", R=2048, tris=2200, texel=.95); subdivise(p, 2); d = coupe(p, dmax(.10 + .45 * np.maximum(0, p.V[:, 2] - .03) - p.V[:, 1], p.V[:, 1] - .522 + .015 * np.cos(2 * np.arctan2(p.V[:, 2], X_(p.V[:, 0]) - .2)))); p.V = lisse(p.V, p.T, 10); N = normales(p.V, p.T); p.V = p.V + N * (.012 + .010 * sm(.0, -.006, d) + .012 * sm(.42, .53, p.V[:, 1]) + .006 * sm(.20, .12, p.V[:, 1]))[:, None]; k2 = lambda P: sm(.036, .031, P[..., 1])
    def croise(P):
        t, ph, D = M.jambe(P); s = t * 5.2; a = ph / (2 * np.pi); d = np.minimum(np.abs((s + a) % 1 - .5), np.abs((s - a) % 1 - .5)) * .155; return np.where((P[..., 1] > .165) & (P[..., 1] < .47), d - .0085, .05), t, ph
    d, t, ph = croise(p.V); N = normales(p.V, p.T); gros = (.5 + .5 * np.sin(ph * 5 + 30 * p.V[:, 1])) * 0; p.V = p.V + N * (.0045 * sm(.003, -.003, d) + .010 * sm(.02, .035, d) * sm(.17, .22, p.V[:, 1]) * sm(.48, .44, p.V[:, 1]))[:, None]
    def p_botte(t):
        P = t.P; cuir(t, 1., "1c110a", "4a2f1d", .5, .09); d, tj, ph = croise(P); st = sm(.0012, -.0012, d); jam = sm(.155, .185, P[..., 1]); fo = jam * (1 - st) * (t.piece.nom == 'tige'); f_ = None; fo.max() > 0 and fourrure(t, fo, "4c3e30", "1c1510"); t.h += st * jam * .0022; t.al *= (1 + .35 * st * jam)[..., None]; t.rainure(np.where(jam > .5, np.abs(d + .003), 1.), .0009, .0008); t.ao *= 1 - .5 * np.exp(-(np.maximum(d, 0) / .005) ** 2) * fo
        s = k2(P); t.pose(s, rgb("120d09") * (.6 + .8 * fbm(P, 30., 3, 3))[..., None], .85); t.rainure(P[..., 1] - .030, .0016, .0024); q = np.hypot((np.arctan2(P[..., 0] - np.sign(P[..., 0]) * .225, P[..., 2] - .10) * .09 / .009) % 1 * .009 - .0045, P[..., 1] - .038); t.pose(sm(.0024, .0014, q) * .7, "8a7350"); t.h += .0012 * np.sin(P[..., 2] * 190 + 4 * fbm(P, 14., 2, 3)) * sm(.10, .13, P[..., 2]) * sm(.17, .14, P[..., 2]) * (P[..., 1] > .05); bo = sm(.13, .02, P[..., 1]) * (.4 + .6 * fbm(P, 18., 3, 6)); t.pose(bo * .6, "2b231a", .85); t.cavites(.004, .4); t.salir(.4)
    p.peint = p_botte; chausson.peint = p_botte; L += [p, chausson]; return L
def fourrure(t, m, clair="6e6253", sombre="2a231c", dirf=(0, -1, 0), n=90000, lon=.022, g=3):
    """Pelage peint poil par poil."""
    v = fbm(t.P, 30., 3, g); t.pose(m, rgb(sombre) * (.5 + .9 * v)[..., None], .88, 0.); d = np.clip(m, 0, 1); w1 = poils_peints(t, d, n, lon, dirf, sombre, g, 2, .5, .0006); w2 = poils_peints(t, d, n, lon, dirf, clair, g + 1, 1, .8, .0014); w3 = poils_peints(t, d * sm(.4, .7, v), n // 3, lon, dirf, "8d8170", g + 2, 1, .55, .0008); return w2
def pieces_col():
    """Sous-couche de la fourrure de loup : masse gonflée sur les trapèzes et les épaules."""
    p = corps(b, lambda V: f_col(V) < .05, "col", Vp, R=1024, tris=900, texel=.55); subdivise(p, 2); p.V = lisse(p.V, p.T, 24); d = coupe(p, f_col(p.V)); N = normales(p.V, p.T); P = p.V.astype(np.float32); h = .010 + (.040 + .012 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 11) + .022 * (fbm(P, 16., 3, 5) - .5)) * sm(0, .05, -d) ** .6; p.V = p.V + N * h[:, None]
    def f(t): out = lambda q: np.stack([q[:, 0] * 2.4, np.full(len(q), -.75), (q[:, 2] - 0) * 2.0], 1); fourrure(t, np.ones_like(t.h), "4a4136", "120e0b", out, 130000, .035, 8); t.al *= (.55 + .45 * sm(.0, .05, -t.d))[..., None]
    p.peint = f; p.d = d; return [p]
SYM = dict(mains=1500, sangles=210, brassard=780, manchon=330, pantalon=1150, tige=1150, chausson=780, broche=None)
def toutes():
    import poils as po
    L = pieces_peau() + pieces_armure() + pieces_metal() + pieces_jupe() + pieces_jambes() + pieces_col() + po.anneaux_()
    for p in L:
        if p.nom in SYM: gauche(p); p.tris = SYM[p.nom]
    return [p for p in L if len(p.T)]
