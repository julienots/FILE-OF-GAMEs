"""Atelier : assemble les pièces d'un personnage, déplie, cuit l'occlusion (Cycles), peint, pose les os, anime, exporte."""
import bpy, numpy as np, json, os, sys, time
from PIL import Image
from scipy import ndimage
from formes import *
SORTIE = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../persos"))

class Perso:
    def __init__(s, nom, hauteur):
        s.nom, s.hauteur, s.os, s.parents, s.pieces, s.palettes = nom, hauteur, {}, {}, [], []
        s.ressorts = []; s.rayons = {}   # rayon de chair autour des os larges (ventre, buste)
        s.bouche = None; s.taille_tex = 1024
    # --- os : nom -> (tête, queue)
    def ose(s, nom, a, b, parent):
        s.os[nom] = (A(*a), A(*b)); s.parents[nom] = parent
    def ose2(s, nom, a, b, parent):
        for c, m in (("g", 1), ("d", -1)):
            p = parent + "_" + c if parent + "_" + c in s.os else parent
            s.ose(f"{nom}_{c}", (a[0] * m, a[1], a[2]), (b[0] * m, b[1], b[2]), p)
    # --- pièces
    def piece(s, nom, maille, poids, peint, mat=0.0, emi=0.0, dens=1.0, occ=1.0, lum=0.0, fente=0.0):
        """poids : nom d'os, ou liste d'os (mélange par distance), ou ([os], douceur). peint : couleur ou f(p,n,pal)->rgb."""
        s.pieces.append(dict(nom=nom, m=maille, poids=poids, peint=peint, mat=mat, emi=emi, dens=dens, occ=occ, lum=lum, fente=fente))
    def piece2(s, nom, maille, poids, peint, **k):
        """La pièce est donnée pour le côté gauche (+X) ; l'autre est son miroir. {c} dans poids = côté."""
        V, F, N = maille; w = poids
        def cote(c):
            if isinstance(w, str): return w.replace("{c}", c)
            if isinstance(w, tuple): return ([o.replace("{c}", c) for o in w[0]], w[1])
            return [o.replace("{c}", c) for o in w]
        s.piece(nom + "_g", (V, F, N), cote("g"), peint, **k)
        M = A(-1, 1, 1); s.piece(nom + "_d", (V * M, F[:, ::-1], N * M), cote("d"), peint, **k)

    def _poids(s, V, w):
        noms = list(s.os)
        out = np.zeros((len(V), len(noms)))
        if isinstance(w, str): out[:, noms.index(w)] = 1; return out
        lst, k = w if isinstance(w, tuple) else (w, .05)
        D = []
        for o in lst:
            a, b = s.os[o]; ab = b - a; t = np.clip(((V - a) @ ab) / (ab @ ab), 0, 1); D.append(np.maximum(np.linalg.norm(V - a - t[:, None] * ab, axis=1) - s.rayons.get(o, .08 if o in ('torse', 'bassin') else 0), 0))
        D = np.array(D).T; x = np.exp(-((D - D.min(1, keepdims=True)) / k) ** 1.4); x[x < .02] = 0
        i = np.argsort(-x, 1)[:, 4:]; np.put_along_axis(x, i, 0, 1); x /= x.sum(1, keepdims=True)
        for j, o in enumerate(lst): out[:, noms.index(o)] = x[:, j]
        return out

    def construire(s):
        t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True)
        V, F, N, W, mat, emi, fen, pid = [], [], [], [], [], [], [], []; n = 0
        for i, q in enumerate(s.pieces):
            v, f, no = q["m"]; V.append(v); F.append(f + n); N.append(no); W.append(s._poids(v, q["poids"])); n += len(v)
            mat += [q["mat"]] * len(v); emi += [q["emi"]] * len(v); fen += [q["fente"]] * len(v); pid += [i] * len(f)
        s.V, s.F, s.N, s.W = map(np.vstack, (V, F, N, W)); s.pid = np.array(pid); srt = np.sort(s.F, 1); _, iu = np.unique(srt, axis=0, return_index=True); aire = np.linalg.norm(np.cross(s.V[s.F[:, 1]] - s.V[s.F[:, 0]], s.V[s.F[:, 2]] - s.V[s.F[:, 0]]), axis=1); gd = np.zeros(len(s.F), bool); gd[iu] = True; gd &= aire > 1e-9; s.F, s.pid = s.F[gd], s.pid[gd]; s.tris = len(s.F)
        me = bpy.data.meshes.new(s.nom); me.from_pydata(s.V.tolist(), [], s.F.tolist()); me.polygons.foreach_set("use_smooth", np.ones(len(s.F), bool))
        me.normals_split_custom_set_from_vertices(s.N.tolist())
        c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.stack([mat, emi, fen, np.ones(n)], 1).ravel().astype(np.float32)); me.color_attributes.active_color = c
        o = bpy.data.objects.new(s.nom, me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True); s.obj = o
        # dépliage
        me.uv_layers.new(name="UVMap"); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=np.radians(68), island_margin=0.002, area_weight=0.3); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale()
        bpy.ops.object.mode_set(mode="OBJECT"); uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2)
        uv *= np.array([q["dens"] for q in s.pieces])[s.pid][:, None, None]; me.uv_layers[0].data.foreach_set("uv", uv.ravel())
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(rotate=True, margin=0.0035, margin_method="FRACTION"); bpy.ops.object.mode_set(mode="OBJECT")
        me.uv_layers[0].data.foreach_get("uv", uv2 := np.empty(uv.size, np.float32)); s.uv = uv2.reshape(-1, 3, 2)
        print(s.nom, "maillage", s.tris, "tris", round(time.time() - t0, 1), "s", flush=True)

    def occlusion(s, px=512, ech=48, dist=.42):
        sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = ech; sc.cycles.device = "CPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 3
        w = bpy.data.worlds.new("w"); sc.world = w; w.light_settings.distance = dist
        im = bpy.data.images.new("ao", px, px, float_buffer=True); m = bpy.data.materials.new("bake"); m.use_nodes = True; nt = m.node_tree
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; nt.nodes.active = t; s.obj.data.materials.append(m)
        # un sol, pour que le dessous des pieds et du corps s'assombrisse
        bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, -.01)); sol = bpy.context.object; s.obj.select_set(True); bpy.context.view_layer.objects.active = s.obj; sol.select_set(False)
        bpy.ops.object.bake(type="AO", margin=6, use_clear=True); a = np.array(im.pixels[:], np.float32).reshape(px, px, 4)[..., 0]
        bpy.data.objects.remove(sol); s.obj.data.materials.clear(); return a

    def peindre(s, ech_ao=48):
        t0 = time.time(); T = s.taille_tex * 2; ao = s.occlusion(ech=ech_ao)
        P = np.zeros((T, T, 3), np.float32); No = np.zeros((T, T, 3), np.float32); K = np.zeros((T, T), np.float32); Id = np.full((T, T), -1, np.int16)
        # courbure par sommet
        e = np.vstack([s.F[:, [0, 1]], s.F[:, [1, 2]], s.F[:, [2, 0]]]); d = s.V[e[:, 1]] - s.V[e[:, 0]]; k = ((s.N[e[:, 1]] - s.N[e[:, 0]]) * d).sum(1) / np.maximum((d * d).sum(1), 1e-8)
        kv = np.zeros(len(s.V)); c = np.zeros(len(s.V))
        for j in (0, 1): np.add.at(kv, e[:, j], k); np.add.at(c, e[:, j], 1)
        kv = kv / np.maximum(c, 1)
        U = s.uv * T
        for i in range(len(s.F)):
            a, b, c_ = U[i]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c_) - 1).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c_) + 1).astype(int); x0 = max(x0, 0); y0 = max(y0, 0); x1 = min(x1, T); y1 = min(y1, T)
            det = (b[0] - a[0]) * (c_[1] - a[1]) - (c_[0] - a[0]) * (b[1] - a[1])
            if abs(det) < 1e-9: continue
            X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); w1 = ((X - a[0]) * (c_[1] - a[1]) - (c_[0] - a[0]) * (Y - a[1])) / det; w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det; w0 = 1 - w1 - w2
            m = (w0 > -.02) & (w1 > -.02) & (w2 > -.02)
            if not m.any(): continue
            w = np.stack([w0[m], w1[m], w2[m]], 1); f = s.F[i]; yy, xx = Y[m].astype(int), X[m].astype(int)
            P[yy, xx] = w @ s.V[f]; No[yy, xx] = w @ s.N[f]; K[yy, xx] = w @ kv[f]; Id[yy, xx] = s.pid[i]
        ok = Id >= 0; No /= np.maximum(np.linalg.norm(No, axis=-1, keepdims=True), 1e-6)
        ao = ndimage.zoom(ao, T / ao.shape[0], order=1); ao = np.clip(ao, 0, 1)
        dist, (iy, ix) = ndimage.distance_transform_edt(~ok, return_indices=True)
        plat = np.nonzero(ok.ravel())[0]; ids = Id.ravel()[plat]; tri = np.argsort(ids, kind='stable'); plat = plat[tri]; bornes = np.searchsorted(ids[tri], np.arange(len(s.pieces) + 1)); Pf, Nf, Kf, Af = P.reshape(-1, 3), No.reshape(-1, 3), K.ravel(), ao.ravel()
        for h, pal in enumerate(s.palettes):
            C = np.zeros((T * T, 3), np.float32)
            for i, q in enumerate(s.pieces):
                m = plat[bornes[i]:bornes[i + 1]]
                if len(m) == 0: continue
                p, n = Pf[m].astype(float), Nf[m].astype(float); pe = q["peint"]
                col = np.broadcast_to(pal[pe], p.shape) if isinstance(pe, str) else pe(p, n, pal)
                a = Af[m]; a = np.clip((a - .12) / .8, 0, 1) ** 1.15; a = 1 - (1 - a) * .78 * q["occ"]
                # l'ombre vire vers une teinte plus saturée et plus froide, jamais vers le gris
                fonce = np.clip(col, 0, 1) ** 1.55 * A(.62, .5, .66); col = fonce + (col - fonce) * a[:, None]
                hk = np.clip(Kf[m] / 16 - .35, 0, 1) * .30 * q["occ"]; cl = 1 - (1 - col) * (1 - A(.55, .5, .42)); col = col + (cl - col) * hk[:, None]
                g = .90 + .10 * n[:, 2] + .10 * np.clip(p[:, 2] / s.hauteur - .35, -.35, .65) + q["lum"]; C[m] = np.clip(col * np.where(q["emi"] > 0, 1, g)[..., None] if np.ndim(g) else col, 0, 1)
            C = C.reshape(T, T, 3)[iy, ix]; C = C.reshape(T // 2, 2, T // 2, 2, 3).mean((1, 3)); C = C[::-1]
            Image.fromarray((np.clip(C, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{SORTIE}/{s.nom}_{h}.webp", quality=93, method=6)
        print(s.nom, "peinture", len(s.palettes), "habillages, remplissage", round(ok.mean(), 2), round(time.time() - t0, 1), "s", flush=True)

    def armature(s):
        ar = bpy.data.armatures.new("Squelette"); ob = bpy.data.objects.new("Squelette", ar); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode="EDIT")
        for n, (a, b) in s.os.items(): e = ar.edit_bones.new(n); e.head, e.tail = a, b
        for n, p in s.parents.items():
            if p: ar.edit_bones[n].parent = ar.edit_bones[p]
        bpy.ops.object.mode_set(mode="OBJECT"); s.arm = ob
        noms = list(s.os)
        for j, n in enumerate(noms):
            g = s.obj.vertex_groups.new(name=n); w = s.W[:, j]
            for i in np.nonzero(w)[0]: g.add([int(i)], float(w[i]), "REPLACE")
        s.obj.parent = ob; m = s.obj.modifiers.new("peau", "ARMATURE"); m.object = ob
        s.repos = {n: np.array(ar.bones[n].matrix_local.to_3x3()) for n in noms}

    def clips(s, dic):
        """dic : nom -> (durée, poses {os: (D 3x3, loc)}, étirements) échantillonnées régulièrement."""
        from mathutils import Matrix
        s.arm.animation_data_create()
        for nom, (duree, poses, ech) in dic.items():
            ac = bpy.data.actions.new(nom); sl = ac.slots.new(id_type="OBJECT", name=nom); cb = ac.layers.new("l").strips.new(type="KEYFRAME").channelbag(sl, ensure=True); fr = np.arange(len(poses)) * (duree * 30 / max(len(poses) - 1, 1))
            for o in s.os:
                R = s.repos[o]; q = np.array([Matrix((R.T @ po[o][0] @ R).tolist()).to_quaternion()[:] for po in poses]); L = np.array([R.T @ po[o][1] for po in poses])
                for i in range(1, len(q)):
                    if q[i] @ q[i - 1] < 0: q[i] *= -1
                s.arm.pose.bones[o].rotation_mode = "QUATERNION"
                for ch, D in (("rotation_quaternion", q), ("location", L)):
                    if ch == "location" and np.abs(L).max() < 1e-6: continue
                    for i in range(D.shape[1]):
                        fc = cb.fcurves.new(f'pose.bones["{o}"].{ch}', index=i); fc.keyframe_points.add(len(fr)); fc.keyframe_points.foreach_set("co", np.stack([fr, D[:, i]], 1).ravel()); fc.keyframe_points.foreach_set("interpolation", np.ones(len(fr), np.int32)); fc.update()
            e = np.array(ech); D = np.stack([e ** -.5, e, e ** -.5], 1)   # l'os racine pointe vers le haut : y local = vertical
            for i in range(3):
                fc = cb.fcurves.new('pose.bones["racine"].scale', index=i); fc.keyframe_points.add(len(fr)); fc.keyframe_points.foreach_set("co", np.stack([fr, D[:, i]], 1).ravel()); fc.keyframe_points.foreach_set("interpolation", np.ones(len(fr), np.int32)); fc.update()
            tr = s.arm.animation_data.nla_tracks.new(); tr.name = nom; st = tr.strips.new(nom, 0, ac); st.action_slot = sl; tr.mute = False; st.name = nom

    def exporter(s, fiche):
        for o in bpy.data.objects: o.select_set(True)
        m = bpy.data.materials.new("peau"); s.obj.data.materials.append(m)
        bpy.context.scene.render.fps = 30
        bpy.ops.export_scene.gltf(filepath=f"{SORTIE}/{s.nom}.glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1,
            export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True, export_def_bones=False, export_skins=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_tangents=False, export_morph=False, export_image_format="NONE", export_rest_position_armature=True, export_influence_nb=4)
        ch = f"{SORTIE}/fiches.json"; import fcntl
        with open(ch + ".verrou", "w") as v:
            fcntl.flock(v, fcntl.LOCK_EX); d = json.load(open(ch)) if os.path.exists(ch) else {}; d[s.nom] = dict(hauteur=s.hauteur, tris=s.tris, ressorts=s.ressorts, **fiche); json.dump(d, open(ch, "w"), indent=1, ensure_ascii=False, sort_keys=True)
        os.remove(ch + ".verrou")
        print(s.nom, "exporté", round(os.path.getsize(f"{SORTIE}/{s.nom}.glb") / 1024), "Ko", flush=True)
