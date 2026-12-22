extends SceneTree
## Terres lointaines : accès à pied de chaque lieu et de chaque écho, hantises jouées de bout en bout, vieille sauvegarde.
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/farlands_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
var failures := 0
var checks := 0
var g

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("farlands: " + msg)

func _initialize() -> void:
	run.call_deferred()

func wipe() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))

func at(place: String, l: Vector3) -> Vector3:
	return g.haunts.roots[place].global_transform * l

func go(place: String, l: Vector3, look := Vector3.INF) -> void:
	g.player.global_position = at(place, l)
	g.player.velocity = Vector3.ZERO
	if look != Vector3.INF:
		var d: Vector3 = at(place, look) - g.player.global_position
		g.player.yaw = atan2(-d.x, -d.z)

func live(seconds: float) -> void:
	for i in int(seconds * 20.0):
		g.haunts._process(0.05)

## Un corps de la taille du joueur peut-il aller de a à b sans être arrêté ? Suit une grille de 0,5 m autour du lieu.
func reachable(from: Vector3, to: Vector3, radius: float) -> bool:
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	var c := Vector2(to.x, to.z)
	var start := Vector2i(roundi((from.x - to.x) * 2.0), roundi((from.z - to.z) * 2.0))
	var open: Array[Vector2i] = [start]
	var been := {start: 0.0}
	var head := 0
	while head < open.size():
		var n := open[head]
		head += 1
		if Vector2(n).length() < 3.0:
			return true
		for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var m: Vector2i = n + s
			if been.has(m) or Vector2(m).length() > radius * 2.0:
				continue
			var p := c + Vector2(m) * 0.5
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, been[n] + 1.2, p.y), Vector3(p.x, -0.4, p.y), 1))
			var y: float = hit.position.y if not hit.is_empty() else 0.0
			if y - been[n] > 0.5:
				continue
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + 1.12, p.y))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			been[m] = y
			open.append(m)
	print("bloqué : %d cases, départ %s, arrivée %s, plus près %.1f" % [been.size(), from, to, been.keys().map(func(k): return Vector2(k).length() * 0.5).min()])
	return false

func run() -> void:
	wipe()
	g = HUNT.new()
	root.add_child(g)
	for i in 3:
		await physics_frame
	g.ready_to_save = true
	paused = false
	g.lore.seen = true
	g.ui.show_page("play")
	g.set_process(false)
	g.haunts.set_process(false)
	g.player.set_physics_process(false)
	for i in 2:
		await physics_frame
	var h = g.haunts
	check(h.roots.size() == 8 and g.lore.ECHOES.size() == 8, "eight far places, eight echoes")
	# --- On peut marcher de l'allée jusqu'à chaque écho.
	for e in g.lore.ECHOES:
		var z: Array = WORLD.ZONES[e[2]]
		var target: Vector3 = g.lore._echo_at[e[0]]
		var side: Vector3 = (z[2] as Vector3) - (z[0] as Vector3)
		var from: Vector3 = (z[0] as Vector3) + side.normalized() * minf(side.length(), float(z[1]) + 3.0)
		check(reachable(from, target, float(z[1]) + 40.0), "echo reachable on foot: " + e[0])
		g.player.global_position = target + Vector3(0.4, 0.1, 0)
		check(g.lore.page_near(g.player.global_position) < 0 and g.lore.prompt(g.player.global_position).contains("écho"), "prompt at " + e[0])
		g.action("interact")
		check(g.ui.page == "read" and g.lore.echoes.has(e[0]), "Agir reads " + e[0])
		g.ui.dispatch("play")
	# --- Voiture déraillée : une vraie marche au joystick, de la voie au bout du couloir et dehors.
	var halt: Transform3D = h.roots["Halte de Saint-Gral"].global_transform
	g.player.global_position = halt * Vector3(0, .15, -21.0)
	var top := 0.0
	var last := 0.0
	for i in 900:
		var ahead: Vector3 = halt.basis * Vector3(0, 0, -1)
		g.player.velocity = Vector3(ahead.x * 2.6, g.player.velocity.y - 9.8 / 60.0, ahead.z * 2.6)
		g.player.move_and_slide()
		var at: Vector3 = halt.affine_inverse() * g.player.global_position
		top = maxf(top, at.y)
		last = at.z
		if last < -38.5: break
	check(top > 1.0 and last < -38.5, "derailed carriage can be walked through (haut %.2f, z %.1f)" % [top, last])
	# --- Nuit : chaque mise en scène va au bout.
	g.air.clock = 60.0
	g.air._process(0.0) if g.air.has_method("_process") else null
	g.air.night = 1.0
	g.air.set_process(false)
	h.memory.clear()
	go("Abbaye de Roc-Noir", Vector3(0, 0.1, 9))
	live(1.0)
	check(h.here == "Abbaye de Roc-Noir" and h._shades[0].visible, "the drowned kneel in the abbey")
	go("Abbaye de Roc-Noir", Vector3(0, 0.1, -7))
	live(3.0)
	check(h.memory[h.here]["step"] == 3 and not h._shades[0].visible, "they turn, then vanish")
	go("Sanatorium Sainte-Agathe", Vector3(-6, 0.1, 0))
	live(22.0)
	check(h.memory[h.here]["step"] == 4 and h._chair.position.x > -11.0, "the chair rolls, the figure comes closer")
	await create_timer(0.7).timeout
	check(not h._figure.visible, "the figure is gone")
	go("Ferme des Aubrac", Vector3(0, 0.1, 12))
	var hp: float = g.hp
	live(24.0)
	check(g.hp < hp, "scarecrows strike when nobody watches them")
	g.hp = 100.0
	go("Halte de Saint-Gral", Vector3(0, 0.3, -2))
	live(21.0)
	check(g.hp < 100.0 and h.memory[h.here]["step"] == 3 and not h._train.visible, "the 11.40 pm train passes through")
	go("Foire Barnave", Vector3(0, 0.1, 14))
	live(4.0)
	check(h._spin > 0.3, "the carousel wakes up")
	go("Foire Barnave", Vector3(0, 0.1, 9))
	live(5.0)
	check(h.memory[h.here]["step"] == 3 and h._spin == 0.0, "and stops dead")
	go("Mine du Fer-Rouge", Vector3(0, 0.1, -26))
	g.hp = 100.0
	live(17.0)
	check(h._eyes[0].visible or h._eyes[2].visible, "the red vein opens its eyes")
	check(g.hp < 100.0, "staying too long costs blood")
	go("Marais des Pendus", h._hung[0].position * Vector3(1, 0, 1) + Vector3(1, 0.1, 0))
	live(3.0)
	check(h.memory[h.here]["step"] == 2, "a rope gives way")
	go("Maison du Passeur", Vector3(0, 0.1, 9))
	live(1.0)
	check(h._table[0].visible, "four shadows wait at the table")
	go("Maison du Passeur", Vector3(0, 0.1, 2))
	live(2.0)
	check(not h._table[0].visible, "they leave when you come home")
	# --- Forêt et retour du jour.
	g.player.global_position = Vector3(-120, 0.1, 180)
	h._walk_next = 0.0
	live(0.2)
	check(h.here == "" and h._walker.visible, "someone stands between two trees")
	g.air.night = 0.0
	live(0.2)
	check(not h._walker.visible and h.memory.is_empty(), "daylight resets the haunts")
	for k in WORLD.ZONES:
		check(WORLD.wild_clearing(WORLD.ZONES[k][0]), "no tree inside " + k)
	# --- Une sauvegarde d'avant les échos se recharge.
	g.lore.echoes.clear()
	g.lore.restore({"seen": true, "found": ["registre"]})
	check(g.lore.echoes.is_empty() and g.lore.found.has("registre"), "old saves load without echoes")
	g.story.restore([6, 3, 2, 1])
	check(g.story.finished and g.story.chapter == 6, "an old finished campaign continues with act two")
	g.ready_to_save = false
	wipe()
	print("farlands checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
