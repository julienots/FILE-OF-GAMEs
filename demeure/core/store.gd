extends RefCounted
## Sauvegarde qui se répare elle-même.
## - Trois générations tournantes (save_0..2), écriture atomique (temporaire puis renommage).
## - Chaque fichier porte un numéro d'ordre, une version et une empreinte SHA-256 du contenu.
## - Au chargement on prend la génération valide la plus récente ; les fichiers abîmés sont
##   mis de côté (.abime) et réécrits depuis une génération saine : le monde se recoud.

const VERSION := 1
const GENERATIONS := 3

var dir := "user://demeure"
var last_status := ""     # "ok", "repare", "aucune", "perdue"
var last_report: Array = []

func _init(path := "user://demeure") -> void:
	dir = path

func _path(i: int) -> String:
	return "%s/save_%d.json" % [dir, i]

static func digest(text: String) -> String:
	return text.sha256_text().substr(0, 24)

func _read(i: int) -> Dictionary:
	var p := _path(i)
	if not FileAccess.file_exists(p):
		return {"state": "missing"}
	var text := FileAccess.get_file_as_string(p)
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {"state": "bad"}
	var d: Dictionary = j.data
	for k in ["payload", "check", "order", "version"]:
		if not d.has(k):
			return {"state": "bad"}
	if int(d["version"]) > VERSION:
		return {"state": "bad"}
	var payload := String(d["payload"])
	if digest(payload) != String(d["check"]):
		return {"state": "bad"}
	var pj := JSON.new()
	if pj.parse(payload) != OK or typeof(pj.data) != TYPE_DICTIONARY:
		return {"state": "bad"}
	return {"state": "ok", "order": int(d["order"]), "data": pj.data}

func has_save() -> bool:
	for i in GENERATIONS:
		if FileAccess.file_exists(_path(i)):
			return true
	return false

func load_latest() -> Dictionary:
	last_report = []
	var reads := []
	var best := -1
	for i in GENERATIONS:
		var r := _read(i)
		reads.append(r)
		if r["state"] == "ok" and (best < 0 or int(r["order"]) > int(reads[best]["order"])):
			best = i
	var bad := []
	for i in GENERATIONS:
		if reads[i]["state"] == "bad":
			bad.append(i)
	if best < 0:
		last_status = "perdue" if bad.size() > 0 else "aucune"
		if bad.size() > 0:
			last_report.append("Aucune génération de la sauvegarde n'était lisible. Les fichiers abîmés sont gardés de côté.")
			for i in bad:
				_quarantine(i)
		return {}
	last_status = "ok"
	for i in bad:
		last_status = "repare"
		_quarantine(i)
		last_report.append("La génération %d de la sauvegarde était abîmée. Le Ravaudeur l'a recousue depuis la génération %d." % [i, best])
	# une génération plus récente mais abîmée : on réécrit tout de suite depuis la saine
	if last_status == "repare":
		_write(reads[best]["data"], int(reads[best]["order"]))
	return reads[best]["data"]

func _quarantine(i: int) -> void:
	var p := _path(i)
	if FileAccess.file_exists(p):
		DirAccess.rename_absolute(p, p + ".abime")

func _next_order() -> Array:
	var order := 0
	var slot := 0
	var oldest := 1 << 62
	for i in GENERATIONS:
		var r := _read(i)
		if r["state"] == "ok":
			order = maxi(order, int(r["order"]))
			if int(r["order"]) < oldest:
				oldest = int(r["order"])
				slot = i
		else:
			# un emplacement vide ou abîmé est le premier à remplir
			oldest = -1
			slot = i
	return [order + 1, slot]

func save(data: Dictionary) -> bool:
	var o := _next_order()
	return _write(data, int(o[0]), int(o[1]))

func _write(data: Dictionary, order: int, slot := -1) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	if slot < 0:
		slot = order % GENERATIONS
	var payload := JSON.stringify(data, "", false, true)  # précision complète : le monde relu continue la même histoire
	var doc := JSON.stringify({"version": VERSION, "order": order, "check": digest(payload), "payload": payload})
	var tmp := _path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(doc)
	f.close()
	return DirAccess.rename_absolute(tmp, _path(slot)) == OK

func wipe() -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
