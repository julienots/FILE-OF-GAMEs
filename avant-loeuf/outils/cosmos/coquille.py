"""Casse la croûte de la Terre à l'avance : ~600 plaques épaisses, bords fractals partagés, étoiles de fissures autour des 24 points faibles.
coquille.py <sortie.bin> ; coquille.gd en fait ensuite une ressource Godot."""
import sys, numpy as np
from scipy.spatial import SphericalVoronoi, cKDTree
import bpy
from mathutils.geometry import delaunay_2d_cdt, tessellate_polygon
from mathutils import Vector
from cubes import Bruit
g = np.random.default_rng(12); RAD = np.pi / 180; N0 = lambda x: x / np.linalg.norm(x, axis=-1, keepdims=True)
def repere(c): a = np.array([0, 1, 0]) if abs(c[1]) < .9 else np.array([1, 0, 0]); u = N0(np.cross(a, c)); return u, np.cross(c, u)
# Points faibles : 24, étalés, un peu dérangés
i = np.arange(24); y = 1 - 2 * (i + .5) / 24; a = i * np.pi * (3 - 5 ** .5); fa = N0(np.stack([np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)], -1) + g.normal(size=(24, 3)) * .05)
S = []
for c in fa:
    u, v = repere(c)
    for r, n in ((3.4, 7), (8.6, 10)):
        p0 = g.random() * 7
        for k in range(n): t = p0 + (k + g.normal() * .16) * 2 * np.pi / n; R = r * (1 + g.normal() * .10) * RAD; S.append(c * np.cos(R) + (u * np.cos(t) + v * np.sin(t)) * np.sin(R))
S = N0(np.array(S))
while True:                                                   # le reste : plaques plus larges
    x = N0(g.normal(size=(6000, 3))); d = cKDTree(S).query(x)[0]; k = np.where(d > 8.6 * RAD)[0]
    if len(k) == 0: break
    S = np.concatenate([S, x[k[:1]]])
sv = SphericalVoronoi(S, 1.0, threshold=1e-9); sv.sort_vertices_of_regions(); V = sv.vertices; b = Bruit(9); print('plaques', len(S))
ar = {}
def arete(i, j):
    """Ligne brisée fractale entre deux sommets, la même pour les deux plaques."""
    if i > j: return arete(j, i)[::-1]
    if (i, j) in ar: return ar[i, j]
    p = [V[i], V[j]]; L = np.linalg.norm(V[i] - V[j]); amp = .17
    while L > 2.1 * RAD:
        q = [p[0]]
        for m, n in zip(p[:-1], p[1:]): l = np.linalg.norm(n - m); s = N0(np.cross(m, n - m) + 1e-12); q += [N0((m + n) / 2 + s * g.normal() * amp * l + (n - m) * g.normal() * .08), n]
        p = q; L /= 2; amp *= .92
    ar[i, j] = np.array(p); return ar[i, j]
P, U, U2, NO, I = [], [], [], [], []; centres = []; base = 0
prof = lambda p: 4.6 + 1.9 * b.fbm(p * 6.0, 3) * 2 + .9 * b(p * 31.0)       # épaisseur, en unités pour un rayon de 100
for k, reg in enumerate(sv.regions):
    if len(reg) < 3: continue
    bo = np.concatenate([arete(reg[m], reg[(m + 1) % len(reg)])[:-1] for m in range(len(reg))]); c = N0(bo.mean(0)); u, v = repere(c)
    if np.dot(np.cross(bo[0] - c, bo[1] - c), c) < 0: bo = bo[::-1]
    plan = lambda p: np.stack([p @ u, p @ v], -1) / (p @ c)[..., None]; q = plan(bo); n = len(bo); seg = np.stack([q, np.roll(q, -1, 0)], 1)
    def ecart(x): d = seg[:, 1] - seg[:, 0]; t = np.clip(((x[:, None] - seg[:, 0]) * d).sum(-1) / np.maximum((d * d).sum(-1), 1e-12), 0, 1); return np.linalg.norm(x[:, None] - seg[:, 0] - d * t[..., None], axis=-1).min(1)
    def dedans(x): a, b_ = seg[:, 0], seg[:, 1]; t = (a[:, 1] > x[:, None, 1]) != (b_[:, 1] > x[:, None, 1]); return ((t & (x[:, None, 0] < (b_[:, 0] - a[:, 0]) * (x[:, None, 1] - a[:, 1]) / (b_[:, 1] - a[:, 1] + 1e-15) + a[:, 0])).sum(1) % 2) == 1
    t = np.roll(q, -1, 0) - np.roll(q, 1, 0); nn = N0(np.stack([-t[:, 1], t[:, 0]], -1)); ins = q + nn * .62 * RAD
    pas = 3.0 * RAD; m = np.abs(q).max() + pas; gx, gy = np.meshgrid(np.arange(-m, m, pas), np.arange(-m, m, pas * .866)); gx = gx + (np.arange(gx.shape[0]) % 2)[:, None] * pas / 2; gr = np.stack([gx.ravel(), gy.ravel()], -1)
    ins = ins[dedans(ins)]; ins = ins[ecart(ins) > .40 * RAD] if len(ins) else ins; keep = []
    for x in ins:
        if all(np.hypot(*(x - z)) > .7 * RAD for z in keep): keep.append(x)
    gr = gr[dedans(gr)]; gr = gr[ecart(gr) > 1.7 * RAD] if len(gr) else gr; x = np.concatenate([q] + ([np.array(keep)] if keep else []) + ([gr] if len(gr) else []))
    r = delaunay_2d_cdt([Vector(z) for z in x], [(m, (m + 1) % n) for m in range(n)], [list(range(n))], 1, 1e-9); pts = np.array([tuple(z) for z in r[0]]); tri = [t for t in r[2] if len(t) == 3]
    d = ecart(pts); extra = []
    for ti in range(len(tri)):                                 # un triangle dont les trois sommets touchent le bord paraîtrait tout fissuré
        t = tri[ti]
        if d[list(t)].max() < 1e-6: extra.append(ti)
    pts = list(pts); d = list(d); tri2 = [t for i, t in enumerate(tri) if i not in extra]
    for ti in extra: a_, b_, c_ = tri[ti]; z = (pts[a_] + pts[b_] + pts[c_]) / 3; pts.append(z); d.append(ecart(z[None])[0]); m = len(pts) - 1; tri2 += [(a_, b_, m), (b_, c_, m), (c_, a_, m)]
    pts = np.array(pts); d = np.array(d); dir_ = N0(c + pts[:, :1] * u + pts[:, 1:] * v); id_ = len(centres); centres.append(c)
    # dessus
    P.append(dir_ * 100); NO.append(dir_); U.append(np.stack([np.full(len(d), id_), d * 100], -1)); U2.append(np.zeros((len(d), 2))); T = np.array(tri2)
    s = np.cross(dir_[T[:, 1]] - dir_[T[:, 0]], dir_[T[:, 2]] - dir_[T[:, 0]]); mal = (s * dir_[T[:, 0]]).sum(-1) < 0; T[mal] = T[mal][:, ::-1]; I.append(T + base); base += len(d)
    # tranche : deux rangs, le bas rongé
    lar = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.concatenate([bo, bo[:1]]), axis=0), axis=1))]) * 100; bb = np.concatenate([bo, bo[:1]]); e = prof(bb); tg = N0(np.roll(bo, -1, 0) - np.roll(bo, 1, 0)); no = N0(np.cross(tg, bo)); no = np.concatenate([no, no[:1]]); ha = b.fbm(bb * 40, 2)[:, None]
    for f, r_ in ((0.0, 0.0), (1.0, .50)):
        q_ = N0(bb - no * (r_ * (1 + ha)) * .01) * (100 - e * f)[:, None]; P.append(q_); NO.append(N0(no + bb * (.0 - .35 * f))); U.append(np.stack([np.full(n + 1, id_), lar], -1)); U2.append(np.stack([np.full(n + 1, 1.0), np.full(n + 1, f)], -1))
    for f in (0,):
        A = base + f * (n + 1) + np.arange(n); B = A + n + 1; I.append(np.concatenate([np.stack([A, B, A + 1], -1), np.stack([A + 1, B, B + 1], -1)]))
    base += 2 * (n + 1)
    # dessous : la membrane
    q_ = N0(bo - no[:-1] * .0055 * (1 + ha[:-1])) * (100 - e[:-1])[:, None]; T = np.array(tessellate_polygon([[Vector((z[0], z[1], 0)) for z in q]])); s = np.cross(q_[T[:, 1]] - q_[T[:, 0]], q_[T[:, 2]] - q_[T[:, 0]]); mal = (s * q_[T[:, 0]]).sum(-1) > 0; T[mal] = T[mal][:, ::-1]
    P.append(q_); NO.append(-bo); U.append(np.stack([np.full(n, id_), np.zeros(n)], -1)); U2.append(np.stack([np.full(n, 2.0), np.ones(n)], -1)); I.append(T + base); base += n
P, NO, U, U2, I, centres = [np.concatenate(x).astype(np.float32) for x in (P, NO, U, U2)] + [np.concatenate(I).astype(np.int32), np.array(centres, np.float32)]
I = I[:, ::-1]                                                 # Godot : faces dans le sens horaire
print('sommets', len(P), 'triangles', len(I), 'dessus', int((U2[I[:, 0], 0] == 0).sum()))
with open(sys.argv[1], 'wb') as f:
    np.array([len(P), I.size, len(centres), 24], np.int32).tofile(f)
    for x in (P, NO, np.concatenate([U, U2], 1), I, centres, fa.astype(np.float32)): x.astype(np.int32 if x is I else np.float32).tofile(f)
