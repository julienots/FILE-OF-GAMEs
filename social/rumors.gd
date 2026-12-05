extends RefCounted
## Rumeurs différées du village (lot 4, Claude).
##
## Quand la créature effraie un témoin, celui-ci garde le souvenir pour lui un moment
## (DELAY secondes de jeu), puis le raconte au premier voisin croisé à moins de MEET mètres,
## ou à tout le monde quand la cloche rassemble les témoins. Chaque bouche-à-oreille
## (« saut ») déforme un peu plus l'histoire et fait monter la peur de celui qui l'entend.
## Les rumeurs s'éteignent après FADE_DAWNS levers du jour.
##
## Contrat pour game.gd (aucune scène, aucun nœud) :
##   witness(i, pouvoir, lieu)            dans cast(), pour chaque témoin touché ;
##   tick(dt, positions, rassemblement)   chaque trame ; renvoie les transmissions
##                                        [{to, from, origin, power, place, hop, fear}] :
##                                        ajouter `fear` à people[to].fear, toast facultatif ;
##   dawn()                               au passage nuit → jour ;
##   line_for(i)                          réplique de rumeur entendue par le témoin i ("" sinon) ;
##   serialize_state() / restore_state()  clé "rumors" de la sauvegarde v2.
## Événement de quête suggéré : "rumor:<Nom>" pour chaque transmission reçue.

signal changed

const VERSION := 1
const NAMES := ["Alma", "Soline", "Basile", "Noé"]
const POWERS := ["Murmure", "Double", "Clameur"]
const PLACES := ["village", "lac", "repaire", "foret"]
const MEET := 4.5
const DELAY := 20.0
const MAX_HOPS := 3
const FADE_DAWNS := 2
const MAX_RUMORS := 12
## Peur ajoutée à celui qui entend la rumeur, selon le saut (1, 2, 3).
const FEAR_BY_HOP := [0.0, 8.0, 5.0, 3.0]
const MAX_TIME := 1.0e9

## Ce que la rumeur devient à chaque saut (index 0 = premier récit).
const WHAT := {
	"Murmure": ["un murmure", "une voix qui chuchotait son nom", "des dizaines de voix sous la terre"],
	"Double": ["une silhouette qui lui ressemblait", "son propre double", "une procession de doubles sans visage"],
	"Clameur": ["un cri dans le bois", "un hurlement qui faisait trembler les vitres", "un rugissement à réveiller le lac"],
}
const SEEN := {"Murmure": "entendu", "Double": "vu", "Clameur": "entendu"}
const WHERE := {"village": "au village", "lac": "au bord du lac", "repaire": "près des grandes racines", "foret": "dans la forêt"}

var _t := 0.0
var _next := 0
## [{id, origin, power, place, dawns}] du plus ancien au plus récent.
var rumors: Array = []
## Par témoin : id -> {hop, from, at}. Le témoin d'origine a hop 0 et from = lui-même.
var known: Array = [{}, {}, {}, {}]


func witness(i: int, power: String, place: String) -> int:
	if i < 0 or i >= NAMES.size() or not POWERS.has(power) or not PLACES.has(place):
		return -1
	# Même témoin, même pouvoir, même lieu, encore vivant : on ravive au lieu de doubler.
	for r in rumors:
		if r["origin"] == i and r["power"] == power and r["place"] == place:
			r["dawns"] = 0
			known[i][r["id"]] = {"hop": 0, "from": i, "at": _t}
			changed.emit()
			return r["id"]
	var id := _next
	_next += 1
	rumors.append({"id": id, "origin": i, "power": power, "place": place, "dawns": 0})
	known[i][id] = {"hop": 0, "from": i, "at": _t}
	while rumors.size() > MAX_RUMORS:
		_forget(rumors[0]["id"])
	changed.emit()
	return id


func tick(dt: float, positions: Array, gathering: bool = false) -> Array:
	var out: Array = []
	if not is_finite(dt) or dt <= 0.0:
		return out
	_t = minf(_t + dt, MAX_TIME)
	var n := mini(positions.size(), NAMES.size())
	for a in n:
		for b in n:
			if a == b or not (positions[a] is Vector3 and positions[b] is Vector3):
				continue
			if not gathering and (positions[a] as Vector3).distance_to(positions[b]) > MEET:
				continue
			for r in rumors:
				var id: int = r["id"]
				if not known[a].has(id) or known[b].has(id):
					continue
				var k: Dictionary = known[a][id]
				if k["hop"] >= MAX_HOPS or _t - float(k["at"]) < DELAY:
					continue
				var hop: int = int(k["hop"]) + 1
				known[b][id] = {"hop": hop, "from": a, "at": _t}
				out.append({"to": b, "from": a, "origin": r["origin"], "power": r["power"],
					"place": r["place"], "hop": hop, "fear": FEAR_BY_HOP[hop]})
	if not out.is_empty():
		changed.emit()
	return out


func dawn() -> int:
	var gone: Array = []
	for r in rumors:
		r["dawns"] += 1
		if r["dawns"] >= FADE_DAWNS:
			gone.append(r["id"])
	for id in gone:
		_forget(id)
	if not gone.is_empty():
		changed.emit()
	return gone.size()


func line_for(i: int) -> String:
	if i < 0 or i >= NAMES.size():
		return ""
	# Rumeur de seconde main la plus récemment entendue.
	var best := -1
	var best_at := -1.0
	for id in known[i]:
		var e: Dictionary = known[i][id]
		if e["hop"] >= 1 and float(e["at"]) >= best_at:
			best = id
			best_at = float(e["at"])
	if best < 0:
		return ""
	var r := _rumor(best)
	var k: Dictionary = known[i][best]
	var hop: int = k["hop"]
	var origin: String = NAMES[r["origin"]]
	var teller: String = NAMES[k["from"]]
	var what: String = WHAT[r["power"]][hop - 1]
	var seen: String = SEEN[r["power"]]
	var where: String = WHERE[r["place"]]
	if hop == 1:
		return "%s m'a confié avoir %s %s %s. Je ne sais pas quoi en penser." % [origin, seen, what, where]
	if hop == 2:
		return "%s raconte que %s a %s %s %s." % [teller, origin, seen, what, where]
	return "Tout le monde le dit : %s a %s %s %s. Même %s y croit." % [origin, seen, what, where, teller]


func knows(i: int, id: int) -> bool:
	return i >= 0 and i < known.size() and known[i].has(id)


func hop_of(i: int, id: int) -> int:
	return int(known[i][id]["hop"]) if knows(i, id) else -1


func count() -> int:
	return rumors.size()


func reset() -> void:
	_t = 0.0
	_next = 0
	rumors = []
	known = [{}, {}, {}, {}]
	changed.emit()


func serialize_state() -> Dictionary:
	var r: Array = []
	for x in rumors:
		r.append([x["id"], x["origin"], POWERS.find(x["power"]), PLACES.find(x["place"]), x["dawns"]])
	var k: Array = []
	for i in NAMES.size():
		var list: Array = []
		var ids: Array = known[i].keys()
		ids.sort()
		for id in ids:
			var e: Dictionary = known[i][id]
			list.append([id, e["hop"], e["from"], e["at"]])
		k.append(list)
	return {"v": VERSION, "t": _t, "next": _next, "r": r, "k": k}


## Relecture atomique : tout est vérifié avant de toucher à l'état courant.
func restore_state(data) -> bool:
	if not (data is Dictionary):
		return false
	if _int(data.get("v"), VERSION, VERSION) < 0:
		return false
	var t = data.get("t")
	if not (t is float or t is int) or not is_finite(float(t)) or float(t) < 0.0 or float(t) > MAX_TIME:
		return false
	var next := _int(data.get("next"), 0, 1 << 30)
	if next < 0:
		return false
	var raw_r = data.get("r")
	var raw_k = data.get("k")
	if not (raw_r is Array) or raw_r.size() > MAX_RUMORS or not (raw_k is Array) or raw_k.size() != NAMES.size():
		return false
	var new_r: Array = []
	var ids := {}
	for x in raw_r:
		if not (x is Array) or x.size() != 5:
			return false
		var id := _int(x[0], 0, next - 1)
		var origin := _int(x[1], 0, NAMES.size() - 1)
		var power := _int(x[2], 0, POWERS.size() - 1)
		var place := _int(x[3], 0, PLACES.size() - 1)
		var dawns := _int(x[4], 0, FADE_DAWNS - 1)
		if id < 0 or origin < 0 or power < 0 or place < 0 or dawns < 0 or ids.has(id):
			return false
		ids[id] = origin
		new_r.append({"id": id, "origin": origin, "power": POWERS[power], "place": PLACES[place], "dawns": dawns})
	var new_k: Array = []
	for i in NAMES.size():
		var list = raw_k[i]
		if not (list is Array):
			return false
		var d := {}
		for e in list:
			if not (e is Array) or e.size() != 4:
				return false
			var id := _int(e[0], 0, next - 1)
			var hop := _int(e[1], 0, MAX_HOPS)
			var from := _int(e[2], 0, NAMES.size() - 1)
			var at = e[3]
			if id < 0 or hop < 0 or from < 0 or not ids.has(id) or d.has(id):
				return false
			if not (at is float or at is int) or not is_finite(float(at)) or float(at) < 0.0 or float(at) > float(t):
				return false
			# Cohérence : seul le témoin d'origine connaît la rumeur au saut 0, de sa propre bouche.
			if (hop == 0) != (i == ids[id]) or (hop == 0 and from != i) or (hop > 0 and from == i):
				return false
			d[id] = {"hop": hop, "from": from, "at": float(at)}
		new_k.append(d)
	# Chaque rumeur doit être connue de son témoin d'origine.
	for id in ids:
		if not new_k[ids[id]].has(id):
			return false
	_t = float(t)
	_next = next
	rumors = new_r
	known = new_k
	changed.emit()
	return true


func _rumor(id: int) -> Dictionary:
	for r in rumors:
		if r["id"] == id:
			return r
	return {}


func _forget(id: int) -> void:
	for i in rumors.size():
		if rumors[i]["id"] == id:
			rumors.remove_at(i)
			break
	for d in known:
		d.erase(id)


## Entier dans [lo, hi] accepté aussi sous forme de flottant JSON entier ; -1 sinon.
static func _int(x, lo: int, hi: int) -> int:
	if x is int:
		return x if x >= lo and x <= hi else -1
	if x is float and is_finite(x) and x == floorf(x) and x >= lo and x <= hi:
		return int(x)
	return -1
