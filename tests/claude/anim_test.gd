extends SceneTree
## Tests des animations (Claude) : mue en séquence, inclinaison, poussière de pas, caméra. Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/anim_test.gd
const Avatar = preload("res://models.gd")
const Player = preload("res://player.gd")
const FX = preload("res://fx/transform_fx.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("anim: " + msg)

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func param(m, i: int, key: String):
	return (m.forms[i].material_override as ShaderMaterial).get_shader_parameter(key)

func fx_of(m) -> Node:
	for c in m.get_children():
		if c is FX:
			return c
	return null

func run() -> void:
	# --- Forme fixée au chargement : pas de mue, pas d'effet
	var m = Avatar.new()
	root.add_child(m)
	await frames(2)
	m.monster = true
	await frames(3)
	check(m.morph < 0.0 and fx_of(m) == null, "form set while loading snaps without morph")
	check(m.forms.size() == 2 and m.forms[1].visible and not m.forms[0].visible, "creature shown at once")
	m.monster = false
	await frames(40)

	# --- Mue humain → créature
	m.monster = true
	await frames(2)
	check(m.morph >= 0.0, "morph starts on form change")
	var fx = fx_of(m)
	check(fx != null and fx.top_level, "transform effect spawned, detached from the body")
	check(fx != null and fx.color == FX.TO_BEAST, "turquoise edge toward the creature")
	await frames(6)
	check(m.forms[0].scale.y < 0.97, "anticipation: body gathers (scale y %.2f)" % m.forms[0].scale.y)
	await frames(20)  # ~0,47 s
	var d_old: float = param(m, 0, "dissolve")
	var d_new: float = param(m, 1, "dissolve")
	check(m.forms[0].visible and m.forms[1].visible, "both forms visible mid-swap")
	check(d_old > 0.05 and d_old < 0.95 and d_new > 0.05 and d_new < 0.95, "cross dissolve %.2f / %.2f" % [d_old, d_new])
	check(is_equal_approx(d_old + d_new, 1.0), "dissolves are complementary")
	check(param(m, 1, "rise") == 1.0 and param(m, 0, "rise") == 0.0, "new form rises from the ground")
	check(fx != null and is_instance_valid(fx) and fx.fired(), "burst fired at the swap")
	var edge: Vector3 = param(m, 1, "edge_color")
	check(edge.y > 0.7 and edge.x < 0.6, "edge color turquoise: %s" % edge)
	await frames(15)  # ~0,72 s
	check(m.forms[1].scale.y > 1.0, "new form overshoots while settling (%.3f)" % m.forms[1].scale.y)
	await frames(40)  # > 1,15 s
	check(m.morph < 0.0, "morph ends")
	check(not m.forms[0].visible and m.forms[1].visible, "only the creature remains")
	check(param(m, 1, "dissolve") == 0.0 and m.forms[1].scale.is_equal_approx(Vector3.ONE), "creature solid at rest")
	await frames(60)
	check(not is_instance_valid(fx), "effect freed after its lifetime")

	# --- Mue créature → humain : couleur ambre
	m.monster = false
	await frames(2)
	var fx2 = fx_of(m)
	check(fx2 != null and fx2.color == FX.TO_HUMAN, "amber edge back to human")
	await frames(80)
	check(m.forms[0].visible and not m.forms[1].visible and m.morph < 0.0, "back to human")

	# --- Double (écho) créé déjà en créature : aucun effet
	var echo = Avatar.new()
	echo.monster = true
	root.add_child(echo)
	await frames(30)
	check(echo.morph < 0.0 and fx_of(echo) == null and echo.forms[1].visible, "echo spawns as creature without morph")

	# --- Inclinaison : penché en avant en courant, couché dans le virage, droit à l'arrêt
	var w = Avatar.new()
	w.dust = true
	root.add_child(w)
	await frames(40)
	for i in 50:
		w.position += Vector3(0, 0, -0.08)   # 4,8 m/s
		await process_frame
	check(w.lean < -0.05, "leans forward while running (%.3f)" % w.lean)
	check(w.forms[0].rotation.x < -0.05, "lean applied to the body")
	check(w._last_step >= 2, "dust puffs at footfalls (%d)" % w._last_step)
	var dusty := false
	for c in w.get_children():
		if c is CPUParticles3D and c.top_level:
			dusty = true
	check(dusty, "dust emitters detached from the body")
	for i in 30:
		w.rotation.y += 0.05
		w.position += Vector3(0, 0, -0.08).rotated(Vector3.UP, w.rotation.y)
		await process_frame
	check(absf(w.bank) > 0.04, "banks into the turn (%.3f)" % w.bank)
	check(w.bank > 0.0, "left turn leans the body into the turn")
	await frames(90)
	check(absf(w.lean) < 0.02 and absf(w.bank) < 0.02, "upright at rest (%.3f, %.3f)" % [w.lean, w.bank])
	var steps: int = w._last_step
	await frames(30)
	check(w._last_step == steps, "no dust when standing")

	# --- PNJ : pas de poussière par défaut
	var npc = Avatar.new()
	npc.variant = 3
	root.add_child(npc)
	await frames(5)
	for i in 30:
		npc.position.x += 0.08
		await process_frame
	check(npc._feet.is_empty(), "villagers emit no dust (cost)")

	# --- Caméra du joueur : secousse et à-coup à la mue, pas au chargement
	var p = Player.new()
	root.add_child(p)
	await frames(2)
	p.monster = true
	await physics_frame
	await physics_frame
	check(p.shake == 0.0, "no camera shake when the form is restored at load")
	p.monster = false
	await frames(50)
	p.monster = true
	await physics_frame
	await physics_frame
	check(p.shake > 0.3, "camera shakes on transformation")
	await frames(15)
	check(absf(p.camera.fov - p.BASE_FOV) > 1.5, "field of view kicks (%.1f)" % p.camera.fov)
	await frames(120)
	check(p.shake == 0.0 and absf(p.camera.fov - p.BASE_FOV) < 1.0, "camera settles (%.1f)" % p.camera.fov)
	check(p.model.dust, "player model has footstep dust")

	print("anim checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
