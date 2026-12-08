extends Node3D
## LE CIEL EST BAS · Chapitre 1 « La fête des voisins ».
## Assemble le quartier, les règles (caméras, passages, boucle), les habitants, l'interface et
## la sauvegarde, puis pilote le chapitre : séquences, Nora, plans des habitants, fins.
## Les règles vivent dans ciel/rules, la mémoire des habitants dans ciel/people/memory.gd,
## les textes dans ciel/narrative/lines_fr.gd.
const Tuning = preload("res://ciel/core/tuning.gd")
const Story = preload("res://ciel/core/story.gd")
const SaveStore = preload("res://ciel/core/save_store.gd")
const Settings = preload("res://ciel/core/settings.gd")
const Memory = preload("res://ciel/people/memory.gd")
const Nav = preload("res://ciel/people/nav.gd")
const Resident = preload("res://ciel/people/resident.gd")
const Dialogue = preload("res://ciel/narrative/dialogue.gd")
const Lines = preload("res://ciel/narrative/lines_fr.gd")
const Quartier = preload("res://ciel/world/quartier.gd")
const Anomalies = preload("res://ciel/world/anomalies.gd")
const PortalView = preload("res://ciel/world/portal_view.gd")
const Interactable = preload("res://ciel/world/interactable.gd")
const Surveillance = preload("res://ciel/rules/surveillance.gd")
const SCam = preload("res://ciel/rules/surveillance_camera.gd")
const Passage = preload("res://ciel/rules/passage.gd")
const Player = preload("res://ciel/player/player.gd")
const Hud = preload("res://ciel/ui/hud.gd")
const Sfx = preload("res://ciel/audio/sfx.gd")
const SkyBox = preload("res://ciel/world/sky.gd")

signal ready_to_play

var settings := Settings.new()
var story := Story.new()
var memory := Memory.new()
var dialogue := Dialogue.new()
var saves := SaveStore.new()
var nav := Nav.new()
var world := Quartier.new()
var surv := Surveillance.new()
var anomalies := Anomalies.new()
var player := Player.new()
var hud := Hud.new()
var sfx := Sfx.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var residents := {}
var cams := {}
var passages := {}
var portals: Array = []
var state := "loading"            # loading, title, play, dialogue, menu, cutscene
var menu_stack: Array = []
var _plan_t := 0.0
var _save_t := 0.0
var _npc_doors := {}
var _door_locks := {}
var nora_point := ""
var _nora_reported := false
var bernard_away := 0.0
var _dispute_t := 0.0
var elise_wait := -1.0
var _double_t := 0.0
var _talking := ""
var _last_refusal := ""
var _linked_crossed := {}
var _focus_lost := false
var _cutscene := ""
var load_notice := ""

const PASSAGE_POINTS := {"p_lift": "nora_arriere", "p_local": "nora_cour", "p_ciel": "nora_venelle"}
const PASSAGE_ENDS := {"p_lift": ["lift", "froide"], "p_local": ["velos", "local"], "p_ciel": ["service", "dessus"]}
const END_DOORS := {"lift": "ascenseur", "froide": "froide", "velos": "velos", "local": "local", "service": "service", "dessus": "dessus"}

# ================================================================== construction par étapes
func build_steps() -> Array:
	var steps: Array = [_step_base]
	steps.append_array(sfx.build_steps())
	steps.append_array([_step_world, _step_rules, _step_people, _step_finish])
	return steps

func _step_base() -> void:
	settings.load_file()
	add_child(sfx)
	hud.settings = settings
	add_child(hud)
	hud.show_game_ui(false)

func _step_world() -> void:
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f2e5d6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8dccb")
	env.ambient_light_energy = 0.5
	# linéaire : le « filmic » du rendu Compatibility brûle l'herbe au soleil (vérifié en capture)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("efe2d2")
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	add_child(sun)
	# soleil bas de fin d'été, à l'ouest-sud-ouest
	sun.position = Vector3(-80, 40, 30)
	sun.look_at_from_position(Vector3(-80, 40, 30), Vector3(0, 0, 0), Vector3.UP)
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0
	var low: bool = settings.get_value("low_graphics")
	add_child(world)
	world.build(low)
	world.sky.sky_mat.set_shader_parameter("sun_dir", -sun.global_transform.basis.z * -1.0)

func _step_rules() -> void:
	add_child(surv)
	# caméras : id, libellé, position, cible, balayage, phase
	var spec := [
		["cam_hall", "La caméra du hall", Vector3(17.6, 2.7, -6.7), Vector3(14, 1, -14.1), 40.0, 35.0, 0.0],
		["cam_rue", "La caméra de la rue", Vector3(-12.0, 4.3, -4.2), Vector3(-14.5, 1, 6.0), 0.0, 0.0, 0.0],
		["cam_cour", "La caméra de la cour", Vector3(3.0, 3.2, -35.6), Vector3(16, 1, -21.85), 0.0, 0.0, 0.0],
		["cam_toit", "La caméra du toit", Vector3(19.5, 15.2, -20.5), Vector3(11.85, 13, -18), 45.0, 40.0, 3.0],
		["cam_venelle", "La caméra de la venelle", Vector3(-6.6, 4.2, 4.8), Vector3(-1, 1, 25), 45.0, 45.0, 1.5],
	]
	for s in spec:
		var c := SCam.new()
		c.cam_id = s[0]
		c.label = s[1]
		var to: Vector3 = s[3] - s[2]
		var aim := rad_to_deg(atan2(-to.x, -to.z))
		c.yaw_center = aim + s[5]
		c.sweep = s[4]
		c.phase = s[6]
		c.pitch = rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())) * 0.85
		surv.add_child(c)
		c.global_position = s[2]
		_camera_model(c)
		surv.add_camera(c)
		cams[s[0]] = c
	for pid in PASSAGE_ENDS:
		var p := Passage.new()
		p.passage_id = pid
		var e: Array = PASSAGE_ENDS[pid]
		p.width = 1.1 if pid != "p_lift" else 1.15
		surv.add_child(p)
		p.setup(world.ends[e[0]], world.ends[e[1]])
		surv.add_passage(p)
		passages[pid] = p
		p.state_changed.connect(_on_passage_state.bind(pid))
		p.link_failed.connect(_on_link_failed.bind(pid))
		p.traversed.connect(_on_traversed.bind(pid))
		p.track(player)
	for d in world.doors.values():
		_door_locks[d.door_id] = d.locked
		d.say = func(t): hud.say("", t)
		d.opened.connect(func(_b): sfx.play_at("ding" if d.slide else "door", d.global_position + Vector3.UP, -6.0))
	var lift: Node3D = world.doors["ascenseur"]
	lift.auto_close = 6.0
	lift.on_try = _try_lift

func _camera_model(c: Node3D) -> void:
	# boîtier, lentille, petite lampe : la tête pivote avec le balayage (indice visuel)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.2, 0.42)
	body.mesh = bm
	body.material_override = _mat(Color("e8e6e1"))
	body.position = Vector3(0, 0, 0.05)
	c.head.add_child(body)
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.07
	lm.bottom_radius = 0.08
	lm.height = 0.08
	lens.mesh = lm
	lens.material_override = _mat(Color("1d2328"))
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(0, 0, -0.18)
	c.head.add_child(lens)
	var hood := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.28, 0.03, 0.5)
	hood.mesh = hm
	hood.material_override = _mat(Color("d9d6cf"))
	hood.position = Vector3(0, 0.12, 0)
	c.head.add_child(hood)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.06, 0.25, 0.06)
	arm.mesh = am
	arm.material_override = _mat(Color("8a8d91"))
	arm.position = Vector3(0, 0.2, 0)
	c.add_child(arm)
	var motor := sfx.loop_player("motor", c.head, -10.0)
	c.turning.connect(func(m): if m and is_instance_valid(motor) and state == "play": motor.play() else: if is_instance_valid(motor): motor.stop())

static func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	return m

func _step_people() -> void:
	nav.build(world.points, world.nav)
	for id in ["nora", "malik", "elise", "bernard", "gisele", "pujol", "double"]:
		var r := Resident.new()
		r.person_id = id
		r.display_name = Lines.NAMES.get(id, id) if id != "double" else "?"
		r.nav = nav
		add_child(r)
		r.talk.action = func(_p): talk(id)
		residents[id] = r
	residents["double"].talk.enabled = false
	residents["double"].visible = false
	residents["nora"].arrived.connect(_on_nora_arrived)
	residents["nora"].speed = Tuning.NORA_WALK
	# une transmission n'a lieu qu'en face à face (le messager marche jusqu'au destinataire)
	memory.can_meet = func(a, b): return residents.has(a) and residents.has(b) and residents[a].global_position.distance_to(residents[b].global_position) < 2.6

func _step_finish() -> void:
	add_child(player)
	player.step.connect(func(s): sfx.play("step_" + s, -9.0, randf_range(0.92, 1.08)))
	player.looped.connect(_on_looped)
	player.add_to_group("door_blockers")
	hud.player = player
	anomalies.setup(player, world.sky, sfx, sun, env, world.points)
	add_child(anomalies)
	anomalies.observed.connect(_on_observed)
	anomalies.caption.connect(func(k, _p): hud.say("", Lines.CAPTIONS.get(k, "")))
	# vues à travers les seuils reliés
	for pid in PASSAGE_ENDS:
		for i in 2:
			var end_id: String = PASSAGE_ENDS[pid][i]
			var pv := PortalView.new()
			pv.setup(passages[pid], "a" if i == 0 else "b", world.doors[END_DOORS[end_id]], player)
			portals.append(pv)
	# cabine d'ascenseur : la destination habituelle
	var btn := Interactable.new()
	btn.label = "Appuyer sur un bouton"
	btn.add_to_group("interactable")
	btn.set_meta("text", "Aucun bouton ne s'allume. Un papier scotché : « En panne. Prendre l'escalier de secours. — Le comité »")
	add_child(btn)
	btn.position = Vector3(14.6, 0, -15.6)
	for s in world.spots.values():
		if s.action.is_valid():
			continue
		var spot: Node3D = s
		s.action = func(_p): _examine(spot)
	world.spots["local_armoire"].action = func(_p): _read_armoire()
	dialogue.cond = _cond
	dialogue.effect = _effect
	dialogue.subst = _subst
	dialogue.ended.connect(_on_dialogue_ended)
	memory.changed.connect(func(): _save_soon())
	hud.action_pressed.connect(_on_action)
	hud.signal_pressed.connect(nora_request)
	hud.choice_made.connect(func(i): dialogue.advance(i); _show_dialogue())
	hud.dialogue_advance.connect(func(): dialogue.advance(); _show_dialogue())
	hud.menu.connect(_on_menu)
	hud.option_changed.connect(_on_option)
	story.note_added.connect(func(t): hud.note_toast(tr(t)))
	_apply_settings()
	get_tree().set_quit_on_go_back(false)
	get_tree().set_auto_accept_quit(false)
	player.enabled = false
	set_physics_process(true)

# ================================================================== menus et cycle de vie
func show_title() -> void:
	state = "title"
	get_tree().paused = false
	player.enabled = false
	hud.show_game_ui(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var can_resume := saves.has_save()
	var ending := ""
	if can_resume:
		var d := saves.load_latest()
		can_resume = not d.is_empty()
		if saves.last_status == "corrupt" and load_notice == "":
			load_notice = "La dernière sauvegarde est illisible. Une nouvelle partie reprendra proprement."
		var fin: String = d.get("story", {}).get("decisions", {}).get("fin", "")
		if fin == "porte":
			ending = "Chapitre terminé : tu as franchi la porte."
		elif fin == "nora":
			ending = "Chapitre terminé : tu es resté auprès de Nora."
	menu_stack = ["title"]
	hud.show_title(can_resume, load_notice, ending)
	sfx.ambience("amb_quartier")

func new_game() -> void:
	story.reset(Tuning.CLOCK_START)
	memory.reset()
	for m in world.movables.values():
		m.restore_state({"x": m.home.origin.x, "y": m.home.origin.y, "z": m.home.origin.z, "r": m.home.basis.get_euler().y})
	_reset_world()
	_apply_world_state()
	var p: Vector3 = world.points["cp_maison"]
	player.place(p, 0.0)
	player.socks = false
	story.add_note("message", Lines.MESSAGES["camille"])
	story.set_objective(Lines.OBJECTIVES["start"])
	_start_play()
	# ouverture : Gisèle, à son portail
	residents["gisele"].place_at(world.points["gisele_portail"], PI)
	await get_tree().create_timer(1.2).timeout
	if state == "play":
		_begin_dialogue("gisele", "intro_0")
	_save_now()

func load_game() -> void:
	var d := saves.load_latest()
	if d.is_empty():
		load_notice = "Sauvegarde illisible : nouvelle partie."
		new_game()
		return
	if saves.last_status == "fallback":
		load_notice = ""
		hud.say("", "[La dernière sauvegarde était illisible : reprise à la précédente.]", 5.0)
	story.restore_state(d.get("story", {}))
	memory.restore_state(d.get("memory", {}))
	var mv: Dictionary = d.get("movables", {})
	for id in world.movables:
		if mv.has(id):
			world.movables[id].restore_state(mv[id])
	_reset_world()
	_apply_world_state()
	var pl: Dictionary = d.get("player", {})
	var cp: String = story.checkpoint
	var pos: Vector3 = world.points.get(cp, world.points["cp_maison"])
	var yaw := 0.0
	if pl.has("x") and bool(pl.get("safe", false)):
		pos = Vector3(float(pl["x"]), float(pl["y"]), float(pl["z"]))
		yaw = float(pl.get("yaw", 0.0))
	player.place(pos, yaw)
	player.socks = story.seq == "ciel" or story.seq == "fin"
	if story.seq == "fin":
		story.seq = "ciel"
	_start_play()

func _start_play() -> void:
	clear_menus()
	state = "play"
	get_tree().paused = false
	player.enabled = true
	hud.show_game_ui(true)
	hud.touch_enabled = true
	hud.set_signal_available(story.event("talkie") == true and story.seq in ["passage", "bache"])
	sfx.ambience("amb_plafond" if story.seq == "ciel" else "amb_quartier")
	_place_residents_now()

func clear_menus() -> void:
	menu_stack.clear()
	hud.clear_menus()

func pause_game() -> void:
	if state != "play" and state != "dialogue":
		return
	hud.release_all()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_stack = ["pause"]
	hud.show_pause()

func _resume() -> void:
	clear_menus()
	get_tree().paused = false
	if dialogue.active:
		state = "dialogue"
		_show_dialogue()
	else:
		state = "play"

func _on_menu(cmd: String) -> void:
	sfx.play("click", -8.0)
	match cmd:
		"pause": pause_game()
		"carnet":
			if state == "play":
				pause_game()
			menu_stack.append("carnet")
			var k := hint_key()
			hud.show_carnet(story, k, int(story.hints.get(k, 0)))
		"options":
			menu_stack.append("options")
			hud.show_options()
		"credits":
			menu_stack.append("credits")
			hud.show_credits("")
		"hint": _give_hint()
		"close", "back": back()
		"unstuck":
			clear_menus()
			get_tree().paused = false
			state = "play"
			rescue()
		"title":
			if state != "title":
				_save_now()
			show_title()
		"new_game":
			load_notice = ""
			new_game()
		"resume_save": load_game()

## Bouton retour Android / Échap : remonte d'un menu, ou ouvre la pause.
func back() -> void:
	if menu_stack.is_empty():
		if state == "play" or state == "dialogue":
			pause_game()
		return
	var top: String = menu_stack.pop_back()
	if top == "title":
		_save_now()
		get_tree().quit()
		return
	if menu_stack.is_empty():
		if state == "title":
			show_title()
		else:
			_resume()
		return
	match menu_stack[-1]:
		"pause": hud.show_pause()
		"title": show_title()
		"carnet":
			var k := hint_key()
			hud.show_carnet(story, k, int(story.hints.get(k, 0)))
		_: hud.show_pause()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# appel, notification, passage en arrière-plan : la simulation s'arrête, rien ne se ferme seul
			if state == "play" or state == "dialogue":
				_focus_lost = true
				pause_game()
			hud.release_all()
			settings.save_file()
		NOTIFICATION_WM_CLOSE_REQUEST:
			if state == "play":
				_save_now()
			settings.save_file()
			get_tree().quit()

func _on_option(key: String, value: Variant) -> void:
	settings.set_value(key, value)
	settings.save_file()
	_apply_settings()

func _apply_settings() -> void:
	player.sensitivity = settings.get_value("sensitivity")
	player.invert_y = settings.get_value("invert_y")
	player.reduced_motion = settings.get_value("reduced_motion")
	Sfx.set_volume("Master", settings.get_value("vol_master"))
	Sfx.set_volume("Ambiance", settings.get_value("vol_amb"))
	Sfx.set_volume("Effets", settings.get_value("vol_fx"))
	Sfx.set_volume("Voix", settings.get_value("vol_voice"))
	var low: bool = settings.get_value("low_graphics")
	sun.shadow_enabled = not low
	get_viewport().scaling_3d_scale = Tuning.RENDER_SCALE_LOW if low else Tuning.RENDER_SCALE_NORMAL
	env.fog_enabled = not low
	for pv in portals:
		pv.scale_factor = Tuning.PORTAL_SCALE_LOW if low else Tuning.PORTAL_SCALE_NORMAL
	surv.debug = OS.is_debug_build() and bool(settings.get_value("dev_overlay"))
	hud.layout()

# ================================================================== entrées clavier (PC)
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and state == "play" and menu_stack.is_empty():
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var k: int = e.physical_keycode
	if k == KEY_ESCAPE:
		back()
	elif state == "dialogue":
		if k in [KEY_1, KEY_2, KEY_3, KEY_4]:
			var d := dialogue.current()
			var i: int = k - KEY_1
			if i < d.get("choices", []).size():
				dialogue.advance(d["choices"][i]["index"])
				_show_dialogue()
		elif k in [KEY_E, KEY_ENTER, KEY_SPACE] and dialogue.current().get("choices", []).is_empty():
			dialogue.advance()
			_show_dialogue()
	elif state == "play":
		if k == KEY_E or k == KEY_ENTER:
			_on_action()
		elif k == KEY_F:
			nora_request()
		elif k == KEY_TAB or k == KEY_C:
			_on_menu("carnet")
		elif k == KEY_F3 and OS.is_debug_build():
			_on_option("dev_overlay", not bool(settings.get_value("dev_overlay")))

# ================================================================== boucle de jeu
func _physics_process(delta: float) -> void:
	if state != "play" and state != "dialogue" and state != "cutscene":
		return
	story.minutes += delta / Tuning.SECONDS_PER_MINUTE
	hud.set_objective(tr(story.objective), story.clock_text())
	# interaction contextuelle
	var best: Node3D = null
	if state == "play":
		if player.carrying:
			hud.set_action("Lâcher " + player.carrying.title)
		else:
			best = Interactable.find_best(get_tree(), player)
			hud.set_action(best.current_label() if best else "")
	# voiture : quand on s'engage sur la rue du Stade vers l'est
	var pp := player.global_position
	if pp.x > 61.0 and pp.x < 74.0 and absf(pp.z) < 3.0:
		anomalies.maybe_start_car()
	# sur le toit
	if pp.y > 11.5 and pp.x > 6 and pp.x < 22 and pp.z > -22 and pp.z < -6 and not story.event("roof"):
		story.set_event("roof")
		story.checkpoint = "cp_toit"
		if not story.has("bird"):
			story.set_objective(Lines.OBJECTIVES["toit"])
		_save_now()
	if story.seq == "bache" and story.checkpoint != "cp_place" and pp.distance_to(world.points["cp_place"]) < 10.0:
		story.checkpoint = "cp_place"
		_save_now()
	# mémoire des habitants : transmissions (visibles si le joueur est assez près)
	for tr_ in memory.tick(delta):
		var from: Node3D = residents.get(tr_["from"])
		if from and from.global_position.distance_to(pp) < 22.0:
			story.add_note("fait", Lines.NOTES["transmit"].format({"from": Lines.NAMES[tr_["from"]], "to": Lines.NAMES[tr_["to"]]}))
	_plan_t -= delta
	if _plan_t <= 0.0:
		_plan_t = 0.5
		_plan_residents()
	_npc_door_logic(delta)
	_elise_wait(delta)
	_bernard_logic(delta)
	_ceiling_logic(delta)
	if player.is_lost():
		rescue()
	if surv.debug:
		hud.set_dev(surv.debug_text() + "\nNora : " + _last_refusal + "\nRaccord boucle x=%.1f" % pp.x)
	else:
		hud.set_dev("")
	_save_t -= delta
	if _save_t < 0.0 and _save_t > -1.0:
		_save_t = -2.0
		_save_now()

func _on_action() -> void:
	if state != "play":
		return
	if player.carrying:
		player.carrying.release()
		return
	var best: Node3D = Interactable.find_best(get_tree(), player)
	if best:
		sfx.play("click", -14.0)
		best.use(player)

func _examine(spot: Node3D) -> void:
	hud.say("", spot.get_meta("text", ""), 6.0)

func _read_armoire() -> void:
	hud.say("", world.spots["local_armoire"].get_meta("text"), 7.0)
	story.add_note("obs", Lines.NOTES["armoire"])
	if story.seq == "passage" and story.event("local_done"):
		start_bache()

## Sortie de secours : un état invalide ramène à un lieu connu, sans perdre la progression.
func rescue() -> void:
	if player.carrying:
		player.carrying.release()
	var p: Vector3 = world.points.get(story.checkpoint, world.points["cp_maison"])
	player.place(p, 0.0)
	hud.say("", "[Tu reprends tes esprits à un endroit connu.]", 3.0)

# ================================================================== conversations
func talk(id: String) -> void:
	if state != "play":
		return
	if story.seq == "ciel" and id == "nora" and story.event("slit_seen"):
		ending_stay()
		return
	if id == "elise" and elise_wait >= 0.0:
		hud.say(Lines.NAMES["elise"], "Chut. On attend.")
		return
	if dialogue.start_with(id):
		_talking = id
		_begin_dialogue_common(id)

func _begin_dialogue(id: String, node: String) -> void:
	if dialogue.start(id, node):
		_talking = id
		_begin_dialogue_common(id)

func _begin_dialogue_common(id: String) -> void:
	state = "dialogue"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var r: Node3D = residents.get(id)
	if r:
		r.path = PackedVector3Array()
		r.face(player.global_position)
		r.look_target = player.global_position
	_show_dialogue()

func _show_dialogue() -> void:
	if not dialogue.active:
		hud.show_dialogue({})
		return
	var d := dialogue.current()
	hud.show_dialogue(d)
	sfx.play("click", -18.0, 0.6 + (hash(d["who"]) % 7) * 0.08)

func _on_dialogue_ended(id: String) -> void:
	hud.show_dialogue({})
	if state == "dialogue":
		state = "play"
	_talking = ""
	var r: Node3D = residents.get(id)
	if r:
		r.look_target = Vector3.INF
	_plan_t = 0.0

## Qui entend ? Les habitants proches du joueur, sauf l'interlocuteur.
func bystanders(except: String) -> Array:
	var out := []
	for id in residents:
		if id == except or id == "double" or not residents[id].visible:
			continue
		if residents[id].global_position.distance_to(player.global_position) < Tuning.HEARING_RADIUS:
			out.append(id)
	return out

func _cond(c: String) -> bool:
	var neg := c.begins_with("!")
	var s := c.substr(1) if neg else c
	var r := false
	if s.begins_with("seq>="):
		r = Story.SEQUENCES.find(story.seq) >= Story.SEQUENCES.find(s.substr(5))
	elif s.begins_with("seq="):
		r = story.seq == s.substr(4)
	elif s.begins_with("fact:"):
		r = story.has(s.substr(5))
	elif s.begins_with("ev:"):
		var v: Variant = story.event(s.substr(3))
		r = v != null and v != false
	elif s.begins_with("mem:"):
		var parts := s.split(":")
		r = memory.knows(parts[1], parts[2])
	elif s.begins_with("flag:"):
		var parts := s.split(":")
		r = memory.flag(parts[1], parts[2])
	elif s == "public":
		r = bystanders(dialogue.npc).size() > 0
	elif s == "proof":
		r = story.has_proof()
	return r != neg

func _effect(e: String, text: String) -> void:
	var parts := e.split(":")
	match parts[0]:
		"ev":
			var kv := e.substr(3).split("=")
			story.set_event(kv[0], kv[1] if kv.size() > 1 else true)
		"tell":
			var fact := parts[1]
			if fact == "bird" and not story.has("bird"):
				return
			if fact == "car" and not story.has("car_twice"):
				return
			if fact == "plane" and not story.has("plane_twice"):
				return
			if fact == "dog" and not story.has("dog_twice"):
				return
			var mode := parts[2] if parts.size() > 2 else ""
			var by := bystanders(dialogue.npc)
			var public := mode == "public" or (mode == "" and by.size() > 0)
			memory.player_says(fact, dialogue.npc, by if public else [], public)
			story.decide("dit_%s_%s" % [fact, dialogue.npc], "public" if public else "prive")
		"flag":
			memory.set_flag(parts[1], parts[2])
		"note":
			story.add_note("fait", e.substr(5))
		"obj":
			story.set_objective(e.substr(4))
		"obs":
			story.observe(parts[1])
		"line":
			story.spoken_line = text
		"call":
			_call(parts[1])

func _subst(t: String) -> String:
	if not t.contains("{"):
		return t
	return t.format({"clock": story.clock_text(), "bernard_source": _bernard_line(), "help_summary": _help_summary()})

func _bernard_line() -> String:
	match memory.bernard_source():
		"gisele": return "Gisèle m'a dit que tu racontais des choses. Des oiseaux, des rues qui tournent en rond."
		"elise": return "Élise est passée me voir. Elle dit que tu fouines dans les affaires des gens."
		"joueur": return "Tu m'as raconté des choses, tout à l'heure. Devant tout le monde."
	return "On m'a dit que tu posais des questions."

func _help_summary() -> String:
	var parts := []
	if memory.malik_helps():
		parts.append("Malik coupe son compteur pendant sa tournée : la caméra du coin s'éteindra.")
	if memory.elise_helps():
		parts.append("Élise étend son drap au milieu de la venelle.")
	if story.event("bernard_guarding"):
		parts.append("Et Bernard a mis sa table à l'entrée de la venelle. Quelqu'un lui a parlé. Il reste le passage derrière la salle des fêtes.")
	if parts.is_empty():
		parts.append("Personne ne nous aidera ce soir. Il y a le chariot de chaises, sur la place. Et la ronde de la caméra.")
	return " ".join(parts)

func _call(name: String) -> void:
	match name:
		"intro_done":
			story.set_event("intro_done")
		"cake_done":
			story.set_event("cake_done")
		"nora_talkie":
			story.set_event("talkie")
			story.seq = "passage"
			story.set_objective(Lines.OBJECTIVES["lift"])
			story.add_note("fait", "Nora m'a donné un talkie. Elle relie deux portes quand aucune caméra ne les voit.")
			hud.set_signal_available(true)
			_nora_go("p_lift")
			_save_soon()
		"nora_to_local":
			story.set_objective(Lines.OBJECTIVES["local"])
			_nora_go("p_local")
			_save_soon()
		"nora_to_service":
			story.set_event("nora_briefed")
			story.set_objective(Lines.OBJECTIVES["service"])
			_nora_go("p_ciel")
		"elise_wait":
			elise_wait = 0.0
			hud.say("", "[Tu attends avec Élise. Le bus ne vient pas.]", 4.0)
		"bernard_dispute":
			_bernard_leave()
		"malik_tournee":
			pass

# ================================================================== habitants : plans
func _plan_for(id: String) -> String:
	var seq := story.seq
	match id:
		"gisele":
			if not story.event("intro_done"):
				return "gisele_portail"
			if seq == "oiseau" and story.minutes > 18 * 60 + 2 and story.minutes < 18 * 60 + 14:
				return "gisele_boulangerie"
			return "gisele_place"
		"pujol":
			return "pujol_place"
		"bernard":
			if seq == "ciel":
				return "bernard_place"
			if bernard_away > 0.0:
				return "nav_pl_mid"
			if story.event("bernard_guarding"):
				return "bernard_venelle"
			return "bernard_place"
		"malik":
			if seq == "bache" or seq == "ciel":
				return "malik_tournee"
			return "malik_comptoir"
		"elise":
			if seq == "ciel":
				return "gisele_place"
			if seq == "bache" and memory.elise_helps():
				return "elise_drap" if not story.event("sheet_up") else "elise_jardin"
			if memory.flag("elise", "closed"):
				return "nav_eli_front"
			if (story.event("looped") or story.minutes > 18 * 60 + 8) and seq != "bache":
				return "elise_arret"
			return "nav_eli_front"
		"nora":
			if seq == "ciel":
				return ""
			if nora_point != "":
				return nora_point
			return "nora_muret"
	return ""

func _plan_residents() -> void:
	for id in residents:
		if id == "double" or id == _talking:
			continue
		var r: Node3D = residents[id]
		var goal := _plan_for(id)
		var due := memory.due_from(id)
		if due != "" and residents.has(due) and id != "nora" and story.seq != "ciel":
			goal = "@" + due
		if goal == "":
			continue
		var target: Vector3
		if goal.begins_with("@"):
			var other: Node3D = residents[goal.substr(1)]
			target = other.global_position + (r.global_position - other.global_position).normalized() * 1.2
			if r.global_position.distance_to(other.global_position) < 2.0:
				r.path = PackedVector3Array()
				r.face(other.global_position)
				continue
		else:
			target = world.points.get(goal, r.global_position)
		if r.goal_name == goal and (r.is_walking() or r.global_position.distance_to(target) < 0.6):
			continue
		if r.global_position.distance_to(target) < 0.6:
			r.goal_name = goal
			continue
		r.go_to(target, goal)

func _place_residents_now() -> void:
	for id in residents:
		if id == "double":
			continue
		var goal := _plan_for(id)
		if goal == "" or goal.begins_with("@"):
			continue
		residents[id].place_at(world.points.get(goal, residents[id].position), 0.0)
		residents[id].goal_name = goal
	residents["nora"].visible = story.seq != "ciel" or story.event("nora_up")
	_double_setup()

## Les habitants ouvrent les portes qu'ils franchissent (et les referment).
func _npc_door_logic(delta: float) -> void:
	for id in residents:
		var r: Node3D = residents[id]
		if not r.is_walking():
			continue
		for d in world.doors.values():
			if d.global_position.distance_to(r.global_position) < 1.4 and not d.is_open:
				d.open()
				_npc_doors[d] = 2.5
	for d in _npc_doors.keys():
		_npc_doors[d] -= delta
		if _npc_doors[d] <= 0.0:
			_npc_doors.erase(d)
			if not _is_passage_door_linked(d) and not d._blocked() and not _door_kept_open(d.door_id):
				d.close()

func _is_passage_door_linked(d: Node3D) -> bool:
	for pid in PASSAGE_ENDS:
		for e in PASSAGE_ENDS[pid]:
			if END_DOORS[e] == d.door_id and passages[pid].state != Passage.NORMAL:
				return true
	return false

func _door_kept_open(id: String) -> bool:
	if story.seq != "bache":
		return false
	if id in ["portail_malik", "arriere", "cour_boulangerie"] and memory.malik_helps():
		return true
	if id in ["portillon_elise", "cote_elise"] and memory.elise_helps():
		return true
	return false

func _elise_wait(delta: float) -> void:
	if elise_wait < 0.0:
		return
	var d: float = residents["elise"].global_position.distance_to(player.global_position)
	if d > 7.0:
		elise_wait = -1.0
		hud.say(Lines.NAMES["elise"], Lines.NODES["elise_broken"]["text"])
		return
	if state == "play":
		elise_wait += delta
		if elise_wait > Tuning.ELISE_WAIT:
			elise_wait = -1.0
			memory.set_flag("elise", "waited")
			story.decide("elise_attendue", true)
			_save_now()
			_begin_dialogue("elise", "elise_waited")

func _bernard_logic(delta: float) -> void:
	if bernard_away > 0.0:
		bernard_away -= delta
	if story.seq != "bache" or not story.event("bernard_guarding"):
		return
	_dispute_t += delta
	if _dispute_t > Tuning.DISPUTE_PERIOD and bernard_away <= 0.0:
		_dispute_t = 0.0
		hud.say("", "[Sur la place, Gisèle et M. Pujol se disputent le gâteau]")
		_bernard_leave()

func _bernard_leave() -> void:
	bernard_away = Tuning.BERNARD_AWAY
	_dispute_t = 0.0
	_plan_t = 0.0

## Bernard surveille-t-il la porte de service (assez près, et rien entre lui et elle) ?
func bernard_watching() -> bool:
	var b: Node3D = residents["bernard"]
	if bernard_away > 0.0 or not story.event("bernard_guarding"):
		return false
	var door: Vector3 = world.ends["service"].global_position + Vector3.UP
	var eye := b.global_position + Vector3.UP * 1.6
	if eye.distance_to(door) > Tuning.NORA_WATCH_RADIUS:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, door, Tuning.LAYER_OCCLUDER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or eye.distance_to(hit.position) > eye.distance_to(door) - 0.2

# ================================================================== Nora et les passages
func active_passage() -> String:
	if story.seq == "passage":
		return "p_lift" if not story.event("lift_done") else "p_local"
	if story.seq == "bache":
		return "p_ciel"
	return ""

func _nora_go(pid: String) -> void:
	nora_point = PASSAGE_POINTS[pid]
	_nora_reported = false
	_plan_t = 0.0

func _on_nora_arrived(goal: String) -> void:
	if goal == nora_point and nora_point != "" and not _nora_reported:
		_nora_reported = true
		if story.event("talkie") and goal != "nora_arriere" or story.event("nora_called"):
			_nora_says(Lines.NORA["arrived"])

func _nora_says(text: String) -> void:
	sfx.play("reply", -4.0)
	var near: bool = residents["nora"].global_position.distance_to(player.global_position) < 6.0
	hud.say("Nora" if near else "Nora (talkie)", text, 4.0)
	_last_refusal = text

## Le joueur fait signe (talkie). Nora décide ; un refus dit toujours pourquoi.
func nora_request() -> void:
	if state != "play" or not story.event("talkie"):
		return
	sfx.play("beep", -6.0)
	hud.say("", Lines.CAPTIONS["beep"], 1.5)
	story.set_event("nora_called")
	var pid := active_passage()
	if pid == "":
		_nora_says(Lines.NORA["no_passage"])
		return
	var p: Node3D = passages[pid]
	var nora: Node3D = residents["nora"]
	var point: Vector3 = world.points[PASSAGE_POINTS[pid]]
	if p.state == Passage.LINKING:
		_nora_says(Lines.NORA["busy"])
		return
	if p.state == Passage.LINKED:
		_nora_says(Lines.NORA["linked"])
		return
	if nora.global_position.distance_to(point) > 1.6:
		if nora_point != PASSAGE_POINTS[pid]:
			_nora_go(pid)
		_nora_reported = false
		_nora_says(Lines.NORA["not_there"])
		return
	var others := []
	for id in residents:
		if id != "nora" and id != "double":
			others.append(residents[id])
	others.append(player)
	var occ: Node3D = p.occupied_by(others)
	if occ:
		_nora_says(Lines.NORA["occupied"])
		return
	if pid == "p_ciel" and bernard_watching():
		_nora_says(Lines.NORA["watched"])
		return
	var ends: Array = PASSAGE_ENDS[pid]
	for i in 2:
		var w := "a" if i == 0 else "b"
		var seen: Array = surv.who_sees(p, w)
		if seen.size() > 0:
			_nora_says(Lines.NORA["seen"].format({"cam": seen[0], "end": Lines.END_LABELS[ends[i]]}))
			return
	var r: String = p.begin_link()
	if r == "":
		_nora_says(Lines.NORA["working"])
	else:
		_nora_says(Lines.NORA["busy"])

func _on_link_failed(_reason: String, _cam: String, pid: String) -> void:
	_nora_says(Lines.NORA["failed"])

func _on_passage_state(s: int, pid: String) -> void:
	var ends: Array = PASSAGE_ENDS[pid]
	if s == Passage.LINKED:
		_linked_crossed[pid] = false
		_nora_says(Lines.NORA["linked"])
		for e in ends:
			var d: Node3D = world.doors[END_DOORS[e]]
			d.locked = false
			d.open()
	elif s == Passage.NORMAL:
		for e in ends:
			var d: Node3D = world.doors[END_DOORS[e]]
			if not d._blocked():
				d.close()
			d.locked = _door_locks.get(d.door_id, false)
		if _linked_crossed.get(pid, true) == false and story.seq != "ciel":
			_nora_says(Lines.NORA["closed"])
		_linked_crossed[pid] = true

func _on_traversed(body: Node3D, from_end: String, pid: String) -> void:
	if body != player:
		return
	_linked_crossed[pid] = true
	match pid:
		"p_lift":
			if not story.event("lift_done"):
				story.set_event("lift_done")
				story.checkpoint = "cp_arriere"
				story.set_objective(Lines.OBJECTIVES["after_lift"])
				story.add_note("fait", "L'ascenseur s'est ouvert sur l'arrière-boutique de Malik.")
				_save_soon()
		"p_local":
			if from_end == "a" and not story.event("local_done"):
				story.set_event("local_done")
				story.checkpoint = "cp_local"
				story.set_objective(Lines.OBJECTIVES["armoire"])
				_save_soon()
		"p_ciel":
			if from_end == "a" and story.seq == "bache":
				enter_ceiling()

func _try_lift(_p: Node3D) -> bool:
	# appel normal de l'ascenseur : la cabine (en panne), sauf si Nora a relié
	return true

# ================================================================== séquences
func _on_looped(direction: int) -> void:
	var n := story.bump("loops")
	if n == 1:
		story.set_event("looped")
		story.add_note("obs", Lines.NOTES["loop"])
		story.set_objective(Lines.OBJECTIVES["looped"])
		story.add_note("message", Lines.MESSAGES["camille2"])
		if story.seq == "rondpoint":
			story.seq = "oiseau"
		story.checkpoint = "cp_rondpoint"
		_save_soon()
	story.decide("boucle_sens_%d" % direction, true)

func _on_observed(what: String) -> void:
	match what:
		"plane":
			var n := story.bump("plane_seen")
			if n == 1:
				story.observe("plane_1", Lines.NOTES["plane_1"])
			elif n >= 2:
				story.observe("plane_twice", Lines.NOTES["plane_twice"])
		"car":
			var n := story.bump("car_seen")
			if n == 1:
				story.observe("car_1", Lines.NOTES["car_1"])
			elif n >= 2:
				story.observe("car_twice", Lines.NOTES["car_twice"])
		"dog":
			var n := story.bump("dog_seen")
			if n == 1:
				story.observe("dog_1", Lines.NOTES["dog_1"])
			elif n >= 2:
				story.observe("dog_twice", Lines.NOTES["dog_twice"])
		"bird":
			if story.observe("bird", Lines.NOTES["bird"]):
				if story.seq == "rondpoint":
					story.seq = "oiseau"
				story.set_objective(Lines.OBJECTIVES["tell"])
				_save_soon()
		"relay":
			story.observe("relay", Lines.NOTES["relay"])
	if story.has_proof() and story.seq in ["rondpoint", "oiseau"] and story.objective == Lines.OBJECTIVES["looped"]:
		story.set_objective(Lines.OBJECTIVES["tell"])

func start_bache() -> void:
	story.seq = "bache"
	story.set_event("bache")
	story.set_objective(Lines.OBJECTIVES["bache"])
	hud.say("", "[Sur la place, les voisins tendent la bâche]", 4.0)
	sfx.play_at("chairs", Vector3(13, 1, 12), 0.0)
	_apply_world_state()
	_nora_go("p_ciel")
	nora_point = "nora_place"
	_save_now()

## État du monde déduit du récit et de la mémoire (après un chargement, ou au début de la bâche).
func _reset_world() -> void:
	for d in world.doors.values():
		d.locked = _door_locks.get(d.door_id, false)
		if d.is_open:
			d.close()
	for p in passages.values():
		p.restore_state({})
	nora_point = ""
	bernard_away = 0.0
	elise_wait = -1.0
	_dispute_t = 0.0
	cams["cam_venelle"].active = true
	anomalies.relay_enabled = true
	var sheet: Node3D = world.props["drap"]
	sheet.visible = false
	sheet.get_meta("body").collision_layer = 0
	world.props["bache"].get_node("Tarp").visible = false
	world.props["bache"].get_node("Roll").visible = true
	var table: Node3D = world.props["table_bernard"]
	table.position = Vector3(9.0, 0, 18.0)
	table.rotation.y = 0.0
	table.scale = Vector3.ONE
	world.props["triporteur"].position = Vector3(-17.5, 0, 20.5)
	residents["double"].visible = false
	residents["nora"].visible = true
	world.props["lumiere_porte"].visible = true

func _apply_world_state() -> void:
	hud.set_signal_available(story.event("talkie") == true and story.seq in ["passage", "bache"])
	if story.seq == "passage":
		_nora_go("p_lift" if not story.event("lift_done") else "p_local")
	if story.seq == "bache" or story.seq == "ciel":
		world.props["bache"].get_node("Tarp").visible = true
		world.props["bache"].get_node("Roll").visible = false
	if story.seq == "bache":
		nora_point = "nora_venelle" if story.event("nora_briefed") else "nora_place"
		if memory.malik_helps():
			cams["cam_venelle"].active = false
			for id in ["portail_malik", "arriere", "cour_boulangerie"]:
				world.doors[id].locked = false
				world.doors[id].open()
			world.props["triporteur"].position = Vector3(34, 0, 5.5)
		if memory.elise_helps():
			var sheet: Node3D = world.props["drap"]
			sheet.visible = true
			sheet.get_meta("body").collision_layer = Tuning.LAYER_OCCLUDER
			story.set_event("sheet_up")
			for id in ["portillon_elise", "cote_elise"]:
				world.doors[id].locked = false
				world.doors[id].open()
		if memory.bernard_suspicious():
			story.set_event("bernard_guarding")
			var table: Node3D = world.props["table_bernard"]
			table.position = Vector3(-3.5, 0, 5.4)
			table.scale = Vector3(2.05, 1, 1)
			story.add_note("fait", "Bernard a installé sa table à l'entrée de la venelle.")
	if story.seq == "ciel":
		_double_setup()

# ================================================================== au-dessus du ciel
func enter_ceiling() -> void:
	story.seq = "ciel"
	story.checkpoint = "cp_ciel"
	story.set_objective(Lines.OBJECTIVES["ciel"])
	player.socks = true
	sfx.ambience("amb_plafond")
	hud.set_signal_available(false)
	anomalies.relay_enabled = false
	for id in ["gisele", "pujol", "bernard", "malik", "elise"]:
		residents[id].path = PackedVector3Array()
	_place_fete()
	_double_setup()
	residents["nora"].visible = false
	_save_now()
	await get_tree().create_timer(6.0).timeout
	# Nora passe la porte derrière toi : elle avait relié, elle traverse à son tour
	var n: Node3D = residents["nora"]
	n.place_at(world.ends["dessus"].global_position + Vector3(1.2, 0, 0), -PI * 0.5)
	n.visible = true
	story.set_event("nora_up")
	world.doors["dessus"].open()
	_npc_doors[world.doors["dessus"]] = 2.5
	n.go_to(world.points["nora_dessus"], "nora_dessus")
	_nora_says(Lines.NODES["nora_ciel"]["text"])

func _place_fete() -> void:
	var seats := {"gisele": Vector3(11.8, 0, 11.6), "pujol": Vector3(15.6, 0, 11.7), "bernard": Vector3(13.6, 0, 9.9),
		"malik": Vector3(9.5, 0, 14.4), "elise": Vector3(17.8, 0, 14.4)}
	for id in seats:
		residents[id].place_at(seats[id], 0.0)
		residents[id].face(Vector3(13.6, 0, 11.1))
		residents[id].goal_name = "fete"

func _double_setup() -> void:
	var d: Node3D = residents["double"]
	d.visible = story.seq == "ciel"
	if d.visible:
		d.place_at(world.points["double_place"], 0.0)
		d.face(Vector3(13.6, 0, 11.1))

func _ceiling_logic(delta: float) -> void:
	if story.seq != "ciel" or state == "cutscene":
		return
	var pp := player.global_position
	var slit_c := Vector3(13.6, SkyBox.HEIGHT, 11.1)
	var near := Vector2(pp.x - slit_c.x, pp.z - slit_c.z).length() < 5.0 and pp.y > SkyBox.HEIGHT - 1.0
	_double_t += delta
	if _double_t > 14.0:
		_double_t = 0.0
		var d: Node3D = residents["double"]
		d.wave(1.4)
		if near:
			sfx.play("laugh", -4.0)
			var line := story.spoken_line if story.spoken_line != "" else Lines.NODES["intro_1"]["text"]
			hud.say(Lines.NAMES["double"], line, 5.0)
			hud.say("", Lines.CAPTIONS["laugh"], 3.0)
	if near and not story.event("slit_seen"):
		var look: Vector3 = player.looking_at_dir()
		if look.y < -0.55:
			story.set_event("slit_seen")
			story.add_note("obs", Lines.NOTES["slit"])
			story.set_objective(Lines.OBJECTIVES["porte"])
			_double_t = 13.0
			residents["nora"].go_to(world.points["nav_top_door"] + Vector3(-1.2, 0, -0.5), "nora_porte")
			residents["nora"].talk.label = "Rester avec Nora"
			_save_soon()
	# près de la porte : Nora parle, une fois
	if pp.distance_to(world.points["porte_finale"]) < 3.2 and not story.event("door_seen"):
		story.set_event("door_seen")
		_nora_says("Elle est ouverte. Je ne l'ai pas ouverte.")
		await get_tree().create_timer(3.2).timeout
		_nora_says("Ce sont tes chaussures, de l'autre côté. Tu peux passer. Ou rester avec moi, et regarder encore un peu.")
		_make_final_choices()

func _make_final_choices() -> void:
	if world.spots.has("franchir"):
		return
	var door := Interactable.new()
	door.label = "Franchir la porte"
	door.height = 1.2
	door.radius = 2.2
	door.add_to_group("interactable")
	add_child(door)
	door.global_position = world.points["porte_finale"]
	door.action = func(_p): ending_door()
	world.spots["franchir"] = door
	residents["nora"].talk.label = "Rester avec Nora"

func ending_door() -> void:
	if state == "cutscene":
		return
	state = "cutscene"
	_cutscene = "porte"
	player.enabled = false
	hud.set_action("")
	story.decide("fin", "porte")
	story.seq = "fin"
	_save_now()
	_nora_says("Dis-moi ce qu'il y a.")
	var tw := create_tween()
	var target: Vector3 = world.points["porte_finale"] + Vector3(1.0, 0, 0)
	player.set_view(-PI * 0.5, -0.1)
	tw.tween_property(player, "global_position", target, 2.8)
	await tw.finished
	hud.fade.color = Color("fffaf0")
	sfx.stop_ambience()
	await hud.fade_to(1.0, 1.6)
	hud.say("", "Tu remets tes chaussures. Elles sont à ta taille. Quelqu'un a déjà serré les scratchs.", 6.0)
	await get_tree().create_timer(5.0).timeout
	_credits("Tu as franchi la porte. Derrière toi, Nora n'a rien dit.")

func ending_stay() -> void:
	if state == "cutscene":
		return
	state = "cutscene"
	_cutscene = "nora"
	player.enabled = false
	hud.set_action("")
	story.decide("fin", "nora")
	story.seq = "fin"
	_save_now()
	var n: Node3D = residents["nora"]
	n.go_to(world.points["nav_top_slit"] + Vector3(0.6, 0, -2.0), "assise")
	player.place(world.points["nav_top_slit"] + Vector3(0, 0, -2.0), 0.0)
	player.set_view(PI, -0.9)
	var tw := create_tween()
	tw.tween_property(player.pivot, "position:y", 0.9, 1.2)
	await tw.finished
	n.sitting = true
	_nora_says("Demain, il y aura une fête aussi. On regardera qui prend le gâteau.")
	await get_tree().create_timer(4.0).timeout
	hud.say(Lines.NAMES["double"], story.spoken_line if story.spoken_line != "" else Lines.NODES["intro_1"]["text"], 4.0)
	hud.say("", Lines.CAPTIONS["laugh"], 3.0)
	await get_tree().create_timer(3.5).timeout
	hud.fade.color = Color.BLACK
	await hud.fade_to(1.0, 2.0)
	_credits("Tu es resté auprès de Nora. En bas, la fête a continué sans toi. Ou avec toi.")

func _credits(line: String) -> void:
	state = "menu"
	player.pivot.position.y = Tuning.EYE_HEIGHT
	hud.show_game_ui(false)
	menu_stack = ["credits_end"]
	hud.show_credits(line)
	await hud.fade_to(0.0, 0.8)
	hud.fade.color = Color.BLACK

# ================================================================== indices
func hint_key() -> String:
	match story.seq:
		"rondpoint": return "rondpoint"
		"oiseau": return "oiseau" if story.event("looped") or story.has("bird") else "rondpoint"
		"passage": return "lift" if not story.event("lift_done") else "local"
		"bache": return "service"
		"ciel": return "ciel"
	return ""

func _give_hint() -> void:
	var k := hint_key()
	if k == "":
		return
	var lvl := int(story.hints.get(k, 0))
	if lvl >= 3:
		return
	var text: String = Lines.HINTS[k][lvl]
	story.hints[k] = lvl + 1
	story.add_note("indice", text)
	hud.show_carnet(story, k, lvl + 1)

# ================================================================== sauvegarde
func _save_soon() -> void:
	_save_t = 0.4

func is_safe_now() -> bool:
	if not player.is_on_floor() or player.carrying:
		return false
	var pp := player.global_position
	if pp.x > 58.0 or pp.x < -68.0:
		return false           # dans la chicane de la boucle : on reprendra au point de reprise
	for p in passages.values():
		for e in [p.end_a, p.end_b]:
			var l: Vector3 = e.global_transform.affine_inverse() * pp
			if absf(l.x) < 1.5 and absf(l.z) < 1.6 and absf(l.y) < 2.5:
				return false
	return true

func snapshot() -> Dictionary:
	var pl := {"safe": false}
	if is_safe_now() and state != "cutscene":
		var pp := player.global_position
		pl = {"safe": true, "x": pp.x, "y": pp.y, "z": pp.z, "yaw": player.yaw}
	var mv := {}
	for id in world.movables:
		mv[id] = world.movables[id].serialize_state()
	return {"story": story.serialize_state(), "memory": memory.serialize_state(), "player": pl, "movables": mv}

func _save_now() -> void:
	if state == "title" or state == "loading":
		return
	saves.save(snapshot())
