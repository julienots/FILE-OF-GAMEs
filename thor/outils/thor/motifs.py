"""Gravures : runes de l'ancien futhark et entrelacs nordiques (brins alternés dessus / dessous), en images de relief 0 à 1."""
import math, numpy as np, numba as nb
RUNES = dict(f=[[(0, 0), (0, 1)], [(0, .5), (.5, .85)], [(0, .2), (.5, .55)]], u=[[(0, 0), (0, 1), (.5, .68), (.5, 0)]], th=[[(0, 0), (0, 1)], [(0, .78), (.42, .5), (0, .22)]], a=[[(0, 0), (0, 1), (.48, .7)], [(0, .66), (.48, .36)]], r=[[(0, 0), (0, 1), (.45, .76), (0, .52), (.48, 0)]], k=[[(.45, .92), (0, .5), (.45, .08)]], g=[[(0, 0), (.6, 1)], [(.6, 0), (0, 1)]], w=[[(0, 0), (0, 1), (.45, .76), (0, .5)]],
 h=[[(0, 0), (0, 1)], [(.52, 0), (.52, 1)], [(0, .66), (.52, .34)]], n=[[(.26, 0), (.26, 1)], [(0, .68), (.52, .36)]], i=[[(.1, 0), (.1, 1)]], j=[[(.32, .98), (0, .68), (.32, .38)], [(.24, .62), (.56, .32), (.24, .02)]], ei=[[(0, .24), (.25, 0), (.25, 1), (.5, .76)]], p=[[(.5, .72), (.25, 1), (0, .8), (0, .2), (.25, 0), (.5, .28)]], z=[[(.28, 0), (.28, 1)], [(0, .98), (.28, .55), (.56, .98)]], s=[[(.46, 1), (.04, .68), (.46, .36), (.04, 0)]],
 t=[[(.28, 0), (.28, 1)], [(0, .68), (.28, 1), (.56, .68)]], b=[[(0, 0), (0, 1), (.42, .76), (0, .5), (.42, .24), (0, 0)]], e=[[(0, 0), (0, 1), (.28, .7), (.56, 1), (.56, 0)]], m=[[(0, 0), (0, 1), (.58, .52)], [(.58, 0), (.58, 1), (0, .52)]], l=[[(0, 0), (0, 1), (.42, .7)]], ng=[[(.28, .85), (.56, .5), (.28, .15), (0, .5), (.28, .85)]], d=[[(0, 0), (0, 1), (.62, 0), (.62, 1), (0, 0)]], o=[[(0, 0), (.52, .62), (.28, 1), (.04, .62), (.56, 0)]])
THUNRAZ = ["th", "u", "n", "r", "a", "z"]; MELDUNJAZ = ["m", "e", "l", "d", "u", "n", "j", "a", "z"]; FUTHARK = list("fu") + ["th"] + list("arkgwhnijp") + ["ei"] + list("zstbeml") + ["ng"] + list("do")
def rune(n): return [np.array(t, float) for t in RUNES[n]]
def larg(n): return max(p[0] for t in RUNES[n] for p in t)
def dist_segs(X, Y, S):
    """Distance à un ensemble de segments (n, 4)."""
    d = np.full(X.shape, 9e9, np.float32)
    for x0, y0, x1, y1 in S:
        m = (X > min(x0, x1) - 3e9); dx, dy = x1 - x0, y1 - y0; l = dx * dx + dy * dy + 1e-12; t = np.clip(((X - x0) * dx + (Y - y0) * dy) / l, 0, 1); d = np.minimum(d, np.hypot(X - x0 - t * dx, Y - y0 - t * dy))
    return d
def segments_runes(mot, h=1., ecart=.32, vertical=False):
    """Segments d'une ligne (ou colonne) de runes ; renvoie (segments, longueur). Origine en bas à gauche."""
    S = []; x = 0.
    for n in mot:
        w = larg(n)
        for t in rune(n):
            for a, b in zip(t, t[1:]): S.append(((x + a[0]) * h, a[1] * h, (x + b[0]) * h, b[1] * h) if not vertical else ((a[0] - w / 2) * h, -x * h - (1 - a[1]) * h, (b[0] - w / 2) * h, -x * h - (1 - b[1]) * h))
        x += (w + ecart) if not vertical else (1 + ecart)
    return np.array(S), (x - ecart) * h
@nb.njit(cache=True)
def _tampon(D, J, P, W, T, a, b, boucle):
    R, L = D.shape; n = len(P)
    for i in range(a, b + 1):
        w = W[i] * 1.6; x0, x1 = max(0, int(P[i, 0] - w)), min(L - 1, int(P[i, 0] + w) + 1); y0, y1 = max(0, int(P[i, 1] - w)), min(R - 1, int(P[i, 1] + w) + 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx, dy = x - P[i, 0], y - P[i, 1]; d = math.hypot(dx, dy) / W[i]
                if d < D[y, x]: D[y, x] = d; J[y, x] = i
def entrelacs(courbes, R, L=None, jeu=1.45, sillon=True, relief=.45):
    """courbes : [(points en pixels, largeur en pixels (scalaire ou par point), fermée)]. Renvoie (relief 0-1, couverture 0-1, abscisse)."""
    L = L or R; C = []
    for P, w, f in courbes:
        P = np.asarray(P, float); w = np.broadcast_to(w, (len(P),)).astype(float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.concatenate([P, P[:1]]) if f else P, axis=0), axis=1))]; n = max(8, int(s[-1] / 1.2)); x = np.linspace(0, s[-1], n, endpoint=not f); Q = np.concatenate([P, P[:1]]) if f else P; ww = np.r_[w, w[:1]] if f else w; C.append((np.stack([np.interp(x, s, Q[:, 0]), np.interp(x, s, Q[:, 1])], 1), np.interp(x, s, ww), f))
    from scipy.spatial import cKDTree
    X = [[] for _ in C]; k = 0 # croisements : (indice, numéro)
    for i in range(len(C)):
        for j in range(i, len(C)):
            A, B = C[i][0], C[j][0]; pr = cKDTree(A).query_pairs(2.2) if i == j else [(a, b) for a, L_ in enumerate(cKDTree(A).query_ball_tree(cKDTree(B), 2.2)) for b in L_]; vu = []
            for a, b in sorted(pr):
                if i == j and min(abs(a - b), len(A) - abs(a - b) if C[i][2] else 9e9) < C[i][1][a] * 2.5 / 1.2: continue
                ta = A[min(a + 2, len(A) - 1)] - A[max(a - 2, 0)]; tb = B[min(b + 2, len(B) - 1)] - B[max(b - 2, 0)]; cr_ = abs(ta[0] * tb[1] - ta[1] * tb[0]) / (np.linalg.norm(ta) * np.linalg.norm(tb) + 1e-9)
                if cr_ < .12 or any(abs(a - u) < 7 and abs(b - v) < 7 for u, v in vu): continue
                vu.append((a, b)); X[i].append((a, k)); X[j].append((b, k)); k += 1
    dessus = {} # croisement -> (courbe, indice) qui passe dessus : alterné de proche en proche
    ordre = [sorted(x) for x in X]; pos = {}
    for i, x in enumerate(ordre):
        for q, (a, c) in enumerate(x): pos.setdefault(c, []).append((i, q))
    val = {}
    for i in range(len(C)):
        for q0 in range(len(ordre[i])):
            if (i, q0) in val: continue
            pile = [((i, q0), 1)]
            while pile:
                e, v = pile.pop()
                if e in val: continue
                val[e] = v; ci, q = e; n = len(ordre[ci]); c = ordre[ci][q][1]
                for o in pos[c]:
                    if o != e: pile.append((o, -v))
                for d in (-1, 1):
                    z = q + d
                    if C[ci][2]: z %= n
                    if 0 <= z < n and z != q: pile.append(((ci, z), -v))
    # Altitude continue le long de chaque brin (+1 dessus, -1 dessous), puis tampon de profondeur : aucun raccord visible.
    H = np.zeros((R, L), np.float32); K = np.zeros((R, L), np.float32); Ab = np.zeros((R, L), np.float32); Zf = np.full((R, L), -9., np.float32); Zg = np.full((R, L), -9., np.float32); M = []
    for i, (P, W, f) in enumerate(C):
        x = ordre[i]; n = len(P); ix = np.arange(n)
        if not x: z = np.zeros(n); co = [0, n - 1]
        else:
            q = np.array([a for a, _ in x], float); v = np.array([val[(i, j)] for j in range(len(x))], float)
            if f: q = np.r_[q[-1] - n, q, q[0] + n]; v = np.r_[v[-1], v, v[0]]
            z = np.interp(ix, q, v); z = np.sin(z * np.pi / 2); co = [0] + [int((q[j] + q[j + 1]) / 2) for j in range(len(q) - 1) if 0 < (q[j] + q[j + 1]) / 2 < n - 1] + [n - 1]
        for a, b in zip(co, co[1:]): M.append((i, a, b, z))
        if f: M.append((i, n - 1, n, z))
    for i, a, b, z in M:
        P, W, f = C[i]; n = len(P); ix = np.arange(a, b + 1); Pp, Wp, zp = P[ix % n], W[ix % n], z[ix % n]; m = len(ix)
        if m < 2: continue
        D = np.full((R, L), 9., np.float32); J = np.zeros((R, L), np.int64); T = np.gradient(Pp, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9; _tampon(D, J, Pp, Wp, T, 0, m - 1, False); y, x_ = np.nonzero(D < jeu); j = J[y, x_]; dd = np.stack([x_, y], 1) - Pp[j]; av = (dd * T[j]).sum(1); lib0, lib1 = (not f and a == 0), (not f and b == n - 1); ok = ~(((j == 0) & (av < -.8) & (not lib0)) | ((j == m - 1) & (av > .8) & (not lib1))); y, x_, j = y[ok], x_[ok], j[ok]; t = D[y, x_]; zz = zp[j]
        g = t >= 1; Zg[y[g], x_[g]] = np.maximum(Zg[y[g], x_[g]], zz[g]); pr = np.sqrt(np.clip(1 - (t * .92) ** 2, 0, 1)); pr = pr - .30 * np.exp(-((t - .52) / .10) ** 2) if sillon else pr; h = (1 - relief * np.clip(-zz, 0, 1)) * np.clip(pr, 0, 1); d_ = (~g) & (zz > Zf[y, x_]); y, x_ = y[d_], x_[d_]; Zf[y, x_] = zz[d_]; H[y, x_] = h[d_]; K[y, x_] = 1; Ab[y, x_] = ix[j[d_]] * 1.2
    e = Zg > Zf + .25; H[e] = 0; K[e] = 0
    return H, K, Ab
def sp(P, n=160, ferme=False):
    from scipy.interpolate import splprep, splev
    P = np.asarray(P, float); P = np.concatenate([P, P[:1]]) if ferme else P; tck, _ = splprep(P.T, s=0, per=ferme, k=3); return np.stack(splev(np.linspace(0, 1, n, endpoint=not ferme), tck), 1)
def tresse(R=256, L=1024, brins=3, periodes=2, w=.10, ampl=.36):
    """Bande tressée, répétable en largeur."""
    m = L // 2; x = np.arange(-m, L + m) * 1.; C = [(np.stack([x + m, R / 2 + R * ampl * np.sin(2 * np.pi * (x / L * periodes + k / brins))], 1), w * R, False) for k in range(brins)]; H, K, _ = entrelacs(C, R, 2 * L + 0); return H[:, m:m + L], K[:, m:m + L]
def tresse_double(R=256, L=1024, periodes=2, w=.075):
    m = L // 2; x = np.arange(-m, L + m) * 1.; C = [(np.stack([x + m, R / 2 + R * .36 * np.sin(2 * np.pi * (x / L * periodes + k / 4))], 1), w * R, False) for k in range(4)]; H, K, _ = entrelacs(C, R, 2 * L); return H[:, m:m + L], K[:, m:m + L]
def medaillon(R=768):
    """Triquetra enlacée dans un anneau, cercle de runes laissé au peintre."""
    a = np.linspace(0, 2 * np.pi, 400, endpoint=False); q = np.stack([np.sin(a) + 2 * np.sin(2 * a), np.cos(a) - 2 * np.cos(2 * a)], 1) / 3 * R * .44 + R / 2; c = np.stack([np.cos(a), np.sin(a)], 1) * R * .345 + R / 2; H, K, _ = entrelacs([(q, R * .034, True), (c, R * .026, True)], R); return H, K
def dragons(R=1024):
    """Deux serpents affrontés, style d'Urnes : boucles larges, corps effilés, têtes en haut. Symétrique, x de 0 à 1."""
    P = [(.36, .93), (.24, .90), (.12, .80), (.10, .64), (.22, .53), (.40, .56), (.56, .66), (.72, .66), (.84, .54), (.80, .38), (.62, .30), (.44, .36), (.28, .44), (.12, .40), (.08, .24), (.20, .12), (.36, .11), (.52, .19), (.66, .23), (.74, .15), (.66, .06), (.55, .07)]
    p = sp(P, 700); w = np.interp(np.linspace(0, 1, 700), [0, .05, .25, .7, 1], [.026, .021, .024, .015, .005]) * R; f = [(.30, .90), (.20, .70), (.34, .62), (.52, .76), (.50, .92), (.38, .98)]; g_ = sp(f, 260); wf = np.interp(np.linspace(0, 1, 260), [0, .5, 1], [.011, .009, .004]) * R; mir = lambda q: np.stack([1 - q[:, 0], q[:, 1]], 1)
    H, K, _ = entrelacs([(p * R, w, False), (mir(p) * R, w, False), (g_ * R, wf, False), (mir(g_) * R, wf, False)], R); y, x = np.mgrid[0:R, 0:R] / R
    for s in (0, 1): # têtes : crâne en amande, œil, mâchoire ouverte
        X = 1 - x if s else x; u, v = (X - .385) * .94 + (y - .925) * -.34, (X - .385) * .34 + (y - .925) * .94; e = np.hypot(u / .070, v / .036 * (1 + 4 * np.maximum(u, 0))); m = e < 1; H[m] = np.sqrt(np.clip(1 - e[m] ** 2, 0, 1)) * .95; K[m] = 1; o = np.hypot(u + .005, v - .006); H[o < .012] = .25; H[o < .006] = .9; b = np.abs(v + .012 + .15 * np.maximum(u, 0)) < .0035; H[b & (u > -.02) & m] *= .3
    return H, K
if __name__ == "__main__":
    from PIL import Image
    S = "/tmp/claude-0/s/447737256512/scratchpad/voir/"; f = lambda a: (np.clip(a, 0, 1) * 255).astype(np.uint8)[::-1]; Image.fromarray(np.concatenate([f(medaillon(768)[0]), f(dragons(768)[0])], 1)).save(S + "motifs1.png"); Image.fromarray(np.concatenate([f(tresse()[0]), f(tresse_double()[0])], 0)).save(S + "motifs2.png")
    Y, X = np.mgrid[0:120, 0:1500] / 100.; s, l = segments_runes(FUTHARK, .8, .25); Image.fromarray(f(1 - (dist_segs(X - .1, Y - .2, s) - .02) / .04)).save(S + "motifs3.png")
