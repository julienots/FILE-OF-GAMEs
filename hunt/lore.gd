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
## [départ, arrivée, cible, texte, heure du jeu (0 = 18 h, 60 = pleine nuit)] ; la salle à manger est en repère du manoir.
const SHOTS := [
	[Vector3(1.6, 3.4, 37), Vector3(.9, 1.8, 27), Vector3(0, 3.4, -10), "Val-des-Cendres, automne 1891.", 6.0],
	[Vector3(68.6, 11.0, -46.4), Vector3(71.6, 8.4, -50.4), Vector3(78, 3.0, -62), "En 1887, pour sauver le bourg d'en haut, les notables ont ouvert la vanne du déversoir.", 14.0],
	[Vector3(17, 4.6, 73), Vector3(19.5, 3.0, 77), Vector3(27, 4.2, 91), "Cendres-le-Bas a disparu sous l'eau en une nuit. Cinq noms manquent au registre.", 9.0],
	[Vector3(-4.6, 10.5, -38), Vector3(-3.1, 10.8, -40.4), Vector3(0, 11.2, -45), "Depuis, la cloche de Sainte-Cendre n'a plus de battant. Pourtant, chaque automne, elle sonne.", 12.0],
	[Vector3(-2.6, 1.75, 3.3), Vector3(-3.5, 1.5, 2.3), Vector3(-6.0, .95, -1.2), "Les Verne ont signé l'ordre. Ils dînent encore aux chandelles, au bout de la grand-rue.", 30.0],
	[Vector3(-63, 1.5, 68), Vector3(-67.5, 1.1, 73.5), Vector3(-74, 3.8, 82), "Au fond des bois, tous les noyés ne font plus qu'un. Le Grand Noyé dort le jour. La nuit, il marche.", 40.0],
	[Vector3(75.5, 2.7, 37.5), Vector3(77.2, 2.2, 40), Vector3(81.5, 1.0, 45.5), "L'Ordre de Saint-Gral est venu brûler ce qu'il ne comprend pas. Ses chasseurs ont des fusils et pas de pitié.", 236.0],
	[Vector3(-1.0, .9, 8.4), Vector3(4.7, 1.6, 12.3), Vector3(11.5, 1.35, 11.0), "Et toi, tu es remonté du lac. Cette nuit, les fenêtres sont allumées.", 10.0],
]
const CAMPFIRE := 6   # les chasseurs sont au feu, pas en battue
const INDOORS := 4   # plan tourné dans la salle à manger des Verne

## [id, titre, position, texte]
const PAGES := [
	["registre", "Registre paroissial, novembre 1887", Vector3(1.6, 0, -40.5),
		"Disparus dans la crue de Cendres-le-Bas, nuit du 11 au 12 novembre :\nMathurin Aubel, meunier.\nLéonie Fayard, lavandière.\nCélestine Roux, qui devait se marier le lendemain.\nLe vieux Grégoire, sonneur.\n\nLe cinquième nom a été gratté au couteau. On devine encore : « le passeur »."],
	["verne", "Lettre d'Armand Verne à son frère", Vector3(-36, 0, -81.4),
		"Gustave,\nLe conseil a voté. J'ai signé le premier. L'eau prendra le bas, le haut sera sauvé, et nos terres avec. Les gens d'en bas ne sont pas des gens de chez nous, tu le sais.\nBrûle cette lettre. Nous dormirons dans la crypte, un jour, au sec.\nA."],
	["garde", "Carnet du garde-vanne", Vector3(71.4, 0, -66),
		"12 novembre. J'ai tourné la roue moi-même, sur ordre. L'eau a crié en passant la vanne. Pas l'eau. Eux.\n3 décembre. Quelque chose remonte le chenal à sec chaque nuit. Ça laisse des traces de mains.\n14 décembre. Il m'a regardé avec six yeux. Je pars demain. Je ne partirai pas."],
	["ordre", "Ordre de mission, évêché de Rodez", Vector3(77, 0, 41),
		"Au frère Anselme, chasseur de l'Ordre de Saint-Gral.\nVous purgerez Val-des-Cendres de la bête du lac par le fer, le feu et la prière. Les habitants qui l'auraient nourrie, cachée ou vue sans la dénoncer seront traités comme elle.\nL'an dernier, deux fermes ont brûlé pour un loup. Que cette fois soit la bonne."],
	["moulin", "Prière clouée sur la porte du moulin", Vector3(-82, 0, -20.4),
		"Saint Gral, garde-nous de l'eau qui marche.\nGarde-nous de la dame en blanc qui va à l'envers.\nGarde-nous de celui qui n'a pas de visage et qui ouvre la tête pour manger.\nGarde-nous du grand qui dort dans la fosse.\nEt garde-nous de nous-mêmes, qui avons ouvert la vanne."],
	["fosse", "Dessin au crayon, au bord de la fosse", Vector3(-62, 0, 78),
		"(Un bonhomme immense, au crayon, avec des petits bonshommes dans le ventre. En dessous, d'une écriture tremblée :)\n« Le grand monsieur a tous les gens d'en bas dans lui. Il les cherche. Il cherche le passeur. Ma mère disait qu'il ne rentre pas dans les maisons parce que les maisons ne sont pas à lui. »"],
	["noces", "Faire-part de mariage, gonflé d'eau", Vector3(18, 0, 84),
		"Monsieur et Madame Roux ont l'honneur de vous faire part du mariage de leur fille Célestine avec Monsieur Basile Fayard, en l'église de Cendres-le-Bas, le 12 novembre 1887.\n\nAu dos, d'une autre main : « Elle a attendu à l'autel. L'eau est arrivée avant lui. Elle sourit toujours. Elle marche à l'envers pour revenir en arrière. »"],
	["guet", "Consigne du guet, clouée au réverbère", Vector3(5.2, 0, 4.8),
		"Hector, Mélanie :\nRonde des deux allées de la tombée de la nuit à l'aube. Lanterne allumée, toujours.\nAu moindre cri, accourez. Si vous voyez la chose, ne l'approchez pas : suivez-la de loin et sonnez le tocsin.\nSi le grand descend des bois, éteignez tout et rentrez. On ne sonne pas pour lui. Personne ne viendrait."],
	["berthe", "Mot de Berthe, glissé sous la porte du manoir", Vector3(2.4, 0, 36.6),
		"Madame,\nJ'ai encore entendu gratter sous la cave. Monsieur Armand dit que ce sont les rats. Les rats ne pleurent pas.\nQuelqu'un a remonté la poupée au grenier, celle qui vient d'en bas. Je ne la toucherai pas.\nJe vous rends mon tablier à la Saint-Martin.\nBerthe"],
	["passeur", "Note sans signature, au repaire", Vector3(-35.5, 0, 34),
		"Tu passais les gens d'une rive à l'autre, avec ta barque, pour deux sous.\nCette nuit-là, tu en as passé quatre vers le haut avant que l'eau ne te prenne.\nIls ont gratté ton nom quand même.\nAlors souviens-toi d'eux, puisqu'ils t'ont oublié. Une fenêtre après l'autre."],
]

## Échos : ce que sont devenus les quatre que le passeur avait sauvés, et qui a gratté son nom. Un par lieu lointain,
## [id, titre, lieu, position dans le lieu, texte]. Comptés à part des dix pages (chapitre VII).
const ECHOES := [
	["ferme", "Cahier de Jeanne Aubrac", "Ferme des Aubrac", Vector3(9, 0, -5.4),
		"Je suis la première qu'il a passée. Il n'a pas voulu mes deux sous.\n\nDepuis la Toussaint, ils viennent à la fenêtre. Trempés, sans un mot. Ils cherchent leurs habits. Alors j'ai mis leurs habits sur des croix de bois, dans le champ, pour qu'ils sachent où aller.\n\nCe matin j'ai compté neuf épouvantails. J'en avais planté huit."],
	["halte", "Rapport du chef de halte Firmin Laurac", "Halte de Saint-Gral", Vector3(-6.6, .85, 2.2),
		"12 novembre 1888, 23 h 40. L'express n'a pas ralenti. Un homme se tenait sur la voie, une lanterne au bout du bras. Il la levait doucement, comme on hèle un bac.\n\nJe l'ai reconnu. L'an dernier, à la même heure, il m'avait sorti de l'eau par le col.\n\nJ'aurais dû monter avec les autres."],
	["sanatorium", "Dossier de Rose Tavel, vingt-six ans", "Sanatorium Sainte-Agathe", Vector3(12.6, .1, -2.6),
		"Troisième rescapée de la crue. Calme le jour. La nuit, elle parle à l'eau de sa cuvette et attend la réponse.\n\nElle répète qu'il faut cinq noms pour que l'eau se referme, et qu'on n'en a donné que quatre.\n\nSéance du 9 : je lui ai demandé le cinquième. Toutes les cuvettes du couloir ont débordé."],
	["foire", "Affiche de Barnave, montreur de curiosités", "Foire Barnave", Vector3(-9, 0, -2.4),
		"L'HOMME DU LAC ! Repêché vivant après onze jours sous l'eau ! Il ne parle pas, il ne mange pas, il vous regarde ! Cinq sous.\n\nAu dos, au crayon : « Il m'avait passé pour rien, cette nuit-là. Je l'ai reconnu tout de suite. Je l'ai montré quand même. Le troisième soir, la cage était ouverte de l'intérieur. »"],
	["abbaye", "Confession du frère archiviste", "Abbaye de Roc-Noir", Vector3(0, .06, -8.3),
		"C'est moi qui ai gratté le nom. L'évêque me tenait la main.\n\n« Un noyé qui a son nom sur une pierre se repose, disait-il. Un noyé sans nom reste debout. Et tant qu'une bête rôde dans le Val, le Val a besoin de nous. »\n\nNous n'avons pas chassé le monstre. Nous l'avons fait."],
	["mine", "Carnet du porion", "Mine du Fer-Rouge", Vector3(1.2, .05, -30),
		"Nous sommes sous le lac, je l'ai mesuré trois fois. Le filon est tiède. Ce n'est pas du fer : ça bat.\n\nLes hommes disent que le Val a toujours nourri quelque chose, et que l'eau de 1887 n'a fait que lui apporter le repas.\n\nOn remonte demain. J'ai promis de laisser la lampe allumée."],
	["marais", "Recette de Mathilde, guérisseuse", "Marais des Pendus", Vector3(-.6, .6, -3.6),
		"Pour rendre son nom à un noyé.\n\nQu'il retrouve ce qu'ont dit ceux qui lui doivent la vie, et ceux qui lui ont pris la sienne. Qu'il rentre chez lui, de nuit. Qu'il s'assoie à sa table.\n\nPersonne ne peut le faire à sa place. S'il préfère rester une bête, laissez-le. On a le droit de ne pas pardonner."],
	["passage", "Livre de passage", "Maison du Passeur", Vector3(.6, .1, -.4),
		"11 novembre 1887.\nJeanne Aubrac, passée. Pas payé.\nFirmin Laurac, passé. Pas payé.\nRose Tavel, passée. Pas payé.\nBarnave, le forain, trente ans et peur du noir. Passé. Pas payé.\nIl reste du monde en bas. J'y retourne.\n\nC'est ton écriture."],
]

var hunt: Node
var echoes := {}
var _echo_at := {}
var seen := false
var found := {}
var playing := false
var _t := 0.0
var _shot := -1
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
	for e in ECHOES:
		_mark_echo(e)

func _mark_echo(e: Array) -> void:
	var z: Array = WORLD.ZONES[e[2]]
	_echo_at[e[0]] = Transform3D(Basis(Vector3.UP, z[3]), z[0]) * (e[3] as Vector3)
	var m := Node3D.new()
	m.position = _echo_at[e[0]] + Vector3(0, 0.03, 0)
	m.rotation.y = float(e[0].length())
	add_child(m)
	var st := R.begin()
	R.rod(st, Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.016, 0.016, Color.WHITE, 4, 16.0)
	var sheet := R.part(m, st, Vector3.ZERO, R.glow(Color("a9d8c4"), 0.8))
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks[e[0]] = m

func echo_near(pos: Vector3) -> int:
	for i in ECHOES.size():
		var at: Vector3 = _echo_at[ECHOES[i][0]]
		if Vector2(at.x - pos.x, at.z - pos.z).length() < 1.9 and absf(at.y - pos.y) < 2.0:
			return i
	return -1

func read_echo(i: int) -> void:
	var e: Array = ECHOES[i]
	echoes[e[0]] = true
	_marks[e[0]].scale = Vector3.ONE * 0.7
	hunt.ui.read(e[1], e[4] + "\n\n— Écho %d sur %d." % [echoes.size(), ECHOES.size()])
	hunt.dread.play_far("breath", hunt.player.global_position + Vector3(0, 1, 1.5))
	hunt.dirty = true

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
		var k := echo_near(pos)
		return "" if k < 0 else "%s · Agir pour lire" % ("Écho déjà lu" if echoes.has(ECHOES[k][0]) else "Un écho du passé")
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
	out += "\n\nÉchos : %d / %d" % [echoes.size(), ECHOES.size()]
	for e in ECHOES:
		out += ("\n\n· %s\n%s" % [e[1], e[4]]) if echoes.has(e[0]) else "\n· %s : rien trouvé encore" % e[2]
	return out

func serialize() -> Dictionary:
	return {"seen": seen, "found": found.keys(), "echoes": echoes.keys()}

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
	var heard = data.get("echoes", [])
	if heard is Array:
		for k in heard:
			for e in ECHOES:
				if e[0] == k:
					echoes[k] = true
					_marks[k].scale = Vector3.ONE * 0.7

# --- Prologue animé ---------------------------------------------------------------------------------

func play() -> void:
	## Huit plans au crépuscule, bandes noires, narration. Toucher (ou une touche) pour passer.
	if playing:
		return
	playing = true
	seen = true
	_t = 0.0
	_shot = -1
	_cam = Camera3D.new()
	_cam.fov = 52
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
	if i != _shot:      # l'heure ne saute que dans le noir, entre deux plans
		_shot = i
		hunt.air.clock = s[4]
		hunt.village.update_routine(true)
		if i == CAMPFIRE and hunt.hunters:
			hunt.hunters.gather()
	# Tenue à la main : la caméra respire.
	var from: Vector3 = (s[0] as Vector3).lerp(s[1], e) + Vector3(sin(_t * .9) * .025, sin(_t * 1.35 + 1.0) * .02, 0)
	var to: Vector3 = s[2] + Vector3(sin(_t * .7 + 2.0), sin(_t * .55), 0) * .05
	if i == INDOORS:
		from = hunt.manor.FRAME * from
		to = hunt.manor.FRAME * to
	_cam.look_at_from_position(from, to)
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
	hunt.air.clock = 30.0   # la première nuit commence au crépuscule, intro passée ou non
	hunt.village.update_routine(true)
	hunt.ui.toast("Les fenêtres sont allumées. Ils ne savent pas que tu regardes.")
	hunt.dirty = true
