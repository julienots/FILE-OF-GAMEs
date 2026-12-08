extends Node3D
## Registre de surveillance : mesure, pour chaque seuil de passage, quelles caméras le voient.
## Mesure à Tuning.CAM_TICK (10 Hz) puis fait avancer les passages à chaque trame physique.
## Affichage développeur (F3 ou réglage) : champs, rayons libres et bloqués, cause des refus.
const Tuning = preload("res://ciel/core/tuning.gd")
const Cam = preload("res://ciel/rules/surveillance_camera.gd")

var cameras: Array = []
var passages: Array = []
var debug := false:
	set(v):
		debug = v
		if is_instance_valid(_lines):
			_lines.visible = v
var last_rays: Array = []               # [{from, to, blocked, cam}]
var last_reason := ""
var _acc := 0.0
var _lines := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()

func _ready() -> void:
	_lines.mesh = _mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.no_depth_test = true
	_lines.material_override = m
	_lines.visible = debug
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lines)

func add_camera(c: Node3D) -> void:
	cameras.append(c)

func add_passage(p: Node3D) -> void:
	passages.append(p)

func camera(id: String) -> Node3D:
	for c in cameras:
		if c.cam_id == id:
			return c
	return null

func passage(id: String) -> Node3D:
	for p in passages:
		if p.passage_id == id:
			return p
	return null

func _physics_process(delta: float) -> void:
	_acc += delta
	if _acc >= Tuning.CAM_TICK:
		_acc = 0.0
		measure()
	for p in passages:
		p.step(delta)
	if debug:
		_draw()

## Mesure immédiate (utilisée aussi par les tests).
func measure() -> void:
	var space := get_world_3d().direct_space_state
	last_rays.clear()
	for p in passages:
		for w in ["a", "b"]:
			var labels := []
			for pt in p.checkpoints(w):
				for c in cameras:
					var hit := {}
					var r: int = c.sees(pt, space, hit)
					if r == Cam.SEES:
						if not labels.has(c.label):
							labels.append(c.label)
						last_rays.append({"from": c.eye(), "to": pt, "blocked": false, "cam": c.cam_id})
					elif r == Cam.BLOCKED:
						last_rays.append({"from": c.eye(), "to": hit["position"], "blocked": true, "cam": c.cam_id})
			p.set_raw(w, labels.size() > 0, labels)

## Qui voit ce seuil, maintenant (sans tolérance) ?
func who_sees(p: Node3D, which: String) -> Array:
	var space := get_world_3d().direct_space_state
	var labels := []
	for pt in p.checkpoints(which):
		for c in cameras:
			if c.sees(pt, space) == Cam.SEES and not labels.has(c.label):
				labels.append(c.label)
	return labels

func _draw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for c in cameras:
		var col := Color(1, 1, 0.3) if c.active else Color(0.4, 0.4, 0.4)
		var o: Vector3 = c.eye()
		var b: Basis = c.head.global_transform.basis
		var hf := deg_to_rad(c.fov * 0.5)
		var vf := deg_to_rad(c.vfov * 0.5)
		var corners := []
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var d: Vector3 = Vector3(tan(hf) * s.x, tan(vf) * s.y, -1.0).normalized() * c.range_m
			corners.append(o + b * d)
		for i in 4:
			_line(o, corners[i], col)
			_line(corners[i], corners[(i + 1) % 4], col)
	for r in last_rays:
		# bloqué : rouge ; libre : blanc (la forme suffit aussi : les rayons bloqués s'arrêtent sur l'obstacle)
		_line(r["from"], r["to"], Color(1, 0.2, 0.2) if r["blocked"] else Color(1, 1, 1))
	_mesh.surface_end()

func _line(a: Vector3, b: Vector3, c: Color) -> void:
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(b)

## Texte de diagnostic pour le panneau développeur.
func debug_text() -> String:
	var lines := []
	for p in passages:
		var st: String = ["normal", "liaison", "relié"][p.state]
		lines.append("%s : %s · A %s%s · B %s%s" % [p.passage_id, st,
			"vu" if p.stable["a"] else "libre", " (" + ", ".join(p.seen_by["a"]) + ")" if p.raw["a"] else "",
			"vu" if p.stable["b"] else "libre", " (" + ", ".join(p.seen_by["b"]) + ")" if p.raw["b"] else ""])
	if last_reason != "":
		lines.append("Dernier refus : " + last_reason)
	return "\n".join(lines)
