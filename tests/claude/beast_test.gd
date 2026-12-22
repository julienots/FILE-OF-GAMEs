extends SceneTree
## Êtres sculptés « humanoïdes » : budget, appuis sans glissement, pas de NaN, gestes, mue, repli, coût.
const NAMES := {1: "tisseuse", 2: "pendu", 3: "gorge", 6: "mariee", 7: "sans_visage"}
const Models := preload("res://models.gd")
var fails := 0
var stance := 0      # images d'appui réellement comparées par slide()
var moved := 0.0     # plus grand déplacement d'un pied en l'air : prouve que la mesure voit bouger

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("ÉCHEC ", what)
	else:
		print("ok ", what)

func finite(b: Node3D) -> bool:
	for p in b.pose:
		var x: Transform3D = p
		if not (x.origin.is_finite() and x.basis.x.is_finite() and x.basis.y.is_finite() and x.basis.z.is_finite()) or x.origin.length() > 40.0:
			return false
	return true

func triangles(b: Node) -> int:
	var n := 0
	for m in b.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			n += m.mesh.surface_get_array_index_len(s) / 3
	return n

## Marche en ligne puis en virage ; rend le pire glissement (m) d'un pied pendant un appui.
func slide(b: Node3D, speed: float, turn: float, rate: Callable) -> float:
	var worst := 0.0
	var held := {}
	stance = 0
	moved = 0.0
	var last := {}
	var phase := 0.0
	var dt := 1.0 / 60.0
	for i in 420:
		b.rotation.y += turn * dt
		b.position += -b.global_transform.basis.z * speed * dt
		phase = fmod(phase + dt * rate.call(speed), TAU)
		b.animate(dt, speed, phase, i * dt, 0.0, 0.0, 0.0)
		if not finite(b):
			return 99.0
		if i < 60:
			continue
		for l in b.legs:
			if l.arm:
				continue
			# Cheville réellement affichée, ramenée au point d'appui.
			var foot: Vector3 = b.global_transform * (b.pose[l.c] * (l.foot0 - l.c0))
			if last.has(l):
				moved = maxf(moved, last[l].distance_to(foot))
			last[l] = foot
			if l.swing or l.free > 0.0:
				held.erase(l)
			elif held.has(l):
				worst = maxf(worst, held[l].distance_to(foot))
				stance += 1
			else:
				held[l] = foot
	return worst

func run() -> void:
	for k in NAMES:
		var n: String = NAMES[k]
		if not ResourceLoader.exists("res://kit/beasts/%s.glb" % n):
			check(false, n + " présent")
			continue
		var b: Node3D = load("res://kit/beasts/%s.gd" % n).new()
		root.add_child(b)
		var tri := triangles(b)
		check(tri > 4000 and tri <= 15000, "%s : %d triangles" % [n, tri])
		var top: float = Models.SPECIES[k].speed * 6.25
		for v in [1.2, 2.8, top]:
			b.position = Vector3.ZERO
			var s := slide(b, v, 0.5, func(x): return 3.0 + x * 1.9)
			check(s < 0.03 and stance > 150 and moved > 0.04 and moved < 0.45, "%s à %.1f m/s : glissement %.2f cm sur %d images d'appui, pied levé %.0f cm/image" % [n, v, s * 100.0, stance, moved * 100.0])
		# Attaque : anticipation, coup, retour ; quelque chose doit avancer nettement.
		b.position = Vector3(50, 0, 50)
		for i in 90:
			b.animate(1.0 / 60.0, 0.0, 0.0, 0.0)
		var z0 := INF
		for p in b.pose: z0 = minf(z0, p.origin.z)
		b.strike()
		var z1 := INF
		var good := true
		for i in 60:
			b.animate(1.0 / 60.0, 0.0, 0.0, 0.0)
			for p in b.pose: z1 = minf(z1, p.origin.z)
			good = good and finite(b)
		check(good and z1 < z0 - 0.25 and b.strike_t < 0.0, "%s : l'attaque porte à %.2f m puis revient" % [n, -z1])
		b.jaw = 0.0
		b.cry()
		var open := 0.0
		for i in 100:
			b.animate(1.0 / 60.0, 0.0, 0.0, 0.0, 1.0)
			open = maxf(open, b.jaw)
			good = good and finite(b)
		check(good and open > 0.8, "%s : gueule ouverte au cri (%.2f)" % [n, open])
		b.set_fx(0.7, 0.4, 0.5, 0.8)
		var fx := true
		for m in b.mats:
			fx = fx and is_equal_approx(m.get_shader_parameter("gore"), 0.7) and is_equal_approx(m.get_shader_parameter("dissolve"), 0.4)
		check(fx, n + " : sang et mue transmis")
		# Pas de temps extrêmes, chute, téléportation.
		for d in [0.0, 0.0001, 0.4, 0.016]:
			b.position += Vector3(3, -2, 5)
			b.animate(d, 9.0, 1.0, 0.0, 1.0, 0.2, 0.2)
			good = good and finite(b)
		check(good, n + " : robuste aux à-coups")
		# Coût moyen en marche.
		var t0 := Time.get_ticks_usec()
		for i in 600:
			b.position.z -= 0.05
			b.animate(1.0 / 60.0, 3.0, fmod(i * 0.145, TAU), 0.0)
		var ms := (Time.get_ticks_usec() - t0) / 600000.0
		print("coût %s : %.3f ms par image" % [n, ms])
		check(ms < 1.0, "%s : coût %.3f ms (cible 0,3 ms au calme)" % [n, ms])
		b.free()
	giant()
	await hook()
	print("beast_test : ", "OK" if fails == 0 else "%d échec(s)" % fails)
	quit(1 if fails else 0)

func giant() -> void:
	if not ResourceLoader.exists("res://kit/beasts/grand_noye.glb"):
		check(false, "grand_noye présent")
		return
	var b: Node3D = load("res://kit/beasts/grand_noye.gd").new()
	root.add_child(b)
	var tri := triangles(b)
	check(tri > 6000 and tri <= 20000, "grand_noye : %d triangles" % tri)
	var top := 0.0
	for m in b.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, m.mesh.get_aabb().end.y)
	check(top > 7.5 and top < 11.5, "grand_noye : %.1f m de haut" % top)
	for v in [0.8, 1.7, 3.7]:
		b.position = Vector3.ZERO
		var s := slide(b, v, 0.15, func(x): return maxf(x, 0.9))
		check(s < 0.03 and stance > 150 and moved > 0.04 and moved < 0.45, "grand_noye à %.1f m/s : glissement %.2f cm sur %d images d'appui, pied levé %.0f cm/image" % [v, s * 100.0, stance, moved * 100.0])
	b.strike()
	b.cry()
	b.crouch = 1.4
	var good := true
	var low := INF
	for i in 200:
		b.animate(1.0 / 60.0, 0.0, 0.0, 0.0)
		good = good and finite(b)
		low = minf(low, b.pose[b.spine[0]].origin.y)
	check(good and low < 3.9 and b.strike_t < 0.0, "grand_noye : frappe, rugit, s'accroupit (bassin %.1f m)" % low)
	b.free()
	var g: Node3D = load("res://hunt/giant.gd").new()
	root.add_child(g)
	check(g.beast != null and g.hips != null and g.jaw != null and g.eye_light != null, "giant.gd porte le corps sculpté")
	g.free()

## Branchement dans models.gd : mêmes entrées publiques, corps sculpté visible, mue, changement d'espèce.
func hook() -> void:
	var m: Node3D = Models.new()
	root.add_child(m)
	# models.gd ne joue la mue qu'après une demi-seconde d'existence.
	for i in 40:
		await process_frame
	for k in NAMES:
		if not ResourceLoader.exists("res://kit/beasts/%s.glb" % NAMES[k]):
			continue
		m.set_species(k)
		check(m.creature != null and m.creature.nom == NAMES[k], "models.gd monte " + NAMES[k])
		check(m.forms[1].mesh != null and m.forms[1].material_override is ShaderMaterial, NAMES[k] + " : prises d'origine conservées")
		m.monster = true
		var seen := 0.0
		for i in 90:
			await process_frame
			seen = maxf(seen, m.creature._fx.y)
		check(seen > 0.05 and m.creature._fx.y < 0.01 and m.forms[1].visible, NAMES[k] + " : la mue le révèle")
		m.pulse()
		check(m.creature.strike_t >= 0.0, NAMES[k] + " : pulse() frappe")
		m.cry()
		check(m.creature.cry_t >= 0.0, NAMES[k] + " : cry() crie")
		m.bloody(0.5)
		check(is_equal_approx(m.creature._fx.x, 0.5), NAMES[k] + " : sang")
		m.bloody(0.0)
		m.monster = false
		for i in 90:
			await process_frame
	m.queue_free()
	await process_frame
