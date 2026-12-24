extends SceneTree
## godot --headless --path . -s outils/cosmos/coquille.gd -- <coquille.bin> : en fait matieres_cosmos/coquille.res (maillage, centres des plaques et points faibles en métadonnées).
func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ); var n := f.get_32(); var ni := f.get_32(); var np := f.get_32(); var nf := f.get_32()
	var p := f.get_buffer(n * 12).to_vector3_array(); var no := f.get_buffer(n * 12).to_vector3_array(); var c := f.get_buffer(n * 16).to_float32_array(); var i := f.get_buffer(ni * 4).to_int32_array(); var ce := f.get_buffer(np * 12).to_vector3_array(); var fa := f.get_buffer(nf * 12).to_vector3_array()
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = no; a[Mesh.ARRAY_CUSTOM0] = c; a[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); m.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800); m.set_meta("centres", ce); m.set_meta("faibles", fa)
	print(ResourceSaver.save(m, "res://matieres_cosmos/coquille.res", ResourceSaver.FLAG_COMPRESS), " ", n, " ", ni / 3, " ", np); quit()
