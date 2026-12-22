extends SceneTree
## Habitants (kit/human) : tous les corps, toutes les poses, budget de triangles, pieds au sol, pose gardée à l'arrêt.
## godot --headless --fixed-fps 60 -s tests/claude/human_test.gd
const HUMAN = preload("res://kit/human/human.gd")
const GORE = preload("res://hunt/gore.gd")
const STAND := ["idle", "idle_b", "worry", "look", "stir", "wash", "shelf", "sweep", "pray", "aim", "carry_rifle", "hold_lantern", "cry", "startle", "scream"]
const LYING := ["sleep_back", "sleep_side", "death_back", "death_side", "death_front"]
var checks := 0
var failures := 0
var frame := 0

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("human: " + text)

## Hauteurs (min des pieds, min et max du corps) du maillage déformé, en mètres.
func heights(h: Node3D, only_feet: bool) -> Vector2:
	var a: Array = h.near.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := b.size() / v.size()
	var sk: Skeleton3D = h.skeleton
	var xf := []
	var foot := []
	for i in h.near.skin.get_bind_count():
		var bone: int = h.near.skin.get_bind_bone(i)
		if bone < 0: bone = sk.find_bone(h.near.skin.get_bind_name(i))
		xf.append(h.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(bone) * h.near.skin.get_bind_pose(i))
		foot.append(sk.get_bone_name(bone).begins_with("foot") or sk.get_bone_name(bone).begins_with("ball") or sk.get_bone_name(bone).begins_with("toe"))
	var lo := INF
	var hi := -INF
	for i in range(0, v.size(), 1 if only_feet else 5):
		if only_feet and not foot[b[i * per]]: continue
		var p := Vector3.ZERO
		for k in per:
			if w[i * per + k] > 0.0: p += (xf[b[i * per + k]] as Transform3D) * v[i] * w[i * per + k]
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return Vector2(lo, hi)

func pose(h: Node3D, clip: String, at: float) -> void:
	h.anim.play(clip, 0.0)
	h.anim.seek(at * h.anim.current_animation_length, true)

func _start() -> void:
	for n in HUMAN.DATA.BODIES:
		var h = HUMAN.new()
		h.body = n
		h.variant = 3
		root.add_child(h)
		h.set_process(false)
		var t: Vector2i = h.triangles()
		check(t.x > 2500 and t.x <= 6000 and t.y > 600 and t.y <= 1500, "%s: budget de triangles (%d / %d)" % [n, t.x, t.y])
		check(h.near.visibility_range_end > 0.0 and h.far.visibility_range_begin == h.near.visibility_range_end, n + ": les deux maillages se relaient")
		var worst := ""
		var gap := 0.0
		for c in STAND:
			check(h.anim.has_animation(c), "animation " + c)
			for at in [0.05, 0.5]:
				pose(h, c, at)
				var y := heights(h, true).x
				if absf(y) > absf(gap):
					gap = y
					worst = c
		check(absf(gap) <= 0.03, "%s: pieds au sol (%.3f m, %s)" % [n, gap, worst])
		gap = 0.0
		print("  ", n, " debout ", worst, " ", Time.get_ticks_msec())
		for c in ["walk", "walk_old", "walk_worry", "run", "panic", "walk_rifle"]:
			for at in [0.0, 0.2, 0.4, 0.6, 0.8]:
				pose(h, c, at)
				var y := heights(h, true).x
				if y < gap or (c.begins_with("walk") and absf(y) > absf(gap)):
					gap = y
					worst = c
		check(absf(gap) <= 0.045, "%s: marche et course sans s'enfoncer ni flotter (%.3f m, %s)" % [n, gap, worst])
		for c in LYING:
			pose(h, c, 1.0)
			var q := heights(h, false)
			check(q.x > -0.08 and q.x < 0.06 and q.y < 0.75, "%s: étendu sur le sol (%s, %.2f à %.2f)" % [n, c, q.x, q.y])
		h.free()
	# Toutes les poses par l'interface du jeu, sans erreur, et la pose reste quand on arrête le calcul.
	for i in 24:
		var h = HUMAN.new()
		h.variant = i
		h.role = HUMAN.ROLES.keys()[i % HUMAN.ROLES.size()]
		root.add_child(h)
		h.position.x = i * 2.0
		h.pose = (["auto"] + HUMAN.POSES.keys())[i % (HUMAN.POSES.size() + 1)]
		h.speed = [0.0, 1.2, 3.2][i % 3]
		h.fright = [0.0, 0.5, 1.0][i / 3 % 3]
		h.sitting = 1.0 if i % 5 == 0 else 0.0
		h.hold(HUMAN.prop(["lantern", "rifle", "book"][i % 3]), ["lantern", "rifle", "book"][i % 3])
		h.gore = i / 24.0
	var gone = HUMAN.new()
	gone.name = "Fige"
	gone.role = "f"
	root.add_child(gone)
	gone.pose = "sleep"
	var ground := Node3D.new()
	root.add_child(ground)
	var limbs := GORE.dismember(ground, Vector3.ZERO, Vector3.RIGHT, 5, gone)
	check(limbs.size() == 2 and limbs[0].get_child(1).mesh.get_surface_count() == 2, "membres arrachés avec leur moignon de chair")
	check(limbs[0].get_child(1).mesh.surface_get_array_len(0) > 150, "membre découpé dans le corps")
	for r in HUMAN.ROLES:
		for v in 6: check(HUMAN.DATA.BODIES.has(HUMAN.body_for(r, v)), "corps pour le rôle " + r)

var kept: Quaternion
func _process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		_start()
	var g: Node3D = root.get_node_or_null("Fige")
	if frame == 30:
		g.set_process(false)
		kept = g.skeleton.get_bone_pose_rotation(g.skeleton.find_bone("thigh_l"))
	if frame == 60:
		check(kept.is_equal_approx(g.skeleton.get_bone_pose_rotation(g.skeleton.find_bone("thigh_l"))), "set_process(false) garde la pose")
		check(g.clip.begins_with("sleep"), "la pose demandée est jouée")
		print("human checks %d, failures %d" % [checks, failures])
		quit(1 if failures else 0)
	return false
