extends Node
## cout [qualité] : temps de calcul de chaque module de la ville, appelé et chronométré à la main (sans rendu), la poule marchant dans chaque quartier.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var q := int(a[1]) if a.size() > 1 else 2; seed(5)
	var ciel = load("res://monde/ciel.gd").new(); add_child(ciel)
	if ciel.has_method("regle"): ciel.regle(23.0)
	var p := Node3D.new(); add_child(p); var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 60; cam.far = 2000
	var v = load("res://ville/ville.gd").new(); v.cible = p; v.niveau_q = q; add_child(v)
	while not v.pret: await get_tree().process_frame
	var mods: Array = [v]; for k in [v.ombres, v.bati, v.effets, v.semis, v.foule, v.trafic, v.armee]: if k: mods.append(k)
	for m in mods: m.set_process(false)
	for e: Array in [["arrivee", 1.2, 0], ["place", 2.5, 1], ["faubourgs", 8.0, 2], ["boulevard", 14.0, 2], ["boulevard", 45.0, 3], ["jardin", 60.0, 3]]:
		v.taille = e[1]; p.position = v.lieu(e[0]); v.alerte(e[2]); var tot := {}; var pire := {}; var somme := 0.0; var ps := 0.0; var cap := 0.0; var N := 240
		for k in N + 30:
			cap += .008; var av := Vector3(-sin(cap), 0, -cos(cap)); p.position += av * v.taille * .012; p.rotation.y = cap; cam.position = p.position - av * v.taille * 2.2 + Vector3.UP * v.taille * 1.3; cam.look_at(p.position + Vector3.UP * v.taille * .6)
			if k % 40 == 20: v.ecrase(p.position, v.taille, v.taille); v.mange(p.position + av * v.taille, v.taille, v.taille, func(): return p.position)
			var s := 0.0
			for m in mods:
				var t := Time.get_ticks_usec(); m._process(1.0 / 30.0); var d := (Time.get_ticks_usec() - t) / 1000.0
				if k >= 30: s += d; tot[m.name] = tot.get(m.name, 0.0) + d; pire[m.name] = maxf(pire.get(m.name, 0.0), d)
			somme += s; ps = maxf(ps, s); await get_tree().process_frame
		var l := ""
		for m in tot: l += " %s %.2f/%.1f" % [m, tot[m] / N, pire[m]]
		print("%-10s %4.1f m  total %.2f ms (pire %.1f) |%s | %d gens" % [e[0], e[1], somme / N, ps, l, v.foule.vivants])
	# Pas de physique d'une capsule de géante, sur le sol fin puis sur le grossier ; et l'écart de hauteur au moment de la bascule
	for m in mods: m.set_process(false)
	for t: float in [3.9, 14.0, 45.0]:
		for gros in 2:
			v.taille = 5.0 if gros else 3.0; v._choisit_sol(); var c := CharacterBody3D.new(); var f := CollisionShape3D.new(); var ca := CapsuleShape3D.new(); ca.radius = .125 * t; ca.height = t * .8; f.shape = ca; f.position.y = t * .4; c.add_child(f); add_child(c); c.position = v.lieu("boulevard") + Vector3.UP * .3; await get_tree().physics_frame; await get_tree().physics_frame
			var tot := 0; var pire := 0; var ec := 0.0
			for k in 240:
				if k % 20 == 0: await get_tree().physics_frame
				c.velocity = Vector3(sin(k * .02) * t * .6, c.velocity.y - .5, cos(k * .02) * t * .6); var a0 := Time.get_ticks_usec(); c.move_and_slide(); var d := Time.get_ticks_usec() - a0; tot += d; pire = maxi(pire, d)
				if k > 30 and c.is_on_floor(): ec = maxf(ec, absf(c.position.y - v.hauteur(c.position.x, c.position.z)))
			print("pas de physique à %.1f m, sol %s : %.3f ms (pire %.2f), au sol %s, écart au sol %.2f m" % [t, "grossier" if gros else "fin", tot / 240000.0, pire / 1000.0, c.is_on_floor(), ec]); c.queue_free()
	get_tree().quit()
