extends Node
## Ambient layers, engine, one-shots and adaptive music (day / night / storm, crossfaded).

var boat: Node3D
var weather: Node
var _layers := {}
var _music := {}
var _music_current := ""
var _sfx_pool: Array[AudioStreamPlayer] = []
var _engine: AudioStreamPlayer
var _gull_timer := 8.0
var _creak_timer := 5.0
var _bell_timer := 30.0
var _music_lock := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus("Music")
	_make_bus("SFX")
	for n in ["ocean_loop", "lapping_loop", "wind_loop", "storm_loop"]:
		_layers[n] = _loop_player(n, "SFX")
	_engine = _loop_player("engine_loop", "SFX")
	for n in ["music_day", "music_night", "music_storm", "music_finale"]:
		_music[n] = _loop_player(n, "Music", n != "music_finale")
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)
	apply_volumes()

func _make_bus(n: String) -> void:
	if AudioServer.get_bus_index(n) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func _stream(n: String) -> AudioStream:
	var path := "res://audio/%s.wav" % n
	if ResourceLoader.exists(path):
		return load(path)
	return null

func _loop_player(n: String, bus: String, loop := true) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s := _stream(n)
	if s is AudioStreamWAV and loop:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	p.stream = s
	p.bus = bus
	p.volume_db = -80.0
	add_child(p)
	if s:
		p.play()
	return p

func apply_volumes() -> void:
	var sv: float = Game.settings["sfx_volume"]
	var mv: float = Game.settings["music_volume"]
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sv, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(mv, 0.0001)))

func play(n: String, vol_db := 0.0, pitch := 1.0) -> void:
	var s := _stream(n)
	if not s:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return

func lock_music(n: String) -> void:
	_music_lock = n

func _fade(p: AudioStreamPlayer, target_linear: float, dt: float, speed := 0.6) -> void:
	if not p or not p.stream:
		return
	var cur := db_to_linear(p.volume_db)
	cur = move_toward(cur, target_linear, dt * speed)
	p.volume_db = linear_to_db(maxf(cur, 0.00001))
	if not p.playing and target_linear > 0.0:
		p.play()

func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	var storm: float = weather.get("storm") if weather else 0.0
	var night: float = weather.call("night_amount") if weather else 0.0
	var spd: float = boat.get("speed") if boat else 0.0
	var thr: float = absf(boat.get("throttle")) if boat else 0.0
	var paused := get_tree().paused
	var amb := 0.0 if paused else 1.0
	_fade(_layers["ocean_loop"], amb * (0.55 + storm * 0.3), dt)
	_fade(_layers["lapping_loop"], amb * clampf(0.5 - spd * 0.06, 0.12, 0.5), dt)
	_fade(_layers["wind_loop"], amb * (0.2 + clampf(spd / 10.0, 0.0, 1.0) * 0.35 + storm * 0.3), dt)
	_fade(_layers["storm_loop"], amb * smoothstep(0.35, 0.9, storm) * 0.9, dt)
	if _engine and _engine.stream:
		_fade(_engine, amb * (0.22 + thr * 0.45), dt, 1.5)
		_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.8 + thr * 0.75 + clampf(spd / 12.0, 0.0, 1.0) * 0.25, clampf(dt * 3.0, 0.0, 1.0))
	# music selection
	var want := "music_day"
	if night > 0.5:
		want = "music_night"
	if storm > 0.6:
		want = "music_storm"
	if _music_lock != "":
		want = _music_lock
	for k in _music:
		_fade(_music[k], (0.8 if k == want else 0.0) * (0.35 if paused else 1.0), dt, 0.12)
	if paused:
		return
	# sporadic one-shots
	_gull_timer -= dt
	if _gull_timer <= 0.0:
		_gull_timer = randf_range(9.0, 26.0)
		if night < 0.4 and storm < 0.5:
			play("gull%d" % (randi() % 3 + 1), randf_range(-14.0, -6.0), randf_range(0.9, 1.1))
	_creak_timer -= dt
	if _creak_timer <= 0.0:
		_creak_timer = randf_range(3.0, 9.0) * (1.0 - storm * 0.5)
		play("creak%d" % (randi() % 3 + 1), randf_range(-16.0, -8.0) + storm * 4.0, randf_range(0.9, 1.15))
	_bell_timer -= dt
	if _bell_timer <= 0.0:
		_bell_timer = randf_range(40.0, 90.0)
		play("bell", -20.0, randf_range(0.95, 1.05))
