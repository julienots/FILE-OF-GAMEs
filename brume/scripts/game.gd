extends Node
## Persistent state: settings, story progress, save/load (atomic), story texts.

const SAVE_PATH := "user://brume_save.json"
const SETTINGS_PATH := "user://brume_settings.cfg"
const SAVE_VERSION := 2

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

# ------------------------------------------------------------------ fleet & economy (1.1)
const UPGRADE_KINDS := ["engine", "hull", "weapon", "light"]
const UPGRADE_NAMES := {"engine": "Moteur", "hull": "Coque", "weapon": "Armement", "light": "Projecteur"}
const UPGRADE_MAX := 3
## scale = hull envelope scale (width, height, length) applied to the skiff's lines.
## speed = top-speed multiplier, hp = hull points, weapon = flare | harpoon | cannon.
const BOATS := {
	"sterne": {"name": "La Sterne", "kind": "Skiff à clins", "price": 0, "scale": Vector3(1.0, 1.0, 1.0),
		"speed": 1.0, "hp": 100, "weapon": "flare", "turn": 1.0, "cost_mul": 1.0,
		"desc": "La barque de grand-père. Bois clair, moteur qui tousse, et une fusée éclairante sous le banc."},
	"goeland": {"name": "Le Goéland", "kind": "Vedette en acajou", "price": 450, "scale": Vector3(1.1, 1.1, 1.35),
		"speed": 1.35, "hp": 140, "weapon": "flare", "turn": 1.05, "cost_mul": 1.5,
		"desc": "Une vedette vernie qui file sur l'eau plate. Rien pour se battre : elle préfère partir."},
	"dogue": {"name": "Le Dogue", "kind": "Patrouilleur blindé", "price": 1400, "scale": Vector3(1.35, 1.3, 1.6),
		"speed": 1.15, "hp": 260, "weapon": "harpoon", "turn": 0.85, "cost_mul": 2.5,
		"desc": "Tôles rivetées, pare-battage en caoutchouc et un harpon-canon à la proue. Les requins s'en souviennent."},
	"vigie": {"name": "La Vigie", "kind": "Canonnière garde-côte", "price": 3200, "scale": Vector3(1.6, 1.45, 2.0),
		"speed": 1.25, "hp": 420, "weapon": "cannon", "turn": 0.8, "cost_mul": 4.0,
		"desc": "L'ancienne canonnière des douanes, V-07. Un canon de pont, une timonerie blindée. De quoi parler à la Mère-Encre."},
}
const BOAT_ORDER := ["sterne", "goeland", "dogue", "vigie"]
const WEAPONS := {
	"flare": {"name": "Fusée éclairante", "range": 0.0, "reload": 25.0, "damage": 0.0},
	"harpoon": {"name": "Harpon", "range": 45.0, "reload": 2.6, "damage": 34.0},
	"cannon": {"name": "Canon de pont", "range": 95.0, "reload": 3.8, "damage": 75.0},
}
const REWARDS := {"crate": 40, "fish": 25, "lighthouse": 150, "oeil": 300, "bottle": 30, "shark": 80,
	"squid_first": 600, "squid": 250, "wreck": 120}
const MAX_COINS := 999999

const SHIPYARD_FIRST := [
	["Ysolde", "Tiens, la petite d'Aurel. Ta barque gîte comme un canard blessé."],
	["Ysolde", "Je répare, je vends, je bricole. Les couronnes, tu les trouves en mer : caisses à la dérive, poissons, épaves."],
	["Ysolde", "Et si un jour tu veux de l'acier entre toi et ce qui nage là-dessous... j'ai ce qu'il faut. Pas donné."],
]
const BOAT_BOUGHT := {
	"goeland": [["Ysolde", "Le Goéland. Il appartenait au notaire, qui avait peur de l'eau. Fais-le voler."]],
	"dogue": [["Ysolde", "Le Dogue. Les douanes l'ont laissé rouiller ici. Je lui ai refait le harpon. Vise sous l'aileron."]],
	"vigie": [["Ysolde", "La Vigie. J'ai mis six hivers à la remettre à flot."], ["Mara", "...Elle est magnifique."], ["Ysolde", "Ramène-la entière. C'est tout ce que je demande."]],
}
const BRANN_LINES := [
	[["Brann", "Les requins-taupes remontent quand la Brume s'épaissit. Ils tournent avant de mordre. Tu as le temps de filer."]],
	[["Brann", "La Mère-Encre ? Je l'ai vue une fois. Un œil grand comme une roue de charrette. Elle ne passe pas la lumière des phares."]],
	[["Brann", "Les oiseaux qui tournent en rond, c'est un banc. Coupe les gaz au milieu, et laisse filer la ligne."]],
	[["Brann", "Il y a des épaves au large. Le Saint-Elme, la Marie-Jeanne... Ce qu'elles transportaient vaut encore quelque chose."]],
	[["Brann", "Un bateau, c'est comme un chien. Plus il est gros, plus il faut le nourrir. Mais il te défend."]],
]
const FIRST_SHARK := [["Mara", "Un aileron. Deux. Ils tournent autour de moi..."], ["Mara", "Brann disait : tant qu'ils tournent, file."]]
const FIRST_SQUID := [["Mara", "L'eau devient noire sous la coque. Quelque chose d'immense remonte."], ["Mara", "La Mère-Encre. Plein gaz, vers la lumière !"]]
const SHIPWRECK := [["", "La coque cède. L'eau glacée, puis le noir."], ["Brann", "Je t'ai repêchée de justesse, petite. Ysolde a remis ta coque à flot. Ça t'a coûté une partie de ta bourse."]]
const BESTIARY := {
	"shark": "Requin-taupe du Nord — Trois mètres et demi de muscle gris. Ils tournent autour de leur proie avant de charger. Une fusée les disperse, un harpon les fait fuir pour de bon.",
	"squid": "La Mère-Encre — Calamar géant, le plus vieux des êtres que la Brume a réveillés. Elle chasse en eaux profondes, loin des phares, surtout la nuit. Sa lumière l'aveugle : elle ne franchit jamais le faisceau d'un phare allumé.",
	"porpoise": "Marsouins — Ils dansent devant l'étrave quand la mer est calme. Brann dit que c'est bon signe.",
	"jelly": "Méduses-lanternes — La nuit, elles s'allument sous la surface comme des lampions. Inoffensives.",
}
const WRECKS := {
	"elme": {"name": "Épave du Saint-Elme", "pos": Vector2(820.0, -540.0)},
	"mariejeanne": {"name": "Épave de la Marie-Jeanne", "pos": Vector2(-900.0, -300.0)},
	"douanier": {"name": "Épave du Douanier", "pos": Vector2(520.0, 760.0)},
	"baleinier": {"name": "Épave du Baleinier", "pos": Vector2(-420.0, -980.0)},
}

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
		"coins": 0,
		"owned": ["sterne"],
		"active": "sterne",
		"upgrades": {},
		"hull": {},
		"wrecks": [],
		"bestiary": [],
		"flags": [],
		"stats": {"sharks": 0, "squid": 0, "crates": 0, "fish": 0},
		"last_port": "vesper",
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
	# --- v2 fields (absent in v1 saves: defaults kept)
	var c = data.get("coins", 0)
	if typeof(c) == TYPE_INT or typeof(c) == TYPE_FLOAT:
		if is_finite(float(c)):
			state["coins"] = clampi(int(c), 0, MAX_COINS)
	var owned: Array = ["sterne"]
	for v in _arr(data.get("owned", [])):
		if typeof(v) == TYPE_STRING and BOATS.has(v) and not owned.has(v):
			owned.append(v)
	state["owned"] = owned
	var act = data.get("active", "sterne")
	state["active"] = act if typeof(act) == TYPE_STRING and owned.has(act) else "sterne"
	var ups := {}
	var du = data.get("upgrades", {})
	if typeof(du) == TYPE_DICTIONARY:
		for bid in du:
			if typeof(bid) != TYPE_STRING or not owned.has(bid) or typeof(du[bid]) != TYPE_DICTIONARY:
				continue
			var e := {}
			for k in UPGRADE_KINDS:
				var lv = du[bid].get(k, 0)
				if typeof(lv) == TYPE_INT or typeof(lv) == TYPE_FLOAT:
					e[k] = clampi(int(lv), 0, UPGRADE_MAX)
			ups[bid] = e
	state["upgrades"] = ups
	var hl := {}
	var dh = data.get("hull", {})
	if typeof(dh) == TYPE_DICTIONARY:
		for bid in dh:
			if typeof(bid) == TYPE_STRING and owned.has(bid) and (typeof(dh[bid]) == TYPE_INT or typeof(dh[bid]) == TYPE_FLOAT) and is_finite(float(dh[bid])):
				hl[bid] = clampf(float(dh[bid]), 1.0, float(boat_max_hp(bid)))
	state["hull"] = hl
	for key in ["wrecks", "bestiary", "flags"]:
		var arr: Array = []
		for v in _arr(data.get(key, [])):
			if typeof(v) == TYPE_STRING and v.length() < 40 and not arr.has(v):
				arr.append(v)
		state[key] = arr
	var st = data.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in (state["stats"] as Dictionary).keys():
			var sv = st.get(k, 0)
			if (typeof(sv) == TYPE_INT or typeof(sv) == TYPE_FLOAT) and is_finite(float(sv)):
				state["stats"][k] = clampi(int(sv), 0, 1000000)
	var lp = data.get("last_port", "vesper")
	state["last_port"] = lp if typeof(lp) == TYPE_STRING and lp.length() < 40 else "vesper"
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

# ------------------------------------------------------------------ economy API
func coins() -> int:
	return int(state.get("coins", 0))

func add_coins(n: int) -> void:
	state["coins"] = clampi(coins() + maxi(n, 0), 0, MAX_COINS)

## Spends n coins if possible. Never lets the balance go negative.
func spend(n: int) -> bool:
	if n < 0 or coins() < n:
		return false
	state["coins"] = coins() - n
	return true

func active_boat() -> String:
	return String(state.get("active", "sterne"))

func boat_def(id: String) -> Dictionary:
	return BOATS.get(id, BOATS["sterne"])

func upgrade_level(id: String, kind: String) -> int:
	var u: Dictionary = (state["upgrades"] as Dictionary).get(id, {})
	return int(u.get(kind, 0))

func boat_max_hp(id: String) -> int:
	return int(round(float(boat_def(id)["hp"]) * (1.0 + 0.25 * upgrade_level(id, "hull"))))

func boat_speed_mul(id: String) -> float:
	return float(boat_def(id)["speed"]) * (1.0 + 0.06 * upgrade_level(id, "engine"))

func thrust_mul(id: String) -> float:
	# quadratic drag: thrust grows with the square of the wanted top speed
	var m := boat_speed_mul(id)
	return m * m

func weapon_id(id: String) -> String:
	return String(boat_def(id)["weapon"])

func weapon_damage(id: String) -> float:
	return float(WEAPONS[weapon_id(id)]["damage"]) * (1.0 + 0.3 * upgrade_level(id, "weapon"))

func weapon_reload(id: String) -> float:
	return float(WEAPONS[weapon_id(id)]["reload"]) / (1.0 + 0.2 * upgrade_level(id, "weapon"))

func light_range(id: String) -> float:
	return 14.0 + 10.0 * upgrade_level(id, "light")

func hull_hp(id := "") -> float:
	if id == "":
		id = active_boat()
	return float((state["hull"] as Dictionary).get(id, boat_max_hp(id)))

func set_hull_hp(v: float, id := "") -> void:
	if id == "":
		id = active_boat()
	state["hull"][id] = clampf(v, 0.0, float(boat_max_hp(id)))

## Returns true when the hull breaks (0 HP).
func damage_hull(amount: float) -> bool:
	var hp := hull_hp() - maxf(amount, 0.0)
	set_hull_hp(hp)
	return hp <= 0.0

func repair_cost(id := "") -> int:
	if id == "":
		id = active_boat()
	return int(ceil((float(boat_max_hp(id)) - hull_hp(id)) * 1.0))

func repair(id := "") -> bool:
	if id == "":
		id = active_boat()
	var c := repair_cost(id)
	if c <= 0:
		return true
	if not spend(c):
		return false
	set_hull_hp(float(boat_max_hp(id)), id)
	return true

func owns(id: String) -> bool:
	return (state["owned"] as Array).has(id)

func buy_boat(id: String) -> bool:
	if not BOATS.has(id) or owns(id):
		return false
	if not spend(int(BOATS[id]["price"])):
		return false
	(state["owned"] as Array).append(id)
	state["active"] = id
	return true

func select_boat(id: String) -> bool:
	if not owns(id):
		return false
	state["active"] = id
	return true

func upgrade_cost(id: String, kind: String) -> int:
	var lv := upgrade_level(id, kind)
	if lv >= UPGRADE_MAX:
		return -1
	var base: int = [120, 320, 750][lv]
	if kind == "light":
		base = [60, 160, 380][lv]
	return int(round(base * float(boat_def(id)["cost_mul"])))

func buy_upgrade(id: String, kind: String) -> bool:
	if not owns(id) or not UPGRADE_KINDS.has(kind):
		return false
	var c := upgrade_cost(id, kind)
	if c < 0 or not spend(c):
		return false
	var hp_before := hull_hp(id)
	var max_before := boat_max_hp(id)
	if not (state["upgrades"] as Dictionary).has(id):
		state["upgrades"][id] = {}
	state["upgrades"][id][kind] = upgrade_level(id, kind) + 1
	if kind == "hull":
		# the new plating comes with the points it adds
		set_hull_hp(hp_before + float(boat_max_hp(id) - max_before), id)
	return true

func has_flag(f: String) -> bool:
	return (state["flags"] as Array).has(f)

func set_flag(f: String) -> void:
	if not has_flag(f):
		(state["flags"] as Array).append(f)

func discover_creature(c: String) -> bool:
	var b: Array = state["bestiary"]
	if b.has(c):
		return false
	b.append(c)
	return true

## Shipwreck: lose 20 % of the purse, hull back at 30 %.
func shipwreck_penalty() -> int:
	var lost := int(floor(coins() * 0.2))
	state["coins"] = coins() - lost
	set_hull_hp(maxf(float(boat_max_hp(active_boat())) * 0.3, 1.0))
	return lost
