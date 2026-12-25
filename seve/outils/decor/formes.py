"""Formes du décor en numpy : pierres, feuillages, balayages, export GLB. Repère Godot (Y en haut)."""
import json, struct, numpy as np
from functools import lru_cache
V = lambda *a: np.array(a, float)
def nrm(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
class M:
    """Maillage : P positions, N normales, C couleur (a = mousse), U uv, W (lueur, force du veinage), T triangles."""
    def __init__(s, P, N, C, T, U=None, W=None):
        n = len(P); s.P = np.asarray(P, float); s.N = nrm(np.asarray(N, float)); s.T = np.asarray(T, int)
        C = np.asarray(C, float); C = np.broadcast_to(C, (n, C.shape[-1])).copy()
        if C.shape[1] == 3: C = np.c_[C, np.zeros(n)]
        s.C = C; s.U = np.zeros((n, 2)) if U is None else np.asarray(U, float); s.W = np.zeros((n, 2)) if W is None else np.broadcast_to(np.asarray(W, float), (n, 2)).copy()
    def copie(s): return M(s.P.copy(), s.N.copy(), s.C.copy(), s.T.copy(), s.U.copy(), s.W.copy())
    def bouge(s, t=(0, 0, 0), ry=0.0, e=1.0, R=None):
        m = s.copie(); c, k = np.cos(ry), np.sin(ry); Q = np.array([[c, 0, k], [0, 1, 0], [-k, 0, c]])
        if R is not None: Q = Q @ R
        e = np.broadcast_to(np.asarray(e, float), (3,)); m.P = (m.P * e) @ Q.T + np.asarray(t, float); m.N = nrm((m.N / e) @ Q.T); return m
def joint(l):
    l = [m for m in l if m is not None and len(m.P)]; o = np.cumsum([0] + [len(m.P) for m in l])
    r = M(np.concatenate([m.P for m in l]), np.concatenate([m.N for m in l]), np.concatenate([m.C for m in l]), np.concatenate([m.T + k for m, k in zip(l, o)]), np.concatenate([m.U for m in l]), np.concatenate([m.W for m in l])); return r
@lru_cache(None)
def ico(n):
    t = (1 + 5 ** .5) / 2
    p = [(-1,t,0),(1,t,0),(-1,-t,0),(1,-t,0),(0,-1,t),(0,1,t),(0,-1,-t),(0,1,-t),(t,0,-1),(t,0,1),(-t,0,-1),(-t,0,1)]
    f = [(0,11,5),(0,5,1),(0,1,7),(0,7,10),(0,10,11),(1,5,9),(5,11,4),(11,10,2),(10,7,6),(7,1,8),(3,9,4),(3,4,2),(3,2,6),(3,6,8),(3,8,9),(4,9,5),(2,4,11),(6,2,10),(8,6,7),(9,8,1)]
    p = [np.array(q) / np.linalg.norm(q) for q in p]
    for _ in range(n):
        d = {}; g = []
        def mi(a, b):
            k = (min(a, b), max(a, b))
            if k not in d: q = p[a] + p[b]; p.append(q / np.linalg.norm(q)); d[k] = len(p) - 1
            return d[k]
        for a, b, c in f: x, y, z = mi(a, b), mi(b, c), mi(c, a); g += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        f = g
    return np.array(p), np.array(f)[:, ::-1]   # sens horaire vu de dehors : corrigé à l'export
@lru_cache(None)
def geo(f=3):
    """Icosphère de fréquence f (20·f² triangles)."""
    v, t = ico(0); P = []; T = []; idx = {}
    def pt(q): k = tuple(np.round(q, 6)); (idx.__setitem__(k, len(P)), P.append(q)) if k not in idx else None; return idx[k]
    for a, b, c in t:
        g = {}
        for i in range(f + 1):
            for j in range(f + 1 - i): q = (v[a]*(f - i - j) + v[b]*i + v[c]*j)/f; g[i, j] = pt(q/np.linalg.norm(q))
        for i in range(f):
            for j in range(f - i):
                T.append((g[i, j], g[i+1, j], g[i, j+1]))
                if i + j < f - 1: T.append((g[i+1, j], g[i+1, j+1], g[i, j+1]))
    return np.array(P), np.array(T)
def bruit(p, f=1.0, g=0):
    """Bruit lisse à somme de sinus, suffisant pour des nuances et des bosses."""
    r = np.random.default_rng(g); s = 0
    for k in range(7):
        d = r.normal(size=p.shape[-1]); d *= f * (1 + .45 * k) / np.linalg.norm(d); s = s + np.sin(p @ d * 2.2 + r.random() * 7) / (1 + .35 * k)
    return s / 3.2
def pierre(rng, r=(1, 1, 1), couleur=(.55, .53, .5), n=2, cotes=8, dur=13, mousse=1.0):
    """Bloc rocheux à grandes facettes et arêtes rondes. r = demi-tailles x, hauteur totale, z ; posé au sol."""
    az = np.linspace(0, 2*np.pi, cotes, endpoint=False) + rng.normal(0, .22, cotes); el = rng.uniform(-.05, .38, cotes)
    pl = [V(np.cos(a)*np.cos(e), np.sin(e), np.sin(a)*np.cos(e)) for a, e in zip(az, el)]; h = list(rng.uniform(.8, 1.02, cotes))
    pl += [nrm(V(rng.normal(0, .13), 1, rng.normal(0, .13)))]; h += [.86]
    for _ in range(3): a = rng.random()*6.28; pl.append(nrm(V(np.cos(a), rng.uniform(.8, 1.3), np.sin(a)))); h.append(rng.uniform(.86, .98))
    pl += [V(0, -1, 0)]; h += [1]
    A = np.array(pl) / np.array(h)[:, None]; d, T = geo(3) if n == 3 else ico(n)
    k = np.maximum(d @ A.T, 0); s = (k ** dur).sum(1) ** (-1 / dur); p = d * s[:, None]
    g = (np.maximum(p @ A.T, 0) ** (dur - 1)) @ A; N = nrm(g)
    p = p + N * (.02 * bruit(p, 3, rng.integers(99)))[:, None]
    face = (np.maximum(p @ A.T, 0) ** 40); face /= face.sum(1, keepdims=True); teinte = face @ rng.uniform(.88, 1.12, len(A))
    e = V(r[0], r[1] / 1.55, r[2]); P = p * e; P[:, 1] += e[1] * .55
    hh = np.clip(P[:, 1] / r[1], 0, 1); c = np.array(couleur)[None] * (teinte * (.62 + .5 * hh ** .8))[:, None]
    c = c * (1 + np.stack([.05 * (1 - hh), 0 * hh, -.05 * (1 - hh)], 1))
    return M(P, N / e, np.c_[c, np.full(len(P), mousse)], T, P[:, [0, 1]])
def tube(chemin, rayons, seg=10, lobes=None, couleur=(.4, .28, .2), bout=True, lueur=0.0, veine=1.0, uvk=1.0):
    """Balayage le long d'un chemin (k,3). lobes(t, angle) multiplie le rayon."""
    c = np.asarray(chemin, float); k = len(c); r = np.asarray(rayons, float); tg = nrm(np.gradient(c, axis=0)); 
    u = np.cross(tg[0], V(0, 0, 1) if abs(tg[0][2]) < .8 else V(1, 0, 0)); u = nrm(u); X = []; Y = []
    for i in range(k): u = nrm(u - tg[i] * (u @ tg[i])); X.append(u); Y.append(np.cross(tg[i], u))
    a = np.linspace(0, 2*np.pi, seg + 1); t = np.linspace(0, 1, k); lon = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    X, Y = np.array(X), np.array(Y); R = r[:, None] * (np.ones((k, seg + 1)) if lobes is None else lobes(t[:, None], a[None]))
    P = c[:, None] + R[..., None] * (np.cos(a)[None, :, None] * X[:, None] + np.sin(a)[None, :, None] * Y[:, None])
    da = np.gradient(P, axis=0); db = np.roll(P[:, :-1], -1, 1) - np.roll(P[:, :-1], 1, 1); db = np.concatenate([db, db[:, :1]], 1)
    N = nrm(np.cross(da, db)); s = np.sign((N * (P - c[:, None])).sum()); N *= s if s else 1
    i = np.arange(k - 1)[:, None] * (seg + 1) + np.arange(seg)[None]; i = i.ravel(); T = np.r_[np.c_[i, i+1, i+seg+1], np.c_[i+1, i+seg+2, i+seg+1]]
    C = np.asarray(couleur, float); C = np.broadcast_to(C if C.ndim > 1 else C[None], (k, C.shape[-1]))
    U = np.stack(np.broadcast_arrays(a[None] / 6.2832, lon[:, None] * uvk), -1)
    m = M(P.reshape(-1, 3), N.reshape(-1, 3), np.repeat(C, seg + 1, 0), T, U.reshape(-1, 2), (lueur, veine))
    if bout:
        for e, sg in ((-1, 1), (0, -1)):
            b = np.r_[P[e], c[e][None] + sg * tg[e] * r[e] * .25]; nn = np.tile(sg * tg[e], (seg + 2, 1)); j = np.arange(seg)
            m = joint([m, M(b, nn, C[e][None], np.c_[j, j + 1, np.full(seg, seg + 1)], np.c_[np.zeros(seg + 2), np.full(seg + 2, lon[e] * uvk)], (lueur, veine))])
    return oriente(m)
def oriente(m):
    """Triangles dans le sens des normales (convention : antihoraire vu de dehors)."""
    a, b, c = (m.P[m.T[:, i]] for i in range(3)); s = (np.cross(b - a, c - a) * m.N[m.T].sum(1)).sum(1) < 0
    m.T[s] = m.T[s][:, ::-1]; return m
def courbe(pts, n=10):
    """Catmull-Rom passant par les points."""
    p = np.asarray(pts, float); p = np.r_[[2*p[0]-p[1]], p, [2*p[-1]-p[-2]]]; o = []
    for t in np.linspace(0, len(p) - 3 - 1e-6, n):
        i = int(t); f = t - i; a, b, c, d = p[i:i+4]; o.append(.5 * (2*b + (c-a)*f + (2*a-5*b+4*c-d)*f*f + (3*b-a-3*c+d)*f**3))
    return np.array(o)
def feuilles(P, N, taille, rng, haut, bas, forme="ronde", pend=.5, lueur=0.0, large=.62, var=.09):
    """Vraies petites feuilles (2 ou 4 triangles) posées sur une surface. haut/bas : couleurs selon la hauteur (P.y normalisé fourni par w)."""
    n = len(P); t = rng.normal(size=(n, 3)); t[:, 1] -= pend * 2; t = nrm(t - N * (t * N).sum(1, keepdims=True)); t = nrm(t + N * rng.uniform(.1, .55, (n, 1)))
    s = nrm(np.cross(t, N)); m = np.cross(s, t); L = taille * rng.uniform(.75, 1.25, (n, 1)); l = L * large * .5
    w = np.clip((P[:, 1] - P[:, 1].min()) / max(np.ptp(P[:, 1]), 1e-6), 0, 1)
    if forme == "ronde":
        q = [P - t*L*.45, P - t*L*.12 + s*l + m*L*.1, P - t*L*.12 - s*l + m*L*.1, P + t*L*.25 + s*l*.8 + m*L*.08, P + t*L*.25 - s*l*.8 + m*L*.08, P + t*L*.58 - m*L*.06]; tri = [(0,1,2),(1,3,2),(2,3,4),(3,5,4)]
    else:
        q = [P - t*L*.45, P + s*l + m*L*.12, P - s*l + m*L*.12, P + t*L*.6]; tri = [(0,1,2),(1,3,2)]
    k = len(q); Q = np.stack(q, 1).reshape(-1, 3); base = np.arange(n)[:, None, None] * k; T = (base + np.array(tri)[None]).reshape(-1, 3)
    c = np.asarray(bas) + (np.asarray(haut) - np.asarray(bas)) * (w[:, None] ** 1.1); c = c * (1 + rng.normal(0, var, (n, 1))) * (1 + rng.normal(0, var * .35, (n, 3)))
    bout = np.linspace(.86, 1.1, k)[None, :, None]; c = (c[:, None] * bout).reshape(-1, 3)
    nn = nrm(np.repeat(nrm(N * .9 + m * .14 + V(0, .15, 0)), k, 0)); u = np.tile(np.array([[.5,0],[1,.4],[0,.4],[.9,.7],[.1,.7],[.5,1]] if k == 6 else [[.5,0],[1,.5],[0,.5],[.5,1]]), (n, 1))
    o = M(Q, nn, np.c_[np.clip(c, 0, 1), np.repeat(rng.random(n), k)], T, u, (lueur, 5)); return o     # W.y = 5 : feuille fine, sans ombre portée
def touffes(cs, rs, rng, haut, bas, taille=.3, dens=20, forme="losange", aplat=.9, dedans=1, cache=.35, var=.09, **k):
    """Feuillage : boules sombres à l'intérieur, feuilles sur la surface extérieure de l'union."""
    cs = np.asarray(cs, float); rs = np.asarray(rs, float); o = []; PP = []; NN = []; e = V(1, aplat, 1)
    ymin, ymax = (cs[:, 1] - rs * aplat).min(), (cs[:, 1] + rs * aplat).max()
    for c, r in zip(cs, rs):
        d, T = ico(dedans); p = c + d * e * r * .84 * (1 + .1 * bruit(d, 2.2, rng.integers(99)))[:, None]; w = np.clip((p[:, 1] - ymin) / (ymax - ymin), 0, 1)[:, None]
        cc = np.asarray(bas) * 1.05 + (np.asarray(haut) * .66 - np.asarray(bas) * 1.05) * w; o.append(oriente(M(p, d, np.c_[cc, np.full(len(p), .5)], T)))
        n = int(dens * r * r * 4); k_ = np.arange(n) + .5; ph = np.arccos(1 - 2*k_/n); th = np.pi * (1 + 5**.5) * k_; d = nrm(np.stack([np.cos(th)*np.sin(ph), np.cos(ph), np.sin(th)*np.sin(ph)], 1) + rng.normal(0, .55/np.sqrt(max(n, 1)), (n, 3))); p = c + d * e * r * (1 + .1 * bruit(d, 2.2, 5))[:, None]
        ok = d[:, 1] > -cache * 1.6
        for c2, r2 in zip(cs, rs):
            if c2 is not c: ok &= np.linalg.norm((p - c2) / e, axis=1) > r2 * .97
        PP.append(p[ok]); NN.append(d[ok])
    P = np.concatenate(PP); N = np.concatenate(NN); f = feuilles(P, N, taille, rng, haut, bas, forme, var=var, **k)
    return joint(o + [f])
def poisson(masque, pas, rng, d, essais=30000, r=None):
    """Points espacés de d dans un masque booléen échantillonné (pas px/m) ; renvoie en px/m."""
    y, x = np.nonzero(masque); o = []; idx = rng.permutation(len(x))[:essais]; g = {}
    for i in idx:
        p = ((x[i] + rng.random()) / pas, (y[i] + rng.random()) / pas); c = (int(p[0] / d), int(p[1] / d))
        if all((p[0]-q[0])**2 + (p[1]-q[1])**2 > d*d for a in (-1,0,1) for b in (-1,0,1) for q in g.get((c[0]+a, c[1]+b), ())): g.setdefault(c, []).append(p); o.append(p)
    return np.array(o).reshape(-1, 2)
def glb(chemin, noeuds):
    """Écrit un GLB : {nom: M}. Couleurs écrites en linéaire comme le veut glTF."""
    B = bytearray(); acc = []; vues = []; me = []; no = []
    def add(a, ty, ct, cible, mm=False):
        while len(B) % 4: B.append(0)
        vues.append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes, target=cible)); B.extend(a.tobytes())
        d = dict(bufferView=len(vues) - 1, componentType=ct, count=len(a), type=ty)
        if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        if ct == 5123 and ty == "VEC4": d["normalized"] = True
        acc.append(d); return len(acc) - 1
    for nom, m in noeuds.items():
        m = oriente(m); C = np.clip(m.C, 0, 1); C = np.c_[C[:, :3] ** 2.2, C[:, 3]]
        at = dict(POSITION=add(m.P.astype("<f4"), "VEC3", 5126, 34962, True), NORMAL=add(m.N.astype("<f4"), "VEC3", 5126, 34962), COLOR_0=add((C * 65535).round().astype("<u2"), "VEC4", 5123, 34962), TEXCOORD_0=add(m.U.astype("<f4"), "VEC2", 5126, 34962), TEXCOORD_1=add(m.W.astype("<f4"), "VEC2", 5126, 34962))
        me.append(dict(name=nom, primitives=[dict(attributes=at, indices=add(m.T.astype("<u4").ravel(), "SCALAR", 5125, 34963))])); no.append(dict(name=nom, mesh=len(me) - 1))
    j = json.dumps(dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=list(range(len(no))))], nodes=no, meshes=me, accessors=acc, bufferViews=vues, buffers=[dict(byteLength=len(B))])).encode()
    j += b" " * (-len(j) % 4); B += b"\0" * (-len(B) % 4)
    open(chemin, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(B)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(B), b"BIN\0") + bytes(B))
    open(chemin + ".import", "w").write('''[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://%s"

[params]

nodes/root_type=""
nodes/root_name=""
meshes/ensure_tangents=false
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/force_disable_compression=false
animation/import=false
gltf/naming_version=1
''' % chemin.split("/seve/")[1]) if "/seve/" in chemin else None
def hauteurs(ms, L, H, pas, dens=1.0):
    """Carte de hauteur (max) d'une liste de maillages sur [-L/2,L/2]×[-H/2,H/2]."""
    h = np.zeros((int(H * pas), int(L * pas))); r = np.random.default_rng(1)
    for m in ms:
        a, b, c = (m.P[m.T[:, i]] for i in range(3)); s = np.linalg.norm(np.cross((b - a)[:, [0, 2]], (c - a)[:, [0, 2]])[:, None], axis=1) / 2 if False else np.abs((b-a)[:, 0]*(c-a)[:, 2] - (b-a)[:, 2]*(c-a)[:, 0]) / 2
        n = np.maximum(1, (s * pas * pas * 2.5 * dens).astype(int)); k = np.repeat(np.arange(len(n)), n); u = np.sqrt(r.random(len(k))); v = r.random(len(k))
        p = a[k] * (1 - u)[:, None] + b[k] * (u * (1 - v))[:, None] + c[k] * (u * v)[:, None]
        x = ((p[:, 0] + L/2) * pas).astype(int); y = ((p[:, 2] + H/2) * pas).astype(int); ok = (x >= 0) & (y >= 0) & (x < h.shape[1]) & (y < h.shape[0]); np.maximum.at(h, (y[ok], x[ok]), p[ok, 1])
    return h
def ciel(h, L, H, pas, P, N=None, dirs=12, portee=2.4, pts=6):
    """Part de ciel visible depuis des points, d'après la carte de hauteur."""
    o = np.zeros(len(P))
    for a in np.linspace(0, 2*np.pi, dirs, endpoint=False):
        t = np.zeros(len(P))
        for d in np.geomspace(.12, portee, pts):
            x = ((P[:, 0] + np.cos(a)*d + L/2) * pas).astype(int).clip(0, h.shape[1]-1); y = ((P[:, 2] + np.sin(a)*d + H/2) * pas).astype(int).clip(0, h.shape[0]-1)
            t = np.maximum(t, (h[y, x] - P[:, 1]) / d)
        o += 1 / np.sqrt(1 + np.maximum(t, 0) ** 2)
    return o / dirs
