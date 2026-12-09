extends Node
## Démarrage (skill splash-super-essence, Claude Inter) :
## intro Super Essence → écran de chargement propre au jeu (direction Cyanotype) → partie.
## La barre suit le vrai chargement en arrière-plan de main.tscn, puis la construction du village.
signal ready_to_play

const Look = preload("res://studio/look.gd")
const Splash = preload("res://studio/splash.gd")
const Trace = preload("res://common/trace.gd")
const TraceWatch = preload("res://common/trace_watch.gd")
const RegistreConsole = preload("res://registre/console.gd")   # Le Registre (Claude)
## Chasse libre (choix de Julien) ; l'histoire « Les quatre voix » reste dans main.tscn.
const GAME_SCENE := "res://hunt/hunt.tscn"
const LORE := [
	"Pour sauver le village, on a noyé le vieux bourg.",
	"Quatre témoins ont gardé une voix sous la langue.",
	"La cloche n'a plus de battant. Elle sonne quand même.",
	"Les lettres remontent du déversoir, encore humides.",
	"L'Écho du déversoir se souvient de ce que le village oublie.",
]

var game: Node
var progress := 0.0
var state := "intro"          # intro → loading → building → ready → done
var layer := CanvasLayer.new()
var screen: Control
var bar: ColorRect
var fill: ColorRect
var pct: Label
var lore: Label
var go: Button
var _lore_t := 0.0
var _lore_i := 0
var _intro_over := false
var registre_btn: Button    # Le Registre (Claude) : console SQL et épreuves
var registre: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var report := Trace.begin()   # CRASH-001 (Claude) : journal de démarrage
	ResourceLoader.load_threaded_request(GAME_SCENE, "", true)
	layer.layer = 50
	add_child(layer)
	build_screen()
	if report != "":
		show_report(report)
	var splash := Splash.new()
	splash.name = "Splash"
	splash.finished.connect(func(): _intro_over = true)
	add_child(splash)

func build_screen() -> void:
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.theme = Look.theme()
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(screen)
	var bg := ColorRect.new()
	bg.color = Look.PRUSSE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(bg)
	var grain := ColorRect.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.material = Look.trame(Color(Look.PAPIER, 0.08), 7.0)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(grain)
	var emblem := Control.new()
	emblem.set_anchors_preset(Control.PRESET_CENTER_TOP)
	emblem.position = Vector2(0, 92)
	emblem.draw.connect(draw_bell.bind(emblem))
	screen.add_child(emblem)
	var title := text("THE THING IN THE WOODS", Look.TITLE_FONT, 34, Look.PAPIER)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -360
	title.offset_right = 360
	title.offset_top = 176
	title.offset_bottom = 222
	var sub := text("DOSSIER 001  /  LES VOIX DU DÉVERSOIR", Look.TEXT_FONT, 14, Look.CIEL)
	sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	sub.offset_left = -360
	sub.offset_right = 360
	sub.offset_top = 224
	sub.offset_bottom = 246
	bar = ColorRect.new()
	bar.color = Look.NUIT
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -170
	bar.offset_right = 170
	bar.offset_top = 286
	bar.offset_bottom = 302
	screen.add_child(bar)
	fill = ColorRect.new()
	fill.color = Look.PAPIER
	fill.position = Vector2(3, 3)
	fill.size = Vector2(0, 10)
	bar.add_child(fill)
	pct = text("0 %", Look.BOLD_FONT, 13, Look.CIEL)
	pct.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pct.offset_left = -170
	pct.offset_right = 170
	pct.offset_top = 306
	pct.offset_bottom = 326
	go = Button.new()
	go.text = "TOUCHER POUR JOUER"
	go.add_theme_font_size_override("font_size", 17)
	go.add_theme_stylebox_override("normal", Look.plate(Look.PAPIER))
	go.add_theme_stylebox_override("hover", Look.plate(Look.PAPIER))
	go.add_theme_stylebox_override("pressed", Look.plate(Look.CIEL, false))
	go.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		go.add_theme_color_override(k, Look.PRUSSE)
	go.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	go.offset_left = -150
	go.offset_right = 150
	go.offset_top = 342
	go.offset_bottom = 398
	go.visible = false
	go.pressed.connect(start)
	screen.add_child(go)
	lore = text(LORE[0], Look.TEXT_FONT, 15, Look.PAPIER)
	lore.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	lore.offset_left = -400
	lore.offset_right = 400
	lore.offset_top = -78
	lore.offset_bottom = -34
	lore.modulate.a = 0.8
	# Le Registre (Claude) : accès à la console de la base de données, coin haut droit.
	registre_btn = Button.new()
	registre_btn.name = "Registre"
	registre_btn.text = "REGISTRE"
	registre_btn.focus_mode = Control.FOCUS_NONE
	registre_btn.add_theme_font_size_override("font_size", 14)
	registre_btn.add_theme_stylebox_override("normal", Look.plate(Color(Look.NUIT, 0.85)))
	registre_btn.add_theme_stylebox_override("hover", Look.plate(Color(Look.NUIT, 0.85)))
	registre_btn.add_theme_stylebox_override("pressed", Look.plate(Look.CIEL, false))
	registre_btn.add_theme_color_override("font_color", Look.PAPIER)
	registre_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	registre_btn.offset_left = -170
	registre_btn.offset_right = -24
	registre_btn.offset_top = 18
	registre_btn.offset_bottom = 72
	registre_btn.pressed.connect(open_registre)
	screen.add_child(registre_btn)

func text(s: String, path: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", Look.font(path))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(l)
	return l

func draw_bell(c: Control) -> void:
	## Le symbole du jeu : la cloche sans battant, en filets d'encre papier.
	var pts := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		var y := lerpf(-58, 0, t)
		var w := lerpf(10, 34, pow(t, 1.8))
		pts.append(Vector2(-w, y))
	var right := PackedVector2Array()
	for i in range(pts.size() - 1, -1, -1):
		right.append(Vector2(-pts[i].x, pts[i].y))
	var outline := pts + right
	outline.append(pts[0])
	c.draw_polyline(outline, Look.PAPIER, 3.0, true)
	c.draw_line(Vector2(-40, 0), Vector2(40, 0), Look.PAPIER, 3.0, true)
	c.draw_rect(Rect2(-5, -70, 10, 12), Look.PAPIER, false, 3.0)
	for r in [48.0, 60.0, 72.0]:
		c.draw_arc(Vector2(0, 10), r, PI * 0.15, PI * 0.85, 24, Color(Look.CIEL, 0.5), 2.0, true)

func set_progress(p: float) -> void:
	progress = clampf(p, 0.0, 100.0)
	fill.size.x = (bar.size.x - 6.0) * progress / 100.0
	pct.text = "%d %%" % roundi(progress)

func _process(dt: float) -> void:
	if state == "done":
		set_process(false)   # l'écran est détruit après le fondu : plus rien à animer
		return
	_lore_t += dt
	if _lore_t > 2.6:
		_lore_t = 0.0
		_lore_i = (_lore_i + 1) % LORE.size()
		lore.text = LORE[_lore_i]
	match state:
		"intro":
			poll_load()
			if _intro_over:
				state = "loading"
		"loading":
			poll_load()
		"building":
			build_game()

func poll_load() -> void:
	var status_progress := []
	var status := ResourceLoader.load_threaded_get_status(GAME_SCENE, status_progress)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		Trace.once("scène chargée")
		set_progress(70.0)
		if state == "loading":
			pct.text = "Le village sort de l'eau…"
			state = "building"   # construit à la trame suivante, une fois ce texte affiché
	elif status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		set_progress(70.0 * float(status_progress[0]) if status_progress.size() else progress)
	else:
		push_error("Chargement impossible : " + GAME_SCENE)
		state = "done"

func build_game() -> void:
	var scene: PackedScene = ResourceLoader.load_threaded_get(GAME_SCENE)
	Trace.mark("construction du village")
	game = scene.instantiate()
	add_child(game)
	move_child(game, 0)
	Trace.mark("village construit")
	# BOOT-002 : l'interface du jeu, construite derrière l'écran de chargement, avalait les touchers
	# (clics émulés et boutons du titre cachés dessous) : « Toucher pour jouer » ne réagissait plus.
	_game_input(false)
	set_progress(100.0)
	state = "ready"
	go.visible = true
	go.grab_focus()
	ready_to_play.emit()

## BOOT-002 (Claude Inter) : l'interface du jeu reste sourde tant que l'écran de chargement est là,
## pour que ni ses boutons cachés ni sa capture des clics émulés ne volent le toucher.
func _game_input(on: bool) -> void:
	var ui = game.get("ui") if game else null
	if ui is Node:
		ui.set_process_input(on)
		ui.set_process_unhandled_input(on)

## CRASH-001 suite (Claude) : sur téléphone, les Button de cet écran ne recevaient jamais le doigt.
## ui.gd (dans la partie, qui reçoit l'entrée avant l'interface) consomme les clics souris émulés
## depuis le tactile (device -1). Le relâcher du doigt est donc traité ici : n'importe où quand
## le jeu est prêt (« Toucher pour jouer »), sur le bouton pour fermer le rapport.
func _input(e: InputEvent) -> void:
	if state == "done" or not (e is InputEventScreenTouch) or e.pressed or e.canceled:
		return
	if is_instance_valid(registre):
		return   # la console du Registre gère ses propres touchers
	if registre_btn and registre_btn.get_global_rect().has_point(e.position):
		get_viewport().set_input_as_handled()
		open_registre()
		return
	var panel := screen.get_node_or_null("Rapport")
	if panel:
		var close: Control = panel.get_node("Fermer")
		if close.get_global_rect().has_point(e.position):
			get_viewport().set_input_as_handled()
			panel.queue_free()
		return
	if state == "ready":
		get_viewport().set_input_as_handled()
		start()

## Le Registre (Claude) : ouvre la console par-dessus l'écran de chargement.
func open_registre() -> void:
	if is_instance_valid(registre) or state == "done":
		return
	Trace.mark("registre ouvert")
	registre = RegistreConsole.new()
	registre.name = "RegistreConsole"
	add_child(registre)

func start() -> void:
	if state != "ready" or is_instance_valid(registre):
		return
	state = "done"
	Trace.mark("toucher pour jouer")
	add_child(TraceWatch.new())
	_game_input(true)
	var ui = game.get("ui")
	if ui:
		ui.dispatch("play")
	Trace.mark("page jeu ouverte")
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	go.disabled = true
	var t := create_tween()
	t.tween_property(screen, "modulate:a", 0.0, 0.3)
	t.tween_callback(layer.queue_free)

## CRASH-001 (Claude) : le lancement précédent s'est arrêté avant d'être stable. Le rapport est
## affiché par-dessus l'écran de chargement pour être photographié, puis fermé d'un toucher.
func show_report(report: String) -> void:
	var panel := ColorRect.new()
	panel.name = "Rapport"
	panel.color = Color(Look.NUIT, 0.97)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.add_child(panel)
	var head := Label.new()
	head.text = "LE JEU S'EST ARRÊTÉ LA DERNIÈRE FOIS. FAIS UNE CAPTURE D'ÉCRAN ET ENVOIE-LA."
	head.add_theme_font_override("font", Look.font(Look.BOLD_FONT))
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Look.PAPIER)
	head.position = Vector2(18, 10)
	head.size = Vector2(924, 24)
	panel.add_child(head)
	var body := Label.new()
	body.text = report
	body.add_theme_font_override("font", Look.font(Look.TEXT_FONT))
	body.add_theme_font_size_override("font_size", 10)
	body.add_theme_color_override("font_color", Look.CIEL)
	body.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	body.clip_text = true
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 18
	body.offset_top = 40
	body.offset_right = -18
	body.offset_bottom = -66
	panel.add_child(body)
	var close := Button.new()
	close.text = "FERMER LE RAPPORT"
	close.add_theme_font_size_override("font_size", 15)
	close.add_theme_stylebox_override("normal", Look.plate(Look.PAPIER))
	close.add_theme_stylebox_override("hover", Look.plate(Look.PAPIER))
	close.add_theme_stylebox_override("pressed", Look.plate(Look.CIEL, false))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close.add_theme_color_override(k, Look.PRUSSE)
	close.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	close.offset_left = -130
	close.offset_right = 130
	close.offset_top = -60
	close.offset_bottom = -8
	close.name = "Fermer"
	close.pressed.connect(panel.queue_free)
	panel.add_child(close)
