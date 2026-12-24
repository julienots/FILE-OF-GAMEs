"""thor.glb et mjolnir.glb -> fichiers .blend compressés (outils/thor/blend)."""
import bpy, os
I = os.path.dirname(os.path.abspath(__file__)) + "/"; D = os.path.dirname(os.path.dirname(I[:-1])) + "/modeles/persos/"
for n in ("thor", "mjolnir"):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=D + n + ".glb"); bpy.context.scene.render.fps = 30
    for m in bpy.data.materials:
        pre = {"corps": "thor", "poils": "thor_poils", "formes": "thor_f"}.get(m.name.split(".")[0], n); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
        def im(q, c): t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(D + pre + "_" + q + ".webp", check_existing=True); t.image.colorspace_settings.name = c; return t
        c = im("col", "sRGB"); nt.links.new(c.outputs[0], b.inputs["Base Color"]); o = im("orm", "Non-Color"); s = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(o.outputs[0], s.inputs[0]); nt.links.new(s.outputs[1], b.inputs["Roughness"]); nt.links.new(s.outputs[2], b.inputs["Metallic"]); k = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(im("nor", "Non-Color").outputs[0], k.inputs["Color"]); nt.links.new(k.outputs[0], b.inputs["Normal"])
        if pre == "thor_poils": nt.links.new(c.outputs[1], b.inputs["Alpha"])
    for a in bpy.data.actions: a.use_fake_user = True
    os.makedirs(I + "blend", exist_ok=True); f = I + "blend/" + n + ".blend"; bpy.ops.wm.save_as_mainfile(filepath=f, compress=True); bpy.ops.file.make_paths_relative(); bpy.ops.wm.save_as_mainfile(filepath=f, compress=True); print(n, len(bpy.data.actions), "actions", os.path.getsize(f) // 1024, "Ko")
