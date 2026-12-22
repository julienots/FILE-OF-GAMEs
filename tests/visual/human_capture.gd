extends SceneTree
## Planche des habitants : une colonne par (corps, pose). Usage :
## xvfb-run godot --path . --rendering-driver opengl3 -s tests/visual/human_capture.gd -- SORTIE.png mode [corps:pose ...]
## mode : jour ou nuit, suivi de « visage », « loin » ou « dos » au besoin (jour-visage).
const HUMAN = preload("res://kit/human/human.gd")
var out := ""
var mode := "jour"
var list: Array = []
var people: Array = []
var frame := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	mode = a[1] if a.size() > 1 else "jour"
	list = a.slice(2) if a.size() > 2 else HUMAN.DATA.BODIES.keys()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var night := mode.begins_with("nuit")
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0a0e16") if night else Color("8b97a3")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("5a6d90") if night else Color("aab4c4")
	e.ambient_light_energy = 0.35 if night else 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 0.12 if night else 0.95
	sun.light_color = Color("9fb6e0") if night else Color("fff0dc")
	sun.shadow_enabled = true
	root.add_child(sun)
	var g := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(60, 60)
	g.mesh = pl
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("37322b")
	g.material_override = gm
	root.add_child(g)
	var per := mini(list.size(), 9)
	var rows := ceili(list.size() / float(per))
	var gap := 0.62 if "visage" in mode else (1.9 if "couche" in mode else 1.15)
	for i in list.size():
		var p: PackedStringArray = str(list[i]).split(":")
		var h = HUMAN.new()
		h.body = p[0]
		h.variant = i + 1
		if p.size() > 1:
			var q := p[1]
			if q.begins_with("run") or q in ["walk", "walk_old", "walk_worry", "panic"]: h.speed = 1.2 if q.begins_with("walk") else 3.3
			if q == "panic": h.fright = 1.0
			if q in ["run_rifle", "walk_rifle"]: q = "auto"
			h.pose = q if not q in ["run", "walk", "panic"] else "auto"
			if q.begins_with("death"): h.pose = "dead"
		if p.size() > 2: h.gore = float(p[2])
		h.rotation.y = PI if not "dos" in mode else 0.0
		h.rotation.y += 0.45
		root.add_child(h)
		var pz := p[1] if p.size() > 1 else ""
		if pz.contains("rifle") or pz in ["aim", "fire"]: h.hold(HUMAN.prop("rifle"), "rifle")
		if pz.contains("lantern"): h.hold(HUMAN.prop("lantern"), "lantern")
		h.position = Vector3((i % per - (per - 1) * 0.5) * gap, 0, -(i / per) * 3.0)
		people.append(h)
		if night and i % 2 == 0:
			var l := OmniLight3D.new()
			l.light_color = Color("ffb060")
			l.light_energy = 1.4
			l.omni_range = 5.0
			l.position = h.position + Vector3(0.5, 1.5, 1.2)
			root.add_child(l)

func _camera() -> void:
	var c := Camera3D.new()
	root.add_child(c)
	c.fov = 30
	var per := mini(list.size(), 9)
	var rows := ceili(list.size() / float(per))
	var wide := per * (0.62 if "visage" in mode else (1.9 if "couche" in mode else 1.15))
	var w: float = root.get_visible_rect().size.x / root.get_visible_rect().size.y
	if "visage" in mode:
		c.position = Vector3(0, 1.62, maxf(wide / w, 0.42) / 0.536 + 0.1)
	elif "loin" in mode:
		c.position = Vector3(0, 2.0, 16)
		c.rotation.x = -0.06
	else:
		var dist := maxf(wide / w, (0.6 if "couche" in mode else 2.1) * (1.35 if rows > 1 else 1.0)) / 0.536
		c.look_at_from_position(Vector3(0, 1.0 + dist * (0.25 if "couche" in mode or rows > 1 else 0.05), dist + 0.5), Vector3(0, 0.9 if rows == 1 else 0.6, 0))

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 2:
		_camera()
	if frame == 40:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
