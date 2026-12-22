"""Objets tenus par les habitants (Poly Haven, CC0) : lanterne et fusil allégés, livre ouvert modelé.
Usage : python make_human_props.py MODELES_POLYHAVEN JEU/kit/human"""
import sys, os, math, bpy, numpy as np
from mathutils import Matrix, Vector
src, dst = sys.argv[1:3]
def start(): bpy.ops.wm.read_factory_settings(use_empty=True)
def load(n, keep):
    start(); bpy.ops.import_scene.gltf(filepath=f"{src}/{n}/{n}.gltf"); O = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in O:
        if not keep(o.name): bpy.data.objects.remove(o, do_unlink=True)
    O = [o for o in bpy.context.scene.objects if o.type == "MESH"]; bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in O]; bpy.context.view_layer.objects.active = O[0]
    if len(O) > 1: bpy.ops.object.join()
    o = bpy.context.object; bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM"); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); return o
def shrink(o, n):
    for _ in range(3):
        bpy.context.view_layer.objects.active = o; m = o.modifiers.new("t", "TRIANGULATE"); bpy.ops.object.modifier_apply(modifier=m.name); k = len(o.data.polygons)
        if k <= n * 1.05: break
        m = o.modifiers.new("d", "DECIMATE"); m.ratio = n / k; bpy.ops.object.modifier_apply(modifier=m.name)
def out(o, n):
    """Export sans matière : repère du jeu (y en haut, avant -Z) obtenu par l'export glTF."""
    o.data.materials.clear(); o.name = o.data.name = n; o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{dst}/{n}.glb", export_format="GLB", use_selection=True, export_materials="NONE", export_animations=False); print(n, len(o.data.polygons), "triangles")
def tex(a, n, size=512):
    from PIL import Image
    for k, s in (("diff", "a"), ("nor_gl", "n"), ("arm", "o")):
        Image.open(f"{src}/{a}/textures/{a}{TAG}_{k}_1k.jpg").convert("RGB").resize((size, size), Image.LANCZOS).save(f"{dst}/{n}_{s}.jpg", quality=88)
        p = f"{dst}/{n}_{s}.jpg.import"
        if not os.path.exists(p): open(p, "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\ndetect_3d/compress_to=0\n' % (1 if s == "n" else 2))
# Lanterne : origine à la poignée, elle pend dessous.
o = load("Lantern_01", lambda n: "glass" not in n); shrink(o, 1300); o.data.transform(Matrix.Translation((0, 0, -.300))); out(o, "lantern"); TAG = "_brass"; tex("Lantern_01", "lantern")
# Fusil : canon vers l'avant, origine à la poignée de la crosse. Dans le fichier, le canon suit -X.
o = load("bolt_action_rifle_7_62", lambda n: "scope" not in n and "wrap" not in n and "access" not in n and "bullet" not in n and "mag" not in n); V = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get("co", V); V = V.reshape(-1, 3); print("fusil", V.min(0), V.max(0), [round(float(np.ptp(V[abs(V[:, 0] - x) < .03][:, 2])), 3) if (abs(V[:, 0] - x) < .03).any() else 0 for x in np.linspace(V[:, 0].min(), V[:, 0].max(), 12)])
shrink(o, 1500); TAG = ""; tex("bolt_action_rifle_7_62", "rifle"); RIFLE = o
o.data.transform(Matrix.Rotation(math.radians(90 if len(sys.argv) < 4 else float(sys.argv[3])), 4, "Z")); V = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get("co", V); V = V.reshape(-1, 3); print("après rotation", V.min(0), V.max(0))
butt = V[:, 1].min(); o.data.transform(Matrix.Translation((-(V[:, 0].min() + V[:, 0].max()) / 2, -(butt + .36), -float(np.median(V[abs(V[:, 1] - butt - .36) < .03][:, 2]))))); out(o, "rifle")
# Livre ouvert : deux blocs de pages bombés et une couverture (couleurs par sommet).
start(); v, f, c = [], [], []
def strip(prof, w, col, flip=False):
    b = len(v)
    for x, z in prof: v.extend([(x, -w / 2, z), (x, w / 2, z)])
    for i in range(len(prof) - 1): q = (b + 2 * i, b + 2 * i + 2, b + 2 * i + 3, b + 2 * i + 1); f.append(q[::-1] if flip else q); c.append(col)
pg = [(-.125, .012), (-.10, .022), (-.06, .028), (-.02, .022), (0, .010), (.02, .022), (.06, .028), (.10, .022), (.125, .012)]
strip(pg, .185, (.62, .55, .42)); cv = [(-.132, .010), (-.07, .001), (-.012, -.002), (.012, -.002), (.07, .001), (.132, .010)]; strip(cv, .20, (.10, .035, .025), True); strip([(x, z + .0025) for x, z in cv], .20, (.10, .035, .025))
for s in (-1, 1):
    b = len(v); v.extend([(x, s * .0925, z) for x, z in pg] + [(x, s * .0925, z0) for (x, _), z0 in zip(pg, [.008, .005, .001, -.001, -.001, -.001, .001, .005, .008])]); n = len(pg)
    for i in range(n - 1): q = (b + i, b + i + 1, b + n + i + 1, b + n + i); f.append(q if s > 0 else q[::-1]); c.append((.5, .43, .32))
me = bpy.data.meshes.new("book"); me.from_pydata(v, [], f); me.update(); a = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER"); L = [k for p, q in zip(me.polygons, c) for k in [(*q, 1.)] * p.loop_total]; a.data.foreach_set("color", np.array(L).ravel()); o = bpy.data.objects.new("book", me); bpy.context.scene.collection.objects.link(o); out(o, "book")
