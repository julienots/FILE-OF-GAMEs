class_name Structure extends Node3D
## Relais, mirador, portail : ce qui tient debout, et qu'on fait tomber.
signal detruit(s: Structure)
var genre := "mirador"
var pv := 200.0
var pvm := 200.0
var vivant := true
var hostile := true
var rayon := 2.6
var haut := 9.0
var velocity := Vector3.ZERO
var _o: Node3D
var _m: ShaderMaterial
var _corps: StaticBody3D
var _t := -1.0
var _axe := Vector3.RIGHT
var _d := 0.0
static func creer(g: String, pos: Vector3, rot := 0.0, pv_ := 200.0) -> Structure: var s := Structure.new(); s.genre = g; s.position = pos; s.rotation.y = rot; s.pv = pv_; s.pvm = pv_; return s
func _ready() -> void:
	if genre == "portail":
		_o = Node3D.new(); add_child(_o); _m = Objets.mat(Color(0.3, 0.3, 0.32)).duplicate()
		for x in range(-7, 8): _barre(Vector3(x * 0.95, 2.2, 0), Vector3(0.10, 4.4, 0.10))
		for y in [0.4, 2.2, 4.2]: _barre(Vector3(0, y, 0), Vector3(14.6, 0.16, 0.14))
		for x in [-7.4, 7.4]: _barre(Vector3(x, 2.7, 0), Vector3(0.5, 5.6, 0.5))
		_barre(Vector3(-3.6, 2.2, 0), Vector3(8.2, 0.12, 0.12), 0.55); _barre(Vector3(3.6, 2.2, 0), Vector3(8.2, 0.12, 0.12), -0.55); rayon = 4.5; haut = 2.4; _corps = Jeu.moi.monde.bloc(global_position + Vector3.UP * 3, Vector3(15, 7, 1.0), rotation.y); _corps.collision_layer = 1
	else:
		var n := Objets.noeud(genre, Color.WHITE, 1600 if genre == "relais" else 500); _m = n.material_override.duplicate(); n.material_override = _m; _o = n; add_child(n)
		if genre == "relais": rayon = 5.0; haut = 13.0; _corps = Jeu.moi.monde.bloc(global_position + Vector3.UP * 18, Vector3(4.5, 38, 4.5), rotation.y)
		else: _corps = Jeu.moi.monde.bloc(global_position + Vector3.UP * 5, Vector3(3, 11, 3), rotation.y)
	_corps.set_meta("struct", self); Jeu.moi.cibles.append(self)
func _barre(p: Vector3, s: Vector3, rz := 0.0) -> void: var o := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; o.mesh = b; o.position = p; o.rotation.z = rz; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.09, 0.09, 0.10); m.metallic = 0.7; m.roughness = 0.5; o.material_override = m; _o.add_child(o)
func centre() -> Vector3: return global_position + Vector3.UP * haut
func nom_() -> String: return {"relais": "Relais", "mirador": "Mirador", "portail": "Portail"}[genre]
func blesser(deg: float, dir: Vector3, src := "") -> void:
	if not vivant or (genre == "relais" and not Jeu.moi.libre): return
	pv -= deg * (0.5 if src == "eclat" else 1.0) * (0.0 if genre == "portail" and src == "eclat" else 1.0); _d = 1.0; Jeu.moi.bruit(); if pv <= 0: tomber(dir)
func tomber(dir := Vector3.FORWARD) -> void:
	vivant = false; hostile = false; Jeu.moi.cibles.erase(self); _corps.queue_free(); _t = 0.0; var d := Vector3(dir.x, 0, dir.z).normalized(); if d.length() < 0.1: d = Vector3.FORWARD
	_axe = global_basis.inverse() * Vector3.UP.cross(d).normalized(); FX.explosion(global_position + Vector3.UP * 1.5, 8 if genre == "relais" else 5); Son.la("broyer", centre(), 7, 0.7); Etat.vibrer(120); detruit.emit(self)
	if genre != "relais": Etat.gagner(25)
func _process(dt: float) -> void:
	if _d > 0 and _m: _d = maxf(0, _d - dt * 3); _m.set_shader_parameter("emprise", _d * 1.5)
	if _t >= 0:
		_t += dt; var T := 2.6 if genre == "relais" else (1.4 if genre == "mirador" else 0.7); var k := minf(1, _t / T); _o.basis = Basis(_axe, k * k * 1.52)
		if k >= 1 and _t - dt < T: FX.gerbe("poussiere", global_position, 3); var bout := _o.global_transform * Vector3(0, haut * 1.8, 0); FX.gerbe("poussiere", bout, 3.4); FX.gerbe("etincelles", bout, 2.4); FX.gerbe("debris", bout, 2); FX.secouer(0.8, bout); Son.la("lourd", bout, 9, 0.6)
		if _t > T + 6: _o.position.y -= dt * 1.6
		if _t > T + 12: queue_free()
