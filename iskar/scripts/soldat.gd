class_name Soldat extends Node3D
## Fantassin de la Directive : patrouille, couvre, tire en rafales ; désarmé, il fuit.
var p: Perso
var pv := 55.0
var pvm := 55.0
var vivant := true
var hostile := true
var arme := true
var rayon := 0.7
var garde := Vector3.INF       # poste à garder
var vu := false
var _c := 0.0
var _raf := 0
var _cote := 1.0
var _dec := 0.0
var _v := Vector3.ZERO
var _fin := -1.0
var _pas := 0.0
var _bloc := 0.0
var _choix := 0.0
var _vise := 0.0
var tenu := false              # soulevé par son armure
var but := Vector3.ZERO
var masse := 0.1
var genre := "soldat"
var _lance := 0.0
var _tn := 0.0
static func creer(pos: Vector3, garde_ := Vector3.INF) -> Soldat: var s := Soldat.new(); s.position = pos; s.garde = garde_; return s
func _ready() -> void:
	p = Perso.creer("soldat", Color(1, 0.3, 0.2), true); p.proche = 17.0; add_child(p); pv *= 1.0 + 0.07 * (Etat.niveau - 1); pvm = pv; _c = randf_range(0.5, 2.5); _cote = -1.0 if randf() < 0.5 else 1.0; rotation.y = randf() * TAU; Jeu.moi.cibles.append(self)
func centre() -> Vector3: return global_position + Vector3.UP * 1.15
func blesser(deg: float, dir: Vector3, src := "") -> void:
	if not vivant: return
	pv -= deg; p.choc(1.0); vu = true; _v += Vector3(dir.x, 0, dir.z) * minf(6, deg * 0.06)
	if pv <= 0: mourir(dir, deg)
func mourir(dir := Vector3.ZERO, deg := 0.0) -> void:
	vivant = false; hostile = false; tenu = false; _lance = 0; p.force_clip = ""; p.mat.set_shader_parameter("emprise", 0.0); Etat.bilan["soldats"] += 1; Etat.gagner(10); Jeu.moi.abattu(self); p.mourir(); p.fusil = false; _v = Vector3(dir.x, 0, dir.z).normalized() * minf(16, deg * 0.09); _v.y = minf(9, deg * 0.045); _fin = 7.0
	if _v.length() > 1: rotation.y = atan2(_v.x, _v.z)
	if randf() < 0.35: Son.la("cri", global_position, 2)
## Soulevé par les plaques de son gilet : l'arme tombe en morceaux, les pieds quittent le sol.
func saisir() -> void:
	if not vivant: return
	desarmer(); tenu = true; hostile = false; _fin = -1.0; _tn = 0.0; p.force_clip = "souleve"; p.mat.set_shader_parameter("emprise", 0.8); Son.la("saisir", centre(), 0, 1.35); if randf() < 0.6: Son.la("cri", global_position, 0)
func lancer(dir: Vector3, v: float) -> void: tenu = false; _lance = 3.0; _v = dir * minf(v, 46.0); p.force_clip = "projete"
func lacher() -> void: tenu = false; _lance = 3.0; _v = Vector3.ZERO; p.force_clip = "projete"
## Son armure se referme sur lui.
func broyer() -> void: tenu = false; FX.gerbe("etincelles", centre(), 0.8); Son.la("broyer", centre(), -2, 1.5); mourir(Vector3.DOWN, 0)
func _heurte(b, d: Vector3) -> void:
	_lance = 0; p.mat.set_shader_parameter("emprise", 0.0); p.force_clip = ""; Son.la("coup", centre(), 3); FX.gerbe("poussiere", centre(), 0.8); FX.secouer(0.15, centre()); if b and b.has_method("blesser") and not b is Joueur: b.blesser(55.0 * Etat.degats(), d, "masse")
	mourir(d, 60)
## L'arme est arrachée des mains : elle file vers Iskar.
func desarmer() -> void:
	if not arme or not vivant: return
	arme = false; hostile = false; p.fusil = false; if p.arme: p.arme.visible = false
	FX.trait_(centre(), Jeu.moi.joueur.centre(), Color(1, 0.55, 0.2), 0.08, 0.3, 0, 1.2); FX.gerbe("etincelles", centre(), 0.4); Etat.gagner(6); Jeu.moi.abattu(self); _fin = 16.0
	if randf() < 0.5: Son.crier(["s3", "s4", "s7", "s10", "s12"][randi() % 5])
func _physics_process(dt: float) -> void:
	var j := Jeu.moi; var m := j.monde; var g := global_position; var ec := j.joueur.global_position - g; var d := Vector2(ec.x, ec.z).length()
	if tenu and vivant:
		_tn += dt; var v := but - Vector3.UP * 1.0 - g; _v = _v.lerp((v * 5.0).limit_length(26), 1 - exp(-6 * dt)); global_position = g + _v * dt; global_position.y = maxf(global_position.y, m.h(g.x, g.z)); rotation.y += dt * 0.5 * _cote; p.vit = 0
		if _tn > 14.0 or j.joueur.pv <= 0: lacher()
		return
	if _lance > 0 and vivant:
		_lance -= dt; _v.y -= 9.0 * dt; var q := g + _v * dt; var yy := m.h(q.x, q.z); if _v.length() > 4: rotation.y = atan2(_v.x, _v.z)
		for c in j.cibles: if c != self and is_instance_valid(c) and c.vivant and c.centre().distance_to(q + Vector3.UP) < c.rayon + 0.8: _heurte(c, _v.normalized()); return
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP, q + Vector3.UP, 1)); if r: _heurte(r["collider"], _v.normalized()); return
		global_position = q; if q.y <= yy or _lance <= 0: global_position.y = maxf(q.y, yy); _heurte(null, _v.normalized())
		return
	if _fin > 0: _fin -= dt; if _fin <= 0: retirer(); return
	if d > 260: retirer(); return
	var y := m.h(g.x, g.z)
	if not vivant:
		if g.y > y + 0.02 or _v.y > 0: _v.y -= 20 * dt
		else: _v = _v.lerp(Vector3.ZERO, 1 - exp(-6 * dt)); _v.y = 0
		g += _v * dt; g.y = maxf(g.y, y); if _fin < 1.2: g.y = y - (1.2 - _fin) * 0.4
		global_position = g; return
	var but := Vector3.ZERO; var vm := 0.0; _dec -= dt; _c -= dt; _choix -= dt; var cap := rotation.y
	if not arme: but = -ec; vm = 5.6
	elif not vu:
		if (d < 62 and j.alerte > 0) or d < 34:
			vu = true; if randf() < 0.3: Son.crier(["s1", "s8"][randi() % 2])
		elif garde != Vector3.INF and _choix < 0: _choix = randf_range(4, 9); _dec = randf_range(1, 4); cap = randf() * TAU; rotation.y = cap
		if _dec > 0 and garde != Vector3.INF: but = garde - g if g.distance_to(garde) > 9 else Vector3(-sin(cap), 0, -cos(cap)); vm = 1.25
	else:
		cap = atan2(-ec.x, -ec.z)
		if _choix < 0: _choix = randf_range(1.5, 3.8); _cote = [-1.0, 0.0, 1.0, 0.0][randi() % 4]
		if d > 34: but = ec; vm = 5.2
		elif d < 9: but = -ec; vm = 4.2
		elif _cote != 0 and _raf == 0: but = ec.cross(Vector3.UP) * _cote; vm = 3.4
		if d < 78 and _c <= 0 and vm < 4: _tirer(j, ec)
	if _bloc > 0: _bloc -= dt; but = but.rotated(Vector3.UP, 1.4 * (_cote if _cote != 0 else 1.0))
	but.y = 0
	var vv := but.normalized() * vm if but.length() > 0.1 else Vector3.ZERO; _v = _v.lerp(vv, 1 - exp(-6 * dt)); _v.y = 0; var sp := _v.length()
	if sp > 0.2:
		if Engine.get_physics_frames() % 5 == get_instance_id() % 5: var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP * 0.9, g + Vector3.UP * 0.9 + _v.normalized() * 1.7, 1)); if r and r["normal"].y < 0.6: _bloc = 0.8; _v = r["normal"] * 1.5
		g += _v * dt; if sp > 1.6 and (not vu or not arme or vm > 4): cap = atan2(-_v.x, -_v.z)
	var h2 := m.h(g.x, g.z)
	if h2 > 0.3: global_position = Vector3(g.x, h2, g.z)
	rotation.y = lerp_angle(rotation.y, cap, 1 - exp(-8 * dt)); p.vit = sp; p.allure = _v if sp > 0.3 else Vector3.ZERO; p.regard = j.joueur.centre() if vu and d < 40 else Vector3.INF
	for c in j.cibles: if c != self and c is Soldat and is_instance_valid(c): var e: Vector3 = global_position - c.global_position; if e.length_squared() < 1.7: _v += e.normalized() * dt * 9
func _tirer(j: Jeu, _ec: Vector3) -> void:
	var c := j.joueur.centre(); var b := centre() + Vector3.UP * 0.25; p.geste("r", c - b, 0.6); _vise += 1
	if _raf == 0 and _vise < 14: return
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(b, c, 1)).is_empty(): _c = 0.6; _raf = 0; _vise = 0; return
	var dir := (c - b).normalized(); b += dir * 0.7; var e := 0.055 - 0.002 * Etat.niveau; dir += Vector3(randf_range(-e, e), randf_range(-e, e), randf_range(-e, e)); j.tirs.tirer("balle", b, dir, 3.2 + Etat.niveau * 0.45, 1, null, self); FX.trait_(b, b + dir * 0.6, Color(1, 0.8, 0.45), 0.13, 0.05); Son.la("tir", b, -1); _raf += 1; _c = 0.12
	if _raf > 3: _raf = 0; _vise = 0; _c = randf_range(1.2, 2.6)
func retirer() -> void: vivant = false; Jeu.moi.cibles.erase(self); queue_free()
