"""Sources Blender légères : réimporte chaque glb livré (squelette, gestes) avec ses textures, et l'enregistre compressé."""
import bpy, sys, os
ICI = os.path.dirname(os.path.abspath(__file__)); THOR = os.path.dirname(os.path.dirname(ICI)); P = THOR + "/modeles/persos/"
for n in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=P + n + ".glb"); mt = bpy.data.materials.new(n); mt.use_nodes = True; nt = mt.node_tree; b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"); im = {}
    for k in ("col", "nor", "orm", "mas"): im[k] = nt.nodes.new("ShaderNodeTexImage"); im[k].image = bpy.data.images.load(P + n + "_" + k + ".webp"); im[k].image.filepath = "//../../../modeles/persos/%s_%s.webp" % (n, k); im[k].image.colorspace_settings.name = "sRGB" if k == "col" else "Non-Color"
    s = nt.nodes.new("ShaderNodeSeparateColor"); nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(im["col"].outputs[0], b.inputs["Base Color"]); nt.links.new(im["orm"].outputs[0], s.inputs[0]); nt.links.new(s.outputs[1], b.inputs["Roughness"]); nt.links.new(s.outputs[2], b.inputs["Metallic"]); nt.links.new(im["nor"].outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    for o in bpy.data.objects:
        if o.type == "MESH" and o.vertex_groups: o.data.materials.clear(); o.data.materials.append(mt)
    os.makedirs(ICI + "/blend", exist_ok=True); f = ICI + "/blend/" + n + ".blend"; bpy.ops.wm.save_as_mainfile(filepath=f, compress=True, relative_remap=False); print(n, round(os.path.getsize(f) / 1e6, 2), "Mo")
