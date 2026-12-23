extends Node3D
## Ce qui complète la ferme : étang et roseaux, ligne électrique, clôture du pré, balles rondes, fumée, rayons de soleil dans le poulailler.
const FENETRES := [[Vector3(.36, 1.96, 1.93), Vector3(.22, 0, 0), .22, Vector3(0, 0, -1)], [Vector3(2.93, 1.91, .55), Vector3(0, 0, .33), .27, Vector3(-1, 0, 0)]]
var mat_eau: ShaderMaterial
var mat_fumee: ShaderMaterial
var mat_rayon: ShaderMaterial
var _rayons: Array[MeshInstance3D] = []

static func route_x(z: float) -> float: return 21.5 + smoothstep(5.0, 70.0, z) * (7.0 * sin(z / 58.0) + 3.0 * sin(z / 23.0 + 1.0))

func batit(sol: Node3D, bati: Node3D, arbre: ShaderMaterial) -> void:
	# Étang
	mat_eau = ShaderMaterial.new(); mat_eau.shader = preload("res://monde/eau.gdshader"); sol.branche(mat_eau); mat_eau.set_shader_parameter("etang", 1.0)
	var pl := PlaneMesh.new(); pl.size = Vector2(52, 44); _met("Etang", pl, mat_eau, Vector3(-70, -.62, 90))
	var r := RandomNumberGenerator.new(); r.seed = 21
	var sc: Node = (load("res://matieres/arbres.glb") as PackedScene).instantiate(); var ro: Mesh = (sc.find_child("roseau") as MeshInstance3D).mesh; sc.free(); var t: Array[Transform3D] = []
	for i in 2600:
		if t.size() >= 110: break
		var a := r.randf() * TAU; var d := r.randf_range(11, 22); var x := -70 + 1.25 * d * cos(a); var z := 90 + d * sin(a); var h: float = sol.hauteur(x, z)
		if h > -.60 or h < -1.0 or sin(a * 3.0 + 1.0) + .6 * sin(a * 7.0) < -.1: continue
		t.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.75, 1.2)), Vector3(x, h, z)))
	_semis("Roseaux", ro, arbre, t, 90.0, Color(.5, 2, 0))
	# Ligne électrique au bord de la route
	t = []; var fils := PackedVector3Array(); var pr := []
	for i in 11:
		var z := -16.0 + i * 36.0; var x := route_x(z) - 5.1; var h: float = sol.hauteur(x, z); var ang := atan2(route_x(z + 5) - route_x(z - 5), 10.0); var b := Basis(Vector3.UP, ang); t.append(Transform3D(b, Vector3(x, h, z))); _cylindre(Vector3(x, h + 1.4, z), .15, 3.0)
		var pt := []
		for q in [Vector3(-.7, 7.28, .11), Vector3(0, 7.78, .03), Vector3(.7, 7.28, .11)]: pt.append(Vector3(x, h, z) + b * q)
		if i > 0:
			for k in 3: _fil(fils, pr[k], pt[k], .55, 8, .011)
		pr = pt
	_semis("Poteaux", bati.mailles["poteau_electrique"], bati.mat, t, 260.0, Color.BLACK, true)
	_fil(fils, Vector3(route_x(-16) - 5.1 + .7, sol.hauteur(16.4, -16) + 7.28, -16), Vector3(31.2, 7.0, -14.8), .5, 8, .011)
	# Clôture du pré : piquets et deux fils
	t = []; var pq: Array[Vector3] = []; var coins := [Vector2(30, 13), Vector2(58, 15), Vector2(59.5, -44)]
	for s in 2:
		var n := int(coins[s].distance_to(coins[s + 1]) / 3.2)
		for i in n + (1 if s == 1 else 0): var p: Vector2 = coins[s].lerp(coins[s + 1], float(i) / n) + Vector2(r.randf_range(-.08, .08), r.randf_range(-.08, .08)); pq.append(Vector3(p.x, sol.hauteur(p.x, p.y), p.y))
	for i in pq.size():
		t.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-.07, .07), r.randf() * TAU, r.randf_range(-.07, .07))), pq[i])); _cylindre(pq[i] + Vector3.UP * .5, .055, 1.2)
		if i > 0:
			for h: float in [.55, 1.02]: _fil(fils, pq[i - 1] + Vector3.UP * h, pq[i] + Vector3.UP * h, .03, 3, .0035)
	_semis("Piquets", bati.mailles["piquet"], bati.mat, t, 110.0, Color.BLACK)
	var am := ArrayMesh.new(); var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = fils; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mf := StandardMaterial3D.new(); mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mf.albedo_color = Color(.045, .045, .05); mf.cull_mode = BaseMaterial3D.CULL_DISABLED; _met("Fils", am, mf, Vector3.ZERO)
	# Balles rondes dans le pré
	t = []
	for p: Vector3 in [Vector3(68, .4, -22), Vector3(84, 1.9, -34), Vector3(77, 1.1, 4), Vector3(98, 2.4, -8), Vector3(112, .7, -26), Vector3(90, 1.6, 22), Vector3(55.2, 2.8, 9), Vector3(53.4, 1.2, 10.8), Vector3(128, 2.0, 12)]:
		var h: float = sol.hauteur(p.x, p.z); t.append(Transform3D(Basis(Vector3.UP, p.y), Vector3(p.x, h - .04, p.z))); _cylindre(Vector3(p.x, h + .7, p.z), .72, 1.4)
	_semis("Balles", bati.mailles["balle_ronde"], bati.mat, t, 220.0, Color.BLACK, true)
	# Fumée
	mat_fumee = ShaderMaterial.new(); mat_fumee.shader = preload("res://monde/fumee.gdshader"); mat_fumee.set_shader_parameter("bruit", sol.tex["m_bruit"]); t = []
	for i in 12: t.append(Transform3D(Basis.IDENTITY, Vector3(34.2, 8.9, -1.55)))
	var q := QuadMesh.new(); q.size = Vector2.ONE; var f := _semis("Fumee", q, mat_fumee, t, 160.0, Color.BLACK); f.custom_aabb = AABB(Vector3(30, 7, -5), Vector3(14, 9, 10))
	for i in 12: f.multimesh.set_instance_custom_data(i, Color(i / 12.0, 0, 0))
	# Rayons
	mat_rayon = ShaderMaterial.new(); mat_rayon.shader = preload("res://monde/rayon.gdshader"); mat_rayon.set_shader_parameter("bruit", sol.tex["m_bruit"]); mat_rayon.render_priority = 5
	for i in 2: var m := _met("Rayon%d" % i, ArrayMesh.new(), mat_rayon, Vector3.ZERO); m.visibility_range_end = 9.0; _rayons.append(m)

func _met(n: String, me: Mesh, m: Material, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = n; mi.mesh = me; mi.material_override = m; mi.position = p; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mi

func _semis(n: String, me: Mesh, m: Material, t: Array[Transform3D], loin: float, c: Color, ombre := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = t.size()
	for i in t.size(): mm.set_instance_transform(i, t[i]); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, Color(fposmod(i * .377, 1.0), c.g, c.b))
	var mi := MultiMeshInstance3D.new(); mi.name = n; mi.multimesh = mm; mi.visibility_range_end = loin; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mi

func _cylindre(p: Vector3, r: float, h: float) -> void:
	if not has_node("Corps"): var b := StaticBody3D.new(); b.name = "Corps"; b.collision_layer = 1; b.collision_mask = 0; add_child(b)
	var s := CollisionShape3D.new(); var c := CylinderShape3D.new(); c.radius = r; c.height = h; s.shape = c; s.position = p; get_node("Corps").add_child(s)

static func _fil(v: PackedVector3Array, a: Vector3, b: Vector3, creux: float, n: int, r: float) -> void:
	## Fil pendu entre deux points : prisme à trois faces.
	var d := (b - a).normalized(); var s := d.cross(Vector3.UP).normalized() * r; var o := [Vector3.UP * r, s * .87 - Vector3.UP * r * .5, -s * .87 - Vector3.UP * r * .5]
	for i in n:
		var t0 := float(i) / n; var t1 := float(i + 1) / n; var p := a.lerp(b, t0) - Vector3.UP * creux * 4.0 * t0 * (1.0 - t0); var q := a.lerp(b, t1) - Vector3.UP * creux * 4.0 * t1 * (1.0 - t1)
		for k in 3: var e: Vector3 = o[k]; var f: Vector3 = o[(k + 1) % 3]; v.append_array([p + e, q + e, p + f, p + f, q + e, q + f])

func lumiere(l: Dictionary, dedans: bool) -> void:
	## Suit le ciel : rayons par les fenêtres, teinte de la fumée.
	var h: Vector3 = l["haut"]; var c: Vector3 = l["cote"]; var s: Vector3 = l["dir"]; var e: Vector3 = l["direct"]
	mat_fumee.set_shader_parameter("teinte", (h * .6 + c * .8 + e * .35) * .62); mat_rayon.set_shader_parameter("teinte", (e * .6 + Vector3.ONE * (e.x + e.y + e.z) * .13) * .052)
	for i in 2:
		var f: Array = FENETRES[i]; var face := -s.dot(f[3]); _rayons[i].visible = dedans and face > .12 and s.y > .02
		if not _rayons[i].visible: continue
		var v := PackedVector3Array(); var u := PackedVector2Array(); var o: Vector3 = f[0]; var cx: Vector3 = f[1]; var cy := Vector3.UP * float(f[2]); var L := minf(minf((o.y - .74) / maxf(s.y, .05), 5.6), (3.8 if i == 0 else 5.8) / maxf(face, .1))
		for k in 5:   # nappes : trois debout, deux couchées
			var ce: Vector3 = o + (cx * (k - 1) * .62 if k < 3 else cy * ((k - 3) * 1.1 - .55)); var w: Vector3 = cy if k < 3 else cx
			var a := ce - w; var b := ce + w; var a2 := a - s * L; var b2 := b - s * L
			v.append_array([a, b, b2, a, b2, a2]); u.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
		var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = u; var m: ArrayMesh = _rayons[i].mesh; m.clear_surfaces(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
