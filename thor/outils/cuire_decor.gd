extends SceneTree
## godot --headless --path thor -s outils/cuire_decor.gd : fabrique data/decor.res, quatre niveaux de détail par objet.
func _init() -> void:
	var g: Node = load("res://modeles/decor/decor.glb").instantiate(); var D := {}; var tot := [0, 0, 0, 0]
	for n in g.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = n.mesh; var A := m.surface_get_arrays(0); A[Mesh.ARRAY_TEX_UV2] = null; A[Mesh.ARRAY_TANGENT] = null
		var T: Transform3D = n.transform; if not T.is_equal_approx(Transform3D.IDENTITY): print("transformation non appliquée : ", n.name, T)
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, A); im.generate_lods(60.0, 0.0, [])
		var n0: int = A[Mesh.ARRAY_INDEX].size(); var L: Array[PackedInt32Array] = [A[Mesh.ARRAY_INDEX]]
		for k in im.get_surface_lod_count(0): L.append(im.get_surface_lod_indices(0, k))
		var out: Array[ArrayMesh] = []; var pr := -1
		for cible in [1.0, 0.36, 0.13, 0.045]:
			var b := 0; for k in L.size(): if absf(log(float(L[k].size()) / n0) - log(cible)) < absf(log(float(L[b].size()) / n0) - log(cible)): b = k
			if b == pr: out.append(out[-1]); tot[out.size() - 1] += L[b].size() / 3; continue
			pr = b; out.append(_compact(A, L[b])); tot[out.size() - 1] += L[b].size() / 3
		D[str(n.name)] = out; print(n.name, " ", out.map(func(x): return x.surface_get_array_index_len(0) / 3))
	var r := Resource.new(); r.set_meta("d", D); print(D.size(), " objets, triangles par niveau ", tot, " ", ResourceSaver.save(r, "res://data/decor.res", ResourceSaver.FLAG_COMPRESS)); g.free(); quit()
func _compact(A: Array, ix: PackedInt32Array) -> ArrayMesh:
	var re := {}; var o := PackedInt32Array(); var li := PackedInt32Array()
	for k in ix: if not re.has(k): re[k] = li.size(); li.append(k)
	for k in ix: o.append(re[k])
	var V := PackedVector3Array(); var Nn := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var c0 = A[Mesh.ARRAY_COLOR]
	for k in li: V.append(A[Mesh.ARRAY_VERTEX][k]); Nn.append(A[Mesh.ARRAY_NORMAL][k]); U.append(A[Mesh.ARRAY_TEX_UV][k]); C.append(c0[k] if c0 != null else Color(1, 2 * 8 / 255.0, 0.5))
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = V; r[Mesh.ARRAY_NORMAL] = Nn; r[Mesh.ARRAY_TEX_UV] = U; r[Mesh.ARRAY_COLOR] = C; r[Mesh.ARRAY_INDEX] = o; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return m
