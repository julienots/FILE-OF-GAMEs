extends SceneTree
## godot --headless --path . -s outils/ville/gens.gd -- <dossier res:// des corps> : passants de la ville.
## Sortie : matieres_ville/gens.res (os par image de chaque animation, RGBAH), maillages/gens_<corps>_<étage>.res, gens.json (bornes des animations).
const CORPS := ["paysanne", "fille", "bourgeois", "bourgeoise", "domestique", "grandmere", "jeune", "fermier", "paysan", "garde", "heritier", "forgeron", "soldat"]
const ANIMS := [["idle", 8], ["walk", 20], ["run", 24], ["panic", 24], ["look", 8], ["startle", 16], ["cower", 12], ["scream", 16], ["death_front", 16], ["walk_rifle", 20], ["run_rifle", 24], ["aim", 10], ["fire", 24], ["idle_b", 8]]
const ETAGES := [2300, 640, 170]
func _init() -> void: _tout.call_deferred()
func _tout() -> void:
	var dos: String = OS.get_cmdline_user_args()[0]; var lib: AnimationLibrary = load(dos + "/anims.res"); var data: GDScript = load(dos + "/data.gd"); var peau: Image = Image.load_from_file("res://matieres_ville/gens.webp"); var bornes := []; var total := 0
	for a: Array in ANIMS: var an := lib.get_animation(a[0]); var nb := maxi(2, int(ceil(an.length * a[1])) + 1); bornes.append([total, nb, snappedf(an.length, .001), an.loop_mode]); total += nb
	var nos := 0; var tampon := PackedFloat32Array(); var fusil: Mesh = null; var fx := Transform3D()
	var gf := _glb(dos + "/rifle.glb")
	for m: MeshInstance3D in gf.find_children("*", "MeshInstance3D", true, false): fusil = m.mesh; fx = m.transform
	for ci in CORPS.size():
		var nom: String = CORPS[ci]; var src := "garde" if nom == "soldat" else nom; var sc := _glb("%s/%s.glb" % [dos, src]); root.add_child(sc); var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]; var pres: MeshInstance3D; var loin: MeshInstance3D
		for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
			if String(m.name) == "near": pres = m
			else: loin = m
		var info: Dictionary = data.BODIES[src]; sk.motion_scale = info.scale; var sn := pres.skin; var os := []
		for i in sn.get_bind_count(): var b := sn.get_bind_bone(i); os.append(b if b >= 0 else sk.find_bone(sn.get_bind_name(i)))
		if nos == 0: nos = os.size(); print("os ", nos); tampon.resize((CORPS.size() + 1) / 2 * total * nos * 2 * 3 * 4)
		for ai in ANIMS.size():
			var an := lib.get_animation(ANIMS[ai][0]); var bo: Array = bornes[ai]
			for f in bo[1]:
				var t: float = an.length * f / float(bo[1] - 1); sk.reset_bone_poses()
				for k in an.get_track_count():
					var b := sk.find_bone(String(an.track_get_path(k)).get_slice(":", 1))
					if b < 0: continue
					match an.track_get_type(k):
						Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(b, an.position_track_interpolate(k, t) * sk.motion_scale)
						Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(b, an.rotation_track_interpolate(k, t))
				sk.force_update_all_bone_transforms()
				for i in nos:
					var x := sk.get_bone_global_pose(os[i]) * sn.get_bind_pose(i); x.origin.y += float(info.lift); var o: int = ((ci / 2 * total + int(bo[0]) + f) * nos * 2 + ci % 2 * nos + i) * 12
					for r in 3: tampon[o + r * 4] = x.basis.x[r]; tampon[o + r * 4 + 1] = x.basis.y[r]; tampon[o + r * 4 + 2] = x.basis.z[r]; tampon[o + r * 4 + 3] = x.origin[r]
		for e in 3:
			var g := _corps((pres if e == 0 else loin).mesh, ETAGES[e], ci) if e < 2 else _loin(loin.mesh, ETAGES[2], ci, peau)
			if e < 2: g["c"] = []; if nom == "soldat": _arme(g, fx, data, sk, sn, os, ci, fusil.get_aabb()); _casque(g, sk, sn, os, ci, 14 if e == 0 else 8)
			var t := []; t.resize(Mesh.ARRAY_MAX); t[Mesh.ARRAY_VERTEX] = PackedVector3Array(g.v); t[Mesh.ARRAY_NORMAL] = PackedVector3Array(g.n); t[Mesh.ARRAY_TEX_UV] = PackedVector2Array(g.t); t[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(g.t2); t[Mesh.ARRAY_INDEX] = PackedInt32Array(g.i)
			while g.c.size() < g.v.size(): g.c.append(Color.WHITE)
			t[Mesh.ARRAY_COLOR] = PackedColorArray(g.c)
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t); ResourceSaver.save(am, "res://matieres_ville/maillages/gens_%d_%d.res" % [ci, e], ResourceSaver.FLAG_COMPRESS); prints(nom, e, g.i.size() / 3, g.v.size())
		sc.queue_free()
	var im := Image.create_from_data(nos * 6, (CORPS.size() + 1) / 2 * total, false, Image.FORMAT_RGBAF, tampon.to_byte_array()); im.convert(Image.FORMAT_RGBAH); ResourceSaver.save(im, "res://matieres_ville/gens.res", ResourceSaver.FLAG_COMPRESS); print(im.get_size())
	var h := FileAccess.open("res://matieres_ville/gens.json", FileAccess.WRITE); h.store_string(JSON.stringify({"anims": bornes, "total": total, "os": nos, "tailles": CORPS.map(func(c): return data.BODIES["garde" if c == "soldat" else c].height)})); h.close(); quit()
func _glb(f: String) -> Node: var d := GLTFDocument.new(); var s := GLTFState.new(); d.append_from_file(f, s); return d.generate_scene(s)
func _reduit(m: Mesh, cible: int) -> PackedInt32Array:
	if cible > 9000: return m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new(); st.create_from(m, 0); var t := .02
	var ix := st.generate_lod(t, cible * 3)
	while ix.size() > cible * 3.4 and t < 8.0: t *= 1.8; ix = st.generate_lod(t, cible * 3)
	return ix
func _corps(m: Mesh, cible: int, ci: int) -> Dictionary:
	var a := m.surface_get_arrays(0); var ix := _reduit(m, cible); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var po: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var pv := bo.size() / v.size()
	var g := {"v": [], "n": [], "t": [], "t2": [], "i": []}; var vu := {}
	for i in ix:
		if not vu.has(i):
			vu[i] = g.v.size(); var b0 := 0; var b1 := 0; var w0 := -1.0; var w1 := -1.0
			for k in pv:
				var w := po[i * pv + k]
				if w > w0: w1 = w0; b1 = b0; w0 = w; b0 = bo[i * pv + k]
				elif w > w1: w1 = w; b1 = bo[i * pv + k]
			w1 = maxf(w1, 0.0); g.v.append(v[i]); g.n.append(n[i]); g.t.append(u[i]); g.t2.append(Vector2(b0 + 32 * b1 + 1024 * ci, w0 / maxf(w0 + w1, 1e-4)))
		g.i.append(vu[i])
	return g
## Place un objet rigide tenu par un os, exprimé dans le repère de repos du corps.
func _ajoute(g: Dictionary, v: Array, n: Array, ix: Array, x: Transform3D, os: int, ci: int, uv: Vector2) -> void:
	var o: int = g.v.size()
	for i in v.size(): g.v.append(x * v[i]); g.n.append((x.basis * n[i]).normalized()); g.t.append(uv); g.t2.append(Vector2(os + 1024 * ci, 1.0))
	for i in ix: g.i.append(o + i)
func _arme(g: Dictionary, fx: Transform3D, data: GDScript, sk: Skeleton3D, sn: Skin, os: Array, ci: int, aabb: AABB) -> void:
	# Fusil taillé en trois morceaux dans l'encombrement du modèle : canon, fût, crosse
	var b := os.find(sk.find_bone("hand_r")); var x := sn.get_bind_pose(b).affine_inverse() * (data.GRIPS.rifle.xf as Transform3D) * fx; var ax := aabb.get_longest_axis_index(); var c := aabb.get_center(); var l := aabb.size[ax]
	for m: Array in [[-.5, .02, .011, 0.0, .99], [-.22, .16, .021, 0.0, .965], [.14, .5, .028, -.03, .965]]:
		var v := []; var n := []; var ix := []; var u := Vector3.ZERO; u[ax] = 1.0; var w := Vector3.UP if ax != 1 else Vector3.RIGHT; var r := u.cross(w)
		for i in 2:
			for k in 6: var d := w * cos(TAU * k / 6) * 1.35 + r * sin(TAU * k / 6); v.append(c + u * l * m[i] + d * m[2] * (1.5 if i == 1 and m[3] < 0 else 1.0) + w * (m[3] if i == 1 else 0.0)); n.append(d.normalized())
		for k in 6: var q := (k + 1) % 6; ix.append_array([k, q, k + 6, q, q + 6, k + 6, k + 6, k, q])
		_ajoute(g, v, n, ix, x, b, ci, Vector2(m[4], .975))
## Silhouette lointaine : sommets regroupés par cases, couleur moyenne portée par le sommet (uv négatif).
func _loin(m: Mesh, cible: int, ci: int, peau: Image) -> Dictionary:
	var s := _corps(m, 9999, ci); var pas := .10; var g := {}; var cx := ci % 4 * 512; var cy := ci / 4 * 512
	while pas < .4:
		g = {"v": [], "n": [], "t": [], "t2": [], "i": [], "c": []}; var vu := {}; var de := []; var nb := []; var tris := {}
		for i in s.v.size():
			var p: Vector3 = s.v[i]; var k := Vector3i((p / Vector3(pas, pas * 1.25, pas)).round()); var u: Vector2 = s.t[i]; var co := peau.get_pixel(cx + clampi(int(u.x * 512), 0, 511), cy + clampi(int(u.y * 512), 0, 511)).srgb_to_linear()
			if not vu.has(k): vu[k] = g.v.size(); g.v.append(Vector3.ZERO); g.n.append(Vector3.ZERO); g.t.append(Vector2(-1, -1)); g.t2.append(s.t2[i]); g.c.append(Color(0, 0, 0, 0)); nb.append(0)
			var j: int = vu[k]; de.append(j); nb[j] += 1; g.v[j] += p; g.n[j] += s.n[i]; g.c[j] += co
		for j in nb.size(): g.v[j] /= nb[j]; g.n[j] = (g.n[j] as Vector3).normalized(); g.c[j] /= float(nb[j])
		for i in range(0, s.i.size(), 3):
			var a: int = de[s.i[i]]; var b: int = de[s.i[i + 1]]; var c: int = de[s.i[i + 2]]
			if a == b or b == c or a == c: continue
			var q := [a, b, c]; q.sort()
			if not tris.has(q): tris[q] = 1; g.i.append_array([a, b, c])
		if g.i.size() / 3 <= cible: break
		pas *= 1.07
	return g
func _casque(g: Dictionary, sk: Skeleton3D, sn: Skin, os: Array, ci: int, k: int) -> void:
	var b := os.find(sk.find_bone("head")); var v := []; var n := []; var ix := []; var haut := -1e9; var c := Vector3.ZERO; var nb := 0
	for i in g.v.size(): if int(g.t2[i].x) % 32 == b: haut = maxf(haut, g.v[i].y); c += g.v[i]; nb += 1
	c /= nb; var pr := [[.150, -.115], [.142, -.085], [.128, -.03], [.092, .025], [.045, .052], [.001, .058]]
	for j in pr.size():
		for i in k + 1: var t := TAU * i / k; v.append(Vector3(c.x + pr[j][0] * .92 * cos(t), haut - .035 + pr[j][1], c.z - .005 + pr[j][0] * 1.12 * sin(t))); n.append(Vector3(cos(t), .15 + j * .35, sin(t)).normalized())
	for j in pr.size() - 1:
		for i in k: var p := j * (k + 1) + i; ix.append_array([p, p + 1, p + k + 1, p + 1, p + k + 2, p + k + 1])
	_ajoute(g, v, n, ix, Transform3D(), b, ci, Vector2(.99, .975))
