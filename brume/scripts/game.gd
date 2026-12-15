extends Node
## Persistent state: settings, story progress, save/load (atomic), story texts.

const SAVE_PATH := "user://brume_save.json"
const SETTINGS_PATH := "user://brume_settings.cfg"
const SAVE_VERSION := 1

var settings := {
	"quality": 1,
	"cam_sensitivity": 1.0,
	"invert_y": false,
	"sfx_volume": 0.9,
	"music_volume": 0.7,
	"haptics": true,
}

var state := {}

const LIGHTHOUSE_ORDER := ["sterne", "corbeaux", "kerhaven", "recif", "veuve"]

const INTRO := [
	["", "Archipel de Vesper. Trois hivers depuis que les phares se sont éteints."],
	["", "La même nuit, les cinq lumières sont mortes. Et la Brume est montée."],
	["Mara", "Grand-père disait que la Brume n'aime pas qu'on se souvienne."],
	["Mara", "Il est parti la rallumer, seul, avec la Sterne. On a retrouvé la barque. Pas lui."],
	["Mara", "Alors c'est à moi. Un phare après l'autre."],
]

const LIGHTHOUSE_TEXT := {
	"sterne": [["Mara", "La lampe est froide, mais la mèche est neuve. Quelqu'un est passé ici."], ["Mara", "...Grand-père. Ton écriture, sur le mur : « Garde la flamme, pas la peur. »"], ["", "Le Phare de la Sterne brille à nouveau. La Brume recule à l'ouest."]],
	"corbeaux": [["Mara", "Les corbeaux ne s'envolent pas. Ils regardent la lumière comme s'ils l'attendaient."], ["Mara", "Il a gravé nos deux prénoms dans la rambarde. Le mien est tout frais."], ["", "Le Phare des Corbeaux s'allume. Les falaises sortent de l'ombre."]],
	"kerhaven": [["Mara", "Kerhaven. C'est ici que maman est née. Il n'y a plus personne."], ["Mara", "Sur la table du gardien, une carte : cinq cercles, et un œil au milieu."], ["", "Le Phare de Kerhaven perce la nuit du nord."]],
	"recif": [["Mara", "Le Récif a coulé plus de bateaux que toutes les tempêtes."], ["Mara", "Sans cette lumière, personne ne rentre. Avec elle... peut-être."], ["", "Le Phare du Récif balaie les brisants. L'est respire."]],
	"veuve": [["Mara", "La Veuve. On dit que la gardienne a attendu son marin quarante ans."], ["Mara", "Elle n'a jamais éteint la lampe. C'est la Brume qui l'a fait."], ["", "Le Phare de la Veuve s'embrase. Il n'en reste qu'un."]],
}

const OEIL_LOCKED := [["Mara", "L'Œil reste sourd. La lampe ne répondra pas tant que les cinq autres ne brilleront pas."]]

const FINALE := [
	["Mara", "Cinq lumières. Elles se tournent toutes vers l'Œil."],
	["Mara", "Grand-père... je l'allume pour toi."],
	["", "La lampe de l'Œil s'éveille. Les cinq faisceaux se croisent au-dessus de l'archipel."],
	["", "La Brume se déchire. Pour la première fois depuis trois hivers, on voit l'horizon."],
	["Mara", "Là-bas... une barque. Une lanterne. Quelqu'un fait des signes."],
	["Aurel", "Je savais que tu viendrais, ma Sterne. Je me suis juste... perdu en route."],
	["", "Fin. Merci d'avoir navigué jusqu'ici. L'archipel reste ouvert : la mer est à toi."],
]

const BOTTLE_TEXTS := [
	"Bouteille 1 — « Si quelqu'un lit ceci : la Brume n'est pas un temps. Elle avance quand on oublie les noms. Je les répète à voix haute en ramant. » — A.",
	"Bouteille 2 — « Île Basse. La Sterne tire à gauche quand la mer vient de l'ouest. Garde un doigt de barre à droite. »",
	"Bouteille 3 — « Le Guet était un poste de signaux. Ils voyaient les phares s'éteindre un par un, cette nuit-là. Tous en même temps, sauf un : l'Œil s'est éteint le premier. »",
	"Bouteille 4 — « Aux Corbeaux, la falaise chante quand il va y avoir tempête. Quand tu l'entends, rentre. Ou tiens-toi bien. »",
	"Bouteille 5 — « J'ai vu une lumière sous l'eau, près de l'Îlot du Sel. Je crois que c'était un reflet. Je préfère le croire. »",
	"Bouteille 6 — « Kerhaven. Ta mère a appris à nager ici, Mara. Elle avait peur de l'eau noire. Elle a nagé quand même. »",
	"Bouteille 7 — « Le Récif. Ne passe jamais entre les deux roches du nord-est, même à marée haute. Surtout à marée haute. »",
	"Bouteille 8 — « Les phares ne sont pas que des lampes. Chacun garde les noms de ceux qui sont rentrés grâce à lui. C'est ce que la Brume veut effacer. »",
	"Bouteille 9 — « La Veuve m'a offert du thé. Elle m'a dit : un phare, c'est une promesse faite à quelqu'un qu'on ne voit pas. »",
	"Bouteille 10 — « Si tu trouves celle-ci, tu es allée plus loin que moi. Allume l'Œil. Je verrai la lumière, où que je sois. » — Grand-père",
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	reset_state()

func reset_state() -> void:
	state = {
		"version": SAVE_VERSION,
		"intro_done": false,
		"lit": [],
		"bottles": [],
		"oeil_lit": false,
		"boat": {"x": -120.0, "z": 1040.0, "yaw": 0.0, "docked_at": "vesper"},
		"weather": {},
		"play_time": 0.0,
		"discovered": ["vesper"],
	}

func has_save() -> bool:
	_recover_backup()
	return FileAccess.file_exists(SAVE_PATH)

## If the app died between the two renames of save_game(), restore the previous save.
func _recover_backup() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		return
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for cand in [SAVE_PATH.get_file() + ".bak", SAVE_PATH.get_file() + ".tmp"]:
		if dir.file_exists(cand):
			dir.rename(cand, SAVE_PATH.get_file())
			return

func save_game() -> bool:
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	var main_f := SAVE_PATH.get_file()
	var bak := main_f + ".bak"
	if dir.file_exists(main_f):
		if dir.file_exists(bak):
			dir.remove(bak)
		dir.rename(main_f, bak)
	var okr := dir.rename(tmp.get_file(), main_f) == OK
	if okr and dir.file_exists(bak):
		dir.remove(bak)
	return okr

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	reset_state()
	# validate & merge field by field
	state["intro_done"] = bool(data.get("intro_done", false))
	state["oeil_lit"] = bool(data.get("oeil_lit", false))
	state["play_time"] = float(data.get("play_time", 0.0))
	var lit: Array = []
	for v in _arr(data.get("lit", [])):
		if typeof(v) == TYPE_STRING and v in LIGHTHOUSE_ORDER and not lit.has(v):
			lit.append(v)
	state["lit"] = lit
	var bottles: Array = []
	for v in _arr(data.get("bottles", [])):
		if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
			continue
		var i := int(v)
		if i >= 0 and i < BOTTLE_TEXTS.size() and not bottles.has(i):
			bottles.append(i)
	state["bottles"] = bottles
	var disc: Array = []
	for v in _arr(data.get("discovered", [])):
		if typeof(v) == TYPE_STRING and not disc.has(v):
			disc.append(v)
	if disc.is_empty():
		disc = ["vesper"]
	state["discovered"] = disc
	var b = data.get("boat", {})
	if typeof(b) == TYPE_DICTIONARY:
		var bx := float(b.get("x", -120.0))
		var bz := float(b.get("z", 1040.0))
		var byaw := float(b.get("yaw", 0.0))
		if is_finite(bx) and is_finite(bz) and is_finite(byaw) and absf(bx) < 2000.0 and absf(bz) < 2000.0:
			state["boat"] = {"x": bx, "z": bz, "yaw": byaw, "docked_at": str(b.get("docked_at", ""))}
	var w = data.get("weather", {})
	if typeof(w) == TYPE_DICTIONARY:
		state["weather"] = w
	if state["oeil_lit"] and lit.size() < LIGHTHOUSE_ORDER.size():
		state["oeil_lit"] = false
	return true

static func _arr(v) -> Array:
	return v if typeof(v) == TYPE_ARRAY else []

func delete_save() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		var path: String = SAVE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		# first launch: pick quality from the GPU name heuristically
		settings["quality"] = 1
		return
	for k in settings.keys():
		var v = cf.get_value("s", k, settings[k])
		if typeof(v) == typeof(settings[k]) or (typeof(settings[k]) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			settings[k] = v
	settings["quality"] = clampi(int(settings["quality"]), 0, 2)
	settings["cam_sensitivity"] = clampf(float(settings["cam_sensitivity"]), 0.3, 2.5)
	settings["sfx_volume"] = clampf(float(settings["sfx_volume"]), 0.0, 1.0)
	settings["music_volume"] = clampf(float(settings["music_volume"]), 0.0, 1.0)

func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings.keys():
		cf.set_value("s", k, settings[k])
	cf.save(SETTINGS_PATH)

func is_lit(id: String) -> bool:
	return (state["lit"] as Array).has(id)

func lit_count() -> int:
	return (state["lit"] as Array).size()

func next_objective() -> String:
	if state["oeil_lit"]:
		return ""
	for id in LIGHTHOUSE_ORDER:
		if not is_lit(id):
			return id
	return "oeil"
