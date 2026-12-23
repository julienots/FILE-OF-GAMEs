extends Node3D
## Planche des personnages. Arguments après -- :
##   sortie=<png> ids=a,b hab=0,1,2 vue=jeu|tour|face|menu|gros anim=<nom> temps=0,0.1,... vit=<m/s> taille=LxH
var arg := {"sortie": "/tmp/persos.png", "ids": "braise", "hab": "0", "vue": "tour", "anim": "attente", "temps": "0.3", "vit": "0", "regard": "0"}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("7fa85a") if arg.vue == "jeu" else Color("6f8f8a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c4d2ea")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	sol.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("86ab5c") if arg.vue == "jeu" else Color("83a39a")
	sm.roughness = 1.0
	sol.material_override = sm
	add_child(sol)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-52, -38, 0)
	l.light_energy = 0.95
	l.light_color = Color("fff1d8")
	l.shadow_enabled = true
	l.directional_shadow_max_distance = 50
	add_child(l)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 32 if arg.vue == "jeu" else 24
	var ids: PackedStringArray = arg.ids.split(",")
	var habs: PackedStringArray = arg.hab.split(",")
	var temps: PackedStringArray = arg.temps.split(",")
	var corps: Array = []
	var pas := float(arg.get("pas", "2.2"))
	var x := 0.0
	var angles := {"tour": [0.0, 0.7, 1.57, 3.14159, -1.9], "face": [0.35], "jeu": [0.6], "menu": [0.35], "gros": [0.3]}[arg.vue] as Array
	if arg.has("angle"):
		angles = [float(arg.angle)]
	var n := 0
	for i in ids:
		for h in habs:
			for t in temps:
				for an in angles:
					var c := Corps.creer(i, int(h))
					add_child(c)
					c.position.x = x
					x += pas
					c.contour(Color("35A7FF"))
					corps.append([c, float(t), an])
					n += 1
	var larg := x - pas
	var haut := float(arg.get("haut", "1.7"))
	if arg.vue == "jeu":
		cam.rotation_degrees.x = -56
		cam.position = Vector3(larg / 2, 0.6, 0) + cam.basis.z * 18.8
	else:
		var asp: float = float(get_viewport().size.x) / get_viewport().size.y
		var d: float = maxf((larg + pas) / asp, haut * 1.35) / 2.0 / tan(deg_to_rad(12))
		cam.rotation_degrees.x = float(arg.get("plonge", "-14"))
		cam.position = Vector3(larg / 2, haut * 0.5, 0) + cam.basis.z * d
	for k in 3:
		await get_tree().process_frame
	# chaque corps est amené à son instant en pas fixes de 1/60
	for c in corps:
		(c[0] as Corps).orienter(c[2])
		if c[0]._arbre:
			c[0]._arbre.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			c[0]._arbre.set("parameters/marche/blend_amount", 0.0)
	var v := float(arg.vit)
	for c in corps:
		var co: Corps = c[0]
		if co._arbre == null:
			continue
		if arg.anim != "attente" and arg.anim != "course":
			co.jouer(arg.anim)
			co._scene = co._scene_but
			co._arbre.set("parameters/scene/blend_amount", co._scene)
		if v != 0.0 or arg.anim == "course":
			co._arbre.set("parameters/marche/blend_amount", 1.0)
			co._arbre.set("parameters/pas/scale", 1.0 if arg.anim == "course" else v / co.vitesse_course)
		var tt: float = c[1]
		co._arbre.advance(0.0)
		while tt > 0.0:
			co._arbre.advance(minf(tt, 1.0 / 60))
			tt -= 1.0 / 60
	for k in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(arg.sortie)
	print("ok ", arg.sortie, " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
