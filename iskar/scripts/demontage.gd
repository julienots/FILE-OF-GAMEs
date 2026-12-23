class_name Demontage extends Node3D
## Une machine démontée en plein vol : chaque pièce se détache, tourne autour d'Iskar, puis part comme un projectile.
static var _c := {}
var morceaux := []        # {n, a (repos), d (éclaté), r (axe), t (départ), v, e (0 attaché, 1 suspendu, 2 lancé, 3 au sol)}
var t := 0.0
var o := Transform3D()
var deg := 40.0
var _n := 0
var _s := 0.0
## Découpe le maillage : les petites parties entières restent entières, les grandes tôles se déchirent par zones.
static func decoupe(genre: String) -> Array:
	if _c.has(genre): return _c[genre]
	var m := Objets.mesh(genre); var arr := m.surface_get_arrays(0); var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
	var bb := m.get_aabb(); var nb := Vector3i(2, 2, clampi(int(bb.size.z / 1.25), 3, 6)); var pere := PackedInt32Array(); var cle := {}; var id := PackedInt32Array(); id.resize(V.size())
	for i in V.size():
		var k := V[i].snapped(Vector3.ONE * 0.004)
		if not cle.has(k): cle[k] = pere.size(); pere.append(pere.size())
		id[i] = cle[k]
	var rac := func(a: int) -> int:
		while pere[a] != a: pere[a] = pere[pere[a]]; a = pere[a]
		return a
	for q in range(0, I.size(), 3): var a: int = rac.call(id[I[q]]); var b: int = rac.call(id[I[q + 1]]); pere[b] = a; var c: int = rac.call(id[I[q + 2]]); pere[c] = rac.call(a)
	var boite := {}
	for i in V.size(): var r: int = rac.call(id[i]); boite[r] = boite[r].expand(V[i]) if boite.has(r) else AABB(V[i], Vector3.ZERO)
	var lots := {}
	for q in range(0, I.size(), 3):
		var r: int = rac.call(id[I[q]]); var bx: AABB = boite[r]; var c := bx.get_center() if maxf(bx.size.x, bx.size.z) < 1.15 else (V[I[q]] + V[I[q + 1]] + V[I[q + 2]]) / 3.0; var u := (c - bb.position) / bb.size; var k := Vector3i(clampi(int(u.x * nb.x), 0, nb.x - 1), clampi(int(u.y * nb.y), 0, nb.y - 1), clampi(int(u.z * nb.z), 0, nb.z - 1))
		if not lots.has(k): lots[k] = PackedInt32Array()
		lots[k].append_array([I[q], I[q + 1], I[q + 2]])
	var l := []
	for k in lots:
		var ix: PackedInt32Array = lots[k]; if ix.size() < 24: continue
		var ce := Vector3.ZERO; for i in ix: ce += V[i]
		ce /= ix.size(); var vu := {}; var ord := PackedInt32Array(); var ni := PackedInt32Array()
		for i in ix:
			if not vu.has(i): vu[i] = ord.size(); ord.append(i)
			ni.append(vu[i])
		var na := []; na.resize(Mesh.ARRAY_MAX)
		for s in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arr[s] == null: continue
			var src = arr[s]; var d = src.duplicate(); d.resize(ord.size()); for i in ord.size(): d[i] = src[ord[i]] - ce if s == Mesh.ARRAY_VERTEX else src[ord[i]]
			na[s] = d
		na[Mesh.ARRAY_INDEX] = ni; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na); l.append([am, ce])
	_c[genre] = l; return l
static func de(e: Engin) -> Demontage:
	var d := Demontage.new(); d.top_level = true; d.o = e._corps.global_transform.orthonormalized(); d.deg = 26.0 * pow(e.masse, 0.32) * Etat.degats(); var mil := Engin.T[e.genre]["b"].y * 0.5 as float
	for q in decoupe(e.genre): var n := MeshInstance3D.new(); n.mesh = q[0]; n.material_override = e._mats[0]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; d.add_child(n); var dir: Vector3 = q[1] - Vector3(0, mil, 0); d.morceaux.append({"n": n, "a": q[1], "d": dir * 1.55 + dir.normalized() * 0.9, "r": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "t": randf() * 0.65, "v": Vector3.ZERO, "e": 0, "g": randf() * TAU, "k": randf_range(0.6, 1.5), "f": 0.0, "c": null})
	d.morceaux.sort_custom(func(x, y): return x["d"].length() > y["d"].length()); for i in d.morceaux.size(): d.morceaux[i]["t"] = 0.25 + i * 0.75 / d.morceaux.size()
	Jeu.moi.scene.add_child(d); return d
func _physics_process(dt: float) -> void:
	t += dt; var j := Jeu.moi; var jo := j.joueur; var c := o.origin + Vector3.UP * (2.6 * smoothstep(0, 0.7, t)); var tr := 0.05 * smoothstep(0, 0.25, t) * (1.0 - smoothstep(0.9, 1.1, t)); _s -= dt; var viv := 0; var es := get_world_3d().direct_space_state
	var but = _cible(jo) if t > 1.45 and _s <= 0 else null
	for i in morceaux.size():
		var m: Dictionary = morceaux[i]; var n: MeshInstance3D = m["n"]; if m["e"] == 4: continue
		viv += 1; m["g"] += dt * m["k"]
		match m["e"]:
			0:
				n.global_transform = Transform3D(o.basis, c + o.basis * m["a"] + Vector3(randf_range(-tr, tr), randf_range(-tr, tr), randf_range(-tr, tr)))
				if t > m["t"]: m["e"] = 1; if i % 3 == 0: FX.gerbe("etincelles", n.global_position, 0.6); Son.la("impact" if i % 6 else "broyer", n.global_position, -6, randf_range(1.1, 1.6))
			1:
				var k := smoothstep(m["t"], m["t"] + 0.55, t); var ecl: Vector3 = c + o.basis * (m["a"].lerp(m["d"] + Vector3(0, m["a"].y, 0), k)); var orb := smoothstep(1.15, 2.1, t); var a: float = m["g"] * 0.9 + i * TAU / morceaux.size(); var autour := jo.centre() + Vector3(cos(a) * (3.6 + (i % 3) * 0.7), 0.5 + sin(m["g"] * 1.3 + i) * 1.3, sin(a) * (3.6 + (i % 3) * 0.7)); var p := ecl.lerp(autour, orb)
				n.global_transform = Transform3D(Basis(m["r"], (t - m["t"]) * 1.7 * m["k"]) * o.basis, n.global_position.lerp(p, 1 - exp(-10 * dt)))
				if but and _s <= 0: _s = 0.045; m["e"] = 2; m["c"] = but; m["v"] = (but.centre() - n.global_position).normalized() * 74.0; m["f"] = 2.2; if i % 2 == 0: Son.la("eclat", n.global_position, -4, 0.7); jo.p.action("tir_r" if i % 2 else "tir_l", 1.3)
				if t > 11.0 or jo.pv <= 0: m["e"] = 3; m["f"] = 5.0; m["v"] = Vector3(randf_range(-2, 2), 1, randf_range(-2, 2))
			2:
				m["f"] -= dt; var p := n.global_position; if is_instance_valid(m["c"]) and m["c"].vivant: m["v"] = m["v"].lerp((m["c"].centre() - p).normalized() * 74.0, minf(1, dt * 7))
				var q: Vector3 = p + m["v"] * dt; var touche := false
				for x in j.cibles:
					if not is_instance_valid(x) or not x.vivant or not x.hostile: continue
					var cc: Vector3 = x.centre(); var sg := q - p; var kk := clampf((cc - p).dot(sg) / maxf(sg.length_squared(), 0.001), 0, 1); if (p + sg * kk).distance_to(cc) < x.rayon + 0.7: x.blesser(deg, m["v"].normalized(), "masse"); touche = true; break
				if not touche: var h := es.intersect_ray(PhysicsRayQueryParameters3D.create(p, q, 1)); if h: touche = true; q = h["position"]; if h["collider"].has_meta("bat"): j.monde.frapper(h["collider"].get_meta("bat"), deg * 0.3)
				if touche: FX.gerbe("etincelles", q, 0.9); Son.la("impact", q, -1); FX.secouer(0.12, q); m["e"] = 3; m["f"] = 4.0; m["v"] = -m["v"] * 0.10 + Vector3(randf_range(-3, 3), 4, randf_range(-3, 3)); q = p
				elif m["f"] <= 0: m["e"] = 3; m["f"] = 3.0
				n.global_transform = Transform3D(Basis(m["r"], dt * 14) * n.global_basis, q); FX.trait_(p, q, Color(1, 0.45, 0.15), 0.06, 0.10)
			3:
				m["f"] -= dt; m["v"].y -= 20 * dt; var q: Vector3 = n.global_position + m["v"] * dt; var y := j.monde.h(q.x, q.z) + 0.15; if q.y < y: q.y = y; m["v"] = Vector3.ZERO if m["v"].length() < 3 else Vector3(m["v"].x * 0.4, -m["v"].y * 0.25, m["v"].z * 0.4)
				else: n.global_basis = Basis(m["r"], dt * 5) * n.global_basis
				n.global_position = q; if m["f"] < 0: m["e"] = 4; n.visible = false
	if viv == 0: queue_free()
func _cible(jo: Joueur) -> Variant:
	if jo.cible and is_instance_valid(jo.cible) and jo.cible.vivant: return jo.cible
	var b = null; var dm := 60.0; for x in Jeu.moi.cibles: if is_instance_valid(x) and x.vivant and x.hostile and x.centre().distance_to(jo.centre()) < dm: dm = x.centre().distance_to(jo.centre()); b = x
	return b
