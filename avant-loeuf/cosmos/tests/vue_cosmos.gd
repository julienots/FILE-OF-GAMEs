extends Node3D
## vue_cosmos <planche> <sortie.png> [cle=val] : planche de 4 vues avec la vraie poule monstre à l'échelle. Planches : terre, casse, jaune, jaune2, missiles, astres, astres2, avale, soleil, soleil2, gueule, galaxies, galaxies2, fin, oeuf, ou une vue isolée « x=n » en plein écran.
const Corps := preload("res://scripts/poule_corps.gd")
var cam := Camera3D.new(); var poule: Node3D; var sc: Node3D; var im: Image; var n := 0; var opt := {}; var seule := -1; var sortie := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); sortie = a[2]
	for x in a: if "=" in x: opt[x.get_slice("=", 0)] = float(x.get_slice("=", 1))
	seule = int(opt.get("x", -1)); get_window().size = Vector2i(1280, 720); get_viewport().msaa_3d = Viewport.MSAA_4X if opt.has("aa") else Viewport.MSAA_2X
	cam.fov = 60; cam.near = .5; cam.far = 6000; add_child(cam); cam.current = true; im = Image.create(1280, 720, false, Image.FORMAT_RGB8)
	await call("_" + a[1]); im.save_png(sortie); print("rendu : ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, " Mo vidéo"); get_tree().quit()
func monstre(h := 30.0) -> Node3D:
	poule = Corps.new(); poule.robe = "monstre"; poule.propre = true; poule.etat = "vol"; add_child(poule); poule.scale = Vector3.ONE * h / .42; return poule
func charge(q: String) -> void:
	sc = load("res://cosmos/%s.gd" % q).new(); add_child(sc); while not sc.pret: await get_tree().process_frame
	monstre(); sc.cible = poule; sc.eclaire(poule); sc.bouche = func(): return poule.tete_monde() + poule.global_basis.z.normalized() * -4.0
func place(p: Vector3, vers: Vector3, haut := Vector3.UP) -> void: poule.global_transform = Transform3D(Basis.looking_at(vers, haut).scaled(Vector3.ONE * 30.0 / .42), p)
func voit(o: Vector3, c: Vector3, haut := Vector3.UP, fov := 60.0) -> void: cam.fov = fov; cam.look_at_from_position(o, c, haut)
func avance(t: float, pas := .1) -> void:
	# On fait vivre la scène sans la dessiner
	RenderingServer.render_loop_enabled = false; Engine.time_scale = 1.0; var k := int(ceil(t / pas)); for i in k: sc._process(pas)
	RenderingServer.render_loop_enabled = true
func vue() -> bool: return seule < 0 or seule == n
func prend() -> void:
	if vue():
		var t0 := Time.get_ticks_msec(); for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var g := get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(1280, 720)
		print("vue %d : %d triangles, %d appels, %d ms" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Time.get_ticks_msec() - t0])
		if seule >= 0: im = g
		else: g.resize(640, 360, Image.INTERPOLATE_LANCZOS); im.blit_rect(g, Rect2i(0, 0, 640, 360), Vector2i(n % 2 * 640, n / 2 * 360)); im.save_png(sortie)
	n += 1
# --- Planches
func debout(d: Vector3, vers: Vector3) -> void: d = d.normalized(); place(d * 100.0, (vers - d * vers.dot(d)).normalized(), d); poule.etat = "auto"
func _terre() -> void:
	await charge("terre"); var d := Vector3(.35, .55, .75); debout(d, Vector3(1, 0, -.4)); await avance(.5)
	voit(Vector3(130, 110, 230), Vector3(0, 10, 0)); await prend()
	d = d.normalized(); voit(d * 134 - Vector3(1, 0, -.4) * 80, d * 116 + Vector3(1, 0, -.4) * 20, d); await prend()
	voit(Vector3(-190, 60, -120), Vector3(0, 0, 0)); await prend()
	voit(Vector3(-165, 40, 20) * .93, Vector3(20, 30, 60), Vector3(0, 1, 0), 50); await prend()
func _casse() -> void:
	await charge("terre"); var f: Vector3 = sc.faible(); debout(f + sc._tangente(f) * .34, -sc._tangente(f)); var c := f * 100.0; await avance(1.0)
	voit(f * 190 + sc._tangente(f).cross(f) * 60, c, sc._tangente(f)); await prend()
	sc.coup(f, .5); await avance(1.6); voit(f * 165 + sc._tangente(f).cross(f) * 60, c, f); await prend()
	sc.coup(f, 1.0); await avance(1.2); await prend()
	for i in 6: sc.coup(sc.faible(), 1.0); await avance(1.0)
	await avance(2.0); voit(Vector3(120, 90, 230), Vector3.ZERO); await prend()
func _jaune() -> void:
	await charge("terre"); place(Vector3(0, 70, 190), Vector3(0, -.3, -1)); for i in 12: sc.coup(sc.faible(), 1.0); await avance(.6)
	for x in [[.22, 0.0], [.6, 0.0], [1.0, .25], [1.0, .8]]: sc.ouvre(x[0]); sc.boit(x[1]); await avance(.4); voit(Vector3(150, 90, 330), Vector3(20, 25, 40)); await prend()
func _jaune2() -> void:
	# Les cadrages du jeu : la poule haute de 40, en vol au-dessus du jaune
	await charge("terre"); for i in 12: sc.coup(sc.faible(), 1.0); await avance(.6)
	for x in [[.75, 0.0, Vector3(0, 118, 128)], [1.0, .12, Vector3(0, 118, 128)], [1.0, .5, Vector3(0, 100, 110)], [1.0, .93, Vector3(0, 78, 84)]]: place(x[2], Vector3(0, -.45, -1)); sc.ouvre(x[0]); sc.boit(x[1]); await avance(.4); voit(x[2] + Vector3(38, 36, 92), x[2] * .55, Vector3.UP); await prend()
func _missiles() -> void:
	await charge("terre"); var d := Vector3(.5, .5, .75); debout(d, Vector3(1, 0, -.4)); d = d.normalized(); sc.salve(7); await avance(1.4, .03); voit(d * 135 + Vector3(-90, 30, 40), d * 112, d); await prend(); await avance(1.2, .03); await prend(); await avance(1.4, .03); await prend(); voit(d * 170 + Vector3(-20, 90, 90), d * 100, d); await prend()
func cadre(i: int, d: Vector3, dist: float, c := Vector3(-.35, .25, 1.0)) -> void:
	# La poule en vol devant l'astre i, la caméra derrière elle
	var p: Vector3 = sc.astres[i].noeud.global_position; var r: float = sc.astres[i].rayon; d = d.normalized(); var o := p + d * (r + dist); place(o, -d); var b := Basis.looking_at(-d); voit(o + b * (c * 75.0), p.lerp(o, .55), Vector3.UP)
func _astres() -> void:
	await charge("espace"); await avance(.3); voit(Vector3(60, 60, 90), sc.astres[0].noeud.global_position); place(Vector3(20, 10, -10), sc.astres[0].noeud.global_position - Vector3(20, 10, -10)); await prend()
	for k in [[0, Vector3(-.9, .15, .5), 40.0], [1, Vector3(-.6, .2, .8), 45.0], [2, Vector3(-1, .1, .3), 60.0], [3, Vector3(-.9, .1, .35), 90.0], [4, Vector3(-.7, .45, .7), 150.0], [5, Vector3(-.7, .1, .1), 60.0], [6, Vector3(-.2, .1, -.9), 60.0], [7, Vector3(.6, .1, -.5), 50.0], [8, Vector3(.9, .1, .1), 45.0]]:
		if seule < 0 and n >= 4: break
		cadre(k[0], k[1], k[2]); await avance(.2); await prend()
func _astres2() -> void: seule = -1; await charge("espace"); await avance(.3); for k in [[4, Vector3(-.7, .45, .7), 150.0], [5, Vector3(-.7, .1, .1), 60.0], [6, Vector3(-.2, .1, -.9), 60.0], [7, Vector3(.6, .1, -.5), 50.0]]: cadre(k[0], k[1], k[2]); await avance(.2); await prend()
func _avale() -> void:
	await charge("espace")
	for k in [[0, .45], [3, .5], [4, .55], [1, .8]]: cadre(k[0], Vector3(-.8, .2, .6), 90.0, Vector3(-1.1, .35, .5)); sc.avale(k[0], k[1]); await avance(.2); await prend()
func _soleil() -> void:
	await charge("espace"); var p: Vector3 = sc.soleil.global_position; place(p + Vector3(60, 20, 470), Vector3(0, 0, -1)); voit(p + Vector3(20, 60, 590), p + Vector3(0, 10, 200)); await avance(.3); await prend()
	sc.eruption(); await avance(1.35, .05); await prend(); await avance(.75, .05); voit(p + Vector3(-120, 90, 600), p + Vector3(0, 10, 200)); await prend(); await avance(3.0); sc.avale_soleil(.5); await avance(.1); voit(p + Vector3(-260, 90, 560), p + Vector3(0, 10, 200)); await prend()
func _soleil2() -> void:
	await charge("espace"); var p: Vector3 = sc.soleil.global_position; var h := p + Vector3(0, 30, 470); poule.etat = "vol"
	for x in [.25, .5, .75, .93]: place(h, Vector3(0, 0, -1)); poule.scale = Vector3.ONE * 190.0 / .42; sc.avale_soleil(x); await avance(.2); voit(p + Vector3(-620, 200, 520), p + Vector3(0, 40, 200)); await prend()
func _galaxies() -> void:
	await charge("vide"); sc.qualite(int(opt.get("q", 2))); await avance(.3)
	place(Vector3(0, 0, 0), Vector3(-.1, 0, -1)); voit(Vector3(22, 26, 84), Vector3(20, 10, -330)); await prend()
	cadre2(0, Vector3(.35, .45, .8), 60.0); await prend(); cadre2(5, Vector3.ZERO, 70.0); await prend()
	cadre2(2, Vector3(.9, .5, .2), 40.0); sc.avale(2, .55); await avance(.1); await prend()
func _galaxies2() -> void:
	await charge("vide"); for k in [1, 3, 4, 6]: cadre2(k, Vector3.ZERO, 60.0); await avance(.1); await prend()
func cadre2(i: int, d: Vector3, dist: float) -> void:
	var g: Dictionary = sc.galaxies[i]; var p: Vector3 = g.depart; if d == Vector3.ZERO: d = -p.normalized()
	d = d.normalized(); var o: Vector3 = p + d * (float(g.rayon) * 1.1 + dist); place(o, -d); var b := Basis.looking_at(-d); voit(o + b * (Vector3(-.35, .25, 1.0) * 75.0), p.lerp(o, .55))
func _fin() -> void:
	await charge("vide"); sc.eteint(1.0); await avance(.3); place(Vector3(0, 12, -330), Vector3(0, 0, -1)); voit(Vector3(26, 30, -240), Vector3(0, 18, -420)); await prend()
	sc.derniere.visible = false; place(Vector3(0, 10, 60), Vector3(0, 0, -1)); for x in [.10, .45, 1.0]: sc.oeil(x); await avance(1.0); voit(Vector3(20, 34, 215), Vector3(0, 60, -600), Vector3.UP, 58.0); await prend()
func _oeuf() -> void:
	await charge("vide"); sc.eteint(1.0); sc.derniere.visible = false; poule.etat = "couve"; poule.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 34.0 / .42), Vector3(0, -2, 0)); await avance(.3)
	sc.naissance(.5); voit(Vector3(42, 19, -54), Vector3(0, 12, 0), Vector3.UP, 46.0); await avance(.1); await prend()
	poule.position = Vector3(0, 34, 30); for x in [[.72, Vector3(22, 10, -32)], [.88, Vector3(12, 6, -23)], [1.0, Vector3(9, 5, -20)]]: sc.naissance(x[0]); await avance(.1); voit(x[1], sc.oeuf.global_position, Vector3.UP, 40.0); await prend()
func _gueule() -> void:
	# Le Soleil dans la gueule, puis Neptune
	await charge("espace"); var p: Vector3 = sc.soleil.global_position; var h := p + Vector3(0, 30, 470); poule.gueule_ouvre = 1.2
	for x in [.45, .72, .96]: place(h, Vector3(0, 0, -1)); poule.scale = Vector3.ONE * 190.0 / .42; poule.gueule = 1.0; sc.avale_soleil(x); await avance(.2); var t: Vector3 = poule.tete_monde(); voit(t + Vector3(-150, 45, -130), t + Vector3(0, 5, 30)); await prend()
	sc.avale_soleil(0.0); poule.gueule = 0.0; await avance(.2); var q: Vector3 = sc.astres[6].noeud.global_position; var d := (p - q).normalized().rotated(Vector3.UP, .75); place(q + d * 120.0 + Vector3(0, 30, 0), -d); voit(q + d * 165.0, q); await prend()
