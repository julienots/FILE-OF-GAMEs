class_name Civil extends Node3D
## Passant : marche sur le trottoir, s'arrête, regarde ; court quand ça tourne mal.
var p: Perso
var dir := Vector2(1, 0)
var ancre := Vector3.INF     # x, z, rayon : promenade bornée (village, place)
var peur := 0.0
var _v := 0.0
var _t := 0.0
var _arr := 0.0
static func creer(pos: Vector3, d: Vector2) -> Civil: var c := Civil.new(); c.position = pos; c.dir = d; return c
func _ready() -> void: p = Perso.creer("civil_" + ["a", "b", "c", "d"][randi() % 4]); p.proche = 14.0; add_child(p); p.scale = Vector3.ONE * randf_range(0.95, 1.04); rotation.y = atan2(-dir.x, -dir.y); _t = randf_range(5, 14)
func _physics_process(dt: float) -> void:
	var j := Jeu.moi; var g := global_position; var ec := g - j.joueur.global_position; var d := Vector2(ec.x, ec.z).length()
	if d > 130: queue_free(); j.civils.erase(self); return
	if peur <= 0 and ((d < 45 and j.alerte > 0) or (d < 14 and ((j.joueur.vol and j.joueur.global_position.y - g.y < 12) or not j.joueur.tenus.is_empty()))): peur = 12.0; if randf() < 0.3: Son.crier("c3" if j.joueur.vol else ["c1", "c2", "c4", "c5", "c7", "c8"][randi() % 6])
	peur -= dt; _t -= dt; var vm := 1.3
	if peur > 0:
		vm = 4.6; var u := Vector2(ec.x, ec.z).normalized(); if absf(dir.dot(u)) > 0.1 and dir.dot(u) < 0: dir = -dir
	elif _t < 0: _t = randf_range(6, 16); if _arr <= 0: _arr = randf_range(1, 4)
	if _arr > 0 and peur <= 0: _arr -= dt; vm = 0
	var haut := j.joueur.vol and peur <= 0 and d < 75 and j.joueur.global_position.y - g.y > 12 # il passe dans le ciel : on s'arrête, on lève la tête
	if haut: vm = 0.0
	_v = move_toward(_v, vm, dt * 6); g.x += dir.x * _v * dt; g.z += dir.y * _v * dt
	if ancre != Vector3.INF:
		var e := Vector2(g.x - ancre.x, g.z - ancre.y); if e.length() > ancre.z and e.dot(dir) > 0 and peur <= 0: dir = -dir
	elif Vector2(g.x, g.z).length() > 350: dir = -dir; g.x += dir.x * 3; g.z += dir.y * 3
	g.y = j.monde.h(g.x, g.z); global_position = g; rotation.y = lerp_angle(rotation.y, atan2(ec.x, ec.z) if haut else atan2(-dir.x, -dir.y), 1 - exp(-(3.0 if haut else 7.0) * dt)); p.vit = _v; p.regard = j.joueur.centre() if (d < 16 or haut) and _v < 2 else Vector3.INF
