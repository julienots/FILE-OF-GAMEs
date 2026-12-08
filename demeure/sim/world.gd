extends RefCounted
## Le monde de « Ce qui demeure » : terrain issu d'une graine, peuples, villes, routes,
## relations, savoirs, œuvres et chronique. Simulation mensuelle, déterministe pour une
## graine et une suite d'actions données. Aucune dépendance au rendu : testable sans écran.

const T = preload("res://demeure/narrative/textes.gd")
const Names = preload("res://demeure/core/names.gd")
const Agents = preload("res://demeure/sim/agents.gd")

const W := 96
const H := 60
const CENTURY := 1200           # cent ans, en mois
const MAX_TOWNS := 72
const RADIUS2 := 10             # rayon d'exploitation d'une ville (≈ 3 cases)
const CULTURE_COLORS := ["c0573e", "3e7c8c", "8a6b2e", "5d8a3a", "a34d6d", "2f5d8a", "b9822f",
	"6f4c3e", "4f8f6f", "9c5a2a", "7a7f3a", "8c3f3f"]

# --- identité
var seed_value := 0
var world_name := ""
var month := 0
var rng := RandomNumberGenerator.new()

# --- terrain (recalculé depuis la graine, jamais sauvegardé)
var noise_e := FastNoiseLite.new()
var noise_m := FastNoiseLite.new()
var elev := PackedFloat32Array()
var moist := PackedFloat32Array()
var biome := PackedByteArray()
var river := PackedByteArray()
var region_of := PackedInt32Array()
var regions: Array = []
var sea_level := 0.0
var hill_level := 0.0
var peak_level := 0.0

# --- état vivant (sauvegardé)
var cleared := {}               # index de case → true (forêt défrichée)
var cultures: Array = []
var towns: Array = []
var routes: Array = []          # [id_a, id_b, par_mer]
var relations := {}             # "a:b" → {t: tension, s: "paix"|"alliance"|"guerre", m: depuis}
var chronicle: Array = []       # {m, k, t, x, y}
var ev_total := 0               # nombre total d'entrées jamais écrites (l'interface suit ce compteur)
var legends: Array = []         # {m, title, t, by}
var works: Array = []           # {id, k, n, x, y, m, by, town}
var region_names := {}          # id de région (texte) → nom
var blessings: Array = []       # {x, y, r, until}
var founder := {"memory": 60.0, "essence": 3, "acts": 0, "laws": []}
var agents_log := {}
var imported: Array = []
var next_id := 1
var year_notes: Array = []      # [score, texte, sorte] de l'année en cours, pour le Scribe
var planted := false

# ------------------------------------------------------------------ création

func generate(p_seed: int, p_name: String) -> void:
	seed_value = p_seed
	world_name = p_name
	rng.seed = p_seed
	_build_terrain()

func _build_terrain() -> void:
	noise_e.seed = seed_value
	noise_e.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_e.frequency = 0.045
	noise_e.fractal_octaves = 4
	noise_m.seed = seed_value + 7919
	noise_m.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_m.frequency = 0.06
	noise_m.fractal_octaves = 3
	var n := W * H
	elev.resize(n)
	moist.resize(n)
	biome.resize(n)
	river.resize(n)
	river.fill(0)
	for y in H:
		for x in W:
			var i := y * W + x
			elev[i] = elevation_at(x + 0.5, y + 0.5)
			moist[i] = noise_m.get_noise_2d(x + 0.5, y + 0.5)
	var sorted := Array(elev)
	sorted.sort()
	sea_level = sorted[int(n * 0.46)]
	hill_level = sorted[int(n * 0.83)]
	peak_level = sorted[int(n * 0.955)]
	for i in n:
		biome[i] = biome_for(elev[i], moist[i], float(i / W) + 0.5)
	_build_rivers()
	_build_regions()

func elevation_at(fx: float, fy: float) -> float:
	var dx := (fx / W - 0.5) * 2.0
	var dy := (fy / H - 0.5) * 2.0
	var d := sqrt(dx * dx * 0.85 + dy * dy)
	return noise_e.get_noise_2d(fx, fy) * 0.9 + 0.42 - d * d * 0.7

func moisture_at(fx: float, fy: float) -> float:
	return noise_m.get_noise_2d(fx, fy)

func biome_for(e: float, m: float, fy: float) -> int:
	if e < sea_level - 0.13:
		return 0
	if e < sea_level:
		return 1
	var t := 0.2 + (fy / H) * 0.8 - maxf(0.0, e - hill_level) * 1.2
	if e > peak_level:
		return 8 if t < 0.45 else 7
	if e < sea_level + 0.02:
		return 2
	if e > hill_level:
		return 8 if t < 0.12 else 6
	if t < 0.16:
		return 8
	if m > 0.32 and e < sea_level + 0.09:
		return 5
	if m > 0.08:
		return 4
	if m < -0.28 and t > 0.55:
		return 9
	return 3

func _build_rivers() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value + 31
	var sources := []
	for i in W * H:
		if biome[i] in [6, 7] and moist[i] > -0.1:
			sources.append(i)
	for k in mini(9, sources.size()):
		var i: int = sources[r.randi() % sources.size()]
		for step in 90:
			if is_water(i):
				break
			river[i] = 1
			var best := i
			var x := i % W
			var y := i / W
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= W or ny >= H:
					continue
				var j := ny * W + nx
				if elev[j] < elev[best]:
					best = j
			if best == i:
				break
			i = best

func _build_regions() -> void:
	region_of.resize(W * H)
	region_of.fill(-1)
	regions.clear()
	var groups := {0: "mer", 1: "mer", 4: "foret", 5: "marais", 6: "monts", 7: "monts", 8: "monts"}
	var minsize := {"mer": 40, "foret": 14, "marais": 8, "monts": 12}
	for start in W * H:
		if region_of[start] != -1 or not groups.has(int(biome[start])):
			continue
		var g: String = groups[int(biome[start])]
		var stack := [start]
		var cells := []
		region_of[start] = -2
		while stack.size() > 0:
			var c: int = stack.pop_back()
			cells.append(c)
			var x := c % W
			var y := c / W
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= W or ny >= H:
					continue
				var j := ny * W + nx
				if region_of[j] == -1 and groups.get(int(biome[j]), "") == g:
					region_of[j] = -2
					stack.append(j)
		var id := -3
		if cells.size() >= minsize[g]:
			id = regions.size()
			var sx := 0.0
			var sy := 0.0
			for c in cells:
				sx += c % W
				sy += c / W
			# centre : la case du groupe la plus proche du barycentre
			var cx := sx / cells.size()
			var cy := sy / cells.size()
			var best: int = cells[0]
			var bd := INF
			for c in cells:
				var dd := Vector2(c % W - cx, c / W - cy).length_squared()
				if dd < bd:
					bd = dd
					best = c
			regions.append({"id": id, "k": g, "x": best % W, "y": best / W, "n": cells.size()})
		for c in cells:
			region_of[c] = id

# ------------------------------------------------------------------ requêtes terrain

func idx(x: int, y: int) -> int:
	return y * W + x

func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H

func is_water(i: int) -> bool:
	return biome[i] <= 1

func land_biome(i: int) -> int:
	var b := int(biome[i])
	if b == 4 and cleared.has(i):
		return 3
	return b

func can_settle(x: int, y: int) -> bool:
	if not inside(x, y):
		return false
	return land_biome(idx(x, y)) in [2, 3, 4, 5, 6, 9]

func is_coastal(x: int, y: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
		if inside(x + d.x, y + d.y) and is_water(idx(x + d.x, y + d.y)):
			return true
	return false

func cell_yield(i: int, fishing: bool) -> float:
	var b := land_biome(i)
	var v: float = T.BIOMES[b][1]
	if river[i] == 1:
		v += 1.5
	if b >= 2 and is_coastal(i % W, i / W):
		v += 1.2 if fishing else 0.4
	return v

func bless_mult(x: int, y: int) -> float:
	var m := 1.0
	for b in blessings:
		if int(b["until"]) > month and Vector2(x - int(b["x"]), y - int(b["y"])).length() <= float(b["r"]):
			m = 1.5
	return m

func site_score(x: int, y: int, r2: int, fishing := false) -> float:
	var s := 0.0
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			if dx * dx + dy * dy > r2 or not inside(x + dx, y + dy):
				continue
			s += cell_yield(idx(x + dx, y + dy), fishing)
	return s

func water_on_line(ax: int, ay: int, bx: int, by: int) -> int:
	var n := int(maxf(absf(bx - ax), absf(by - ay)))
	var w := 0
	for k in range(1, n):
		var t := float(k) / n
		var x := int(round(lerpf(ax, bx, t)))
		var y := int(round(lerpf(ay, by, t)))
		if is_water(idx(x, y)):
			w += 1
	return w

# ------------------------------------------------------------------ peuples et villes

func culture(id: int) -> Dictionary:
	for c in cultures:
		if int(c["id"]) == id:
			return c
	return {}

func town(id: int) -> Dictionary:
	for t in towns:
		if int(t["id"]) == id:
			return t
	return {}

func alive_towns() -> Array:
	return towns.filter(func(t): return t["alive"])

func alive_cultures() -> Array:
	return cultures.filter(func(c): return c["alive"])

func towns_of(cid: int) -> Array:
	return towns.filter(func(t): return t["alive"] and int(t["c"]) == cid)

func population() -> int:
	var p := 0.0
	for t in towns:
		if t["alive"]:
			p += float(t["p"])
	return int(p)

func knows(c: Dictionary, tech: String) -> bool:
	return tech in c.get("techs", [])

func _new_id() -> int:
	next_id += 1
	return next_id - 1

func new_culture(lang: Dictionary, values: Dictionary) -> Dictionary:
	var used := cultures.map(func(c): return c["col"])
	var col: String = CULTURE_COLORS[cultures.size() % CULTURE_COLORS.size()]
	for cc in CULTURE_COLORS:
		if not cc in used:
			col = cc
			break
	var c := {
		"id": _new_id(), "n": Names.people(lang, rng) + ["ois", "ains", "iens", "ais", "ites"][rng.randi() % 5],
		"col": col, "lang": lang, "val": values, "techs": [], "f": month, "feasts": [], "alive": true,
	}
	cultures.append(c)
	return c

func random_values() -> Dictionary:
	return {"partage": rng.randf_range(0.2, 0.8), "memoire": rng.randf_range(0.2, 0.8),
		"audace": rng.randf_range(0.2, 0.8), "paix": rng.randf_range(0.2, 0.8)}

func new_town(c: Dictionary, x: int, y: int, pop: float) -> Dictionary:
	var t := {
		"id": _new_id(), "n": Names.place(c["lang"], rng), "c": c["id"], "x": x, "y": y, "p": pop,
		"cap": 60.0, "f": month, "d": Names.person(c["lang"], rng), "dm": month,
		"mood": 0.6, "alive": true, "last_col": -100, "last_work": -1000,
	}
	towns.append(t)
	t["cap"] = _capacity(t, {})
	return t

func nearest_town_dist(x: int, y: int) -> float:
	var best := INF
	for t in towns:
		if t["alive"]:
			best = minf(best, Vector2(x - int(t["x"]), y - int(t["y"])).length())
	return best

## Plante la première graine. Renvoie "" si c'est fait, sinon la raison du refus.
func plant(x: int, y: int) -> String:
	if planted:
		return "Le monde est déjà planté."
	if not can_settle(x, y):
		return "La graine ne prend pas ici. Choisis une terre basse : prairie, forêt, grève ou collines."
	planted = true
	var c := new_culture(Names.make_language(rng), random_values())
	var t := new_town(c, x, y, 40.0)
	add("graine", "Une goutte d'Essence est tombée près de %s. Les %s y ont ouvert les yeux." % [t["n"], c["n"]], x, y, 5)
	legends.append({"m": month, "title": "La Graine", "t": "Au commencement, le Fondateur a planté une goutte d'Essence. Autour d'elle, %s est née, et les %s avec elle." % [t["n"], c["n"]], "by": "scribe"})
	# deux autres peuples s'éveillent loin de la graine
	for k in 2:
		var best := Vector2i(-1, -1)
		var bs := -1.0
		for tries in 260:
			var cx := rng.randi_range(2, W - 3)
			var cy := rng.randi_range(2, H - 3)
			if not can_settle(cx, cy) or nearest_town_dist(cx, cy) < 16.0:
				continue
			var s := site_score(cx, cy, RADIUS2)
			if s > bs:
				bs = s
				best = Vector2i(cx, cy)
		if best.x >= 0:
			var c2 := new_culture(Names.make_language(rng), random_values())
			var t2 := new_town(c2, best.x, best.y, 30.0)
			add("eveil", "Loin de la graine, les %s se sont éveillés à %s." % [c2["n"], t2["n"]], best.x, best.y, 3)
	_year_caps()
	return ""

# ------------------------------------------------------------------ chronique

func add(kind: String, text: String, x := -1, y := -1, score := 1) -> void:
	chronicle.append({"m": month, "k": kind, "t": text, "x": x, "y": y})
	ev_total += 1
	year_notes.append([score, text, kind])
	if chronicle.size() > 900:
		chronicle = chronicle.slice(chronicle.size() - 800)

func agent_note(key: String, text: String) -> void:
	var a: Dictionary = agents_log.get(key, {"n": 0, "log": []})
	a["n"] = int(a["n"]) + 1
	var log: Array = a["log"]
	log.append("%s — %s" % [T.date(month), text])
	if log.size() > 40:
		a["log"] = log.slice(log.size() - 40)
	agents_log[key] = a

# ------------------------------------------------------------------ simulation

func age_over() -> bool:
	return month >= CENTURY

func tick() -> void:
	if not planted:
		return
	month += 1
	var at_war := _war_fronts()
	for t in towns:
		if not t["alive"]:
			continue
		var p := float(t["p"])
		var cap := maxf(1.0, float(t["cap"]))
		var r := 0.013 * (0.7 + 0.6 * float(t["mood"]))
		p += p * r * (1.0 - p / cap)
		if p > cap * 1.05:
			p -= (p - cap) * 0.08
		if at_war.has(int(t["id"])):
			p *= 0.996
		t["p"] = p
		if p < 4.0:
			_abandon(t)
	_season_step()

func _war_fronts() -> Dictionary:
	var out := {}
	for key in relations:
		if relations[key]["s"] != "guerre":
			continue
		var ab: PackedStringArray = String(key).split(":")
		var a := towns_of(int(ab[0]))
		var b := towns_of(int(ab[1]))
		for ta in a:
			for tb in b:
				if Vector2(int(ta["x"]) - int(tb["x"]), int(ta["y"]) - int(tb["y"])).length() <= 8.0:
					out[int(ta["id"])] = true
					out[int(tb["id"])] = true
	return out

func _abandon(t: Dictionary) -> void:
	t["alive"] = false
	t["p"] = 0.0
	works.append({"id": _new_id(), "k": "ruines", "n": "Ruines de %s" % t["n"], "x": t["x"], "y": t["y"], "m": month, "by": "", "town": t["id"]})
	add("ruine", "%s a été abandonnée. Il n'en reste que des pierres." % t["n"], t["x"], t["y"], 3)
	var c := culture(int(t["c"]))
	if not c.is_empty() and towns_of(int(c["id"])).is_empty():
		c["alive"] = false
		add("extinction", "Les %s ont disparu. Leur langue ne se parle plus nulle part." % c["n"], t["x"], t["y"], 5)

## L'année du monde est étalée sur ses douze mois : on sème les découvertes au printemps,
## on fonde en été, on se fâche à l'automne, et les agents font le bilan aux Veillées.
func _season_step() -> void:
	match month % 12:
		0:
			_new_year()
		2:
			_discoveries()
		4:
			_colonize()
		5:
			_build_routes()
		7:
			_relations()
		8:
			_disasters()
		9:
			_doyens()
			_moods()
		10:
			_year_caps()
			_clearing()
			Agents.run_year(self)
			year_notes.clear()

func _new_year() -> void:
	var y := month / 12
	_year_caps()
	if y <= 100:
		founder["essence"] = mini(5, int(founder["essence"]) + 1)
	var mem := 0.0
	var ac := alive_cultures()
	for c in ac:
		mem += float(c["val"]["memoire"])
	mem = mem / maxf(1, ac.size())
	founder["memory"] = clampf(float(founder["memory"]) - (1.8 - mem * 1.2), 0.0, 100.0)
	blessings = blessings.filter(func(b): return int(b["until"]) > month)
	if month == CENTURY:
		add("siecle", "Cent ans ont passé. Le monde n'a plus besoin de son Fondateur : l'Âge sans Fondateur commence.", -1, -1, 9)
		legends.append({"m": month, "title": "Le Grand Cerne", "t": "Au centième hiver, le Fondateur a cessé d'agir. %d âmes vivaient alors dans %d villes. Le monde a continué." % [population(), alive_towns().size()], "by": "scribe"})

func _year_caps() -> void:
	# chaque case est partagée entre les villes qui l'exploitent
	var claims := {}
	for t in towns:
		if not t["alive"]:
			continue
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dy * dy <= RADIUS2 and inside(int(t["x"]) + dx, int(t["y"]) + dy):
					var i := idx(int(t["x"]) + dx, int(t["y"]) + dy)
					claims[i] = int(claims.get(i, 0)) + 1
	for t in towns:
		if t["alive"]:
			t["cap"] = _capacity(t, claims)

func _capacity(t: Dictionary, claims: Dictionary) -> float:
	var c := culture(int(t["c"]))
	var fishing := knows(c, "peche")
	var s := 0.0
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var x := int(t["x"]) + dx
			var y := int(t["y"]) + dy
			if dx * dx + dy * dy > RADIUS2 or not inside(x, y):
				continue
			var i := idx(x, y)
			s += cell_yield(i, fishing) / maxf(1.0, float(claims.get(i, 1)))
	var mult := 4.0
	for k in ["semailles", "moulin", "vapeur"]:
		if knows(c, k):
			mult *= 1.25
	return maxf(12.0, s * mult * bless_mult(int(t["x"]), int(t["y"])))

func _clearing() -> void:
	for t in alive_towns():
		if float(t["p"]) < float(t["cap"]) * 0.6:
			continue
		for tries in 6:
			var x := int(t["x"]) + rng.randi_range(-2, 2)
			var y := int(t["y"]) + rng.randi_range(-2, 2)
			if inside(x, y) and biome[idx(x, y)] == 4 and not cleared.has(idx(x, y)):
				cleared[idx(x, y)] = true
				break

func _discoveries() -> void:
	for c in alive_cultures():
		var techs: Array = c["techs"]
		if techs.size() >= T.TECHS.size():
			continue
		var pop := 0.0
		for t in towns_of(int(c["id"])):
			pop += float(t["p"])
		var chance := 0.03 + minf(pop, 4000.0) / 25000.0 + float(c["val"]["audace"]) * 0.04
		if month - int(c.get("lt", -100)) >= 36 and rng.randf() < chance:
			c["lt"] = month
			var k: String = T.TECHS[techs.size()][0]
			techs.append(k)
			add("savoir", "Les %s ont découvert %s." % [c["n"], T.tech_name(k)], -1, -1, 3 if techs.size() > 5 else 2)
	# diffusion par les routes
	for r in routes:
		var a := town(int(r[0]))
		var b := town(int(r[1]))
		if a.is_empty() or b.is_empty() or a["c"] == b["c"]:
			continue
		var ca := culture(int(a["c"]))
		var cb := culture(int(b["c"]))
		for pair in [[ca, cb], [cb, ca]]:
			var from: Dictionary = pair[0]
			var to: Dictionary = pair[1]
			var tt: Array = to["techs"]
			if tt.size() < from["techs"].size() and rng.randf() < 0.12 + float(to["val"]["partage"]) * 0.2:
				var k: String = T.TECHS[tt.size()][0]
				tt.append(k)
				add("savoir", "Les %s ont appris %s des marchands %s." % [to["n"], T.tech_name(k), from["n"]], -1, -1, 2)

func _colonize() -> void:
	var count := alive_towns().size()
	for t in alive_towns():
		if count >= MAX_TOWNS:
			return
		var p := float(t["p"])
		if p < 50.0 or p < float(t["cap"]) * 0.55 or month - int(t["last_col"]) < 60:
			continue
		var c := culture(int(t["c"]))
		if rng.randf() > 0.2 + float(c["val"]["audace"]) * 0.2:
			continue
		var nav := knows(c, "navigation")
		var best := Vector2i(-1, -1)
		var bs := 12.0
		for tries in 40:
			var a := rng.randf() * TAU
			var dist := rng.randf_range(3.5, 14.0 if nav else 8.5)
			var x := int(round(int(t["x"]) + cos(a) * dist))
			var y := int(round(int(t["y"]) + sin(a) * dist))
			if not can_settle(x, y) or nearest_town_dist(x, y) < 3.3:
				continue
			if not nav and water_on_line(int(t["x"]), int(t["y"]), x, y) > 1:
				continue
			var s := site_score(x, y, 5, knows(c, "peche"))
			if s > bs:
				bs = s
				best = Vector2i(x, y)
		if best.x < 0:
			continue
		var owner := c
		var schism := towns_of(int(c["id"])).size() >= 5 and rng.randf() < 0.1 + float(c["val"]["audace"]) * 0.1
		if schism:
			var v := {}
			for key in c["val"]:
				v[key] = clampf(float(c["val"][key]) + rng.randf_range(-0.3, 0.3), 0.05, 0.95)
			owner = new_culture(Names.derive_language(c["lang"], rng), v)
			owner["techs"] = c["techs"].duplicate()
		t["p"] = p - 18.0
		t["last_col"] = month
		var nt := new_town(owner, best.x, best.y, 18.0)
		count += 1
		if schism:
			add("schisme", "Des familles de %s sont parties fonder %s. Elles ne se disent plus %s : ce sont les %s." % [t["n"], nt["n"], c["n"], owner["n"]], best.x, best.y, 4)
		else:
			add("fondation", "Des familles de %s ont fondé %s." % [t["n"], nt["n"]], best.x, best.y, 2 if count > 6 else 3)

func _build_routes() -> void:
	var at := alive_towns()
	var out := []
	var deg := {}
	var cand := []
	for i in at.size():
		for j in range(i + 1, at.size()):
			var a: Dictionary = at[i]
			var b: Dictionary = at[j]
			var d := Vector2(int(a["x"]) - int(b["x"]), int(a["y"]) - int(b["y"])).length()
			if d > 17.0:
				continue
			cand.append([d, a, b])
	cand.sort_custom(func(p, q): return p[0] < q[0])
	for e in cand:
		var a: Dictionary = e[1]
		var b: Dictionary = e[2]
		if int(deg.get(a["id"], 0)) >= 3 or int(deg.get(b["id"], 0)) >= 3:
			continue
		var ca := culture(int(a["c"]))
		var cb := culture(int(b["c"]))
		var wet := water_on_line(int(a["x"]), int(a["y"]), int(b["x"]), int(b["y"]))
		var sea := wet > 1
		var reach := 8.0 + (3.0 if knows(ca, "roue") or knows(cb, "roue") else 0.0)
		if sea:
			if not (knows(ca, "navigation") or knows(cb, "navigation")):
				continue
			reach = 17.0
		if float(e[0]) > reach:
			continue
		if a["c"] != b["c"]:
			var rel: Dictionary = relations.get(_rkey(int(a["c"]), int(b["c"])), {})
			if rel.get("s", "") == "guerre":
				continue
		out.append([a["id"], b["id"], sea])
		deg[a["id"]] = int(deg.get(a["id"], 0)) + 1
		deg[b["id"]] = int(deg.get(b["id"], 0)) + 1
	routes = out

func _rkey(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]

func _relations() -> void:
	var ac := alive_cultures()
	for i in ac.size():
		for j in range(i + 1, ac.size()):
			var a: Dictionary = ac[i]
			var b: Dictionary = ac[j]
			var ta := towns_of(int(a["id"]))
			var tb := towns_of(int(b["id"]))
			var md := INF
			for x in ta:
				for z in tb:
					md = minf(md, Vector2(int(x["x"]) - int(z["x"]), int(x["y"]) - int(z["y"])).length())
			var key := _rkey(int(a["id"]), int(b["id"]))
			if md > 11.0:
				continue
			var rel: Dictionary = relations.get(key, {})
			if rel.is_empty():
				rel = {"t": 0.3, "s": "paix", "m": month}
				relations[key] = rel
				add("rencontre", "Les %s et les %s se sont rencontrés." % [a["n"], b["n"]], -1, -1, 2)
			var trade := 0
			for r in routes:
				var ra := town(int(r[0]))
				var rb := town(int(r[1]))
				if (ra["c"] == a["id"] and rb["c"] == b["id"]) or (ra["c"] == b["id"] and rb["c"] == a["id"]):
					trade += 1
			var paix := (float(a["val"]["paix"]) + float(b["val"]["paix"])) * 0.5
			var part := (float(a["val"]["partage"]) + float(b["val"]["partage"])) * 0.5
			var t := float(rel["t"])
			if rel["s"] != "guerre":
				t += 0.07 - paix * 0.09 - trade * 0.03 - part * 0.03 + rng.randf_range(-0.05, 0.08)
				if md <= 5.0:
					t += 0.04
				t = clampf(t, 0.0, 1.0)
				if t > 0.85 and rel["s"] == "paix":
					rel["s"] = "guerre"
					rel["m"] = month
					add("guerre", "La guerre a éclaté entre les %s et les %s." % [a["n"], b["n"]], -1, -1, 4)
				elif t > 0.95 and rel["s"] == "alliance":
					rel["s"] = "paix"
					rel["m"] = month
					add("rupture", "L'alliance entre les %s et les %s s'est rompue." % [a["n"], b["n"]], -1, -1, 3)
				elif t < 0.12 and rel["s"] == "paix" and trade > 0:
					rel["s"] = "alliance"
					rel["m"] = month
					add("alliance", "Les %s et les %s ont scellé une alliance." % [a["n"], b["n"]], -1, -1, 3)
			else:
				t -= 0.07 + paix * 0.1
				var pa := 0.0
				var pb := 0.0
				for x in ta:
					pa += float(x["p"])
				for z in tb:
					pb += float(z["p"])
				var loser := tb if pa >= pb else ta
				var winner := a if pa >= pb else b
				var wt := ta if pa >= pb else tb
				if rng.randf() < 0.25 and loser.size() > 1:
					var target := {}
					var bd := INF
					for l in loser:
						for w in wt:
							var dd := Vector2(int(l["x"]) - int(w["x"]), int(l["y"]) - int(w["y"])).length()
							if dd < bd and dd <= 7.0:
								bd = dd
								target = l
					if not target.is_empty():
						target["c"] = winner["id"]
						target["p"] = float(target["p"]) * 0.8
						add("conquete", "%s est tombée aux mains des %s." % [target["n"], winner["n"]], target["x"], target["y"], 4)
				if t < 0.45:
					rel["s"] = "paix"
					rel["m"] = month
					add("traite", "Les %s et les %s ont signé la paix." % [a["n"], b["n"]], -1, -1, 3)
			rel["t"] = clampf(t, 0.0, 1.0)

func _disasters() -> void:
	for t in alive_towns():
		if rng.randf() > 0.012:
			continue
		var x := int(t["x"])
		var y := int(t["y"])
		var kinds := ["incendie"]
		if river[idx(x, y)] == 1 or is_coastal(x, y):
			kinds.append("crue")
		if y < H * 0.3:
			kinds.append("hiver")
		if float(t["p"]) > 150.0:
			kinds.append("epidemie")
		if site_score(x, y, 5) < 10.0:
			kinds.append("seisme")
		var k: String = kinds[rng.randi() % kinds.size()]
		var loss := float(t["p"]) * rng.randf_range(0.08, 0.25)
		t["p"] = float(t["p"]) - loss
		t["mood"] = maxf(0.1, float(t["mood"]) - 0.3)
		t["hurt"] = month
		add("desastre", T.fmt(T.DISASTERS[k], {"ville": t["n"], "pertes": int(loss)}), x, y, 3)

func _doyens() -> void:
	for t in alive_towns():
		if month - int(t["dm"]) > 12 * rng.randi_range(20, 35):
			var c := culture(int(t["c"]))
			var old: String = t["d"]
			t["d"] = Names.person(c.get("lang", {}), rng)
			t["dm"] = month
			if float(t["p"]) > 90.0:
				add("doyen", "À %s, %s a succédé à %s comme doyen." % [t["n"], t["d"], old], t["x"], t["y"], 1)

func _moods() -> void:
	var fronts := _war_fronts()
	for t in alive_towns():
		var target := 0.6
		if fronts.has(int(t["id"])):
			target -= 0.25
		for w in works:
			if w["k"] == "pierre" and Vector2(int(w["x"]) - int(t["x"]), int(w["y"]) - int(t["y"])).length() <= 8.0:
				target += 0.2
				break
		t["mood"] = clampf(float(t["mood"]) + (target - float(t["mood"])) * 0.25, 0.05, 1.0)

# ------------------------------------------------------------------ actes du Fondateur

func action_cost(key: String) -> int:
	for a in T.ACTIONS:
		if a[0] == key:
			return a[2]
	return 99

func _spend(key: String, memory: float) -> String:
	if not planted:
		return "Le monde n'est pas encore planté."
	if age_over():
		return "L'Âge sans Fondateur a commencé : le monde ne t'écoute plus."
	var cost := action_cost(key)
	if int(founder["essence"]) < cost:
		return "Il te faut %d goutte%s d'Essence. Une goutte revient à chaque nouvelle année du monde." % [cost, "s" if cost > 1 else ""]
	founder["essence"] = int(founder["essence"]) - cost
	founder["acts"] = int(founder["acts"]) + 1
	founder["memory"] = clampf(float(founder["memory"]) + memory, 0.0, 100.0)
	return ""

func act_bless(x: int, y: int) -> String:
	if not inside(x, y) or is_water(idx(x, y)):
		return "On ne bénit pas la mer."
	var e := _spend("benir", 8.0)
	if e != "":
		return e
	blessings.append({"x": x, "y": y, "r": 5, "until": month + 120})
	_year_caps()
	add("fondateur", "Le Fondateur a béni les terres autour de %s." % _place_label(x, y), x, y, 3)
	return ""

func act_dream(town_id: int) -> String:
	var t := town(town_id)
	if t.is_empty() or not t["alive"]:
		return "Choisis d'abord une ville vivante sur la carte."
	var c := culture(int(t["c"]))
	if c["techs"].size() >= T.TECHS.size():
		return "Les %s savent déjà tout ce que ce siècle peut savoir." % c["n"]
	var e := _spend("songe", 10.0)
	if e != "":
		return e
	var k: String = T.TECHS[c["techs"].size()][0]
	c["techs"].append(k)
	add("fondateur", "%s, doyen de %s, a rêvé du Fondateur. Au réveil, les %s connaissaient %s." % [t["d"], t["n"], c["n"], T.tech_name(k)], t["x"], t["y"], 4)
	legends.append({"m": month, "title": "Le songe de %s" % t["d"], "t": "Une nuit, à %s, le doyen %s a vu une flamme qui se souvenait de tout. Elle lui a montré %s." % [t["n"], t["d"], T.tech_name(k)], "by": "scribe"})
	return ""

func act_law(value: String) -> String:
	if not T.VALUES.has(value):
		return "Valeur inconnue."
	var e := _spend("loi", 6.0)
	if e != "":
		return e
	for c in cultures:
		c["val"][value] = clampf(float(c["val"][value]) + 0.15, 0.0, 1.0)
	founder["laws"].append([month, value])
	add("fondateur", "Le Fondateur a gravé une valeur dans la mémoire du monde : %s." % T.VALUES[value][0], -1, -1, 3)
	return ""

func act_stone(x: int, y: int) -> String:
	if not can_settle(x, y):
		return "Une pierre se dresse sur la terre ferme et basse."
	var e := _spend("pierre", 12.0)
	if e != "":
		return e
	works.append({"id": _new_id(), "k": "pierre", "n": "Pierre du Fondateur", "x": x, "y": y, "m": month, "by": "fondateur", "town": -1})
	add("fondateur", "Une pierre s'est dressée près de %s. On dit qu'elle est tiède en hiver." % _place_label(x, y), x, y, 4)
	return ""

func act_appease() -> String:
	var oldest := ""
	var om := 1 << 30
	for key in relations:
		if relations[key]["s"] == "guerre" and int(relations[key]["m"]) < om:
			om = int(relations[key]["m"])
			oldest = key
	if oldest == "":
		return "Aucune guerre en cours. Le monde est en paix."
	var e := _spend("apaiser", 8.0)
	if e != "":
		return e
	var ab := oldest.split(":")
	relations[oldest]["s"] = "paix"
	relations[oldest]["t"] = 0.2
	relations[oldest]["m"] = month
	add("fondateur", "Le Fondateur a soufflé sur la guerre entre les %s et les %s. Les armes sont tombées." % [culture(int(ab[0]))["n"], culture(int(ab[1]))["n"]], -1, -1, 4)
	return ""

func _place_label(x: int, y: int) -> String:
	var best := {}
	var bd := INF
	for t in alive_towns():
		var d := Vector2(int(t["x"]) - x, int(t["y"]) - y).length()
		if d < bd:
			bd = d
			best = t
	if best.is_empty():
		return "la graine"
	return best["n"]

# ------------------------------------------------------------------ boutures

## Accueille un peuple venu d'un autre téléphone. Renvoie "" si c'est fait.
func welcome(b: Dictionary) -> String:
	if not planted:
		return "Plante d'abord ton monde."
	var h := String(b.get("h", ""))
	if h in imported:
		return "Cette bouture a déjà accosté ici."
	var best := Vector2i(-1, -1)
	var bs := -1.0
	for tries in 400:
		var x := rng.randi_range(1, W - 2)
		var y := rng.randi_range(1, H - 2)
		if not can_settle(x, y) or not is_coastal(x, y) or nearest_town_dist(x, y) < 5.0:
			continue
		var s := site_score(x, y, 5) + nearest_town_dist(x, y) * 0.5
		if s > bs:
			bs = s
			best = Vector2i(x, y)
	if best.x < 0:
		return "Aucun rivage libre ne peut les accueillir."
	var v := {}
	for key in T.VALUES:
		v[key] = clampf(float(b.get("val", {}).get(key, 0.5)), 0.05, 0.95)
	var c := new_culture(b.get("lang", Names.make_language(rng)), v)
	if String(b.get("n", "")) != "":
		c["n"] = String(b["n"]).substr(0, 24)
	var n := clampi(int(b.get("techs", 0)), 0, T.TECHS.size())
	for k in n:
		c["techs"].append(T.TECHS[k][0])
	var t := new_town(c, best.x, best.y, 35.0)
	imported.append(h)
	var origin := String(b.get("w", "un monde lointain")).substr(0, 32)
	add("bouture", "Des navires sont arrivés de %s. Les %s ont fondé %s sur le rivage." % [origin, c["n"], t["n"]], best.x, best.y, 5)
	var tale := String(b.get("legend", "")).substr(0, 280)
	legends.append({"m": month, "title": "Les venus de %s" % origin, "t": "Ils racontent : « %s »" % tale if tale != "" else "Ils ne parlent pas de leur monde.", "by": "conteur"})
	_year_caps()
	return ""

# ------------------------------------------------------------------ sauvegarde

func to_dict() -> Dictionary:
	return {
		"seed": seed_value, "name": world_name, "month": month, "rng": str(rng.state),
		"cleared": cleared.keys(), "cultures": cultures, "towns": towns, "routes": routes,
		"relations": relations, "chronicle": chronicle, "ev_total": ev_total, "legends": legends,
		"works": works, "region_names": region_names, "blessings": blessings, "founder": founder,
		"agents_log": agents_log, "imported": imported, "next_id": next_id, "planted": planted,
		"year_notes": year_notes,
	}

## Recharge depuis un dictionnaire. Les champs manquants prennent une valeur par défaut :
## le Ravaudeur vérifie ensuite la cohérence de l'ensemble.
func from_dict(d: Dictionary) -> void:
	generate(int(d.get("seed", 1)), String(d.get("name", "Monde sans nom")))
	month = maxi(0, int(d.get("month", 0)))
	var st := String(d.get("rng", ""))
	if st.is_valid_int():
		rng.state = st.to_int()
	cleared = {}
	for i in d.get("cleared", []):
		if int(i) >= 0 and int(i) < W * H:
			cleared[int(i)] = true
	cultures = _arr(d, "cultures")
	towns = _arr(d, "towns")
	routes = _arr(d, "routes")
	relations = d.get("relations", {}) if d.get("relations") is Dictionary else {}
	chronicle = _arr(d, "chronicle")
	ev_total = int(d.get("ev_total", chronicle.size()))
	legends = _arr(d, "legends")
	works = _arr(d, "works")
	region_names = d.get("region_names", {}) if d.get("region_names") is Dictionary else {}
	blessings = _arr(d, "blessings")
	var f = d.get("founder", {})
	if f is Dictionary:
		for k in f:
			founder[k] = f[k]
	agents_log = d.get("agents_log", {}) if d.get("agents_log") is Dictionary else {}
	imported = _arr(d, "imported")
	next_id = int(d.get("next_id", 1))
	planted = bool(d.get("planted", towns.size() > 0))
	year_notes = _arr(d, "year_notes")
	# JSON relit les entiers en flottants : on les remet d'aplomb
	for t in towns:
		for k in ["id", "c", "x", "y", "f", "dm", "last_col", "last_work"]:
			if t.has(k):
				t[k] = int(t[k])
	for c in cultures:
		for k in ["id", "f", "lt"]:
			if c.has(k):
				c[k] = int(c[k])
	for w in works:
		for k in ["id", "x", "y", "m", "town"]:
			if w.has(k):
				w[k] = int(w[k])
	for r in routes:
		if r is Array and r.size() >= 2:
			r[0] = int(r[0])
			r[1] = int(r[1])
	for list in [chronicle, legends]:
		for e in list:
			if e is Dictionary and e.has("m"):
				e["m"] = int(e["m"])
	for e in chronicle:
		if e is Dictionary:
			e["x"] = int(e.get("x", -1))
			e["y"] = int(e.get("y", -1))
	for b in blessings:
		for k in ["x", "y", "r", "until"]:
			b[k] = int(b.get(k, 0))
	for key in relations:
		if relations[key] is Dictionary:
			relations[key]["m"] = int(relations[key].get("m", 0))
	for n in year_notes:
		if n is Array and n.size() > 0:
			n[0] = int(n[0])
	var laws: Array = founder.get("laws", []) if founder.get("laws") is Array else []
	for l in laws:
		if l is Array and l.size() > 0:
			l[0] = int(l[0])
	founder["laws"] = laws
	founder["essence"] = int(founder.get("essence", 0))
	founder["acts"] = int(founder.get("acts", 0))

static func _arr(d: Dictionary, k: String) -> Array:
	var v = d.get(k, [])
	return v if v is Array else []
