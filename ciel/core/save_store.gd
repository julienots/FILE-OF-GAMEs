extends RefCounted
## Sauvegarde locale versionnée, à deux générations.
## - Écriture atomique (fichier temporaire puis renommage), en alternant save_0 / save_1.
## - Chaque fichier porte un numéro d'ordre, une version et une empreinte du contenu.
## - Au chargement, on prend la génération valide la plus récente ; si la dernière est illisible,
##   on reprend la précédente ; si aucune n'est lisible, on le signale et le jeu repart proprement.
const Tuning = preload("res://ciel/core/tuning.gd")

var dir := "user://ciel"
var last_status := ""        # "ok", "fallback", "corrupt", "none"

func _init(path := "user://ciel") -> void:
	dir = path

func _path(i: int) -> String:
	return "%s/save_%d.json" % [dir, i]

static func _digest(text: String) -> String:
	return text.sha256_text().substr(0, 16)

func _read(i: int) -> Dictionary:
	var p := _path(i)
	if not FileAccess.file_exists(p):
		return {"state": "missing"}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"state": "bad"}
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {"state": "bad"}
	var d: Dictionary = j.data
	if not d.has("payload") or not d.has("check") or not d.has("order") or not d.has("version"):
		return {"state": "bad"}
	if int(d["version"]) > Tuning.SAVE_VERSION:
		return {"state": "bad"}
	var payload := String(d["payload"])
	if _digest(payload) != String(d["check"]):
		return {"state": "bad"}
	var pj := JSON.new()
	if pj.parse(payload) != OK or typeof(pj.data) != TYPE_DICTIONARY:
		return {"state": "bad"}
	return {"state": "ok", "order": int(d["order"]), "data": migrate(pj.data, int(d["version"]))}

## Migration des anciennes versions (aucune pour l'instant : version 1).
static func migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data

func has_save() -> bool:
	return FileAccess.file_exists(_path(0)) or FileAccess.file_exists(_path(1))

## Charge la génération valide la plus récente. Renvoie {} si rien n'est utilisable.
func load_latest() -> Dictionary:
	var r0 := _read(0)
	var r1 := _read(1)
	var good := []
	for r in [r0, r1]:
		if r["state"] == "ok":
			good.append(r)
	if good.is_empty():
		last_status = "none" if r0["state"] == "missing" and r1["state"] == "missing" else "corrupt"
		return {}
	good.sort_custom(func(a, b): return a["order"] > b["order"])
	var bad_newer := false
	for r in [r0, r1]:
		if r["state"] == "bad":
			bad_newer = true
	last_status = "fallback" if bad_newer else "ok"
	return good[0]["data"]

func save(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var r0 := _read(0)
	var r1 := _read(1)
	var o0: int = r0.get("order", -1)
	var o1: int = r1.get("order", -1)
	# on écrase la génération la plus ancienne (ou une génération illisible)
	var slot := 0 if o0 <= o1 else 1
	var order: int = maxi(o0, o1) + 1
	var payload := JSON.stringify(data)
	var body := {"version": Tuning.SAVE_VERSION, "order": order, "check": _digest(payload), "payload": payload}
	var tmp := _path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(body, "", true))
	f.close()
	var err := DirAccess.rename_absolute(tmp, _path(slot))
	return err == OK

func wipe() -> void:
	for i in 2:
		if FileAccess.file_exists(_path(i)):
			DirAccess.remove_absolute(_path(i))
