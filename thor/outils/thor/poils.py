"""Cheveux, barbe, sourcils et fourrures de Thor : mèches peintes poil par poil, posées en cartes et en tresses pleines."""
import cv2; from tenue import *; from scipy.spatial import cKDTree
LX, LY = 2048, 1024
def peindre(chemin, G=7):
    """Planche des mèches : 8 bandes ; racine en haut (v = 1), pointe en bas."""
    r = np.random.default_rng(G); E = 2; w = LX // 8 * E; col = np.zeros((LY * E, LX * E, 3), np.float32); ha = np.zeros((LY * E, LX * E), np.float32); al = np.zeros((LY * E, LX * E), np.uint8)
    h2 = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
    def bande(x0, y0, l, H_, n, pal, dens=1., onde=.05, ep=(1, 3), court=.62, pointe=.12, plein=False, marge=.10, effile=1.4):
        X0, Y0, L_, HH = x0 * E, y0 * E, l * E, H_ * E; o = np.sort(r.random(n)); ph = r.random(3) * 6.28; t = np.linspace(0, 1, 40)
        for k in range(n):
            z = o[k]; a = r.uniform(marge, 1 - marge) if plein else np.clip(r.normal(.5, .19), marge, 1 - marge); fin = 1. if plein else r.uniform(court, 1.) * (1 - .30 * abs(a - .5) * 2 * effile * .5); c = a + (0 if plein else (.5 - a) * pointe * t ** 2 * 3); x = c + onde * .5 * np.sin(t * 7 + ph[0]) * t + onde * r.normal(0, .5) * np.sin(t * r.uniform(5, 14) + r.random() * 6.28) * (.3 + t)
            de = 0 if plein else r.random() ** 1.6 * .10; y = de + t * (fin - de); c0 = pal[r.integers(len(pal))]; c0 = h2(c0) * (r.uniform(.90, 1.08) if plein else r.uniform(.84, 1.14)) * ((.74 + .26 * z) if plein else (.62 + .42 * z)); e = r.integers(ep[0], ep[1] + 1); P = np.stack([X0 + x * L_, Y0 + .002 * HH + y * HH * .985], 1)
            for i in range(0, 39, 3):
                q = P[i:i + 4]; f = i / 39; m = np.round(q * 16).astype(np.int32).reshape(-1, 1, 2); g = max(1, int(round(e * (1 if plein else (1 - .75 * f ** 3))))); cc = c0 * (.60 + .40 * min(1, f * 5)) * (1 + .22 * f); cv2.polylines(col, [m], False, cc.tolist(), g + 1, cv2.LINE_8, 4); cv2.polylines(ha, [m], False, float(.25 + .75 * z), g, cv2.LINE_8, 4); cv2.polylines(al, [m], False, 255, g, cv2.LINE_8, 4)
        if plein: al[Y0:Y0 + HH, X0:X0 + L_] = 255
    roux = ["6b3018", "7c3c1e", "8f4a26", "59260f", "a35f34", "743518", "854322"]; gris = roux + ["8d7a6a"]; loup = ["5c5247", "6d6356", "433b32", "7d7365", "50473d", "8b8172", "332d26"]
    B = LX // 8
    for i in (0, 1, 2): bande(i * B, 0, B, LY, 560, roux if i < 2 else gris, onde=.05 + .02 * i)
    bande(3 * B, 0, B, LY, 540, gris, onde=.10, court=.55)
    col[:, 4 * B * E:5 * B * E] = h2("4a1c0a"); bande(4 * B, 0, B, LY, 640, roux, onde=.03, plein=True, marge=.0)
    bande(5 * B, 0, B, 512, 260, ["55260f", "652d14", "46200e", "6a3418"], onde=.05, court=.45, ep=(2, 3)); bande(5 * B, 512, B, 512, 340, gris, onde=.08, court=.5, ep=(2, 3))
    for i in range(4): bande((6 + i % 2) * B, 512 * (i // 2), B, 512, 560, loup, onde=.07, court=.45, ep=(1, 3), effile=1.9)
    # fond : la couleur se prolonge sous les vides (pas de liseré)
    f = lambda a: cv2.resize(a, (LX, LY), interpolation=cv2.INTER_AREA); A = f((al > 0).astype(np.float32)); C = f(col * (al > 0)[..., None]) / np.maximum(A, 1e-3)[..., None]; Hh = f(ha * (al > 0)) / np.maximum(A, 1e-3); k = A > .3; C = etale(np.where(k[..., None], C, 0), k, 14)
    for i in range(8): s = C[:, i * B:(i + 1) * B]; q = k[:, i * B:(i + 1) * B]; z = s.sum(-1) == 0; s[z] = s[q].mean(0)
    A = np.clip(A * 1.35, 0, 1); s = cv2.GaussianBlur(Hh, (0, 0), 1.1); gx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * 1.7 * (A > .3); gy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * .5 * (A > .3); N = norm(np.stack([-gx, gy, np.ones_like(gx)], -1)); big = cv2.GaussianBlur(Hh * k, (0, 0), 9) / np.maximum(cv2.GaussianBlur(k.astype(np.float32), (0, 0), 9), .05); C = C * np.clip(.80 + .9 * (Hh - big), .45, 1.25)[..., None]
    im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)); im(np.concatenate([C, A[..., None]], -1)).save(chemin + "_col.webp", quality=92, method=6, exact=True); im(N * .5 + .5).save(chemin + "_nor.webp", quality=93, method=6)
BANDES = dict(long=[(0, 0, 1), (1, 0, 1), (2, 0, 1)], barbe=[(3, 0, 1), (2, 0, 1), (3, 0, 1)], tresse=[(4, 0, 1)], sourcil=[(5, .5, 1)], moust=[(5, 0, .5)], loup=[(6, .5, 1), (7, .5, 1), (6, 0, .5), (7, 0, .5)])
class Meches:
    def __init__(s): s.L = []; s.r = np.random.default_rng(11)
    def carte(s, C, N, larg, bande, W, cols=2, bombe=.25, v=(1., 0.), prof=None):
        """Mèche le long de C, face vers N ; bombée en travers ; W : poids (n, os)."""
        C, N = np.asarray(C, float), norm(np.asarray(N, float)); n = len(C); t = norm(np.gradient(C, axis=0)); N = norm(N - t * (N * t).sum(1, keepdims=True)); B = np.cross(N, t); u = np.linspace(-1, 1, cols + 1); l = np.broadcast_to(larg, (n,)); l = l * (1 if prof is None else prof); G = C[:, None] + B[:, None] * (u * l[:, None] / 2)[..., None] - N[:, None] * (bombe * l[:, None] * .5 * (u ** 2))[..., None]; b = BANDES[bande]; q = b[s.r.integers(len(b))]; m = s.r.random() < .5; u0, u1 = (q[0] + .02) / 8, (q[0] + .98) / 8; u0, u1 = (u1, u0) if m else (u0, u1); v0, v1 = q[1] + (q[2] - q[1]) * v[0], q[1] + (q[2] - q[1]) * v[1]
        V, T, U = grille(G, (u0, v0), (u1, v1)); Nn = norm(N[:, None] + B[:, None] * (u * bombe * 1.6)[None, :, None]).reshape(-1, 3); a = V[T]; f = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]); 
        if (f * Nn[T].mean(1)).sum() < 0: T, U = T[:, ::-1], U[:, ::-1]
        s.L.append((V, T, U, np.repeat(W, cols + 1, 0), Nn))
    def tresse(s, C, haut, a, r, per, W, cotes=5, pas=7, effile=(1, 1), aplati=.85):
        """Vraie tresse à trois brins le long de C ; a : écart, r : rayon des brins, per : longueur d'une période."""
        L = np.linalg.norm(np.diff(C, axis=0), axis=1).sum(); n = max(6, int(L / per * pas)); D = cr(C, n); t, A, B = repere(D, haut); x = np.linspace(0, 1, n); e = np.interp(x, np.linspace(0, 1, len(effile)), effile); Wn = np.stack([np.interp(x, np.linspace(0, 1, len(W)), W[:, i]) for i in range(W.shape[1])], 1)
        for k in range(3):
            f = 2 * np.pi * (x * L / per + k / 3); Q = D + B * (a * e * np.sin(f))[:, None] + A * (a * .52 * e * np.sin(2 * f))[:, None]; V, T, U = tube(Q, r * e, cotes, haut, aplati, (4.02 / 8, 1), (4.98 / 8, 0), bouts=False); a_ = V[T]; f_ = np.cross(a_[:, 1] - a_[:, 0], a_[:, 2] - a_[:, 0]); c = np.repeat(Q, cotes, 0); Nn = norm(V - c)
            if (f_ * Nn[T].mean(1)).sum() < 0: T, U = T[:, ::-1], U[:, ::-1]
            s.L.append((V, T, U, np.repeat(Wn, cotes, 0), norm(Nn + .35 * norm(V - np.repeat(D, cotes, 0)))))
        return D
    def reunit(s): o = 0; T = []; [T.append(x[1] + (o := o + n) - n) for x in s.L for n in (len(x[0]),)]; z = lambda i: np.concatenate([x[i] for x in s.L]); p = Piece("poils", z(0), np.concatenate(T), z(2), z(3), alpha=True, groupe="poils"); p.N = z(4); return p
Wo = lambda n, **k: sum(poids_un(n, o) * np.asarray(v, float).reshape(-1, 1) for o, v in k.items())
def eparpille(P, n, r, w=None):
    """n points bien répartis parmi P (plus loin d'abord)."""
    i = [int(r.integers(len(P)))]; d = np.full(len(P), 9.); w = np.ones(len(P)) if w is None else w
    for _ in range(n - 1): d = np.minimum(d, np.linalg.norm(P - P[i[-1]], axis=1)); i.append(int((d * w).argmax()))
    return np.array(i)
# --- Crâne --------------------------------------------------------------------------------------------------------------------------------
CC = np.array([0, 1.985, .062]); NOEUD = np.array([0, 2.030, -.078]); _V = b.V[:b.nb]; _N = normales(b.V, b.tris(garde=np.arange(len(b.V)) >= 0)[0])[:b.nb]
_s = (_V[:, 1] > 1.855) & (X_(_V[:, 0]) < .13) & ~((X_(_V[:, 0]) > .080) & (np.linalg.norm(np.stack([X_(_V[:, 0]) - .095, _V[:, 1] - 1.95, _V[:, 2] - .035], 1), axis=1) < .048)) & ((_V[:, 1] > 2.0) | (_V[:, 2] < .10)) & (np.linalg.norm(_V - CC, axis=1) > .06); _D = norm(_V[_s] - CC); _R = np.linalg.norm(_V[_s] - CC, axis=1); _k = cKDTree(_D); _T = b.tris(garde=np.arange(len(b.V)) < b.nb)[0]; _SC = scene([(b.V, _T[(b.V[_T][..., 1] > 1.84).all(1)])])
def crane(D):
    """Rayon lissé du crâne dans la direction D."""
    D = norm(np.asarray(D, float)); d, i = _k.query(D, 14); w = np.exp(-(d / .16) ** 2) + 1e-6; return CC + D * ((_R[i] * w).sum(1) / w.sum(1))[:, None]
LIGNE = cr(np.array([(0, 2.043, .186), (.030, 2.040, .183), (.058, 2.036, .160), (.074, 2.012, .135), (.083, 1.985, .110), (.092, 1.985, .066), (.094, 1.988, .030), (.090, 1.955, .004), (.080, 1.915, -.012), (.055, 1.885, -.034), (.0, 1.874, -.043)]), 200)
def cheveux(m):
    r = m.r; D0 = norm(NOEUD - CC)
    def meche(p0, haut, larg, n=7, jeu=.0, fin=1., couche=0):
        a = norm(p0 - CC); q = np.linspace(0, fin, n); o = np.arccos(np.clip(a @ D0, -1, 1)); D = (np.sin((1 - q) * o)[:, None] * a + np.sin(q * o)[:, None] * D0) / np.sin(o); D = norm(D + np.array([0, 1., 0]) * (jeu * np.sin(q * np.pi))[:, None]); C = crane(D); h = haut * (.50 + .50 * np.sin(np.clip(q * 1.15, 0, 1) * np.pi / 2)) * (1 - .3 * q ** 4); m.carte(C + D * h[:, None], D, larg, "long", poids_un(n, "head"), 2, .26, (1, .12), np.interp(q, [0, .35, 1], [.85, 1.12, .42]))
    for couche, (nb_, h, l) in enumerate(((17, .0095, .046), (14, .0160, .042))):
        for i in range(nb_):
            for s in (1, -1):
                p = LIGNE[min(199, int((i + .5 * (1 + (s > 0) * .5) + .25 * couche) / nb_ * 199))] * [s, 1, 1]; p = p + (CC - p) * .0 + np.array([0, 0, -.012 * couche]) * (p[2] > .1); meche(p, h + r.uniform(0, .003), l * r.uniform(.9, 1.15), 7 if couche == 0 else 6, r.uniform(-.03, .05), couche=couche)
    for dx in (-.012, .008): meche(np.array([dx, 2.046, .184]), .0185, .040, 7, 0., couche=1)
    # Tresses serrées du crâne, de la tempe au nœud, au-dessus de l'oreille
    for s in (1, -1):
        for a, b_, e in (((.080, 2.004, .118), .010, 1.),):
            p = norm(np.array(a) * [s, 1, 1] - CC); q = np.linspace(0, 1, 12); mid = norm(np.array([s * .097, 2.012, .03]) - CC); f = lambda A, B, t: norm(A * (1 - t)[:, None] + B * t[:, None]); D = f(f(p, mid, q), f(mid, D0, q), q) if False else norm(p * ((1 - q) ** 2)[:, None] + 2 * mid * (q * (1 - q))[:, None] + D0 * (q ** 2)[:, None]); C = crane(D) + D * (.017 + .006 * np.sin(q * np.pi))[:, None]; m.tresse(C, D[0], .0085 * e, .0092 * e, .050, poids_un(12, "head"), 5, 5, (.75, 1, 1, .8))
    # Queue : mèches libres nouées, deux tresses fines mêlées
    n = 9; dos = lambda y: np.interp(y, FD[:, 0], FD[:, 1]); y = np.array([2.030, 2.036, 2.005, 1.945, 1.88, 1.81, 1.74, 1.67, 1.60]); z = np.array([-.078, -.105, -.142, -.160, -.172, -.180, -.186, -.19, -.195]); z = np.minimum(z, [dos(a) - .030 if a < 1.90 else 9 for a in y]); AX = np.stack([np.zeros(n), y, z], 1); q = np.linspace(0, 1, n); s_ = np.interp(y, [1.60, 1.74, 1.89, 2.0, 2.04], [3, 2.6, 1.6, .7, 0]); W = np.stack([np.clip(1 - np.abs(s_ - k), 0, 1) for k in range(4)], 1); W = Wo(n, head=W[:, 0], natte_01=W[:, 1], natte_02=W[:, 2], natte_03=W[:, 3])
    for i in range(26):
        a = i * 2.399; ra = math.sqrt((i + .5) / 26); ec = np.interp(q, [0, .12, .4, .8, 1], [.006, .010, .036, .046, .030]); C = AX + np.stack([np.cos(a) * ra * ec * 1.35, np.zeros(n), np.sin(a) * ra * ec * .62 - .006], 1); C[:, 0] += .006 * np.sin(q * 7 + a) * q; fin = r.uniform(.80, 1.0); C = np.stack([np.interp(np.linspace(0, fin, n), q, C[:, k]) for k in range(3)], 1); N = np.stack([np.full(n, np.cos(a) * .9), np.full(n, .15), np.full(n, np.sin(a) * .8 - .55)], 1); m.carte(C, N, .040, "long", W, 1, .2, (.97, 0), np.interp(q, [0, .15, .5, 1], [.35, .55, 1.1, .8]))
def barbe(m):
    r = m.r; x, y, z = X_(_V[:, 0]), _V[:, 1], _V[:, 2]; li = np.interp(x, [0, .022, .034, .050, .070, .086, .1], [1.850, 1.853, 1.876, 1.894, 1.912, 1.950, 1.955]); g = (y < li) & (y > 1.822) & (z > .050) & (x < .098) & (_V[:, 0] >= -.001) & (_N[:, 2] + .6 * X_(_N[:, 0]) - .25 * _N[:, 1] > .1) & ~((x > .078) & (z < .062)); P, N = _V[g], _N[g]; print("  racines de barbe", len(P))
    def poids(C): s = np.interp(C[:, 1], [1.50, 1.60, 1.70, 1.795, 1.835], [3, 2.8, 2, 1, 0]); return Wo(len(C), jaw=np.clip(1 - s, 0, 1), barbe_01=np.clip(1 - X_(s - 1), 0, 1), barbe_02=np.clip(1 - X_(s - 2), 0, 1), barbe_03=np.clip(s - 2, 0, 1))
    for couche, (k, l, L0) in enumerate(((40, .044, .070), (38, .040, .082), (16, .034, .105))):
        for j in eparpille(P, k, r):
            for s in (1, -1):
                p, n_ = P[j] * [s, 1, 1], N[j] * [s, 1, 1]; ax = X_(p[0]); L = L0 * np.interp(ax, [0, .05, .09], [1.25, .98, .72]) * r.uniform(.85, 1.15); f = np.linspace(0, 1, 5)[:, None]; e = np.array([p[0] * np.interp(ax, [0, .04, .09], [.45, .72, .98]) + r.normal(0, .004), p[1] - L, max(p[2] * .55 + .095, p[2] + .012) if ax < .06 else p[2] + .012]); c = p + n_ * .014 + np.array([0, -.40 * L, .004]); C = (1 - f) ** 2 * p + 2 * f * (1 - f) * c + f ** 2 * e; C += n_ * (.002 + .0045 * couche); m.carte(C, norm(n_ + np.array([s * .2 * (ax > .03), .05, .45]) * .8 + r.normal(0, .07, 3)) * np.ones((5, 1)), l * r.uniform(.85, 1.15), "barbe", poids(C), 1, .16, (1, .03), np.array([.85, 1.1, 1.1, 1., .8]))
    # Moustache : racines sous le nez, retombe de chaque côté
    for k, xx in enumerate((.004, .011, .018, .025, .031, .008, .016, .024)):
        for s in (1, -1):
            i = np.argmin(np.abs(_V[:, 0] - xx) + np.abs(_V[:, 1] - (1.889 - .10 * xx)) - 9 * (_V[:, 2] > .15)); p = _V[i] * [s, 1, 1]; n_ = norm(np.array([s * xx * 9, .15, 1.])); c1 = p + np.array([s * .016, -.007, .010]); e = np.array([s * (xx * .55 + .036), 1.838 - .5 * xx + .02 * (k > 4), .178 - .35 * xx]); f = np.linspace(0, 1, 6)[:, None]; C = (1 - f) ** 2 * p + 2 * f * (1 - f) * c1 + f ** 2 * e + n_ * (.004 + .003 * (k > 4)); m.carte(C, norm(n_ + np.array([s * .5, 0, .2]) * f), .019, "moust", poids(C) * .0 + Wo(6, jaw=f * .7, head=1 - f * .7), 2, .4, (1, .05), np.array([.8, 1.1, 1.2, 1.1, .9, .5]))
    # Tresse maîtresse et deux petites : fer et mèche libre au bout
    dv = lambda yy, xx: np.interp(yy, FA[:, 0], FA[:, 1])
    def nattes(x0, x1, y0, y1, a, rr, per, pas, cotes):
        yy = np.linspace(y0, y1, 8); zz = np.maximum(np.interp(yy, [1.60, 1.76, 1.81], [.17, .192, .176]) - .35 * X_(np.linspace(x0, x1, 8)), dv(yy, x0) + rr * 2.2 - .9 * (np.linspace(x0, x1, 8) ** 2)); zz = np.convolve(np.pad(zz, 1, "edge"), [.25, .5, .25], "valid"); C = np.stack([np.linspace(x0, x1, 8), yy, zz], 1); m.tresse(C, (0, 0, 1), a, rr, per, poids(C), cotes, pas, (.8, 1.05, 1., .85, .62)); return C
    C = nattes(0, 0, 1.800, 1.530, .0170, .0175, .078, 8, 6); R_ = [(C[0] + [0, -.010, 0], .034, "barbe_01"), (C[4], .0315, "barbe_02"), (C[-1] + [0, .008, 0], .0235, "barbe_03")]; bout(m, C, poids, .034, 7)
    for s in (1, -1): D = nattes(s * .052, s * .066, 1.800, 1.665, .0088, .0092, .044, 6, 5); R_.append((D[-1] + [0, .006, 0], .0140, "barbe_02")); bout(m, D, poids, .020, 3)
    global ANNEAUX; ANNEAUX = R_
def bout(m, C, poids, l, n):
    for i in range(n): a = i * 2 * np.pi / n; f = np.linspace(0, 1, 4)[:, None]; d = np.array([np.cos(a), 0, np.sin(a)]); Q = C[-1] + f * [0, -l * 2.1, .004] + d * l * .28 * np.sin(f * np.pi * .8); m.carte(Q, d + [0, 0, .5], l * .95, "barbe", poids(Q), 1, .3, (.8, .02), np.array([.7, 1.1, 1, .6]))
def sourcils(m):
    e = M.oeil
    for s in (1, -1):
        for k in range(16):
            u = k / 15; xx = e[0] - .024 + .054 * u; yy = e[1] + .0125 + .0070 * np.sin(min(1, u * 1.25) * np.pi * .62) - .008 * max(0, u - .7); f = _V[(X_(_V[:, 0] - xx) < .006) & (X_(_V[:, 1] - yy) < .006) & (_V[:, 2] > .1)]; zz = f[:, 2].max() if len(f) else .18; p = np.array([s * xx, yy, zz - .0005]); d = norm(np.array([s * (.35 + .75 * u), .62 - .95 * u, .10])); q = np.linspace(0, 1, 3)[:, None]; C = p - d * .006 + d * q * (.0155 - .003 * u) + np.array([0, 0, .0016]) * np.sin(q * 2.6); m.carte(C, np.array([[s * .3 * u, .25, 1.]] * 3), .0140, "sourcil", poids_un(3, "head"), 1, .1, (1, .02))
def fourrures(m, col, tige):
    r = m.r; N = normales(col.V, col.T); P = col.V; A = norm(np.stack([P[:, 0] * 2.4, np.full(len(P), -.62), P[:, 2] * 2.0], 1)); d = -col.d if col.d is not None else np.ones(len(P)); w = np.where(d < .03, 1.35, 1.); I = eparpille(P, 330, r, w)
    def touffe(p, n, a, l, larg, W, lev, cols=1, bande="loup"): a = norm(a - n * (a @ n) * .9); q = np.linspace(0, 1, 3)[:, None]; C = p - a * l * .22 + n * .004 + a * l * q + n * (l * lev * np.sin(q * 1.9)) - np.array([0, .10 * l, 0]) * q ** 2; m.carte(C, norm(n + .25 * np.array([0, 1, 0]) + r.normal(0, .12, 3)) * np.ones((3, 1)), larg, bande, np.repeat(W[None], 3, 0), cols, .3, (1, .0), np.array([.9, 1.1, .95]))
    for i in I: touffe(P[i], N[i], A[i] + r.normal(0, .22, 3), r.uniform(.060, .095), r.uniform(.050, .074), col.W[i], r.uniform(.22, .42))
    P, N, d = tige.V, normales(tige.V, tige.T), -tige.d; z = (P[:, 1] > .44) & (P[:, 0] > 0); P, N, W, d = P[z], N[z], tige.W[z], d[z]; z = d < .035; P, N, W = P[z], N[z], W[z]
    for i in eparpille(P, 40, r):
        a = np.array([N[i, 0] * .5, -1., N[i, 2] * .5]); st = m.r.bit_generator.state
        for s in (1, -1): m.r.bit_generator.state = st; touffe(P[i] * [s, 1, 1] + [0, .012, 0], N[i] * [s, 1, 1], a * [s, 1, 1], .070, .052, W[i] if s > 0 else W[i][MIROIR], .30)
# profils avant et arrière du buste habillé, pour poser barbe et queue
_f = lambda s, j: np.array([(y, s * np.sort(s * _V[(X_(_V[:, 0]) < .06) & (X_(_V[:, 1] - y) < .02), 2])[-1] + s * j) for y in np.arange(1.44, 1.90, .02) if ((X_(_V[:, 0]) < .06) & (X_(_V[:, 1] - y) < .02)).any()])
FA = _f(1, np.array(.018)); FA[FA[:, 0] > 1.78, 1] = .12; FD = _f(-1, np.array(.050)); FD[FD[:, 0] < 1.62, 1] = FD[FD[:, 0] >= 1.62][0, 1]
def tout():
    m = Meches(); cheveux(m); barbe(m); sourcils(m); fourrures(m, pieces_col()[0], [p for p in pieces_jambes() if p.nom == "tige"][0]); return m.reunit()
def anneaux_():
    """Anneaux de fer de la barbe et bague de cuir et de fer de la queue (pièces opaques)."""
    m = Meches(); barbe(m); L = []; R = ANNEAUX + [(np.array([0, 2.036, -.098]), .0165, "natte_01")]
    for k, (c, ra, o) in enumerate(R):
        n = 14; ax = (0, 1, 0) if o != "natte_01" else (0, .35, -1.); y = np.array([-1, -.92, -.55, 0, .55, .92, 1]) * ra * .52; pr = np.array([.90, 1.04, 1.06, 1.0, 1.06, 1.04, .90]) * ra; t = norm(np.array(ax, float)); a = norm(np.cross(t, [1, 0, .01])); b_ = np.cross(t, a); f = np.arange(n) / n * 2 * np.pi; G = c + y[:, None, None] * t + pr[:, None, None] * (np.cos(f)[:, None] * a + np.sin(f)[:, None] * b_ * (1 if k else 1)); V, T, U = grille(G, (0, 0), (3, 1), True); V, T, U = oriente(V, T, U, c); q = np.floor(U[..., 0].mean(1)); U[..., 0] -= q[:, None]; p = Piece("bague%d" % k, V, T, U, poids_un(len(V), o), peint_bague, None, 256, 1.4 if ra > .02 else 1.); p.maitre = q == 0; L.append(p)
    return L
def peint_bague(t):
    fer(t, np.ones_like(t.h), "4a4c50", .36, .5, .25); u, v = t.uv[..., 0], t.uv[..., 1]; Hm, Km, Em = motif("tresse"); k = (v > .26) * (v < .74); w = np.clip((v - .27) / .46, 0, 1); grave(t, k * 1., bande(Hm, u, w), bande(Km, u, w), bande(Em, u, w), .0010, .5, 1.); t.usure(np.minimum(np.abs(v - .10), np.abs(v - .90)) * .03, .0016, "a4a8ae", .9); t.cavites(.0015, .5)
if __name__ == "__main__":
    from apercu import planche
    import pickle, sys; T_ = "/tmp/claude-0/s/447737256512/scratchpad/cuisson/"; peindre(T_ + "thor_poils"); p = tout(); from collections import Counter; G = tangentes(reunis([p])); pickle.dump((G, None), open(T_ + "poils.pkl", "wb")); print("poils", len(p.T), "triangles", len(G["P"]), "sommets")
