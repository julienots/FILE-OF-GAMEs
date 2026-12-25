extends Node
## Planche des tirs ou supers : vue_super sortie heros1,heros2 tir|super t1,t2,t3,t4
func _ready() -> void:
	Sauve.jetable = true
	var a := OS.get_cmdline_user_args()
	var ts := Array(a[3].split(",")).map(func(x): return float(x))
	for id in a[1].split(","):
		var r := Menus.regle_rapide(id, "floraison", OS.get_environment("ARENE") if OS.has_environment("ARENE") else "lagon")
		var p := Partie.new()
		add_child(p)
		p.demarrer(r)
		p._go(); p.hud.visible = false
		var c := p.c
		var j := c.joueur
		j.pos = c.libre(Vector2(-7, 0.5))
		if OS.has_environment("MUR"): # se placer juste à gauche d'un vrai mur
			for q in 4000:
				var o := Vector2(randf_range(-0.4, 0.4) * c.arene.taille.x, randf_range(-0.4, 0.4) * c.arene.taille.y)
				if c.arene.mur(o) > 0.7 and c.arene.mur(o) < 0.9 and c.arene.eau(o) > 0.7 and c.arene.mur(o + Vector2(1.6, -0.16)) < -0.4 and c.arene.mur(o + Vector2(5.5, -0.55)) > 0.8:
					j.pos = o
					break
		var k := 0
		for x in c.acteurs:
			if x != j: x.pos = c.libre(j.pos + Vector2(3.2 + k * 0.9, k * 0.9 - 2.0)) if x.equipe == 1 else c.arbre2(0); x.ia = null; k += 1
			x.invuln = 0.0
		p.set_process(false)
		c.set_process(false)
		c.fx.libre_cam = true
		for i in 12:
			c.fx.cible_cam = j.pos + Vector2(1.6, 0); c.fx.recul_cam = 9.0
			c.avancer(1.0 / 30.0)
			for x in c.acteurs: x.montre(1.0 / 30.0)
			c.fx.suit(1.0 / 30.0)
			await get_tree().process_frame
		j.charge = 1.0
		if a[2] == "ko": j.dernier = c.ennemis(0)[0]; c.blesse(j, 99999.0, c.ennemis(0)[0])
		elif a[2] in ["tir", "suite"]: c.attaque(j, Vector2(1, -0.1), 3.5)
		else: c.lance_super(j, Vector2(1, -0.1), 4.0)
		var t := 0.0
		var n := 0
		while n < ts.size():
			if a[2] == "suite" and int(t / 0.5) != int((t - 1.0 / 30.0) / 0.5): j.munitions = 3.0; c.attaque(j, Vector2(1, -0.1), 3.5)
			c.avancer(1.0 / 30.0)
			for x in c.acteurs: x.montre(1.0 / 30.0)
			c.fx.cible_cam = c.fx.cible_cam.lerp(j.pos + Vector2(1.6, 0), 0.1)
			c.fx.suit(1.0 / 30.0)
			t += 1.0 / 30.0
			await get_tree().process_frame
			if t >= ts[n]:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s_%s_%d.jpg" % [a[0], id, n], 0.9)
				n += 1
		p.queue_free()
		await get_tree().process_frame
	get_tree().quit()
