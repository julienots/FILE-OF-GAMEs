extends Node3D
## Chasse libre (Claude Inter, choix de Julien du 2026-12-05) : la créature rôde dans Val-des-Cendres.
## Aucun objectif guidé : 28 habitants dans 16 maisons, nuits plus longues, alerte du village.
const WORLD = preload("res://world.gd")
const VILLAGE = preload("res://hunt/village.gd")
const MANOR = preload("res://hunt/manor.gd")
const ATLAS = preload("res://hunt/atlas.gd")
const FILE = "user://chasse"
const SAVE_VERSION = 1
const MAX_SAVE = 65536
const PACE = 0.3               # une nuit dure environ 6 min 40 s
const SCARE_COOLDOWN = 4.0
const SPECIES = preload("res://models.gd").SPECIES

var world = WORLD.new()
var player = preload("res://player.gd").new()
var air = preload("res://atmosphere.gd").new()
var ui = preload("res://ui.gd").new()
var lair = preload("res://lair/lair.tscn").instantiate()
var village = VILLAGE.new()
var manor = MANOR.new()
## Ambiance d'horreur (vignette, cœur des proies, bruits lointains, nuits plus noires).
var dread = preload("res://hunt/dread.gd").new()
## Veilleurs à lanterne (rondes, fouilles, tocsin).
var watch = preload("res://hunt/watch.gd").new()
## Ralenti de la mise à mort (désactivé avec « Mouvement réduit »).
const FINISHER_SCALE := 0.3
const FINISHER_TIME := 0.5
var alert := 0.0
var nights := 0
var kills := 0
var species := 0                # créature choisie à l'écran titre
var generation := 0
var ready_to_save := false
var dirty := false
var cooldown := 0.0
var was_phase := ""
var _noise_t := 0.0
var _poll := 0.0
var _save_t := 0.0
var _flash: ColorRect

func _ready() -> void:
	world.manor_site = true
	add_child(world)
	manor.name = "Manoir"
	add_child(manor)
	lair.name = "Lair"
	lair.position = WORLD.LAIR
	lair.rotation.y = WORLD.LAIR_YAW
	add_child(lair)
	player.name = "Player"
	player.monster = true
	player.position = lair_door()
	add_child(player)
	player.landed.connect(_on_landed)
	air.name = "Atmosphere"
	air.pace = PACE
	add_child(air)
	village.name = "Village"
	village.player = player
	village.manor = manor
	village.air = air
	watch.name = "Veilleurs"
	watch.village = village
	village.watch = watch
	village.add_child(watch)
	add_child(village)
	ui.player = player
	ui.controls = [["Agir", "interact", false], ["Muer", "transform", false], ["Effrayer", "power", false], ["Attaquer", "attack", true], ["Sauter", "jump", false]]
	ui.texts = {
		"file": "DOSSIER    002     /     LA CHASSE",
		"tagline": "Les fenêtres sont allumées.\nIls ne savent pas que tu regardes.",
		"enter": "Entrer dans la nuit",
		"targets": "",
		"goal": "",
		"site": "○ Habitée ● Vide",
		"help": "Rôde sans te faire voir. Une porte se pousse en silence ; verrouillée, elle s'enfonce, mais tout le quartier l'entend. Effrayer fige de terreur ceux qui t'entendent à travers les murs. Frappe par-derrière ou dans leur sommeil : un habitant qui te fait face a le temps de crier. Le jour, reprends visage humain ou dors au repaire. Au bout de la grand-rue, le manoir des Verne : six personnes y vivent sur deux étages, dînent ensemble à la tombée de la nuit et dorment en haut. Sous la maison, une cave où personne n'entend rien ; sous le toit, un grenier où les enfants se cachent. Six créatures au choix, sur l'écran titre ou dans la pause (Créature suivante), chacune avec sa vitesse, son saut, son bruit, sa terreur et son allonge. Sauter : bouton Sauter (ou Espace) ; une lourde retombée s'entend.",
	}
	ui.action.connect(action)
	ui.atlas = func(c: Control, side: float): ATLAS.draw(c, side, self)
	ui.texts["legend"] = ATLAS.legend()
	dread.name = "Epouvante"
	dread.hunt = self
	add_child(dread)
	_creature_text()
	add_child(ui)
	_flash = ColorRect.new()
	_flash.color = Color(0.45, 0.0, 0.0, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil := CanvasLayer.new()
	veil.layer = 15
	veil.add_child(_flash)
	add_child(veil)
	village.alarm.connect(_on_alarm)
	village.killed.connect(_on_killed)
	watch.tocsin.connect(_on_tocsin)
	village.discovered.connect(func(id, body): ui.toast("%s découvre le corps de %s." % [village.name_of(id), village.name_of(body)]))
	village.changed.connect(func(): dirty = true)
	restore()
	was_phase = village.phase()
	ready_to_save = true
	refresh()

func _creature_text() -> void:
	ui.texts["creature"] = "Créature   /   " + SPECIES[species]["name"]

func set_species(k: int) -> void:
	species = posmod(k, SPECIES.size())
	player.set_species(species)
	village.reach = SPECIES[species]["reach"]
	_creature_text()

func _on_landed(impact: float) -> void:
	## Retomber lourdement fait trembler le plancher : les habitants proches l'entendent.
	if impact < 6.0:
		return
	player.shake = maxf(player.shake, minf(0.35, impact * 0.03))
	air.effect("wood" if village.inside(player.global_position) >= 0 else "step", player.global_position)
	if player.monster:
		village.noise(player.global_position, (1.5 + impact * 0.35) * float(SPECIES[species]["noise"]))

func lair_door() -> Vector3:
	return WORLD.LAIR + Basis(Vector3.UP, WORLD.LAIR_YAW) * Vector3(0, 0.2, WORLD.LAIR_CLEAR - 2.0)

func clock_text() -> String:
	var h := fposmod(18.0 + air.clock / 10.0, 24.0)
	return "%02d h %02d" % [int(h), int(fmod(h, 1.0) * 60.0)]

func _process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	# Le sang sèche lentement sur la créature.
	if player.model.gore > 0.0:
		player.model.gore = maxf(0.0, player.model.gore - dt * 0.004)
	_flash.color.a = move_toward(_flash.color.a, 0.0, dt * 0.9)
	var ph: String = village.phase()
	if ph != was_phase:
		_phase_changed(was_phase, ph)
		was_phase = ph
	# Bruit de pas de la créature : marcher doucement (manette à moitié poussée) reste silencieux.
	_noise_t -= dt
	if _noise_t <= 0.0 and player.monster:
		_noise_t = 0.4
		var speed: float = Vector3(player.velocity.x, 0, player.velocity.z).length()
		if speed > 4.6:
			village.noise(player.global_position, 7.0)
		elif speed > 2.6:
			village.noise(player.global_position, 3.2)
	if ph == "day":
		alert = maxf(0.0, alert - dt * 0.05)
	village.alert = alert
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.25
		refresh()
	_save_t += dt
	if _save_t > 20.0 or dirty:
		_save_t = 0.0
		save_game()

func _phase_changed(before: String, now: String) -> void:
	if now == "evening":
		nights += 1
		ui.note("La nuit tombe sur Val-des-Cendres.")
	if now == "day":
		var found: Array = village.dawn()
		if not found.is_empty():
			alert = minf(100.0, alert + 12.0 * found.size())
			ui.note("Au matin, on découvre %d corps. Le village a peur." % found.size())
	else:
		village.update_routine()
	dirty = true

func _on_alarm(id: int, _pos: Vector3) -> void:
	alert = minf(100.0, alert + 20.0)
	ui.toast("%s hurle. Les fenêtres s'allument." % village.residents[id]["name"])
	dirty = true

func _on_tocsin(id: int, _pos: Vector3) -> void:
	alert = minf(100.0, alert + 25.0)
	ui.toast("%s sonne le tocsin ! Tout le village s'éveille." % village.name_of(id))
	dread.play_far("bell", Vector3(0, 12, -45))
	dirty = true

func _on_killed(_id: int) -> void:
	kills += 1
	dread.sting()
	# Gore : la créature se couvre de sang, ralenti bref et giclée à l'écran.
	player.model.bloody(minf(1.0, player.model.gore + 0.45))
	player.shake = maxf(player.shake, 0.4)
	dread.splat = 1.0
	if not ui.calm and Engine.time_scale > FINISHER_SCALE:
		Engine.time_scale = FINISHER_SCALE
		get_tree().create_timer(FINISHER_TIME, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	_flash.color.a = 0.55
	if village.alive() == 0:
		ui.ending("Le village est vide", "Plus une lampe, plus une voix. Val-des-Cendres n'est plus qu'une rangée de fenêtres noires où ton reflet attend la prochaine nuit.")
	dirty = true

func action(id: String) -> void:
	if not ready_to_save:
		return
	match id:
		"interact":
			if lair.is_inside(player.global_position) and village.phase() == "day":
				air.clock = ceilf(air.clock / 240.0) * 240.0
				village.update_routine(true)
				ui.toast("Tu dors au creux des racines jusqu'au soir.")
			elif not village.carried.is_empty():
				var put: Dictionary = village.drop()
				player.burden = 1.0
				ui.toast("Tu lâches le corps de %s.%s" % [put["name"], " Personne ne le trouvera ici." if village.hidden_spot(put["pos"]) else ""])
			else:
				var said: String = village.use_door(player.global_position, player.monster)
				if said == "" and player.monster:
					var body: Dictionary = village.body_near(player.global_position)
					if not body.is_empty():
						village.carry(body)
						player.burden = 0.62
						said = "Tu traînes le corps de %s. Cache-le dans les bois ou à la cave." % body["name"]
				if said == "":
					said = "Rien à faire ici."
				ui.toast(said)
		"transform":
			if not village.carried.is_empty():
				village.drop()
				player.burden = 1.0
			player.monster = not player.monster
			air.effect("transform", player.global_position)
			# Muer sous les yeux de quelqu'un, c'est se trahir.
			village.noise(player.global_position, 2.5)
		"power":
			if not player.monster:
				ui.toast("Mue pour effrayer.")
				return
			if cooldown > 0.0:
				return
			cooldown = SCARE_COOLDOWN
			air.effect("whisper", player.global_position)
			var hit: Array = village.scare(player.global_position, SPECIES[species]["scare"])
			var frozen := 0
			for i in hit:
				if village.residents[i]["state"] == "cower":
					frozen += 1
			if hit.is_empty():
				ui.toast("Ton murmure se perd dans le bois.")
			elif frozen > 0:
				ui.toast("%d %s de terreur." % [frozen, "se figent" if frozen > 1 else "se fige"])
			else:
				ui.toast("Quelqu'un frissonne derrière le mur.")
		"attack":
			if not player.monster:
				ui.toast("Mue pour attaquer.")
				return
			var hit: Dictionary = village.attack(player.global_position)
			if hit.is_empty():
				ui.toast("Personne à portée.")
			else:
				player.model.pulse()
				ui.toast(hit["name"] + (" a eu le temps de crier." if hit["screamed"] else " n'a pas eu le temps de crier."))
		"jump":
			player.jump()
			return
		"creature":
			# Écran titre ou pause : on passe à la créature suivante, présentée par sa propre phrase.
			var in_game: bool = ui.page == "pause"
			set_species(species + 1)
			player.monster = true
			ui.texts["tagline"] = SPECIES[species]["text"]
			ui.redraw()
			if in_game:
				# La mue d'une forme à l'autre s'entend : les os craquent.
				air.effect("transform", player.global_position)
				village.noise(player.global_position, 2.5)
				ui.toast("Tu deviens " + SPECIES[species]["name"] + ".")
			dirty = true
			return
		"save":
			if save_game():
				ui.toast("Chasse sauvegardée.")
			return
		"reset":
			village.reset()
			alert = 0.0
			nights = 0
			kills = 0
			air.clock = 0.0
			player.monster = true
			player.position = lair_door()
		_:
			return
	refresh()
	dirty = true

func refresh() -> void:
	var stats := "%s · Nuit %d · %s" % ["Créature" if player.monster else "Humain", maxi(1, nights), clock_text()]
	if cooldown > 0.0:
		stats += " · %.0f s" % ceilf(cooldown)
	var objective := "Habitants %d/%d · Alerte %d %%" % [village.alive(), village.residents.size(), roundi(alert)]
	var watch: float = village.watched()
	var context: String = village.prompt_at(player.global_position, player.monster)
	if watch > 0.05:
		context = "On te regarde… %d %%" % roundi(watch * 100.0)
	elif context == "" and lair.is_inside(player.global_position) and village.phase() == "day":
		context = "Repaire · Porte pour dormir jusqu'au soir"
	elif context == "" and village.phase() == "day" and player.monster:
		context = "Il fait jour : on te verra de loin."
	if context != "":
		objective += "\n" + context
	var journal := "Registre de chasse · nuit %d\nHabitants %d/%d · alerte %d %%\n" % [maxi(1, nights), village.alive(), village.residents.size(), roundi(alert)]
	var houses := []
	for h in village.frames.size():
		var n: int = village.house_alive(h)
		journal += "\n%s · %s" % [village.house_name(h), ("%d %s" % [n, "habitants" if n > 1 else "habitant"]) if n > 0 else "vide"]
		houses.append([village.frames[h].origin, n == 0])
	ui.status(objective, stats, journal)
	ui.track(player.global_position, [], WORLD.LAIR, houses)

# --- Sauvegarde : deux emplacements, somme de contrôle, plus récent valide ----------

func save_game() -> bool:
	dirty = false
	var state := {"v": SAVE_VERSION, "gen": generation + 1, "clock": air.clock, "alert": alert, "nights": nights, "kills": kills,
		"monster": player.monster, "species": species, "x": player.position.x, "z": player.position.z, "village": village.serialize_state()}
	var f := FileAccess.open(FILE + str((generation + 1) % 2), FileAccess.WRITE)
	if f == null:
		return false
	var data := JSON.stringify(state)
	f.store_line(data.sha256_text())
	f.store_string(data)
	f.flush()
	if f.get_error() != OK:
		return false
	generation += 1
	return true

func read_slot(slot: int) -> Dictionary:
	var f := FileAccess.open(FILE + str(slot), FileAccess.READ)
	if f == null or f.get_length() > MAX_SAVE:
		return {}
	var sum := f.get_line()
	var data := f.get_as_text().substr(sum.length() + 1)
	if data.sha256_text() != sum:
		return {}
	var parsed = JSON.parse_string(data)
	if not parsed is Dictionary or parsed.get("v") != SAVE_VERSION:
		return {}
	for k in ["gen", "clock", "alert", "nights", "kills", "x", "z"]:
		var x = parsed.get(k)
		if not (x is float or x is int) or not is_finite(float(x)):
			return {}
	return parsed

func restore() -> void:
	var best := {}
	for slot in 2:
		var s := read_slot(slot)
		if not s.is_empty() and (best.is_empty() or s["gen"] > best["gen"]):
			best = s
	if best.is_empty():
		return
	generation = int(best["gen"])
	air.clock = fposmod(best["clock"], 240.0 * 1000.0)
	alert = clampf(best["alert"], 0.0, 100.0)
	nights = clampi(int(best["nights"]), 0, 100000)
	if absf(best["x"]) < 55 and absf(best["z"]) < 55:
		player.position = Vector3(best["x"], 0.2, best["z"])
	if best.get("monster") is bool:
		player.monster = best["monster"]
	var sp = best.get("species")
	if (sp is float or sp is int) and int(sp) >= 0 and int(sp) < SPECIES.size():
		set_species(int(sp))
	village.alert = alert
	village.restore_state(best.get("village"))
	kills = village.residents.size() - village.alive()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and ready_to_save:
		save_game()
