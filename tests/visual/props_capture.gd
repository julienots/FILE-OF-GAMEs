extends SceneTree
## Planche de tous les objets de kit/props (façade vers la caméra), éclairage de studio.
## CAPTURE_DIR=/chemin xvfb-run … godot --rendering-driver opengl3 --resolution 1600x900 -s tests/visual/props_capture.gd
const Props = preload("res://kit/props/props.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var dir := OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(.32, .34, .37)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(.75, .8, .9)
	we.environment.ambient_light_energy = 0.7
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-.8, .7, 0)
	sun.light_energy = 1.6
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.0
	root.add_child(cam)
	cam.position = Vector3(7.5, 8, 20)
	cam.look_at(Vector3(7.5, 4.2, 0))
	var list := Props.names()
	var per := 28
	for page in ceili(float(list.size()) / per):
		var stage := Node3D.new()
		root.add_child(stage)
		for i in per:
			var k := page * per + i
			if k >= list.size():
				break
			var n: String = list[k]
			var s: Vector3 = Props.size(n)
			var f := 1.5 / maxf(maxf(s.x, s.y), s.z * .9)
			var at := Vector3((i % 7) * 2.35 + .4, 7.0 - floori(i / 7.0) * 2.2, 0)
			Props.place(stage, n, Transform3D(Basis(Vector3.UP, -.45).scaled(Vector3.ONE * f), at))
			var l := Label3D.new()
			l.text = "%s %.2f m" % [n, s.y]
			l.font_size = 40
			l.pixel_size = .005
			l.position = at + Vector3(0, -.18, 1)
			stage.add_child(l)
		for c in stage.get_children():
			if c is MultiMeshInstance3D:
				c.visibility_range_end = 0.0
		for i in 6:
			await process_frame
		root.get_texture().get_image().save_png(dir.path_join("objets_%d.png" % page))
		stage.free()
	quit(0)
