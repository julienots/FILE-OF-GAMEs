extends SceneTree
## godot --headless --path . -s outils/ville/conv.gd -- <dossier brut> [début de nom] : maillages bruts (maille.py) -> matieres_ville/maillages/*.res
func _init():
	var a := OS.get_cmdline_user_args(); var d: String = a[0]; var filtre := a[1] if a.size() > 1 else ""
	var sortie := "res://matieres_ville/maillages"; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sortie)); var n := 0
	for f in DirAccess.get_files_at(d):
		if not f.ends_with(".bin") or not f.begins_with(filtre): continue
		var o := FileAccess.get_file_as_bytes(d + "/" + f); var nv := o.decode_u32(0); var ni := o.decode_u32(4); var p := 8
		var pos: PackedVector3Array = o.slice(p, p + nv * 12).to_vector3_array(); p += nv * 12
		var nor: PackedVector3Array = o.slice(p, p + nv * 12).to_vector3_array(); p += nv * 12
		var uv: PackedVector2Array = o.slice(p, p + nv * 8).to_vector2_array(); p += nv * 8
		var uv2: PackedVector2Array = o.slice(p, p + nv * 8).to_vector2_array(); p += nv * 8
		var c: PackedFloat32Array = o.slice(p, p + nv * 16).to_float32_array(); p += nv * 16
		var c0: PackedFloat32Array = o.slice(p, p + nv * 16).to_float32_array(); p += nv * 16
		var idx := o.slice(p, p + ni * 4).to_int32_array(); var col := PackedColorArray(); col.resize(nv); var cu := PackedByteArray(); cu.resize(nv * 8)       # deux flottants : numéro ; couche + 16 * (type + 1) + crasse * 0,99
		for i in nv:
			col[i] = Color(c[i * 4] * .5, c[i * 4 + 1] * .5, c[i * 4 + 2] * .5, c[i * 4 + 3])
			cu.encode_float(i * 8, c0[i * 4]); cu.encode_float(i * 8 + 4, c0[i * 4 + 1] + 16.0 * (c0[i * 4 + 2] + 1.0) + clampf(c0[i * 4 + 3], 0, 1) * .99)
		var t := []; t.resize(Mesh.ARRAY_MAX); t[Mesh.ARRAY_VERTEX] = pos; t[Mesh.ARRAY_NORMAL] = nor; t[Mesh.ARRAY_TEX_UV] = uv; t[Mesh.ARRAY_TEX_UV2] = uv2; t[Mesh.ARRAY_COLOR] = col; t[Mesh.ARRAY_CUSTOM0] = cu.to_float32_array(); t[Mesh.ARRAY_INDEX] = idx
		var brut4 := f.begins_with("veh_")        # véhicules : CUSTOM0 = pièce et pivot, tels quels
		if brut4: t[Mesh.ARRAY_CUSTOM0] = c0; t[Mesh.ARRAY_COLOR] = null; t[Mesh.ARRAY_TEX_UV2] = null
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT if brut4 else Mesh.ARRAY_CUSTOM_RG_FLOAT) << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var e := ResourceSaver.save(m, "%s/%s.res" % [sortie, f.get_basename()], ResourceSaver.FLAG_COMPRESS); n += 1
		if e != OK: print("échec ", f, " ", e)
	# Cartes brutes
	for f: Array in [["hauteurs", 301, Image.FORMAT_RF], ["regions", 1200, Image.FORMAT_L8], ["plan", 1024, Image.FORMAT_RGBA8], ["toits", 1024, Image.FORMAT_R8], ["bruit", 256, Image.FORMAT_RGBA8]]:
		if not FileAccess.file_exists("%s/%s.raw" % [d, f[0]]): continue
		var im := Image.create_from_data(f[1], f[1], false, f[2], FileAccess.get_file_as_bytes("%s/%s.raw" % [d, f[0]]))
		if f[0] == "bruit": im.generate_mipmaps()
		ResourceSaver.save(im, "res://matieres_ville/%s.res" % f[0], ResourceSaver.FLAG_COMPRESS)
	print("maillages : ", n); quit()
