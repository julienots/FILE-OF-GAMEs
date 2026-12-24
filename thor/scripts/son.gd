extends Node
## Tous les sons : réserve de lecteurs, variantes, boucles suivies, musique et ambiance en fondu, voix.
var info := {}; var durees := {}; var _c := {}; var _3d: Array[AudioStreamPlayer3D] = []; var _2d: Array[AudioStreamPlayer] = []; var _b := {}; var _n := 0; var _n2 := 0; var _mu: Array[AudioStreamPlayer] = []; var _am: Array[AudioStreamPlayer] = []; var _mn := ""; var _an := ""; var _mi := 0; var _ai := 0; var _vo: AudioStreamPlayer; var _dv := {}; var etouffe := 0.0; var _et := 0.0; var _duck := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["Effets", "Musique", "Ambiance", "Voix", "Menus"]: AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, "Master")
	var r := AudioEffectReverb.new(); r.room_size = 0.72; r.damping = 0.55; r.wet = 0.13; r.dry = 1.0; r.hipass = 0.25; AudioServer.add_bus_effect(AudioServer.get_bus_index("Effets"), r); var f := AudioEffectLowPassFilter.new(); f.cutoff_hz = 20000; AudioServer.add_bus_effect(AudioServer.get_bus_index("Effets"), f); var li := AudioEffectHardLimiter.new(); li.ceiling_db = -0.8; AudioServer.add_bus_effect(0, li)
	for f_ in [["res://data/sons.json", "info"], ["res://data/voix.json", "durees"]]: if FileAccess.file_exists(f_[0]): set(f_[1], JSON.parse_string(FileAccess.get_file_as_string(f_[0])))
	for k in 26: var p := AudioStreamPlayer3D.new(); p.bus = "Effets"; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.attenuation_filter_cutoff_hz = 9000; p.attenuation_filter_db = -14; add_child(p); _3d.append(p)
	for k in 10: var p := AudioStreamPlayer.new(); p.bus = "Effets"; add_child(p); _2d.append(p)
	for k in 2:
		var p := AudioStreamPlayer.new(); p.bus = "Musique"; p.volume_db = -60; add_child(p); _mu.append(p); var q := AudioStreamPlayer.new(); q.bus = "Ambiance"; q.volume_db = -60; add_child(q); _am.append(q)
	_vo = AudioStreamPlayer.new(); _vo.bus = "Voix"; add_child(_vo); Etat.change.connect(volumes); volumes()
func volumes() -> void:
	var r := Etat.r; for q in [["Master", r.vol_g], ["Effets", r.vol_s], ["Ambiance", r.vol_s], ["Musique", r.vol_m], ["Voix", r.vol_v], ["Menus", r.vol_s]]: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(q[0]), linear_to_db(maxf(0.0001, q[1])))
func _flux(n: String, bo := false) -> AudioStream:
	if _c.has(n): return _c[n]
	var f := "res://audio/%s.ogg" % n; var s: AudioStream = load(f) if ResourceLoader.exists(f) else null
	if s is AudioStreamOggVorbis: s.loop = bo or bool(info.get(n, {}).get("boucle", false))
	_c[n] = s; return s
func _var(n: String) -> AudioStream:
	var k := int(info.get(n, {}).get("n", 1)); if k <= 1: var s := _flux(n); return s if s else _flux(n + "_1")
	var x := randi() % k; if _dv.get(n, -1) == x: x = (x + 1) % k
	_dv[n] = x; return _flux("%s_%d" % [n, x + 1])
func jouer(n: String, p = null, db := 0.0, ton := 1.0, var_ton := 0.06) -> void:
	var s := _var(n); if s == null: return
	var i: Dictionary = info.get(n, {}); var v := db + float(i.get("db", 0.0)); var t := ton * randf_range(1.0 - var_ton, 1.0 + var_ton); var po := float(i.get("portee", 60.0))
	if p == null or po <= 0.0: var a := _2d[_n2 % _2d.size()]; _n2 += 1; a.stream = s; a.volume_db = v; a.pitch_scale = t; a.bus = "Menus" if n.begins_with("ui_") else "Effets"; a.play(); return
	var a: AudioStreamPlayer3D = null; for k in _3d.size(): if not _3d[(k + _n) % _3d.size()].playing: a = _3d[(k + _n) % _3d.size()]; break
	if a == null: a = _3d[_n % _3d.size()]
	_n += 1; a.global_position = p; a.stream = s; a.volume_db = v; a.pitch_scale = t; a.unit_size = clampf(po * 0.09, 3.0, 30.0); a.max_distance = po * 1.6; a.play()
## Tonnerre qui arrive après la lumière.
func tonnerre(p: Vector3, f := 1.0) -> void:
	var c := get_viewport().get_camera_3d(); if c == null: return
	var d := c.global_position.distance_to(p); await get_tree().create_timer(d / 420.0, false).timeout; jouer("tonnerre_proche" if d < 220.0 else "tonnerre_loin", null, linear_to_db(clampf(f * 260.0 / maxf(d, 90.0), 0.12, 1.3)))
func boucle(id: String, n: String, sur: Node3D = null, db := 0.0, ton := 1.0) -> void:
	if _b.has(id): var o: Dictionary = _b[id]; o.db = db + float(info.get(n, {}).get("db", 0.0)); o.p.pitch_scale = ton; o.fin = false; return
	var s := _flux(n, true); if s == null: return
	var p: Node; var v := db + float(info.get(n, {}).get("db", 0.0)); if sur: var q := AudioStreamPlayer3D.new(); q.unit_size = clampf(float(info.get(n, {}).get("portee", 60)) * 0.09, 3.0, 30.0); q.max_distance = float(info.get(n, {}).get("portee", 60)) * 1.6; sur.add_child(q); p = q
	else: p = AudioStreamPlayer.new(); add_child(p)
	p.stream = s; p.bus = "Effets"; p.volume_db = -50.0; p.pitch_scale = ton; p.play(); _b[id] = {"p": p, "db": v, "fin": false}
func arreter(id: String) -> void: if _b.has(id): _b[id].fin = true
func musique(n: String) -> void:
	if n == _mn: return
	_mn = n; _mi = 1 - _mi; var p := _mu[_mi]; p.stream = _flux(n, not n in ["mus_mort", "mus_fin"]) if n != "" else null; if p.stream: p.volume_db = -40.0; p.play()
func ambiance(n: String) -> void:
	if n == _an: return
	_an = n; _ai = 1 - _ai; var p := _am[_ai]; p.stream = _flux(n, true) if n != "" else null; if p.stream: p.volume_db = -40.0; p.play()
func voix(id: String) -> float:
	var f := "res://audio/voix/%s.ogg" % id; var t: String = Etat_textes().get(id, {}).get("texte", ""); var d := maxf(1.6, t.length() * 0.062)
	if ResourceLoader.exists(f): _vo.stream = load(f); _vo.play(); d = float(durees.get(id, d)); _duck = d + 0.4
	return d
func taire() -> void: _vo.stop(); _duck = 0.0
var _tx := {}
func Etat_textes() -> Dictionary:
	if _tx.is_empty(): _tx = JSON.parse_string(FileAccess.get_file_as_string("res://data/textes.json"))
	return _tx
func silence(v: float) -> void: etouffe = v # 0 rien, 1 silence total
func _process(dt: float) -> void:
	dt = dt / maxf(Engine.time_scale, 0.05); _duck -= dt; _et = lerpf(_et, etouffe, 1.0 - exp(-dt * 5.0)); var e := linear_to_db(maxf(0.0001, 1.0 - _et)); var du := -7.0 if _duck > 0.0 else 0.0
	for k in 2:
		_mu[k].volume_db = move_toward(_mu[k].volume_db, (minf(0.0, e) + du) if k == _mi and _mn != "" else -60.0, dt * (22.0 if k == _mi else 14.0)); if _mu[k].volume_db < -58.0 and k != _mi: _mu[k].stop()
		_am[k].volume_db = move_toward(_am[k].volume_db, (minf(0.0, e) - 3.0) if k == _ai and _an != "" else -60.0, dt * (22.0 if k == _ai else 14.0)); if _am[k].volume_db < -58.0 and k != _ai: _am[k].stop()
	for id in _b.keys():
		var o: Dictionary = _b[id]; if not is_instance_valid(o.p): _b.erase(id); continue
		o.p.volume_db = move_toward(o.p.volume_db, -60.0 if o.fin else o.db + minf(0.0, e), dt * (90.0 if not o.fin else 60.0)); if o.fin and o.p.volume_db < -56.0: o.p.queue_free(); _b.erase(id)
	var f: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Effets"), 1); var ec := Engine.time_scale; f.cutoff_hz = lerpf(f.cutoff_hz, 20000.0 if ec > 0.7 else 1100.0, 1.0 - exp(-dt * 6.0))
func tout_arreter() -> void:
	for id in _b: if is_instance_valid(_b[id].p): _b[id].p.queue_free()
	_b.clear(); musique(""); ambiance(""); taire(); etouffe = 0.0; for p in _3d: p.stop()
