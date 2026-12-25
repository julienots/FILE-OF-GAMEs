"""Légendaires : peinture avec masque de lumière (alpha), lueur renvoyée sur les surfaces voisines,
feuilles et voiles minces à partir d'un contour, os d'ailes en plus du squelette commun."""
from commun import *
import atelier
from scipy.spatial import Delaunay, cKDTree

class Legende(Perso):
    """Comme Perso, plus : lumi (nombre ou f(p,n,pal[,q]) -> 0..1), attr (valeurs par sommet données à la peinture)."""
    reflet = .55; portee = .085
    def piece(s, nom, maille, poids, peint, lumi=0.0, attr=None, **k):
        if len(maille) == 4: attr = maille[3]; maille = maille[:3]
        super().piece(nom, maille, poids, peint, **k); s.pieces[-1].update(lumi=lumi, attr=attr)
    def piece2(s, nom, maille, poids, peint, **k):
        """Miroir ; {c} dans les noms d'os. Un poids donné en fonction reçoit les points du côté gauche."""
        attr = k.pop("attr", None)
        if len(maille) == 4: attr = maille[3]; maille = maille[:3]
        V, F, N = maille; M = A(-1, 1, 1)
        def cote(c):
            if isinstance(poids, str): return poids.replace("{c}", c)
            if callable(poids): return lambda X: [(o.replace("{c}", c), w) for o, w in poids(X * (1 if c == "g" else M))]
            if isinstance(poids, tuple): return ([o.replace("{c}", c) for o in poids[0]], poids[1])
            return [o.replace("{c}", c) for o in poids]
        s.piece(nom + "_g", (V, F, N), cote("g"), peint, attr=attr, **k); s.piece(nom + "_d", (V * M, F[:, ::-1], N * M), cote("d"), peint, attr=attr, **k)
    def _poids(s, V, w):
        if not callable(w): return super()._poids(V, w)
        noms = list(s.os); out = np.zeros((len(V), len(noms)))
        for o, x in w(V): out[:, noms.index(o)] += x
        i = np.argsort(-out, 1)[:, 4:]; np.put_along_axis(out, i, 0, 1); return out / np.maximum(out.sum(1, keepdims=True), 1e-9)

    def peindre(s, ech_ao=48):
        t0 = time.time(); T = s.taille_tex * 2; ao = s.occlusion(ech=ech_ao); S_ = atelier.SORTIE
        Fi = np.full(T * T, -1, np.int32); B = np.zeros((T * T, 2), np.float32); U_ = s.uv * T
        e = np.vstack([s.F[:, [0, 1]], s.F[:, [1, 2]], s.F[:, [2, 0]]]); d = s.V[e[:, 1]] - s.V[e[:, 0]]; k = ((s.N[e[:, 1]] - s.N[e[:, 0]]) * d).sum(1) / np.maximum((d * d).sum(1), 1e-8)
        kv = np.zeros(len(s.V)); c = np.zeros(len(s.V))
        for j in (0, 1): np.add.at(kv, e[:, j], k); np.add.at(c, e[:, j], 1)
        kv = kv / np.maximum(c, 1)
        for i in range(len(s.F)):
            a, b, c_ = U_[i]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c_) - 1).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c_) + 1).astype(int); x0 = max(x0, 0); y0 = max(y0, 0); x1 = min(x1, T); y1 = min(y1, T)
            det = (b[0] - a[0]) * (c_[1] - a[1]) - (c_[0] - a[0]) * (b[1] - a[1])
            if abs(det) < 1e-9: continue
            X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); w1 = ((X - a[0]) * (c_[1] - a[1]) - (c_[0] - a[0]) * (Y - a[1])) / det; w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
            m = (1 - w1 - w2 > -.02) & (w1 > -.02) & (w2 > -.02)
            if m.any(): q = Y[m].astype(int) * T + X[m].astype(int); Fi[q] = i; B[q] = np.stack([w1[m], w2[m]], 1)
        ok = Fi >= 0; plat = np.nonzero(ok)[0]; ids = s.pid[Fi[plat]]; tri = np.argsort(ids, kind="stable"); plat = plat[tri]; bornes = np.searchsorted(ids[tri], np.arange(len(s.pieces) + 1))
        ao = np.clip(ndimage.zoom(ao, T / ao.shape[0], order=1), 0, 1).ravel(); _, (iy, ix) = ndimage.distance_transform_edt(~ok.reshape(T, T), return_indices=True)
        ns = np.cumsum([0] + [len(q["m"][0]) for q in s.pieces]); attr = np.zeros((len(s.V), 4), np.float32)
        for i, q in enumerate(s.pieces):
            if q.get("attr") is not None: attr[ns[i]:ns[i + 1], :q["attr"].shape[1]] = q["attr"]
        interp = lambda X, m: (lambda f, w: X[f[:, 0]] * (1 - w[:, 0] - w[:, 1])[:, None] + X[f[:, 1]] * w[:, :1] + X[f[:, 2]] * w[:, 1:])(s.F[Fi[m]], B[m].astype(float))
        s.teintes = []
        for h, pal in enumerate(s.palettes):
            C = np.zeros((T * T, 3), np.float32); L_ = np.zeros(T * T, np.float32); src = []
            for i, q in enumerate(s.pieces):
                m = plat[bornes[i]:bornes[i + 1]]
                if len(m) == 0: continue
                p, n = interp(s.V, m), interp(s.N, m); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6); x = (p, n, pal) + ((interp(attr, m),) if q.get("attr") is not None else ()); pe, lu = q["peint"], q.get("lumi", 0.0)
                col = np.broadcast_to(pal[pe], p.shape) if isinstance(pe, str) else pe(*x)
                lm = np.clip(np.broadcast_to(lu(*x) if callable(lu) else float(lu), len(m)), 0, 1)
                a = ao[m]; a = np.clip((a - .12) / .8, 0, 1) ** 1.15; a = 1 - (1 - a) * .78 * q["occ"] * (1 - .8 * lm); K = interp(kv[:, None], m)[:, 0]
                fonce = np.clip(col, 0, 1) ** 1.55 * A(.62, .5, .66); c2 = fonce + (col - fonce) * a[:, None]
                hk = np.clip(K / 16 - .35, 0, 1) * .30 * q["occ"]; cl = 1 - (1 - c2) * (1 - A(.55, .5, .42)); c2 = c2 + (cl - c2) * hk[:, None]
                g = .90 + .10 * n[:, 2] + .10 * np.clip(p[:, 2] / s.hauteur - .35, -.35, .65) + q["lum"]; g = 1 + (g - 1) * (1 - lm) * (0 if q["emi"] > 0 else 1)
                C[m] = np.clip(c2 * g[:, None], 0, 1); L_[m] = lm
                if lm.max() > .4:   # échantillons lumineux, pondérés par la surface éclairante
                    j = np.nonzero(lm > .4)[0]; nb = min(48, max(4, len(j) // 400)); j = j[np.linspace(0, len(j) - 1, nb).astype(int)]; src.append((p[j], n[j], C[m][j], lm[j] * (lm > .4).sum() / nb / 6000))
            if src:   # la lumière déborde sur ce qui l'entoure
                sp, sn, sc, sw = (np.concatenate([x[i] for x in src]) for i in range(4)); R = np.zeros((len(s.V), 3))
                for a0 in range(0, len(s.V), 2000):
                    d = sp[None] - s.V[a0:a0 + 2000, None]; r = np.linalg.norm(d, axis=2) + 1e-6; f = np.clip(.25 + .75 * (d * s.N[a0:a0 + 2000, None]).sum(2) / r, 0, 1) * sw / (1 + (r / s.portee) ** 2) ** 1.6; R[a0:a0 + 2000] = f @ sc
                r = interp(R, plat); r = r / (1 + r.max(1, keepdims=True)) * s.reflet; ab = 1 - L_[plat]; C[plat] = np.clip(C[plat] + r * (.35 + .9 * C[plat]) * ab[:, None], 0, 1); L_[plat] = np.maximum(L_[plat], np.clip(r.max(1) * .55, 0, .3) * ab)
            C = C.reshape(T, T, 3)[iy, ix]; L_ = L_.reshape(T, T)[iy, ix]; C = np.clip(C.reshape(T // 2, 2, T // 2, 2, 3).mean((1, 3)), 0, 1)[::-1]; L_ = L_.reshape(T // 2, 2, T // 2, 2).mean((1, 3))[::-1]
            Image.fromarray((np.dstack([C, 1 - .75 * L_]) * 255 + .5).astype(np.uint8)).save(f"{S_}/{s.nom}_{h}.webp", quality=93, method=6, exact=True)
        print(s.nom, "peinture", len(s.palettes), "habillages, remplissage", round(ok.mean(), 2), round(time.time() - t0, 1), "s", flush=True)

# ---------------------------------------------------------------- voiles, feuilles, éclairs
def contour_lisse(pts, n=8, ferme=True):
    """Contour 2D adouci (Catmull) ; un point (x, y, 0) reste un angle vif."""
    P = [np.array(p[:2], float) for p in pts]; vif = [len(p) > 2 for p in pts]; m = len(P); out = []
    for i in range(m if ferme else m - 1):
        a, b, c, d = P[i - 1], P[i], P[(i + 1) % m], P[(i + 2) % m]
        if vif[i]: a = 2 * b - c
        if vif[(i + 1) % m]: d = 2 * c - b
        for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)
def croix2(a, b): return a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
def _reechantillonne(C, pas):
    D = np.vstack([C, C[:1]]); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(D, axis=0), axis=1))]; ang = []
    for i in range(len(C)): u, v = C[i] - C[i - 1], C[(i + 1) % len(C)] - C[i]; ang.append(abs(np.arctan2(u[0] * v[1] - u[1] * v[0], u @ v)))
    fixes = [i for i in range(len(C)) if ang[i] > .75] or [0]; out = []
    for a, b in zip(fixes, fixes[1:] + [fixes[0] + len(C)]):
        la, lb = l[a], l[b] if b < len(l) else l[-1] + l[b - len(C)]; k = max(1, int(round((lb - la) / pas))); s_ = (la + (lb - la) * np.arange(k) / k) % l[-1]; out.append(np.stack([np.interp(s_, l, D[:, j]) for j in (0, 1)], 1))
    return np.vstack(out)
def dedans(C, X):
    x, y = X[:, 0], X[:, 1]; r = np.zeros(len(X), bool); a, b = C, np.roll(C, -1, 0)
    for p, q in zip(a, b): r ^= ((p[1] > y) != (q[1] > y)) & (x < (q[0] - p[0]) * (y - p[1]) / (q[1] - p[1] + 1e-12) + p[0])
    return r
def dist_bord(C, X):
    a, b = C, np.roll(C, -1, 0); d = np.full(len(X), 9.0)
    for p, q in zip(a, b): v = q - p; t = np.clip((X - p) @ v / max(v @ v, 1e-12), 0, 1); d = np.minimum(d, np.linalg.norm(X - p - t[:, None] * v, axis=1))
    return d
def voile(C, place, ep=.012, bord=.05, pas=.06, pas_bord=None, arete=None, deux=True):
    """Coque mince : contour 2D C, posée dans l'espace par place(uv)->xyz, plus épaisse au milieu.
    Renvoie (V, F, N, attr) avec attr = (u, v, distance au bord, 1 devant / 0 derrière). arete : f(uv)->épaisseur ajoutée."""
    B = _reechantillonne(np.asarray(C, float), pas_bord or pas * .8); lo, hi = B.min(0), B.max(0)
    gx, gy = np.meshgrid(np.arange(lo[0], hi[0], pas), np.arange(lo[1], hi[1], pas * .866)); gx = gx + (np.arange(gy.shape[0]) % 2)[:, None] * pas * .5; G = np.stack([gx.ravel(), gy.ravel()], 1)
    G = G[dedans(B, G)]; G = G[dist_bord(B, G) > pas * .5] if len(G) else G; X = np.vstack([B, G]); T = Delaunay(X).simplices
    cen = X[T].mean(1); aire = croix2(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]); T = T[dedans(B, cen) & (np.abs(aire) > 1e-9)]; a = croix2(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]) < 0; T[a] = T[a][:, ::-1]
    d = np.r_[np.zeros(len(B)), dist_bord(B, G) if len(G) else np.zeros(0)]; M = place(X); n = normales(M, T); e = ep * np.sqrt(np.clip(d / bord, 0, 1)) + ep * .12
    if arete: e = e + arete(X) * np.clip(d / (bord * .5), 0, 1)
    k = len(X); V1, V2 = M + n * e[:, None], M - n * e[:, None]; N1, N2 = normales(V1, T), normales(V2, T[:, ::-1]); at = lambda s: np.column_stack([X, d, np.full(k, s)]); V = np.vstack([V1, V2]); F = np.vstack([T, T[:, ::-1] + k])
    b = len(B); i = np.arange(b); j = (i + 1) % b; F = np.vstack([F, np.stack([i, i + k, j], 1), np.stack([j, i + k, j + k], 1)])
    return V, F, np.vstack([N1, N2]), np.vstack([at(1.0), at(0.0)])
def colle(*m):
    """Réunit plusieurs maillages (avec attributs s'il y en a) en une seule pièce."""
    V, F, N, Q = [], [], [], []; n = 0
    for x in m: V.append(x[0]); F.append(np.asarray(x[1]) + n); N.append(x[2]); n += len(x[0]); Q.append(x[3] if len(x) > 3 else np.zeros((len(x[0]), 4)))
    return np.vstack(V), np.vstack(F), np.vstack(N), np.vstack(Q)
def repere(o, d, n):
    """Repère d'une feuille : origine, direction de la pointe, normale voulue."""
    d = norm(A(*d)); n = A(*n); n = norm(n - d * (n @ d)); return A(*o), d, np.cross(d, n), n
FEUILLE = contour_lisse([(0, 0, 0), (.24, .30), (.27, .55), (.15, .82), (0, 1.0, 0), (-.15, .82), (-.27, .55), (-.24, .30)], 4)
LIERRE = contour_lisse([(0, .06), (.22, -.02), (.40, .10), (.56, .34, 0), (.36, .44), (.30, .56), (.20, .80), (0, 1.06, 0), (-.20, .80), (-.30, .56), (-.36, .44), (-.56, .34, 0), (-.40, .10), (-.22, -.02)], 3)
def feuille(o, d, n, L=.14, l=1.0, C=FEUILLE, plie=.18, courbe_=.25, ep=.05, pas=.3, pb=None):
    """Feuille pleine : pli central et retombée de la pointe. attr v = 0 au pied, 1 à la pointe."""
    o, d, w, n = repere(o, d, n)
    return voile(C, lambda X: o + (d * X[:, 1:2] + w * X[:, :1] * l + n * (np.abs(X[:, :1]) * plie * 1.6 - X[:, 1:2] ** 2 * courbe_)) * L, ep=ep * L, bord=.22, pas=pas, pas_bord=pb or pas)
def nervures(q, k=7.0, l=.028):
    """1 sur la nervure centrale et les nervures obliques (u, v de la feuille)."""
    u, v = np.abs(q[:, 0]), q[:, 1]; c = 1 - ss(l * .6, l * 1.5, u * (1 + v)); o = 1 - ss(l * 2.2, l * 5, np.abs(((v - u * .9) * k) % 1 - .5) * 2 / k * 2.2); return np.maximum(c, o * ss(.02, .08, u) * .75)
def eclair(pts, l, ep=.02, plat=(0, 1, 0), pas=.2):
    """Éclair plein à facettes douces : ligne brisée large de l (liste) épaissie ; pts en 3D dans un plan de normale `plat`."""
    P = np.array(pts, float); l = np.array(l, float); n = norm(A(*plat)); D = np.diff(P, axis=0); D /= np.linalg.norm(D, axis=1, keepdims=True); W = np.cross(D, n); G, H = [], []
    for i in range(len(P)):
        if i == 0: w = W[0]
        elif i == len(P) - 1: w = W[-1]
        else: w = W[i - 1] + W[i]; w = w / max(w @ W[i], .35)
        G.append(P[i] + w * l[i]); H.append(P[i] - w * l[i])
    V, F, N = [], [], []; C = P
    def quad(a, b, c, d):
        k = len(V); q = norm(np.cross(b - a, c - a) + np.cross(c - a, d - a)); V.extend([a, b, c, d]); N.extend([q] * 4); F.extend([(k, k + 1, k + 2), (k, k + 2, k + 3)])
    for i in range(len(P) - 1):
        for s in (1, -1):
            e0, e1 = n * ep * s * min(1, l[i] / max(l) + .25), n * ep * s * min(1, l[i + 1] / max(l) + .25)
            for a, b in ((G, C), (C, H)):
                x = [a[i] + (e0 if a is C else 0), b[i] + (e0 if b is C else 0), b[i + 1] + (e1 if b is C else 0), a[i + 1] + (e1 if a is C else 0)]
                if np.cross(x[1] - x[0], x[2] - x[0]) @ (n * s) < 0: x = x[::-1]
                quad(*x)
    V, F, N = np.array(V), np.array(F), np.array(N); a = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); return V, F[a > 1e-9], norm_l(N)
def norm_l(N): return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
def flot(p, d, f=60.0, long=.16, graine=0):
    """Mèches de pelage : bruit étiré le long de d (vecteur, ou un par point)."""
    d = np.broadcast_to(np.asarray(d, float), p.shape); d = norm_l(d); al = (p * d).sum(1, keepdims=True); return bruit((p - d * al) + d * al * long, f, graine)
def sur(f, x, z, e=0.0, arriere=False):
    """Point de la surface de f vu de face (ou de dos)."""
    if not arriere: return A(*face(f, x, z, e))
    g = lambda p: f(np.asarray(p) * A(1, -1, 1)); return A(*face(g, x, z, e)) * A(1, -1, 1)

# ---------------------------------------------------------------- os en plus (ailes)
class AnimL(Anim):
    """Anim avec des os libres : piste du même nom que l'os, ou 'aile' (paire miroir : rx, ry, rz côté gauche)."""
    PAIRES = {"aile": ("aile_g", "aile_d"), "aile_bout": ("aile_bout_g", "aile_bout_d"), "aile_bas": ("aile_bas_g", "aile_bas_d")}
    def __init__(s, P, garde, **k):
        super().__init__(P, {a: b for a, b in garde.items() if a not in s.PAIRES}, **k)
        for n in s.PAIRES: s.g[n] = A(*garde.get(n, (0, 0, 0)))
    def charnieres(s, o):
        """Oriente cuisse, jambe, bras et avant-bras par l'axe du genou ou du coude. Le calcul de gestes.py vise le pôle : un os qui passe par cette direction s'y vrille d'un demi-tour en une image."""
        W = {}; t = lambda n: s.os[n][0]
        def monde(n):
            if n not in W: par = s.P.parents[n]; W[n] = o[n][0] if par is None else monde(par) @ o[n][0]
            return W[n]
        for a, b, c, pole in (("cuisse", "jambe", "pied", s.genou), ("bras", "avant_bras", "main", s.coude)):
            for x, m in (("g", 1), ("d", -1)):
                A_, B, C = (n + "_" + x for n in (a, b, c)); par = monde(s.P.parents[A_]); Wa, Wb = monde(A_), monde(B); bout = {n: (monde(n), o[n][1]) for n in s.P.parents if s.P.parents[n] == C}; Wc = monde(C)
                d1, d2 = t(B) - t(A_), t(C) - t(B); e1, e2 = Wa @ d1, Wb @ d2; h0 = np.cross(d1 + d2, pole * A(m, 1, 1)); h = np.cross(e1 + e2, e1)
                Na = base(e1, h) @ base(d1, h0).T; Nb = base(e2, h) @ base(d2, h0).T; o[A_] = (par.T @ Na, o[A_][1]); o[B] = (Na.T @ Nb, o[B][1])
                if c == "pied": o[C] = (Nb.T @ Wc, o[C][1])
                else:
                    Nc = Nb @ o[C][0]
                    for n, (w, l) in bout.items(): o[n] = (Nc.T @ w, l) if n == "arme" else o[n]
        return o
    def resoudre(s, v):
        o = s.charnieres(super().resoudre(v))
        for n, (g, d) in s.PAIRES.items():
            if g in s.os: x = v[n]; o[g] = (rot(*x), A(0, 0, 0)); o[d] = (rot(x[0], -x[1], -x[2]), A(0, 0, 0))
        return o

def livrer_l(P, an, halos=(), force=1.2, rythme=2.0, couleurs=None, **fiche):
    """halos : (os, (x, y, z) Blender, rayon, indice). couleurs : une liste de teintes hexa par habillage."""
    lum = dict(force=force, rythme=rythme, halos=[[o, round(float(p[0]), 3), round(float(p[2]), 3), round(-float(p[1]), 3), r, i] for o, p, r, i in halos], couleurs=couleurs)
    P.construire()
    if not os.environ.get("ANIM"): P.peindre()   # ANIM=1 : gestes seuls, la peinture en place reste valable
    P.armature(); P.clips(an.clips); P.exporter(dict(vitesse_course=round(an.vitesse, 2), durees={n: round(c[0], 3) for n, c in an.clips.items()}, lumiere=lum, **fiche))

def mailler(f, bas, haut, cible, pas=None, doux=6e-3):
    """Même contrat que formes.mailler, mais l'allègement va jusqu'au bout du budget demandé."""
    bas, haut = A(*bas), A(*haut); cible = max(48, int(cible * FIN[0]))
    if pas is None: pas = max((np.prod(haut - bas) / 420000) ** (1 / 3), .005)
    ax = [np.arange(bas[i], haut[i] + pas, pas) for i in range(3)]; g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32); v = np.concatenate([f(t) for t in np.array_split(g, max(1, len(g) // 16))])
    p, t, _, _ = marching_cubes(v, 0.0, spacing=(pas,) * 3, gradient_direction="ascent"); p = p + bas; p, t = garde_gros(p, t)
    for ag in (3, 5, 7, 9):
        if len(t) <= cible * 1.03: break
        p, t = fs.simplify(p.astype(np.float32), t.astype(np.int32), target_count=cible, agg=ag); p = p.astype(float)
        p = p - np.clip(f(p), -.01, .01)[:, None] * grad(f, p) * .9
    p, t = garde_gros(p, t)
    for _ in range(3): p = p - np.clip(f(p), -.01, .01)[:, None] * grad(f, p) * .9
    n = grad(f, p, doux); a = p[t]; fn = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])
    if (fn * n[t].mean(1)).sum() < 0: t = t[:, ::-1]
    return p, t.astype(int), n
def craquelures(p, graines, l=.014):
    """Réseau de fentes entre cellules : 1 au fond de la fente, 0 dans la plaque. Renvoie (fente, coeur, bord de plaque)."""
    d, _ = cKDTree(graines).query(p, k=2); e = d[:, 1] - d[:, 0]; return ss(l, l * .55, e), ss(l * .5, l * .1, e), ss(l * 3.2, l, e)
def semis(bas, haut, pas, graine=0):
    """Grille hexagonale bousculée : des plaques de taille régulière."""
    r = np.random.default_rng(graine); G = np.stack(np.meshgrid(*[np.arange(b, h, pas) for b, h in zip(bas, haut)], indexing="ij"), -1).reshape(-1, 3); return G + r.uniform(-.38, .38, G.shape) * pas
