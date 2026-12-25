"""Allègement sans perte à l'écran : la caméra de jeu ne tourne jamais, on retire donc les triangles qu'elle ne peut pas voir,
et on fabrique des silhouettes simples pour les ombres portées."""
import numpy as np, bpy
from mathutils.bvhtree import BVHTree
from mathutils import Vector
from formes import M, nrm, oriente, joint
def _dirs():
    o = []
    for p, ys in ((56, (0, -30, 30)), (41, (-18, 18)), (71, (-32, 32)), (12, (-14, 14))):     # le dernier rang : vitrine du menu
        for y in ys: p_, y_ = np.radians(p), np.radians(y); o.append((np.cos(p_)*np.sin(y_), np.sin(p_), np.cos(p_)*np.cos(y_)))
    return np.array(o)
DIRS = _dirs(); FOND = np.concatenate([np.r_[DIRS, [(0, .56, .83)]] @ np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]]) for a in (-.55, 0, .55)])      # les modèles du fond sont posés tournés de ±0,55 rad
SOLEIL = np.array([.43, -.76, -.49])      # sens moyen des rayons
def visibles(cibles, ecrans, fond=False):
    """cibles : [(M, double_face)] ; ecrans : maillages opaques qui cachent. Renvoie les maillages réduits."""
    e = joint(ecrans); arbre = BVHTree.FromPolygons([tuple(p) for p in e.P.tolist()], e.T.tolist(), epsilon=0.0); dirs = DIRS if not fond else FOND; D = [Vector(d) for d in dirs]; out = []
    for m, deux in cibles:
        if m is None: out.append(None); continue
        m = oriente(m); t = m.P[m.T]; n = nrm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])); c = t.mean(1); face = n @ dirs.T; ok = np.zeros(len(t), bool); pts = np.stack([c] + [c + (t[:, k] - c)*.8 for k in range(3)], 1); haut = t[:, :, 1].max(1) > -.03; plafond = 7.0
        for i in np.nonzero(haut)[0]:
            vu = False
            for q in pts[i]:
                for k, d in enumerate(D):
                    f = face[i, k]
                    if not deux and f < -.03: continue
                    o = Vector(q) + d*.035
                    if arbre.ray_cast(o, d, plafond)[0] is None: vu = True; break
                if vu: break
            ok[i] = vu
        out.append(garde(m, ok))
    return out
def garde(m, ok):
    if not ok.any(): return None
    t = m.T[ok]; s, inv = np.unique(t, return_inverse=True); return M(m.P[s], m.N[s], m.C[s], inv.reshape(-1, 3), m.U[s], m.W[s])
def decime(m, ratio):
    """Réduction de Blender, sommets soudés."""
    q = np.round(m.P, 3); u, inv = np.unique(q, axis=0, return_inverse=True); T = inv.reshape(-1)[m.T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    me = bpy.data.meshes.new("o"); me.from_pydata([tuple(p) for p in u.tolist()], [], T.tolist()); me.validate(); ob = bpy.data.objects.new("o", me); bpy.context.collection.objects.link(ob); mo = ob.modifiers.new("d", "DECIMATE"); mo.ratio = ratio
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles(); P = np.array([v.co[:] for v in e.vertices]); N = np.array([v.normal[:] for v in e.vertices]); T = np.array([t.vertices[:] for t in e.loop_triangles]); bpy.data.objects.remove(ob); return M(P, N, (1, 1, 1), T)
def ombre(solides, feuilles, ratio=.2, creuse=.035):
    """Silhouette d'ombre : solides décimés et un peu rentrés, boules de feuillage sans leurs feuilles (marquées W.y = 5)."""
    l = []
    if solides:
        s = joint(solides); s = decime(garde(s, s.P[s.T][:, :, 1].max(1) > .02), ratio); s.P = s.P - s.N*creuse + SOLEIL*.05; l.append(s)
    for f in feuilles or []:
        w = f.W[f.T[:, 0], 1]; entier = (w > 2) & (w < 4); ok = w < 2      # 3 : palmes, gardées telles quelles
        if entier.any(): p = garde(f, entier); p.P = p.P + SOLEIL*.12; l.append(p)
        if ok.any(): f = decime(garde(f, ok), .34); f = f.copie(); f.P = f.P + f.N*.05 + SOLEIL*.24; l.append(f)     # reculée dans le sens de la lumière : le feuillage éclairé ne s'ombre pas lui-même
    m = joint(l); return M(m.P, m.N, (1, 1, 1), m.T)
