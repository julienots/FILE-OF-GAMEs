extends Node3D
## Le lore de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « crée un lore, une histoire animée »).
## Cohérent avec narrative/ (Claude) : le vieux bourg noyé pour sauver celui-ci, la vanne du déversoir,
## la cloche sans battant, le cinquième nom. Deux parties :
##  1. un prologue animé au premier lancement : huit plans de caméra au-dessus des lieux, bandes noires,
##     narration en surimpression ; toucher pour passer ;
##  2. dix pages à trouver dans le monde (Agir pour lire), reprises dans le journal, sauvegardées.

const R = preload("res://hunt/rigmesh.gd")
const WORLD = preload("res://world.gd")
const SHOT := 6.5

## [position caméra départ, arrivée, point regardé, texte]
const SHOTS := [
	[Vector3(-40, 38, 95), Vector3(-10, 26, 55), Vector3(0, 0, 0), "Val-des-Cendres, automne 1891."],
	[Vector3(60, 14, -40), Vector3(70, 10, -48), Vector3(78, 2, -62), "En 1887, pour sauver le bourg d'en haut, les notables ont ouvert la vanne du déversoir."],
	[Vector3(5, 12, 70), Vector3(12, 8, 78), Vector3(26, 2, 90), "Cendres-le-Bas a disparu sous l'eau en une nuit. Cinq noms manquent au registre."],
	[Vector3(-12, 6, -28), Vector3(-6, 9, -32), Vector3(0, 9, -45), "Depuis, la cloche de Sainte-Cendre n'a plus de battant. Pourtant, chaque automne, elle sonne."],
	[Vector3(-14, 5, 28), Vector3(-7, 6, 30), Vector3(0, 3, 44), "Les Verne ont signé l'ordre. Ils dînent encore aux chandelles, au bout de la grand-rue."],
	[Vector3(-58, 10, 66), Vector3(-63, 7, 70), Vector3(-74, 4, 82), "Au fond des bois, tous les noyés ne font plus qu'un. Le Grand Noyé dort le jour. La nuit, il marche."],
	[Vector3(66, 6, 32), Vector3(70, 5, 36), Vector3(80, 1.5, 44), "L'Ordre de Saint-Gral est venu brûler ce qu'il ne comprend pas. Ses chasseurs ont des fusils et pas de pitié."],
	[Vector3(-30, 6, 26), Vector3(-34, 3.2, 30), Vector3(-38, 1, 36), "Et toi, tu es remonté du lac. Cette nuit, les fenêtres sont allumées."],
]

## [id, titre, position, texte]
const PAGES := [
	["registre", "Registre paroissial, novembre 1887", Vector3(1.6, 0, -40.5),
		"Disparus dans la crue de Cendres-le-Bas, nuit du 11 au 12 novembre :\nMathurin Aubel, meunier.\nLéonie Fayard, et l'enfant qu'elle portait.\nCélestine Roux, qui devait se marier le lendemain.\nLe vieux Grégoire, sonneur.\n\nLe cinquième nom a été gratté au couteau. On devine encore : « le passeur »."],
	["verne", "Lettre d'Armand Verne à son frère", Vector3(-36, 0, -81.4),
		"Gustave,\nLe conseil a voté. J'ai signé le premier. L'eau prendra le bas, le haut sera sauvé, et nos terres avec. Les gens d'en bas ne sont pas des gens de chez nous, tu le sais.\nBrûle cette lettre. Nous dormirons dans la crypte, un jour, au sec.\nA."],
	["garde", "Carnet du garde-vanne", Vector3(71.4, 0, -66),
		"12 novembre. J'ai tourné la roue moi-même, sur ordre. L'eau a crié en passant la vanne. Pas l'eau. Eux.\n3 décembre. Quelque chose remonte le chenal à sec chaque nuit. Ça laisse des traces de mains.\n14 décembre. Il m'a regardé avec six yeux. Je pars demain. Je ne partirai pas."],
	["ordre", "Ordre de mission, évêché de Rodez", Vector3(77, 0, 41),
		"Au frère Anselme, chasseur de l'Ordre de Saint-Gral.\nVous purgerez Val-des-Cendres de la bête du lac par le fer, le feu et la prière. Les habitants qui l'auraient nourrie, cachée ou vue sans la dénoncer seront traités comme elle.\nL'an dernier, deux fermes ont brûlé pour un loup. Que cette fois soit la bonne."],
	["moulin", "Prière clouée sur la porte du moulin", Vector3(-82, 0, -20.4),
		"Saint Gral, garde-nous de l'eau qui marche.\nGarde-nous de la dame en blanc qui va à l'envers.\nGarde-nous de celui qui n'a pas de visage et qui ouvre la tête pour manger.\nGarde-nous du grand qui dort dans la fosse.\nEt garde-nous de nous-mêmes, qui avons ouvert la vanne."],
	["fosse", "Dessin d'enfant, au bord de la fosse", Vector3(-62, 0, 78),
		"(Un bonhomme immense, au crayon, avec des petits bonshommes dans le ventre. En dessous, d'une écriture appliquée :)\n« Le grand monsieur a tous les gens d'en bas dans lui. Il les cherche. Il cherche le passeur. Maman dit qu'il ne rentre pas dans les maisons parce que les maisons ne sont pas à lui. »"],
	["noces", "Faire-part de mariage, gonflé d'eau", Vector3(18, 0, 84),
		"Monsieur et Madame Roux ont l'honneur de vous faire part du mariage de leur fille Célestine avec Monsieur Basile Fayard, en l'église de Cendres-le-Bas, le 12 novembre 1887.\n\nAu dos, d'une autre main : « Elle a attendu à l'autel. L'eau est arrivée avant lui. Elle sourit toujours. Elle marche à l'envers pour revenir en arrière. »"],
	["guet", "Consigne du guet, clouée au réverbère", Vector3(5.2, 0, 4.8),
		"Hector, Mélanie :\nRonde des deux allées de la tombée de la nuit à l'aube. Lanterne allumée, toujours.\nAu moindre cri, accourez. Si vous voyez la chose, ne l'approchez pas : suivez-la de loin et sonnez le tocsin.\nSi le grand descend des bois, éteignez tout et rentrez. On ne sonne pas pour lui. Personne ne viendrait."],
	["berthe", "Mot de Berthe, glissé sous la porte du manoir", Vector3(2.4, 0, 36.6),
		"Madame,\nJ'ai encore entendu gratter sous la cave. Monsieur Armand dit que ce sont les rats. Les rats ne pleurent pas.\nLes enfants ont caché la poupée au grenier, celle qui vient d'en bas. Je ne la toucherai pas.\nJe vous rends mon tablier à la Saint-Martin.\nBerthe"],
	["passeur", "Note sans signature, au repaire", Vector3(-35.5, 0, 34),
		"Tu passais les gens d'une rive à l'autre, avec ta barque, pour deux sous.\nCette nuit-là, tu en as passé quatre vers le haut avant que l'eau ne te prenne.\nIls ont gratté ton nom quand même.\nAlors souviens-toi d'eux, puisqu'ils t'ont oublié. Une fenêtre après l'autre."],
]

var hunt: Node
var seen := false
var found := {}
var playing := false
var _t := 0.0
var _cam: Camera3D
var _layer: CanvasLayer
var _caption: Label
var _skip: Label
var _bars: Array[ColorRect] = []
var _marks := {}

func _ready() -> void:
	for p in PAGES:
		var m := Node3D.new()
		m.position = p[2] + Vector3(0, 0.03, 0)
		m.rotation.y = float(p[0].length())
		add_child(m)
		var st := R.begin()
		R.rod(st, Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0), 0.012, 0.012, Color.WHITE, 4, 18.0)
		var sheet := R.part(m, st, Vector3.ZERO, R.glow(Color("efe6cf"), 0.6))
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pin := R.begin()
		R.rod(pin, Vector3(0, 0, 0), Vector3(0, 0.05, 0), 0.02, 0.01, Color("7a0c10"), 5)
		R.part(m, pin)
		_marks[p[0]] = m

# --- Pages ------------------------------------------------------------------------------------------

func page_near(pos: Vector3) -> int:
	for i in PAGES.size():
		var at: Vector3 = PAGES[i][2]
		if Vector2(at.x - pos.x, at.z - pos.z).length() < 1.8 and absf(at.y - pos.y) < 2.0:
			return i
	return -1

func prompt(pos: Vector3) -> String:
	var i := page_near(pos)
	if i < 0:
		return ""
	return "%s · Agir pour lire" % ("Page déjà lue" if found.has(PAGES[i][0]) else "Une page déchirée")

func read(i: int) -> void:
	var p: Array = PAGES[i]
	var first := not found.has(p[0])
	found[p[0]] = true
	_marks[p[0]].scale = Vector3.ONE * 0.7
	hunt.ui.read(p[1], p[3] + "\n\n— Page %d sur %d trouvée." % [found.size(), PAGES.size()])
	if first and found.size() == PAGES.size():
		hunt.ui.note("Tu as retrouvé toute l'histoire de Val-des-Cendres.")

func journal() -> String:
	var out := "\n\nPages retrouvées : %d / %d" % [found.size(), PAGES.size()]
	for p in PAGES:
		if found.has(p[0]):
			out += "\n\n· %s\n%s" % [p[1], p[3]]
	return out

func serialize() -> Dictionary:
	return {"seen": seen, "found": found.keys()}

func restore(data) -> void:
	if not data is Dictionary:
		return
	seen = data.get("seen", false) == true
	var f = data.get("found", [])
	if f is Array:
		for k in f:
			for p in PAGES:
				if p[0] == k:
					found[k] = true
					_marks[k].scale = Vector3.ONE * 0.7

# --- Prologue animé ---------------------------------------------------------------------------------

func play() -> void:
	## Huit plans au crépuscule, bandes noires, narration. Toucher (ou une touche) pour passer.
	if playing:
		return
	playing = true
	seen = true
	_t = 0.0
	hunt.air.clock = 30.0
	hunt.village.update_routine(true)
	_cam = Camera3D.new()
	_cam.fov = 60
	add_child(_cam)
	_cam.current = true
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		if top:
			bar.anchor_bottom = 0.12
		else:
			bar.anchor_top = 0.84
			bar.anchor_bottom = 1.0
		_layer.add_child(bar)
		_bars.append(bar)
	_caption = Label.new()
	_caption.anchor_left = 0.08
	_caption.anchor_right = 0.92
	_caption.anchor_top = 0.845
	_caption.anchor_bottom = 0.99
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 20)
	_caption.add_theme_color_override("font_color", Color("efe6cf"))
	_layer.add_child(_caption)
	_skip = Label.new()
	_skip.text = "Toucher pour passer"
	_skip.anchor_left = 0.75
	_skip.anchor_right = 0.98
	_skip.anchor_top = 0.02
	_skip.anchor_bottom = 0.1
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip.add_theme_font_size_override("font_size", 14)
	_skip.add_theme_color_override("font_color", Color(0.9, 0.85, 0.75, 0.6))
	_layer.add_child(_skip)
	hunt.ui.visible = false
	hunt.player.set_physics_process(false)
	hunt.player.pad.visible = false
	hunt.dread.play_far("bell", Vector3(0, 12, -45))

func _input(e: InputEvent) -> void:
	if not playing or _t < 0.6:
		return
	if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed):
		get_viewport().set_input_as_handled()
		finish()

func _process(dt: float) -> void:
	if not playing:
		return
	_t += dt
	var i := int(_t / SHOT)
	if i >= SHOTS.size():
		finish()
		return
	var k := fmod(_t, SHOT) / SHOT
	var s: Array = SHOTS[i]
	var e := k * k * (3.0 - 2.0 * k)
	var from: Vector3 = (s[0] as Vector3).lerp(s[1], e)
	_cam.look_at_from_position(from, s[2])
	_caption.text = s[3]
	# Le texte apparaît, reste, puis s'efface ; un fondu au noir entre deux plans.
	_caption.modulate.a = clampf(minf(k * 4.0, (1.0 - k) * 5.0), 0.0, 1.0)
	var fade := clampf(1.0 - minf(k * 6.0, (1.0 - k) * 8.0), 0.0, 1.0)
	_bars[0].anchor_bottom = 0.12 + 0.38 * fade
	_bars[1].anchor_top = 0.84 - 0.34 * fade

func finish() -> void:
	if not playing:
		return
	playing = false
	if is_instance_valid(_cam):
		_cam.queue_free()
	if is_instance_valid(_layer):
		_layer.queue_free()
	_bars.clear()
	hunt.ui.visible = true
	hunt.player.set_physics_process(true)
	hunt.player.pad.visible = hunt.player.enabled and not hunt.get_tree().paused
	hunt.player.camera.current = true
	hunt.ui.toast("Les fenêtres sont allumées. Ils ne savent pas que tu regardes.")
	hunt.dirty = true
