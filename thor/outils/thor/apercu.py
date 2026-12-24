"""Aperçu rapide de volumes (lancer de rayons, sans texture) : sert à juger les formes pendant le modelage."""
import sys, os, numpy as np
sys.path.append(os.environ.get("PYLIB", "/tmp/claude-0/s/447737256512/scratchpad/pylib"))
from PIL import Image
def _n(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def vue(L, az, el, centre, haut, l=500, h=800, ombre=True):
    """L : [(V, T, couleur ou couleurs par sommet)] ; az : degrés autour de y (0 : de face)."""
    import embreex; from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    V = np.concatenate([x[0] for x in L]); o = 0; T = []; C = []
    for v, t, c in L:
        T.append(t + o); o += len(v); c = np.asarray(c, float); C.append(np.broadcast_to(c, (len(v), 3)))
    T = np.concatenate(T).astype(np.int32); C = np.concatenate(C); N = np.zeros_like(V); n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    for i in range(3): np.add.at(N, T[:, i], n)
    N = _n(N); S = rs.EmbreeScene(); TriangleMesh(S, V.astype(np.float32), T); a, e = np.radians(az), np.radians(el); d = -np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)]); dr = np.array([np.cos(a), 0, -np.sin(a)]); up = np.cross(dr, d); up = up if up[1] > 0 else -up
    x = (np.arange(l) + .5 - l / 2) / h * haut; y = -(np.arange(h) + .5 - h / 2) / h * haut; X, Y = np.meshgrid(x, y); O = np.asarray(centre) - d * 5 + X[..., None] * dr + Y[..., None] * up; O = O.reshape(-1, 3); D = np.broadcast_to(d, O.shape)
    r = S.run(O.astype(np.float32), D.astype(np.float32).copy(), output=1); ok = r["geomID"] >= 0; im = np.full((h * l, 3), .16); f = T[r["primID"][ok]]; u, v = r["u"][ok], r["v"][ok]; b = np.stack([1 - u - v, u, v], 1)[..., None]; P = (V[f] * b).sum(1); Nn = _n((N[f] * b).sum(1)); Cc = (C[f] * b).sum(1); Nn = np.where((Nn @ d)[:, None] > 0, -Nn, Nn)
    lu = _n(-d + dr * -.9 + up * 1.1); lr = _n(d * .5 + dr * 1.2 + up * .5); s = np.ones(len(P))
    if ombre: q = S.run((P + Nn * .004).astype(np.float32), np.broadcast_to(lu, P.shape).astype(np.float32).copy(), output=1); s = np.where(q["geomID"] >= 0, .25, 1.)
    k = .16 + .12 * Nn @ up + .85 * np.clip(Nn @ lu, 0, 1) * s + .35 * np.clip(Nn @ lr, 0, 1); hv = _n(lu - d); sp = np.clip((Nn * hv).sum(1), 0, 1) ** 30 * .18 * s; im[ok] = np.clip(Cc * k[:, None] + sp[:, None], 0, 1); return (im.reshape(h, l, 3) ** (1 / 2.0) * 255).astype(np.uint8)
def planche(L, f, vues, **k): Image.fromarray(np.concatenate([vue(L, *v, **k) for v in vues], 1)).save(f)
