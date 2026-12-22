extends SceneTree
## Captures de la végétation (forêt de jour, crépuscule, nuit, contre-jour, près, loin) et mesures de rendu par vue.
## CAPTURE_DIR=/chemin xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 960x540 -s tests/visual/flora_capture.gd
## VUES=jour,nuit limite aux vues nommées ; PLANCHES=1 ajoute les planches du catalogue ; QUALITE=0..3 (défaut 3).
const GAME = preload("res://hunt/hunt.gd")
const Flora = preload("res://kit/flora/flora.gd")
const DAY := 180.0
const DUSK := 6.0
const NIGHT := 60.0
## nom : [heure, position, cible]
const VIEWS := {
	"jour_foret": [DAY, Vector3(-66, 1.7, -58), Vector3(-96, 2.5, -72)],
	"jour_sentier": [DAY, Vector3(1.5, 1.9, 74), Vector3(-1, 3.0, 110)],
	"jour_2m": [DAY, Vector3(-61, 1.6, 30), Vector3(-66, 1.2, 34)],
	"jour_60m": [DAY, Vector3(0, 6.0, -62), Vector3(60, 4.0, -110)],
	"prairie": [DAY, Vector3(-20, 1.8, -140), Vector3(-60, 2.0, -190)],
	"bois_profond": [DAY, Vector3(30, 1.8, 150), Vector3(60, 2.5, 190)],
	"crepuscule": [DUSK, Vector3(-66, 1.7, -58), Vector3(-96, 2.5, -72)],
	"contre_jour": [DUSK, Vector3(-70, 1.7, 40), Vector3(-90, 5.0, 40)],
	"nuit_foret": [NIGHT, Vector3(-66, 1.7, -58), Vector3(-96, 2.5, -72)],
	"nuit_sentier": [NIGHT, Vector3(1.5, 1.9, 74), Vector3(-1, 3.0, 110)],
	"nuit_repaire": [NIGHT, Vector3(-22, 1.9, 22), Vector3(-38, 1.5, 36)],
	"haut": [DAY, Vector3(90, 22, 90), Vector3(120, 0, 130)],
}

var dir := ""
var cam: Camera3D

func _initialize() -> void:
	run.call_deferred()

func save(name: String) -> void:
	var img := root.get_texture().get_image()
	if img == null or img.is_empty():
		print("capture %s: aucune image" % name)
		return
	img.save_png(dir.path_join(name + ".png"))

func run() -> void:
	dir = OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	if OS.get_environment("PLANCHES") != "":
		await sheets()
		quit(0)
		return
	var only := OS.get_environment("VUES").split(",", false)
	var g = GAME.new()
	root.add_child(g)
	g.lore.seen = true
	g.ui.dispatch("play")
	g.ui.visible = false
	for c in g.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	g.dread.set_process(false)
	for c in g.dread.find_children("*", "CanvasItem", true, false):
		c.visible = false
	g.air.set_quality(OS.get_environment("QUALITE").to_int() if OS.get_environment("QUALITE") != "" else 3)
	cam = Camera3D.new()
	cam.far = 135.0
	cam.fov = 65.0
	root.add_child(cam)
	g.player.set_physics_process(false)
	g.player.set_process(false)
	var far_off := Vector3(0, .2, 0)
	for v in VIEWS:
		if only.size() and not only.has(v):
			continue
		var d: Array = VIEWS[v]
		g.air.clock = d[0]
		g.air._illuminate()
		var dirv: Vector3 = (d[2] - d[1]).normalized()
		g.player.position = Vector3(d[1].x, .2, d[1].z)
		g.player.visible = false
		cam.look_at_from_position(d[1], d[2])
		cam.make_current()
		for i in 12:
			await process_frame
		g.air.clock = d[0]
		var t := Time.get_ticks_usec()
		for i in 4:
			await process_frame
		var ms := (Time.get_ticks_usec() - t) / 4000.0
		print("vue %-14s triangles %7d appels %4d objets %4d trame %.0f ms" % [v,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), ms])
		save(v)
	print("mémoire textures %.1f Mo, tampons %.1f Mo" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	g.ready_to_save = false
	quit(0)

func sheets() -> void:
	## Planches : arbres de près, à mi-distance, puis sous-bois, en lumière neutre.
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(.42, .45, .5)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(.8, .85, .95)
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-.8, .7, 0)
	sun.light_energy = 3.0
	root.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	var trees := Flora.trees().keys()
	var low := Flora.under().keys().filter(func(k): return Flora.has(k))
	for page: Array in [["arbres_pres", trees, "_near", 5, 1.25], ["arbres_moyens", trees, "_mid", 5, 1.25], ["sousbois", low, "", 8, 1.5]]:
		var stage := Node3D.new()
		root.add_child(stage)
		var cols: int = page[3]
		var step: float = page[4]
		var rows := ceili(float(page[1].size()) / cols)
		for i in page[1].size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = Flora.mesh(page[1][i] + page[2])
			mm.instance_count = 1
			var box := mm.mesh.get_aabb()
			var f := 1.0 if page[2] != "" else 1.1 / maxf(maxf(box.size.x, box.size.z), box.size.y)
			var at := Vector3((i % cols + .5) * step, (rows - 1 - floori(float(i) / cols)) * step * (.95 if page[2] != "" else .75), 0)
			mm.buffer = Flora.pack(at - Vector3(0, box.position.y * f, 0), Basis(Vector3.UP, .5).scaled(Vector3.ONE * f), Color(.5, .1, 0, 0))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			var m := (mm.mesh.surface_get_material(0) as ShaderMaterial).duplicate()
			m.set_shader_parameter("range", Vector4(-2, -1, 1e6, 2e6))
			if mm.mesh.get_surface_count() == 1:
				mmi.material_override = m
			stage.add_child(mmi)
			var l := Label3D.new()
			l.text = page[1][i]
			l.font_size = 32
			l.pixel_size = .0025
			l.position = at + Vector3(0, -.06, 1)
			stage.add_child(l)
		cam.size = cols * step / 16.0 * 9.0
		var h: float = rows * step * (.95 if page[2] != "" else .75)
		cam.size = maxf(cam.size, h + .1)
		cam.position = Vector3(cols * step * .5, h * .5 + (0.0 if page[2] != "" else 1.5) - .05, 8)
		cam.look_at(Vector3(cols * step * .5, h * .5 - .05, 0))
		cam.make_current()
		for i in 6:
			await process_frame
		save(page[0])
		stage.free()
