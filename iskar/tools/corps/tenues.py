"""Distribution d'« Iskar » : visages, coiffures, tenues. Voir atelier.py. usage : tenues.py SORTIE nom…"""
from atelier import *
from humans.hair import Head
def T(s): return {x.split()[0]: float(x.split()[1]) for x in s.split(",") if x.strip()}
def LR(s): return ", ".join("%s-%s %s" % (p, x.split()[0], x.split()[1]) for x in s.split(",") for p in "lr")
def m(**k): d = dict(gender=1., age=.6, muscle=.7, weight=.45); d.update(k); return d
def f(**k): d = dict(gender=0., age=.56, muscle=.55, weight=.42, cupsize=.42); d.update(k); return d
ISK = T("head-rectangular .45, nose-greek-incr .3, nose-hump-incr .2, nose-scale-vert-incr .2, chin-prominent-incr .4, chin-width-incr .3, chin-bones-incr .4, " + LR("cheek-bones-incr .7, cheek-inner-decr .5"))
CAST = {
 "iskar": dict(sex="m", h=1.90, macro=m(muscle=.92, weight=.44, age=.60), face=ISK, peau=("young_caucasian_male", .86, "ffe9d6"), cheveux=("short04", "17130f"), yeux="brownlight", sourcil=("005", "15110e"), barbe=(1., 1.), S=2048, Sh=1024, loin=2200),
 "evade": dict(sex="m", h=1.88, macro=m(muscle=.74, weight=.36, age=.57), face=ISK, peau=("young_caucasian_male", .84, "ffe4d2"), cheveux=("short02", "191512"), yeux="brownlight", sourcil=("005", "15110e"), barbe=(.55, .3)),
 "enfant": dict(sex="m", h=1.40, macro=m(age=.19, muscle=.5, weight=.42), face=T("head-rectangular .2, nose-scale-vert-decr .2, " + LR("eye-scale-incr .2")), peau=("young_caucasian_male_bare", .92, "ffeadb"), cheveux=("short02", "1f1916"), yeux="brownlight", sourcil=("001", "241c17")),
 "lena": dict(sex="f", h=1.20, macro=f(age=.14, muscle=.45, weight=.45), face=T("head-round .3, " + LR("eye-scale-incr .25")), peau=("young_caucasian_female_bare", .95, "ffece0"), cheveux=("bob02", "4c3322"), yeux="green", sourcil=("001", "4a3526")),
 "mere": dict(sex="f", h=1.69, macro=f(age=.64, weight=.42), face=T("head-oval .4, nose-greek-incr .2, head-age-incr .2, " + LR("cheek-bones-incr .4, eye-bag-incr .3")), peau=("middleage_caucasian_female_bare", .93, "ffeadc"), cheveux=("ponytail01", "2c1f19"), yeux="brown", sourcil=("003", "2a1e18")),
 "soldat": dict(sex="m", h=1.84, macro=m(muscle=.75), face=T("head-square .4"), peau=("young_caucasian_male", .8, "ffe6d6"), yeux="grey", S=1024, loin=1300),
 "vael": dict(sex="m", h=1.86, macro=m(age=.84, muscle=.42, weight=.40), face=T("head-age-incr .4, nose-hump-incr .4, nose-scale-vert-incr .3, head-rectangular .5, " + LR("cheek-inner-decr .6, cheek-bones-incr .6, eye-bag-incr .5")), peau=("old_caucasian_male", .95, "ffeee4"), cheveux=("short01", "b9b9ba"), yeux="ice", sourcil=("008", "8e8c8a"), S=2048),
 "aster": dict(sex="f", h=1.80, macro=f(muscle=.78, age=.56), face=T("head-oval .4, nose-greek-incr .25, chin-triangle .2, " + LR("cheek-bones-incr .6, eye-scale-incr .12")), peau=("young_caucasian_female", .93, "fff0e2"), cheveux=("braid01", "c99a4e"), yeux="brownlight", sourcil=("004", "8a6434"), S=2048, Sh=1024, loin=2000),
 "bastion": dict(sex="m", h=2.08, macro=m(muscle=1., weight=.72, age=.66), face=T("head-square .7, neck-scale-horiz-incr .6"), peau=("middleage_african_male", 1., "ffffff"), yeux="darkbrown", S=2048, loin=2200),
 "volta": dict(sex="f", h=1.73, macro=f(muscle=.74, age=.54, race=dict(asian=.0, caucasian=.15, african=.85)), face=T("head-diamond .3, " + LR("cheek-bones-incr .6, eye-scale-incr .12")), peau=("young_african_female", 1.1, "ffffff"), cheveux=("short03", "dfe9ef"), yeux="ice", sourcil=("004", "2a2220"), S=2048, Sh=1024, loin=2000),
 "cendre": dict(sex="m", h=1.80, macro=m(muscle=.72, weight=.32, age=.57, race=dict(asian=.85, caucasian=.15, african=0.)), face=T("head-triangular .25"), peau=("young_asian_male", .95, "ffffff"), cheveux=("short02", "6d6d70"), yeux="grey", sourcil=("005", "1c1a1a"), S=2048, loin=2000),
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
def tete(b, c, M, garde, barbe_volume=True):
    """Peau visible, yeux, dents, sourcils, cils, cheveux, barbe."""
    n, val, tint = c["peau"]; src = image(MH + "textures/skin_%s.jpg" % n); L = []; hd = Head(b)
    def peau(p):
        R = 2048; a = src[:R, :R].copy(); a = (a * .82 + a.mean(-1, keepdims=True) * .18) * val * rgb(tint) * np.array([.97, 1., 1.02]); g = a.mean(-1); fl = np.asarray(Image.fromarray(g).resize((256, 256), Image.BOX).resize((R, R), Image.BICUBIC)); pore = (g - fl) / np.maximum(fl, .02); P, N, C = releve(p, R); h = np.clip(pore, -.6, .6) * .00035 + (fbm(P, 900., 2, 1) - .5) * .00016
        t = Toile.__new__(Toile); t.P, t.N, t.C, t.R = P, N, C, R; t.al, t.h = a, h.astype(np.float32); z = (R, R); t.ao = np.ones(z, np.float32); t.em = np.zeros(z, np.float32); t.me = np.zeros(z, np.float32); e = M.oeil; X = np.abs(P[..., 0])
        gras = np.exp(-((X / .028) ** 2 + ((P[..., 2] - e[2] + .005) / .055) ** 2)) * (P[..., 1] < e[1] + .03); lev = np.exp(-((X / .028) ** 2 + ((P[..., 2] - b.mouth[2]) / .011) ** 2)) * (P[..., 1] < e[1] + .03); t.ru = (.60 + .10 * (fbm(P, 60., 3, 2) - .5) - .14 * gras - .16 * lev).astype(np.float32)
        if c.get("barbe"):
            B = sm(.05, .75, valeurs(b, masque_barbe(b, hd, c), P, C)); t.B = B; bc = rgb(c["cheveux"][1]); t.al = t.al * (1 - (.45 * c["barbe"][0] * B)[..., None]) + bc * (.45 * c["barbe"][0] * B)[..., None]; w = poils(P, C, B * c["barbe"][0], 26000, .006, 5); t.al = t.al * (1 - w[..., None]) + bc * w[..., None]; t.h += w * .0004; t.ru = t.ru + .15 * w
        return t.finir()
    p = corps(b, garde, "peau", peau=1., texel=1.25); p.mat = peau; L.append(p)
    ey = ref("eyes", c["yeux"]); q = ajuste(b, "proxies/eyes_low-poly.pack", "yeux", texel=1.7); q.mat = uni(image(MH + "textures/" + ey["material"]["diffuse"], "RGB", 512), None, .06); L.append(q)
    te = ref("teeth", "teeth_base"); q = ajuste(b, te["file"], "dents", texel=.5); q.mat = uni(image(MH + "textures/" + te["material"]["diffuse"], "RGB", 512) * .8, None, .3); L.append(q); return_ = L
    def carte(i, sorte, nom, coul, k=1., cont=1., R=1024, texel=1.):
        r = ref(sorte, i); a = image(MH + "textures/" + r["material"]["diffuse"], "RGBA", R).copy(); g = a[..., :3].mean(-1); al = a[..., 3]; o = al > .3; g = (g / max(1e-3, g[o].mean() if o.any() else 1)) ** cont; a[..., :3] = np.clip(rgb(coul) * np.clip(g, .15, 3.2)[..., None] * k, 0, 1); q = ajuste(b, r["file"], nom, alpha=True, texel=texel); h = etale(np.where(o, g, 0).astype(np.float32), o, 3); nx = np.zeros(g.shape + (3,), np.float32); nx[..., 0] = np.clip(-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .8, -1, 1); nx[..., 1] = np.clip(-(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .8, -1, 1); nx[..., 2] = 1; q.mat = uni(a, norm(nx) * .5 + .5, .5); return q
    if c.get("sourcil"): L.append(carte("eyebrow" + c["sourcil"][0], "eyebrows", "sourcils", c["sourcil"][1], 1., .6, 512, 1.6))
    L.append(carte("eyelashes0" + ("1" if c["sex"] == "m" else "3"), "eyelashes", "cils", "0a0807", 1., .3, 512, 1.6))
    if c.get("cheveux"):
        q = carte(c["cheveux"][0], "hair", "cheveux", c["cheveux"][1], 1., .9, 2048); ce = np.array([0, M.oeil[1] + .09, M.oeil[2] + .02]); r = norm(q.V - ce); n = normales_soudees(q.V, q.T); n = np.where((n * r).sum(1, keepdims=True) < 0, -n, n); q.N = norm(n * .35 + r * .65); L.append(q)
    if c.get("barbe") and c["barbe"][0] > .7 and barbe_volume: L += toison(b, hd, M, c)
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
def crane(b, M, nom, champ, gap, liss, peint, tris, sub=1, R=1024, ep=.006, **k):
    """Casque, cagoule ou capuche : forme de la tête gonflée et lissée."""
    p = corps(b, lambda V: (V[:, 2] > M.cou - .10) & (np.abs(V[:, 0]) < M.xe * .8), nom, **k)
    for _ in range(sub): subdivise(p)
    p.V = lisse(p.V, p.T, liss); p.V = p.V + normales_soudees(p.V, p.T) * gap; p.V = lisse(p.V, p.T, 4); d = coupe(p, champ(p.V)); d = coupe(p, d + .006, False) - .006; p.V = p.V + normales_soudees(p.V, p.T) * (ep * sm(0, .006, -d))[:, None]; p.tris = tris
    def mat(q): t = Toile(q, R); t.d = champ(t.P); peint(t); return t.finir()
    p.mat = mat; return p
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
