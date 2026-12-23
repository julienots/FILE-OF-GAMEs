extends SceneTree
## Ajoute les animations de gestes.py à models/human/anims.res. usage : godot --headless --path . -s tools/anim/ranger.gd -- anims.json
func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])); var f := "res://models/human/anims.res"; var lib: AnimationLibrary = load(f); var bones: Array = d["bones"]; var vit := {}
	for k in d["clips"]:
		var c: Dictionary = d["clips"][k]; var rot: Array = c["rot"]; var root: Array = c["root"]; var n := rot.size(); var fps: float = c["fps"]; var an := Animation.new(); an.length = (n - 1) / fps; an.step = 1.0 / fps; an.loop_mode = Animation.LOOP_LINEAR if c["loop"] else Animation.LOOP_NONE; if c.has("vitesse"): an.set_meta("vitesse", c["vitesse"])
		var t := an.add_track(Animation.TYPE_POSITION_3D); an.track_set_path(t, "Skeleton3D:pelvis"); for i in n: an.position_track_insert_key(t, i / fps, Vector3(root[i * 3], root[i * 3 + 1], root[i * 3 + 2]))
		for b in bones.size():
			if bones[b] == "lids": continue
			t = an.add_track(Animation.TYPE_ROTATION_3D); an.track_set_path(t, "Skeleton3D:" + str(bones[b])); for i in n: var r: Array = rot[i]; an.rotation_track_insert_key(t, i / fps, Quaternion(r[b * 4], r[b * 4 + 1], r[b * 4 + 2], r[b * 4 + 3]).normalized())
		an.optimize(0.0008, 0.002, 4); if lib.has_animation(k): lib.remove_animation(k)
		lib.add_animation(k, an)
	print("rangement : ", error_string(ResourceSaver.save(lib, f, ResourceSaver.FLAG_COMPRESS)), " ", lib.get_animation_list().size()); quit()
