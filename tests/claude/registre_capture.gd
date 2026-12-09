extends SceneTree
## Le Registre (Claude) : captures de la console (rendu réel, pas en --headless).
## CAPTURE_DIR=/tmp/c xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 960x540 -s tests/claude/registre_capture.gd
const Console = preload("res://registre/console.gd")
var dir := ""

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("registre_capture: rendu indisponible en --headless, captures ignorées")
		quit(0)
		return
	run.call_deferred()

func shot(name: String, frames := 10) -> void:
	for i in frames:
		await process_frame
	var img := root.get_texture().get_image()
	if img == null or img.is_empty():
		print("capture %s: aucune image" % name)
		return
	img.save_png(dir.path_join("registre_" + name + ".png"))
	print("capture registre_%s %s" % [name, img.get_size()])

func run() -> void:
	dir = OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var sizes := [Vector2i(960, 540), Vector2i(844, 390), Vector2i(640, 360)]
	for sz in sizes:
		root.size = sz
		root.content_scale_size = Vector2i(960, 540)
		var c = Console.new()
		root.add_child(c)
		await shot("console_%dx%d" % [sz.x, sz.y])
		if sz == sizes[0]:
			c._show("tables")
			await shot("tables")
			c._show("epreuves")
			await shot("epreuves_avant")
			if OS.get_environment("REGISTRE_CAPTURE_TRIALS") != "":
				await c._run_trials()
				await shot("epreuves_apres")
			c.editor.text = "SELECT nom FROM personne;"
			c._run_sql(c.editor.text)
			c._show("console")
			await shot("erreur")
		c.queue_free()
		await process_frame
	quit()
