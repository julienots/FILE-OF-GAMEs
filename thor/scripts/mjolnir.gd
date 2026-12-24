class_name Mjolnir extends Node3D
## Le marteau : en main, lancé, planté, rappelé. Il frappe à l'aller et au retour.
enum {MAIN, VOLE, PLANTE, RETOUR}
var th: Thor; var etat := MAIN; var v := Vector3.ZERO; var t := 0.0; var mod: Perso; var mi: Node3D; var touches := {}; var _tr := Vector3.ZERO; var _rot := 0.0; var guide: Node3D = null; var _s := 0.0; var charge := 0.0; var mats: Array[ShaderMaterial] = []; var _portee := 60.0; var _dep := Vector3.ZERO; var _arc := 0.0; var fant: Array[Dictionary] = []
func preparer(h: Thor) -> void:
	th = h; top_level = true; mi = Perso.scene("mjolnir").instantiate(); add_child(mi)
	for m in mi.find_children("*", "MeshInstance3D", true, false):
		var s := ShaderMaterial.new(); s.shader = load("res://shaders/perso.gdshader"); for q in ["col", "nor", "orm", "mas"]: var f := "res://modeles/persos/mjolnir_%s.webp" % q; if ResourceLoader.exists(f): s.set_shader_parameter(q, load(f))
		s.set_shader_parameter("bruit", Monde.i.bruit); s.set_shader_parameter("ech", 0.5); m.material_override = s; m.extra_cull_margin = 1.0; mats.append(s)
func param(k: String, x: Variant) -> void: for s in mats: s.set_shader_parameter(k, x)
func en_main() -> bool: return etat == MAIN
func lancer(p: Vector3, d: Vector3, cible: Node3D, vit := 62.0) -> void:
	etat = VOLE; global_position = p; _dep = p; v = d.normalized() * vit; guide = cible; t = 0.0; touches.clear(); Son.jouer("marteau_lancer", p); Son.boucle("mj", "marteau_vol", self); Etat.vib(35, 0.5)
func rappeler() -> void:
	if etat == MAIN or etat == RETOUR: return
	if etat == PLANTE: Fx.i.gerbe("gravats", global_position, Vector3.UP, 0.8); Fx.i.gerbe("poussiere", global_position, Vector3.UP, 0.7)
	etat = RETOUR; t = 0.0; touches.clear(); guide = null; Son.boucle("mj", "marteau_retour", self); var a := th.main_d() - global_position; _arc = clampf(a.length() * 0.18, 0.5, 9.0) * (1.0 if randf() > 0.5 else -1.0); v = a.normalized() * 14.0
func saisir_() -> void:
	etat = MAIN; Son.arreter("mj"); Son.jouer("marteau_attrape", th.main_d()); Fx.i.lumiere(th.main_d(), th.couleur(), 6.0, 9.0, 0.25); Fx.i.gerbe("foudre", th.main_d(), Vector3.UP, 0.6, {"col": th.couleur()}); Fx.i.secouer(0.22); Etat.vib(45, 0.9); th.attrape()
func suivre(dt: float) -> void:
	t += dt; param("runes", 0.35 + th.lueur * 2.2 + (2.0 if etat != MAIN else 0.0)); param("rune", Fx.v3(th.couleur()))
	if etat == MAIN: global_transform = th.prise(); return
	if etat == PLANTE: return
	var p := global_position
	if etat == VOLE:
		if guide and is_instance_valid(guide) and not guide.get("mort"): var w: Vector3 = (guide.centre() - p).normalized(); v = v.slerp(w * v.length(), 1.0 - exp(-dt * (3.0 + 9.0 * Etat.r.visee))) if v.normalized().dot(w) > 0.1 else v
		v.y -= 2.5 * dt; var n := p + v * dt; _frapper(p, n, 1.0); _rot += dt * 26.0; global_transform = Transform3D(Basis.looking_at(v.normalized() if v.length() > 0.01 else Vector3.FORWARD, Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT) * Basis(Vector3.RIGHT, -_rot), n); _trainee(p, n)
		var q := PhysicsRayQueryParameters3D.create(p, n, 2); var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty(): _choc(h.position, h.normal, Monde.i.decor.objet(h.rid)); return
		if Monde.i.plein(n): _choc(n, Monde.i.normale(n), -1); return
		if t > 1.35 or p.distance_to(_dep) > 85.0: rappeler()
	elif etat == RETOUR:
		var b := th.main_d(); var a := b - p; var l := a.length(); var vit := minf(20.0 + t * 95.0, 130.0) + th.velocity.length(); var cote := a.normalized().cross(Vector3.UP).normalized() * _arc * clampf(l / 30.0, 0.0, 1.0); var w := (b + cote - p).normalized(); var n := p + w * minf(vit * dt, l); _frapper(p, n, 1.3 + Etat.bonus("retour") + 0.12 * Etat.s.marteau.retour); _rot -= dt * 30.0; global_transform = Transform3D(Basis.looking_at(w, Vector3.UP) * Basis(Vector3.RIGHT, -_rot), n); _trainee(p, n); Monde.i.decor.frapper(n, 0.8, 2.0, w)
		if l < 1.0 + vit * dt * 0.5: saisir_()
func _trainee(a: Vector3, b: Vector3) -> void:
	_s += a.distance_to(b); if _s > 2.4: _s = 0.0; Fx.i.eclair(a - (b - a) * 1.6, b, th.couleur(), 0.10, 0.20, 1, 0.8)
func _frapper(a: Vector3, b: Vector3, f: float) -> void:
	for e in Jeu.i.ennemis:
		if e.mort or touches.has(e): continue
		if e.proche_seg(a, b) < 0.75: touches[e] = 1; var c := b; Son.jouer("marteau_coup", c); e.degats((17.0 + 2.2 * Etat.s.marteau.poids + charge * 14.0) * th.force() * f, a, {"type": "marteau", "recul": (b - a).normalized() * 7.0, "leve": 2.0, "etourdi": 0.35, "foudre": 0.35, "p": c}); th.touche_ok(4.0); Fx.i.lumiere(c, th.couleur(), 4.0, 8.0, 0.2); if e.grand and etat == VOLE: rappeler(); return
func _choc(p: Vector3, n: Vector3, k: int) -> void:
	Son.arreter("mj"); Son.jouer("marteau_pierre", p, 2.0); Fx.i.gerbe("etincelles", p, n, 1.2); Fx.i.gerbe("gravats", p, n, 0.8); Fx.i.lumiere(p, th.couleur(), 6.0, 12.0, 0.3); Fx.i.secouer(0.3, p); var de := Monde.i.decor
	if k >= 0 and de.metal(k): th.conduire(p, 10.0)
	de.frapper(p, 1.6, 4.0 + charge * 4.0, v); if k < 0 and n.y > 0.5: Monde.i.cratere(p, 1.5 + charge, 0.35 + charge * 0.4, th.couleur()); etat = PLANTE; global_transform = Transform3D(Basis.from_euler(Vector3(PI + randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))), p + n * 0.42); t = 0.0; return
	etat = VOLE; t = 9.0; rappeler()
