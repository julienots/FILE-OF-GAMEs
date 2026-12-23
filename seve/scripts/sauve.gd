extends Node
## Profil du joueur, enregistré en double pour survivre à une coupure.

const CHEMIN := "user://profil.json"
signal change
var p: Dictionary
var jetable := false ## tests : rien n'est écrit

func _ready() -> void:
	charger()

func neuf() -> Dictionary:
	return {"version": 1, "nom": "Toi", "graines": 50, "petales": {}, "record_petales": 0, "chemin": 0, "heros": ["braise", "pic", "mousse"], "niveaux": {}, "habillages": {"braise": [0], "pic": [0], "mousse": [0]}, "porte": {},
		"choix": "braise", "mode": "floraison", "chapitre": 0, "entraine": false, "nuit_record": 0, "parties": 0, "victoires": 0, "serie": 0, "quetes": [], "jour": "",
		"reglages": {"musique": 0.8, "effets": 1.0, "vibration": true, "qualite": 1, "secousse": true, "gaucher": false, "auto_qualite": true}}

func charger() -> void:
	p = neuf()
	for f: String in [CHEMIN, CHEMIN + ".bak"]:
		if not FileAccess.file_exists(f): continue
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(f)) != OK or typeof(j.data) != TYPE_DICTIONARY: continue
		_fusion(p, j.data)
		break
	_assainir()
	verifier_jour()

func _fusion(base: Dictionary, lu: Dictionary) -> void:
	for k: String in lu:
		if not base.has(k): continue
		var a = base[k]
		var b = lu[k]
		if typeof(a) == TYPE_DICTIONARY:
			if typeof(b) != TYPE_DICTIONARY: continue
			if k == "reglages": _fusion(a, b)
			else: base[k] = b
		elif typeof(a) == TYPE_INT and typeof(b) in [TYPE_FLOAT, TYPE_INT]: base[k] = int(b)
		elif typeof(a) == typeof(b): base[k] = b

func _assainir() -> void:
	p.graines = maxi(0, p.graines)
	p.chapitre = clampi(p.chapitre, 0, Donnees.CHAPITRES.size())
	p.chemin = clampi(p.chemin, 0, Donnees.CHEMIN.size())
	var h: Array = []
	for id in ["braise", "pic", "mousse"] + Array(p.heros):
		if typeof(id) == TYPE_STRING and Donnees.HEROS.has(id) and not h.has(id): h.append(id)
	p.heros = h
	if not h.has(p.choix): p.choix = "braise"
	for d: String in ["petales", "niveaux", "porte"]:
		var net := {}
		for k in p[d]:
			if Donnees.HEROS.has(k) and typeof(p[d][k]) in [TYPE_INT, TYPE_FLOAT]: net[k] = maxi(0, int(p[d][k]))
		p[d] = net
	for id: String in h:
		var l: Array = [0]
		if typeof(p.habillages.get(id)) == TYPE_ARRAY:
			for x in p.habillages[id]:
				if typeof(x) in [TYPE_INT, TYPE_FLOAT] and int(x) in [1, 2] and not l.has(int(x)): l.append(int(x))
		p.habillages[id] = l
		if not l.has(int(p.porte.get(id, 0))): p.porte[id] = 0
	if not p.mode in ["floraison", "nuit"]: p.mode = "floraison"
	var q: Array = []
	for x in p.quetes:
		if typeof(x) == TYPE_DICTIONARY and x.has_all(["id", "n", "fait", "pris", "gain"]): q.append({"id": str(x.id), "n": int(x.n), "fait": int(x.fait), "pris": bool(x.pris), "gain": int(x.gain)})
	p.quetes = q

func sauver() -> void:
	change.emit()
	if jetable: return
	var t := JSON.stringify(p)
	var f := FileAccess.open(CHEMIN + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(t)
	f.close()
	var d := DirAccess.open("user://")
	if FileAccess.file_exists(CHEMIN):
		if FileAccess.file_exists(CHEMIN + ".bak"): d.remove("profil.json.bak")
		d.rename("profil.json", "profil.json.bak")
	d.rename("profil.json.tmp", "profil.json")

func verifier_jour() -> void:
	var j := Time.get_date_string_from_system()
	if p.jour == j and p.quetes.size() == 3: return
	p.jour = j
	var r := RandomNumberGenerator.new()
	r.seed = hash(j)
	var l := Donnees.QUETES.duplicate()
	p.quetes = []
	for i in 3:
		var q: Dictionary = l.pop_at(r.randi() % l.size())
		p.quetes.append({"id": q.id, "n": q.n[r.randi() % 2], "fait": 0, "pris": false, "gain": q.gain})
	sauver()

func quete_txt(q: Dictionary) -> String:
	for d in Donnees.QUETES:
		if d.id == q.id: return d.txt % q.n
	return ""

func avance_quete(id: String, n := 1) -> void:
	for q in p.quetes:
		if q.id == id and not q.pris: q.fait = mini(q.n, q.fait + n)

func quetes_pretes() -> int:
	var n := 0
	for q in p.quetes:
		if q.fait >= q.n and not q.pris: n += 1
	return n

func total() -> int:
	var t := 0
	for k in p.petales: t += int(p.petales[k])
	return t

func petales(id: String) -> int: return int(p.petales.get(id, 0))
func niveau(id: String) -> int: return clampi(int(p.niveaux.get(id, 1)), 1, Donnees.NIVEAU_MAX)
func porte(id: String) -> int: return int(p.porte.get(id, 0))
func possede(id: String) -> bool: return p.heros.has(id)

func ajoute_petales(id: String, n: int) -> void:
	p.petales[id] = maxi(0, petales(id) + n)
	p.record_petales = maxi(p.record_petales, total())

## Paliers du chemin atteints et pas encore encaissés
func paliers_prets() -> int:
	var n := 0
	for i in range(p.chemin, Donnees.CHEMIN.size()):
		if p.record_petales >= Donnees.CHEMIN[i][0]: n += 1
		else: break
	return n

func prendre_palier() -> Array:
	if paliers_prets() == 0: return []
	var r: Array = Donnees.CHEMIN[p.chemin]
	p.chemin += 1
	match r[1]:
		"graines": p.graines += int(r[2])
		"heros":
			if possede(r[2]): r = [r[0], "graines", 200, r[2]]
			else: debloque(r[2])
		"habillage":
			var a: PackedStringArray = str(r[2]).split(":")
			if habille(a[0], int(a[1])): r = [r[0], "graines", Donnees.PRIX_HABILLAGE[int(a[1])] / 2, r[2]]
	if r.size() == 4: p.graines += int(r[2])
	sauver()
	return r

func debloque(id: String) -> void:
	if not p.heros.has(id): p.heros.append(id)
	if not p.habillages.has(id): p.habillages[id] = [0]

## Ajoute un habillage. Vrai s'il était déjà là.
func habille(id: String, n: int) -> bool:
	if not p.habillages.has(id): p.habillages[id] = [0]
	if p.habillages[id].has(n): return true
	p.habillages[id].append(n)
	return false

func acheter_niveau(id: String) -> bool:
	var n := niveau(id)
	if n >= Donnees.NIVEAU_MAX or p.graines < Donnees.PRIX_NIVEAU[n + 1]: return false
	p.graines -= Donnees.PRIX_NIVEAU[n + 1]
	p.niveaux[id] = n + 1
	sauver()
	return true

func acheter_habillage(id: String, n: int) -> bool:
	if p.habillages[id].has(n) or p.graines < Donnees.PRIX_HABILLAGE[n]: return false
	p.graines -= Donnees.PRIX_HABILLAGE[n]
	p.habillages[id].append(n)
	p.porte[id] = n
	sauver()
	return true

func reglage(k: String): return p.reglages[k]
func vibre(ms: int) -> void:
	if p.reglages.vibration: Input.vibrate_handheld(ms)
