extends Node
## Bruitages 2D et 3D, boucles, musiques en fondu, file de répliques avec sous-titres.
signal replique(qui: String, texte: String, duree: float, id: String)
signal silence
var T := {}
var _c := {}
var _p2 := []
var _p3 := []
var _i2 := 0
var _i3 := 0
var _m := []
var _mi := 0
var musique := ""
var _v: AudioStreamPlayer
var _file := []
var _boucles := {}
var _der := {}
var parle_id := ""
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; T = JSON.parse_string(FileAccess.get_file_as_string("res://data/repliques.json"))
	for b in ["Musique", "Sons", "Voix"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var l := AudioEffectHardLimiter.new(); l.ceiling_db = -1.0; AudioServer.add_bus_effect(0, l)
	for i in 10: var p := AudioStreamPlayer.new(); p.bus = "Sons"; add_child(p); _p2.append(p)
	for i in 22: var p := AudioStreamPlayer3D.new(); p.bus = "Sons"; p.unit_size = 14.0; p.max_distance = 420.0; p.attenuation_filter_cutoff_hz = 9000; add_child(p); _p3.append(p)
	for i in 2: var p := AudioStreamPlayer.new(); p.bus = "Musique"; p.volume_db = -60; add_child(p); _m.append(p)
	_v = AudioStreamPlayer.new(); _v.bus = "Voix"; add_child(_v); _v.finished.connect(_suite); volumes()
func volumes() -> void:
	for k in [["Musique", Etat.opt["musique"] * 0.62], ["Sons", Etat.opt["sons"] * 0.8], ["Voix", Etat.opt["voix"]]]: var i := AudioServer.get_bus_index(k[0]); AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, k[1]))); AudioServer.set_bus_mute(i, k[1] < 0.01)
func flux(ch: String) -> AudioStream:
	if not _c.has(ch): _c[ch] = load("res://audio/" + ch + ".ogg")
	return _c[ch]
func _nom(n: String) -> String:
	if _c.has("n_" + n): var k: int = _c["n_" + n]; return n if k == 0 else "%s_%d" % [n, randi() % k]
	var k := 0
	while ResourceLoader.exists("res://audio/sfx/%s_%d.ogg" % [n, k]): k += 1
	_c["n_" + n] = k; return n if k == 0 else "%s_%d" % [n, randi() % k]
func joue(n: String, vol := 0.0, ton := 1.0) -> void: var p: AudioStreamPlayer = _p2[_i2]; _i2 = (_i2 + 1) % _p2.size(); p.stream = flux("sfx/" + _nom(n)); p.volume_db = vol; p.pitch_scale = ton * randf_range(0.96, 1.04); p.play()
func la(n: String, pos: Vector3, vol := 0.0, ton := 1.0) -> void:
	var t := Time.get_ticks_msec(); if t - _der.get(n, -999) < 45: return
	_der[n] = t; var p: AudioStreamPlayer3D = _p3[_i3]; _i3 = (_i3 + 1) % _p3.size(); p.stream = flux("sfx/" + _nom(n)); p.global_position = pos; p.volume_db = vol + 4; p.pitch_scale = ton * randf_range(0.93, 1.07); p.play()
func boucle(n: String, vol: float) -> void:
	if not _boucles.has(n):
		if vol <= 0.01: return
		var p := AudioStreamPlayer.new(); p.bus = "Sons"; var s: AudioStreamOggVorbis = flux("sfx/" + n).duplicate(); s.loop = true; p.stream = s; p.volume_db = -60; add_child(p); p.play(); _boucles[n] = [p, vol]
	_boucles[n][1] = vol
func couper_boucles() -> void: for k in _boucles: _boucles[k][1] = 0.0
func mus(n: String) -> void:
	if musique == n: return
	musique = n; _mi = 1 - _mi
	if n != "": var s: AudioStreamOggVorbis = flux("mus/" + n); s.loop = true; _m[_mi].stream = s; _m[_mi].play()
func _process(dt: float) -> void:
	var duck := -5.0 if _v.playing else 0.0
	for i in 2: var but := duck if i == _mi and musique != "" else -60.0; _m[i].volume_db = move_toward(_m[i].volume_db, but, dt * (45 if but > -50 else 28)); if _m[i].volume_db <= -59 and _m[i].playing: _m[i].stop()
	for k in _boucles: var b: Array = _boucles[k]; b[0].volume_db = lerpf(b[0].volume_db, linear_to_db(maxf(0.001, b[1])), 1 - exp(-6 * dt)); b[0].stream_paused = b[0].volume_db < -52
## Dit une réplique. urgent : remplace ce qui se dit.
func dire(id: String, urgent := false) -> void:
	if urgent: _file.clear(); _v.stop(); parle_id = ""
	if not _v.playing: _lire(id)
	elif _file.size() < 4: _file.append(id)
## Cri d'ambiance : seulement si personne ne parle.
func crier(id: String) -> void: if not _v.playing and _file.is_empty(): _lire(id)
func _lire(id: String) -> void:
	if not T.has(id): return
	_v.stream = flux("voix/" + id); _v.play(); parle_id = id; replique.emit(T[id][0], T[id][1], _v.stream.get_length(), id)
func _suite() -> void:
	parle_id = ""
	if _file.is_empty(): silence.emit()
	else: _lire(_file.pop_front())
func taire() -> void: _file.clear(); _v.stop(); parle_id = ""; silence.emit()
func duree(id: String) -> float: return flux("voix/" + id).get_length()
