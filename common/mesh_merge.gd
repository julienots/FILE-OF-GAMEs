extends RefCounted
## Fusion des maillages statiques par matériau (Claude, lot 2 : appels de dessin).
##
## merge_children(parent) remplace, dans chaque nœud, les MeshInstance3D enfants directs qui
## partagent le même material_override par un seul MeshInstance3D « Fusion_N » (ArrayMesh).
## Les nœuds Node3D enfants (ex. la coque de la barque, qui pivote) sont fusionnés chez eux,
## séparément, pour que leurs mouvements restent possibles. Les matériaux sont partagés,
## pas copiés : une émission modifiée en jeu s'applique toujours au maillage fusionné.
## Seuls sommets, normales et indices sont gardés (les matériaux du projet n'ont pas de texture).

## Fusionne et renvoie le nombre de MeshInstance3D économisés (avant − après), récursivement.
static func merge_children(parent: Node3D, keep: Array = []) -> int:
	var saved := 0
	var groups := {}
	var order: Array = []
	for c in parent.get_children():
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			if keep.has(String(mi.name)) or mi.material_override == null or mi.mesh == null \
					or not mi.visible or mi.get_child_count() > 0 or not _mergeable(mi.mesh):
				continue
			if not groups.has(mi.material_override):
				groups[mi.material_override] = []
				order.append(mi.material_override)
			groups[mi.material_override].append(mi)
		elif c is Node3D and not (c is CollisionObject3D):
			saved += merge_children(c, keep)
	for mat in order:
		var list: Array = groups[mat]
		if list.size() < 2:
			continue
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var index := PackedInt32Array()
		for mi in list:
			_append(mi.mesh, mi.transform, verts, normals, index)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var merged := MeshInstance3D.new()
		merged.mesh = mesh
		merged.material_override = mat
		merged.cast_shadow = (list[0] as MeshInstance3D).cast_shadow
		for mi in list:
			parent.remove_child(mi)
			mi.queue_free()
		merged.name = "Fusion_%d" % order.find(mat)
		parent.add_child(merged)
		saved += list.size() - 1
	return saved


static func _mergeable(mesh: Mesh) -> bool:
	if mesh.get_surface_count() < 1:
		return false
	for s in mesh.get_surface_count():
		# Les PrimitiveMesh sont toujours en triangles ; seul ArrayMesh expose le type.
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var a: Array = mesh.surface_get_arrays(s)
		var v = a[Mesh.ARRAY_VERTEX]
		var n = a[Mesh.ARRAY_NORMAL]
		if not (v is PackedVector3Array) or not (n is PackedVector3Array) or n.size() != v.size() or v.is_empty():
			return false
	return true


static func _append(mesh: Mesh, xform: Transform3D, verts: PackedVector3Array,
		normals: PackedVector3Array, index: PackedInt32Array) -> void:
	var nbasis := xform.basis.inverse().transposed()
	for s in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var base := verts.size()
		for k in v.size():
			verts.append(xform * v[k])
			normals.append((nbasis * n[k]).normalized())
		var idx = a[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and not idx.is_empty():
			for k in idx.size():
				index.append(base + idx[k])
		else:
			for k in v.size():
				index.append(base + k)
