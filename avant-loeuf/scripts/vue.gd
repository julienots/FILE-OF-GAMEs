extends Camera3D
## Caméra : suit la poule à hauteur de poule, ou joue un plan de film.
var jeu: Node3D
var lacet := 0.0
var tangage := -.20
var recul := 1.25
var hauteur := .36
var film := false
var _d := 1.25
var _c := Vector3.ZERO
var _tr := 0.0
var _libre := 0.0
var _tw: Tween
var _pf: Transform3D
var regarde: Node3D                   # en film : suit cette cible du regard
var decal := Vector3.ZERO
var _r := FastNoiseLite.new()
var champ := 60.0
var _gros := 1.0                      # la secousse grandit avec elle
var _vol := 0.0
var _haut := 0.0; var _sonde := 0.0      # géante : elle prend de la hauteur quand un immeuble bouche la vue
var tenu := false; var tenue := Transform3D.IDENTITY     # la conduite astrale impose le cadre
var solide := 6.0                     # au-delà de cette échelle, seul le sol arrête la caméra

func _ready() -> void: process_priority = 40; near = .02; far = 1400.0; fov = champ; _r.frequency = 1.7
func tourne(d: Vector2) -> void: lacet -= d.x * .0052 * Etat.reglages["sensibilite"]; tangage = clampf(tangage - d.y * .0040 * Etat.reglages["sensibilite"], -.95, .42); _libre = 2.2
func secoue(f: float) -> void: _tr = maxf(_tr, f)
func derriere(c: float) -> void: lacet = c; tangage = -.20; _libre = 0.0

## Plan de film : de a vers b en t secondes, en regardant cible (point ou noeud).
func plan(a: Vector3, b: Vector3, cible, t: float, f := 42.0, dec := Vector3.ZERO) -> void:
	film = true; tenu = false; _efface(0.0)
	# Plan serré sur la poule : si un mur s'interpose, le plan tourne autour d'elle jusqu'à la voir.
	if cible is Node3D and cible == jeu.joueuse and cible.ech < 1.5 and a.distance_to(cible.global_position) < 2.8:
		var o: Vector3 = cible.global_position; var vu := o + (dec if dec != Vector3.ZERO else Vector3.UP * .25)
		for i in 12:
			var r := Basis(Vector3.UP, (i + 1) / 2 * (1 if i % 2 else -1) * PI / 6.0); var a2 := o + r * (a - o); var b2 := o + r * (b - o)
			if jeu.libre(vu, a2 + (a2 - vu).normalized() * .15) and jeu.libre(vu, b2 + (b2 - vu).normalized() * .15): a = a2; b = b2; break
	if _tw: _tw.kill()
	regarde = cible if cible is Node3D else null; decal = dec; global_position = a; fov = f
	var p: Vector3 = (cible.global_position if cible is Node3D else cible) + dec
	if a.distance_to(p) > .01: look_at(p, Vector3.UP if absf((p - a).normalized().y) < .99 else Vector3.FORWARD)
	_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT); _tw.tween_property(self, "global_position", b, t)
	if regarde == null: _pf.origin = p
	else: _pf.origin = Vector3.INF
## La poule s'efface quand la caméra la touche ; jamais pendant un plan de film.
func _efface(v: float) -> void:
	var j = jeu.joueuse
	if j and j.corps: for i in 2: j.corps.mats[i].set_shader_parameter("efface", v)
func rend(t := .0) -> void:
	if _tw: _tw.kill()
	film = false; tenu = false; _c = jeu.joueuse.global_position; _d = 0.0 if t > 0 else recul * jeu.joueuse.ech

var _bouche := 0.0
## De combien relever la caméra pour revoir la poule : le premier angle dégagé, tête et dos.
func _bouchee(E: float) -> float:
	var e := get_world_3d().direct_space_state
	for k in 6:
		var a := k * .19; var d := Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, maxf(tangage - a, -1.25)) * Vector3(0, .06, 1).normalized(); var ok := true
		for h: float in [.18, .42]: if e.intersect_ray(PhysicsRayQueryParameters3D.create(_c + Vector3.UP * (h - .36) * E + d * recul * E * 1.02, _c + Vector3.UP * (h - .36) * E + d * .16 * E, 1)): ok = false; break
		if ok: return a
	return .95
func _process(dt: float) -> void:
	_tr = maxf(0.0, _tr - dt * 1.6); var tm := Time.get_ticks_msec() * .001
	h_offset = _r.get_noise_1d(tm * 14.0) * _tr * .06 * _gros; v_offset = _r.get_noise_1d(tm * 14.0 + 90.0) * _tr * .06 * _gros
	if tenu: global_transform = tenue; return
	if film:
		var p: Vector3 = regarde.global_position + decal if regarde and is_instance_valid(regarde) else _pf.origin
		if p.is_finite() and global_position.distance_to(p) > .01: var t := global_transform.looking_at(p, Vector3.UP if absf((p - global_position).normalized().y) < .99 else Vector3.FORWARD); global_basis = global_basis.slerp(t.basis, 1.0 - exp(-9.0 * dt)).orthonormalized()
		return
	var j = jeu.joueuse; if j == null or j.corps == null: return
	var E: float = maxf(j.ech, .36); _libre -= dt; near = clampf(.02 * E, .02, 1.5); _gros = maxf(1.0, E * .8); _vol = lerpf(_vol, 1.0 if j.en_vol else 0.0, 1.0 - exp(-2.2 * dt))
	var v := Vector2(j.velocity.x, j.velocity.z).length()
	if _libre < 0.0 and (v > .2 * minf(j.ech, 4.0) or j.en_vol) and j.commande.y > -.3:
		lacet = lerp_angle(lacet, j.cap, 1.0 - exp(-1.5 * dt * clampf(v / (2.0 * minf(j.ech, 4.0)), .3, 1.0))); tangage = lerpf(tangage, lerpf(-.20, -.26 + clampf(j.velocity.y / j.vmax_vol(), -.5, .5) * .5, _vol), 1.0 - exp(-.8 * dt))
	fov = lerpf(fov, champ + 9.0 * clampf(v / (3.0 * maxf(1.0, pow(j.geante(), .62))), 0, 1) + j.machoire * 8.0, 1.0 - exp(-4.0 * dt))
	var c: Vector3 = j.global_position + Vector3.UP * hauteur * E * (1.0 + j.machoire * .3)
	if E < solide:      # sous un plancher, la caméra baisse la tête
		var toit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(j.global_position + Vector3.UP * .12 * E, c + Vector3.UP * .14 * E, 1)); if toit: c.y = maxf(j.global_position.y + .10 * E, toit.position.y - .14 * E)
	_c = Vector3(lerpf(_c.x, c.x, 1.0 - exp(-18.0 * dt)), lerpf(_c.y, c.y, 1.0 - exp(-8.0 * dt)), lerpf(_c.z, c.z, 1.0 - exp(-18.0 * dt)))
	if _c.distance_to(c) > 2.0 * maxf(1.0, E): _c = c
	if E > solide:
		_sonde -= dt
		if _sonde < 0.0: _sonde = .12; _bouche = _bouchee(E)
		_haut = lerpf(_haut, _bouche, 1.0 - exp(-(2.6 if _bouche > _haut else .8) * dt))
	else: _haut = 0.0
	var b := Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, maxf(tangage - _haut, -1.25)); var dir := b * Vector3(0, .06, 1).normalized(); var veut: float = recul * E * (1.0 + .45 * j.machoire + .75 * _vol)
	var e := get_world_3d().direct_space_state; var L: float = veut
	if E > solide:      # géante : la caméra ne se cogne plus aux maisons, seulement au sol
		var y: float = jeu.haut(_c.x + dir.x * veut, _c.z + dir.z * veut) + .10 * E; if _c.y + dir.y * veut < y: dir = (dir * veut + Vector3.UP * (y - _c.y - dir.y * veut)).normalized()
	else:
		for o in [Vector3.ZERO, b.x * .06, b.x * -.06, Vector3.UP * .05]:
			var r := e.intersect_ray(PhysicsRayQueryParameters3D.create(_c, _c + dir * (veut + .08) + o * E, 1))
			if r: L = minf(L, _c.distance_to(r.position) - .07)
	L = maxf(L, .16 * E); _d = L if L < _d else lerpf(_d, L, 1.0 - exp(-3.5 * dt))
	global_transform = Transform3D(b, _c + dir * _d)
	_efface(clampf(1.0 - (_d / E - .22) / .22, 0.0, .85))
