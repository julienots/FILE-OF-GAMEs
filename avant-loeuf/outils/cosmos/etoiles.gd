extends SceneTree
## godot --headless --path . -s outils/cosmos/etoiles.gd -- <etoiles.bin> <nombre> : nuage de points matieres_cosmos/etoiles.res (couleur = teinte, alpha = éclat).
func _init() -> void:
	var b := FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0]).to_float32_array(); var n := mini(int(OS.get_cmdline_user_args()[1]), b.size() / 5); var p := PackedVector3Array(); var c := PackedColorArray()
	for i in n:
		var m := b[i * 5 + 3]; if m > 20.0: break
		var t: float = clampf((b[i * 5 + 4] + .3) / 1.9, 0, 1); var k := Color(.62, .76, 1.0).lerp(Color(1, .97, .92), clampf(t * 2.6, 0, 1)).lerp(Color(1.0, .66, .38), clampf((t - .38) * 1.6, 0, 1))
		p.append(Vector3(b[i * 5], b[i * 5 + 1], b[i * 5 + 2])); k.a = clampf(1.0 - (m + 1.5) / 9.8, .02, 1.0); c.append(k)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_COLOR] = c; var m2 := ArrayMesh.new(); m2.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, a); m2.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); print(ResourceSaver.save(m2, "res://matieres_cosmos/etoiles.res", ResourceSaver.FLAG_COMPRESS), " ", p.size()); quit()
