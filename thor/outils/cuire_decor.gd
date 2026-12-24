extends SceneTree
## godot --headless --path thor -s outils/cuire_decor.gd : fabrique data/decor.res, quatre niveaux de détail par objet.
func _init() -> void:
	var D := {}; var tot := [0, 0, 0, 0]; var G: Array[Dictionary] = []
	for f in ["decor", "decor_lod1", "decor_lod2", "decor_lod3"]:
		var q := {}; G.append(q)
		if not ResourceLoader.exists("res://modeles/decor/%s.glb" % f): continue
		var g: Node = load("res://modeles/decor/%s.glb" % f).instantiate()
		for n in g.find_children("*", "MeshInstance3D", true, false):
			if not n.transform.is_equal_approx(Transform3D.IDENTITY): print("transformation non appliquée : ", f, " ", n.name)
			q[str(n.name)] = n.mesh.surface_get_arrays(0)
		g.free()
	for nom in G[0]:
		var out: Array[ArrayMesh] = []
		for k in 4:
			if not G[k].has(nom): print("niveau ", k, " absent : ", nom); out.append(out[-1])
			else: out.append(_compact(G[k][nom], G[k][nom][Mesh.ARRAY_INDEX]))
			tot[k] += out[-1].surface_get_array_index_len(0) / 3
		D[nom] = out
	var r := Resource.new(); r.set_meta("d", D); print(D.size(), " objets, triangles par niveau ", tot, " ", ResourceSaver.save(r, "res://data/decor.res", ResourceSaver.FLAG_COMPRESS)); quit()
func _compact(A: Array, ix: PackedInt32Array) -> ArrayMesh:
	var re := {}; var o := PackedInt32Array(); var li := PackedInt32Array()
	for k in ix: if not re.has(k): re[k] = li.size(); li.append(k)
	for k in ix: o.append(re[k])
	var V := PackedVector3Array(); var Nn := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var c0 = A[Mesh.ARRAY_COLOR]
	for k in li: V.append(A[Mesh.ARRAY_VERTEX][k]); Nn.append(A[Mesh.ARRAY_NORMAL][k]); U.append(A[Mesh.ARRAY_TEX_UV][k]); C.append(c0[k] if c0 != null else Color(1, 2 * 8 / 255.0, 0.5))
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = V; r[Mesh.ARRAY_NORMAL] = Nn; r[Mesh.ARRAY_TEX_UV] = U; r[Mesh.ARRAY_COLOR] = C; r[Mesh.ARRAY_INDEX] = o; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return m
