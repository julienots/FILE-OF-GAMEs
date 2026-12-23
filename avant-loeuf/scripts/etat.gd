extends Node
## État de la partie et réglages, sauvegardés dans user://. Écriture atomique : fichier neuf, puis remplacement.
signal change
const FICHIER := "user://partie.json"
const REGLAGES := "user://reglages.json"
const VERSION := 1
const NEUVE := {"version": VERSION, "chapitre": 0, "etape": 0, "heure": 6.5, "jour": 1, "faim": 0.8, "forme": 1.0, "grains": 0, "oeufs": 0, "rang": 5, "devores": 0, "graines": 0, "perdues": 0, "atteint": 0, "fini": 0, "bulle": "", "oies": 0, "ville": {"gens": 0, "voitures": 0, "arbres": 0, "maisons": 0, "immeubles": 0}, "pos": [0, 0, 0], "vu": {}}
var partie := NEUVE.duplicate(true)
var reglages := {"musique": 0.7, "sons": 0.9, "qualite": -1, "lumiere": 1.0, "sensibilite": 1.0, "vibre": true, "intro_vue": false, "niveau": 1.0, "compteur": false}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var r = _lit(REGLAGES)
	if r is Dictionary:
		for k in reglages:
			if r.has(k) and (typeof(r[k]) == typeof(reglages[k]) or r[k] is float): reglages[k] = r[k]

func _lit(f: String) -> Variant:
	for n in [f, f + ".bak"]:
		if FileAccess.file_exists(n):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(n)) == OK and j.data is Dictionary: return j.data
	return null

func _ecrit(f: String, d: Dictionary) -> void:
	var t := FileAccess.open(f + ".tmp", FileAccess.WRITE)
	if t == null: return
	t.store_string(JSON.stringify(d)); t.close()
	var dir := DirAccess.open("user://")
	if FileAccess.file_exists(f): dir.rename(f.get_file(), f.get_file() + ".bak")
	dir.rename(f.get_file() + ".tmp", f.get_file())

func existe() -> bool:
	var p = _lit(FICHIER)
	return p is Dictionary and int(p.get("version", 0)) == VERSION and int(p.get("chapitre", 0)) > 0

## La sauvegarde telle qu’elle est sur le disque, sans la charger.
func lu() -> Dictionary:
	var p = _lit(FICHIER); if not (p is Dictionary) or int(p.get("version", 0)) != VERSION: return {}
	p["atteint"] = maxi(int(p.get("atteint", 0)), int(p.get("etape", 0))); return p
## Une vie neuve garde les chapitres déjà ouverts.
func nouvelle() -> void:
	var a := lu(); partie = NEUVE.duplicate(true); partie["atteint"] = int(a.get("atteint", 0)); partie["fini"] = int(a.get("fini", 0))
func rejoue(e: int) -> void: nouvelle(); partie["etape"] = e; partie["chapitre"] = 1; sauve()

func charge() -> bool:
	var p = _lit(FICHIER)
	if not (p is Dictionary) or int(p.get("version", 0)) != VERSION: return false
	partie = NEUVE.duplicate(true)
	for k in p:
		if partie.has(k): partie[k] = p[k]
	return true

func sauve() -> void: _ecrit(FICHIER, partie)
func sauve_reglages() -> void:
	_ecrit(REGLAGES, reglages); change.emit()
