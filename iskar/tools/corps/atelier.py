"""Atelier des personnages, version 2 : corps MakeHuman, peaux photographiques, mèches de cheveux, vêtements ajustés,
armures découpées dans la forme du corps. Les textures des tenues sont calculées point par point en 3D (aucune couture visible).
Sources CC0 : données MakeHuman (paquet npm ara3d-data), matières ambientCG / Poly Haven (paquet npm aframe-enviropacks)."""
import os, sys, json, gzip, math, time, numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
NPM = os.environ.get("ISKAR_NPM", "/tmp/npm"); MH = NPM + "/ara3d-data/package/assets/"; PBR = NPM + "/aframe-enviropacks/package/asset/"
CAT = json.load(open(MH + "catalog.json"))
from humans.base import BONES, BI, PARENT, Body, start, doigts
from humans.bake import G, skeleton, REF, top4, quat
def sm(a, b, x): t = np.clip((np.asarray(x, np.float32) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def norm(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def rgb(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(np.float32)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055)
def lin(a): return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4).astype(np.float32)
_im = {}
def image(f, mode="RGB", size=None, lineaire=True):
    k = (f, mode, size, lineaire)
    if k not in _im:
        i = Image.open(f).convert(mode); i = i.resize((size, size), Image.LANCZOS) if size else i; a = np.asarray(i, np.float32)[::-1] / 255
        if lineaire: a = np.concatenate([lin(a[..., :3]), a[..., 3:]], -1) if a.ndim == 3 else a
        _im[k] = a
    return _im[k]

# --- Paquets MakeHuman ---------------------------------------------------------------------------------------------
def paquet(f):
    b = gzip.open(MH + f).read(); n = int.from_bytes(b[4:8], "little"); d = json.loads(b[8:8 + n].decode().rstrip("\0 ")); o = 8 + n; r = {}
    for a in d["arrays"]: t = dict(Uint32Array="<u4", Float32Array="<f4", Uint8Array="u1", Uint16Array="<u2", Int32Array="<i4", Int16Array="<i2")[a["type"]]; r[a["name"]] = np.frombuffer(b, t, a["length"], o + a["offset"])
    return d["meta"], r
class Piece:
    """Morceau de personnage : sommets, triangles, uv par coin, poids, et sa matière (tableaux dans l'espace uv)."""
    def __init__(s, nom, V, T, UV, W, mat=None, alpha=False, texel=1., peau=0., tris=None): s.nom, s.V, s.T, s.UV, s.W, s.mat, s.alpha, s.texel, s.peau, s.tris = nom, np.asarray(V, np.float64), np.asarray(T, int), np.asarray(UV, np.float64), W, mat, alpha, texel, peau, tris; s.flotte = np.zeros(len(V))
def ajuste(b, f, nom, **k):
    """Pose un vêtement, une coiffure ou un accessoire MakeHuman sur le corps."""
    m, a = paquet(f); R = a["refs"].reshape(-1, 3).astype(int); w = a["weights"].reshape(-1, 3); o = a["offsets"].reshape(-1, 3); ax = [0, 2, 1]
    s = [abs(b.V[q[0]][ax[i]] - b.V[q[1]][ax[i]]) / q[2] for i, q in enumerate(m["scale"])]
    P = (b.V[R] * w[..., None]).sum(1); P[:, 0] += o[:, 0] * s[0]; P[:, 1] -= o[:, 2] * s[2]; P[:, 2] += o[:, 1] * s[1]
    W = (b.W[R] * np.abs(w)[..., None]).sum(1); W /= W.sum(1, keepdims=True); T, U = [], []; i = 0; fv, fu, uv = a["faceVerts"].astype(int), a["faceUVs"].astype(int), a["uvs"].reshape(-1, 2)
    for n in a["faceSizes"].astype(int).tolist():
        for q in range(1, n - 1): T.append((fv[i], fv[i + q], fv[i + q + 1])); U.append((uv[fu[i]], uv[fu[i + q]], uv[fu[i + q + 1]]))
        i += n
    p = Piece(nom, P, T, U, W, **k); p.cache = a.get("deleteVerts", np.zeros(0, int)).astype(int); return p
def ref(sorte, i): return next(x for x in CAT[sorte] if x["id"] == i)

# --- Maillage --------------------------------------------------------------------------------------------------------
def compacte(p):
    u, inv = np.unique(p.T, return_inverse=True); p.T = inv.reshape(-1, 3); p.V = p.V[u]; p.W = p.W[u]; p.flotte = p.flotte[u]; return p
def normales(V, T):
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N = np.zeros_like(V); [np.add.at(N, T[:, i], n) for i in range(3)]; return norm(N)
def normales_soudees(V, T):
    k = np.round(V, 5); u, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel(); n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N = np.zeros((len(u), 3)); [np.add.at(N, inv[T[:, i]], n) for i in range(3)]; return norm(N)[inv]
def corps(b, garde, nom="peau", **k):
    """Partie du corps : garde(V) booléen par sommet."""
    g = garde(b.V); T, U = [], []
    for i in b.body_faces:
        f = b.faces[i]
        if all(g[v] for v in f):
            for q in range(1, len(f) - 1): T.append((f[0], f[q], f[q + 1])); U.append((b.fuv[i][0], b.fuv[i][q], b.fuv[i][q + 1]))
    return compacte(Piece(nom, b.V, T, U, b.W, **k))
def subdivise(p, courbe=True):
    """Triangles partagés en quatre ; sommets recourbés vers la surface lisse (points de Phong)."""
    N = normales_soudees(p.V, p.T); T, V, W = p.T, p.V, p.W; e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); inv = inv.ravel(); n = len(T); a, b = V[u[:, 0]], V[u[:, 1]]; m = (a + b) / 2
    if courbe: pa = m - ((m - a) * N[u[:, 0]]).sum(1, keepdims=True) * N[u[:, 0]]; pb = m - ((m - b) * N[u[:, 1]]).sum(1, keepdims=True) * N[u[:, 1]]; m = m * .25 + (pa + pb) * .375
    k = len(V); ab, bc, ca = k + inv[:n], k + inv[n:2 * n], k + inv[2 * n:]; U = p.UV; uab, ubc, uca = (U[:, 0] + U[:, 1]) / 2, (U[:, 1] + U[:, 2]) / 2, (U[:, 2] + U[:, 0]) / 2
    p.T = np.concatenate([np.stack(x, 1) for x in ((T[:, 0], ab, ca), (ab, T[:, 1], bc), (ca, bc, T[:, 2]), (ab, bc, ca))]); p.UV = np.concatenate([np.stack(x, 1) for x in ((U[:, 0], uab, uca), (uab, U[:, 1], ubc), (uca, ubc, U[:, 2]), (uab, ubc, uca))])
    p.V = np.concatenate([V, m]); p.W = np.concatenate([W, (W[u[:, 0]] + W[u[:, 1]]) / 2]); p.flotte = np.concatenate([p.flotte, (p.flotte[u[:, 0]] + p.flotte[u[:, 1]]) / 2]); return p
def coupe(p, d, jeter=True):
    """Coupe net le long de d = 0 (garde d < 0 si jeter). Renvoie aussi d aux nouveaux sommets."""
    V, W, fl = [list(x) for x in (p.V, p.W, p.flotte)]; D = list(d); m = {}; T, U = [], []
    def mil(i, j):
        k = (min(i, j), max(i, j))
        if k not in m: t = D[i] / (D[i] - D[j]); m[k] = (len(V), i); V.append(V[i] * (1 - t) + V[j] * t); W.append(W[i] * (1 - t) + W[j] * t); fl.append(fl[i] * (1 - t) + fl[j] * t); D.append(0.)
        v = m[k][0]; t = D[i] / (D[i] - D[j]); return v, t
    for t, u in zip(p.T, p.UV):
        s = [D[i] < 0 for i in t]
        if all(s) or (not any(s) and not jeter): T.append(tuple(t)); U.append(u); continue
        if not any(s): continue
        A, B = [], []
        for i in range(3):
            j = (i + 1) % 3; (A if s[i] else B).append((t[i], u[i]))
            if s[i] != s[j]: v, q = mil(t[i], t[j]); uv = u[i] * (1 - q) + u[j] * q; A.append((v, uv)); B.append((v, uv))
        for L in ((A,) if jeter else (A, B)):
            for q in range(1, len(L) - 1): T.append((L[0][0], L[q][0], L[q + 1][0])); U.append((L[0][1], L[q][1], L[q + 1][1]))
    p.V, p.W, p.flotte, p.T, p.UV = np.array(V), np.array(W), np.array(fl), np.array(T, int).reshape(-1, 3), np.array(U).reshape(-1, 3, 2); D = np.array(D); u, inv = np.unique(p.T, return_inverse=True); compacte(p); return D[u]
def lisse(V, T, n, f=.5, fixe=None):
    k = np.round(V, 5); u, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel(); e = np.unique(np.sort(np.concatenate([inv[T[:, [0, 1]]], inv[T[:, [1, 2]]], inv[T[:, [2, 0]]]]), 1), axis=0); X = np.zeros((len(u), 3)); X[inv] = V; c = np.bincount(e.ravel(), minlength=len(u))[:, None]
    for _ in range(n):
        S = np.zeros_like(X); np.add.at(S, e[:, 0], X[e[:, 1]]); np.add.at(S, e[:, 1], X[e[:, 0]]); X = X + f * (S / np.maximum(c, 1) - X)
    return X[inv]
def plaque(b, nom, champ, ep=.010, biseau=.006, marge=.05, zone=None, sub=2, bosse=None, lissage=6, pose=.003, tris=600, **k):
    """Plaque d'armure : zone champ(V) < 0 du corps, soulevée de ep avec un bord biseauté net."""
    p = corps(b, lambda V: (champ(V) < marge) & (zone(V) if zone else True), nom, **k)
    for _ in range(sub): subdivise(p)
    if lissage: p.V = lisse(p.V, p.T, lissage)
    d = coupe(p, champ(p.V)); d = coupe(p, d + biseau, False) - biseau; N = normales_soudees(p.V, p.T); h = pose + ep * sm(0, biseau, -d) + (bosse(p.V) * sm(0, .02, -d) if bosse else 0); p.V = p.V + N * h[:, None]; p.d = d; p.tris = tris; return p
def allege(p, n, garde_bord=True):
    """Décimation par effondrement d'arêtes (Blender), uv conservés."""
    import bpy
    if len(p.T) <= n: return p
    me = bpy.data.meshes.new("t"); me.from_pydata(p.V.tolist(), [], p.T.tolist()); uv = me.uv_layers.new(name="u"); uv.data.foreach_set("uv", p.UV.reshape(-1)); ob = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(ob)
    for x in ob.data.polygons: x.use_smooth = True
    for i in range(len(BONES)):
        g = ob.vertex_groups.new(name=str(i)); q = np.nonzero(p.W[:, i] > .004)[0]
        for v in q: g.add([int(v)], float(p.W[v, i]), "REPLACE")
    g = ob.vertex_groups.new(name="fl"); [g.add([int(v)], float(p.flotte[v]), "REPLACE") for v in np.nonzero(p.flotte > .004)[0]]
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = n / len(p.T); m.use_collapse_triangulate = True; e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V = np.empty(len(e.vertices) * 3); e.vertices.foreach_get("co", V); T = np.array([tuple(f.vertices) for f in e.polygons]); U = np.empty(len(e.loops) * 2); e.uv_layers[0].data.foreach_get("uv", U); W = np.zeros((len(e.vertices), len(BONES) + 1))
    for v in e.vertices:
        for g in v.groups: W[v.index, g.group] = g.weight
    q = Piece(p.nom, V.reshape(-1, 3), T, U.reshape(-1, 3, 2), W[:, :-1] / np.maximum(W[:, :-1].sum(1, keepdims=True), 1e-6), p.mat, p.alpha, p.texel, p.peau, p.tris); q.flotte = W[:, -1]; bpy.data.objects.remove(ob, do_unlink=True); return q

# --- Peinture dans l'espace uv -----------------------------------------------------------------------------------------
def releve(p, R):
    """Position, normale et couverture de chaque texel (repère du corps)."""
    N = normales_soudees(p.V, p.T); P = np.zeros((R, R, 3), np.float32); Q = np.zeros((R, R, 3), np.float32); C = np.zeros((R, R), bool)
    for t, u in zip(p.T, p.UV * R - .5):
        x0, y0 = np.floor(u.min(0)).astype(int); x1, y1 = np.ceil(u.max(0)).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, R - 1), min(y1, R - 1)
        if x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); a, b, c = u; de = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(de) < 1e-9: continue
        l0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / de; l1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / de; l2 = 1 - l0 - l1; e = -.6 / max(1., abs(de) ** .5); m = (l0 >= e) & (l1 >= e) & (l2 >= e)
        if m.any(): L = np.stack([l0[m], l1[m], l2[m]], 1); P[Y[m], X[m]] = L @ p.V[t]; Q[Y[m], X[m]] = L @ N[t]; C[Y[m], X[m]] = True
    return P, norm(Q), C
def etale(a, c, n=10):
    a = a.copy(); c = c.copy(); sq = a.ndim == 2; a = a[..., None] if sq else a
    for _ in range(n):
        s = np.zeros_like(a); k = np.zeros(c.shape, np.float32)
        for d in ((0, 1), (0, -1), (1, 0), (-1, 0)): r = np.roll(c, d, (0, 1)); s += np.roll(a, d, (0, 1)) * r[..., None]; k += r
        n_ = (~c) & (k > 0); a[n_] = s[n_] / k[n_][:, None]; c |= n_
    return a[..., 0] if sq else a
_C = """
#include <stdint.h>
#include <math.h>
void bruit(const float*P,long n,double f,uint32_t g,float*o){
#pragma omp parallel for schedule(static)
for(long a=0;a<n;a++){float t[3];uint32_t i[3];for(int k=0;k<3;k++){float q=P[a*3+k]*(float)f;float b=floorf(q);i[k]=(uint32_t)(int64_t)b;float z=q-b;t[k]=z*z*(3-2*z);}
float s=0;for(int c=0;c<8;c++){int d0=c&1,d1=c>>1&1,d2=c>>2;uint32_t h=(i[0]+d0)*374761393u+(i[1]+d1)*668265263u+(i[2]+d2)*2147483647u+g*1274126177u;h=(h^(h>>13))*1274126177u;h=(h^(h>>16))&0xffff;s+=h/65535.f*(d0?t[0]:1-t[0])*(d1?t[1]:1-t[1])*(d2?t[2]:1-t[2]);}
o[a]=s;}}
"""
def _lib():
    """Bruit compilé à la volée (gcc) ; repli numpy sinon."""
    import subprocess, ctypes, tempfile, hashlib
    f = os.path.join(tempfile.gettempdir(), "iskar_bruit_%s.so" % hashlib.md5(_C.encode()).hexdigest()[:8])
    try:
        if not os.path.exists(f): t = f + str(os.getpid()); subprocess.run(["gcc", "-O3", "-march=native", "-fopenmp", "-shared", "-fPIC", "-x", "c", "-", "-o", t, "-lm"], input=_C.encode(), check=True); os.replace(t, f)
        L = ctypes.CDLL(f); L.bruit.argtypes = [ctypes.c_void_p, ctypes.c_long, ctypes.c_double, ctypes.c_uint32, ctypes.c_void_p]; return L
    except Exception as e: print("bruit C indisponible", e); return None
_L = _lib()
def bruit(P, f, g=0):
    if _L is None: return bruit_np(P, f, g)
    q = np.ascontiguousarray(P, np.float32); o = np.empty(q.shape[:-1], np.float32); _L.bruit(q.ctypes.data, o.size, float(f), g & 0xffffffff, o.ctypes.data); return o
def bruit_np(P, f, g=0):
    """Bruit de valeur 3D lissé."""
    q = P * f; i = np.floor(q).astype(np.int64); t = q - i; t = t * t * (3 - 2 * t); o = 0
    for c in range(8):
        d = np.array([c & 1, c >> 1 & 1, c >> 2]); k = i + d; h = (k[..., 0] * 374761393 + k[..., 1] * 668265263 + k[..., 2] * 2147483647 + g * 1274126177) & 0xffffffff; h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff; h = ((h ^ (h >> 16)) & 0xffff) / 65535.; w = np.prod(np.where(d == 1, t, 1 - t), -1); o = o + h * w
    return o.astype(np.float32)
def fbm(P, f, n=4, g=0): return sum(bruit(P, f * 2 ** i, g + i) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))
def triplan(tex, P, N, m):
    """Matière photographique projetée sur les trois axes. m : mètres par répétition."""
    w = np.abs(N) ** 4; w /= w.sum(-1, keepdims=True); h, l = tex.shape[:2]; o = 0
    for i, (a, b) in enumerate(((1, 2), (0, 2), (0, 1))): x = (P[..., a] / m % 1 * l).astype(int) % l; y = (P[..., b] / m % 1 * h).astype(int) % h; o = o + tex[y, x] * w[..., i:i + 1]
    return o
def matiere(n, size=1024):
    d = {"tissu": ("Fabric026_2K-JPG/Fabric026_2K", "_Color.jpg"), "metal": ("Metal009_2K-JPG/Metal009_2K", "_Color.jpg"), "cuivre": ("Metal035_2K-JPG/Metal035_2K", "_Color.jpg"), "roche": ("rock_05_2k_jpg/rock_05", "_diff_2k.jpg"), "sable": ("sandstone_cracks_2k_jpg/sandstone_cracks", "_diff_2k.jpg")}[n]; return image(PBR + d[0] + d[1], "L", size, False)[..., None]
class Toile:
    """Calques peints en 3D : couleur, relief (mètres), rugosité, métal, lueur."""
    def __init__(s, p, R): s.P, s.N, s.C = releve(p, R); s.R = R; z = (R, R); s.al = np.zeros(z + (3,), np.float32); s.h = np.zeros(z, np.float32); s.ru = np.full(z, .7, np.float32); s.me = np.zeros(z, np.float32); s.em = np.zeros(z, np.float32); s.ao = np.ones(z, np.float32); s.piece = p
    def pose(s, m, coul=None, ru=None, me=None, em=None, h=None):
        m = np.clip(m, 0, 1).astype(np.float32); M = m[..., None]
        if coul is not None: s.al = s.al * (1 - M) + (rgb(coul) if isinstance(coul, str) else coul) * M
        if ru is not None: s.ru = s.ru * (1 - m) + ru * m
        if me is not None: s.me = s.me * (1 - m) + me * m
        if em is not None: s.em = s.em * (1 - m) + em * m
        if h is not None: s.h = s.h + h * m
        return s
    def rainure(s, d, l=.0012, prof=.0012, sombre=.55):
        """Joint creusé le long de d = 0."""
        k = np.exp(-(d / l) ** 2); s.h -= k * prof; s.al *= (1 - sombre * k)[..., None]; s.ao *= 1 - .6 * k; return s
    def usure(s, d, l=.004, coul="b9bcc2", f=.75):
        """Arêtes frottées : métal clair par éclats."""
        k = np.exp(-np.abs(d) / (l * .55)) * sm(.44, .66, fbm(s.P, 70., 3, 5) + .06) * f; return s.pose(k, coul, .28, 1.)
    def salir(s, f=.35, coul="1c1814"):
        k = sm(.45, .8, fbm(s.P, 9., 4, 9)) * f; s.pose(k, coul); s.ru = np.clip(s.ru + k * .3, 0, 1); return s
    def finir(s):
        """Relief en mètres -> normales tangentes."""
        n = np.zeros(s.h.shape + (3,), np.float32); h = etale(s.h, s.C, 3); P = etale(s.P, s.C, 3); dx = lambda a: np.roll(a, -1, 1) - np.roll(a, 1, 1); dy = lambda a: np.roll(a, -1, 0) - np.roll(a, 1, 0); lx = np.clip(np.linalg.norm(dx(P), axis=-1), 1e-5, .02); ly = np.clip(np.linalg.norm(dy(P), axis=-1), 1e-5, .02); n[..., 0] = np.clip(-dx(h) / lx, -1.6, 1.6); n[..., 1] = np.clip(-dy(h) / ly, -1.6, 1.6); n[..., 2] = 1; n = norm(n); return dict(a=s.al, n=n * .5 + .5, ao=s.ao, ru=s.ru, em=s.em, me=s.me, c=s.C)
def uni(a, n=None, ru=.7, me=0., em=0.):
    z = a.shape[:2]; f = lambda x: x.astype(np.float32) if isinstance(x, np.ndarray) else np.full(z, x, np.float32)
    if n is None: n = np.full(z + (3,), .5, np.float32); n[..., 2] = 1
    return dict(a=a[..., :3], n=n, ao=np.ones(z, np.float32), ru=f(ru), em=f(em), me=f(me), c=np.ones(z, bool), al=a[..., 3] if a.shape[2] == 4 else None)

# --- Atlas ----------------------------------------------------------------------------------------------------------------
def ilots(p):
    """Groupes de triangles reliés en uv, réunis quand leurs cadres se touchent. -> [(tris, x0, y0, x1, y1)]"""
    k = np.round(p.UV.reshape(-1, 2) * 8192).astype(int); _, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel(); f = np.arange(inv.max() + 1)
    def r(i):
        while f[i] != i: f[i] = f[f[i]]; i = f[i]
        return i
    I = inv.reshape(-1, 3)
    for a, b, c in I: f[r(b)] = r(a); f[r(c)] = r(a)
    g = np.array([r(a) for a in I[:, 0]]); B = []
    for q in np.unique(g): t = np.nonzero(g == q)[0]; u = p.UV[t].reshape(-1, 2); B.append([list(t), *u.min(0), *u.max(0)])
    e = .002; ch = True
    while ch:
        ch = False; B.sort(key=lambda x: -(x[3] - x[1]) * (x[4] - x[2])); o = []
        for x in B:
            for y in o:
                if x[1] < y[3] + e and x[3] > y[1] - e and x[2] < y[4] + e and x[4] > y[2] - e:
                    a = min(x[1], y[1]), min(x[2], y[2]), max(x[3], y[3]), max(x[4], y[4]); s = (a[2] - a[0]) * (a[3] - a[1])
                    if s < 1.12 * ((x[3] - x[1]) * (x[4] - x[2]) + (y[3] - y[1]) * (y[4] - y[2])): y[0] += x[0]; y[1:] = a; ch = True; break
            else: o.append(x)
        B = o
    return B
def range_(R, S, m):
    """Rangement en étagères de rectangles (l, h) dans un carré S ; positions ou None."""
    o = sorted(range(len(R)), key=lambda i: -R[i][1]); libres = [(0, 0, S, S)]; pos = [None] * len(R)
    for i in o:
        w, h = R[i][0] + m, R[i][1] + m; best = None
        for q, (x, y, l, a) in enumerate(libres):
            if w <= l and h <= a:
                s = min(l - w, a - h)
                if best is None or s < best[0]: best = (s, q)
        if best is None: return None
        x, y, l, a = libres.pop(best[1]); pos[i] = (x, y)
        if l - w < a - h: libres += [(x + w, y, l - w, h), (x, y + h, l, a - h)]
        else: libres += [(x + w, y, l - w, a), (x, y + h, w, a - h)]
    return pos
def atlas(L, S):
    """Réunit les pièces dans une planche S×S. Chaque îlot reçoit une surface proportionnelle à sa taille réelle."""
    B = []
    for p in L:
        for t, x0, y0, x1, y1 in ilots(p):
            q = p.T[t]; A3 = np.linalg.norm(np.cross(p.V[q[:, 1]] - p.V[q[:, 0]], p.V[q[:, 2]] - p.V[q[:, 0]]), axis=1).sum(); u = p.UV[t]; e1, e2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; A2 = max(np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum(), 1e-9); k = math.sqrt(A3 / A2) * p.texel; B.append((p, t, x0, y0, x1, y1, k))
    lo, hi = 10., 9000.
    for _ in range(22):
        k = (lo + hi) / 2; R = [(max(4, math.ceil((b[4] - b[2]) * b[6] * k)), max(4, math.ceil((b[5] - b[3]) * b[6] * k))) for b in B]
        if range_(R, S, 6): lo = k
        else: hi = k
    R = [(max(4, math.ceil((b[4] - b[2]) * b[6] * lo)), max(4, math.ceil((b[5] - b[3]) * b[6] * lo))) for b in B]; pos = range_(R, S, 6); O = dict(a=np.zeros((S, S, 3), np.float32), n=np.zeros((S, S, 3), np.float32), ao=np.ones((S, S), np.float32), ru=np.zeros((S, S), np.float32), em=np.zeros((S, S), np.float32), me=np.zeros((S, S), np.float32), al=np.zeros((S, S), np.float32), c=np.zeros((S, S), bool)); O["n"][:] = (.5, .5, 1)
    for (p, t, x0, y0, x1, y1, k), (w, h), (px, py) in zip(B, R, pos):
        px += 3; py += 3; m = p.mat; H, L_ = m["a"].shape[:2]; g = 2
        ys = y0 + (np.arange(-g, h + g) + .5) / h * (y1 - y0); xs = x0 + (np.arange(-g, w + g) + .5) / w * (x1 - x0); f = max(1, int(round(min((x1 - x0) * L_ / w, (y1 - y0) * H / h))))
        for q in O:
            s = m.get(q)
            if s is None:
                if q == "al": O[q][py - g:py + h + g, px - g:px + w + g] = 1
                continue
            o = 0
            for a in range(f):
                for c in range(f):
                    Y = np.clip(((ys + ((a + .5) / f - .5) * (y1 - y0) / h) * H).astype(int), 0, H - 1); X = np.clip(((xs + ((c + .5) / f - .5) * (x1 - x0) / w) * L_).astype(int), 0, L_ - 1); o = o + s[np.ix_(Y, X)].astype(np.float32)
            O[q][py - g:py + h + g, px - g:px + w + g] = o / f ** 2 if q != "c" else True
        U = p.UV[t]; p.UV[t] = np.stack([(px + (U[..., 0] - x0) / (x1 - x0) * w) / S, (py + (U[..., 1] - y0) / (y1 - y0) * h) / S], -1)
    # Seuls les texels réellement portés par un triangle sont gardés : aucune peau cachée ne part dans le jeu.
    K = np.zeros((S, S), bool)
    for p in L: K |= releve(p, S)[2]
    for d in ((0, 1), (0, -1), (1, 0), (-1, 0)): K |= np.roll(K, d, (0, 1))
    O["c"] &= K; O["al"][~K] = 0
    print("  planche %d : %.0f texels/m, remplie à %.0f %%" % (S, lo, 100 * O["c"].mean())); return O
def ecrit(O, path, alpha=False, q=90, orm=2):
    im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)[::-1]); c = O["c"]; a = etale(O["a"], c, 6); a[~etale(c.astype(np.float32), c, 6).astype(bool)] = a[c].mean(0)
    if alpha:
        al = O["al"]; k = al > .25; a2 = etale(np.where(k[..., None], O["a"], 0), k, 14); a2[(a2.sum(-1) == 0)] = O["a"][k].mean(0) if k.any() else 0; im(np.concatenate([srgb(a2), al[..., None]], -1)).save(path + "_h.webp", quality=90, method=6, exact=True); return
    im(srgb(a)).save(path + "_a.webp", quality=q, method=6); im(etale(O["n"], c, 6)).save(path + "_n.jpg", quality=93, subsampling=0); o = im(np.stack([etale(O[k], c, 6) for k in ("ao", "ru", "em", "me")], -1)); Image.merge("RGBA", [x.resize((o.width // orm,) * 2, Image.LANCZOS) for x in o.split()]).save(path + "_o.webp", lossless=True, quality=60, method=4, exact=True)

# --- Occlusion, export -------------------------------------------------------------------------------------------------------
def occlusion(L, n=40, dist=.35):
    from mathutils.bvhtree import BVHTree; from mathutils import Vector
    V = np.concatenate([p.V for p in L]); o = 0; T = []
    for p in L:
        if not p.alpha: T.append(p.T + o)
        o += len(p.V)
    tr = BVHTree.FromPolygons([tuple(v) for v in V], np.concatenate(T).tolist()); g = np.random.default_rng(3); D = norm(g.normal(size=(n, 3)))
    for p in L:
        N = normales_soudees(p.V, p.T); k = np.round(p.V, 4); u, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); r = np.zeros(len(u))
        for i, j in enumerate(ix):
            q, m = p.V[j], N[j]; d = np.where((D @ m)[:, None] < 0, -D, D); w = d @ m; h = 0.
            for e, y in zip(d, w):
                x = tr.ray_cast(Vector(q + m * .006), Vector(e), dist)
                if x[0] is not None: h += y * (1 - x[3] / dist)
            r[i] = 1 - h / w.sum()
        p.occ = np.clip(r[inv.ravel()], .12, 1)
def reunis(L):
    P, N, U, W, C, I = [], [], [], [], [], []; o = 0
    for p in L:
        n = getattr(p, "N", None); n = normales_soudees(p.V, p.T) if n is None else n; k = np.concatenate([p.T.reshape(-1, 1).astype(float), np.round(p.UV.reshape(-1, 2), 6)], 1); u, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); vi = p.T.reshape(-1)[ix]; P.append(p.V[vi]); N.append(n[vi]); U.append(p.UV.reshape(-1, 2)[ix]); W.append(p.W[vi]); C.append(np.stack([np.full(len(vi), p.peau), p.flotte[vi], p.occ[vi], np.ones(len(vi))], 1)); I.append(inv.reshape(-1, 3) + o); o += len(vi)
    return [np.concatenate(x) for x in (P, N, U, W, C, I)]
def glb(path, meshes, head, rest):
    import struct
    buf = bytearray(); views, acc = [], []
    def add(a, ct, ty, target=None, mm=False, nz=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, **({"target": target} if target else {}))); buf.extend(a.tobytes()); d = dict(bufferView=len(views) - 1, componentType=ct, count=len(a), type=ty)
        if mm: d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        if nz: d["normalized"] = True
        acc.append(d); return len(acc) - 1
    nodes = []; X = {}
    for b in BONES: M = np.eye(4); M[:3, :3] = rest[b]; M[:3, 3] = head[b]; X[b] = M
    for b in BONES:
        L = np.linalg.inv(X[PARENT[b]]) @ X[b] if PARENT[b] else X[b]; d = dict(name=b, translation=[round(float(v), 6) for v in L[:3, 3]]); q = quat(L[:3, :3])
        if abs(q[3]) < .9999999: d["rotation"] = q
        ch = [BI[c] for c in BONES if PARENT[c] == b]
        if ch: d["children"] = ch
        nodes.append(d)
    ib = add(np.stack([np.linalg.inv(X[b]).T for b in BONES]).astype("<f4").reshape(-1, 16), 5126, "MAT4"); ms = []
    for name, surf in meshes:
        pr = []
        for mi, (p, n, t, W, C, I) in surf:
            j, w = top4(W); a = dict(POSITION=add(G(p).astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=add(G(n).astype("<f4"), 5126, "VEC3", 34962), TEXCOORD_0=add(np.stack([t[:, 0], 1 - t[:, 1]], 1).astype("<f4"), 5126, "VEC2", 34962), COLOR_0=add((np.clip(C, 0, 1) * 255 + .5).astype("u1"), 5121, "VEC4", 34962, nz=True), JOINTS_0=add(j.astype("<u2"), 5123, "VEC4", 34962), WEIGHTS_0=add(w.astype("<f4"), 5126, "VEC4", 34962)); pr.append(dict(attributes=a, material=mi, indices=add(I.reshape(-1).astype("<u2"), 5123, "SCALAR", 34963)))
        ms.append(dict(name=name, primitives=pr)); nodes.append(dict(name=name, mesh=len(ms) - 1, skin=0))
    nb = len(BONES); js = dict(asset=dict(version="2.0", generator="iskar/tools/corps"), scene=0, scenes=[dict(nodes=[0] + list(range(nb, nb + len(ms))))], nodes=nodes, meshes=ms, materials=[dict(name="corps"), dict(name="meches", alphaMode="MASK", doubleSided=True)], skins=[dict(inverseBindMatrices=ib, joints=list(range(nb)), skeleton=0)], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])
    s = json.dumps(js, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4)
    while len(buf) % 4: buf.append(0)
    with open(path, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(s) + len(buf)) + struct.pack("<II", len(s), 0x4E4F534A) + s + struct.pack("<II", len(buf), 0x004E4942) + buf)
def livre(b, L, out, nom, sexe, S=1024, Sh=512, loin=1500, orm=2):
    """Assemble, range, écrit : planches, maillage proche, maillage lointain, fiche."""
    t0 = time.time(); L = [allege(compacte(p), p.tris) if p.tris else compacte(p) for p in L]
    for p in L:
        if callable(p.mat): p.mat = p.mat(p)
    print("  ", ", ".join("%s %d" % (p.nom, len(p.T)) for p in L))
    occlusion(L); op = [p for p in L if not p.alpha]; al = [p for p in L if p.alpha]; os.makedirs(out, exist_ok=True); ecrit(atlas(op, S), out + "/" + nom, orm=orm)
    if al: ecrit(atlas(al, Sh), out + "/" + nom, True)
    t1 = time.time(); near = [(0, reunis(op))] + ([(1, reunis(al))] if al else []); far = []
    for i, g in ((0, op), (1, al)):
        g = [p for p in g if p.nom not in ("cils", "dents", "sourcils")]
        if not g: continue
        n = sum(len(p.T) for p in g); c = loin if i == 0 else 420; Q = []
        for p in g: q = allege(p, max(24, int(c * len(p.T) / n))); d = ((q.V[:, None, :] - p.V[None, ::3]) ** 2).sum(-1) if len(p.V) * len(q.V) < 3e7 else None; q.occ = p.occ[::3][d.argmin(1)] if d is not None else np.full(len(q.V), .8); Q.append(q)
        far.append((i, reunis(Q)))
    head, rest = skeleton(b); glb(out + "/" + nom + ".glb", [("near", near), ("far", far)], head, rest); leg = lambda h: h["thigh_l"][1] - h["foot_l"][1]; rh = {k: np.array(v) for k, v in REF["head"].items()}; s = leg(head) / leg(rh); lift = float(head["foot_l"][1] - s * rh["foot_l"][1] + (s * (rh["thigh_l"][1] - rh["pelvis"][1]) - (head["thigh_l"][1] - head["pelvis"][1])))
    i = dict(tris=int(sum(len(x[1][5]) for x in near)), far=int(sum(len(x[1][5]) for x in far)), verts=int(sum(len(x[1][0]) for x in near)), scale=round(float(s), 5), lift=round(lift, 5), height=round(float(b.top), 4), eye=[round(float(x), 4) for x in G(np.asarray(b.eye["l"]))], pieces=[p.nom for p in L], sex=sexe, meches=bool(al)); json.dump(i, open(out + "/" + nom + ".json", "w")); print("%s : %d / %d triangles, planches %.0f s, total %.0f s" % (nom, i["tris"], i["far"], t1 - t0, time.time() - t0), flush=True)
