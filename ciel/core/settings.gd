extends RefCounted
## Réglages du joueur, conservés à part de la sauvegarde (une partie illisible ne les perd pas).

const PATH := "user://ciel/settings.cfg"
const DEFAULTS := {
	"sensitivity": 1.0, "invert_y": false, "controls_scale": 1.0, "left_handed": false,
	"reduced_motion": false, "subtitle_size": 1, "subtitle_bg": true,
	"vol_master": 0.9, "vol_amb": 0.8, "vol_fx": 0.9, "vol_voice": 0.9,
	"low_graphics": false, "dev_overlay": false,
}
var values := DEFAULTS.duplicate()
var path := PATH

func _init(p := PATH) -> void:
	path = p

func get_value(k: String) -> Variant:
	return values.get(k, DEFAULTS.get(k))

func set_value(k: String, v: Variant) -> void:
	values[k] = v

func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for k in DEFAULTS:
		var v: Variant = cfg.get_value("options", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (typeof(DEFAULTS[k]) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			values[k] = v

func save_file() -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("options", k, values[k])
	cfg.save(path)
