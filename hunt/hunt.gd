extends Node3D
## Chasse libre (Claude Inter, choix de Julien du 2026-12-05) : la créature rôde dans Val-des-Cendres.
## Aucun objectif guidé : 28 habitants dans 16 maisons, nuits plus longues, alerte du village.
const WORLD = preload("res://world.gd")
const REAL = preload("res://hunt/real.gd")
const SURFACE = preload("res://kit/surface.gd")
const OUTSKIRTS = preload("res://hunt/outskirts.gd")
const HAUNTS = preload("res://hunt/haunts.gd")
const FARLANDS = preload("res://hunt/farlands.gd")
const VILLAGE = preload("res://hunt/village.gd")
const MANOR = preload("res://hunt/manor.gd")
const ATLAS = preload("res://hunt/atlas.gd")
const TOWN = preload("res://hunt/town.gd")
const STORY = preload("res://hunt/story.gd")
const GORE = preload("res://hunt/gore.gd")
const AVATAR = preload("res://models.gd")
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
var lumieres = preload("res://kit/lumieres.gd").new()
var hunters = preload("res://hunt/hunters.gd").new()
var giant = preload("res://hunt/giant.gd").new()
var fireflies: CPUParticles3D
var haunts: Node3D
var lore = preload("res://hunt/lore.gd").new()
## v9 (Claude Inter) : ville de Saint-Gral, faune, herbe, campagne en chapitres, faim.
var town = TOWN.new()
var fauna = preload("res://hunt/fauna.gd").new()
var grass = preload("res://hunt/nature.gd").new()
var story = STORY.new()
## Faim de la créature (0 à 100) : monte avec le temps, baisse quand elle dévore. Pleine, elle ronge la vie.
const HUNGER_RATE := 0.3
var hunger := 0.0
var _hunger_warned := false
var _drip_t := 0.0
var _drips: Array = []
## Vie de la créature (Claude Inter) : balles des chasseurs, main du Grand Noyé. À zéro, elle s'effondre
## et se réveille au repaire. Se refait lentement, vite au repaire.
const MAX_HP := 100.0
var hp := MAX_HP
var _hurt_t := 99.0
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
	world.wide = true
	world.skin = SURFACE
	world.extra = func(w): OUTSKIRTS.build(w); TOWN.build(w); FARLANDS.build(w); REAL.groves(w)
	add_child(world)
	REAL.apply(world)
	SURFACE.dress_ground(world)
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
	player.camera.far = 135.0
	player.landed.connect(_on_landed)
	air.name = "Atmosphere"
	air.pace = PACE
	air.real = true
	add_child(air)
	village.name = "Village"
	village.player = player
	village.manor = manor
	village.air = air
	watch.name = "Veilleurs"
	watch.village = village
	village.watch = watch
	village.add_child(watch)
	hunters.name = "Chasseurs"
	hunters.village = village
	hunters.hunt = self
	village.hunters = hunters
	village.add_child(hunters)
	town.name = "SaintGral"
	town.village = village
	town.hunt = self
	village.groups.append(town)
	village.add_child(town)
	add_child(village)
	fauna.name = "Faune"
	fauna.hunt = self
	fauna.village = village
	add_child(fauna)
	fauna.slain.connect(_on_beast_slain)
	grass.follow = player
	add_child(grass)
	story.hunt = self
	giant.name = "GrandNoye"
	giant.hunt = self
	add_child(giant)
	_make_fireflies()
	lumieres.name = "Lumieres"
	add_child(lumieres)
	lumieres.gather(self)
	ui.player = player
	ui.controls = [["Agir", "interact", false], ["Muer", "transform", false], ["Effrayer", "power", false], ["Attaquer", "attack", true], ["Sauter", "jump", false]]
	ui.texts = {
		"file": "DOSSIER    002     /     LA CHASSE",
		"tagline": "Les fenêtres sont allumées.\nIls ne savent pas que tu regardes.",
		"enter": "Entrer dans la nuit",
		"targets": "",
		"goal": "",
		"site": "○ Habitée ● Vide",
		"help": "Rôde sans te faire voir. Une porte se pousse en silence ; verrouillée, elle s'enfonce, mais tout le quartier l'entend. Effrayer fige de terreur ceux qui t'entendent à travers les murs. Frappe par-derrière ou dans leur sommeil : un habitant qui te fait face a le temps de crier. Le jour, reprends visage humain ou dors au repaire. Au bout de la grand-rue, le manoir des Verne : six personnes y vivent sur deux étages, dînent ensemble à la tombée de la nuit et dorment en haut. Sous la maison, une cave où personne n'entend rien ; sous le toit, un grenier où l'on se cache mal. Huit créatures au choix, sur l'écran titre ou dans la pause (Créature suivante), chacune avec sa vitesse, son saut, son bruit, sa terreur et son allonge. Sauter : bouton Sauter (ou Espace) ; une lourde retombée s'entend. Au-delà du bourg : le cimetière et la crypte des Verne, le déversoir, le moulin noyé, Cendres-le-Bas englouti, le camp de l'Ordre et la fosse du Grand Noyé. Dix pages racontent ce qui s'est passé en 1887 : Agir pour les lire. La nuit, le Grand Noyé marche dans les bois ; s'il te voit, fuis ou cache-toi dans une maison. Les chasseurs de l'Ordre battent la forêt à la torche et marchent sur le bourg quand l'alerte monte : leurs balles te blessent. À zéro de vie, tu te réveilles au repaire. Ton but : suivre les huit chapitres affichés en haut de l'écran jusqu'à la fin. La faim monte sans cesse : Attaquer un corps ou une bête abattue pour le dévorer ; affamé, tu ne guéris plus et tu finis par perdre ta vie. Le Val est immense : à l'est, la ville fortifiée de Saint-Gral, ses passants, sa cathédrale et ses gardes armés ; au nord, les hautes herbes et les cerfs ; au sud, les bois profonds, les sangliers qui chargent et les loups qui chassent la nuit ; à l'ouest, la rivière La Vive et son pont. Aux confins du Val, huit lieux gardent un écho de ton passé : l'abbaye de Roc-Noir, le sanatorium, la ferme des Aubrac, la halte et son train, la foire Barnave, la mine, le marais des Pendus et ta propre maison au bord de la Vive. De nuit, tu n'y es plus le seul monstre. La carte suit ta position. Au réglage Résolution 3D le plus bas, l'herbe disparaît pour les téléphones modestes.",
	}
	ui.action.connect(action)
	ui.atlas = func(c: Control, side: float): ATLAS.draw(c, side, self)
	ui.texts["legend"] = ATLAS.legend()
	dread.name = "Epouvante"
	dread.hunt = self
	add_child(dread)
	_creature_text()
	add_child(ui)
	lore.name = "Lore"
	lore.hunt = self
	add_child(lore)
	air.footing = footing
	haunts = HAUNTS.new()
	haunts.hunt = self
	add_child(haunts)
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

func footing(p: Vector3) -> String:
	## Son des pas selon le sol : bois des maisons et du pont, pierre de la ville et des ruines, eau, terre.
	if village.inside(p) >= 0 or p.y > 0.35:
		return "wood"
	if absf(p.x - WORLD.river_x(p.z)) < 5.0:
		return "wood" if absf(p.z) < 2.3 else "puddle"
	var zone: String = haunts.place_at(p) if haunts else ""
	if zone == "Marais des Pendus" or Vector2(p.x - 26.0, p.z - 90.0).length() < 14.0:
		return "puddle"
	if WORLD.in_town(p, 0.0) or (zone in ["Abbaye de Roc-Noir", "Sanatorium Sainte-Agathe"] and Vector2(p.x - WORLD.ZONES[zone][0].x, p.z - WORLD.ZONES[zone][0].z).length() < 14.0):
		return "stone"
	return "heavy" if player.monster and species in [3, 4, 7] else "step"

func lair_door() -> Vector3:
	return WORLD.LAIR + Basis(Vector3.UP, WORLD.LAIR_YAW) * Vector3(0, 0.2, WORLD.LAIR_CLEAR + 3.6)      # assez loin pour que la caméra soit sortie des racines

func clock_text() -> String:
	var h := fposmod(18.0 + air.clock / 10.0, 24.0)
	return "%02d h %02d" % [int(h), int(fmod(h, 1.0) * 60.0)]

func _process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	# Lucioles : elles suivent la créature, seulement la nuit et loin des maisons éclairées.
	if fireflies:
		fireflies.global_position = player.global_position
		fireflies.emitting = air.night > 0.5
	# Prologue animé au premier lancement (pas pendant les tests sans écran).
	if not lore.seen and not lore.playing and ui.page == "play" and DisplayServer.get_name() != "headless":
		lore.play()
	# Le sang sèche lentement sur la créature.
	if player.model.gore > 0.0:
		player.model.gore = maxf(0.0, player.model.gore - dt * 0.004)
	_flash.color.a = move_toward(_flash.color.a, 0.0, dt * 0.9)
	_hurt_t += dt
	_feed_tick(dt)
	if _hurt_t > 6.0 and hp < MAX_HP and hunger < 70.0:
		hp = minf(MAX_HP, hp + dt * (8.0 if lair.is_inside(player.global_position) else 1.5))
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
		if story.update():
			dirty = true
		# Herbe coupée au réglage « Résolution 3D » le plus bas (téléphones modestes).
		grass.visible = ui.quality > 0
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
		fauna.dawn()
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

func hurt(amount: float, reason: String) -> void:
	## Blessure de la créature : éclair rouge, secousse, sang à l'écran ; à zéro, elle s'effondre.
	if not ready_to_save or hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_hurt_t = 0.0
	_flash.color.a = maxf(_flash.color.a, 0.5)
	player.shake = maxf(player.shake, 0.45)
	dread.splat = maxf(dread.splat, 0.7)
	ui.toast("%s  (vie %d)" % [reason, roundi(hp)])
	if hp <= 0.0:
		collapse()
	dirty = true

func collapse() -> void:
	if not village.carried.is_empty():
		village.drop()
		player.burden = 1.0
	hp = MAX_HP
	_hurt_t = 99.0
	player.position = lair_door()
	if player is CharacterBody3D:
		player.velocity = Vector3.ZERO
	alert = maxf(0.0, alert - 10.0)
	_flash.color.a = 0.9
	ui.note("Tu t'effondres. Tu te réveilles au repaire, la gueule pleine de terre et de sang.")

func gunshot(at: Vector3) -> void:
	dread.play_at("shot", at, 4.0)
	alert = minf(100.0, alert + 2.0)

func giant_seen() -> void:
	ui.toast("Le Grand Noyé t'a vu. Fuis, ou cache-toi dans une maison.")
	dread.pulse = 1.0

func _on_killed(id: int) -> void:
	kills += 1
	# v9 : un bras arraché qui vole, un jet de sang par saccades.
	for b in village.bodies():
		if b["id"] == id:
			var m = b["model"]
			var away: Vector3 = (b["pos"] as Vector3) - player.global_position
			GORE.dismember(village, b["pos"], away, 4000 + id, m.human)
			GORE.geyser(village, (b["pos"] as Vector3) + Vector3.UP * 0.35)
			break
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
			var pg: int = lore.page_near(player.global_position)
			if pg >= 0 and village.carried.is_empty():
				lore.read(pg)
			elif lore.echo_near(player.global_position) >= 0 and village.carried.is_empty():
				lore.read_echo(lore.echo_near(player.global_position))
			elif lair.is_inside(player.global_position) and village.phase() == "day":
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
			player.model.cry()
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
			dread.snarl()
			var hit: Dictionary = village.attack(player.global_position)
			if hit.is_empty():
				hit = fauna.attack(player.global_position, village.reach)
				if not hit.is_empty():
					player.model.pulse()
					ui.toast("Tu abats %s. Attaquer encore pour le dévorer." % ("le " + hit["name"].to_lower() if hit["kind"] != "biche" else "la biche"))
					return
			if hit.is_empty():
				if not devour():
					player.model.pulse()   # le coup part dans le vide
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
			hp = MAX_HP
			hunger = 0.0
			story = STORY.new()
			story.hunt = self
			fauna.reset()
			giant.reset()
			air.clock = 0.0
			player.monster = true
			player.position = lair_door()
		_:
			return
	refresh()
	dirty = true

func refresh() -> void:
	var stats := "%s · Nuit %d · %s · Vie %d · Faim %d %%" % ["Créature" if player.monster else "Humain", maxi(1, nights), clock_text(), roundi(hp), roundi(hunger)]
	if cooldown > 0.0:
		stats += " · %.0f s" % ceilf(cooldown)
	var objective := "%s\nAlerte %d %%" % [story.line(), roundi(alert)]
	var watch: float = village.watched()
	var context: String = village.prompt_at(player.global_position, player.monster)
	if context == "" and player.monster:
		context = _hunt_prompt()
	if watch > 0.05:
		context = "On te regarde… %d %%" % roundi(watch * 100.0)
	elif context == "" and lair.is_inside(player.global_position) and village.phase() == "day":
		context = "Repaire · Porte pour dormir jusqu'au soir"
	elif context == "" and village.phase() == "day" and player.monster:
		context = "Il fait jour : on te verra de loin."
	if context == "":
		context = lore.prompt(player.global_position)
	if context != "":
		objective += " · " + context
	var journal := "Registre de chasse · nuit %d\nHabitants %d/%d · alerte %d %%\n" % [maxi(1, nights), village.alive(), village.residents.size(), roundi(alert)]
	var houses := []
	for h in village.frames.size():
		var n: int = village.house_alive(h)
		journal += "\n%s · %s" % [village.house_name(h), ("%d %s" % [n, "habitants" if n > 1 else "habitant"]) if n > 0 else "vide"]
		houses.append([village.frames[h].origin, n == 0])
	journal += story.journal()
	journal += "\nSaint-Gral : %d / %d en vie · Bêtes dans la forêt : %d" % [town.alive(), town.list.size(), fauna.alive()]
	journal += lore.journal()
	ui.status(objective, stats, journal)
	ui.track(player.global_position, [], WORLD.LAIR, houses)

# --- Sauvegarde : deux emplacements, somme de contrôle, plus récent valide ----------

func save_game() -> bool:
	dirty = false
	var state := {"v": SAVE_VERSION, "gen": generation + 1, "clock": air.clock, "alert": alert, "nights": nights, "kills": kills,
		"monster": player.monster, "species": species, "x": player.position.x, "z": player.position.z, "village": village.serialize_state(),
		"lore": lore.serialize(), "story": story.serialize(), "hunger": hunger}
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
	if absf(best["x"]) < WORLD.WIDE_EDGE - 1.0 and absf(best["z"]) < WORLD.WIDE_EDGE - 1.0:
		player.position = Vector3(best["x"], 0.2, best["z"])
	if best.get("monster") is bool:
		player.monster = best["monster"]
	lore.restore(best.get("lore"))
	story.restore(best.get("story"))
	var hg = best.get("hunger")
	if (hg is float or hg is int) and is_finite(float(hg)):
		hunger = clampf(float(hg), 0.0, 100.0)
	var sp = best.get("species")
	if (sp is float or sp is int) and int(sp) >= 0 and int(sp) < SPECIES.size():
		set_species(int(sp))
	village.alert = alert
	village.restore_state(best.get("village"))
	# Les morts de Saint-Gral et de la forêt comptent aussi : le total sauvegardé fait foi.
	kills = maxi(village.residents.size() - village.alive(), clampi(int(best["kills"]), 0, 100000))

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and ready_to_save:
		save_game()

func _make_fireflies() -> void:
	## Vie nocturne (Claude Inter) : un seul nuage de particules, un seul appel de dessin.
	fireflies = CPUParticles3D.new()
	fireflies.name = "Lucioles"
	fireflies.amount = 40
	fireflies.lifetime = 6.0
	fireflies.preprocess = 3.0
	fireflies.local_coords = false
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(11, 1.2, 11)
	fireflies.direction = Vector3.UP
	fireflies.spread = 180.0
	fireflies.gravity = Vector3.ZERO
	fireflies.initial_velocity_min = 0.1
	fireflies.initial_velocity_max = 0.35
	fireflies.orbit_velocity_min = -0.05
	fireflies.orbit_velocity_max = 0.05
	var fade := Gradient.new()
	fade.set_color(0, Color(0.7, 1.0, 0.4, 0.0))
	fade.set_color(1, Color(0.7, 1.0, 0.4, 0.0))
	for k in 4:
		var at := 0.12 + k * 0.22
		fade.add_point(at, Color(0.72, 1.0, 0.36, 0.05))
		fade.add_point(at + 0.05, Color(0.78, 1.0, 0.42, 1.0))
		fade.add_point(at + 0.13, Color(0.7, 0.95, 0.34, 0.35))
	fireflies.color_ramp = fade
	var dot := QuadMesh.new()
	dot.size = Vector2(0.15, 0.15)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# Halo rond : un point vif et sa lueur, jamais un carré.
	var halo := GradientTexture2D.new()
	halo.width = 32
	halo.height = 32
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(0.5, 0.02)
	var ring := Gradient.new()
	ring.set_color(0, Color(1, 1, 1, 1))
	ring.set_color(1, Color(1, 1, 1, 0))
	ring.add_point(0.14, Color(1, 1, 1, 0.9))
	ring.add_point(0.3, Color(1, 1, 1, 0.22))
	halo.gradient = ring
	m.albedo_texture = halo
	m.disable_receive_shadows = true
	dot.material = m
	fireflies.mesh = dot
	fireflies.position = Vector3(0, 1.0, 0)
	fireflies.emitting = false
	add_child(fireflies)

# --- v9 : chasse, faim, festin -------------------------------------------------------------------------------

func _hunt_prompt() -> String:
	## Une bête à portée, ou un corps à dévorer.
	var a: Dictionary = fauna.victim(player.global_position, village.reach)
	if not a.is_empty():
		return "%s · %s · Attaquer" % [a["name"], fauna.doing(a)]
	if not village.carried.is_empty():
		return ""
	var c: Dictionary = fauna.carcass_near(player.global_position)
	if not c.is_empty():
		return "Carcasse de %s · Attaquer pour dévorer" % c["name"].to_lower()
	var b: Dictionary = village.body_near(player.global_position)
	if not b.is_empty() and not b.get("eaten", false):
		return "Corps de %s · Attaquer pour dévorer · Agir pour traîner" % b["name"]
	return ""

func devour() -> bool:
	## Festin : la créature plonge la gueule dans une carcasse ou un corps. Rend de la vie, apaise la faim.
	var at: Vector3 = player.global_position
	var food := 0.0
	var heal := 0.0
	var what := ""
	var spot := Vector3.ZERO
	var parent: Node3D = village
	var salt := 0
	var c: Dictionary = fauna.carcass_near(at)
	if not c.is_empty():
		var f: Array = fauna.food(c)
		food = f[0]
		heal = f[1]
		c["eaten"] = true
		spot = c["pos"]
		what = ("le " + c["name"].to_lower()) if c["kind"] != "biche" else "la biche"
		salt = c["id"] * 31
		if c["blood"] != null and is_instance_valid(c["blood"]):
			parent = c["blood"]
		story.eaten_beasts += 1
	else:
		var b: Dictionary = village.body_near(at)
		if b.is_empty() or b.get("eaten", false) or not village.carried.is_empty():
			return false
		b["eaten"] = true
		food = 60.0
		heal = 35.0
		spot = b["pos"]
		what = b["name"]
		salt = b["id"] * 37 + 11
		if b["blood"] != null and is_instance_valid(b["blood"]):
			parent = b["blood"]
		b["model"].bloody(1.0)
		story.eaten_men += 1
		# Un festin s'entend : les proches se réveillent.
		village.noise(spot, 6.0)
	hunger = maxf(0.0, hunger - food)
	_hunger_warned = false
	hp = minf(MAX_HP, hp + heal)
	GORE.entrails(parent, Vector3(spot.x, maxf(0.0, spot.y - 0.1), spot.z), salt)
	GORE.burst(village, spot + Vector3.UP * 0.4, Vector3.UP)
	GORE.burst(village, spot + Vector3.UP * 0.3, at - spot)
	player.model.bloody(1.0)
	player.model.pulse()
	player.shake = maxf(player.shake, 0.3)
	dread.splat = 1.0
	dread.rattle()
	air.effect("eat", spot)
	ui.toast("Tu dévores %s. Vie %d · Faim %d %%" % [what, roundi(hp), roundi(hunger)])
	if story.update():
		pass
	dirty = true
	refresh()
	return true

func _on_beast_slain(_id: int, _kind: String) -> void:
	dread.sting()
	player.model.bloody(minf(1.0, player.model.gore + 0.3))
	player.shake = maxf(player.shake, 0.3)
	dread.splat = maxf(dread.splat, 0.6)

func _feed_tick(dt: float) -> void:
	if not player.monster or lore.playing:
		return
	hunger = minf(100.0, hunger + dt * HUNGER_RATE)
	if hunger >= 75.0 and not _hunger_warned:
		_hunger_warned = true
		ui.toast("La faim te tord le ventre. Chasse, ou elle te rongera.")
	if hunger >= 100.0:
		hp = maxf(1.0, hp - dt * 0.8)
	# Blessée, la créature laisse une traînée de sang derrière elle.
	_drip_t -= dt
	if hp < 45.0 and _drip_t <= 0.0 and Vector3(player.velocity.x, 0, player.velocity.z).length() > 1.0:
		_drip_t = 0.35
		var mark: Node3D = GORE.footprint(village, player.global_position, player.yaw, _drips.size() % 2 == 0, 1.0)
		mark.scale = Vector3(0.6, 1, 0.5)
		_drips.append(mark)
		if _drips.size() > 50:
			var old = _drips.pop_front()
			if is_instance_valid(old):
				old.queue_free()
