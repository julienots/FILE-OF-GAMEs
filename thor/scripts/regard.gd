class_name Regard extends Node3D
## CELUI QUI REGARDE. Il ne se jette pas : il observe, il copie, il se trompe d'un détail. Puis il s'approche.
var j: Jeu; var n: Perso; var _t := 40.0; var actif := ""; var _v := 0.0; var _d := 0.0; var geste := ""; var sil: Perso; var msil: ShaderMaterial; var _k := 0; var _vu := 0.0
func preparer(x: Jeu) -> void: j = x; _t = randf_range(35.0, 60.0)
func _creer() -> void:
	if n: return
	n = Perso.new(); add_child(n); n.charger("regard", j.monde.bruit); n.param("yeux", Vector3(1.0, 0.8, 0.85)); n.param("oeil", 0.0); n.param("noirceur", 0.6); n.visible = false; n.jouer("observe" if n.a("observe") else "idle", 0.0)
## Immense, derrière l'horizon, le temps d'un éclair.
func silhouette(p: Vector3, e: float, duree: float) -> void:
	if sil == null:
		sil = Perso.new(); add_child(sil); sil.charger("regard", j.monde.bruit); msil = ShaderMaterial.new(); msil.shader = load("res://shaders/silhouette.gdshader"); if ResourceLoader.exists("res://modeles/persos/regard_mas.webp"): msil.set_shader_parameter("mas", load("res://modeles/persos/regard_mas.webp"))
		for m in sil.mailles.values(): m.material_override = msil; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 2000.0
	sil.jouer("observe" if sil.a("observe") else "idle", 0.0); sil.ap.advance(randf()); sil.visible = true; sil.global_position = p; sil.scale = Vector3.ONE * e; var c := j.cam.global_position - p; sil.rotation = Vector3(0, atan2(c.x, c.z), 0); msil.set_shader_parameter("a", 1.0); msil.set_shader_parameter("yeux", 0.6 if Etat.s.chap > 2 else 0.0)
	var w := create_tween(); w.tween_interval(duree * 0.55); w.tween_method(func(x): msil.set_shader_parameter("a", x), 1.0, 0.0, duree * 0.45); w.tween_callback(func(): sil.visible = false)
func voir_loin() -> void: # un sommet de trop
	var c := j.cam.global_position; var d := j.cam.av().rotated(Vector3.UP, randf_range(-0.35, 0.35)); var p := c + d * 1250.0; p.y = -30.0 if j.monde.nom == "monde" else c.y - 190.0; j.monde.eclairer(d + Vector3.UP * 0.3, Vector3(0.75, 0.85, 1.0), 2.4); silhouette(p, 42.0, 0.42); Son.tonnerre(c + d * 800.0, 1.4); Etat.s.vus += 1
func _process(dt: float) -> void:
	if j == null or j.titre or not j.pret: return
	if n and n.visible: n.avancer(dt); _suivre(dt)
	if j.film.actif or j.boss or Etat.s.etape in ["reveil", "marteau", "fin", "libre"] or j.thor.etat == Thor.MORT: return
	if geste != "": _d -= dt; if _d < 0.0: _copier()
	if actif == "" and j._combat < 0.0: _t -= dt; if _t < 0.0: _t = randf_range(55.0, 120.0) / (0.7 + Etat.s.chap * 0.12); _venir()
func copie(g: String) -> void: if geste == "" and Etat.s.chap >= 2 and randf() < 0.3: geste = g; _d = randf_range(4.0, 7.5) # il refait ce qu'il a vu faire
func _copier() -> void:
	geste = ""; var c := j.cam.global_position; var a := j.cam.lac + randf_range(-0.7, 0.7); var p := j.thor.sol_sous(c + Vector3(sin(a), 0, cos(a)) * randf_range(90.0, 150.0)); if p.y < -900.0: return
	Fx.i.eclair(p + Vector3.UP * 170.0, p, Color(1.0, 0.25, 0.35), 1.0, 0.5, 4); j.monde.eclairer(p - c + Vector3.UP * 60.0, Vector3(0.9, 0.25, 0.35), 0.7); Son.tonnerre(p, 0.9); _poser(p, 1.0)
func _venir() -> void:
	var k := _k % 5; _k += 1; match k:
		0: voir_loin()
		1: _paraitre(randf_range(45.0, 70.0))
		2: Son.jouer("marteau_retour", j.thor.global_position - j.cam.av() * 9.0, -4.0); get_tree().create_timer(1.1).timeout.connect(func(): if j.thor: Son.jouer("marteau_attrape", j.thor.global_position - j.cam.av() * 7.0, -5.0, 0.86)) # le bruit du marteau, alors qu'il est en main
		3: Son.jouer("regard_present", j.thor.global_position - j.cam.av() * 5.0, 2.0); if Etat.s.chap >= 2: j.replique("r01", 400.0)
		4: _paraitre(randf_range(22.0, 32.0))
func _paraitre(l: float) -> void:
	for k in 8:
		var a := j.cam.lac + randf_range(-1.0, 1.0); var p := j.thor.sol_sous(j.thor.global_position + Vector3(sin(a), 0, cos(a)) * l); if p.y > -900.0 and absf(p.y - j.thor.global_position.y) < 18.0 and p.y > j.monde.eau - 1.0: _poser(p, 1.0); return
func _poser(p: Vector3, e: float) -> void: _creer(); n.visible = true; n.global_position = p; n.scale = Vector3.ONE * e; actif = "la"; _v = 0.0; _vu = 0.0; n.param("dissout", 0.0); n.param("oeil", 0.35); Son.jouer("regard_respire", p, -4.0)
func _suivre(dt: float) -> void: # il part dès qu'on le regarde vraiment, ou qu'on approche
	_v += dt; var c := j.cam.global_position; var q := n.global_position + Vector3.UP * 5.0 - c; n.rotation.y = lerp_angle(n.rotation.y, atan2(-q.x, -q.z), dt * 1.5); if q.normalized().dot(-j.cam.global_basis.z) > 0.955: _vu += dt
	if _vu > 0.0: n.param("oeil", 0.35 + _vu * 1.4)
	if _vu > 1.1 or q.length() < 14.0 or _v > 16.0 or j.boss: n.param("dcol", Vector3(0.5, 0.05, 0.1)); _pa += dt * 1.8; n.param("dissout", _pa); if _pa > 1.0: _pa = 0.0; n.visible = false; actif = ""; if _vu > 1.0: Etat.s.vus += 1; j.exploit_vu()
var _pa := 0.0
