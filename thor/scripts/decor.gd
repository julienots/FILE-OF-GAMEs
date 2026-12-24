class_name Decor extends Node3D
## Tout le décor : un MultiMesh par type et par niveau de détail, reconstruit autour de la caméra. Collisions et destruction par objet.
const PAS := 40.0
const VENT := {"arbre_mort_a": 1.0, "arbre_mort_b": 1.0, "arbre_pendu": 0.8, "sapin_mort": 1.2, "fougere_morte": 14.0, "pendu": 9.0, "cocon": 3.0}
const EMI := {"pierre_runique": [Vector3(0.30, 0.62, 1.0) * 5.0, 1.0], "stele": [Vector3(0.35, 0.65, 1.0) * 4.0, 1.0], "corne_runique": [Vector3(0.9, 0.55, 0.2) * 4.0, 1.0], "cristal_noir": [Vector3(0.55, 0.12, 0.9) * 5.0, 1.0], "pilier_lumiere": [Vector3(1.0, 0.78, 0.42) * 6.0, 1.0], "anneau_runique": [Vector3(0.9, 0.6, 0.35) * 5.0, 1.0], "champignons": [Vector3(0.04, 0.20, 0.17), 0.0], "oeufs": [Vector3(0.10, 0.045, 0.02), 0.0], "porte_hel": [Vector3(0.15, 0.7, 0.75) * 4.0, 1.0], "oeil_pierre": [Vector3(0.8, 0.1, 0.25) * 4.0, 1.0], "pont_bifrost": [Vector3(0.5, 0.7, 1.0) * 3.0, 1.0], "chaine_geante": [Vector3(0.2, 0.5, 1.0) * 2.0, 1.0], "epee_geante": [Vector3(0.3, 0.6, 1.0) * 3.0, 1.0]}
const FEU := {"brasero": Color(1.0, 0.48, 0.16), "champignons": Color(0.15, 0.85, 0.70), "pilier_lumiere": Color(1.0, 0.75, 0.4), "cristal_noir": Color(0.6, 0.2, 1.0), "oeufs": Color(0.9, 0.4, 0.15)}
var mo: Monde; var info := {}; var mail := {}; var noms: PackedStringArray; var ty := PackedInt32Array(); var tr: Array[Transform3D] = []; var bu: Array[PackedFloat32Array] = []; var ra := PackedFloat32Array(); var pv := PackedFloat32Array(); var vis := PackedByteArray(); var po := PackedVector3Array(); var et := PackedFloat32Array()
var grille := {}; var _rt := PackedFloat32Array(); var _mm := {}; var _cp := Vector3(1e9, 0, 0); var _cd := Vector3.ZERO; var proches := PackedInt32Array(); var _cc := Vector2i(99999, 0); var portee := 420.0; var kl := 1.0; var ombre := 45.0; var mats := {}
var corps := {}; var _crid := {}; var _pcol := Vector3(1e9, 0, 0); var feux := PackedInt32Array(); var casses := 0; var _n0 := 0; var tris := 0
signal brise(p: Vector3, nom: String, r: float)
func construire(m: Monde) -> void:
	mo = m; info = JSON.parse_string(FileAccess.get_file_as_string("res://data/decor.json")) if FileAccess.file_exists("res://data/decor.json") else {}; if ResourceLoader.exists("res://data/decor.res"): mail = load("res://data/decor.res").get_meta("d")
	noms = PackedStringArray(m.J.noms); _n0 = 0
	for k in m.props.size() / 8:
		var o := k * 8; var P := m.props; var n := noms[int(P[o])]; if not mail.has(n): continue
		var b := Basis.from_euler(Vector3(deg_to_rad(P[o + 6]), deg_to_rad(P[o + 4]), deg_to_rad(P[o + 7]))).scaled(Vector3.ONE * P[o + 5]); ajouter(n, Transform3D(b, Vector3(P[o + 1], P[o + 2], P[o + 3])))
	_n0 = ty.size()
func _type(n: String) -> int:
	var t := noms.find(n); if t < 0: noms.append(n); t = noms.size() - 1
	return t
func ajouter(n: String, t: Transform3D) -> int:
	if not mail.has(n): return -1
	var k := ty.size(); ty.append(_type(n)); tr.append(t); var b := t.basis; bu.append(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])); var e := b.get_scale().x; var bb: AABB = mail[n][0].get_aabb(); ra.append((bb.size * 0.5).length() * e); po.append(t * bb.get_center()); et.append(e); vis.append(1); pv.append(float(info.get(n, {}).get("pv", 0)) * e)
	var c := Vector2i(floori(t.origin.x / PAS), floori(t.origin.z / PAS)); if not grille.has(c): grille[c] = PackedInt32Array()
	grille[c].append(k); if FEU.has(n): feux.append(k)
	return k
func matiere(n: String) -> ShaderMaterial:
	if mats.has(n): return mats[n]
	var cle := n if EMI.has(n) or VENT.has(n) else "_"
	if not mats.has(cle):
		var s := ShaderMaterial.new(); s.shader = load("res://shaders/objet.gdshader"); s.set_shader_parameter("mats", mo.mats); s.set_shader_parameter("rels", mo.rels); s.set_shader_parameter("bruit", mo.bruit); if VENT.has(n): s.set_shader_parameter("vegetal", VENT[n])
		if EMI.has(n): s.set_shader_parameter("emi", EMI[n][0]); s.set_shader_parameter("veines", EMI[n][1])
		mats[cle] = s
	mats[n] = mats[cle]; return mats[cle]
func qualite(q: int) -> void: portee = [230.0, 300.0, 420.0, 560.0, 800.0][q]; kl = [0.55, 0.75, 1.0, 1.35, 1.9][q]; ombre = [0.0, 35.0, 50.0, 70.0, 100.0][q]; _cp = Vector3(1e9, 0, 0); _cc = Vector2i(99999, 0)
func suivre(cam: Camera3D, _dt: float) -> void:
	var c := cam.global_position; var d := -cam.global_basis.z; if c.distance_squared_to(_cp) < 6.0 and d.dot(_cd) > 0.985: return
	_cp = c; _cd = d; var cc := Vector2i(floori(c.x / PAS), floori(c.z / PAS))
	if cc != _cc: # objets possibles autour de cette case ; les géants se voient de très loin
		_cc = cc; proches.clear(); var n := ceili(maxf(portee, 900.0) / PAS)
		for z in range(-n, n + 1): for x in range(-n, n + 1):
			var g = grille.get(cc + Vector2i(x, z)); if g == null: continue
			var dc := Vector2(x, z).length() * PAS - PAS; for k in g: if vis[k] == 1 and dc < minf(portee * 2.6, portee * (0.22 + ra[k] * 0.11)): proches.append(k)
	var f := Vector2(d.x, d.z); var fl := f.length(); f = f / maxf(fl, 0.01); var ouvert := cam.fov * 0.5 * maxf(1.0, get_viewport().get_visible_rect().size.aspect()); var co := cos(deg_to_rad(minf(ouvert * 0.62 + 24.0, 100.0))); if absf(d.y) > 0.75: co = -1.0
	var B := {}; tris = 0
	for k in proches:
		if vis[k] == 0: continue
		var p := po[k]; var v := p - c; var r := ra[k]; var di := v.length() - r; if di > portee * (0.22 + r * 0.11): continue
		if di > 6.0 and (di > ombre or v.x * f.x + v.z * f.y < 0.0 and di > 22.0): var w := Vector2(v.x, v.z); var wl := w.length(); if w.dot(f) < wl * co - r * 1.4: continue
		var e := maxf(di, 0.5) / (minf(r, 14.0) * 0.6 + 2.2) / kl; var l := 0 if e < 5.5 else (1 if e < 15.0 else (2 if e < 40.0 else 3)); var cle := ty[k] * 4 + l; if not B.has(cle): B[cle] = PackedFloat32Array()
		B[cle].append_array(bu[k])
	for cle in _mm: if not B.has(cle): _mm[cle].visible = false
	for cle in B:
		var n := noms[cle / 4]; var A: PackedFloat32Array = B[cle]; var nb := A.size() / 12; var mi: MultiMeshInstance3D = _mm.get(cle)
		if mi == null: mi = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mail[n][cle % 4]; mi.multimesh = mm; mi.material_override = matiere(n); mi.extra_cull_margin = 0.0; mi.custom_aabb = AABB(Vector3(-4000, -1000, -4000), Vector3(8000, 3000, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cle % 4 < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); _mm[cle] = mi
		var m := mi.multimesh; if m.instance_count < nb: m.instance_count = ceili(nb * 1.3 / 8.0) * 8
		A.resize(m.instance_count * 12); m.buffer = A; m.visible_instance_count = nb; mi.visible = true; tris += nb * m.mesh.surface_get_array_index_len(0) / 3
# --- collisions : corps statiques autour des points donnés (héros) ---
func collisions(p: Vector3) -> void:
	if p.distance_squared_to(_pcol) < 36.0: return
	_pcol = p; var E := get_world_3d().space; var garde := {}
	for k in autour(p, 62.0, 40.0):
		var n := noms[ty[k]]; var c: Array = info.get(n, {}).get("col", []); if c.is_empty(): continue
		garde[k] = true; if corps.has(k): continue
		var b := PhysicsServer3D.body_create(); PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC); PhysicsServer3D.body_set_space(b, E); PhysicsServer3D.body_set_collision_layer(b, 2); PhysicsServer3D.body_set_collision_mask(b, 0); var L := [b]; var e := et[k]; var T := Transform3D(tr[k].basis.orthonormalized(), tr[k].origin)
		for s in c:
			var q: RID; var D: Array = s.d; if s.t == "cyl": q = PhysicsServer3D.cylinder_shape_create(); PhysicsServer3D.shape_set_data(q, {"radius": maxf(D[0] * e, 0.05), "height": maxf(D[1] * e, 0.05)})
			else: q = PhysicsServer3D.box_shape_create(); PhysicsServer3D.shape_set_data(q, Vector3(maxf(D[0], 0.1), maxf(D[1], 0.1), maxf(D[2], 0.1)) * 0.5 * e)
			PhysicsServer3D.body_add_shape(b, q, Transform3D(Basis(Vector3.UP, deg_to_rad(float(s.get("ry", 0.0)))), Vector3(s.c[0], s.c[1], s.c[2]) * e)); L.append(q)
		PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, T); corps[k] = L; _crid[b] = k
	for k in corps.keys(): if not garde.has(k): _oter(k)
func _oter(k: int) -> void:
	if not corps.has(k): return
	var L: Array = corps[k]; _crid.erase(L[0]); for r in L: PhysicsServer3D.free_rid(r)
	corps.erase(k)
func _exit_tree() -> void: for k in corps.keys(): _oter(k)
func objet(r: RID) -> int: return _crid.get(r, -1)
func autour(p: Vector3, r: float, marge := 0.0) -> PackedInt32Array: # objets dont l'enveloppe touche la sphère
	var o := PackedInt32Array(); var n := ceili((r + 26.0) / PAS); var cc := Vector2i(floori(p.x / PAS), floori(p.z / PAS))
	for z in range(-n, n + 1): for x in range(-n, n + 1):
		var g = grille.get(cc + Vector2i(x, z)); if g == null: continue
		for k in g: if vis[k] == 1: var l := r + minf(ra[k], 60.0); if po[k].distance_squared_to(p) < l * l: o.append(k)
	return o
# --- destruction ---
func frapper(p: Vector3, r: float, f: float, d := Vector3.ZERO) -> int:
	var n := 0
	for k in autour(p, r):
		if pv[k] <= 0.0: continue
		var q := po[k]; var e := absf(q.y - p.y); if Vector2(q.x - p.x, q.z - p.z).length() > r + _large(k) or e > r + ra[k]: continue
		pv[k] -= f; if pv[k] <= 0.0: casser(k, d if d != Vector3.ZERO else (q - p)); n += 1
	return n
func _large(k: int) -> float: var t: Array = info.get(noms[ty[k]], {}).get("taille", [1, 1, 1]); return maxf(t[0], t[2]) * 0.42 * et[k]
func retirer(k: int) -> void: vis[k] = 0; _oter(k); _cp = Vector3(1e9, 0, 0)
func casser(k: int, d: Vector3) -> void:
	var n := noms[ty[k]]; retirer(k); casses += 1; var b: String = info.get(n, {}).get("brise", ""); if b != "": var j := ajouter(b, tr[k]); if j >= 0: pv[j] = 0.0; _cc = Vector2i(99999, 0); _pcol = Vector3(1e9, 0, 0)
	if Fx.i: Fx.i.debris(po[k], minf(ra[k], 9.0), d, metal(k), n)
	brise.emit(po[k], n, ra[k])
func metal(k: int) -> bool: return bool(info.get(noms[ty[k]], {}).get("metal", false))
func reparer(p: Vector3, r: float) -> int:
	var n := 0
	for k in ty.size(): if vis[k] == 0 and pv[k] <= 0.0 and po[k].distance_to(p) < r: vis[k] = 1; pv[k] = float(info.get(noms[ty[k]], {}).get("pv", 0)) * et[k]; n += 1
	if n > 0:
		for k in ty.size(): if vis[k] == 1 and noms[ty[k]].ends_with("_b") and po[k].distance_to(p) < r and k >= _n0: retirer(k); pv[k] = 1.0
		_cc = Vector2i(99999, 0); _pcol = Vector3(1e9, 0, 0)
	return n
