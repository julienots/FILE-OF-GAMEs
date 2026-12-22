extends SceneTree
## Range les animations des habitants (anims.json de make_human_anims.py) dans une bibliothèque Godot partagée.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var lib := AnimationLibrary.new()
	var bones: Array = d["bones"]
	for k in d["clips"]:
		var c: Dictionary = d["clips"][k]
		var rot: Array = c["rot"]
		var root: Array = c["root"]
		var n := rot.size()
		var fps: float = c["fps"]
		var an := Animation.new()
		an.length = (n - 1) / fps
		an.step = 1.0 / fps
		an.loop_mode = Animation.LOOP_LINEAR if c["loop"] else Animation.LOOP_NONE
		var t := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(t, "Skeleton3D:pelvis")
		for i in n:
			an.position_track_insert_key(t, i / fps, Vector3(root[i * 3], root[i * 3 + 1], root[i * 3 + 2]))
		for b in bones.size():
			t = an.add_track(Animation.TYPE_ROTATION_3D)
			an.track_set_path(t, "Skeleton3D:" + str(bones[b]))
			for i in n:
				var r: Array = rot[i]
				an.rotation_track_insert_key(t, i / fps, Quaternion(r[b * 4], r[b * 4 + 1], r[b * 4 + 2], r[b * 4 + 3]).normalized())
		an.optimize(0.0008, 0.002, 4)
		lib.add_animation(k, an)
	var err := ResourceSaver.save(lib, "res://kit/human/anims.res", ResourceSaver.FLAG_COMPRESS)
	print("animations : ", lib.get_animation_list().size(), " -> ", error_string(err), " ", FileAccess.get_file_as_bytes("res://kit/human/anims.res").size() / 1024, " Ko")
	quit()
