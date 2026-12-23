extends Node
## Démarrage : studio, chargement, titre, partie, pause.
var jeu: Node3D
var menus: CanvasLayer
var splash: CanvasLayer
var etat := "charge"
static var rapide := false            # tests : ni intro ni attente

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; get_tree().set_auto_accept_quit(false); get_tree().quit_on_go_back = false; DisplayServer.screen_set_keep_on(true); Engine.max_fps = 60
	splash = preload("res://scripts/splash.gd").new(); add_child(splash); menus = preload("res://scripts/menus.gd").new(); add_child(menus); menus.choix.connect(_choix)
	if not rapide: await get_tree().process_frame; await splash.studio()
	splash.chargement(); await get_tree().process_frame; await get_tree().process_frame
	jeu = load("res://scripts/jeu.gd").new(); jeu.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(jeu); jeu.construit()
	while not jeu.pret: splash.progres = jeu.progres; await get_tree().process_frame
	splash.progres = 1.0; jeu.hud.pause.connect(ouvre_pause); jeu.fin_atteinte.connect(func(): await titre(); _noir(0.0, 1.5))
	if not rapide: await splash.toucher
	splash.ferme(); titre()

func titre() -> void:
	etat = "titre"; get_tree().paused = false; jeu.arrete(); jeu.heure = 6.55; Son.ambiance({"m_titre": 1.0, "a_aube": .7}); var t: Array = jeu.troupeau(); jeu.joueuse.devient("poule"); jeu.joueuse.visible = true; Etat.partie = Etat.NEUVE.duplicate(true); jeu.aspect()
	jeu.joueuse.place(jeu.pose(Vector3(1.6, 0, 6.6)), 2.7); for p in t: p.zone = Rect2(-3, 4, 8, 4)
	var c: Vector3 = jeu.pose(Vector3(.6, 0, 8.3)); jeu.vue.plan(c + Vector3(0, .40, 0), c + Vector3(.7, .62, .5), jeu.pose(Vector3(0, 0, 2.6)) + Vector3(-.4, .95, 0), 26.0, 52.0); menus.titre()

func _choix(q: String) -> void:
	if q.begins_with("chapitre:"): Etat.rejoue(int(q.get_slice(":", 1))); _part(); return
	match q:
		"nouvelle": Etat.nouvelle(); _part()
		"continue": Etat.charge(); _part()
		"reprend": menus.ferme(); get_tree().paused = false; etat = "jeu"
		"etape": Etat.charge(); get_tree().paused = false; _part()
		"titre":
			if jeu.recit and jeu.recit.libre: jeu.sauve()
			await _noir(1.0, .4); titre(); _noir(0.0, .8)
func _part() -> void:
	menus.ferme(); etat = "jeu"; get_tree().paused = false; await _noir(1.0, .5)
	for p in jeu.poules: p.zone = Rect2(-11.5, 3.2, 23, 6.2)
	jeu.commence()
func _noir(a: float, t: float) -> void: jeu.hud.visible = true; get_tree().paused = false; await jeu.hud.voile(a, t)
func ouvre_pause() -> void:
	if etat != "jeu" or get_tree().paused: return
	etat = "pause"; jeu.hud.relache_tout(); get_tree().paused = true; menus.pause()

func _notification(n: int) -> void:
	if n == NOTIFICATION_WM_GO_BACK_REQUEST: _recule()
	elif n in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and OS.has_feature("mobile"):
		if etat == "jeu" and jeu and jeu.recit and jeu.recit.libre: jeu.sauve()
	if n == NOTIFICATION_APPLICATION_PAUSED: ouvre_pause()
	elif n == NOTIFICATION_WM_CLOSE_REQUEST: get_tree().quit()
func _recule() -> void:
	if etat == "jeu": ouvre_pause()
	elif menus and menus.page != "": menus.retour()
func _unhandled_input(e: InputEvent) -> void: if e.is_action_pressed("ui_cancel"): _recule()
