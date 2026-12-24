"""Trois niveaux réduits par élément (36 %, 13 %, 4,5 %). Pour chacun, trois façons d'alléger sont essayées et la meilleure silhouette gagne :
soudure + effondrement direct ; abandon des petits îlots puis effondrement ; enveloppe par voxels puis effondrement.
Matière, usure, occlusion et UV sont relues sur le maillage complet (UV affines de la face la plus proche)."""
from noyau import *
from formes import remaille
from PIL import Image, ImageDraw
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
TAUX = (.36, .13, .045)
REPERES = dict.fromkeys(("porte_hel", "oeil_pierre", "statue_dieu", "statue_tete", "crane_geant", "main_geante"), (.40, .22, .11))  # pièces uniques vues de loin
def aire(V, F): return np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1) / 2
VUES = [(a, e) for a in (0, 45, 90, 135) for e in (4, 30)]
def ombres(V, F, c, r, n=112):
    out = []
    for a, e in VUES:
        R = rot("x", -e) @ rot("z", a); q = (V - c) @ R.T; p = np.stack([q[:, 0], -q[:, 2]], 1) / r * n * .48 + n / 2; im = Image.new("1", (n, n)); d = ImageDraw.Draw(im); t = p[F].reshape(-1, 6)
        for x in t.tolist(): d.polygon(x, fill=1, outline=1)
        out.append(np.asarray(im))
    return np.array(out)
def score(S, T): return float(((S & T).sum((1, 2)) / np.maximum((S | T).sum((1, 2)), 1)).mean())
def ilots(V, F): n, l = connected_components(coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (len(V),) * 2), False); return l[F[:, 0]]
def compacte(V, F): u, i = np.unique(F, return_inverse=True); return V[u], i.reshape(-1, 3)
def soude(V, F, eps):
    q, i = np.unique(np.round(V / eps).astype(np.int64), axis=0, return_inverse=True); i = i.reshape(-1); P = np.zeros((len(q), 3)); np.add.at(P, i, V); P /= np.bincount(i)[:, None]; F = i[F]; k = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); F = F[k]; _, j = np.unique(np.sort(F, 1), axis=0, return_index=True); return compacte(P, F[np.sort(j)])
def sans_flottants(V, F, d, z0):
    """Retire les îlots détachés du corps principal par la réduction."""
    g = ilots(V, F); ids = np.unique(g)
    if len(ids) < 2: return V, F
    A_ = aire(V, F); S = {i: A_[g == i].sum() for i in ids}; P = {}
    for i in ids: f = F[g == i]; t = V[f]; k = [t.reshape(-1, 3)]; n = max(1, min(12, int(np.sqrt(S[i]) / (d * .012)))); w = [(a / n, b / n) for a in range(n + 1) for b in range(n + 1 - a)]; k += [t[:, 0] * (1 - a - b) + t[:, 1] * a + t[:, 2] * b for a, b in w]; P[i] = cKDTree(np.concatenate(k))
    vus = {max(S, key=S.get)}; file = list(vus)
    vus |= {i for i in ids if P[i].data[:, 2].min() < z0 + d * .015}; file = list(vus)
    while file:
        a = file.pop()
        for b in ids:
            if b not in vus and len(P[b].query_ball_tree(P[a], d * .022)) and any(P[b].query_ball_tree(P[a], d * .022)): vus.add(b); file.append(b)
    return compacte(V, F[np.isin(g, list(vus))])
def enveloppe(V, F, d, n):
    """Peau fermée : distance à la surface, intérieur rempli, puis marching cubes. Tient les éléments faits de coques ouvertes."""
    from scipy.ndimage import binary_fill_holes; from skimage.measure import marching_cubes
    h = d / n; T = V[F]; a = aire(V, F); r = np.random.default_rng(1); i = r.choice(len(F), 60000, p=a / a.sum()); u = r.random((60000, 2)); m = u.sum(1) > 1; u[m] = 1 - u[m]; P = np.concatenate([V[np.unique(F)], T[i, 0] + (T[i, 1] - T[i, 0]) * u[:, :1] + (T[i, 2] - T[i, 0]) * u[:, 1:]])
    b = V.min(0) - 2.5 * h; q = np.ceil((np.ptp(V, 0) + 5 * h) / h).astype(int) + 1; G = np.stack(np.meshgrid(*[np.arange(k) * h + b[j] for j, k in enumerate(q)], indexing="ij"), -1); D = cKDTree(P).query(G.reshape(-1, 3), distance_upper_bound=3 * h)[0].reshape(q); D = np.minimum(D, 3 * h) - .62 * h; plein = binary_fill_holes(D < 0) & (D >= 0); D[plein] = -.3 * h
    v, f, _, _ = marching_cubes(D, 0, spacing=(h,) * 3); v = v + b; f = f.astype(int); t = v[f]; return v, f if np.einsum("ij,ij->i", t[:, 0], np.cross(t[:, 1], t[:, 2])).sum() > 0 else f[:, ::-1]
def candidats(V, F, cible, d, pred, peau=True):
    L = []; z0 = V[:, 2].min() if V[:, 2].min() > -2 else -1e9
    for v, f in ([(V, F)] + ([pred] if pred is not None else [])): L.append(allege(*soude(v, f, d * 2e-4), cible))
    g = ilots(V, F); S = np.zeros(g.max() + 1); np.add.at(S, g, aire(V, F)); N = np.bincount(g, minlength=len(S)); et = np.zeros(len(S))
    for i in np.unique(g): et[i] = np.linalg.norm(np.ptp(V[np.unique(F[g == i])], 0))
    o = np.argsort(-(S * et ** .7))
    for mini in (4, 8, 14, 24):
        garde = np.zeros(len(S), bool); t = 0
        for i in o:
            if not N[i]: continue
            c = min(N[i], mini); 
            if t + c > cible and t: break
            garde[i] = True; t += c
        k = garde[g]
        if k.all(): continue
        L.append(allege(*soude(*compacte(V, F[k]), d * 2e-4), cible))
    B = L; L = [sans_flottants(*q, d, z0) for q in L]; nd = len(L); L = L + B; nb = len(L)
    for pas in (55, 90):
        try: v, f = remaille(V, F, d / pas); L.append(allege(*soude(v, f, d * 1e-4), cible)) if len(f) > cible else None
        except Exception: pass
    if cible < len(F) * .2:
        for n in (24, 36, 52) if peau else (): L.append(allege(*soude(*enveloppe(V, F, d, n), d * 1e-4), cible))
    T = [(*q, 0 if i < nd else (2 if i < nb else 1)) for i, q in enumerate(L) if len(q[1])]; return [q for q in T if len(q[1]) <= cible * 1.25 + 6] or [min(T, key=lambda q: len(q[1]))]
def habille(D, V, F, angle):
    V0, F0, C0, U0 = D["V"].astype(float), D["F"], D["C"], D["UV"].astype(float); b = BVHTree.FromPolygons(V0.tolist(), F0.tolist(), all_triangles=True); n = nor(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); n0 = nor(np.cross(V0[F0[:, 1]] - V0[F0[:, 0]], V0[F0[:, 2]] - V0[F0[:, 0]])); d = np.ptp(V0, 0).max(); C = np.zeros(len(F), np.uint8); UV = np.zeros((len(F), 3, 2)); c = V[F].mean(1); a0 = aire(V0, F0)
    for i in range(len(F)):
        best, bs = None, 1e9
        for q in (c[i], c[i] + n[i] * d * .012, (V[F[i, 0]] + c[i]) / 2, (V[F[i, 1]] + c[i]) / 2, (V[F[i, 2]] + c[i]) / 2):
            h = b.find_nearest(Vector(q)); j = h[2]
            if j is None: continue
            s = h[3] / d + .10 * (1 - n0[j] @ n[i]) - .02 * min(1, a0[j] / (d * d * 2e-4))
            if s < bs: best, bs = j, s
        t = V0[F0[best]]; C[i] = C0[best]; M = np.stack([t[1] - t[0], t[2] - t[0]], 1); W = np.linalg.pinv(M); g = (U0[best][1:] - U0[best][0]).T @ W
        P = V[F[i]]; nn = n0[best]; P = P - ((P - t[0]) @ nn)[:, None] * nn if abs(nn @ n[i]) > .35 else P; UV[i] = U0[best][0] + (P - t[0]) @ g.T
    # raccorde les coins presque égaux d'un même sommet
    cv = F.reshape(-1); u = UV.reshape(-1, 2).copy(); cc_ = np.repeat(C, 3); o = np.argsort(cv, kind="stable"); i = 0
    while i < len(o):
        j = i
        while j < len(o) and cv[o[j]] == cv[o[i]]: j += 1
        g = list(o[i:j])
        while g:
            z = g[0]; m = [x for x in g if cc_[x] == cc_[z] and np.abs(u[x] - u[z]).max() < .07]; u[m] = u[m].mean(0); g = [x for x in g if x not in m]
        i = j
    R, B = np.zeros(len(V)), np.zeros(len(V))
    for i in range(len(V)):
        q = b.find_nearest(Vector(V[i])); f = F0[q[2]]; t = V0[f]; w = 1 / (np.linalg.norm(t - np.array(q[0]), axis=1) + 1e-4); w /= w.sum(); R[i] = D["R"][f] @ w; B[i] = D["B"][f] @ w
    return dict(V=V.astype(F32), F=F.astype(np.int32), N=normales(V, F, np.full(len(F), angle)).astype(F32), UV=u.reshape(-1, 3, 2).astype(F32), C=C, R=np.clip(R, .15, 1).astype(F32), B=B.astype(F32))
def brins(D, k, cible):
    """Herbes : garde des lames entières, élargies."""
    V, F = D["V"].astype(float), D["F"]; g = ilots(V, F); r = np.random.default_rng(3); ids = np.unique(g); T = np.bincount(g)[ids[0]]; n = max(1, int(cible // T)); choix = ids[np.linspace(0, len(ids) - 1, n).round().astype(int)] if n < len(ids) else ids; m = np.isin(g, choix); f = F[m]; W = V.copy(); e = min(1.6, (len(ids) / n) ** .6)
    for i in choix: q = np.unique(F[g == i]); s = np.linalg.svd(W[q] - W[q].mean(0))[2]; ax = s[1]; c = W[q].mean(0); W[q] += ((W[q] - c) @ ax)[:, None] * ax * (e - 1)
    u, i = np.unique(f, return_inverse=True); return dict(V=W[u].astype(F32), F=i.reshape(-1, 3).astype(np.int32), N=D["N"][m], UV=D["UV"][m], C=D["C"][m], R=D["R"][u], B=D["B"][u])
def fait(nom):
    f = f"{CACHE}/{nom}.npz"; s = [f"{CACHE}/{nom}.lod{i}.npz" for i in (1, 2, 3)]
    if all(os.path.exists(x) and os.path.getmtime(x) > os.path.getmtime(f) for x in s): return
    D = {k: v for k, v in np.load(f).items()}; V, F = D["V"].astype(float), D["F"].astype(int); c = (V.min(0) + V.max(0)) / 2; r = np.linalg.norm(V - c, axis=1).max(); d = np.ptp(V, 0).max(); S = ombres(V, F, c, r); pred = None; txt = []
    for i, t in enumerate(REPERES.get(nom, TAUX)):
        cible = max(8, int(len(F) * t))
        if nom in ("herbe_seche", "fougere_morte"): np.savez_compressed(s[i], **brins(D, i, max(cible, 12 if i < 2 else 6))); txt.append("brins"); continue
        for essai in range(3):
            if essai: cible = int(cible * 1.35)
            L = candidats(V, F, cible, d, pred, nom != "cage_thoracique" and nom not in REPERES); q = [score(S, ombres(v, f_, c, r)) - (0, (.045, .14, .04)[i], .07)[vx] - .25 * max(0, len(f_) / cible - 1.05) for v, f_, vx in L]
            if i < 2 or max(q) > .66: break
        j = int(np.argmax(q)); pred = L[j][:2]; np.savez_compressed(s[i], **habille(D, *L[j][:2], (48, 60, 75)[i])); txt.append(f"{len(L[j][1])}:{q[j]:.2f}")
    print(f"  réduit {nom:20s} {len(F)} -> " + " ".join(txt), flush=True)
if __name__ == "__main__":
    for n in sys.argv[1:]: fait(n)
