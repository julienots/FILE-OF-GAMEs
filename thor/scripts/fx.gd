class_name Fx extends Node3D
## Effets : tout est préparé d'avance et réutilisé. Aucun système de particules, aucune allocation en combat.
static var i: Fx
var mo: Monde; var br: Texture2D; var _e: Array[Dictionary] = []; var _g: Array[Dictionary] = []; var _o: Array[Dictionary] = []; var _s: Array[Dictionary] = []; var _l: Array[Dictionary] = []; var _bu: Array[Dictionary] = []; var _t := 0.0; var secousse := 0.0; var _mg: Array[ArrayMesh] = []; var _me: ArrayMesh; var _mo: ArrayMesh; var _ms: ArrayMesh; var _msp: SphereMesh; var _mq: QuadMesh
var _d: Array[Dictionary] = []; var _dm := {}; var dens := 1.0; var _lf: Array[OmniLight3D] = []; var _tf := 0.0; var _gf: Array[Dictionary] = []
const GENRES := { # n (0 petit, 1 moyen, 2 grand), genre, additif, durée, vit, cône, grav, frein, t0, t1, c0, c1, étirement, rayon
	"etincelles": [1, 0, 1.0, 0.7, 13.0, 0.75, -16.0, 1.2, 0.035, 0.010, Color(1.0, 0.86, 0.6), Color(1.0, 0.3, 0.05, 0.6), 0.055, 0.1], "foudre": [1, 0, 1.0, 0.45, 17.0, 1.0, -8.0, 3.0, 0.045, 0.008, Color(0.85, 0.95, 1.0), Color(0.2, 0.5, 1.0, 0.7), 0.05, 0.2], "poussiere": [1, 1, 0.0, 1.9, 6.0, 0.85, 0.5, 2.6, 0.6, 2.6, Color(0.40, 0.405, 0.43, 0.42), Color(0.33, 0.35, 0.40, 0.0), 0.0, 0.8], "fumee": [1, 1, 0.0, 3.2, 2.6, 0.6, 0.9, 1.0, 0.7, 3.4, Color(0.17, 0.17, 0.19, 0.55), Color(0.26, 0.27, 0.31, 0.0), 0.0, 0.6],
	"sang": [1, 0, 0.0, 0.8, 7.5, 0.55, -17.0, 0.7, 0.085, 0.03, Color(0.055, 0.006, 0.008, 1.0), Color(0.03, 0.003, 0.004, 0.7), 0.035, 0.12], "gravats": [1, 2, 0.0, 1.5, 10.5, 0.7, -17.0, 0.25, 0.10, 0.09, Color(0.17, 0.165, 0.16, 1.0), Color(0.12, 0.12, 0.12, 0.8), 0.0, 0.7], "feu": [0, 1, 1.0, 0.9, 2.4, 0.22, 1.2, 0.6, 0.42, 0.10, Color(1.0, 0.40, 0.10, 0.34), Color(0.8, 0.10, 0.02, 0.0), 0.0, 0.25], "braises": [0, 0, 1.0, 2.6, 1.6, 0.6, 0.7, 0.5, 0.026, 0.010, Color(1.0, 0.55, 0.16), Color(1.0, 0.2, 0.05, 0.0), 0.0, 0.5],
	"neige": [1, 1, 0.0, 1.5, 7.0, 0.8, -1.0, 2.4, 0.4, 1.8, Color(0.55, 0.60, 0.68, 0.5), Color(0.5, 0.55, 0.62, 0.0), 0.0, 0.6], "eau": [2, 0, 0.0, 1.3, 11.0, 0.55, -15.0, 0.5, 0.16, 0.30, Color(0.42, 0.48, 0.52, 0.55), Color(0.35, 0.42, 0.46, 0.0), 0.03, 0.8], "ames": [1, 0, 1.0, 1.8, 3.5, 0.9, 2.2, 1.2, 0.09, 0.02, Color(0.7, 0.9, 1.0), Color(0.2, 0.5, 0.9, 0.0), 0.05, 0.6], "vide": [1, 1, 0.0, 1.5, 5.0, 1.0, 0.0, 2.2, 0.8, 2.2, Color(0.03, 0.01, 0.05, 0.52), Color(0.10, 0.01, 0.10, 0.0), 0.0, 0.5], "eclats": [1, 2, 1.0, 1.1, 10.0, 0.9, -5.0, 1.4, 0.09, 0.02, Color(0.5, 0.95, 0.75), Color(0.1, 0.6, 0.4, 0.0), 0.0, 0.5], "cendre": [1, 2, 0.0, 2.4, 2.8, 0.8, 1.0, 1.3, 0.05, 0.02, Color(0.09, 0.085, 0.09, 1.0), Color(0.05, 0.05, 0.05, 0.0), 0.0, 1.0]}
func preparer(m: Monde) -> void:
	i = self; mo = m; br = m.bruit; for n in [14, 34, 90]: _mg.append(Monde.nuee(n, 20 + n))
	_me = _ruban(); _mo = _disque(); _ms = _tapis(); _msp = SphereMesh.new(); _msp.radial_segments = 32; _msp.rings = 16; _mq = QuadMesh.new(); _mq.size = Vector2(2, 2)
	for k in 26: _e.append(_neuf(_me, "eclair"))
	for k in 34: _g.append(_neuf(_mg[1], "gerbe"))
	for k in 10: _o.append(_neuf(_mo, "onde", true))
	for k in 16: _s.append(_neuf(_ms, "sceau", true))
	for k in 6: _bu.append(_neuf(_msp, "bulle"))
	for k in 5: var l := OmniLight3D.new(); l.visible = false; l.omni_attenuation = 1.3; l.light_specular = 0.6; l.shadow_enabled = false; add_child(l); _l.append({"n": l, "v": 0.0, "d": 1.0, "e": 1.0})
	for k in 4: var l := OmniLight3D.new(); l.visible = false; l.omni_attenuation = 1.2; l.shadow_enabled = false; add_child(l); _lf.append(l); var g := _neuf(_mg[0], "gerbe"); g.n.visible = false; _gf.append(g)
	for t in 4:
		var nm: String = ["eclat_a", "eclat_b", "eclat_c", "planche_eclat"][t]; if not mo.decor.mail.has(nm): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mo.decor.mail[nm][0]; mm.instance_count = 34; mm.visible_instance_count = 0; var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.material_override = mo.decor.matiere(nm); q.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000); add_child(q); _dm[t] = q
func _neuf(m: Mesh, sh: String, sol := false) -> Dictionary:
	var n := MeshInstance3D.new(); n.mesh = m; var s := ShaderMaterial.new(); s.shader = load("res://shaders/%s.gdshader" % sh); n.material_override = s; n.visible = false; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 60.0; add_child(n); if sh != "eclair": s.set_shader_parameter("bruit", br)
	if sol: s.set_shader_parameter("haut", mo.th); s.set_shader_parameter("cell", mo.cell); s.set_shader_parameter("N", float(mo.N))
	return {"n": n, "s": s, "v": -1.0, "d": 1.0, "id": 0}
static func _ruban() -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array()
	for b in 6: # le tronc puis cinq branches
		var n := 48 if b == 0 else 14; var k := v.size(); for s in n + 1: for c in [-1.0, 1.0]: v.append(Vector3.ZERO); u.append(Vector2(float(s) / n, c)); u2.append(Vector2(b, 0))
		for s in n: var a := k + s * 2; ix.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	return _maille(v, ix, u, u2)
static func _maille(v: PackedVector3Array, ix: PackedInt32Array, u: PackedVector2Array, u2 := PackedVector2Array()) -> ArrayMesh:
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = v; r[Mesh.ARRAY_TEX_UV] = u; r[Mesh.ARRAY_INDEX] = ix; if u2.size(): r[Mesh.ARRAY_TEX_UV2] = u2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return m
static func _disque() -> ArrayMesh: # disque au sol + rideau vertical
	var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array(); var S := 48
	for r in 13: for s in S + 1: var a := s * TAU / S; var p := Vector2(cos(a), sin(a)) * r / 12.0; v.append(Vector3(p.x, 0, p.y)); u.append(p); u2.append(Vector2.ZERO)
	for r in 12: for s in S: var a := r * (S + 1) + s; ix.append_array([a, a + 1, a + S + 2, a, a + S + 2, a + S + 1])
	var k := v.size(); for h in 4: for s in S + 1: var a := s * TAU / S; var p := Vector2(cos(a), sin(a)); v.append(Vector3(p.x, 0, p.y)); u.append(p); u2.append(Vector2(0.002 + h / 3.0, 0))
	for h in 3: for s in S: var a := k + h * (S + 1) + s; ix.append_array([a, a + 1, a + S + 2, a, a + S + 2, a + S + 1])
	return _maille(v, ix, u, u2)
static func _tapis() -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array(); var n := 18
	for z in n + 1: for x in n + 1: v.append(Vector3(x * 2.0 / n - 1, 0, z * 2.0 / n - 1)); u.append(Vector2(float(x) / n, float(z) / n))
	for z in n: for x in n: var a := z * (n + 1) + x; ix.append_array([a, a + 1, a + n + 2, a, a + n + 2, a + n + 1])
	return _maille(v, ix, u)
func _prendre(L: Array[Dictionary]) -> Dictionary: # le plus usé, si aucun n'est libre
	var b := L[0]; var bv := -1.0
	for q in L:
		if q.v < 0.0: b = q; break
		var u: float = q.v / q.d; if q.d < 900.0 and u > bv: bv = u; b = q
	b.v = 0.0; b.id += 1; b.n.visible = true; return b
static func v3(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
func eclair(a: Vector3, b: Vector3, col: Color, large := 0.22, vie := 0.28, branches := 3, ampl := 1.0) -> Dictionary:
	var q := _prendre(_e); q.d = vie; var s: ShaderMaterial = q.s; s.set_shader_parameter("a", a); s.set_shader_parameter("b", b); s.set_shader_parameter("couleur", v3(col)); s.set_shader_parameter("large", large); s.set_shader_parameter("ampl", ampl); s.set_shader_parameter("branches", float(branches)); s.set_shader_parameter("graine", randf() * 900.0); s.set_shader_parameter("vie", 1.0); q["suit"] = null; q.n.custom_aabb = AABB(a, Vector3.ZERO).expand(b).grow(4.0); return q
func gerbe(t: String, p: Vector3, d := Vector3.UP, e := 1.0, o := {}) -> Dictionary: # e : échelle ; o : col, vit, duree, boucle, rayon, spire, n
	var G: Array = GENRES[t]; var q := _prendre(_g); var s: ShaderMaterial = q.s; q.n.mesh = _mg[clampi(int(o.get("n", G[0])) - (1 if dens < 0.7 else 0), 0, 2)]; q.d = float(o.get("duree", G[3])); q["base"] = q.d; q.n.global_transform = Transform3D(Basis(), p); q["suit"] = o.get("suit"); q["dec"] = o.get("dec", Vector3.ZERO)
	var c0: Color = G[10]; var c1: Color = G[11]; if o.has("col"): var c: Color = o.col; c0 = Color(c.r, c.g, c.b, c0.a * c.a).lerp(Color(1, 1, 1, c0.a * c.a), 0.35 if G[2] > 0.5 else 0.0); c1 = Color(c.r, c.g, c.b, c1.a)
	var bo := bool(o.get("boucle", false)); if bo: q.d = float(o.get("tenue", 1e6))
	s.set_shader_parameter("genre", float(G[1])); s.set_shader_parameter("additif", G[2]); s.set_shader_parameter("duree", q.base); s.set_shader_parameter("dir", d); s.set_shader_parameter("cone", float(o.get("cone", G[5]))); s.set_shader_parameter("vit", float(o.get("vit", G[4])) * sqrt(e)); s.set_shader_parameter("grav", Vector3(0, o.get("grav", G[6]), 0)); s.set_shader_parameter("frein", G[7]); s.set_shader_parameter("t0", G[8] * e); s.set_shader_parameter("t1", G[9] * e); s.set_shader_parameter("c0", c0); s.set_shader_parameter("c1", c1); s.set_shader_parameter("etire", G[12]); s.set_shader_parameter("rayon", float(o.get("rayon", G[13] * e))); s.set_shader_parameter("boucle", 1.0 if bo else 0.0); s.set_shader_parameter("spire", float(o.get("spire", 0.0))); s.set_shader_parameter("age", 0.0); s.set_shader_parameter("force", 1.0); s.set_shader_parameter("eclaire", mo.flash * 0.6); return q
func fin(q: Dictionary, id := -1) -> void: # éteint doucement un effet tenu
	if q.is_empty() or (id >= 0 and q.id != id): return
	if q.v >= 0.0 and q.d > q.v + 0.6: q.v = 0.0 if not q.has("base") else q.v; q.d = q.v + 0.6; q["eteint"] = q.v
func onde(p: Vector3, r: float, col: Color, vie := 0.7, haut := 2.0, f := 1.0, colle := true) -> void:
	var q := _prendre(_o); q.d = vie; q.n.global_transform = Transform3D(Basis.from_scale(Vector3(r, 1, r)), p); var s: ShaderMaterial = q.s; s.set_shader_parameter("couleur", v3(col)); s.set_shader_parameter("monte", haut); s.set_shader_parameter("force", f); s.set_shader_parameter("colle", 1.0 if colle else 0.0); s.set_shader_parameter("crat", mo.crat)
func sceau(p: Vector3, r: float, genre: int, col: Color, vie := 2.0, f := 1.0, colle := true, ouvre := 0.4) -> Dictionary:
	var q := _prendre(_s); q.d = vie; q["ouvre"] = ouvre; q["f"] = f; q["suit"] = null; q.n.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU if genre != 1 else 0.0).scaled(Vector3(r, r, r)), p); var s: ShaderMaterial = q.s; s.set_shader_parameter("genre", float(genre)); s.set_shader_parameter("couleur", v3(col)); s.set_shader_parameter("graine", randf() * 9.0); s.set_shader_parameter("colle", 1.0 if colle else 0.0); s.set_shader_parameter("crat", mo.crat); s.set_shader_parameter("k", 0.0); return q
func bulle(sur: Node3D, r: float, col: Color, vie: float, f := 1.0, dec := Vector3.ZERO) -> Dictionary:
	var q := _prendre(_bu); q.d = vie; q["suit"] = sur; q["dec"] = dec; q["r"] = r; q["f"] = f; q["choc"] = 0.0; q.s.set_shader_parameter("couleur", v3(col)); return q
func lumiere(p: Vector3, col: Color, e := 4.0, r := 14.0, vie := 0.3) -> void:
	var b := _l[0]
	for q in _l:
		if q.v < b.v: b = q
	b.v = vie; b.d = vie; b.e = e; var l: OmniLight3D = b.n; l.light_color = col; l.omni_range = r; l.global_position = p; l.visible = true
func debris(p: Vector3, r: float, d: Vector3, metal: bool, nom := "") -> void:
	var bois := nom.begins_with("arbre") or nom.begins_with("maison") or nom.begins_with("cabane") or nom.begins_with("palis") or nom.begins_with("char"); d = d.normalized() if d.length() > 0.1 else Vector3.UP; Son.jouer("bois_casse" if bois else ("marteau_pierre" if metal else "pierre_casse"), p, minf(r - 2.0, 5.0)); gerbe("poussiere", p, Vector3.UP, 1.0 + r * 0.35); gerbe("gravats", p, d + Vector3.UP, 1.0 + r * 0.12); if r > 4.0: Son.jouer("pilier_tombe", p, 2.0); gerbe("poussiere", p + Vector3.DOWN * r * 0.6, Vector3.UP, 2.0 + r * 0.4, {"vit": 11.0})
	for k in int(clampf(r * 3.0, 4, 16) * dens): morceau(3 if bois else randi() % 3, p + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * r * 0.5, d * randf_range(2, 9) + Vector3(randf_range(-4, 4), randf_range(3, 9), randf_range(-4, 4)), randf_range(0.4, 1.0) * (0.6 + r * 0.16))
	secouer(clampf(r * 0.10, 0.1, 0.6), p)
func morceau(t: int, p: Vector3, v: Vector3, e: float) -> void:
	if not _dm.has(t): return
	if _d.size() > 110: _d.pop_front()
	_d.append({"t": t, "p": p, "v": v, "e": e, "b": Basis.from_euler(Vector3(randf() * 6, randf() * 6, 0)), "a": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "w": randf_range(3, 11), "vie": randf_range(4.0, 8.0)})
func gravats(p: Vector3, n: int, f := 1.0) -> void: for k in int(n * dens): morceau(randi() % 3, p + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)), Vector3(randf_range(-5, 5), randf_range(4, 10), randf_range(-5, 5)) * f, randf_range(0.25, 0.7) * f)
func secouer(f: float, p = null) -> void:
	if p != null: var c := get_viewport().get_camera_3d(); if c: f *= clampf(1.0 - (c.global_position.distance_to(p) - 6.0) / 60.0, 0.0, 1.0)
	secousse = minf(1.4, maxf(secousse, f))
## Impact complet de foudre au sol : colonne, onde, cratère, lumière, son.
func foudroie(p: Vector3, col: Color, f := 1.0, crat := true, son := true) -> void:
	var ciel := p + Vector3(randf_range(-9, 9), 70.0, randf_range(-9, 9)); if mo.plaf and not mo.dessous: ciel = Vector3(p.x, mo.haut(p) + 1.0, p.z)
	eclair(ciel, p, col, 0.55 * f, 0.34, 5); eclair(ciel, p, Color(1, 1, 1), 0.2 * f, 0.22, 1, 1.4); lumiere(p + Vector3.UP * 2.0, col, 9.0 * f, 26.0, 0.35); mo.eclairer(ciel - p + Vector3(0, 20, 0), v3(col) * 0.7, 0.75 * f); gerbe("foudre", p, Vector3.UP, 1.4 * f, {"col": col}); gerbe("gravats", p, Vector3.UP, f); gerbe("poussiere", p, Vector3.UP, 1.2 * f); onde(p, 7.0 * f, col, 0.55, 2.2 * f); secouer(0.45 * f, p); if crat: mo.cratere(p, 2.2 * f, 0.55 * f, col, 1.0)
	if son: Son.jouer("eclair", p, 2.0 * f); Son.jouer("impact_sol", p, -2.0)
func _process(dt: float) -> void:
	_t += dt; secousse = maxf(0.0, secousse - dt * (1.1 + secousse * 1.6))
	for q in _e:
		if q.v < 0.0: continue
		q.v += dt; if q.v > q.d: q.v = -1.0; q.n.visible = false; continue
		q.s.set_shader_parameter("t", _t); q.s.set_shader_parameter("vie", (1.0 - q.v / q.d) * (0.75 + 0.25 * sin(_t * 90.0)))
	for q in _g: if q.v >= 0.0: _vivre_g(q, dt)
	for q in _o:
		if q.v < 0.0: continue
		q.v += dt; if q.v > q.d: q.v = -1.0; q.n.visible = false; continue
		q.s.set_shader_parameter("k", 1.0 - pow(1.0 - q.v / q.d, 2.2))
	for q in _s:
		if q.v < 0.0: continue
		q.v += dt; if q.v > q.d or (q.suit != null and not is_instance_valid(q.suit)): q.v = -1.0; q.n.visible = false; continue
		if q.suit: q.n.global_position = q.suit.global_position + q.get("dec", Vector3.ZERO)
		q.s.set_shader_parameter("t", _t); q.s.set_shader_parameter("k", clampf(q.v / maxf(q.ouvre, 0.01), 0.0, 1.0)); q.s.set_shader_parameter("force", q.f * clampf((q.d - q.v) / minf(0.6, q.d * 0.5), 0.0, 1.0))
	for q in _bu:
		if q.v < 0.0: continue
		q.v += dt; if q.v > q.d or (q.suit != null and not is_instance_valid(q.suit)): q.v = -1.0; q.n.visible = false; continue
		if q.suit: q.n.global_position = q.suit.global_position + q.dec
		q.choc = maxf(0.0, q.choc - dt * 3.0); q.n.scale = Vector3.ONE * q.r * 2.0 * smoothstep(0.0, 0.3, q.v); q.s.set_shader_parameter("t", _t); q.s.set_shader_parameter("choc", q.choc); q.s.set_shader_parameter("force", q.f * clampf((q.d - q.v) * 2.0, 0.0, 1.0))
	for q in _l: if q.v > 0.0: q.v -= dt; var u: float = maxf(0.0, q.v / q.d); q.n.light_energy = q.e * u * u * (0.8 + 0.2 * sin(_t * 70.0)); if q.v <= 0.0: q.n.visible = false
	_morceaux(dt); _feux(dt)
func _vivre_g(q: Dictionary, dt: float) -> void:
	q.v += dt; if q.v > q.d or (q.suit != null and not is_instance_valid(q.suit)): q.v = -1.0; q.erase("eteint"); q.n.visible = false; return
	if q.suit: q.n.global_position = q.suit.global_position + q.dec
	q.s.set_shader_parameter("age", q.v); if q.has("eteint"): q.s.set_shader_parameter("force", clampf((q.d - q.v) / 0.6, 0.0, 1.0))
func _morceaux(dt: float) -> void:
	if _d.is_empty() and _dm.values().all(func(x): return x.multimesh.visible_instance_count == 0): return
	var n := {0: 0, 1: 0, 2: 0, 3: 0}
	for k in range(_d.size() - 1, -1, -1):
		var q := _d[k]; q.vie -= dt; if q.vie < 0.0: _d.remove_at(k); continue
		if q.w > 0.0:
			q.v.y -= 19.0 * dt; q.p += q.v * dt; q.b = q.b.rotated(q.a, q.w * dt); var y: float = mo.hp(q.p) + 0.12 * q.e; if q.p.y < y and q.v.y < 0.0: q.p.y = y; q.v = Vector3(q.v.x * 0.5, -q.v.y * 0.32, q.v.z * 0.5); q.w *= 0.5; if q.v.length() < 1.2: q.w = 0.0
		var m: MultiMesh = _dm[q.t].multimesh; if n[q.t] < m.instance_count: m.set_instance_transform(n[q.t], Transform3D(q.b.scaled(Vector3.ONE * q.e * clampf(q.vie, 0.0, 1.0)), q.p)); n[q.t] += 1
	for t in _dm: _dm[t].multimesh.visible_instance_count = n[t]
## Braseros, champignons, piliers : les plus proches reçoivent une vraie lumière et des flammes.
var _fp := {}
func _feux(dt: float) -> void:
	var de := mo.decor; _tf -= dt; if _tf < 0.0:
		_tf = 0.35; var c := get_viewport().get_camera_3d(); if c == null: return
		var L := []; for k in de.feux: if de.vis[k] == 1: var d := de.po[k].distance_squared_to(c.global_position); if d < 8100.0: L.append([d, k])
		L.sort_custom(func(a, b): return a[0] < b[0]); _fp.clear(); for k in mini(4, L.size()): _fp[k] = L[k][1]
	for k in 4:
		var l := _lf[k]; var g := _gf[k]; if not _fp.has(k): l.visible = false; g.n.visible = false; continue
		var o: int = _fp[k]; var n := de.noms[de.ty[o]]; var p := de.tr[o].origin + Vector3(0, float(de.info.get(n, {}).get("taille", [0, 2, 0])[1]) * de.et[o] * (0.92 if n == "brasero" else 0.6), 0); l.visible = true; l.global_position = p + Vector3(0, 0.4, 0); l.light_color = Decor.FEU[n]; l.omni_range = 15.0 if n == "brasero" else 11.0; l.light_energy = (2.6 if n == "brasero" else 1.3) * (0.85 + 0.15 * sin(_t * 11.0 + k) * sin(_t * 7.3 + k * 2.0))
		g.n.visible = n == "brasero"
		if n == "brasero":
			g.n.global_position = p; var s: ShaderMaterial = g.s
			if not g.has("pret"):
				g["pret"] = 1; var G: Array = GENRES.feu
				for z in [["genre", 1.0], ["additif", 1.0], ["duree", 1.0], ["cone", 0.2], ["vit", 2.2], ["grav", Vector3(0, 1.4, 0)], ["frein", 0.6], ["t0", 0.55], ["t1", 0.12], ["c0", G[10]], ["c1", G[11]], ["rayon", 0.42], ["boucle", 1.0], ["dir", Vector3.UP]]: s.set_shader_parameter(z[0], z[1])
			s.set_shader_parameter("age", _t)
func _liste() -> String: # contrôle : effets en cours
	var r := ""
	for q in _g: if q.v < q.d and q.n.visible: r += "%s d%.1f c0 %s c1 %s t1 %.1f f%s\n" % [q.n.global_position.round(), q.d, q.s.get_shader_parameter("c0"), q.s.get_shader_parameter("c1"), q.s.get_shader_parameter("t1"), q.s.get_shader_parameter("force")]
	return r
