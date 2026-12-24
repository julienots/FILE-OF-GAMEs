"""Bestiaire de THOR, moteur : squelettes, poids par distance dans le volume, poses, cinématique inverse, ressorts, écriture glb.
Os de repos sans rotation : une rotation d'os s'exprime toujours dans les axes de la créature (x tangage, y lacet, z roulis)."""
from noyau import *
import struct
from scipy.interpolate import PchipInterpolator
from scipy.sparse import csgraph
RAD = math.pi / 180; IPS = 30
def rx(a): c, s = math.cos(a * RAD), math.sin(a * RAD); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = math.cos(a * RAD), math.sin(a * RAD); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): c, s = math.cos(a * RAD), math.sin(a * RAD); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def euler(x, y, z): return ry(y) @ rx(x) @ rz(z)
def axe(u, a): u = u / max(np.linalg.norm(u), 1e-9); K = np.array([[0, -u[2], u[1]], [u[2], 0, -u[0]], [-u[1], u[0], 0]]); return np.eye(3) + math.sin(a * RAD) * K + (1 - math.cos(a * RAD)) * K @ K
def rep(d, n): d = d / np.linalg.norm(d); n = n - d * (n @ d); n = n / max(np.linalg.norm(n), 1e-9); return np.stack([d, n, np.cross(d, n)], 1)
def entre(a, b):
    """Plus petite rotation amenant a sur b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v = np.cross(a, b); c = a @ b
    if c < -.9999: return axe(np.cross(a, [1, 0, .01]), 180)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)
def quat(M):
    t = np.trace(M)
    if t > 0: s = math.sqrt(t + 1) * 2; q = [(M[2, 1] - M[1, 2]) / s, (M[0, 2] - M[2, 0]) / s, (M[1, 0] - M[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(M))); j, k = (i + 1) % 3, (i + 2) % 3; s = math.sqrt(max(1e-9, M[i, i] - M[j, j] - M[k, k] + 1)) * 2; q = [0] * 4; q[i] = s / 4; q[j] = (M[j, i] + M[i, j]) / s; q[k] = (M[k, i] + M[i, k]) / s; q[3] = (M[k, j] - M[j, k]) / s
    q = np.array(q); return q / np.linalg.norm(q)

class Os(dict):
    """nom -> [parent, tête, queue], parents d'abord."""
    def __call__(s, n, p, a, b): s[n] = [p, np.asarray(a, float), np.asarray(b, float)]; return s
    def miroir(s, n, p, a, b):
        """n finit par _g (gauche, +X) ; ajoute aussi _d."""
        s(n, p, a, b); f = np.array([-1, 1, 1]); s(n[:-1] + "d", p[:-1] + "d" if p.endswith("_g") else p, np.asarray(a, float) * f, np.asarray(b, float) * f); return s
    def chaine(s, base, p, pts):
        for i in range(len(pts) - 1): s(base % i, p, pts[i], pts[i + 1]); p = base % i
        return s

# --- poids ------------------------------------------------------------------------------------------------------------
def volume(m, pas):
    """Voxels du volume : surface échantillonnée + intérieur."""
    lo = m.V.min(0) - pas * 3; n = np.ceil((np.ptp(m.V, axis=0)) / pas).astype(int) + 6; g = np.zeros(n, bool); a, b, c = (m.V[m.T[:, i]] for i in range(3)); e = np.maximum(np.linalg.norm(b - a, axis=1), np.maximum(np.linalg.norm(c - a, axis=1), np.linalg.norm(c - b, axis=1))); k = np.ceil(e / pas * 1.4).astype(int) + 1
    for q in np.unique(k):
        i = k == q; u = [(x / q, y / q) for x in range(q + 1) for y in range(q + 1 - x)]
        for x, y in u: p = a[i] + (b[i] - a[i]) * x + (c[i] - a[i]) * y; j = np.floor((p - lo) / pas).astype(int); g[tuple(j.T)] = True
    f = ndimage.binary_closing(np.pad(g, 2), iterations=1)[2:-2, 2:-2, 2:-2] | g; l, _ = ndimage.label(~f); return (l != l[0, 0, 0]) | g, lo
def poids(m, os_, pas, interdits=None, p=5., rayon=None, lisse=4, exclure=()):
    """Poids par distance géodésique dans le volume. interdits : os -> masque de sommets où l'os n'agit pas."""
    t0 = time.time(); vol, lo = volume(m, pas); id_ = np.full(vol.shape, -1, np.int64); C = np.argwhere(vol); id_[vol] = np.arange(len(C)); r, c_, w = [], [], []
    for d in [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) > (0, 0, 0)]:
        q = C + d; j = id_[tuple(q.T)]; k = j >= 0; i = np.nonzero(k)[0]; r.append(i); c_.append(j[k]); w.append(np.full(len(i), pas * math.sqrt(sum(x * x for x in d))))
    Gph = sparse.coo_matrix((np.concatenate(w), (np.concatenate(r), np.concatenate(c_))), (len(C),) * 2).tocsr(); X = lo + (C + .5) * pas; arb = cKDTree(X); vi = arb.query(m.V)[1]; noms = [n for n in os_ if n not in exclure]; D = np.empty((len(m.V), len(noms)))
    for k, n in enumerate(noms):
        a, b = os_[n][1], os_[n][2]; q = max(2, int(np.linalg.norm(b - a) / pas * 1.5)); s = np.unique(arb.query(a + (b - a) * np.linspace(.02, .98, q)[:, None])[1]); d = csgraph.dijkstra(Gph, directed=False, indices=s, min_only=True); D[:, k] = d[vi]
    D[~np.isfinite(D)] = 1e3; r0 = rayon or pas * 1.5
    if interdits:
        for n, i in interdits.items():
            if n in noms: D[i, noms.index(n)] = 1e3
    W = ((D.min(1, keepdims=True) + r0) / (D + r0)) ** p; W /= W.sum(1, keepdims=True); W = lisser_poids(m, W, lisse, None if not interdits else {noms.index(n): i for n, i in interdits.items() if n in noms}); O = np.zeros((len(m.V), len(os_))); O[:, [list(os_).index(n) for n in noms]] = W; print("  poids : %d voxels, %.0f s" % (len(C), time.time() - t0)); return O
def lisser_poids(m, W, n, zero=None):
    e = m.aretes(); N = len(m.V); A = sparse.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (N, N)).tocsr(); d = np.maximum(np.asarray(A.sum(1)).ravel(), 1)[:, None]
    for _ in range(n):
        W = .5 * W + .5 * (A @ W) / d
        if zero:
            for k, i in zero.items(): W[i, k] = 0
        W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return W
def rigide(os_, n, nom): W = np.zeros((n, len(os_))); W[:, list(os_).index(nom)] = 1; return W
def quatre(W): j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); w[w < .02] = 0; w /= w.sum(1, keepdims=True); j[w == 0] = 0; return j, w

# --- squelette animé ----------------------------------------------------------------------------------------------------
class Rig:
    """membres : liste de dict(type 'ik' ou 'bras', n nom du canal, os [...], ...). partage : canal global -> {os.axe: part}."""
    def __init__(s, os_, membres=(), partage=None, ressorts=(), retards=None, H=2., curl=None):
        s.os, s.membres, s.ressorts, s.H = os_, {m["os"][0]: m for m in membres}, ressorts, H; s.noms = list(os_); s.par = {n: v[0] for n, v in os_.items()}; s.A = {n: v[1] for n, v in os_.items()}; s.Q = {n: v[2] for n, v in os_.items()}; s.partage = partage or {}; s.retards = retards or {}; s.pris = {o for m in membres for o in m["os"]}; s.base = {}; s.curl = curl or {}; s.trop = 0
        for m in membres:
            L = m["os"]
            if m["type"] == "ik":
                m["pole"] = np.asarray(m.get("pole", (0, 0, 1)), float); a, k = s.A[L[0]], s.A[L[1]]; m["pied"] = m.get("pied", L[-1] if not m.get("orteil") else L[-2]); f = s.A[m["pied"]]; m.setdefault("talon", np.array([f[0], 0, f[2] - .06 * H])); m.setdefault("pointe", np.array([f[0], 0, f[2] + .08 * H])); m["talon"], m["pointe"] = np.asarray(m["talon"], float), np.asarray(m["pointe"], float)
    def val(s, q, c): return q.get(c, 0.)
    def resoudre(s, q):
        q = dict(q)
        for c, D in s.partage.items():
            v = q.get(c, 0.)
            if v:
                for k, f in D.items(): q[k] = q.get(k, 0.) + v * f
        dy = 0.
        for essai in range(4):
            G, X, ex = s._passe(q, dy)
            if ex < 1e-3 * s.H or not s.portant: break
            dy -= ex * 1.1
        s.trop = max(s.trop, -dy); return G, X
    portant = True
    def _passe(s, q, dy):
        G, X = {}, {}; g = q.get; ex = 0.
        for n in s.noms:
            if n in G or n in s.membres and s.membres[n]["os"][-1] in G: continue
            p = s.par[n]
            if not p: G[n] = euler(g(n + ".x", 0.), g(n + ".y", 0.), g(n + ".z", 0.)); X[n] = s.A[n] + [g("x", 0.), g("y", 0.) + dy, g("z", 0.)]; continue
            if n in s.membres:
                m = s.membres[n]; e = s._ik(m, q, G, X) if m["type"] == "ik" else s._bras(m, q, G, X)
                if m.get("porte", m["type"] == "ik"): ex = max(ex, e)
                continue
            if n in s.pris: continue
            X[n] = X[p] + G[p] @ (s.A[n] - s.A[p]); M = G[p] @ euler(g(n + ".x", 0.), g(n + ".y", 0.), g(n + ".z", 0.)); c = g(n + ".c", 0.)
            if c: M = M @ axe(s.curl[n], c)
            G[n] = M
        return G, X, ex
    def _ik(s, m, q, G, X):
        g = lambda c: q.get(m["n"] + "." + c, 0.); L = m["os"]; A = s.A; p = s.par[L[0]]; X[L[0]] = a = X[p] + G[p] @ (A[L[0]] - A[p]); f = m["pied"]; Y = ry(g("l")); Gf = Y @ rx(g("p")) @ rz(g("r")); piv = m["pointe"] if g("p") >= 0 else m["talon"]; t = piv + [g("x"), g("y"), g("z")] + Gf @ (A[f] - piv)
        if m.get("libre"): t = X[p] + G[p] @ (A[f] - A[p] + [g("x"), g("y"), g("z")]); Gf = G[p] @ Gf
        i = L.index(f); V = m["pole"]
        if i == 3: # patte à trois segments : canon orienté en partie par l'élan de la jambe
            h = L[2]; r0 = A[f] - A[L[0]]; d = t - a; s0 = math.atan2(r0[2], -r0[1]); s1 = math.atan2(d[2], max(-d[1], .15 * s.H)); mm = -(s1 - s0) / RAD * m.get("suit", .5) + g("m") + g("p") * m.get("leve", .35); Gm = Y @ rx(mm) ; c = t - Gm @ (A[f] - A[h]); G[h] = Gm
        else: c = t
        b0 = A[L[1]] - A[L[0]]; c0 = (A[L[2]] if i == 3 else A[f]) - A[L[1]]; l1, l2 = np.linalg.norm(b0), np.linalg.norm(c0); d = c - a; D = np.linalg.norm(d); M = (l1 + l2) * .997; ex = max(0., D - M); mi = abs(l1 - l2) * 1.02 + .02 * (l1 + l2)
        if D > M: c = a + d * (M / D); D = M
        elif D < mi: c = a + d * (mi / max(D, 1e-6)); D = mi
        u = (c - a) / D; pl = axe(u, g("k")) @ (Y if m.get("vrille", True) else np.eye(3)) @ G[p] @ V; pl = pl - u * (pl @ u); nl = np.linalg.norm(pl); pl = pl / nl if nl > 1e-4 else np.array([1., 0, 0]); ca = (l1 * l1 + D * D - l2 * l2) / (2 * l1 * D); ca = min(1, max(-1, ca)); kx = a + u * l1 * ca + pl * l1 * math.sqrt(max(0, 1 - ca * ca))
        n = np.cross(u, pl); u0 = b0 + c0; p0 = V - u0 * (V @ u0) / (u0 @ u0); n0 = np.cross(u0, p0); G[L[0]] = rep(kx - a, n) @ rep(b0, n0).T; G[L[1]] = rep(c - kx, n) @ rep(c0, n0).T; X[L[1]] = kx
        if i == 3: X[L[2]] = c; X[f] = c + G[L[2]] @ (A[f] - A[L[2]])
        else: X[f] = c
        G[f] = Gf
        for o in L[i + 1:]:
            fl = math.exp(-(g("y") / (.03 * s.H)) ** 2); G[o] = Y @ rx(g("p") * (1 - fl) if g("p") > 0 else g("p")) @ rx(g("o")) @ rz(g("r")) if not m.get("libre") else Gf @ rx(g("o")); X[o] = X[f] + Gf @ (A[o] - A[f])
        return ex
    def _bras(s, m, q, G, X):
        """bf avant (90 devant, 180 en l'air), ba écart, bc coude, bv coude vers dehors, bp paume, bw poignet, bd doigts, ep épaule haute, epf épaule avant."""
        g = lambda c: q.get(m["n"] + "." + c, 0.); L = m["os"]; A = s.A; cl, u_, l_, h_ = L[:4]; sg = 1. if A[h_][0] > 0 else -1.; p = s.par[cl]; T = G[p]; X[cl] = X[p] + T @ (A[cl] - A[p]); G[cl] = T @ rz(g("ep") * sg) @ ry(-g("epf") * sg); X[u_] = a = X[cl] + G[cl] @ (A[u_] - A[cl])
        U = T @ rx(-g("bf")) @ rz(g("ba") * sg); d = U @ np.array([0, -1., 0]); n = axe(d, g("bv") * -sg) @ (U @ np.array([-1., 0, 0])); l = axe(n, g("bc")) @ d; d0 = A[l_] - A[u_]; l0 = A[h_] - A[l_]; nr = m.get("n0"); nr = np.cross(d0, [0, 0, 1.]) if nr is None else nr
        k = g("ik"); cib = np.array([g("x"), g("y"), g("z")])
        if g("prise") > 1e-3: # seconde main sur l'arme tenue par l'autre
            b = m["autre"]; k = g("prise"); hb = b["os"][3]
            if hb not in G: s._bras(b, q, G, X)
            cib = X[hb] + G[hb] @ (np.asarray(m["point"], float) - A[hb]) - T @ np.asarray(m.get("creux", (0, 0, 0)), float)
        if k > 1e-3:
            l1, l2 = np.linalg.norm(d0), np.linalg.norm(l0); fk = a + d * l1 + l * l2; c = fk + k * (cib - fk); e = c - a; D = min(max(np.linalg.norm(e), abs(l1 - l2) * 1.05 + .01), (l1 + l2) * .998); w = e / np.linalg.norm(e); pl = a + d * l1 - a; pl = axe(w, g("kv") * -sg) @ (pl - w * (pl @ w)); pl = pl / max(np.linalg.norm(pl), 1e-6); ca = (l1 * l1 + D * D - l2 * l2) / (2 * l1 * D); ca = min(1, max(-1, ca)); kx = w * l1 * ca + pl * l1 * math.sqrt(1 - ca * ca); d = norm(kx); l = norm(w * D - kx); n1 = np.cross(d, l); n = n1 / np.linalg.norm(n1) if np.linalg.norm(n1) > .02 else n
        G[u_] = rep(d, n) @ rep(d0, nr).T; F = rep(l, n) @ rep(l0, nr).T; G[l_] = axe(l, g("bp") * -sg * .5) @ F; G[h_] = axe(l, g("bp") * -sg) @ F; X[l_] = a + G[u_] @ d0; X[h_] = X[l_] + G[l_] @ l0; h0 = s.Q[h_] - A[h_]; cx = np.cross(h0, m["paume"]); cx /= np.linalg.norm(cx); G[h_] = G[h_] @ axe(cx, g("bw")) @ axe(np.asarray(m["paume"], float), g("bi") * sg)
        so = m.get("sol")
        if so is not None and "_sol" not in q: # la main ne traverse jamais le sol : poignet remonté par cinématique inverse, paume couchée
            if X[h_][1] < so:
                q2 = dict(q); q2.update({"_sol": 1, m["n"] + ".ik": 1., m["n"] + ".prise": 0., m["n"] + ".x": X[h_][0], m["n"] + ".y": so, m["n"] + ".z": X[h_][2]}); s._bras(m, q2, G, X)
            v = G[h_] @ h0 * m.get("bout", 2.); 
            if X[h_][1] + v[1] < .03 * s.H * .4:
                L_ = np.linalg.norm(v); hz = np.array([v[0], 0, v[2]]); nh = np.linalg.norm(hz); hz = hz / nh if nh > .05 * L_ else norm(G[h_] @ np.asarray(m["paume"], float) * [-1, 0, -1] + [0, 0, 1e-6]); sy = min(.98, max(-.98, (.012 * s.H - X[h_][1]) / L_)); G[h_] = entre(v, hz * math.sqrt(1 - sy * sy) + np.array([0, sy, 0])) @ G[h_]
            if "_sol" in q: return 0.
        c = g("bd")
        for i, o in enumerate(L[4:]):
            pa = s.par[o]; X[o] = X[pa] + G[pa] @ (A[o] - A[pa]); ax, k0 = m.get("doigts", {}).get(o, (cx, 75.)); G[o] = G[pa] @ axe(ax, c * k0)
        return 0.
    # --- clés
    def cles(s, K, D=None, boucle=False, vie=0., g=0):
        """K : [(temps, {canal: valeur})]. Chaque clé ne dit que ce qui change ; '=' : retour à la pose donnée."""
        q = dict(s.base); T, L = [], []
        for t, d in K:
            if "=" in d: q = dict(s.base); q.update(d["="] or {})
            q.update({k: v for k, v in d.items() if k != "="}); T.append(t); L.append(dict(q))
        D = D or T[-1]; C = sorted(set().union(*L)); N = int(round(D * IPS)); t = np.arange(N + 1) / IPS; O = {}
        for c in C:
            v = np.array([l.get(c, 0.) for l in L]); r = max((x for k, x in s.retards.items() if c.startswith(k)), default=0.)
            if np.ptp(v) < 1e-9: O[c] = np.full(N + 1, v[0]); continue
            if boucle: u = np.array([x for x in T if x < D - 1e-6]); w = v[:len(u)]; uu = np.concatenate([u + D * i for i in range(-2, 3)]); ww = np.tile(w, 5); O[c] = PchipInterpolator(uu, ww)(((t - r) % D))
            else: O[c] = PchipInterpolator(np.array(T), v)(np.clip(t - r, T[0], T[-1]))
        F = [{c: O[c][i] for c in C} for i in range(N + 1)]
        if vie:
            for c, a, k, ph in s.souffle:
                for i in range(N + 1): F[i][c] = F[i].get(c, 0.) + vie * a * math.sin(2 * math.pi * (k * i / N + ph)) * (1 if boucle else min(1, i / 8, (N - i) / 8))
        return F
    souffle = ()
    def animer(s, F, boucle=False, vent=(0, 0, 0), fin=None, gele=False):
        """Liste de poses -> rotations globales et positions, avec ressorts. fin(i, G, X) : correction libre."""
        R = [s.resoudre(q) for q in F]; n = len(R)
        if fin: [fin(i, *r) for i, r in enumerate(R)]
        for c in s.ressorts: s._ressort(c, R, F, boucle, np.asarray(vent, float))
        return R
    def _ressort(s, c, R, F, boucle, vent):
        """Chaîne souple : dict(os [...], raide, frein, gravite, col fonction(P, G, X)->P, vent)."""
        L = c["os"]; par = s.par[L[0]]; A = s.A; n = len(R); m = len(L); l = [np.linalg.norm(s.Q[o] - A[o]) for o in L]; dt = 1 / IPS / 3
        for i in range(m - 1): l[i] = np.linalg.norm(A[L[i + 1]] - A[L[i]])
        de = [(A[L[i + 1]] if i < m - 1 else s.Q[L[i]]) - A[L[i]] for i in range(m)]; kr = np.linspace(c.get("raide", 60.), c.get("raide2", c.get("raide", 60.) * .35), m); fr = c.get("frein", 4.); gr = np.array([0, -c.get("gravite", 0.), 0]); ve = vent * c.get("vent", 1.)
        def cible(r): # pose clé de la chaîne : positions voulues
            G, X = r; P = [X[par] + G[par] @ (A[L[0]] - A[par])]
            for i, o in enumerate(L): P.append(P[-1] + G[o] @ de[i])
            return np.array(P)
        C = [cible(r) for r in R]; P = C[0].copy(); Vt = np.zeros_like(P); seq = list(range(n - 1)) * 3 + list(range(n)) if boucle else [0] * 45 + list(range(n)); deb = len(seq) - n; prec = C[0]; rng = np.random.default_rng(len(L) + int(abs(A[L[0]][0]) * 100)); 
        for k, i in enumerate(seq):
            cb = C[i]
            for sub in range(3):
                b = prec + (cb - prec) * ((sub + 1) / 3); P[0] = b[0]
                for j in range(1, m + 1):
                    # raideur relative : la direction voulue suit le segment précédent déjà dévié
                    v0 = b[j] - b[j - 1]; 
                    if j > 1: v0 = entre(b[j - 1] - b[j - 2], P[j - 1] - P[j - 2]) @ v0
                    ac = (P[j - 1] + v0 - P[j]) * kr[j - 1] + gr + ve * (.6 + .4 * math.sin(k * .37 + j)) - Vt[j] * fr; Vt[j] += ac * dt; q = P[j] + Vt[j] * dt
                    if "col" in c: q = c["col"](q, *R[i])
                    e = q - P[j - 1]; q = P[j - 1] + e * (l[j - 1] / max(np.linalg.norm(e), 1e-9)); Vt[j] = (q - P[j]) / dt; P[j] = q
            prec = cb
            if k >= deb:
                G, X = R[i]; X[L[0]] = P[0].copy()
                M = np.eye(3)
                for j, o in enumerate(L): g0 = G[o]; G[o] = entre(g0 @ de[j], P[j + 1] - P[j]) @ g0; X[o] = P[j].copy()
                s._suite(L, G, X)
    def _suite(s, L, G, X):
        """Les os accrochés à la chaîne suivent."""
        done = set(L)
        for n in s.noms:
            if s.par[n] in done and n not in done: p = s.par[n]; X[n] = X[p] + G[p] @ (s.A[n] - s.A[p]); done.add(n)

def pas_bipede(D, L, app, haut, dec=.5, tal=-16., pou=38., N=None, larg=0., genou=0., noms=("jg", "jd"), traine=(0, 0)):
    """Trajectoires des pieds d'une démarche sur place. L : distance parcourue pendant l'appui. Renvoie poses, vitesse, instants de pas."""
    N = N or int(round(D * IPS)); F = [dict() for _ in range(N + 1)]; P = []
    for s, (n, o) in enumerate(zip(noms, (0., dec))):
        tr = traine[s]
        for i in range(N + 1):
            u = (i / N + o) % 1.; f = F[i]; sg = 1 if s == 0 else -1
            if u < app: x = u / app; z = L / 2 - L * x; y = 0.; p = tal * (1 - sm(0, .16, x)) + pou * sm(.62, 1., x) ** 1.3
            else: x = (u - app) / (1 - app); e = x * x * (3 - 2 * x) * .6 + x * .4; z = -L / 2 + L * e; y = haut * (1 - .8 * tr) * math.sin(math.pi * min(1, x * 1.06)) ** 1.1 * (1.15 - .4 * x) if x < .943 else 0.; p = pou * (1 - sm(0, .55, x)) * (1 - tr) + pou * .5 * tr + tal * sm(.6, 1, x) * (1 - tr)
            f[n + ".z"] = z; f[n + ".y"] = max(0., y); f[n + ".p"] = float(p); f[n + ".x"] = -larg * sg; f[n + ".k"] = genou * sg
        P.append(((1 - o) % 1.) * D)
    return F, L / (app * D), sorted(P)

# --- écriture ------------------------------------------------------------------------------------------------------------
def boucles_bpy(m):
    """Normales et tangentes de Blender (mikktspace), coin par coin : exactement celles de la cuisson."""
    bpy = bpy_(); ob = vers_bpy(m, "t", m.U); me = ob.data; me.calc_tangents(uvmap="uv"); n = len(me.loops); N = np.empty(n * 3, np.float32); T = np.empty(n * 3, np.float32); S = np.empty(n, np.float32); me.loops.foreach_get("normal", N); me.loops.foreach_get("tangent", T); me.loops.foreach_get("bitangent_sign", S); bpy.data.objects.remove(ob, do_unlink=True); return G(N.reshape(-1, 3)), G(T.reshape(-1, 3)), S
def ecrire_glb(nom, m, W, rig, clips, fiche, mains, dos=None):
    """clips : nom -> dict(R images, boucle, impacts, pas, vitesse). m.U requis."""
    d = dos or SORTIE; os.makedirs(d + "/modeles/persos", exist_ok=True); os.makedirs(d + "/data/persos", exist_ok=True); Nn, Tg, Sg = boucles_bpy(m); vi = m.T.ravel(); uv = m.U.reshape(-1, 2); k = np.concatenate([vi[:, None].astype(float), np.round(uv, 6), np.round(Nn, 2), np.round(Tg, 1), Sg[:, None]], 1); _, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); I = inv.ravel(); j, w = quatre(W[vi[ix]]); buf = bytearray(); vw, ac = [], []
    # ordre des sommets selon leur premier usage : meilleur cache
    o = np.full(len(ix), -1); seq = np.unique(I, return_index=True)[1].argsort(); o[seq] = np.arange(len(ix)); I = o[I]; ix = ix[seq]; j, w = j[seq], w[seq]
    def add(a, ct, ty, tg=None, mm=False):
        while len(buf) % 4: buf.append(0)
        a = np.ascontiguousarray(a); vw.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, **({"target": tg} if tg else {}))); buf.extend(a.tobytes()); z = dict(bufferView=len(vw) - 1, componentType=ct, count=len(a), type=ty)
        if mm: z.update(min=np.atleast_1d(a.min(0)).tolist(), max=np.atleast_1d(a.max(0)).tolist())
        ac.append(z); return len(ac) - 1
    noms = rig.noms; nodes = []
    for b in noms:
        p = rig.par[b]; z = dict(name=b, translation=[round(float(v), 6) for v in (rig.A[b] - (rig.A[p] if p else 0))]); ch = [noms.index(c) for c in noms if rig.par[c] == b]
        if ch: z["children"] = ch
        nodes.append(z)
    ibm = np.tile(np.eye(4), (len(noms), 1, 1)); ibm[:, 3, :3] = -np.array([rig.A[b] for b in noms]); T4 = np.concatenate([norm(Tg[ix]), Sg[ix][:, None]], 1); idx = I.astype("<u4" if len(ix) > 65535 else "<u2")
    a = dict(POSITION=add(m.V[vi[ix]].astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=add(norm(Nn[ix]).astype("<f4"), 5126, "VEC3", 34962), TANGENT=add(T4.astype("<f4"), 5126, "VEC4", 34962), TEXCOORD_0=add(np.stack([uv[ix][:, 0], 1 - uv[ix][:, 1]], 1).astype("<f4"), 5126, "VEC2", 34962), JOINTS_0=add(j.astype("<u2"), 5123, "VEC4", 34962), WEIGHTS_0=add(w.astype("<f4"), 5126, "VEC4", 34962)); ii = add(idx, 5125 if idx.dtype.itemsize == 4 else 5123, "SCALAR", 34963); ib = add(ibm.astype("<f4").reshape(-1, 16), 5126, "MAT4"); nodes.append(dict(name=nom, mesh=0, skin=0)); an = []; info = {}
    for cn, c in clips.items():
        R = c["R"]; n = len(R); ti = add((np.arange(n) / IPS).astype("<f4"), 5126, "SCALAR", None, True); sa, chn = [], []
        for bi, b in enumerate(noms):
            p = rig.par[b]; Qs = []; pr = None
            for G_, X_ in R:
                q = quat(G_[p].T @ G_[b] if p else G_[b])
                if pr is not None and pr @ q < 0: q = -q
                Qs.append(q); pr = q
            Qs = np.array(Qs)
            if np.abs(Qs - Qs[0]).max() < 1e-4 and c.get("alleger", True): s_t, val = add(np.array([0.], "<f4"), 5126, "SCALAR", None, True), Qs[:1]
            else: s_t, val = ti, Qs
            sa.append(dict(input=s_t, output=add(val.astype("<f4"), 5126, "VEC4"), interpolation="LINEAR")); chn.append(dict(sampler=len(sa) - 1, target=dict(node=bi, path="rotation")))
            if not p or b in c.get("deplace", ()): X0 = np.array([X_[b] - (X_[p] if p else 0) if not p else G_[p].T @ (X_[b] - X_[p]) for G_, X_ in R]); sa.append(dict(input=ti, output=add(X0.astype("<f4"), 5126, "VEC3"), interpolation="LINEAR")); chn.append(dict(sampler=len(sa) - 1, target=dict(node=bi, path="translation")))
        an.append(dict(name=cn, samplers=sa, channels=chn)); info[cn] = dict(duree=round((n - 1) / IPS, 3), boucle=bool(c.get("boucle")), impacts=[round(x, 3) for x in c.get("impacts", [])], pas=[round(x, 3) for x in c.get("pas", [])], **({"vitesse": round(c["vitesse"], 2)} if "vitesse" in c else {}))
    js = dict(asset=dict(version="2.0", generator="thor/outils/bestiaire"), scene=0, scenes=[dict(nodes=[0, len(noms)])], nodes=nodes, meshes=[dict(name=nom, primitives=[dict(attributes=a, indices=ii, material=0)])], materials=[dict(name=nom)], skins=[dict(inverseBindMatrices=ib, joints=list(range(len(noms))), skeleton=0)], accessors=ac, bufferViews=vw, buffers=[dict(byteLength=len(buf))], animations=an)
    x = json.dumps(js, separators=(",", ":")).encode(); x += b" " * (-len(x) % 4)
    while len(buf) % 4: buf.append(0)
    js["buffers"][0]["byteLength"] = len(buf)
    f = d + "/modeles/persos/" + nom + ".glb"; open(f, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(x) + len(buf)) + struct.pack("<II", len(x), 0x4E4F534A) + x + struct.pack("<II", len(buf), 0x004E4942) + buf)
    fi = dict(taille=fiche["taille"], tris=len(m.T), sommets=len(ix), os=mains, anims=info, **{k: v for k, v in fiche.items() if k != "taille"}); json.dump(fi, open(d + "/data/persos/" + nom + ".json", "w"), indent=1, ensure_ascii=False)
    print("%s : %d triangles, %d sommets, %d os, %d clips, %.1f Mo, bassin abaissé au plus de %.3f m" % (nom, len(m.T), len(ix), len(noms), len(clips), os.path.getsize(f) / 1e6, rig.trop), flush=True)
def centrer(V, p, d, r, ep=None, n=3):
    """Recale une articulation au milieu du membre : centre de la boîte des sommets dans une tranche perpendiculaire à d, rayon r."""
    p = np.asarray(p, float); d = norm(np.asarray(d, float)); ep = ep or r * .25
    for _ in range(n):
        q = V - p; h = q @ d; k = (np.abs(h) < ep) & (np.linalg.norm(q - h[:, None] * d, axis=1) < r)
        if k.sum() < 6: return p
        S = q[k] - h[k][:, None] * d; p = p + (np.percentile(S, 4, 0) + np.percentile(S, 96, 0)) / 2
    return p
def source(nom, taille=None, tourne=0.):
    """Modèle haute définition du développeur, soudé ; U coin par coin. taille : hauteur totale voulue."""
    z = np.load(TMP + "/" + nom + ".npz"); V = z["V"].astype(np.float64); V = V @ ry(tourne).T; V[:, 1] -= V[:, 1].min(); k = taille / V[:, 1].max() if taille else 1.; m = Mail(V * k, z["T"], z["U"]); V2, T2 = m.V, m.T
    q = np.round(V2 / (k * 2e-6)).astype(np.int64); _, ix, inv = np.unique(q, axis=0, return_index=True, return_inverse=True); t = inv.ravel()[T2]; g = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2]); return Mail(V2[ix], t[g], m.U[g])
def boucher(m, ici=None):
    """Ferme les trous d'un maillage coupé."""
    bpy_(); import bmesh; ob = vers_bpy(m); b = bmesh.new(); b.from_mesh(ob.data); k = np.ones(len(m.V), bool) if ici is None else ici(m.V); bon = [k[e.verts[0].index] and k[e.verts[1].index] for e in b.edges]; bmesh.ops.holes_fill(b, edges=[e for e, q in zip(b.edges, bon) if e.is_boundary and q], sides=0); bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 3]); b.to_mesh(ob.data); b.free(); o = de_bpy(ob); bpy_().data.objects.remove(ob, do_unlink=True); return o
def moyen(nom, n=240000):
    """Version intermédiaire du modèle source (échelle d'origine), gardée en cache : évite de décimer deux millions de triangles à chaque essai."""
    f = TMP + "/%s_moyen.npz" % nom
    if not os.path.exists(f): m = decimer(Mail(*(lambda s: (s.V, s.T))(source(nom))), n); np.savez(f, V=m.V, T=m.T)
    z = np.load(f); return Mail(z["V"], z["T"])
