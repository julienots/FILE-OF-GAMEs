extends Node
## Conduite hors du sol : debout sur la Terre comme sur un œuf (globe), ou libre dans l’espace (vol).
signal repue
signal terrassee
signal mord(p: Vector3)
var icone := "machoire"; var mot := "Engloutir"
var jeu: Node3D
var j: CharacterBody3D
var monde: Node3D                     # terre, espace ou vide
var hud: CanvasLayer
var vue: Camera3D
var mode := "vol"
var h := 40.0                         # sa hauteur
var vie := 1.0
var fige := false                     # le récit tient la caméra ou le corps
var but = null
var bord := 1500.0; var centre := Vector3.ZERO
var evite := []                       # [centre, rayon] : ce qu’elle contourne
var vitesse := 0.0
# globe
var u := Vector3.UP; var cap := Vector3.FORWARD; var f := Vector3.FORWARD
var _lac := 0.0; var _hv := 0.0; var _pas := 0.0; var _pique := 0.0; var _calme := 9.0; var _fini := false
# vol
var b := Basis.IDENTITY; var pos := Vector3.ZERO; var _vb := Basis.IDENTITY; var cote := 0.0      # la caméra passe sur le flanc
var _roul := 0.0; var _tang := 0.0
var _sol: Callable

func _ready() -> void:
	j.set_physics_process(false); j.set_process(false); _sol = j.corps.sol; j.corps.sol = Callable(); j.corps.rotation = Vector3.ZERO; j.corps.en_air = 0.0; j.pose_toi(); j.lache(); _hv = h; j.taille(h / .45 / j.corps.ech); j.corps.lourd = .55; j.corps.envergure = 1.7; vue.far = 9000.0; _lac = vue.lacet; vue.tangage = -.15
	if monde.has_signal("touche"): monde.touche.connect(_touchee)
	monde.bouche = bouche; if "cible" in monde: monde.cible = j
	hud.geante = true; hud.vie = 1.0; _vb = b; _pose(0.0); _cadre(1.0)
func _exit_tree() -> void:
	hud.geante = false; vue.tenu = false; vue.far = 1400.0
	if is_instance_valid(j): j.set_physics_process(true); j.set_process(true); j.corps.sol = _sol; j.global_basis = Basis.IDENTITY; j.corps.position = Vector3.ZERO; j.corps.envergure = 1.0; j.corps.plane = 0.0; j.corps.etat = "auto"; j.velocity = Vector3.ZERO
func bouche() -> Vector3: return j.global_transform * (Vector3(0, .37, -.22) * j.ech)
func grandit(x: float) -> void: h = x; Son.joue("grandit", null, -2.0)
func presse(n: String) -> void:
	if fige: return
	match n:
		"action": _croque()
		"gratte": if mode == "globe" and _pique <= 0.0: _pique = .9; j.corps.etat = "gratte"; Son.joue("coquille_terre", null, 0.0, .8); mord.emit(u); vue.secoue(.4)
		"cri": if _calme > -1.0: j.corps.crie(1.2); Son.joue("rugit_geant", null, 2.0); vue.secoue(.9)
func _croque() -> void:
	if _pique > 0.0: return
	if mode == "globe":
		_pique = .72; j.corps.etat = "picore"; Son.joue("grande_aile", null, -8.0, .7); await jeu.pause(.34)
		if is_inside_tree(): mord.emit((u + cap * .285 * j.ech / 100.0).normalized())
	else:
		_pique = .55; Son.joue("machoire_ouvre", null, -4.0, .7); var w := create_tween(); w.tween_property(j, "machoire", 1.0, .16).set_ease(Tween.EASE_OUT); w.tween_interval(.25); w.tween_property(j, "machoire", 0.0, .16); await jeu.pause(.16)
		if is_inside_tree(): mord.emit(bouche()); await jeu.pause(.38); if is_inside_tree(): Son.joue("machoire_claque", null, 0.0, .6); vue.secoue(.3)
func _touchee(x: float) -> void:
	_calme = 0.0; vie -= x * .9; hud.touche_coup(.35 + x * 2.0); vue.secoue(clampf(.3 + x * 3.0, 0, 1)); if Etat.reglages["vibre"]: Input.vibrate_handheld(50)
	if vie <= 0.0 and not _fini: vie = .001; _fini = true; terrassee.emit()
func releve() -> void: vie = 1.0; _fini = false
func _process(dt: float) -> void:
	_calme += dt; _pique -= dt; if _calme > 3.0: vie = minf(1.0, vie + dt * .12)
	hud.vie = vie; _hv = lerpf(_hv, h, 1.0 - exp(-1.6 * dt)); if absf(_hv / .45 - j.ech) > .01: j.taille(_hv / .45 / j.corps.ech)
	hud.but = but; var c: Vector2 = j.commande if not fige and not j.bloquee else Vector2.ZERO; if c.length() < .08: c = Vector2.ZERO
	var dl := wrapf(vue.lacet - _lac, -PI, PI); _lac = vue.lacet
	if mode == "globe": _globe(dt, c, dl)
	else: _vol(dt, c, dl)
	_pose(dt); if not vue.film: _cadre(dt)
func _globe(dt: float, c: Vector2, dl: float) -> void:
	f = f.rotated(u, dl); var r := f.cross(u).normalized(); var m := (r * c.x + f * c.y); var l := minf(1.0, c.length()); vitesse = move_toward(vitesse, l * (0.0 if _pique > 0.0 else 1.0), dt * 2.2)
	if l > 0.0 and _pique <= 0.0: cap = cap.slerp(m.normalized(), 1.0 - exp(-4.5 * dt)).normalized() if cap.dot(m.normalized()) > -.98 else cap.rotated(u, .1)
	var ax := u.cross(cap).normalized(); var q := Quaternion(ax, vitesse * .50 * dt); u = (q * u).normalized(); cap = q * cap; f = q * f; cap = (cap - u * cap.dot(u)).normalized(); f = (f - u * f.dot(u)).normalized()
	if vitesse > .1 and c.y > -.3 and f.dot(cap) > -.95: f = f.slerp(cap, 1.0 - exp(-1.0 * dt)).normalized()
	if _pique <= 0.0 and j.corps.etat in ["picore", "gratte"]: j.corps.etat = "auto"
	j.corps.vitesse = vitesse * 2.6 * j.ech; _pas += vitesse * dt; if _pas > .52: _pas = 0.0; Son.joue("pas_geant", null, -2.0, .8); vue.secoue(.22)
func _vol(dt: float, c: Vector2, dl: float) -> void:
	var boost: bool = j.saut and not fige; var veut := h * (1.5 if not boost else 3.4); if fige: veut = 0.0
	vitesse = lerpf(vitesse, veut, 1.0 - exp(-1.6 * dt)); var yaw := -c.x * 1.15 + dl / maxf(dt, .001) * .5; var pit := c.y * .85; _roul = lerpf(_roul, c.x, 1.0 - exp(-3.0 * dt)); _tang = lerpf(_tang, c.y, 1.0 - exp(-3.0 * dt))
	if but != null and not fige:      # le regard se pose sur la proie
		var d: Vector3 = (but - pos).normalized(); var l: Vector3 = b.inverse() * d
		if l.z < -.80: yaw += clampf(-l.x * 1.4, -.5, .5) * (1.0 - .8 * minf(1.0, c.length())); pit += clampf(l.y * 1.4, -.5, .5) * (1.0 - .8 * minf(1.0, c.length()))
	for e in evite: var o: Vector3 = pos - e[0]; var k: float = clampf((e[1] * 1.5 - o.length()) / (e[1] * .5), 0, 1); if k > 0.0: pos += o.normalized() * k * vitesse * dt * 1.2
	if pos.distance_to(centre) > bord: var l2: Vector3 = b.inverse() * (centre - pos).normalized(); yaw = -signf(l2.x) * 1.2 if l2.z > -.8 else yaw
	b = b * Basis(Vector3.UP, yaw * dt) * Basis(Vector3.RIGHT, pit * dt); var droit := Vector3.UP - b.z * b.z.y; if droit.length() > .25: b = b.slerp(Basis(droit.normalized().cross(b.z).normalized(), droit.normalized(), b.z).orthonormalized(), 1.0 - exp(-.9 * dt)).orthonormalized()
	pos += -b.z * vitesse * dt; j.corps.etat = "vol"; j.corps.en_air = 1.0; j.corps.vitesse = 3.0 * j.ech; j.corps.plane = lerpf(j.corps.plane, 0.0 if boost else 1.0, 1.0 - exp(-3.0 * dt)); j.corps.virage = _roul * 2.0; j.corps.pique = -_tang
func _pose(dt: float) -> void:
	j.corps.gueule = j.machoire
	if mode == "globe": var sol: float = monde.hauteur(u) if monde.has_method("hauteur") else 100.0; j.global_transform = Transform3D(Basis(cap.cross(u).normalized(), u, -cap), u * sol)
	else: j.global_transform = Transform3D(b, pos - b.y * .22 * j.ech)
	j.corps.anime(dt * .5)
func _cadre(dt: float) -> void:
	vue.tenu = true; vue._gros = maxf(1.0, _hv * .9); vue.near = clampf(_hv * .03, .1, 6.0); var z: float = 1.0 + .5 * j.machoire
	if mode == "globe": var t: float = -vue.tangage; var o := u * (100.0 + _hv * (.85 + 2.4 * sin(t) * z)) - f * _hv * 2.7 * cos(t) * z; var c := u * (100.0 + _hv * .62) + f * _hv * .7; vue.tenue = Transform3D(Basis.looking_at(c - o, u), o); vue.fov = lerpf(vue.fov, 60.0, 1.0 - exp(-3.0 * dt))
	else: _vb = _vb.slerp(b, 1.0 - exp(-3.2 * dt)).orthonormalized() if dt < 1.0 else b; var vb := _vb * Basis(Vector3.UP, cote); var c := pos + b.y * _hv * .25; var o := c + vb.z * _hv * 3.1 * z + vb.y * _hv * .85; vue.tenue = Transform3D(Basis.looking_at(c - vb.z * _hv * 2.0 * cos(cote) - o, vb.y), o); vue.fov = lerpf(vue.fov, 58.0 + 10.0 * clampf(vitesse / (h * 3.0), 0, 1), 1.0 - exp(-3.0 * dt))
