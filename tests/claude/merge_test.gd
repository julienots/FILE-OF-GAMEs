extends SceneTree
## Tests de la fusion des maillages (Claude, lot 2). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/merge_test.gd
const MeshMerge = preload("res://common/mesh_merge.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("merge: " + msg)

func _initialize() -> void:
	run.call_deferred()

func add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi

func meshes(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(meshes(c))
	return out

func vcount(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

func run() -> void:
	# --- Cas unitaire : 3 boîtes même matériau, 1 sphère autre matériau, 1 nœud mobile avec 2 boîtes
	var host := Node3D.new()
	root.add_child(host)
	var a := StandardMaterial3D.new()
	var b := StandardMaterial3D.new()
	var box := BoxMesh.new()
	var ball := SphereMesh.new()
	var per_box := vcount(box)
	add_mesh(host, box, a, Vector3(-5, 0, 0))
	add_mesh(host, box, a, Vector3(5, 0, 0), Vector3(2, 1, 1))
	add_mesh(host, box, a, Vector3(0, 3, 0))
	add_mesh(host, ball, b, Vector3.ZERO)
	add_mesh(host, box, a, Vector3(0, 0, 9), Vector3.ONE, "Garde")
	var mover := Node3D.new()
	mover.name = "Mobile"
	host.add_child(mover)
	add_mesh(mover, box, b, Vector3(0, 0, 1))
	add_mesh(mover, box, b, Vector3(0, 0, -1))
	var label := Label3D.new()
	host.add_child(label)
	var saved: int = MeshMerge.merge_children(host, ["Garde"])
	await process_frame
	check(saved == 3, "saved count (2 in host + 1 in mover): %d" % saved)
	var top := []
	for c in host.get_children():
		if c is MeshInstance3D:
			top.append(c)
	check(top.size() == 3, "host keeps merged A, the lone sphere and the kept box: %d" % top.size())
	check(host.get_node_or_null("Garde") != null, "kept name untouched")
	check(host.get_node_or_null("Mobile") != null and meshes(mover).size() == 1, "child node merged on its own")
	check(label.get_parent() == host, "non-mesh nodes untouched")
	var merged: MeshInstance3D = null
	for c in top:
		if c.material_override == a and c.name != "Garde":
			merged = c
	check(merged != null, "merged instance found")
	if merged:
		check(vcount(merged.mesh) == per_box * 3, "all vertices kept")
		var bb: AABB = merged.mesh.get_aabb()
		# Boîtes unité centrées en x=-5, x=5 (largeur 2), y=3.
		check(is_equal_approx(bb.position.x, -5.5) and is_equal_approx(bb.end.x, 6.0), "x extent with scale: %s" % bb)
		check(is_equal_approx(bb.end.y, 3.5), "y extent: %s" % bb)
		var n: PackedVector3Array = merged.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var unit := true
		for v in n:
			if absf(v.length() - 1.0) > 0.001:
				unit = false
		check(unit, "normals normalized")
		check(merged.material_override == a, "material shared, not copied")
	var mover_mesh: MeshInstance3D = meshes(mover)[0]
	mover.rotation.y = 1.0
	check(mover_mesh.get_parent() == mover, "moving node still carries its mesh")

	# --- Repaire : peu d'objets à dessiner, géométrie toujours là
	var lair = load("res://lair/lair.tscn").instantiate()
	root.add_child(lair)
	await process_frame
	var lm := meshes(lair)
	print("merge: lair mesh instances %d" % lm.size())
	check(lm.size() <= 14, "lair mesh instances <= 14: %d" % lm.size())
	check(lair.get_node_or_null("Eau") != null, "water kept apart (pulsing material)")
	var big := AABB()
	for m in lm:
		if m.get_parent() == lair: big = big.merge((m as MeshInstance3D).transform * (m as MeshInstance3D).get_aabb())
	check(big.size.x > 10.0 and big.size.y > 3.5, "lair geometry spans the vault: %s" % big)
	var before: int = lm.size()
	lair.interact(lair.to_global(Vector3(lair.SLOT_POS[0])), true, true)
	await process_frame
	check(meshes(lair).size() <= before + 2, "slot rebuild stays merged: %d" % meshes(lair).size())

	# --- Lieux : chaque site fusionné, la coque toujours mobile
	var places = load("res://places/mysteries.tscn").instantiate()
	root.add_child(places)
	await process_frame
	var pm := meshes(places)
	print("merge: places mesh instances %d" % pm.size())
	check(pm.size() <= 20, "places mesh instances <= 20: %d" % pm.size())
	var hull: Node3D = places.get_node_or_null("Barque/Coque")
	check(hull != null and meshes(hull).size() >= 1, "boat hull keeps its meshes under the moving node")
	var lit := 0
	for m in meshes(places.get_node("Bornes")):
		var mat = (m as MeshInstance3D).material_override
		if places._stone_mat.has(mat):
			lit += 1
	check(lit == 5, "five stones keep their own material: %d" % lit)

	print("merge checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
