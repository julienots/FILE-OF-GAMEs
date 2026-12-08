extends RefCounted
## Ce que savent les habitants, et comment ils l'ont appris.
## Une information connue du joueur ne devient celle d'un habitant qu'après :
##   - une parole du joueur (privée : seul l'interlocuteur ; publique : tous ceux qui sont à portée) ;
##   - une observation (l'habitant était là) ;
##   - une transmission d'un autre habitant (avec un délai et une source mémorisée).
## Chaque transmission visible est renvoyée par tick() pour que le jeu la montre.
const Tuning = preload("res://ciel/core/tuning.gd")

signal changed

## Fiches : ce que chacun veut aujourd'hui, ce qu'il sait, en qui il a confiance, ce qui le fait changer de plan.
const PROFILES := {
	"nora": {"name": "Nora", "wants": "reproduire une ouverture stable", "knows": ["passages", "cameras", "voix"],
		"trusts": [], "changes_plan": "une preuve que le joueur sait observer"},
	"malik": {"name": "Malik", "wants": "que la tournée se passe sans histoire", "knows": ["horaires", "comptoir_hors_champ", "compteur_venelle"],
		"trusts": ["elise"], "changes_plan": "une incohérence montrée en privé"},
	"elise": {"name": "Élise", "wants": "être à l'arrêt à 18 h 32", "knows": ["boucle", "oiseau"],
		"trusts": ["malik"], "changes_plan": "qu'on respecte son rendez-vous, ou qu'on la trahisse en public"},
	"bernard": {"name": "Bernard", "wants": "une fête sans écart", "knows": ["acces_service", "bache"],
		"trusts": ["gisele", "elise"], "changes_plan": "une raison de se méfier"},
	"gisele": {"name": "Gisèle", "wants": "savoir avant les autres", "knows": [],
		"trusts": ["bernard"], "changes_plan": "un bon ragot"},
	"pujol": {"name": "M. Pujol", "wants": "la part avec la fraise", "knows": [],
		"trusts": [], "changes_plan": "rien"},
}

var people := {}          # id -> {"knows": {fact: {"how", "from", "t"}}, "flags": {}}
var pending := []         # transmissions à venir : {"from", "to", "fact", "at"}
var clock := 0.0
## Optionnel : (from, to) -> bool. Une transmission due n'a lieu que si les deux se rencontrent ;
## au-delà de MEET_GRACE secondes de retard elle a lieu quand même (téléphone, voisinage).
var can_meet: Callable
const MEET_GRACE := 90.0

func _init() -> void:
	reset()

func reset() -> void:
	people.clear()
	pending.clear()
	clock = 0.0
	for id in PROFILES:
		people[id] = {"knows": {}, "flags": {}}

func knows(id: String, fact: String) -> bool:
	return people.has(id) and people[id]["knows"].has(fact)

func how(id: String, fact: String) -> String:
	return people[id]["knows"][fact]["how"] if knows(id, fact) else ""

func source(id: String, fact: String) -> String:
	return people[id]["knows"][fact]["from"] if knows(id, fact) else ""

func flag(id: String, f: String) -> bool:
	return bool(people[id]["flags"].get(f, false))

func set_flag(id: String, f: String, v := true) -> void:
	people[id]["flags"][f] = v
	changed.emit()

func _learn(id: String, fact: String, how_: String, from: String) -> bool:
	if knows(id, fact):
		return false
	people[id]["knows"][fact] = {"how": how_, "from": from, "t": clock}
	_react(id, fact, how_, from)
	return true

## Le joueur dit quelque chose. `listener` est l'interlocuteur ; `bystanders` ceux qui entendent aussi.
## En privé, bystanders est vide. Renvoie la liste de ceux qui ont appris.
func player_says(fact: String, listener: String, bystanders: Array, public: bool) -> Array:
	var learned := []
	if _learn(listener, fact, "public" if public else "private", "joueur"):
		learned.append(listener)
	if public:
		for b in bystanders:
			if b != listener and _learn(b, fact, "overheard", "joueur"):
				learned.append(b)
	changed.emit()
	return learned

## Un habitant voit quelque chose lui-même.
func observe(id: String, fact: String) -> void:
	if _learn(id, fact, "seen", id):
		changed.emit()

## Politique de transmission de chacun : qui raconte quoi à qui.
func _react(id: String, fact: String, how_: String, _from: String) -> void:
	# Un secret d'Élise entendu en public finit toujours par lui revenir.
	if fact == "elise_secret" and id != "elise" and (how_ == "public" or how_ == "overheard"):
		_schedule(id, "elise", "elise_secret", 20.0)
	match id:
		"gisele":
			# Gisèle raconte tout à Bernard, avec un peu de retard.
			_schedule("gisele", "bernard", fact, Tuning.GOSSIP_DELAY)
		"elise":
			if fact == "elise_secret":
				people["elise"]["flags"]["closed"] = true
				_schedule("elise", "bernard", "player_snoops", 4.0)
		"malik":
			if fact in ["bird", "car", "plane", "dog"]:
				if how_ == "private":
					people["malik"]["flags"]["helps"] = true
				elif how_ == "public":
					people["malik"]["flags"]["guarded"] = true
		"bernard":
			if fact in ["bird", "car", "plane", "dog", "loop", "elise_secret", "player_snoops"]:
				people["bernard"]["flags"]["suspicious"] = true

func _schedule(from: String, to: String, fact: String, delay: float) -> void:
	for p in pending:
		if p["to"] == to and p["fact"] == fact:
			return
	pending.append({"from": from, "to": to, "fact": fact, "at": clock + delay})

## Fait avancer le temps. Renvoie les transmissions effectuées (pour les montrer au joueur).
func tick(dt: float) -> Array:
	clock += dt
	var done := []
	for p in pending.duplicate():
		if clock >= p["at"]:
			if can_meet.is_valid() and clock < p["at"] + MEET_GRACE and not can_meet.call(p["from"], p["to"]):
				continue
			pending.erase(p)
			if _learn(p["to"], p["fact"], "told", p["from"]):
				done.append(p)
	if done.size() > 0:
		changed.emit()
	return done

# --- conséquences lisibles par le reste du jeu ---
## Transmission que `id` doit faire maintenant (il va voir le destinataire), sinon "".
func due_from(id: String) -> String:
	for p in pending:
		if p["from"] == id and clock >= p["at"]:
			return p["to"]
	return ""

func bernard_suspicious() -> bool:
	return flag("bernard", "suspicious")

func malik_helps() -> bool:
	return flag("malik", "helps") and not flag("malik", "guarded")

func elise_helps() -> bool:
	return flag("elise", "waited") and not flag("elise", "closed")

## D'où Bernard tient-il sa méfiance ? (pour sa réplique et le carnet)
func bernard_source() -> String:
	for f in ["player_snoops", "bird", "car", "plane", "dog", "loop", "elise_secret"]:
		if knows("bernard", f):
			return source("bernard", f)
	return ""

func serialize_state() -> Dictionary:
	return {"people": people.duplicate(true), "pending": pending.duplicate(true), "clock": clock}

func restore_state(d: Dictionary) -> void:
	reset()
	var p: Dictionary = d.get("people", {})
	for id in p:
		if people.has(id):
			people[id] = {"knows": Dictionary(p[id].get("knows", {})), "flags": Dictionary(p[id].get("flags", {}))}
	pending = Array(d.get("pending", []))
	clock = float(d.get("clock", 0.0))
	changed.emit()
