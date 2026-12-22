extends Node
## Partie en cours, réglages, sauvegarde. Écriture dans un fichier temporaire puis échange : jamais de partie à moitié écrite.
signal change
const FICHIER := "user://malnuit.json"
const REGLAGES := "user://reglages.json"

var jour := 1
var phase := "nuit"
var temps := 0.0
var effroi := 0
var pouvoirs := {}
var gens := {}             # id -> {"raison", "brise", "aime", "reves"}
var noeuds := []           # maisons dont le nœud est défait
var vu := {}
var fin := ""
var fins := []
var stats := {"cris": 0, "objets": 0, "reves": 0, "apparitions": 0, "temps": 0.0}
var en_cours := false
var reglages := {"qualite": 1, "sensibilite": 1.0, "musique": 0.8, "sons": 1.0, "vibration": true, "inverser": false, "auto": true, "luminosite": 1.2}
var dossier := "user://"

func _ready() -> void:
	var d = _lire(REGLAGES)
	if d is Dictionary:
		for k in reglages:
			if d.has(k) and typeof(d[k]) in [typeof(reglages[k]), TYPE_FLOAT, TYPE_INT, TYPE_BOOL]: reglages[k] = d[k]
	d = _lire(FICHIER)
	if d is Dictionary and d.get("fins") is Array: fins = d["fins"]
	reglages["qualite"] = clampi(int(reglages["qualite"]), 0, 2)

func nouvelle() -> void:
	jour = 1; phase = "nuit"; temps = 0.0; effroi = 0
	pouvoirs = {}; gens = {}; noeuds = []; vu = {}; fin = ""
	stats = {"cris": 0, "objets": 0, "reves": 0, "apparitions": 0, "temps": 0.0}
	en_cours = true

func a(p: String) -> bool: return pouvoirs.has(p)

func personne(id: String) -> Dictionary:
	if not gens.has(id): gens[id] = {"raison": 100.0, "brise": false, "aime": false, "reves": 0}
	return gens[id]

func gagner(n: int) -> void:
	effroi += n
	change.emit()

func acheter(id: String) -> bool:
	for u in Donnees.AMELIORATIONS:
		if u["id"] == id and not a(id) and effroi >= u["prix"]:
			effroi -= u["prix"]
			pouvoirs[id] = true
			change.emit()
			sauver()
			return true
	return false

func existe() -> bool:
	var d = _lire(FICHIER)
	return d is Dictionary and d.get("v", 0) == 1 and d.get("fin", "") == ""

func sauver() -> void:
	if not en_cours: return
	_ecrire(FICHIER, {"v": 1, "jour": jour, "phase": phase, "temps": temps, "effroi": effroi, "pouvoirs": pouvoirs, "gens": gens, "noeuds": noeuds, "vu": vu, "fin": fin, "fins": fins, "stats": stats})

func charger() -> bool:
	var d = _lire(FICHIER)
	if not (d is Dictionary) or d.get("v", 0) != 1: return false
	nouvelle()
	jour = maxi(1, int(d.get("jour", 1)))
	phase = "jour" if d.get("phase", "nuit") == "jour" else "nuit"
	temps = float(d.get("temps", 0.0))
	effroi = int(d.get("effroi", 0))
	for k in ["pouvoirs", "vu", "stats"]:
		if d.get(k) is Dictionary: get(k).merge(d[k], true)
	if d.get("gens") is Dictionary:
		for id in d["gens"]:
			if d["gens"][id] is Dictionary: personne(id).merge(d["gens"][id], true)
	if d.get("noeuds") is Array:
		for n in d["noeuds"]:
			if not n in noeuds: noeuds.append(n)
	if d.get("fins") is Array: fins = d["fins"]
	return true

func regler(k: String, v) -> void:
	reglages[k] = v
	_ecrire(REGLAGES, reglages)
	change.emit()

func vibrer(ms: int) -> void:
	if reglages["vibration"]: Input.vibrate_handheld(ms, 0.6)

func _lire(f: String):
	for chemin in [f, f + ".bak"]:
		if FileAccess.file_exists(chemin):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(chemin)) == OK and j.data is Dictionary: return j.data
	return null

func _ecrire(f: String, d: Dictionary) -> void:
	var h := FileAccess.open(f + ".tmp", FileAccess.WRITE)
	if h == null: return
	h.store_string(JSON.stringify(d))
	h.close()
	var dir := DirAccess.open("user://")
	if FileAccess.file_exists(f): dir.rename(f, f + ".bak")
	dir.rename(f + ".tmp", f)
