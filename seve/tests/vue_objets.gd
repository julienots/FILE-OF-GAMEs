extends Node3D
## Planche des objets. Arguments après -- :
##   sortie=<png> noms=a,b vue=tour|gros|jeu|plein anim=<nom> temps=0,0.1,... angle=<rad> pas=<m> haut=<m> plonge=<deg> roule=<rad>
##   vue=betes noms=lapin,oiseau custom=cycle,allure,pose,regard;... : bêtes en gros plan
##   vue=arene id=clairiere suit=lapin : film d'une bête (tranquille, puis quelqu'un arrive), une planche d'images
##   vue=arene id=clairiere temps=4,8 centre=x,z gens=6 [objets=1] [gros=1] : faune dans une vraie arène, coût mesuré
var arg := {"sortie": "/tmp/objets.png", "noms": "escargot", "vue": "tour", "anim": "attente", "temps": "0.3"}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a: arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	seed(int(arg.get("graine", "3")))
	if arg.vue == "arene":
		_arene()
		return
	var jeu: bool = arg.vue == "jeu"
	var plein: bool = arg.vue == "plein"
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("20304a") if plein else (Color("7fa85a") if jeu else Color("6f8f8a"))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c4d2ea")
	e.ambient_light_energy = 0.42
	env.environment = e
	add_child(env)
	var sol := MeshInstance3D.new()
	sol.mesh = PlaneMesh.new()
	sol.mesh.size = Vector2(80, 80)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("2a3d5c") if plein else (Color("86ab5c") if jeu else Color("83a39a"))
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
	var pas := float(arg.get("pas", "2.2"))
	var haut := float(arg.get("haut", "1.9"))
	var angles: Array = {"tour": [0.0, 0.7, 1.57, 3.14159, -1.9], "gros": [0.5], "jeu": [0.6], "plein": [0.0], "betes": [0.0]}[arg.vue]
	if arg.has("angle"):
		angles = []
		for x in String(arg.angle).split(","): angles.append(float(x))
	var liste := []
	var x := 0.0
	if arg.vue == "betes":
		x = _betes(pas)
		arg.noms = ""
	for n in String(arg.noms).split(",", false):
		for t in String(arg.temps).split(","):
			for an in angles:
				var o := Objet.creer(n)
				add_child(o)
				o.position = Vector3(x, 0.4 if n == "noix" else 0.0, 0)
				o.rotation.y = an
				if arg.has("roule"): o.rotate_x(float(arg.roule) * liste.size())
				if arg.has("vers"): o.regarder(o.position + Vector3(float(String(arg.vers).split(",")[0]), 1.0, float(String(arg.vers).split(",")[1])))
				x += pas
				liste.append([o, float(t)])
	var larg := x - pas
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 32 if jeu else 24
	if jeu:
		cam.rotation_degrees.x = -56
		cam.position = Vector3(larg / 2, 0.6, 0) + cam.basis.z * 18.8
	else:
		var asp: float = float(get_viewport().size.x) / get_viewport().size.y
		var d: float = maxf((larg + pas) / asp, haut * 1.35) / 2.0 / tan(deg_to_rad(12))
		cam.rotation_degrees.x = float(arg.get("plonge", "-14"))
		cam.position = Vector3(larg / 2, haut * 0.5, 0) + cam.basis.z * d
	await get_tree().process_frame
	for c in liste: avancer(c[0], arg.anim, c[1])
	for k in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(arg.sortie)
	print("ok ", arg.sortie, " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

## Amène un objet à un instant exact, en pas fixes de 1/60, puis le fige.
func avancer(o: Objet, a: String, t: float) -> void:
	o._t = 0.0
	o.jouer(a)
	if o._lecteur:
		o._lecteur.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		o._lecteur.play(a, 0.0)
		o._lecteur.advance(0.0)
	while t > 0.0:
		var p := minf(t, 1.0 / 60)
		if o._lecteur: o._lecteur.advance(p)
		o._process(p)
		t -= p
	o._process(0.0)
	o.set_process(false)

func _betes(pas: float) -> float:
	var f := Faune.new()
	add_child(f)
	var s: Node = (load("res://objets/faune.glb") as PackedScene).instantiate()
	var x := 0.0
	for n in String(arg.noms).split(","):
		var cs := String(arg.get("custom", "0,0,0,0")).split(";")
		var mat := ShaderMaterial.new()
		mat.shader = load("res://objets/faune.gdshader")
		mat.set_shader_parameter("espece", Faune.NUMEROS[n])
		var mm := f._semer(s.get_node(n).mesh, mat, cs.size())
		for i in cs.size():
			var c := cs[i].split(",")
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(arg.get("angle", "0.6"))), Vector3(x, float(arg.get("y", "0")), 0)))
			mm.set_instance_custom_data(i, Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
			mm.set_instance_color(i, Color(Faune.PEUPLES[{"crabe": "lagon", "lezard": "ruines", "poisson": "clairiere"}.get(n, "clairiere")][n][1][0]))
			x += pas
	s.free()
	return x

func _arene() -> void:
	var a := Arene.creer(arg.get("id", "clairiere"))
	add_child(a)
	var f := Faune.creer(arg.get("faune", arg.get("id", "clairiere")), a)
	add_child(f)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 32.0 / (3.0 if arg.has("gros") else 1.0)
	cam.rotation_degrees.x = -56
	var c := String(arg.get("centre", "0,0")).split(",")
	cam.position = Vector3(float(c[0]), 0.6, float(c[1])) + cam.basis.z * 18.8
	var gens := PackedVector3Array()
	var corps := []
	for i in int(arg.get("gens", "0")):
		gens.append(Vector3(randf_range(-15, 15), 0, randf_range(-8, 8)))
		var h := Corps.creer("braise", 0)
		add_child(h)
		corps.append(h)
	if arg.has("objets"):
		var x := float(c[0]) - 9.0
		for n in ["ressort", "terrier", "noix", "fruit_vitesse", "fruit_force", "fruit_bouclier", "couronne", "escargot"]:
			var o := Objet.creer(n)
			add_child(o)
			o.position = Vector3(x, 0.4 if n == "noix" else 0.0, float(c[1]))
			o.rotation.y = 0.9 if n == "escargot" else 0.0
			x += 2.3
	if arg.has("suit"):
		await _suivre(f, cam, arg.suit)
		return
	var t := 0.0
	var couts := []
	var ts := String(arg.temps).split(",")
	var k := 0
	await get_tree().process_frame
	while k < ts.size():
		while t < float(ts[k]):
			t += 1.0 / 60
			for i in gens.size():
				gens[i] = Vector3(sin(t * 0.33 + i * 1.9) * 15.0, 0, cos(t * 0.47 + i * 2.6) * 8.0)
			if fmod(t, 0.8) < 1.0 / 60 and gens.size() > 0: f.bruit(gens[randi() % gens.size()], 1.0)
			var d := Time.get_ticks_usec()
			f.bouge(1.0 / 60, gens)
			couts.append(Time.get_ticks_usec() - d)
		for i in corps.size(): corps[i].position = gens[i]
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(arg.sortie.replace(".png", "_%s.png" % ts[k]))
		k += 1
	if couts.size() > 0:
		couts.sort()
		var s := 0
		for v in couts: s += v
		var tris := 0
		for m in f.get_children(): tris += m.multimesh.mesh.get_faces().size() / 3 * m.multimesh.instance_count
		print("ok faune ", arg.get("faune", arg.get("id", "")), " : moyenne ", s / couts.size(), " us, mediane ", couts[couts.size() / 2], " us, 95e ", couts[int(couts.size() * 0.95)], " us, max ", couts[-1], " us, triangles ", tris, ", appels ", f.get_child_count())
	get_tree().quit()

func _suivre(f: Faune, cam: Camera3D, espece: String) -> void:
	var b: Faune.Bete
	for g in f._groupes:
		if g.nom == espece: b = g.betes[int(arg.get("numero", "0"))]
	cam.fov = float(arg.get("champ", "7"))
	var film := Image.create(320 * 6, 240 * 4, false, Image.FORMAT_RGB8)
	var gens := PackedVector3Array([Vector3(99, 0, 99)])
	await get_tree().process_frame
	for i in 24:
		if i == 12: gens[0] = b.p + Vector3(sin(b.cap + 0.8), 0, cos(b.cap + 0.8)) * 2.0
		for k in int(arg.get("saut", "18")) if i < 12 else 7: f.bouge(1.0 / 60, gens)
		cam.position = Vector3(b.p.x, minf(b.p.y, 3.0) + 0.2, b.p.z) + cam.basis.z * 18.8
		for k in 2: await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(320, 240)
		film.blit_rect(im, Rect2i(0, 0, 320, 240), Vector2i(i % 6 * 320, i / 6 * 240))
	film.save_png(arg.sortie)
	print("ok ", arg.sortie)
	get_tree().quit()
