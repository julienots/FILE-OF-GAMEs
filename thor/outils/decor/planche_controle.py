"""Planche de contrôle Cycles avec les vraies matières : planche_controle.py sortie.png nom[:azimut[:élévation[:zoom]]] ..."""
import sys, os, math, numpy as np, bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from noyau import CACHE; from mathutils import Vector
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../tex"); T = int(os.environ.get("T", 460)); COLS = int(os.environ.get("COLS", 4)); SPP = int(os.environ.get("SPP", 14))
for n in ("col", "nor"):
    if not os.path.exists(f"{CACHE}/_{n}.png") or os.path.getmtime(f"{CACHE}/_{n}.png") < os.path.getmtime(f"{TEX}/mat_{n}.webp"): Image.open(f"{TEX}/mat_{n}.webp").convert("RGB").resize((2048, 3072), Image.LANCZOS).save(f"{CACHE}/_{n}.png")
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; S.render.engine = "CYCLES"; S.cycles.device = "CPU"; S.cycles.samples = SPP; S.cycles.use_denoising = True; S.cycles.max_bounces = 3; S.render.threads_mode = "FIXED"; S.render.threads = 2; S.render.resolution_x = S.render.resolution_y = T; S.render.use_persistent_data = False; S.view_settings.view_transform = "Standard"; S.view_settings.exposure = 1.15
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.22, .27, .35, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .9
def soleil(e, r, c): l = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); l.data.energy = e; l.data.angle = .05; l.data.color = c; l.rotation_euler = r; S.collection.objects.link(l)
soleil(5.2, (.95, .1, .65), (1, .95, .88)); soleil(1.0, (1.1, 0, -2.2), (.6, .75, 1))
m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links; b = N["Principled BSDF"]; at = N.new("ShaderNodeVertexColor"); at.layer_name = "c"; sp = N.new("ShaderNodeSeparateColor"); L.new(at.outputs[0], sp.inputs[0]); uv = N.new("ShaderNodeUVMap"); uv.uv_map = "u"; su = N.new("ShaderNodeSeparateXYZ"); L.new(uv.outputs[0], su.inputs[0])
def M(op, a, b=None, c=None):
    n = N.new("ShaderNodeMath"); n.operation = op
    for i, x in enumerate((a, b, c)):
        if x is None: continue
        if isinstance(x, (int, float)): n.inputs[i].default_value = x
        else: L.new(x, n.inputs[i])
    return n.outputs[0]
ly = M("ROUND", M("DIVIDE", M("MULTIPLY", sp.outputs[1], 255.), 8.)); cx = M("MODULO", ly, 4.); cy = M("FLOOR", M("DIVIDE", ly, 4.)); u = M("DIVIDE", M("ADD", M("MULTIPLY_ADD", M("FRACT", su.outputs[0]), .996, .002), cx), 4.); v = M("SUBTRACT", 1., M("DIVIDE", M("ADD", M("MULTIPLY_ADD", M("SUBTRACT", 1., M("FRACT", su.outputs[1])), .996, .002), cy), 6.)); cb = N.new("ShaderNodeCombineXYZ"); L.new(u, cb.inputs[0]); L.new(v, cb.inputs[1])
def I(f, nc): t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f); t.image.colorspace_settings.name = "Non-Color" if nc else "sRGB"; L.new(cb.outputs[0], t.inputs[0]); return t
tc, tn = I(f"{CACHE}/_col.png", False), I(f"{CACHE}/_nor.png", True); mx = N.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1; L.new(tc.outputs[0], mx.inputs[6]); cr = N.new("ShaderNodeCombineColor"); [L.new(sp.outputs[0], cr.inputs[i]) for i in range(3)]; L.new(cr.outputs[0], mx.inputs[7]); L.new(mx.outputs[2], b.inputs["Base Color"])
sn = N.new("ShaderNodeSeparateColor"); L.new(tn.outputs[0], sn.inputs[0]); cn = N.new("ShaderNodeCombineColor"); L.new(sn.outputs[0], cn.inputs[0]); L.new(sn.outputs[1], cn.inputs[1]); cn.inputs[2].default_value = 1; nm = N.new("ShaderNodeNormalMap"); nm.uv_map = "u"; L.new(cn.outputs[0], nm.inputs[1]); L.new(nm.outputs[0], b.inputs["Normal"]); b.inputs["Roughness"].default_value = .75
def objet(n):
    d = np.load(f"{CACHE}/{n.replace('@', '.lod')}.npz"); V, F = d["V"], d["F"]; me = bpy.data.meshes.new(n); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name="u").data.foreach_set("uv", d["UV"].reshape(-1)); c = me.color_attributes.new("c", "FLOAT_COLOR", "CORNER"); q = np.ones((len(F) * 3, 4), np.float32); f = F.reshape(-1); q[:, 0] = d["R"][f]; q[:, 1] = np.repeat(d["C"], 3) * 8 / 255; q[:, 2] = d["B"][f]; c.data.foreach_set("color", q.reshape(-1)); me.polygons.foreach_set("use_smooth", [True] * len(F)); me.normals_split_custom_set(d["N"].reshape(-1, 3).tolist()); me.materials.append(m); o = bpy.data.objects.new(n, me); S.collection.objects.link(o); return o, V
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.lens = 50; cam.data.clip_end = 2000
sm = bpy.data.materials.new("s"); sm.use_nodes = True; sm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.05, .055, .06, 1); sm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1; sm.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
if __name__ == "__main__":
    out, items = sys.argv[1], sys.argv[2:]; R = Image.new("RGB", (T * min(COLS, len(items)), T * math.ceil(len(items) / COLS)))
    for k, it in enumerate(items):
        q = it.split(":"); n = q[0]; az = float(q[1]) if len(q) > 1 and q[1] else 28; el = float(q[2]) if len(q) > 2 and q[2] else 12; zo = float(q[3]) if len(q) > 3 and q[3] else 1; zc = float(q[4]) if len(q) > 4 and q[4] else .5; o, V = objet(n); a, bb = V.min(0), V.max(0); c = (a + bb) / 2; c[2] = a[2] + (bb[2] - a[2]) * zc; r = np.linalg.norm(V - (a + bb) / 2, axis=1).max(); g = None
        if a[2] > -8 and "sans_sol" not in it:
            me = bpy.data.meshes.new("g"); e = r * 12; me.from_pydata([(-e, -e, 0), (e, -e, 0), (e, e, 0), (-e, e, 0)], [], [(0, 1, 2, 3)]); me.materials.append(sm); g = bpy.data.objects.new("g", me); g.location.z = min(0, a[2]) if a[2] < -1.5 else 0; S.collection.objects.link(g)
        aa, ee = math.radians(az - 90), math.radians(el); D = r * 2.95 / zo; cam.location = Vector(c) + Vector((math.cos(aa) * math.cos(ee), math.sin(aa) * math.cos(ee), math.sin(ee))) * D; cam.rotation_euler = (Vector(c) - cam.location).to_track_quat("-Z", "Y").to_euler(); f = f"{CACHE}/_r{os.getpid()}.png"; S.render.filepath = f; bpy.ops.render.render(write_still=True); R.paste(Image.open(f).convert("RGB"), (k % COLS * T, k // COLS * T)); bpy.data.objects.remove(o)
        if g: bpy.data.objects.remove(g)
    R.save(out); os.remove(f)
