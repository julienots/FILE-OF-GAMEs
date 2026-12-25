"""Atelier des objets : reprend celui des personnages (formes implicites, cuisson, peinture) et ajoute
l'échelle par os, une deuxième paire d'UV (vague du bord, phase) et une occlusion cuite dans plusieurs poses."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../persos"))
import atelier, fast_simplification as fs
from atelier import *
from gestes import cles, ressort, onde, som, cligne, PI2
atelier.SORTIE = SORTIE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../objets"))
FIN[0] = 1.0
O3 = A(0, 0, 0)

def tour3(r): return r if np.ndim(r) == 2 else rot(*r)
def axe_angle(ax, deg):
    x, y, z = A(*ax) / np.linalg.norm(ax); t = np.radians(deg); K_ = A([0, -z, y], [z, 0, -x], [-y, x, 0]); return np.eye(3) + np.sin(t) * K_ + (1 - np.cos(t)) * K_ @ K_

class Chose(Perso):
    def __init__(s, nom, hauteur, tex=512):
        super().__init__(nom, hauteur); s.taille_tex = tex; s.uv2 = {}; s.masques = {}; s.interieur = set(); s.pose_ouverte = None; s.anims = {}; s.dist_ao = .42; s.sol_ao = True
    def piece(s, nom, maille, poids, peint, vague=None, dedans=False, masque=None, **k):
        """vague : f(p) -> (phase, force) pour l'ondulation du bord dans le nuanceur. dedans : occlusion cuite pose ouverte.
        masque : f(p) -> (reflet, lueur, lumière du dedans) par sommet."""
        if vague is not None: s.uv2[len(s.pieces)] = vague
        if masque is not None: s.masques[len(s.pieces)] = masque
        if dedans: s.interieur.add(len(s.pieces))
        super().piece(nom, maille, poids, peint, **k)
    def _poids(s, V, w):
        if callable(w):   # f(V) -> {os: poids}
            d = w(V); o = np.zeros((len(V), len(s.os))); noms = list(s.os)
            for n, x in d.items(): o[:, noms.index(n)] = x
            i = np.argsort(-o, 1)[:, 4:]; np.put_along_axis(o, i, 0, 1); return o / np.maximum(o.sum(1, keepdims=True), 1e-9)
        return super()._poids(V, w)
    def construire(s):
        super().construire(); print("  ", *[f"{q['nom']}:{len(q['m'][1])}" for q in s.pieces]); U = np.zeros((len(s.V), 2)); d = 0; co = np.empty(len(s.V) * 4, np.float32); at = s.obj.data.color_attributes["Col"]; at.data.foreach_get("color", co); co = co.reshape(-1, 4)
        for i, q in enumerate(s.pieces):
            v = q["m"][0]
            if i in s.uv2: U[d:d + len(v)] = np.stack(np.broadcast_arrays(*s.uv2[i](v)), 1)
            if i in s.masques: co[d:d + len(v), :3] = np.stack(np.broadcast_arrays(*[np.broadcast_to(x, len(v)) for x in s.masques[i](v)]), 1)
            d += len(v)
        at.data.foreach_set("color", co.ravel())
        me = s.obj.data; l = me.uv_layers.new(name="Vague"); me.uv_layers.active = me.uv_layers[0]; me.uv_layers[0].active_render = True
        li = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", li); me.uv_layers["Vague"].data.foreach_set("uv", np.stack([U[li, 0], 1 - U[li, 1]], 1).ravel().astype(np.float32))
    # --- pose : os -> (loc, rot degrés, échelle), en repère du monde au repos, relatif au parent
    def matrices(s, pose):
        W = {}
        for n in s.os:
            loc, r, e = pose.get(n, (O3, O3, 1.0)); a = s.os[n][0]; M = np.eye(4)
            M[:3, :3] = tour3(r) @ (np.eye(3) * e if np.ndim(e) == 0 else s._ech(n, e)); M[:3, 3] = a + loc - M[:3, :3] @ a; p = s.parents[n]; W[n] = M if p is None else W[p] @ M
        return W
    def _ech(s, n, e):
        """échelle (largeur, longueur) ou (x, y, z) le long des axes propres de l'os."""
        R = s.axes(n); e = A(e[0], e[1], e[0]) if len(e) == 2 else A(*e); return R @ np.diag(e) @ R.T
    def axes(s, n):
        a, b = s.os[n]; y = (b - a) / np.linalg.norm(b - a)
        from mathutils import Vector, Matrix
        return np.array(bpy.types.Bone.MatrixFromAxisRoll(Vector(y), 0.0)) if y[1] ** 2 + y[0] ** 2 + y[2] ** 2 else np.eye(3)
    def peau(s, pose):
        W = s.matrices(pose); V = np.zeros_like(s.V); N = np.zeros_like(s.N)
        for j, n in enumerate(s.os):
            w = s.W[:, j:j + 1]; V += w * (s.V @ W[n][:3, :3].T + W[n][:3, 3]); N += w * (s.N @ np.linalg.inv(W[n][:3, :3]))
        return V, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    def occlusion(s, px=512, ech=48, dist=None):
        a = s._cuit(px, ech)
        if s.pose_ouverte and s.interieur:
            from PIL import ImageDraw
            V, N = s.peau(s.pose_ouverte); me = s.obj.data; me.vertices.foreach_set("co", V.astype(np.float32).ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update()
            b = s._cuit(px, ech); me.vertices.foreach_set("co", s.V.astype(np.float32).ravel()); me.normals_split_custom_set_from_vertices(s.N.tolist()); me.update()
            im = Image.new("L", (px, px)); dr = ImageDraw.Draw(im)
            for f in np.nonzero(np.isin(s.pid, list(s.interieur)))[0]: dr.polygon([tuple(q) for q in (s.uv[f] * px).tolist()], fill=255)
            m = ndimage.binary_dilation(np.array(im) > 0, iterations=2); a = np.where(m, b, a)
        return a
    def _cuit(s, px, ech):
        sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = ech; sc.cycles.device = "CPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 2
        w = bpy.data.worlds.new("w"); sc.world = w; w.light_settings.distance = s.dist_ao
        im = bpy.data.images.new("ao", px, px, float_buffer=True); m = bpy.data.materials.new("bake"); m.use_nodes = True; t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = im; m.node_tree.nodes.active = t; s.obj.data.materials.append(m)
        if s.sol_ao: bpy.ops.mesh.primitive_plane_add(size=9, location=(0, 0, -.01)); sol = bpy.context.object; sol.select_set(False)
        s.obj.select_set(True); bpy.context.view_layer.objects.active = s.obj; bpy.ops.object.bake(type="AO", margin=6, use_clear=True); a = np.array(im.pixels[:], np.float32).reshape(px, px, 4)[..., 0]
        if s.sol_ao: bpy.data.objects.remove(sol)
        s.obj.data.materials.clear(); return a
    def clip(s, nom, duree, f, ips=30):
        """f(t) -> pose."""
        n = max(2, int(round(duree * ips)) + 1); s.anims[nom] = (duree, [f(duree * i / (n - 1)) for i in range(n)])
    def animer(s):
        from mathutils import Matrix
        s.arm.animation_data_create()
        for nom, (duree, poses) in s.anims.items():
            ac = bpy.data.actions.new(nom); sl = ac.slots.new(id_type="OBJECT", name=nom); cb = ac.layers.new("l").strips.new(type="KEYFRAME").channelbag(sl, ensure=True); fr = np.arange(len(poses)) * (duree * 30 / max(len(poses) - 1, 1))
            for o in s.os:
                R = s.repos[o]; x = [po.get(o, (O3, O3, 1.0)) for po in poses]; q = np.array([Matrix((R.T @ tour3(r) @ R).tolist()).to_quaternion()[:] for _, r, _ in x]); L = np.array([R.T @ A(*l) for l, _, _ in x])
                E = np.array([(e, e, e) if np.ndim(e) == 0 else ((e[0], e[1], e[0]) if len(e) == 2 else tuple(e)) for _, _, e in x], float)
                for i in range(1, len(q)):
                    if q[i] @ q[i - 1] < 0: q[i] *= -1
                s.arm.pose.bones[o].rotation_mode = "QUATERNION"
                for ch, D, nul in (("rotation_quaternion", q, 0), ("location", L, 0), ("scale", E, 1)):
                    if ch != "rotation_quaternion" and np.abs(D - nul).max() < 1e-6: continue
                    for i in range(D.shape[1]):
                        fc = cb.fcurves.new(f'pose.bones["{o}"].{ch}', index=i); fc.keyframe_points.add(len(fr)); fc.keyframe_points.foreach_set("co", np.stack([fr, D[:, i]], 1).ravel()); fc.keyframe_points.foreach_set("interpolation", np.ones(len(fr), np.int32)); fc.update()
            tr = s.arm.animation_data.nla_tracks.new(); tr.name = nom; st = tr.strips.new(nom, 0, ac); st.action_slot = sl; st.name = nom
    def livrer(s, ech=48, **fiche):
        """Avec os : peau et animations. Sans os : simple maillage, animé par objet.gd."""
        nu = not s.os
        if nu: s.ose("racine", (0, 0, 0), (0, 0, .2), None)
        s.palettes = s.palettes or [{}]; s.construire(); s.peindre(ech)
        os.replace(f"{SORTIE}/{s.nom}_0.webp", f"{SORTIE}/{s.nom}.webp")
        if nu: s._exporte_nu(fiche)
        else: s.armature(); s.animer(); s.exporter(dict(durees={n: round(a[0], 3) for n, a in s.anims.items()}, **fiche))
    def _exporte_nu(s, fiche):
        s.obj.data.materials.append(bpy.data.materials.new("peau")); s.obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=f"{SORTIE}/{s.nom}.glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_image_format="NONE")
        ch = f"{SORTIE}/fiches.json"; d = json.load(open(ch)) if os.path.exists(ch) else {}; d[s.nom] = dict(hauteur=s.hauteur, tris=s.tris, ressorts=[], **fiche); json.dump(d, open(ch, "w"), indent=1, ensure_ascii=False, sort_keys=True)
        print(s.nom, "exporté", round(os.path.getsize(f"{SORTIE}/{s.nom}.glb") / 1024), "Ko", flush=True)

def mailler(f, bas, haut, cible, pas=None, doux=6e-3):
    """Comme formes.mailler, en tenant vraiment la cible : seconde réduction plus ferme, recollée à la surface."""
    p, t, n = atelier.mailler(f, bas, haut, cible, pas, doux)
    if len(t) > cible * 1.08:
        p, t = fs.simplify(p.astype(np.float32), t.astype(np.int32), target_count=int(cible), agg=9); p = p.astype(float)
        for _ in range(2): p = p - np.clip(f(p), -.01, .01)[:, None] * grad(f, p) * .9
        n = grad(f, p, doux); a = p[t]
        if (np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]) * n[t].mean(1)).sum() < 0: t = t[:, ::-1]
    return p, t.astype(int), n
def anneau_sections(S, ferme_bouts=True):
    """Sections fermées successives S[k, n, 3] -> maillage orienté, normales lissées."""
    k, n, _ = S.shape; V = S.reshape(-1, 3); F = []
    for i in range(k - 1):
        for j in range(n): q = (j + 1) % n; F += [(i * n + j, i * n + q, (i + 1) * n + j), (i * n + q, (i + 1) * n + q, (i + 1) * n + j)]
    if ferme_bouts:
        V = np.vstack([V, S[0].mean(0), S[-1].mean(0)])
        for j in range(n): q = (j + 1) % n; F += [(k * n, q, j), (k * n + 1, (k - 1) * n + j, (k - 1) * n + q)]
    F = oriente_dehors(V, np.array(F)); return V, F, normales(V, F)
def feuille(base, dir_, haut, long, larg, creux=.18, courbe=.25, ep=.012, nl=7, nw=2, pointe=.75, ondul=0.0):
    """Feuille pleine en amande : gouttière au milieu, bout qui retombe."""
    b, d, h = A(*base), A(*dir_), A(*haut); d /= np.linalg.norm(d); h = h - d * (h @ d); h /= np.linalg.norm(h); l = np.cross(d, h); S = []
    for t in np.linspace(0, 1, nl):
        w = larg * max(np.sin(np.pi * t ** pointe) ** .8, .04); c = b + d * long * t * (1 - .12 * abs(courbe) * t) - h * long * courbe * t * t; x = np.linspace(-1, 1, 2 * nw + 1)
        z = creux * w * np.abs(x) ** 1.3 + ondul * w * np.sin(t * 14) * np.abs(x); e = ep * (1 - .85 * np.abs(x)) * (1 - .5 * t)
        S.append(np.vstack([c + l * (x * w)[:, None] + h * (z + e)[:, None], (c + l * (x * w)[:, None] + h * (z - e)[:, None])[::-1][1:-1]]))
    return anneau_sections(np.array(S))
def fusionne(*m):
    V, F, N, n = [], [], [], 0
    for v, f, no in m: V.append(v); F.append(f + n); N.append(no); n += len(v)
    return np.vstack(V), np.vstack(F), np.vstack(N)
def calotte(c, r, dir_, demi, n=14, m=5, ep=.10):
    """Paupière : calotte de sphère d'axe dir_, demi-angle en degrés, bord épais replié sur l'œil."""
    d = A(*dir_); d /= np.linalg.norm(d); x = np.cross(d, A(0, 0, 1) if abs(d[2]) < .9 else A(0, 1, 0)); x /= np.linalg.norm(x); y = np.cross(d, x); S = []; a = np.linspace(0, PI2, n, endpoint=False); D = np.radians(demi)
    for t, k in [(D * i / m, 1 + ep) for i in range(m)] + [(D, 1 + ep * .92), (D + .05, 1 + ep * .45), (D + .03, .97)]: S.append(A(*c) + r * k * (np.cos(t) * d + np.sin(max(t, .01)) * (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y)))
    V, F, N = anneau_sections(np.array(S), False); F = oriente_n(V, F, np.vstack([(V[:n * (m + 2)] - A(*c)), V[n * (m + 2):] * 0 + d * .0 + (V[n * (m + 2):] - A(*c))])); return V, F, normales(V, F)
