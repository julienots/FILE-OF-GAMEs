extends SceneTree
## Rendu réaliste de la chasse (Claude Inter, 2026-12-08, demande « plus réaliste »).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/real_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const REAL = preload("res://hunt/real.gd")
const ATMO = preload("res://atmosphere.gd")
const FAUNA = preload("res://hunt/fauna.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("real: " + msg)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))
	var plain = ATMO.new()
	check(plain.real == false, "the story keeps its original light by default")
	plain.key.free()
	plain.field.free()
	plain.free()
	var g = HUNT.new()
	root.add_child(g)
	g.ui.show_page("play")
	for i in 4:
		await physics_frame
	var env: Environment = g.air.env
	check(g.air.real, "the hunt turns realistic light on")
	check(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC, "filmic tone mapping")
	check(env.adjustment_enabled and env.adjustment_contrast > 1.0, "contrast adjustment")
	g.air.clock = 180.0
	g.air._illuminate()
	check(env.fog_density < 0.02, "clear daytime air (fog %.4f)" % env.fog_density)
	var kinds := {}
	var near := 0
	var far := 0
	var plain_left := 0
	var scanned := 0
	for c in g.world.get_children():
		if c is MultiMeshInstance3D:
			var m = c.material_override
			if m is ShaderMaterial and m.shader.code.contains("sampler2DArray"):
				scanned += 1
			elif m is ShaderMaterial and m.shader.code.contains("uniform int kind"):
				kinds[int(m.get_shader_parameter("kind"))] = true
			elif m == g.world.paint:
				plain_left += 1
			if c.multimesh.mesh == g.world.primitives["spruce"]:
				far += 1
			elif m is ShaderMaterial and m.shader.code.contains("uniform int kind") and int(m.get_shader_parameter("kind")) == 1:
				near += 1
	for k in [1, 6]:
		check(kinds.has(k), "vegetation material %d in use (spruce, leaves)" % k)
	check(scanned > 40 and g.world.matters.size() >= 14, "scanned materials dress the world (%d batches, %d materials)" % [scanned, g.world.matters.size()])
	check(plain_left == 0, "no flat painted batch left (%d)" % plain_left)
	check(near > 0 and near == far, "detailed spruces near, simple ones far (%d / %d)" % [near, far])
	check(g.world.primitives.has("crown"), "broadleaf crowns (oaks, birches)")
	check(g.world.primitives.has("roof") and g.world.primitives.has("masonry"), "town tiles and masonry")
	var ground := false
	for c in g.world.get_children():
		if c is MeshInstance3D and c.mesh and c.mesh.get_surface_count() > 0:
			var m = c.mesh.surface_get_material(0)
			if m is ShaderMaterial and (m.shader.code.contains("fbm") or m.shader.code.contains("carte")):
				ground = true
	check(ground, "smooth natural ground (no pixel grain)")
	check(REAL.spruce_mesh().get_faces().size() > 300, "spruce with drooping tiers")
	var a: Dictionary = g.fauna.list[0]
	check(a["body"].material_override == FAUNA.fur(), "animals wear fur")
	check(a["body"].mesh.get_faces().size() > 1500, "rounded animal bodies (%d)" % a["body"].mesh.get_faces().size())
	print("real checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
