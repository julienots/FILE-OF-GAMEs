extends SceneTree
## godot --headless --path . -s tools/inspect_glb.gd -- file.glb
## Prints mesh bounds, triangle counts, materials and skeleton bones of a glTF file.
func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(path, st)
	if err != OK:
		print("load error ", err)
		quit(1)
		return
	var root := doc.generate_scene(st)
	var aabb := AABB()
	var first := true
	var tris := 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := _global(mi)
		var b := xf * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var m := mi.mesh.surface_get_material(s)
			print("mesh ", mi.name, " surf ", s, " mat ", m.resource_name if m else "none", " ", m.get_class() if m else "")
	print("AABB pos ", aabb.position, " size ", aabb.size, " tris ", tris)
	for n in root.find_children("*", "Skeleton3D", true, false):
		var sk := n as Skeleton3D
		print("skeleton bones ", sk.get_bone_count())
		for i in sk.get_bone_count():
			print("  bone ", i, " ", sk.get_bone_name(i), " parent ", sk.get_bone_parent(i), " rest ", sk.get_bone_global_rest(i).origin)
	for n in root.find_children("*", "AnimationPlayer", true, false):
		print("anims ", (n as AnimationPlayer).get_animation_list())
	quit(0)

func _global(n: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c := n
	while c:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf
