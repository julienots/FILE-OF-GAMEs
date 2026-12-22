"""Fabrique kit/props/ : meubles et objets scannés (Poly Haven, CC0) allégés pour téléphone.

    PY=bl/bin/python                      # Blender en module (bpy 5.1)
    $PY tools/assets/make_props.py bake  SRC TMP [nom ...]   # un objet à la fois, reprise possible (TMP/nom.npz + images)
    $PY tools/assets/make_props.py pack  SRC TMP             # planches communes, props.glb, catalogue.json, CATALOGUE.md
SRC = dossier ph/models, TMP = dossier de travail.

Chaque objet : pièces fusionnées, vitres et flammes retirées, faces invisibles supprimées, décimation,
dépliage neuf, puis couleur, normales, occlusion, rugosité et métal recuits depuis le modèle d'origine.
Repère de sortie (Godot) : centré en x et z, posé sur y = 0, façade vers +Z, taille réelle.
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "kit", "props")

# nom: (source, filtre de noeuds, triangles, pixels de la tuile, options)
# options : yaw (degrés, autour de la verticale), pitch/roll, close (portes refermées), scale, pose (sol, mur, plafond, table),
#           feu (la flamme retirée donne le point de lumière), only/skip matières.
P = {
 # couchage
 "lit_gothique": ("GothicBed_01", "", 1500, 512, {"d": "Lit sculpté à une place"}),
 "lit_fer": ("old_bed_frame", "", 2400, 512, {"d": "Sommier de fer rouillé"}),
 "banquette": ("vintage_day_bed", "", 1300, 512, {"d": "Lit de jour"}),
 # tables
 "table_longue": ("WoodenTable_01", "", 400, 512, {"d": "Longue table basse de bois"}),
 "table_manger": ("dining_table", "", 760, 512, {"d": "Table de salle à manger et sa nappe"}),
 "table_ronde": ("gothic_coffee_table", "", 1100, 512, {"d": "Table basse gothique"}),
 "gueridon": ("side_table_01", "", 500, 256, {"d": "Guéridon"}),
 "sellette": ("WoodenTable_02", "", 340, 256, {"d": "Petite sellette de bois"}),
 # sièges
 "chaise": ("dining_chair_02", "", 700, 512, {"d": "Chaise de salle à manger"}),
 "chaise_haute": ("WoodenChair_01", "", 900, 512, {"d": "Chaise de bois à haut dossier"}),
 "fauteuil": ("ArmChair_01", "", 1000, 512, {"d": "Fauteuil capitonné"}),
 "fauteuil_bascule": ("Rockingchair_01", "", 1000, 512, {"d": "Fauteuil à bascule"}),
 "canape": ("Sofa_01", "", 1100, 512, {"d": "Canapé"}),
 "tabouret": ("wooden_stool_01", "", 360, 256, {"d": "Tabouret de bois"}),
 "tabouret_fer": ("metal_stool_01", "", 400, 256, {"d": "Tabouret de fer"}),
 "banc": ("painted_wooden_bench", "", 420, 256, {"d": "Banc de bois peint"}),
 # rangement
 "armoire_gothique": ("GothicCabinet_01", "", 1500, 512, {"close": 1, "d": "Grande armoire gothique"}),
 "commode_gothique": ("GothicCommode_01", "", 1200, 512, {"d": "Commode gothique et son miroir"}),
 "chevet": ("ClassicNightstand_01", "", 460, 256, {"d": "Table de chevet"}),
 "vitrine": ("vintage_cabinet_01", "", 1500, 512, {"close": 1, "d": "Grande vitrine à vaisselle"}),
 "buffet": ("painted_wooden_cabinet", "", 640, 512, {"close": 1, "d": "Buffet de bois peint"}),
 "bibliotheque": ("wooden_bookshelf_worn", "", 700, 512, {"d": "Bibliothèque usée, vide"}),
 "livres": ("book_encyclopedia_set_01", "", 640, 512, {"d": "Rangée de vingt livres", "pose": "table"}),
 "livre": ("book_encyclopedia_set_01", "book01$", 90, 128, {"d": "Livre debout", "pose": "table"}),
 "malle": ("treasure_chest", "", 1500, 512, {"d": "Coffre ferré"}),
 "valise_a": ("vintage_suitcase", "suitcase_01", 420, 256, {"d": "Valise debout"}),
 "valise_b": ("vintage_suitcase", "suitcase_02", 420, 256, {"d": "Valise debout"}),
 "caisse": ("wooden_crate_01", "", 420, 256, {"d": "Caisse de bois"}),
 "caisse_longue": ("wooden_crate_02", "", 420, 256, {"d": "Caisse longue"}),
 "tonneau_a": ("wooden_barrels_01", "barrel01", 900, 512, {"d": "Tonneau"}),
 "tonneau_b": ("wooden_barrels_01", "barrel02", 900, 256, {"d": "Tonneau"}),
 "tonneau_vin": ("wine_barrel_01", "", 800, 256, {"d": "Barrique"}),
 "tonneau_brise": ("wooden_barrels_01", "piece01", 420, 256, {"d": "Tonneau éventré"}),
 "seau": ("wooden_bucket_01", "", 480, 256, {"d": "Seau de bois"}),
 "panier": ("wicker_basket_01", "", 1100, 256, {"d": "Panier d'osier"}),
 # lumière
 "lustre": ("Chandelier_01", "", 2400, 512, {"pose": "plafond", "d": "Lustre de cristal"}),
 "lustre_lanternes": ("lantern_chandelier_01", "", 1500, 512, {"pose": "plafond", "d": "Suspension à lanternes"}),
 "chandelier": ("brass_candleholders", "holder_03", 1000, 256, {"pose": "table", "feu": 1, "d": "Grand chandelier à branches"}),
 "bougeoir_double": ("brass_candleholders", "holder_02", 480, 256, {"pose": "table", "feu": 1, "d": "Bougeoir à branches"}),
 "bougeoir": ("brass_candleholders", "holder_01", 260, 128, {"pose": "table", "feu": 1, "d": "Bougeoir de laiton"}),
 "bougeoir_bois": ("wooden_candlestick", "", 300, 256, {"pose": "table", "d": "Bougeoir de bois"}),
 "lampe_huile": ("vintage_oil_lamp", "", 560, 256, {"pose": "table", "feu": 1, "d": "Lampe à huile"}),
 "lanterne": ("wooden_lantern_01", "", 640, 256, {"pose": "table", "d": "Lanterne de bois"}),
 "lanterne_laiton": ("Lantern_01", "", 1000, 256, {"pose": "table", "d": "Lanterne de laiton"}),
 # décor
 "horloge": ("vintage_grandfather_clock_01", "", 1100, 512, {"d": "Horloge de parquet"}),
 "pendule": ("mantel_clock_01", "", 520, 256, {"pose": "table", "d": "Pendule de cheminée"}),
 "miroir": ("ornate_mirror_01", "", 500, 256, {"pose": "mur", "d": "Miroir ouvragé"}),
 "cadre_a": ("fancy_picture_frame_01", "", 260, 256, {"pose": "mur", "d": "Tableau, cadre doré"}),
 "cadre_b": ("fancy_picture_frame_02", "", 520, 256, {"pose": "mur", "d": "Tableau, cadre mouluré"}),
 "tete_taureau": ("bull_head", "", 700, 256, {"pose": "mur", "d": "Tête de taureau"}),
 "tete_lion": ("lion_head", "", 700, 256, {"pose": "mur", "d": "Mufle de lion en pierre"}),
 "buste": ("marble_bust_01", "", 800, 256, {"pose": "table", "d": "Buste de marbre"}),
 "cheval_bronze": ("horse_statue_01", "", 700, 256, {"pose": "table", "d": "Petit cheval de bronze"}),
 "statue_gothique": ("gothic_statue", "", 1500, 512, {"d": "Statue ailée"}),
 "rouet": ("spinning_wheel_01", "", 1300, 512, {"d": "Rouet"}),
 # cuisine
 "poele": ("barrel_stove", "", 900, 512, {"d": "Poêle de fonte"}),
 "marmite": ("brass_pot_01", "", 320, 256, {"pose": "table", "d": "Pot de laiton"}),
 "cruche": ("jug_01", "", 340, 256, {"pose": "table", "d": "Cruche"}),
 "vase": ("ceramic_vase_02", "", 360, 256, {"pose": "table", "d": "Vase"}),
 "bol": ("wooden_bowl_01", "", 260, 128, {"pose": "table", "d": "Bol de bois"}),
 "theiere": ("tea_set_01", "teapot", 420, 128, {"pose": "table", "d": "Théière"}),
 "tasse": ("tea_set_01", "cup_small_01", 200, 128, {"pose": "table", "d": "Tasse"}),
 "assiette": ("tea_set_01", "plate_large_circular", 120, 128, {"pose": "table", "d": "Assiette"}),
 "bouteille_a": ("wine_bottles_01", "bordeaux", 180, 128, {"pose": "table", "d": "Bouteille"}),
 "bouteille_b": ("wine_bottles_01", "alsace", 180, 128, {"pose": "table", "d": "Bouteille"}),
 "bouteille_c": ("wine_bottles_01", "champagne", 180, 128, {"pose": "table", "d": "Bouteille"}),
 # outils
 "hache": ("wooden_axe_03", "", 260, 256, {"d": "Hache, debout"}),
 "pelle": ("rusted_spade_01", "", 280, 256, {"d": "Bêche rouillée, debout"}),
 "pioche": ("picke_dirty_01", "", 300, 256, {"d": "Pioche, debout"}),
 "machette": ("machete", "", 180, 128, {"d": "Machette, debout"}),
 "echelle": ("wooden_ladder", "", 460, 256, {"d": "Escabeau de bois"}),
 "bequilles": ("vintage_crutches_01", "", 500, 256, {"d": "Paire de béquilles"}),
 "fusil": ("bolt_action_rifle_7_62", "^(?!.*(scope|bullet|wrap)).*$", 760, 256, {"pose": "table", "d": "Fusil à verrou"}),
 "masque": ("old_gas_mask", "", 900, 256, {"pose": "table", "d": "Vieux masque à cartouche"}),
 # dehors
 "grille": ("large_iron_gate", "", 1500, 512, {"d": "Grande grille de fer, deux battants"}),
 "grille_gauche": ("large_iron_gate", "left_door", 800, 256, {"d": "Battant gauche de la grille"}),
 "grille_droite": ("large_iron_gate", "right_door", 800, 256, {"d": "Battant droit de la grille"}),
 "porte_chateau": ("large_castle_door", "", 900, 512, {"close": 1, "d": "Porte de château ferrée"}),
 "canon": ("cannon_01", "", 1700, 512, {"d": "Canon sur affût"}),
 "foyer": ("stone_fire_pit", "", 600, 256, {"d": "Cercle de pierres d'un feu"}),
 "ponton_a": ("modular_wooden_pier", "section_01", 1500, 512, {"d": "Travée de ponton"}),
 "ponton_b": ("modular_wooden_pier", "section_02", 1200, 512, {"d": "Travée de ponton"}),
 "ponton_planches": ("modular_wooden_pier", "pier_planks$", 500, 512, {"d": "Tablier de planches (pont)"}),
}
DROP = ("glass", "flame", "clearwater")   # matières retirées (vitres, flammes)
KEEP = ("wine_bottles",)
GLASS = {"glass_orange": (.05, .018, .006), "glass_yellow": (.035, .04, .012), "glass_green": (.008, .022, .01), "wine_red": (.03, .004, .006), "wine_clear": (.03, .035, .012)}


def bake(src, tmp, names):
    import bpy, re
    from mathutils import Vector, Matrix
    from mathutils.bvhtree import BVHTree

    def reset():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.render.threads_mode = "FIXED"
        sc.render.threads = int(os.environ.get("FILS", "2"))
        sc.cycles.use_denoising = False
        w = bpy.data.worlds.new("w"); sc.world = w
        return sc

    def only(ob, more=()):
        bpy.ops.object.select_all(action="DESELECT")
        for o in more: o.select_set(True)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob

    for name in names:
        s, pat, tris, px, opt = P[name]
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=f"{src}/{s}/{s}.gltf", merge_vertices=True)
        obs = [o for o in sc.objects if o.type == "MESH" and (not pat or re.search(pat, o.name))]
        flames = []
        for o in obs:
            if opt.get("close") and any(k in o.name for k in ("door", "right", "left")) or (opt.get("close") and "Cube" in o.name):
                o.rotation_mode = "QUATERNION"; o.rotation_quaternion = (1, 0, 0, 0)
        bpy.context.view_layer.update()
        for o in obs:
            mw = o.matrix_world.copy(); o.parent = None
            if o.data.shape_keys: o.shape_key_clear()
            o.data = o.data.copy(); o.data.transform(mw); o.matrix_world = Matrix.Identity(4)
            if mw.determinant() < 0: o.data.flip_normals()
            drop = [i for i, m in enumerate(o.data.materials) if m and (any(k in m.name for k in DROP) and "glass_" not in m.name or m.name.endswith("_01_lamp")) and not any(k in s for k in KEEP)]
            if drop:
                import bmesh
                bm = bmesh.new(); bm.from_mesh(o.data)
                fs = [f for f in bm.faces if f.material_index in drop]
                fl = [i for i in drop if "flame" in o.data.materials[i].name]
                if opt.get("feu") and fl:
                    # Un point par flamme : composantes proches regroupées.
                    pts = [f.calc_center_median() for f in fs if f.material_index in fl]
                    for q in pts:
                        for g in flames:
                            if (g[0] / g[1] - q).length < .035: g[0] += q; g[1] += 1; break
                        else: flames.append([q.copy(), 1])
                bmesh.ops.delete(bm, geom=fs, context="FACES")
                bm.to_mesh(o.data); bm.free()
        obs = [o for o in obs if len(o.data.polygons)]
        only(obs[0], obs)
        if len(obs) > 1: bpy.ops.object.join()
        hi = bpy.context.view_layer.objects.active
        for o in list(sc.objects):
            if o != hi: bpy.data.objects.remove(o)
        rot = Matrix.Rotation(math.radians(opt.get("yaw", 0)), 4, "Z") @ Matrix.Rotation(math.radians(opt.get("pitch", 0)), 4, "X") @ Matrix.Rotation(math.radians(opt.get("roll", 0)), 4, "Y")
        rot = rot @ Matrix.Scale(opt.get("scale", 1.0), 4)
        hi.data.transform(rot)
        co = np.empty(len(hi.data.vertices) * 3, np.float32); hi.data.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        lo, hh = co.min(0), co.max(0)
        off = Vector((-(lo[0] + hh[0]) / 2, -(lo[1] + hh[1]) / 2, -lo[2]))
        hi.data.transform(Matrix.Translation(off)); size = hh - lo
        fires = [list(rot @ (g[0] / g[1]) + off) for g in flames]
        diag = float(np.linalg.norm(size))

        # --- version légère
        low = hi.copy(); low.data = hi.data.copy(); sc.collection.objects.link(low); low.name = "low"
        only(low)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=max(1e-5, diag * 2e-5)); bpy.ops.mesh.delete_loose()
        bpy.ops.object.mode_set(mode="OBJECT")
        def count(): return sum(len(p.vertices) - 2 for p in low.data.polygons)
        def dec(n):
            import bmesh
            for _ in range(5):      # la réduction s'arrête parfois trop tôt sur les objets en nombreuses pièces
                c = count()
                if c <= n * 1.08: return
                m = low.modifiers.new("d", "DECIMATE"); m.ratio = n / c; m.use_collapse_triangulate = True
                bpy.ops.object.modifier_apply(modifier="d")
                if count() > c * .93: break
            c = count()
            if c <= n * 1.15 or n >= 40000: return
            bm = bmesh.new(); bm.from_mesh(low.data); seen = set(); parts = []
            for f in bm.faces:
                if f in seen: continue
                st, part = [f], []; seen.add(f)
                while st:
                    q = st.pop(); part.append(q)
                    for e in q.edges:
                        for h in e.link_faces:
                            if h not in seen: seen.add(h); st.append(h)
                parts.append((sum(h.calc_area() for h in part), part))
            parts.sort(key=lambda t: t[0]); dead = []
            for ar, part in parts:      # les plus petites pièces partent en premier
                if c <= n * 1.05: break
                dead += part; c -= sum(len(h.verts) - 2 for h in part)
            bmesh.ops.delete(bm, geom=dead, context="FACES"); bm.to_mesh(low.data); bm.free()
        dec(40000)
        # faces cachées (dos des tiroirs, intérieur des caissons, dessous au sol)
        rng = np.random.default_rng(1)
        d = rng.normal(size=(40, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
        dirs = [Vector(x) for x in d]
        def cull(mesh):
            import bmesh
            bm = bmesh.new(); bm.from_mesh(mesh); bvh = BVHTree.FromBMesh(bm)
            eps = diag * 4e-4; dead = []
            for f in bm.faces:
                c = f.calc_center_median(); n = f.normal
                if opt.get("pose", "sol") in ("sol", "table") and c.z < .012 and n.z < -.8: dead.append(f); continue
                o = c + n * eps
                for v in dirs:
                    w = v if v.dot(n) > 0 else -v
                    if bvh.ray_cast(o, w)[0] is None: break
                else: dead.append(f)
            bmesh.ops.delete(bm, geom=dead, context="FACES"); bm.to_mesh(mesh); bm.free()
            return len(dead)
        if not opt.get("deux"): cull(low.data)
        dec(tris)
        only(low)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.delete_loose()
        bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.quads_convert_to_tris()
        bpy.ops.object.mode_set(mode="OBJECT")
        while low.data.uv_layers: low.data.uv_layers.remove(low.data.uv_layers[0])
        low.data.uv_layers.new(name="UVMap")
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(48))
        m = low.modifiers.new("n", "WEIGHTED_NORMAL"); m.keep_sharp = True; m.weight = 80
        bpy.ops.object.modifier_apply(modifier="n")
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0, correct_aspect=False, scale_to_bounds=False)
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", margin_method="FRACTION", margin=(3.0 if px > 128 else 2.0) / px, shape_method="CONCAVE")
        bpy.ops.object.mode_set(mode="OBJECT")

        # --- cuisson
        low.data.materials.clear(); lm = bpy.data.materials.new("low"); low.data.materials.append(lm); lm.use_nodes = True
        nt = lm.node_tree; tn = nt.nodes.new("ShaderNodeTexImage"); nt.nodes.active = tn
        B = sc.render.bake; B.use_selected_to_active = True; B.use_cage = True
        ext = min(max(diag * .012, .002), .03) * opt.get("ext", 1.0)
        B.cage_extrusion = ext; B.max_ray_distance = ext * 3.0; B.margin = 8; B.margin_type = "EXTEND"
        img = {}
        def run(kind, typ, samples, **kw):
            im = bpy.data.images.new(kind, px, px, alpha=False, float_buffer=True); im.colorspace_settings.name = "Non-Color"
            tn.image = im; sc.cycles.samples = samples
            only(low, [hi]); bpy.ops.object.bake(type=typ, **kw)
            a = np.empty(px * px * 4, np.float32); im.pixels.foreach_get(a); img[kind] = a.reshape(px, px, 4)[::-1, :, :3].copy()
        run("nor", "NORMAL", 6)
        sc.world.light_settings.distance = max(.12, diag * .18)
        run("ao", "AO", 24)
        def wire(which):
            for m in hi.data.materials:
                t = m.node_tree; pr = next((n for n in t.nodes if n.type == "BSDF_PRINCIPLED"), None)
                out = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
                em = t.nodes.get("cuire") or t.nodes.new("ShaderNodeEmission"); em.name = "cuire"
                for l in list(em.inputs[0].links): t.links.remove(l)
                sock = pr.inputs[which] if pr else None
                if sock is None: em.inputs[0].default_value = (.5, .5, .5, 1)
                elif sock.links: t.links.new(sock.links[0].from_socket, em.inputs[0])
                else:
                    v = sock.default_value; em.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
                t.links.new(em.outputs[0], out.inputs[0])
        for k, w in (("col", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic")):
            wire(w)
            for m in hi.data.materials:     # verre des bouteilles : opaque et sombre
                g = next((c for t, c in GLASS.items() if t in m.name), None) if k != "metal" else None
                if g:
                    e = m.node_tree.nodes["cuire"].inputs[0]
                    for l in list(e.links): m.node_tree.links.remove(l)
                    e.default_value = (*g, 1) if k == "col" else (.12, .12, .12, 1)
            run(k, "EMIT", 6)

        me = low.data; me.calc_loop_triangles(); n = len(me.loops)
        v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", v); v = v.reshape(-1, 3)
        li = np.empty(n, np.int32); me.loops.foreach_get("vertex_index", li)
        uv = np.empty(n * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv)
        nn = np.empty(n * 3, np.float32); me.corner_normals.foreach_get("vector", nn)
        tri = np.array([t.loops[:] for t in me.loop_triangles], np.int32)
        np.savez_compressed(f"{tmp}/{name}.npz", v=v, li=li, uv=uv.reshape(-1, 2), n=nn.reshape(-1, 3), tri=tri,
                            size=size[[0, 2, 1]], fires=np.array([[f[0], f[2], -f[1]] for f in fires], np.float32), hi=len(hi.data.polygons), **{k: a.astype(np.float16) for k, a in img.items()})
        print("ok", name, "triangles", len(tri), "/", len(hi.data.polygons), "taille", np.round(size[[0, 2, 1]], 2), "feux", len(fires), flush=True)


def fill(a, hole):
    """Prolonge la couleur dans les vides (pas de liseré dans les mipmaps)."""
    from scipy import ndimage
    if not hole.any() or hole.all(): return a
    idx = ndimage.distance_transform_edt(hole, return_distances=False, return_indices=True)
    return a[tuple(idx)]


def pack(src, tmp):
    import bpy
    from PIL import Image
    S = 2048
    names = [n for n in P if os.path.exists(f"{tmp}/{n}.npz")]
    # tuiles : grandes d'abord, grille par puissances de deux
    order = sorted(names, key=lambda n: -P[n][3])
    sheets, place, free = 0, {}, []
    def alloc(px):
        nonlocal sheets
        c = [f for f in free if f[3] >= px]
        if not c:
            free.append((sheets, 0, 0, S)); sheets += 1; c = [free[-1]]
        f = min(c, key=lambda f: (f[3], f[0], f[2], f[1])); free.remove(f)
        s, x, y, w = f
        while w > px:
            w //= 2
            free.extend([(s, x + w, y, w), (s, x, y + w, w), (s, x + w, y + w, w)])
        return s, x, y
    for n in order: place[n] = alloc(P[n][3])
    for q in range(sheets):
        col = np.zeros((S, S, 3), np.float32); nor = np.zeros((S, S, 3), np.float32) + (.5, .5, 1); orm = np.zeros((S, S, 3), np.float32) + (1, .8, 0)
        for n in names:
            s, x, y = place[n]
            if s != q: continue
            px = P[n][3]; d = np.load(f"{tmp}/{n}.npz")
            c = d["col"].astype(np.float32); hole = (np.abs(d["nor"].astype(np.float32)).sum(2) < 1e-4)
            c = np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)
            g = lambda k: fill(d[k].astype(np.float32), hole)
            sl = np.s_[y:y + px, x:x + px]
            nn = g("nor") * 2 - 1; nn /= np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-4)
            ao = np.clip(g("ao")[..., 0], 0, 1)
            col[sl] = fill(c, hole) * (.62 + .38 * ao)[..., None]; nor[sl] = nn * .5 + .5
            orm[sl] = np.stack([ao, g("rough")[..., 0], g("metal")[..., 0]], 2)
        im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
        im(col).save(f"{OUT}/props{q}_col.jpg", quality=92, subsampling=0)
        im(nor).save(f"{OUT}/props{q}_nor.jpg", quality=94, subsampling=0)
        im(orm).resize((S // 2, S // 2), Image.BOX).save(f"{OUT}/props{q}_orm.jpg", quality=90, subsampling=0)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cat = {}
    for n in names:
        d = np.load(f"{tmp}/{n}.npz"); s, x, y = place[n]; px = P[n][3]
        me = bpy.data.meshes.new(n); me.from_pydata(d["v"].tolist(), [], d["li"][d["tri"]].tolist())
        L = d["tri"].reshape(-1); uv = d["uv"][L].copy()
        uv[:, 0] = (x + uv[:, 0] * px) / S; uv[:, 1] = 1 - (y + (1 - uv[:, 1]) * px) / S
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.reshape(-1))
        me.polygons.foreach_set("use_smooth", np.ones(len(d["tri"]), bool)); me.normals_split_custom_set(d["n"][L].tolist())
        ob = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(ob)
        v = d["v"]
        size = [round(float(t), 3) for t in d["size"]]
        cat[n] = {"p": s, "t": size, "tri": int(len(d["tri"])), "pose": P[n][4].get("pose", "sol"), "d": P[n][4].get("d", ""),
                  "feux": [[round(float(c), 3) for c in f] for f in d["fires"]]}
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/props.glb", export_format="GLB", export_materials="NONE", export_yup=True, export_normals=True, export_tangents=False, export_animations=False)
    json.dump(cat, open(f"{OUT}/catalogue.json", "w"), ensure_ascii=False, indent=0)
    with open(f"{OUT}/CATALOGUE.md", "w") as f:
        f.write("# Catalogue des objets\n\nProduit par `tools/assets/make_props.py`. Usage : `Props.place(parent, \"chaise\", transform, true)`.\n"
                "Origine au centre de la base (y = 0), façade vers +Z, mètres. « mur » : dos vers -Z. « plafond » : accrocher à y = plafond - hauteur.\n\n"
                "| Nom | Description | Largeur (x) | Hauteur (y) | Profondeur (z) | Triangles | Pose | Flammes | Planche | Source |\n|---|---|---|---|---|---|---|---|---|---|\n")
        for n in names:
            c = cat[n]; f.write(f"| `{n}` | {c['d']} | {c['t'][0]:.2f} | {c['t'][1]:.2f} | {c['t'][2]:.2f} | {c['tri']} | {c['pose']} | {len(c['feux']) or ''} | {c['p']} | {P[n][0]} |\n")
    with open(f"{OUT}/SOURCES.md", "w") as f:
        f.write("# Sources\n\nModèles et textures Poly Haven, licence CC0 1.0 (https://polyhaven.com/license), allégés et recuits par `tools/assets/make_props.py`.\n\n")
        for s in sorted({P[n][0] for n in names}): f.write(f"- {s} : https://polyhaven.com/a/{s}\n")
    print(len(names), "objets,", sheets, "planches", sum(c["tri"] for c in cat.values()), "triangles")


if __name__ == "__main__":
    mode, src, tmp = sys.argv[1:4]
    os.makedirs(tmp, exist_ok=True); os.makedirs(OUT, exist_ok=True)
    if mode == "bake":
        for n in (sys.argv[4:] or [n for n in P if not os.path.exists(f"{tmp}/{n}.npz")]):
            try: bake(src, tmp, [n])
            except Exception as e:
                import traceback; traceback.print_exc(); print("ECHEC", n, e, flush=True)
    else: pack(src, tmp)
