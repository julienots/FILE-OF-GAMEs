extends Acteur
## Une collègue du poulailler : routines, ordre du bec, panique, sommeil. Le récit peut la prendre en main (dirigee).
const Corps = preload("res://scripts/poule_corps.gd")
var nom := ""
var robe := "blanche"
var modele := "poule"
var rang := 3
var corps: Node3D
var dirigee := false                  # le récit commande : aucune initiative
var suit: Node3D                      # suit quelqu'un
var ecart := 0.6
var peur := 0.0                       # panique restante, secondes
var ech := 1.0
var _t := 0.0
var _voix := 3.0
var zone := Rect2(-11.5, 3.2, 23, 6.2)

func _ready() -> void:
	corps = Corps.new(); corps.modele = modele; corps.robe = robe; add_child(corps); ech = corps.ech; _corps(.12 * ech, .38 * ech); _t = randf() * 3.0; _voix = randf_range(2, 9); corps.sol = func(x, z): return jeu.hauteur_sol(Vector3(x, global_position.y + .25 * ech, z), .5 * ech + .1)
	tour = 7.0

func fait(e: String) -> void: stop(); corps.etat = e
func panique(de: Vector3, t := 4.0) -> void:
	if dirigee or not libre: return
	if peur <= 0.0: Son.joue("panique", global_position, -3.0, randf_range(.95, 1.12)); corps.crie(.6); if is_on_floor(): vy = 2.0
	peur = t; _fuit(de)
func _fuit(de: Vector3) -> void:
	var d := global_position - de; d.y = 0; d = d.normalized().rotated(Vector3.UP, randf_range(-.8, .8)); var p := global_position + d * randf_range(2, 4.5)
	p.x = clampf(p.x, -12.0, 12.0); p.z = clampf(p.z, 3.0, 9.0) if p.z > 0 else clampf(p.z, -9.0, -3.2); corps.etat = "auto"; va(p, 2.6, .3)

func _process(dt: float) -> void:
	corps.vitesse = _v; corps.en_air = 0.0 if is_on_floor() or not libre or _v < .05 and vy <= 0 else 1.0; corps.bat = 1.0 if peur > 0.0 and (corps.en_air > 0.0 or fmod(_t, 1.3) < .35) else 0.0
	_t -= dt; _voix -= dt
	if not libre: return
	if _voix < 0.0 and jeu.heure > 6.0 and jeu.heure < 21.0:
		_voix = randf_range(4, 14)
		if modele == "poussin": Son.joue("pepie", global_position, -10.0)
		elif peur <= 0.0: Son.joue("gloussement", global_position, -9.0, .92 + .16 * fmod(rang * .37, 1.0)); corps.crie(.3)
	if peur > 0.0:
		peur -= dt
		if but == null and _t < 0.0: _t = randf_range(.2, .8); _fuit(jeu.menace())
		return
	if dirigee: return
	if suit != null:
		var c: Vector3 = suit.global_position + Vector3(sin(rang * 2.1), 0, cos(rang * 2.1)) * ecart; var d := plat(c)
		if d > ecart * .9 and _t < 0.0: _t = .25; corps.etat = "auto"; va(c, clampf(d * 1.1, .25, 1.1) if modele == "poussin" else clampf(d * .8, .35, 2.4), .12)
		elif but == null and _t < 0.0: _t = randf_range(.8, 2.5); corps.etat = ["picore", "auto", "auto"].pick_random()
		return
	# La peur de ce que tu es devenue
	var j: Node3D = jeu.joueuse
	if jeu.crainte > .3 and j.age != "poussin" and plat(j.global_position) < .9 + jeu.crainte and but == null: corps.etat = "auto"; _fuit(j.global_position); allure = .9; return
	corps.regard = j.tete() if jeu.crainte > .2 and plat(j.global_position) < 4.0 else null
	if _t < 0.0 and but == null:
		var h := randf()
		if h < .34: corps.etat = "picore"; _t = randf_range(1.8, 5.0)
		elif h < .46: corps.etat = "gratte"; _t = 1.7 * randi_range(1, 2)
		elif h < .54: corps.etat = "toilette"; _t = randf_range(3, 7)
		elif h < .58: corps.etat = "poussiere"; _t = randf_range(5, 9)
		elif h < .70: corps.etat = "auto"; _t = randf_range(1, 3)
		elif h < .74: corps.etat = "alerte"; _t = randf_range(1, 2.4)
		else:
			corps.etat = "auto"; _t = .5; var p := Vector3(zone.position.x + randf() * zone.size.x, 0, zone.position.y + randf() * zone.size.y)
			if global_position.distance_to(p) > 5.0: p = global_position.lerp(p, 4.0 / global_position.distance_to(p))
			if zone.has_point(Vector2(p.x, p.z)): va(p, .45, .15)

## Perchée (ou sur le sol du poulailler) pour la nuit.
func perche(p: Vector3, c: float) -> void: place(p, c); libre = false; suit = null; corps.etat = "dort"; corps.sol = Callable()
func descend(p: Vector3, c := 0.0) -> void:
	place(p, c); libre = true; corps.etat = "auto"; peur = 0.0; corps.sol = func(x, z): return jeu.hauteur_sol(Vector3(x, global_position.y + .25 * ech, z), .5 * ech + .1)
func tete_m() -> Vector3: return corps.tete_monde()
