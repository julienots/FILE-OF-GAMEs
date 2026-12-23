"""Distribution d'« Iskar » : visages, coiffures, tenues. Voir atelier.py. usage : tenues.py SORTIE nom…"""
from atelier import *
from humans.hair import Head
def T(s): return {x.split()[0]: float(x.split()[1]) for x in s.split(",") if x.strip()}
def LR(s): return ", ".join("%s-%s %s" % (p, x.split()[0], x.split()[1]) for x in s.split(",") for p in "lr")
def m(**k): d = dict(gender=1., age=.6, muscle=.7, weight=.45); d.update(k); return d
def f(**k): d = dict(gender=0., age=.56, muscle=.55, weight=.42, cupsize=.42); d.update(k); return d
ISK = T("head-rectangular .45, nose-greek-incr .3, nose-hump-incr .2, nose-scale-vert-incr .2, chin-prominent-incr .4, chin-width-incr .3, chin-bones-incr .4, " + LR("cheek-bones-incr .7, cheek-inner-decr .5"))
ISK2 = dict(ISK, **T("forehead-scale-vert-decr .45, eyebrows-trans-down .5, eyebrows-angle-down .45, neck-scale-horiz-incr .35, torso-vshape-incr .35, " + LR("eye-height2-decr .35, cheek-bones-incr .9")))
CAST = {
 "iskar": dict(doigts=True, sex="m", h=1.92, macro=m(muscle=.95, weight=.42, age=.60), face=ISK2, peau=("young_caucasian_male", .80, "ffe6d4"), cheveux=("culturalibre_hair_05", "241c17"), boucles=True, yeux="ice", sourcil=("009", "120e0c"), barbe=(.92, .9), fer=1., volume=False, orm=1, S=2048, Sh=1024, loin=2600),
 "evade": dict(sex="m", h=1.88, macro=m(muscle=.74, weight=.36, age=.57), face=ISK, peau=("young_caucasian_male", .84, "ffe4d2"), cheveux=("short02", "191512"), yeux="brownlight", sourcil=("005", "15110e"), barbe=(.55, .3)),
 "enfant": dict(sex="m", h=1.40, macro=m(age=.19, muscle=.5, weight=.42), face=T("head-rectangular .2, nose-scale-vert-decr .2, " + LR("eye-scale-incr .2")), peau=("young_caucasian_male_bare", .92, "ffeadb"), cheveux=("short02", "1f1916"), yeux="brownlight", sourcil=("001", "241c17")),
 "lena": dict(sex="f", h=1.20, macro=f(age=.14, muscle=.45, weight=.45), face=T("head-round .3, " + LR("eye-scale-incr .25")), peau=("young_caucasian_female_bare", .95, "ffece0"), cheveux=("bob02", "4c3322"), yeux="green", sourcil=("001", "4a3526")),
 "mere": dict(sex="f", h=1.69, macro=f(age=.64, weight=.42), face=T("head-oval .4, nose-greek-incr .2, head-age-incr .2, " + LR("cheek-bones-incr .4, eye-bag-incr .3")), peau=("middleage_caucasian_female_bare", .93, "ffeadc"), cheveux=("ponytail01", "2c1f19"), yeux="brown", sourcil=("003", "2a1e18")),
 "soldat": dict(sex="m", h=1.84, macro=m(muscle=.75), face=T("eyebrows-angle-down .4, eyebrows-trans-down .3, head-square .4"), peau=("young_caucasian_male", .8, "ffe6d6"), yeux="grey", S=1024, loin=1300),
 "vael": dict(sex="m", h=1.86, macro=m(age=.84, muscle=.42, weight=.40), face=T("head-age-incr .4, nose-hump-incr .4, nose-scale-vert-incr .3, head-rectangular .5, " + LR("cheek-inner-decr .6, cheek-bones-incr .6, eye-bag-incr .5")), peau=("old_caucasian_male", .95, "ffeee4"), cheveux=("short01", "b9b9ba"), yeux="ice", sourcil=("008", "8e8c8a"), S=2048),
 "aster": dict(sex="f", h=1.80, macro=f(muscle=.78, age=.56), face=T("eyebrows-angle-down .4, eyebrows-trans-down .3, head-oval .4, nose-greek-incr .25, chin-triangle .2, " + LR("cheek-bones-incr .6, eye-scale-incr .12")), peau=("young_caucasian_female", .93, "fff0e2"), cheveux=("braid01", "c99a4e"), yeux="brownlight", sourcil=("004", "8a6434"), S=2048, Sh=1024, loin=2000),
 "bastion": dict(sex="m", h=2.08, macro=m(muscle=1., weight=.72, age=.66), face=T("eyebrows-angle-down .4, eyebrows-trans-down .3, head-square .7, neck-scale-horiz-incr .6"), peau=("middleage_african_male", 1., "ffffff"), yeux="darkbrown", S=2048, loin=2200),
 "volta": dict(sex="f", h=1.73, macro=f(muscle=.74, age=.54, race=dict(asian=.0, caucasian=.15, african=.85)), face=T("eyebrows-angle-down .4, eyebrows-trans-down .3, head-diamond .3, " + LR("cheek-bones-incr .6, eye-scale-incr .12")), peau=("young_african_female", 1.1, "ffffff"), cheveux=("short03", "dfe9ef"), yeux="ice", sourcil=("004", "2a2220"), S=2048, Sh=1024, loin=2000),
 "cendre": dict(sex="m", h=1.80, macro=m(muscle=.72, weight=.32, age=.57, race=dict(asian=.85, caucasian=.15, african=0.)), face=T("eyebrows-angle-down .4, eyebrows-trans-down .3, head-triangular .25"), peau=("young_asian_male", .95, "ffffff"), cheveux=("short02", "6d6d70"), yeux="grey", sourcil=("005", "1c1a1a"), S=2048, loin=2000),
 "nox": dict(fn="nox", sex="f", h=1.76, macro=f(muscle=.80, age=.54, weight=.36), face=T("head-round .15, head-oval .3, eyebrows-angle-down .3, " + LR("cheek-bones-incr .8, eye-scale-incr .12, cheek-inner-decr .4")), peau=("young_caucasian_female", .92, "f2e8ea"), cheveux=("long01", "8a8d95"), yeux="ice", sourcil=("004", "4a4a50"), fer=1., S=2048, Sh=1024, loin=2200, orm=1),
 "nox_nue": dict(fn="nox", masque=False, sex="f", h=1.76, macro=f(muscle=.80, age=.54, weight=.36), face=T("head-round .15, head-oval .3, eyebrows-angle-down .3, " + LR("cheek-bones-incr .8, eye-scale-incr .12, cheek-inner-decr .4")), peau=("young_caucasian_female", .92, "f2e8ea"), cheveux=("long01", "8a8d95"), yeux="ice", sourcil=("004", "4a4a50"), fer=1., S=2048, Sh=1024, loin=2200, orm=1),
 "civil_a": dict(sex="m", h=1.77, macro=m(muscle=.5, weight=.5, age=.6), face=T("head-oval .4, nose-volume-incr .3"), peau=("middleage_caucasian_male", .95, "ffffff"), cheveux=("short04", "4a3426"), yeux="blue", sourcil=("002", "3a2a20"), barbe=(.8, .8)),
 "civil_b": dict(sex="m", h=1.79, macro=m(muscle=.45, weight=.6, age=.72, race=dict(asian=.0, caucasian=.2, african=.8)), face=T("head-square .3"), peau=("middleage_african_male", 1.05, "ffffff"), cheveux=("afro01", "17120f"), yeux="brown", sourcil=("002", "14100e")),
 "civil_c": dict(sex="f", h=1.67, macro=f(weight=.45), face=T("head-oval .3, nose-point-up .2"), peau=("young_caucasian_female2", .95, "ffffff"), cheveux=("long01", "7a4428"), yeux="green", sourcil=("003", "5a3a26")),
 "civil_d": dict(sex="f", h=1.63, macro=f(weight=.55, age=.66, race=dict(asian=.9, caucasian=.1, african=0.)), face=T("head-round .3"), peau=("middleage_asian_female", .97, "ffffff"), cheveux=("bob01", "17130f"), yeux="darkbrown", sourcil=("003", "1a1512")),
}
# --- Mesures du corps ----------------------------------------------------------------------------------------------------
class Mesures:
    def __init__(s, b):
        h = {k: np.array(v) for k, v in b.head.items()}; s.b = b; s.h = h; s.k = b.top / 1.8; s.cou = h["neck_01"][2]; s.ep = h["upperarm_l"][2]; s.xe = h["upperarm_l"][0]; s.taille = h["spine_01"][2]; s.hanche = h["pelvis"][2]; s.genou = h["calf_l"][2]; s.chev = h["foot_l"][2]; s.fourche = h["thigh_l"][2] - .075 * s.k; s.menton = b.chin[2]; s.sommet = b.top; s.oeil = b.eye["l"]
        s.yc = lambda z: np.interp(z, [s.fourche, s.hanche, s.taille, h["spine_03"][2], s.cou], [h["thigh_l"][1], h["pelvis"][1], h["spine_01"][1] - .01, h["spine_03"][1] - .02, h["neck_01"][1]])
        s.A = [h["upperarm_l"], h["lowerarm_l"], h["hand_l"], h["hand_l"] + (h["fingers_a_l"] - h["hand_l"]) * 2]; s.J = [h["thigh_l"], h["calf_l"], h["foot_l"]]
    def _axe(s, P, L):
        """Paramètre le long d'une ligne brisée (0 à n), distance à l'axe, angle autour (0 : dehors)."""
        Q = np.array(P, np.float64, copy=True); Q[..., 0] = np.abs(Q[..., 0]); best = None
        for i in range(len(L) - 1):
            a, d = L[i], L[i + 1] - L[i]; t = ((Q - a) @ d) / (d @ d); tc = np.clip(t, 0 if i else -9, 1 if i < len(L) - 2 else 9); r = Q - (a + tc[..., None] * d); D = np.linalg.norm(r, axis=-1); u = d / np.linalg.norm(d); e = np.array([1., 0, 0]) - u * u[0]; e /= np.linalg.norm(e); g = np.cross(u, e); ph = np.arctan2(r @ g, r @ e)
            if best is None: best = [i + tc, D, ph]
            else: c = D < best[1]; best = [np.where(c, i + tc, best[0]), np.where(c, D, best[1]), np.where(c, ph, best[2])]
        return best
    def bras(s, P):
        t, D, ph = s._axe(P, s.A); d = s.A[1] - s.A[0]; d = d / np.linalg.norm(d); Q = np.abs(P[..., 0]); hors = (Q - s.xe) * d[0] + (P[..., 2] - s.ep) * d[2]; return np.where((hors > -.12 * s.k) & (Q > s.xe * .62) & (D < .15 * s.k), t, -9), ph
    def jambe(s, P): t, D, ph = s._axe(P, s.J); return np.where(P[..., 2] < s.fourche + .16 * s.k, t, -9), ph
    def main(s, P): a, d = s.A[2], s.A[3] - s.A[2]; Q = np.array(P, np.float64, copy=True); Q[..., 0] = np.abs(Q[..., 0]); u = np.clip(((Q - a) @ d) / (d @ d), -.6, 1.6); return np.linalg.norm(Q - a - u[..., None] * d, axis=-1)
    def avant(s, P): return P[..., 1] - s.yc(P[..., 2])
def dmax(*a): o = a[0]; [o := np.maximum(o, x) for x in a[1:]]; return o
def dmin(*a): o = a[0]; [o := np.minimum(o, x) for x in a[1:]]; return o
# --- Trames ------------------------------------------------------------------------------------------------------------------
_tr = {}
def trame(n, R=512):
    """Motifs répétables, relief 0 à 1 : écaille, maille, cuir, sergé."""
    if n in _tr: return _tr[n]
    y, x = np.meshgrid((np.arange(R) + .5) / R, (np.arange(R) + .5) / R, indexing="ij")
    if n == "ecaille":
        o = np.zeros((R, R)); K = 8
        for j in range(-1, K + 2):
            for i in range(-1, K + 2): cx, cy = (i + .5 * (j % 2)) / K, j / K; dx, dy = np.abs(x - cx) * K, (y - cy) * K; d = np.maximum(dx * 1.0 + np.abs(dy) * .58, np.abs(dy) * 1.16) ; o = np.maximum(o, np.where(d < .56, sm(.56, .44, d) * (.72 - .28 * dy), 0))
    elif n == "maille": K = 16; o = .5 + .5 * np.sin(x * K * 2 * np.pi) * np.cos(y * K * 2 * np.pi); o = o ** .7
    elif n == "serge": K = 26; o = .5 + .5 * np.sin((x * K + y * K) * 2 * np.pi); o *= .75 + .25 * np.sin((x - y) * K * 2 * np.pi)
    else:
        g = np.random.default_rng(4); p = g.random((420, 2)); d1 = np.full((R, R), 9.); d2 = d1.copy()
        for q in p: dx = np.abs(x - q[0]); dy = np.abs(y - q[1]); d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)); d2 = np.minimum(d2, np.maximum(d, d1)); d1 = np.minimum(d1, d)
        o = sm(0, .016, d2 - d1)
    _tr[n] = o.astype(np.float32)[..., None]; return _tr[n]
def fond(t, n, taille, h, coul, sombre, ru=(.7, .85), me=0., grain=.25):
    """Étoffe ou écailles sur toute la pièce : couleur entre deux tons selon le relief."""
    r = triplan(trame(n), t.P, t.N, taille)[..., 0]; g = fbm(t.P, 14., 4, 2); w = (r * .75 + .25)[..., None]; c = rgb(sombre) * (1 - w) + rgb(coul) * w; t.al = c * (1 - grain + 2 * grain * g[..., None]); t.h += r * h; t.ru = ru[0] + (ru[1] - ru[0]) * (1 - r) + (g - .5) * .12; t.me[:] = me * r; t.ao *= .75 + .25 * r; return r
def metal(t, m, coul, ru=.32, bross=.5, me=1.):
    """Métal brossé, traces de forge, micro-rayures."""
    b = triplan(matiere("metal"), t.P, t.N, .11)[..., 0]; b = b / max(1e-3, b[t.C].mean()); g = fbm(t.P, 22., 4, 7); r = fbm(t.P * [1, 1, .18], 260., 2, 3); c = rgb(coul)[None, None] * (1 + bross * (b - 1) + .35 * (g - .5))[..., None]; t.pose(m, c); t.pose(m, ru=ru + .28 * (g - .45) + .10 * (r - .5), me=me); t.h += m * (r - .5) * .00012; return t
# --- Têtes ------------------------------------------------------------------------------------------------------------------------
def valeurs(b, a, P, C):
    """Valeur portée par les sommets du corps, lue aux points P (moyenne des trois plus proches)."""
    from scipy.spatial import cKDTree
    d, i = cKDTree(b.V).query(P[C], 3); w = 1 / (d + 1e-4) ** 2; o = np.zeros(C.shape, np.float32); o[C] = (a[i] * w).sum(1) / w.sum(1); return o
def masque_barbe(b, hd, c):
    mk = np.zeros(len(b.V)); mk[hd.idx] = np.clip(hd.beard_mask(1., c["barbe"][1], 1.), 0, 1); mo = b.mouth; V = b.V; mk[(np.abs(V[:, 0]) < .036) & (V[:, 1] > mo[1] + .010) & (V[:, 2] > mo[2] - .024) & (V[:, 1] < mo[1] + .09)] = 0; return mk
def braise(a):
    """Yeux d'acier : iris gris pâle cerclé de noir, qui rougeoie quand il force. Renvoie (couleur, lueur)."""
    R = a.shape[0]; y, x = np.meshgrid(np.arange(R) / R, np.arange(R) / R, indexing="ij"); r = np.minimum(np.hypot(x - .7057, y - .7029), np.hypot(x - .2914, y - .2986)) / .1128; w = sm(1.08, .98, r)[..., None]; g = a.mean(-1, keepdims=True); a = a * (1 - w) + g * np.array([.78, .92, 1.12]) * 1.05 * w; a = a * (1 - .75 * np.exp(-((r - 1.) / .10) ** 2))[..., None] * (1 - .25 * sm(1.1, 2.2, r))[..., None]; return a.astype(np.float32), (sm(1.0, .85, r) * sm(.26, .55, r) * .9).astype(np.float32)
def boucles(b, i, coul, gris=.10, g=0):
    """Coiffure en mèches : chaque ruban du modèle reçoit une mèche peinte cheveu par cheveu, pointe effilée."""
    from PIL import ImageDraw; from scipy.spatial import cKDTree
    q = ajuste(b, ref("hair", i)["file"], "cheveux", alpha=True); n = 4; R = 2048; ks = np.round(q.UV.reshape(-1, 2) * 8192).astype(int); _, inv = np.unique(ks, axis=0, return_inverse=True); I = inv.ravel().reshape(-1, 3); f_ = np.arange(I.max() + 1)
    def r_(i):
        while f_[i] != i: f_[i] = f_[f_[i]]; i = f_[i]
        return i
    for a, b_, c in I: f_[r_(b_)] = r_(a); f_[r_(c)] = r_(a)
    gr = np.array([r_(a) for a in I[:, 0]]); tr = cKDTree(b.V); rg = np.random.default_rng(g); U = q.UV.copy(); garde = np.ones(len(q.T), bool)
    for w in np.unique(gr):
        t = np.nonzero(gr == w)[0]; u = q.UV[t].reshape(-1, 2); m_ = u.mean(0); _, _, vt = np.linalg.svd(u - m_, full_matrices=False); x, y = ((u - m_) @ vt.T).T; X = (x - x.min()) / max(np.ptp(x), 1e-6)
        if np.ptp(x) > .55: garde[t] = False; continue # triangles aberrants du modèle
        bn = np.linspace(0, 1, 9); lo = np.array([y[np.abs(X - a) < .16].min() if (np.abs(X - a) < .16).any() else y.min() for a in bn]); hi = np.array([y[np.abs(X - a) < .16].max() if (np.abs(X - a) < .16).any() else y.max() for a in bn]); Y = np.clip((y - np.interp(X, bn, lo)) / np.maximum(np.interp(X, bn, hi) - np.interp(X, bn, lo), 1e-5), 0, 1); P = q.V[q.T[t]].reshape(-1, 3); d = tr.query(P)[0]
        if d[X < .2].mean() > d[X > .8].mean(): X = 1 - X
        k = int(rg.integers(n)); U[t] = np.stack([.01 + .98 * X, (k + .06 + .88 * Y) / n], 1).reshape(-1, 3, 2)
    q.UV = U[garde]; q.T = q.T[garde]; te = Image.new("L", (R, R // 2), 0); al = Image.new("L", (R, R // 2), 0); dt, da = ImageDraw.Draw(te), ImageDraw.Draw(al); Hs = R // 2 // n; gm = np.zeros((R // 2, R), np.float32)
    for k in range(n):
        y0 = Hs * k; da.polygon([(0, y0 + Hs * .10), (R * .66, y0 + Hs * .16), (R * .86, y0 + Hs * .5), (R * .66, y0 + Hs * .84), (0, y0 + Hs * .90)], 255); dt.rectangle((0, y0, R, y0 + Hs), 34)
        for h in range(520):
            s0 = rg.random(); fin = rg.uniform(.72, 1.); ph = rg.uniform(0, 6.28); am = rg.uniform(.0, .035); xs = np.linspace(0, fin, 26); c_ = .5 + (s0 - .5) * .92 * (1 - .55 * xs ** 2.2) + am * np.sin(xs * 9 + ph) + .03 * np.sin(xs * 5 + k); v = int(255 * (.95 if rg.random() < gris else rg.uniform(.12, .62))); pts = [(x * R, y0 + Hs * (.03 + .94 * y)) for x, y in zip(xs, c_)]; dt.line(pts, v, int(rg.integers(1, 4))); da.line(pts, 255, 2)
    v = np.asarray(te, np.float32)[::-1] / 255; a_ = np.asarray(al, np.float32)[::-1] / 255; co = rgb(coul) * (.35 + 2.3 * v)[..., None] + sm(.80, .92, v)[..., None] * .16; nx = np.zeros(v.shape + (3,), np.float32); nx[..., 1] = np.clip(-(np.roll(v, -1, 0) - np.roll(v, 1, 0)) * .9, -.8, .8); nx[..., 2] = 1; q.UV[..., 1] = 1 - q.UV[..., 1]; q.mat = uni(np.concatenate([co, a_[..., None]], -1), norm(nx) * .5 + .5, .5); return q
def tete(b, c, M, garde, barbe_volume=True):
    """Peau visible, yeux, dents, sourcils, cils, cheveux, barbe."""
    n, val, tint = c["peau"]; src = image(MH + "textures/skin_%s.jpg" % n); L = []; hd = Head(b)
    def peau(p):
        R = 2048; a = src[:R, :R].copy(); a = (a * .82 + a.mean(-1, keepdims=True) * .18) * val * rgb(tint) * np.array([.97, 1., 1.02]); g = a.mean(-1); fl = np.asarray(Image.fromarray(g).resize((256, 256), Image.BOX).resize((R, R), Image.BICUBIC)); pore = (g - fl) / np.maximum(fl, .02); P, N, C = releve(p, R); h = np.clip(pore, -.6, .6) * .00035 + (fbm(P, 900., 2, 1) - .5) * .00016
        t = Toile.__new__(Toile); t.P, t.N, t.C, t.R = P, N, C, R; t.al, t.h = a, h.astype(np.float32); z = (R, R); t.ao = np.ones(z, np.float32); t.em = np.zeros(z, np.float32); t.me = np.zeros(z, np.float32); e = M.oeil; X = np.abs(P[..., 0])
        gras = np.exp(-((X / .028) ** 2 + ((P[..., 2] - e[2] + .005) / .055) ** 2)) * (P[..., 1] < e[1] + .03); lev = np.exp(-((X / .028) ** 2 + ((P[..., 2] - b.mouth[2]) / .011) ** 2)) * (P[..., 1] < e[1] + .03); t.ru = (.60 + .10 * (fbm(P, 60., 3, 2) - .5) - .14 * gras - .16 * lev).astype(np.float32)
        if c.get("barbe"):
            B = sm(.05, .75, valeurs(b, masque_barbe(b, hd, c), P, C)); t.B = B; bc = rgb(c["cheveux"][1]); t.al = t.al * (1 - (.45 * c["barbe"][0] * B)[..., None]) + bc * (.45 * c["barbe"][0] * B)[..., None]; w = poils(P, C, B * c["barbe"][0], 26000, .006, 5); t.al = t.al * (1 - w[..., None]) + bc * w[..., None]; t.h += w * .0004; t.ru = t.ru + .15 * w
        cv = c.get("creux", 0.)
        if cv or c.get("fer"): # orbites creusées, joues marquées
            o_ = np.exp(-(((X - abs(e[0])) / .024) ** 2 + ((P[..., 2] - e[2] - .004) / .016) ** 2)) * (P[..., 1] < e[1] + .03); t.al = t.al * (1 - .42 * max(cv, .8) * o_)[..., None] * np.where(o_[..., None] > .05, np.array([1.03, .97, .97]), 1)
        if c.get("fer"): # le fer remonte sous la peau : veines sombres, lueur quand il force ; cicatrice au sourcil
            q = P + .030 * np.stack([fbm(P, 24., 3, 21 + i) - .5 for i in range(3)], -1); r1 = np.abs(fbm(q, 17., 3, 31) - .5); r2 = np.abs(fbm(q, 34., 2, 37) - .5); zf = np.clip(np.maximum(sm(M.menton - .015, M.menton - .06, P[..., 2]) * (P[..., 1] < e[1] + .16), (M.bras(P)[0] > 1.5) * 1.), 0, 1)
            v = np.maximum(sm(.018, .006, r1), .7 * sm(.013, .004, r2)) * zf; t.pose(v * .55, "3a2c30", .4, .3); t.h += v * .0005
            xs = (P[..., 0] + abs(e[0])) + .35 * (P[..., 2] - e[2]) + .0016 * np.sin(P[..., 2] * 700); ci = np.exp(-(xs / .0013) ** 2) * sm(-.042, -.034, P[..., 2] - e[2]) * sm(.036, .030, P[..., 2] - e[2]) * (np.abs(P[..., 2] - e[2]) > .008) * (P[..., 1] < e[1] + .03); t.pose(ci * .6, "c98f82", .4); t.h -= ci * .0006; t.pose(lev * .35, "7a4038")
        return t.finir()
    p = corps(b, garde, "peau", peau=1., texel=1.25); p.mat = peau; L.append(p)
    ey = ref("eyes", c["yeux"]); q = ajuste(b, "proxies/eyes_low-poly.pack", "yeux", texel=1.7); a_ = image(MH + "textures/" + ey["material"]["diffuse"], "RGB", 512); a_, e_ = braise(a_) if c.get("fer") else (a_, 0.); q.mat = uni(a_, None, .06, 0., e_); L.append(q)
    te = ref("teeth", "teeth_base"); q = ajuste(b, te["file"], "dents", texel=.5, tris=1100); q.mat = uni(image(MH + "textures/" + te["material"]["diffuse"], "RGB", 512) * .8, None, .3); L.append(q); return_ = L
    def carte(i, sorte, nom, coul, k=1., cont=1., R=1024, texel=1.):
        r = ref(sorte, i); a = image(MH + "textures/" + r["material"]["diffuse"], "RGBA", R).copy(); g = a[..., :3].mean(-1); al = a[..., 3]; o = al > .3; g = (g / max(1e-3, g[o].mean() if o.any() else 1)) ** cont; a[..., :3] = np.clip(rgb(coul) * np.clip(g, .15, 3.2)[..., None] * k, 0, 1); q = ajuste(b, r["file"], nom, alpha=True, texel=texel); h = etale(np.where(o, g, 0).astype(np.float32), o, 3); nx = np.zeros(g.shape + (3,), np.float32); nx[..., 0] = np.clip(-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .8, -1, 1); nx[..., 1] = np.clip(-(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .8, -1, 1); nx[..., 2] = 1; q.mat = uni(a, norm(nx) * .5 + .5, .5); return q
    if c.get("sourcil"): L.append(carte("eyebrow" + c["sourcil"][0], "eyebrows", "sourcils", c["sourcil"][1], 1., .6, 512, 1.6))
    L.append(carte("eyelashes0" + ("1" if c["sex"] == "m" else "3"), "eyelashes", "cils", "0a0807", 1., .3, 512, 1.6))
    if c.get("cheveux"):
        q = boucles(b, c["cheveux"][0], c["cheveux"][1], c.get("gris", .05)) if c.get("boucles") else carte(c["cheveux"][0], "hair", "cheveux", c["cheveux"][1], 1., .9, 2048); ce = np.array([0, M.oeil[1] + .09, M.oeil[2] + .02]); r = norm(q.V - ce); n = normales_soudees(q.V, q.T); n = np.where((n * r).sum(1, keepdims=True) < 0, -n, n); q.N = norm(n * .35 + r * .65); L.append(q)
    if c.get("barbe") and c["barbe"][0] > .7 and barbe_volume and c.get("volume", True): L += toison(b, hd, M, c)
    return L
def poils(P, C, dens, n, lon, g=1, larg=1):
    """Poils tracés un à un vers le bas, dans l'espace uv."""
    from PIL import ImageDraw
    R = P.shape[0]; ys, xs = np.nonzero(C & (dens > .02)); r = np.random.default_rng(g); i = r.integers(0, len(ys), n); i = i[r.random(n) < dens[ys[i], xs[i]]]; y, x = ys[i], xs[i]; z = P[..., 2]; gx = np.roll(z, -2, 1) - np.roll(z, 2, 1); gy = np.roll(z, -2, 0) - np.roll(z, 2, 0); ech = np.linalg.norm(np.roll(P, -2, 1) - np.roll(P, 2, 1), axis=-1) / 4; im = Image.new("L", (R, R)); d = ImageDraw.Draw(im)
    for a, b in zip(x, y):
        vx, vy = -gx[b, a], -gy[b, a]; l = math.hypot(vx, vy)
        if l < 1e-6 or l > .05: continue
        q = r.normal(0, .35); vx, vy = vx / l, vy / l; vx, vy = vx * math.cos(q) - vy * math.sin(q), vx * math.sin(q) + vy * math.cos(q); e = lon * r.uniform(.5, 1.2) / max(ech[b, a], 1e-4); e = min(e, 40); d.line((a, b, a + vx * e, b + vy * e), int(r.integers(120, 255)), larg)
    return np.asarray(im, np.float32) / 255 * C
def toison(b, hd, M, c):
    """Barbe en volume : trois peaux superposées couvertes de poils."""
    mk = sm(.12, .8, masque_barbe(b, hd, c)); O = []
    for i, h in enumerate((.0022, .0046, .0068)):
        q = corps(b, lambda V: mk > .10, "barbe", alpha=True, texel=1.); idx = np.unique([v for k in b.body_faces for v in b.faces[k] if all(mk[w] > .10 for w in b.faces[k])]); a = mk[idx]; q.V = q.V + normales_soudees(q.V, q.T) * (h * sm(.1, .7, a))[:, None] + np.array([0, 0, -.35 * h]) * a[:, None]; q.tris = 620
        def mat(p, i=i):
            R = 2048; P, N, C = releve(p, R); B = valeurs(b, mk, P, C); w = poils(P, C, B * (.95 - .22 * i), 52000 - 9000 * i, .010, 11 + i, 2); g = .55 + .22 * i + .5 * (fbm(P, 700., 2, i) - .5); return uni(np.concatenate([rgb(c["cheveux"][1]) * g[..., None] * 1.25, np.clip(w * 1.6, 0, 1)[..., None]], -1), None, .62)
        q.mat = mat; q.N = normales_soudees(q.V, q.T); O.append(q)
    return O
# --- Pièces communes ----------------------------------------------------------------------------------------------------------------
def combinaison(b, M, peint, tris=5200, haut=.0, mains=2.02, gonfle=.0035, R=2048, nom="combinaison"):
    """Combinaison près du corps, la musculature reste lisible."""
    def g(V): t, _ = M.bras(V); return (V[:, 2] < M.cou + .02 * M.k + haut) & (t < mains) & (V[:, 2] > M.chev - .03)
    p = corps(b, g, nom); p.V = lisse(p.V, p.T, 3); p.V = p.V + normales_soudees(p.V, p.T) * gonfle; p.tris = tris
    def mat(q): t = Toile(q, R); peint(t); return t.finir()
    p.mat = mat; return p
def dure(b, M, nom, champ, peint, R=1024, **k):
    p = plaque(b, nom, champ, **k)
    def mat(q): t = Toile(q, R); t.d = champ(t.P); peint(t); return t.finir()
    p.mat = mat; return p
def bottes(b, M, haut, peint, ep=.008, tris=700, coul="17130f", modele="shoes03"):
    """Vraie chaussure de cuir, prolongée par une tige souple."""
    r = ref("shoes", modele); a = image(MH + "textures/" + r["material"]["diffuse"], "RGB", 1024).copy(); g = a.mean(-1); mo = max(1e-3, np.median(g[g > .003])); g = np.clip(g / mo, .25, 2.6); q = ajuste(b, r["file"], "chaussures", texel=.9, tris=1100); q.V[:, 2] = np.maximum(q.V[:, 2], 0); h = g * 0; n = np.zeros(a.shape, np.float32); n[..., 0] = np.clip(-(np.roll(g, -1, 1) - np.roll(g, 1, 1)) * .35, -.6, .6); n[..., 1] = np.clip(-(np.roll(g, -1, 0) - np.roll(g, 1, 0)) * .35, -.6, .6); n[..., 2] = 1; q.mat = uni(rgb(coul) * g[..., None], norm(n) * .5 + .5, .42)
    p = dure(b, M, "tige", lambda P: dmax(P[..., 2] - haut, M.chev + .012 - P[..., 2]), lambda t: (peint(t), [t.__setattr__("h", t.h + .0011 * np.sin(t.P[..., 2] * 150 + 3 * fbm(t.P, 12., 2, 3)) * sm(M.chev + .13, M.chev + .04, t.P[..., 2]))]), ep=ep, biseau=.005, lissage=8, sub=1, tris=tris); return [q, p]
def cuir(t, coul="1a1613", clair="2b241e", ru=.48): fond(t, "cuir", .055, .00022, clair, coul, (ru, ru + .2), 0., .3); t.ru = np.clip(t.ru - .12 * fbm(t.P, 9., 3, 4), .2, 1)
def crane(b, M, nom, champ, gap, liss, peint, tris, sub=1, R=1024, ep=.006, forme=None, base=None, **k):
    """Casque, cagoule ou capuche : forme de la tête gonflée et lissée."""
    if base: p = Piece(nom, *base, **k)
    else:
        p = corps(b, lambda V: (V[:, 2] > M.cou - .10) & (np.abs(V[:, 0]) < M.xe * .8), nom, **k)
        for _ in range(sub): subdivise(p)
        p.V = lisse(p.V, p.T, liss); p.V = p.V + normales_soudees(p.V, p.T) * gap; p.V = lisse(p.V, p.T, 4)
    if forme: p.V = forme(p.V)
    d = coupe(p, champ(p.V)); d = coupe(p, d + .006, False) - .006; p.V = p.V + normales_soudees(p.V, p.T) * (ep * sm(0, .006, -d))[:, None]; p.tris = tris
    def mat(q): t = Toile(q, R); t.d = champ(t.P); peint(t); return t.finir()
    p.mat = mat; return p
def capuchon(b, M, bas, gap, nu=84):
    """Capuche de toile : ovales mesurés sur la tête et le cou, sans les oreilles, épaulée en bas, plissée. -> (V, T, UV, W)"""
    k, e = M.k, M.oeil; H = b.V[M.bras(b.V)[0] < .05]; t = H[H[:, 2] > e[2] + .045 * k]; A0 = np.abs(t[:, 0]).max(); zc = e[2] + .035 * k; zs = np.linspace(bas, zc, 40); R = []
    for z in zs:
        q = H[np.abs(H[:, 2] - z) < .010 * k]; c = q[np.abs(q[:, 0]) < .045 * k]; R.append((min(np.abs(q[:, 0]).max(), A0 if z > M.menton - .03 * k else .150 * k), c[:, 1].min(), c[:, 1].max()))
    R = np.array(R); g = np.exp(-(np.arange(-6, 7) / 3.) ** 2); g /= g.sum(); R = np.stack([np.convolve(np.pad(R[:, i], 6, "edge"), g, "valid") for i in range(3)], 1); C_ = t[:, 2].max() - zc + gap
    pr = [(a + gap, (y0 + y1) / 2, (y1 - y0) / 2 + gap, z) for (a, y0, y1), z in zip(R, zs)]; a, yc, B, _ = pr[-1]; pr += [(a * np.cos(f), yc + .012 * k * np.sin(f), B * np.cos(f), zc + C_ * np.sin(f)) for f in np.linspace(.05, np.pi / 2 - .01, 26)]
    th = np.linspace(-.05, 2 * np.pi + .05, nu + 1); nv = len(pr); V = np.array([[np.sin(x) * a, yc + np.cos(x) * B, z] for a, yc, B, z in pr for x in th]); D = norm(V - np.array([0, pr[20][1], zc])); V = V + D * ((fbm(V.astype(np.float32) * np.array([1, 1, .35], np.float32), 22., 3, 5) - .5) * .020 * k)[:, None]; uv = np.array([[.02 + .62 * i / nu, .02 + .48 * j / nv] for j in range(nv) for i in range(nu + 1)]); I = lambda i, j: j * (nu + 1) + i
    T = np.array([q for j in range(nv - 1) for i in range(nu) for q in ((I(i, j), I(i, j + 1), I(i + 1, j + 1)), (I(i, j), I(i + 1, j + 1), I(i + 1, j)))]); W = np.array([b.W[np.argmin(((b.V - v) ** 2).sum(1))] for v in V]); return np.concatenate([V, V - D * .005]), np.concatenate([T, T[:, ::-1] + len(V)]), np.concatenate([uv[T], uv[T[:, ::-1]] + [0, .49]]), np.concatenate([W, W]) # doublure
def vetement(b, i, sorte="outfits", nom="tenue", repeint=None, texel=1., ru=.85, tris=None):
    r = ref(sorte, i); a = image(MH + "textures/" + r["material"]["diffuse"].replace(".png", ".png"), "RGB", 2048 if sorte == "outfits" else 1024).copy(); R = a.shape[0]; n = r["material"].get("normal"); n = image(MH + "textures/" + n, "RGB", R, False).copy() if n else None
    if n is None: g = a.mean(-1); l = np.asarray(Image.fromarray(g).resize((R // 4,) * 2, Image.BOX).resize((R, R), Image.BICUBIC)); h = (g - l) / np.maximum(l, .02); n = np.zeros((R, R, 3), np.float32); n[..., 0] = np.clip(-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5, -.7, .7); n[..., 1] = np.clip(-(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5, -.7, .7); n[..., 2] = 1; n = norm(n) * .5 + .5
    rr = np.full((R, R), ru, np.float32); q = ajuste(b, r["file"], nom, texel=texel, tris=tris)
    if repeint: a, rr = repeint(a, n, rr)
    q.mat = uni(a, n, rr); return q
def visible(b, M, vets, bras_nus=False):
    """Peau laissée visible par des vêtements : tête, cou, mains (avant-bras), rien d'autre."""
    k = np.ones(len(b.V), bool)
    for v in vets: k[v.cache] = False
    t, _ = M.bras(b.V); z = b.V[:, 2]; ok = (z > M.cou - .075 * M.k) & (np.abs(b.V[:, 0]) < M.xe * .75) | (t > (.4 if bras_nus else 1.7)) | (z < M.genou - .05) & (z > .0); r = k & ok; e = r.copy()
    for f_ in b.body_faces:
        q = b.faces[f_]
        if any(r[v] for v in q): e[list(q)] = True
    e &= ok; return lambda V: e
def teinter(a, masque, coul, k=1.):
    """Reteint une étoffe en gardant son grain."""
    g = a.mean(-1); mo = max(1e-3, np.median(g[masque])) if masque.any() else 1; return np.where(masque[..., None], rgb(coul) * np.clip(g / mo, .35, 1.5)[..., None] * k, a)
def laine(n, coul, g=0):
    """Étoffe unie : le relief du vêtement ombre une maille fine."""
    R = n.shape[0]; y, x = np.meshgrid(np.arange(R), np.arange(R), indexing="ij"); f_ = trame("serge")[(y * 2) % 512, (x * 2) % 512, 0]; r = np.random.default_rng(g).random((R // 64, R // 64)).astype(np.float32); r = np.asarray(Image.fromarray(r).resize((R, R), Image.BICUBIC)); s = .5 + .5 * n[..., 1] / .5 * .5 + .25 * (n[..., 0] - .5); return rgb(coul) * (np.clip(s, .4, 1.4) * (.78 + .3 * f_) * (.85 + .3 * r))[..., None]
