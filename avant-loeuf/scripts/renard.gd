extends Acteur
## Le renard du jeu : modèle animé (renard_corps) + déplacement + comportement libre dans les champs.
const Corps = preload("res://scripts/renard_corps.gd")
var corps: Node3D
var dirige := true
var proie: Node3D                     # collègue dans la gueule
var maison := Vector3.ZERO
var avale := false
var _t := 0.0

func _ready() -> void:
	corps = Corps.new(); add_child(corps); _corps(.17, .44); tour = 6.0; corps.sol = func(x, z): return jeu.hauteur_sol(Vector3(x, global_position.y + .3, z), .7); maison = global_position
	corps.pose_patte.connect(func(_i, p): if _v > .4 and plat(jeu.joueuse.global_position) < 14.0: Son.joue("pas_renard", p, -12.0 + minf(_v, 5.0)))

func prend(c: Node3D) -> void:
	proie = c; c.libre = false; c.stop(); c.corps.etat = "porte"; c.corps.en_air = 1.0; corps.etat = "porte"; Son.joue("panique", global_position, 2.0)
	jeu.fx.plumes(global_position + Vector3.UP * .4, jeu.couleur(c.robe)); jeu.fx.plumes(global_position + Vector3.UP * .3, jeu.couleur(c.robe), .8)
func lache() -> void:
	if proie == null: return
	var c = proie; proie = null; var p := global_position - global_basis.z * .5; p.y = jeu.hauteur_sol(p); c.descend(p, cap); c.corps.en_air = 0.0

func _process(dt: float) -> void:
	corps.vitesse = _v; corps.virage = wrapf(cap - rotation.y, -PI, PI); corps.luisance = 1.0 if jeu.nuit() > .4 else 0.0; _t -= dt
	if proie and is_instance_valid(proie) and corps.prise:
		var t: Transform3D = corps.prise.global_transform; proie.global_transform = Transform3D(Basis(Vector3.UP, cap + PI * .5), t.origin + Vector3(0, -.24, 0)); proie.corps.regard = null
	if dirige or avale: return
	var j: Node3D = jeu.joueuse; var d := plat(j.global_position)
	corps.regard = j.tete() if d < 16.0 else Vector3.INF
	if d < 9.0 * (1.0 if j._v() > 1.0 else .62):
		if but == null or allure < 3.0: if _t < 0.0: _t = 2.5; Son.joue("renard_gemit" if randf() < .6 else "renard_cri", global_position, -2.0)
		corps.etat = "auto"; var f := (global_position - j.global_position); f.y = 0; f = f.normalized().rotated(Vector3.UP, sin(Time.get_ticks_msec() * .0007 + maison.x) * .8); var p := global_position + f * 6.0
		if p.distance_to(maison) > 45.0: p = global_position + (maison - global_position).normalized().rotated(Vector3.UP, .9) * 6.0
		va(p, 2.55 if d > 3.0 else 2.75, .6)
	elif but == null and _t < 0.0:
		_t = randf_range(2, 6); corps.etat = ["auto", "guet", "auto"].pick_random()
		if randf() < .7: corps.etat = "auto"; va(maison + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12)), [.7, 1.7].pick_random(), .5)
