"""Pièces des formes 3 à 6 : or d'Odin, éclats runiques, carapace du vide, plaques de lumière. Atlas commun thor_f_*.webp.
usage : formes.py [vite] -> cuisson/f3.pkl .. f6.pkl"""
import pickle, sys, time; from tenue import *; from assemble import TMP, VITE
S = 1024 if "petit" in sys.argv else 2048
Gc, Qc = pickle.load(open(TMP + "corps.pkl", "rb")); Gp = pickle.load(open(TMP + "poils.pkl", "rb"))[0]; PT = np.concatenate([Gc["P"], Gp["P"]]); PT = PT[(PT[:, 1] > 1.86) & (PT[:, 2] > -.13)]
ax = lambda d: 2 * np.pi * np.arange(d) / d
def mixte(n, **w):
    W = np.zeros((n, len(BONES)))
    for k, x in w.items(): W[:, BI[k]] = x
    return W / W.sum(1, keepdims=True)
def fini(p, miroir_=False, double=False):
    """Version du jeu : revers et moitié droite partagent l'image de la face gauche."""
    k = len(p.T); m = np.ones(k, bool) if p.maitre is None else p.maitre; N = p.N
    if double: p.T = np.concatenate([p.T, p.T[:, ::-1] + len(p.V)]); p.UV = np.concatenate([p.UV, p.UV[:, ::-1]]); N = normales(p.V, p.T[:k]); p.V = np.concatenate([p.V, p.V - N * .003]); p.W = np.concatenate([p.W, p.W]); N = np.concatenate([N, -N]); m = np.r_[m, np.zeros(k, bool)]; p.d = None if p.d is None else np.r_[p.d, p.d]
    if miroir_: n = len(p.V); k = len(p.T); p.V = np.concatenate([p.V, p.V * [-1, 1, 1]]); p.T = np.concatenate([p.T, p.T[:, ::-1] + n]); p.UV = np.concatenate([p.UV, p.UV[:, ::-1]]); p.W = np.concatenate([p.W, p.W[:, MIROIR]]); N = None if N is None else np.concatenate([N, N * [-1, 1, 1]]); m = np.r_[m, np.zeros(k, bool)]; p.d = None if p.d is None else np.r_[p.d, p.d]
    p.N = N; p.maitre = m; return p
def coque(nom, G, ep, W, peint, texel=1., mir=True, R=1024):
    """Lame fermée : face, revers décalé de ep vers l'intérieur, tranche. G (n, m, 3), l'extérieur du côté de cross(d/dm, d/dn)."""
    n, m = G.shape[:2]; V, T, U = grille(G); k = len(V); N = normales(V, T); V2 = V - N * ep; bo = [i for i in range(m)] + [i * m + m - 1 for i in range(1, n)] + [(n - 1) * m + i for i in range(m - 2, -1, -1)] + [i * m for i in range(n - 2, 0, -1)]; uv = np.stack([np.tile(np.arange(m) / (m - 1), n), np.repeat(np.arange(n) / (n - 1), m)], 1); t = []
    for a, c in zip(bo, bo[1:] + bo[:1]): t += [(c, a, a + k), (c, a + k, c + k)]
    t = np.array(t); T2 = np.concatenate([T, T[:, ::-1] + k, t]); u2 = np.concatenate([uv, uv]); p = Piece(nom, np.concatenate([V, V2]), T2, u2[T2], np.concatenate([W, W]) if not isinstance(W, dict) else mixte(2 * k, **W), peint, None, R, texel); p.maitre = np.arange(len(T2)) < len(T); return fini(p, mir)
def reunit(nom, L, W, peint, texel=1., mir=True, R=512, premier=None):
    """Copies d'un même motif (V, T, UV) : une seule image."""
    v, t, u, w = ensemble([(a, b_, c, mixte(len(a), **(W[i] if isinstance(W, list) else W))) for i, (a, b_, c) in enumerate(L)]); p = Piece(nom, v, t, u, w, peint, None, R, texel); p.maitre = np.arange(len(t)) < (premier or len(L[0][1])); return fini(p, mir)
def dome(C, r, t0, t1, f, n, m, bord=0., pli=0.):
    """Lame d'épaulière gauche : t en degrés dans le plan de face (90 = haut, 0 = dehors), f = demi-ouverture avant-arrière."""
    G = np.empty((n, m, 3)); ph = np.radians(np.linspace(-f, f, m)); q = np.linspace(-1, 1, m)
    for i, s in enumerate(np.linspace(0, 1, n)): th = np.radians(t0 + (t1 - t0) * s - bord * s * (1 - np.abs(q) ** 1.5)); k = 1 + pli * np.exp(-((s - 1) / .22) ** 2); G[i] = np.stack([C[0] + r[0] * k * np.cos(th) * np.cos(ph), C[1] + r[1] * k * np.sin(th) * np.cos(ph), C[2] + r[2] * k * np.sin(ph)], 1)
    return G
def dehors(G, C): n = np.cross(G[1, 1] - G[0, 1], G[0, 2] - G[0, 1]); V, T, U = grille(G); a = normales(V, T); return G if (a * (V - C)).sum() > 0 else G[:, ::-1]
def plume(P, d, L, lar, n, cour=.12, haut=(0, 1, 0), k=6, pointe=.55, ep=.007):
    """Lame de plume à arête centrale : section en losange, bout en ogive."""
    d, n = norm(np.asarray(d, float)), np.asarray(n, float); n = norm(n - d * (n @ d)); s = np.linspace(0, 1, k); e = norm(np.cross(n, d)); C = np.asarray(P) + d * (s * L)[:, None] + np.asarray(haut, float) * (cour * L * s ** 2)[:, None]; w = lar * np.where(s < pointe, .62 + .38 * np.sin(np.pi / 2 * s / pointe), np.sqrt(np.clip(1 - ((s - pointe) / (1 - pointe)) ** 2, 0, 1))) / 2; w[-1] = .0012; h = ep * (1 - .7 * s); G = np.stack([C + e * w[:, None], C + n * h[:, None], C - e * w[:, None], C - n * (h * .6)[:, None]], 1); V, T, U = grille(G, (0, 0), (1, 1), True); return oriente(V, T, U)
def epine(P, d, L, r, cour=(0, .3, -.1), k=6, n=5, g=0):
    s = np.linspace(0, 1, k); C = np.asarray(P) + norm(np.asarray(d, float)) * (s * L)[:, None] + np.asarray(cour, float) * (L * s ** 2)[:, None]; q = np.random.default_rng(g).uniform(-.25, .25, n); V, T, U = tube(C, r * (1 - s) ** .85 + .0009 + r * .35 * np.exp(-(s / .10) ** 2), n, prof=lambda a, i: 1 + q[int(a / (2 * np.pi) * n + .5) % n] * (1 - i / k)); return oriente(V, T, U)
# --- Tête ------------------------------------------------------------------------------------------------------------------------------
def rayon(y, a, marge=.01):
    """Contour convexe de la tête coiffée, à la hauteur y, dans la direction a (0 = devant)."""
    q = PT[np.abs(PT[:, 1] - y) < .022][:, [0, 2]] - [0, .04]; A = ax(48); D = np.stack([np.sin(A), np.cos(A)], 1); s = (q @ D.T).max(0) + marge; r = np.array([(s[(k := D @ D[i]) > .05] / k[k > .05]).min() for i in range(48)]); r = np.maximum(r, r[-np.arange(48) % 48]); r = np.convolve(np.r_[r[-3:], r, r[:3]], np.ones(5) / 5, "same")[3:-3]; return np.interp(np.asarray(a) % (2 * np.pi), np.r_[A, 2 * np.pi], np.r_[r, r[0]])
def sur_tete(y, a, marge=.01): r = rayon(y, a, marge); return np.stack([np.sin(a) * r, np.broadcast_to(y, np.shape(a)), .04 + np.cos(a) * r], -1)
def bandeau(prof, y0, n=40, marge=.008, pointe=0., arr=.025):
    a = ax(n); G = np.empty((len(prof), n, 3)); r = rayon(y0, a, marge) * .5 + rayon(y0 + .03, a, marge) * .5
    for i, (dy, dr, kp) in enumerate(prof): y = y0 + dy + kp * pointe * np.exp(-(((a + np.pi) % (2 * np.pi) - np.pi) / .33) ** 2) + arr * (1 - np.cos(a)) / 2; G[i] = np.stack([np.sin(a) * (r + dr), y, .04 + np.cos(a) * (r + dr)], 1)
    return oriente(*grille(np.concatenate([G, G[:1]]), (0, 0), (1, 1), True))
def ellipse(t, u, r=(.142, .140, .176), C=(0, 1.992, .036)): return np.stack([C[0] + r[0] * np.sin(u), C[1] + r[1] * np.cos(u) * np.sin(t), C[2] + r[2] * np.cos(u) * np.cos(t)], -1)
# --- Matières ---------------------------------------------------------------------------------------------------------------------------
def orne(t, coul="b98a3c", ru=.30):
    g = triplan(photo("metal"), t.P, t.N, .13); b2 = fbm(t.P, 26., 3, 15); b1 = bruit(t.P, 70., 4); t.pose(1., rgb(coul)[None, None] * (.62 + .5 * b2 + .22 * (g - 1))[..., None], ru + .30 * (b2 - .5) + .08 * (b1 - .5), 1., (b1 - .5) * .0007)
def bord_uv(t, l=.07, ech=(1., 1.)): u, v = t.uv[..., 0], t.uv[..., 1]; return np.minimum(np.minimum(u, 1 - u) * ech[0], np.minimum(v, 1 - v) * ech[1])
def patine(t, f=.35): t.cavites(.0035, .65); t.salir(f, "1a120a")
def p_lame(im="tresse", rep=2., mot=None, la=.40, ha=.10):
    def f(t):
        orne(t); u, v = t.uv[..., 0], t.uv[..., 1]; e = bord_uv(t, ech=(la, ha)); t.h += .0026 * sm(.0105, .0085, e); t.rainure(e - .0115, .0012, .0018); w = (v * ha - .016) / (ha - .034); m = (w > 0) * (w < 1) * sm(.014, .017, e)
        if im: Hm, Km, Em = motif(im); grave(t, m, bande(Hm, u * rep, w), bande(Km, u * rep, w), bande(Em, u * rep, w), .0026, .62)
        if mot: runes_sur(t, u * la, v * ha - ha * .5 + .016, mot, .032, .0034, .0018)
        t.usure(e - .002, .0045, "f0cf86", .85); patine(t)
    return f
def p_plume(coul="b98a3c", clair="f0cf86", lueur=.55):
    def f(t):
        orne(t, coul); u, v = t.uv[..., 0], t.uv[..., 1]; x = np.abs((u * 2) % 1 - .5) * 2; b = np.abs(np.sin((v * 13 + (1 - x) * -2.2) * np.pi)); t.h += .0013 * b * sm(.03, .16, 1 - x) * sm(.02, .14, x); t.al *= (.62 + .38 * b * sm(0, .15, x) + .2 * sm(.12, .02, 1 - x))[..., None]; t.rainure((1 - x - .16) * .02, .0009, .0014, .6); t.usure((x - .02) * .02, .003, clair, .8); t.usure((1 - x) * .02, .0025, clair, .9); k = sm(.10, .03, np.abs(1 - x - .16)) * sm(.02, .12, v) * sm(1, .7, v); t.ma[..., 0] = np.maximum(t.ma[..., 0], k * lueur); t.al *= (.55 + .45 * sm(0, .22, v))[..., None]; patine(t, .25)
    return f
def valknut(t, x, y, R, tr=.0042):
    """Trois triangles entrelacés, gravés et lumineux."""
    d = np.full(x.shape, 9., np.float32)
    for k in range(3): c = np.array([np.sin(k * 2.0944), np.cos(k * 2.0944)]) * R * .42; q = [c + R * .62 * np.array([np.sin(a), np.cos(a)]) for a in (0, 2.0944, 4.1888)]; d = np.minimum(d, mo.dist_segs(x, y, [(*q[i], *q[(i + 1) % 3]) for i in range(3)]))
    k = sm(tr, tr * .45, d); t.h -= k * .0022; t.al *= (1 - .6 * k)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], k); return d
def p_medaille(r0):
    def f(t):
        u, v = t.uv[..., 0] - .5, t.uv[..., 1] - .5; r = np.hypot(u, v) / .49; orne(t, "a87c34"); valknut(t, u / .49 * r0, v / .49 * r0, r0 * .62, r0 * .05); S_, Lr = mo.segments_runes(mo.FUTHARK, 1., .45); Lr += .45; an = np.arctan2(u, v) / (2 * np.pi) % 1; d = mo.dist_segs(an * Lr, (r - .76) / .13, S_) * .13 * r0; k = sm(r0 * .026, r0 * .012, d) * (r > .73); t.h -= k * .0016; t.al *= (1 - .6 * k)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], k); [t.rainure((r - q) * r0, .0010, .0014) for q in (.72, .92)]; t.usure((r - .97) * r0, .004, "f0cf86", .9); patine(t, .2)
    return f
# --- Forme 3 : l'or d'Odin -----------------------------------------------------------------------------------------------------------------
CE = np.array([.268, 1.655, .012]); EP = dict(clavicle_l=.45, spine_03=.15, upperarm_l=.40)
def f3():
    L = []; r = np.array([.182, .182, .222])
    for i, (a, c, f, k, w, h) in enumerate(((112, 48, 66, 1.05, EP, .20), (56, 18, 62, 1.0, dict(clavicle_l=.2, upperarm_l=.8), .12), (26, -10, 56, .955, dict(upperarm_l=1), .12))): L.append(coque("ep%d" % i, dehors(dome(CE, r * k, a, c, f, 4, 9, 9, .035), CE), .008, w, p_lame(*(("dragons", 1.) if 0 else ("double", 3.) if i else ("tresse", 2.)), la=.42, ha=h)))
    # ailes d'épaule : rémiges puis couvertures
    A = []; n = np.array([.35, -.10, 1.])
    for i in range(7): s = i / 6; A.append(plume(CE + [.02 + .11 * s, .176 - .05 * s, -.075 - .02 * s], (.12 + .95 * s, 1 - .52 * s, -.42 - .12 * s), .40 - .19 * s ** 1.3, .058, n, .10, (.0, .35, -.6), 6))
    for i in range(6): s = (i + .4) / 6; A.append(plume(CE + [.03 + .105 * s, .178 - .05 * s, -.060 - .02 * s], (.12 + .95 * s, 1 - .52 * s, -.36 - .12 * s), .22 - .08 * s, .050, n, .08, (.0, .35, -.6), 4))
    L.append(reunit("ailes_ep", A, dict(clavicle_l=.62, spine_03=.18, upperarm_l=.20), p_plume(), .95)); v, T, U = disque(CE + [.055, .150, .115], (.35, .62, .72), .036, [(1., -.012), (1., .004), (.90, .009), (.72, .008), (0, .012)], 22); L.append(reunit("agrafe", [(v, T, U)], EP, p_medaille(.036), 1.3))
    # plastron ailé
    def aile(P): x, y = X_(P[..., 0]), P[..., 1]; hau = 1.548 + .62 * np.maximum(x - .02, 0) + .012 * np.cos(x * 60); s = (x * 26) % 1; ba = 1.452 + .62 * np.maximum(x - .02, 0) + .55 * np.maximum(x - .12, 0) - .013 * np.sin(np.pi * s) ** .7; return dmax(ba - y, y - hau, .006 - M.avant(P), x - .218, .160 - d_bras(P))
    def p_aile(t):
        x, y = X_(t.P[..., 0]), t.P[..., 1]; orne(t); s = (x * 26) % 1; e = np.minimum(s, 1 - s) / 26; ba = 1.452 + .62 * np.maximum(x - .02, 0) + .55 * np.maximum(x - .12, 0); v = (y - ba) / .10; z = v < .62; t.rainure(np.where(z, e, 1.), .0014, .0030, .8); q = np.abs(s - .5) * 2; t.h += np.where(z, .0010 * np.abs(np.sin((v * 7 - q * 1.2) * np.pi)) + .0016 * (1 - q), 0); lig = np.floor(v * 7); s2 = (x * 40 + .5 * lig) % 1; w = (v * 7) % 1; ec = np.hypot((s2 - .5) * 1.1, w * .8) ; t.h += np.where(z, 0, .0022 * sm(.62, .50, ec)); t.al *= np.where(z, 1, .6 + .4 * sm(.62, .5, ec))[..., None]; t.rainure((v - .62) * .1, .0014, .0020); t.usure(t.d + .002, .004, "f0cf86", .9); k = np.exp(-(e / .0016) ** 2) * z; t.ma[..., 0] = np.maximum(t.ma[..., 0], k * .8); patine(t)
    p = plaque(b, "poitrail", aile, .013, .005, sub=3, V=Vp, lissage=8, pose=.020, peint=p_aile, R=2048, texel=1.1); p.bas = fini(allege(p, 460)); L.append(p)
    q = Gc["P"][(X_(Gc["P"][:, 0]) < .03) & (X_(Gc["P"][:, 1] - 1.505) < .03)]; v, T, U = disque((0, 1.505, q[:, 2].max() + .012), (0, .10, 1), .052, [(1., -.012), (1., .008), (.92, .014), (.72, .013), (0, .020)], 28); L.append(reunit("medaille", [(v, T, U)], dict(spine_03=1), p_medaille(.052), 1.4, False))
    # heaume ouvert : bandeau, arceaux, nasal, garde-joues, ailes
    def p_band(t): orne(t); u, v = t.uv[..., 0], t.uv[..., 1]; runes_sur(t, u * .92, (v - .30) / .24 * .034 - .006, mo.FUTHARK, .022, .0026, .0014, m=(v > .27) * (v < .57)); [t.rainure((v - q) * .15, .0011, .0014) for q in (.27, .57)]; patine(t, .25)
    L.append(reunit("bandeau", [bandeau([(-.004, .0, 0), (-.004, .009, 0), (.004, .012, .1), (.032, .012, .8), (.040, .009, 1), (.040, .001, 1)], 2.012, 40, .007, .030)], dict(head=1), p_band, 1.2, False, 1024))
    def arc(P0, P1, la): G = np.empty((9, 3, 3)); return G
    t_ = np.radians(np.linspace(20, 163, 11)); G = np.stack([ellipse(t_, np.full(11, q)) * 1. + norm(ellipse(t_, np.zeros(11)) - [0, 1.992, .036]) * (.004 if q == 0 else 0) for q in (-.13, 0, .13)], 1); L.append(coque("cimier", dehors(G, np.array([0, 1.95, .04])), .006, dict(head=1), p_lame("tresse", 1., None, .04, .42) if 0 else p_lame(None, 1, None, .038, .40), 1.1, False, 512))
    u_ = np.radians(np.linspace(8, 72, 6)); G = np.stack([ellipse(np.full(6, np.radians(90 + q)), u_) for q in (-7, 0, 7)], 1); L.append(coque("arceau", dehors(G, np.array([0, 1.95, .04])), .006, dict(head=1), p_lame(None, 1, None, .036, .18), 1.1, True, 512))
    y = np.linspace(2.022, 1.950, 5); z = np.array([sur_tete(q, 0., .010)[2] for q in y]); la = np.array([.020, .013, .012, .015, .006]); G = np.stack([np.stack([la * k, y, z + (.006 if k == 0 else 0)], 1) for k in (-1, 0, 1)], 1); L.append(coque("nasal", dehors(G, np.array([0, 1.98, 0])), .005, dict(head=1), p_lame(None, 1, None, .03, .07), 1.2, False, 512))
    y = np.linspace(2.020, 1.895, 6); a0 = np.radians([48, 47, 44, 40, 37, 36]); a1 = np.radians([84, 78, 70, 62, 54, 44]); G = np.stack([sur_tete(yy, np.linspace(p_, q_, 4), .012) for yy, p_, q_ in zip(y, a0, a1)]); L.append(coque("joue", dehors(G, np.array([0, 1.95, .04])), .005, dict(head=1), p_lame("tresse", .5, None, .07, .13), 1.2, True, 512))
    A = []; n = np.array([1., .10, .22]); B0 = sur_tete(2.035, np.radians(80), .018)
    for i in range(6): s = i / 5; A.append(plume(B0 + [.002 - .002 * i, .022 - .030 * s, -.004 - .018 * s], (.30 + .06 * s, 1 - .78 * s, -.42 - .75 * s), .235 - .085 * s, .040, n, .14, (-.10, .5, -.7), 5, ep=.005))
    for i in range(4): s = (i + .5) / 4; A.append(plume(B0 + [.008, .018 - .028 * s, .002 - .015 * s], (.32, 1 - .75 * s, -.38 - .7 * s), .115 - .03 * s, .034, n, .10, (-.10, .5, -.7), 4, ep=.005))
    L.append(reunit("ailes_tete", A, dict(head=1), p_plume(), .9)); v, T, U = disque(B0 + [.006, .002, .004], (1, .1, .25), .030, [(1., -.012), (1., .005), (.90, .010), (0, .013)], 20); L.append(reunit("rosace", [(v, T, U)], dict(head=1), p_medaille(.030), 1.2))
    # ailerons d'avant-bras
    a, d = H["lowerarm_l"], norm(H["hand_l"] - H["lowerarm_l"]); e = np.array([1., 0, 0]) - d * d[0]; e = norm(e); g = norm(np.cross(d, e)); A = [plume(a + d * (.20 - .045 * i) + e * (.066 + .003 * i), -d * .9 + e * (.42 + .10 * i), .165 - .018 * i, .040, g, .05, e, 5) for i in range(4)]; L.append(reunit("ailes_bras", A, dict(lowerarm_l=.5, lowerarm_twist_l=.5), p_plume(), .8)); return L
# --- Forme 4 : éclats de pierre runique -----------------------------------------------------------------------------------------------------
def eclat(g, L=1.):
    """Dalle éclatée : contour irrégulier, deux étages de biseaux, facettes franches. Taille unité."""
    r = np.random.default_rng(g); n = 8; a = ax(n) + r.uniform(-.24, .24, n); R = r.uniform(.72, 1.05, n); C = np.stack([np.sin(a) * R * .46, np.cos(a) * R * (1. + .25 * (np.cos(a) > .7))], 1); V = []
    for k, z in ((.60, .150), (.86, .095), (1., .0), (.84, -.10), (.55, -.155)): V.append(np.c_[C * k * (1 + r.uniform(-.06, .06, (n, 1))), z + r.uniform(-.022, .022, n) * (abs(z) > 0) + .03 * C[:, 0]])
    V = np.concatenate(V + [[[0, 0, .162]], [[0, 0, -.165]]]); T = []
    for i in range(4):
        for j in range(n): p, q = i * n + j, i * n + (j + 1) % n; T += [(p, p + n, q), (q, p + n, q + n)]
    for j in range(n): T += [(40, j, (j + 1) % n), (41, 32 + (j + 1) % n, 32 + j)]
    T = np.array(T); U = np.stack([V[:, 0] * .92 + .25 * 2 - .0, V[:, 1] * .38 + .5], 1)[T]; av = np.zeros(len(T), bool); av[:4 * n] = 1; av[8 * n::2] = 1; U[..., 0] = np.where(av[:, None], .5 * U[..., 0], .5 + .5 * U[..., 0]); V, T, U = oriente(V, T, U); F = V[T].reshape(-1, 3); return F, np.arange(len(F)).reshape(-1, 3), U
def f4():
    L = []; r = np.random.default_rng(11); mots = [mo.FUTHARK[i] for i in (2, 7, 16, 3, 13)]; pos = []
    for i in range(7): a = np.radians(-72 + 24 * i); pos.append((np.array([np.sin(a) * .56, 1.72 + np.cos(a) * .50, -.17 - .05 * np.cos(a)]), .085 + .035 * np.cos(a), dict(spine_03=1), np.array([np.sin(a) * .5, np.cos(a), -.1])))
    for s in (1, -1):
        c = "l" if s > 0 else "r"
        for k, (x, y, z, h) in enumerate(((.47, 1.80, .13, .055), (.50, 1.66, -.12, .062), (.43, 1.90, -.02, .040))): pos.append((np.array([s * x, y, z]), h, {"clavicle_" + c: .5, "upperarm_" + c: .5}, np.array([s * .3, 1, 0.])))
        a, d = H["lowerarm_" + c], H["hand_" + c] - H["lowerarm_" + c]; u = norm(d); e = norm(np.array([s, 0, 0.]) - u * u[0] * s); g = np.cross(u, e)
        for k in range(4): q = k * 1.35 + .3 - 1.8; pos.append((a + d * (.22 + .17 * k) + (e * np.cos(q) + g * np.sin(q) * s) * .150, .046 - .004 * k, {"lowerarm_" + c: 1.}, u + e * .25))
        for k, (an, y, h) in enumerate(((38, 1.13, .060), (88, 1.06, .072), (140, 1.15, .055))): a_ = np.radians(an); pos.append((np.array([s * np.sin(a_) * .38, y, np.cos(a_) * .36]), h, dict(pelvis=1.), np.array([s * .12, 1, 0.])))
        for k, (dx, y, z, h) in enumerate(((.16, .50, .04, .050), (.13, .33, -.12, .040))): pos.append((np.array([s * (.20 + dx), y, z]), h, {"calf_" + c: 1.}, np.array([s * .1, 1, 0.])))
    for v in range(4):
        A, W = [], []
        for i, (P, h, w, ha) in enumerate(pos):
            if i % 4 != v: continue
            V, T, U = eclat(v); av = norm(P - [0, P[1], .0] + [0, .05, 0]); ha = norm(ha + r.uniform(-.18, .18, 3)); av = norm(av - ha * (av @ ha)); R = np.stack([np.cross(ha, av), ha, av], 1); A.append(((V * h) @ R.T + P, T, U)); W.append(w)
        def peint(t, v=v):
            P = t.P; ro = triplan(photo("roche"), P, t.N, .16); b2 = fbm(P, 30., 4, 3); c = rgb("3d4147") * (.55 + .7 * b2 + .5 * (ro - 1))[..., None]; t.pose(1., c, .72 + .2 * (b2 - .5), .05, (b2 - .5) * .003 + (ro - 1) * .0012); u, w = t.uv[..., 0] % .5 * 2, t.uv[..., 1]; X, Y = (u - .5) / .92, (w - .5) / .38; S_, Lr = mo.segments_runes([mots[v]], 1.05, .2); d = mo.dist_segs(X * 1. + mo.larg(mots[v]) * .52, Y + .52, S_); k = sm(.075, .036, d); t.h -= k * .0035; t.al *= (1 - .7 * k)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], k); t.al += (np.exp(-(d / .16) ** 2) * .035)[..., None] * rgb("6fb4ff"); f = np.exp(-(((fbm(P, 16., 3, 21 + v) - .5) / .011) ** 2)); t.h -= f * .002; t.al *= (1 - .5 * f)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], f * .55 * sm(.45, .6, fbm(P, 12., 2, 5))); t.cavites(.004, .5)
        q = reunit("eclat%d" % v, A, W, peint, 1.2, False, 512); q.N = np.repeat(norm(np.cross(q.V[q.T[:, 1]] - q.V[q.T[:, 0]], q.V[q.T[:, 2]] - q.V[q.T[:, 0]])), 3, 0); L.append(q)
    return L
# --- Forme 5 : la carapace du vide ------------------------------------------------------------------------------------------------------------
def chitine(t, br=1.):
    P = t.P; a = fbm(P * np.array([1, .55, 1], np.float32), 18., 4, 5); c = crete(P, 21., 4, 8); b2 = fbm(P, 60., 3, 6); t.pose(1., rgb("0c0a10") * (.55 + 1.1 * a)[..., None], .34 + .32 * (b2 - .3), .35, br * (.0052 * sm(.35, .95, c) + .0016 * (b2 - .5))); k = sm(.78, .95, c); t.pose(k * .55, "3a3244", .22, .5); v = np.exp(-(((fbm(P, 13., 3, 40) - .5) / .010) ** 2)); t.h -= v * .0022; t.al *= (1 - .6 * v)[..., None]; t.ma[..., 0] = np.maximum(t.ma[..., 0], v * .8 * sm(.42, .58, fbm(P, 9., 2, 41))); t.cavites(.004, .6)
def f5():
    L = []; r = np.array([.188, .186, .226]); g = np.random.default_rng(8)
    def ronge(G, k, s=.010):
        n, m = G.shape[:2]; N = normales(*grille(G)[:2]).reshape(n, m, 3); return G + N * (s * (np.stack([[math.sin(i * 1.9 + j * 1.3 + k), 0, 0][0] for i in range(n) for j in range(m)]).reshape(n, m, 1)))
    for i, (a, c, f, k, w) in enumerate(((114, 50, 68, 1.06, EP), (60, 20, 62, 1.0, dict(clavicle_l=.2, upperarm_l=.8)), (30, -16, 54, .95, dict(upperarm_l=1)))): L.append(coque("cara%d" % i, ronge(dehors(dome(CE, r * k, a, c, f, 4, 9, 20, .06), CE), i), .010, w, chitine, .9))
    A, W = [], []; q = lambda th, ph, k=1.05: CE + r * k * np.array([np.cos(np.radians(th)) * np.cos(np.radians(ph)), np.sin(np.radians(th)) * np.cos(np.radians(ph)), np.sin(np.radians(ph))])
    for th, ph, lo, ra in ((92, -8, .30, .034), (66, 14, .23, .030), (70, -34, .26, .032), (40, 0, .17, .025), (98, 32, .13, .020), (46, 34, .12, .019), (104, -44, .19, .024)): P = q(th, ph, .98); d = norm(P - CE + [0, .02, -.02]); A.append(epine(P, d, lo, ra, (.0, .32, -.16))); W.append(EP if th > 60 else dict(clavicle_l=.2, upperarm_l=.8))
    a, d = H["lowerarm_l"], H["hand_l"] - H["lowerarm_l"]; u = norm(d); e = norm(np.array([1., 0, 0]) - u * u[0]); g_ = np.cross(u, e)
    for k in range(5): t = .74 - .17 * k; c = math.sin(k * 2.2) * .35; P = a + d * t + (e * math.cos(c) + g_ * math.sin(c)) * (.062 + .010 * (1 - t)); A.append(epine(P, e * math.cos(c) + g_ * math.sin(c) - u * .75, .085 + .022 * k, .017 + .002 * k, tuple(-u * .3))); W.append(dict(lowerarm_l=1 - .6 * t, lowerarm_twist_l=.6 * t))
    for y, x, lo, ra in ((1.70, .10, .24, .028), (1.60, .135, .20, .026), (1.49, .12, .15, .022), (1.38, .09, .11, .018)): A.append(epine((x, y, -.200 + .035 * (1.7 - y) / .3 * 1.), (.42, .35, -1), lo, ra, (.0, .42, .05))); W.append(dict(spine_03=.8 if y > 1.45 else .4, spine_02=.2 if y > 1.45 else .6))
    def p_ep(t): chitine(t, .8); v = t.uv[..., 1]; t.h += .0012 * np.sin(v * 70 + 5 * fbm(t.P, 20., 2, 3)) * sm(.9, .2, v); t.pose(sm(.55, .98, v) * .8, "4b4058", .20, .6)
    L.append(reunit("epines", A, W, p_ep, .75))
    def av(P): t, ph, _ = M.bras(P); return np.where(t < -5, .2, dmax(1.16 + .05 * np.sin(ph * 5) - t, t - 1.84 - .05 * np.sin(ph * 4 + 1), (1.95 + .25 * np.sin(t * 22) - X_(ph)) * -.12) * M.LA[1])
    p = plaque(b, "avant", lambda P: av(P), .012, .005, sub=2, lissage=8, zone=lambda V: V[:, 0] > 0, bosse=lambda V: .010 * sm(1.4, 1.16, tbras(V)), pose=.021, peint=chitine, R=1024, texel=.9); p.bas = fini(allege(p, 230), True); L.append(p)
    def dos(P): x, y = X_(P[..., 0]), P[..., 1]; return dmax(1.30 + .4 * x - y, y - 1.60 + .5 * x, x - .175 - .018 * np.sin(y * 48), M.avant(P) + .040)
    p = plaque(b, "dos", dos, .016, .006, sub=2, V=Vp, lissage=8, pose=.020, bosse=lambda V: .018 * np.exp(-(V[:, 0] / .028) ** 2) * (.6 + .4 * np.sin(V[:, 1] * 95)), peint=chitine, R=1024, texel=.8); p.bas = fini(allege(p, 340)); L.append(p); return L
# --- Forme 6 : l'origine --------------------------------------------------------------------------------------------------------------------------
def lumiere(t, e, l=.006, bandes=True):
    """Porcelaine d'or pâle ; liserés et veines de lumière. e : distance au bord en mètres."""
    b2 = fbm(t.P, 14., 4, 3); t.pose(1., rgb("a08f6c") * (.62 + .5 * b2)[..., None], .30 + .2 * (b2 - .5), .85, 0.); k = np.exp(-((e - l * 1.7) / (l * .42)) ** 2); t.h -= k * .0014; t.pose(sm(l * 1.1, l * .8, e), "e0b050", .22, 1.); t.ma[..., 0] = np.maximum(t.ma[..., 0], k)
    if bandes: v = np.exp(-(((fbm(t.P, 7.5, 3, 60) - .5) / .009) ** 2)); t.h -= v * .0010; t.pose(v * .7, "6b4a1c", .25, 1.); t.ma[..., 0] = np.maximum(t.ma[..., 0], v * .85)
    t.ao = np.ones_like(t.ao)
def f6():
    L = []; r = np.array([.200, .200, .236]); pl = lambda la, ha: (lambda t: lumiere(t, bord_uv(t, ech=(la, ha))))
    for i, (a, c, f, k, w) in enumerate(((104, 62, 58, 1.08, EP), (56, 26, 54, 1.04, dict(clavicle_l=.2, upperarm_l=.8)), (20, -8, 46, .98, dict(upperarm_l=1)))): L.append(coque("lum%d" % i, dehors(dome(CE, r * k, a, c, f, 4, 9, 14, .03), CE), .005, w, pl(.42, .13), .8))
    def p_l(t): lumiere(t, -t.d, .0055)
    def poi(P): x, y = X_(P[..., 0]), P[..., 1]; return dmax(.012 - x, 1.47 + .55 * x - y, y - 1.585 - .55 * x, x - .205, .006 - M.avant(P), .165 - d_bras(P))
    def ster(P): x, y = X_(P[..., 0]), P[..., 1]; return dmax(x - .040 * np.clip((y - 1.285) / .06, 0, 1) - .0, 1.285 - y, y - 1.445 + .9 * x, .006 - M.avant(P))
    def bra(P): t, ph, _ = M.bras(P); return np.where(t < -5, .2, dmax((1.20 + .10 * X_(ph) - t) * M.LA[1], (t - 1.86 + .06 * X_(ph)) * M.LA[1], (X_(ph) - 1.25) * .06))
    def tib(P): t, ph, _ = M.jambe(P); w = X_(np.arctan2(X_(P[..., 0]) - H["calf_l"][0] - .02, P[..., 2] - .03)); return np.where(t < -5, .2, dmax((1.12 + .10 * w - t) * M.LJ[1], (t - 1.74 + .10 * w) * M.LJ[1], (w - 1.0) * .07, .02 - P[..., 2]))
    for nom, c, po, ep, n, mir, Vb, lis in (("poi", poi, .034, .006, 120, True, Vp, 8), ("ster", ster, .024, .006, 90, False, Vp, 8), ("bra", bra, .034, .006, 110, True, None, 10), ("tib", tib, .034, .006, 100, True, None, 14)):
        p = plaque(b, nom, c, ep, .004, sub=2, V=Vb, lissage=lis, zone=(lambda V: V[:, 0] > 0) if mir else None, pose=po, peint=p_l, R=1024, texel=.8); p.bas = fini(allege(p, n), mir, True); L.append(p)
    # couronne fine et auréole
    v = [bandeau([(.0, .0, 0), (.0, .006, 0), (.009, .007, .6), (.013, .003, 1)], 2.030, 36, .009, .016)]; a = np.arange(-4, 5) * .42; h = [.062, .076, .092, .112, .150, .112, .092, .076, .062]
    def p_c(t): lumiere(t, t.uv[..., 1] * 0 + .03, .006, False); t.pose(1., "e8c67a", .2, 1.); t.ma[..., 0] = np.maximum(t.ma[..., 0], .75)
    L.append(reunit("couronne", v, dict(head=1), p_c, .5, False)); A = []
    for x, hh in zip(a, h): B = sur_tete(2.045, np.array(x), .012); B[1] += .025 * (1 - np.cos(x)) / 2 + .016 * np.exp(-(x / .33) ** 2); A.append(plume(B, (np.sin(x) * .16, 1, np.cos(x) * .10), hh, .017, (np.sin(x), 0, np.cos(x)), .0, k=4, pointe=.34, ep=.004))
    C = np.array([0, 2.03, -.215]); Z = np.array([0, .10, 1.])
    for i in range(18): f = i / 18 * 2 * np.pi; o = np.array([np.sin(f), np.cos(f), -.10 * np.cos(f)]); A.append(plume(C + o * .262, o, .150 if i % 3 == 0 else .070, .020 if i % 3 == 0 else .014, Z, 0, k=4, pointe=.34, ep=.004))
    L.append(reunit("rayons", A, dict(head=1), p_c, .6, False)); v = [anneau(C, .245, .0042, 36, 4, Z), anneau(C, .215, .0022, 36, 3, Z)]; L.append(reunit("aureole", v, dict(head=1), p_c, .4, False, premier=99999)); return L
if __name__ == "__main__":
    t0 = time.time(); F = [f3(), f4(), f5(), f6()]; Q, fo = [], []
    for i, L in enumerate(F):
        for p in L:
            if VITE: p.R //= 2
            t = Toile(p); p.peint(t); mat = t.finir(); q = getattr(p, "bas", None) or p; q.mat = mat; Q.append(q); fo.append(i)
        print("f%d peinte %.0f s" % (i + 3, time.time() - t0), {q.nom: len(q.T) for q, f in zip(Q, fo) if f == i}, sum(len(q.T) for q, f in zip(Q, fo) if f == i), flush=True)
    O = planche_uv(Q, S); fo = np.array(fo); dec = np.array([[20. * (i + 1), 0, 0] for i in range(4)])
    for q, i in zip(Q, fo): q.V = q.V + dec[i]
    sc = scene([(q.V, q.T) for q in Q] + [(Gc["P"] + dec[i], Gc["T"]) for i in (0, 2)]); G = cuire(Q, O, S, sc, .25, 8 if VITE else 40, .25); G["P"] = G["P"] - dec[fo[G["Q"]]]; O["ma"][..., 1] = fissures(G, Q, S, O["k"]); ecrit(O, TMP + "thor_f", S)
    for i in range(4): z = fo[G["Q"]][G["T"][:, 0]] == i; u, inv = np.unique(G["T"][z], return_inverse=True); g = {k: G[k][u] for k in "PNUWG"}; g["T"] = inv.reshape(-1, 3); pickle.dump((g, None), open(TMP + "f%d.pkl" % (i + 3), "wb")); print("f%d : %d triangles, %d sommets" % (i + 3, len(g["T"]), len(u)))
    print("%.0f s" % (time.time() - t0))
