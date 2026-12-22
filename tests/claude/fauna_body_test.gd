extends SceneTree
## Bêtes sculptées (kit/beasts) : maillages, budgets, pieds plantés, aucun NaN, attaque, cri, dissolution, sang.
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/fauna_body_test.gd [-- espèce...]
const FAUNE = preload("res://kit/beasts/faune.gd")
const MONSTERS := {"echo": [1.6, 3.4, 6.2], "ecorche": [1.6, 3.6, 8.2], "corbeau_mere": [1.5, 3.4, 6.2]}
const MOUTHS := {"echo": Vector3(0, 0.88, -1.61), "ecorche": Vector3(0, 1.45, -1.62), "corbeau_mere": Vector3(0, 1.92, -1.2)}
const ANIMALS := {"cerf": [1.1, 3.0, 8.0], "biche": [1.1, 3.0, 8.5], "sanglier": [0.9, 2.6, 6.0], "loup": [1.3, 3.2, 6.8], "lapin": [0.8, 2.6, 6.5], "corbeau": [0.3, 0.6, 7.0]}
var failures := 0
var checks := 0
const DT := 1.0 / 60.0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("bêtes: " + msg)

func _initialize() -> void:
	run.call_deferred()

func sane(b: Node3D) -> bool:
	for i in b.sk.get_bone_count():
		var t: Transform3D = b.sk.get_bone_global_pose(i)
		if not t.is_finite() or t.origin.length() > 6.0: return false
	return true

func tris(m: MeshInstance3D) -> int:
	return m.mesh.get_faces().size() / 3

func tip(b: Node3D, l) -> Vector3:
	## Bout du pied réellement affiché.
	return b.global_transform * (b.sk.get_bone_global_pose(l.ft) * (-l.ft_off))

func step(b: Node3D, v: float, turn := 0.0) -> void:
	b.rotation.y += turn * DT
	b.position += -b.basis.z * v * DT
	b.animate(DT, v, 0.0, 0.0, 0.0, 0.0, 0.0)

func slip(b: Node3D, v: float, turn := 0.0) -> Array:
	## Glissement maximal d'un pied pendant son appui, et part du temps en appui.
	for i in 90: step(b, v, turn)
	var from := [null, null, null, null]
	var worst := 0.0
	var down := 0
	var low := 9.0
	var ok := true
	for i in 240:
		step(b, v, turn)
		ok = ok and sane(b)
		for j in 4:
			var l = b.gait.legs[j]
			var p := tip(b, l)
			low = minf(low, p.y)
			if l.s >= 0.0:
				from[j] = null
				continue
			down += 1
			if from[j] == null: from[j] = p
			worst = maxf(worst, p.distance_to(from[j]))
	return [worst, down / 960.0, low, ok]

func walk(name: String, b: Node3D, speeds: Array) -> void:
	var line := name + " :"
	for v in speeds:
		var r := slip(b, v)
		line += "  %.1f m/s glisse %.1f cm (appui %d %%)" % [v, r[0] * 100.0, roundi(r[1] * 100.0)]
		check(r[3], "%s sans NaN à %.1f m/s" % [name, v])
		check(r[0] < 0.03, "%s : pieds plantés à %.1f m/s (%.3f m)" % [name, v, r[0]])
		check(r[2] > -0.03, "%s : rien ne s'enfonce à %.1f m/s (%.3f m)" % [name, v, r[2]])
		check(r[1] > 0.10 and r[1] < 0.85, "%s : appuis et vols alternent" % name)       # lièvre au grand galop : 14 %
	var t := slip(b, speeds[0], 0.8)
	check(t[0] < 0.03, "%s : pieds plantés en virage (%.3f m)" % [name, t[0]])
	print(line, "  virage %.1f cm" % (t[0] * 100.0))

func cost(b: Node3D, v: float) -> float:
	var best := INF
	for k in 4:
		var t := Time.get_ticks_usec()
		for i in 120: step(b, v)
		best = minf(best, (Time.get_ticks_usec() - t) / 120.0)
	return best / 1000.0

func jumps(b: Node3D) -> float:
	## Plus grand saut d'un os entre deux images pendant arrêt, départ, course, arrêt (transitions continues).
	var worst := 0.0
	var was := []
	for i in 420:
		var v: float = [0.0, 1.4, 6.0, 0.0][i / 105]
		var u := (i % 105) / 25.0
		var p: float = [0.0, 0.0, 1.4, 6.0][i / 105]
		step(b, lerpf(p, v, minf(u, 1.0)))
		var now := []
		for n in ["head", "hips", "fpaw_l", "hpaw_r"]: now.append(b.sk.get_bone_global_pose(b.sk.find_bone(n)).origin)
		if was.size() > 0:
			for j in 4:
				var d := (now[j] as Vector3).distance_to(was[j])
				if d > 0.2: print("    saut %.2f m, os %d, image %d, allure %.2f" % [d, j, i, b.gait.gait])
				worst = maxf(worst, d)
		was = now
	return worst

func monster(name: String) -> void:
	var b: Node3D = load("res://kit/beasts/%s.gd" % name).new()
	root.add_child(b)
	var n := tris(b.body)
	check(n > 8000 and n <= 15000, "%s : %d triangles" % [name, n])
	var bb: AABB = b.body.mesh.get_aabb()
	check(bb.position.y > -0.05 and bb.position.z < -1.0, "%s posée au sol, tournée vers -Z" % name)
	for i in 60: step(b, 0.0)
	var m: Vector3 = b.mouth()
	print("%s : %d triangles, boîte %s, gueule %s" % [name, n, bb.size, m])
	check(m.distance_to(MOUTHS[name]) < 0.75, "%s : gueule près de SPECIES (%s)" % [name, m])
	walk(name, b, MONSTERS[name])
	check(jumps(b) < 0.24, "%s : transitions continues" % name)
	for i in 60: step(b, 0.0)
	var at: Vector3 = b.mouth()
	b.strike()
	check(b.striking(), "%s : attaque lancée" % name)
	var far := 0.0
	var back := 0.0
	for i in 60:
		step(b, 0.0)
		far = maxf(far, at.z - b.mouth().z); back = maxf(back, b.mouth().z - at.z)
		check(sane(b), "%s : attaque sans NaN" % name)
	check(far > 0.35 and back > 0.08, "%s : l'attaque s'arme (%.2f m) puis frappe (%.2f m)" % [name, back, far])
	check(not b.striking(), "%s : attaque finie" % name)
	b.cry()
	var open := 0.0
	var j: int = b.sk.find_bone("jaw")
	for i in 80:
		step(b, 0.0)
		open = maxf(open, b.sk.get_bone_pose_rotation(j).get_angle())
	check(open > 0.3, "%s : le cri ouvre la gueule (%.2f)" % [name, open])
	b.set_fx(0.7, 0.4, 0.6, 1.5)
	for q in [["gore", 0.7], ["dissolve", 0.4], ["wet", 0.6]]:
		check(is_equal_approx(b.mat.get_shader_parameter(q[0]), q[1]), "%s : %s" % [name, q[0]])
	check(b.mat.get_shader_parameter("glow") != null, "%s : glow" % name)
	var c := cost(b, 3.0)
	print("%s : %.3f ms par image" % [name, c])
	check(c < 0.6, "%s : coût %.3f ms (cible 0,3 sur poste libre)" % [name, c])
	b.free()

func animal(kind: String) -> void:
	var b := FAUNE.new()
	b.kind = kind
	root.add_child(b)
	var n := tris(b.body)
	var f := tris(b.body_far)
	print("%s : %d triangles, lointain %d, boîte %s" % [kind, n, f, b.body.mesh.get_aabb().size])
	check(n <= 4000 and n > 1000, "%s : %d triangles" % [kind, n])
	check(f <= 800 and f > 100, "%s lointain : %d triangles" % [kind, f])
	check(b.body.material_override == FAUNE.fur(kind), "%s : pelage partagé" % kind)
	if kind == "corbeau":
		for st in ["graze", "fly", "graze"]:
			b.state = st
			for i in 200:
				step(b, 7.0 if st == "fly" else 0.3)
				if i % 10 == 0: check(sane(b), "corbeau sans NaN (%s)" % st)
			var w: float = b.sk.get_bone_pose_scale(b.sk.find_bone("wa_l")).x
			check(w > 0.95 if st == "fly" else w < 0.05, "corbeau : ailes %s" % ("ouvertes" if st == "fly" else "pliées"))
	else:
		walk(kind, b, ANIMALS[kind])
		b.state = "graze"
		check(jumps(b) < 0.24, "%s : transitions continues" % kind)
		b._want_low = true; b._switch = 99.0
		for i in 240: step(b, 0.0)
		var h: Vector3 = b.sk.get_bone_global_pose(b.sk.find_bone("head")) * (b._d["nose"] as Vector3)
		check(h.y < (0.35 if kind == "loup" else 0.16), "%s : museau à l'herbe (%.2f m)" % [kind, h.y])
	b.far = 40.0
	for i in 8: step(b, 0.0)
	check(b.body_far.visible and not b.body.visible, "%s : version légère au loin" % kind)
	b.far = 5.0
	var c := cost(b, 1.0)
	print("%s : %.3f ms par image" % [kind, c])
	check(c < 0.2, "%s : coût %.3f ms (cible 0,08 sur poste libre)" % [kind, c])
	b.die()
	check(sane(b) and b.body.visible, "%s : carcasse" % kind)
	b.free()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	for m in MONSTERS:
		if a.is_empty() or m in a: monster(m)
	for k in ANIMALS:
		if a.is_empty() or k in a: animal(k)
	print("fauna_body: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
