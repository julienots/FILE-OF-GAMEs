extends Node
## Sons du quartier, synthétisés à l'installation (aucun fichier audio externe).
## Bus séparés : Ambiance, Effets, Voix (volumes réglables). Chaque son requis par une énigme
## a son équivalent écrit (sous-titre), géré par le jeu : on peut jouer sans le son.
## Leçon de CRASH-001 (dépôt) : 64 images de silence après les données ; la boucle s'arrête avant.

const RATE := 22050
const PAD := 64
var streams := {}
var _pool: Array = []
var _amb: AudioStreamPlayer
var _amb2: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 2026
	for bus in ["Ambiance", "Effets", "Voix"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effets"
		add_child(p)
		_pool.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambiance"
	add_child(_amb)
	_amb2 = AudioStreamPlayer.new()
	_amb2.bus = "Ambiance"
	add_child(_amb2)

static func set_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(i, linear <= 0.001)

## Génère tous les sons, par étapes (pour la barre de chargement). Renvoie le nombre d'étapes.
func build_steps() -> Array:
	return [_steps, _b1, _b2, _b3, _b4, _b5, _b6, _b7]

func _b1() -> void:
	streams["motor"] = _wav(_motor(), true)
	streams["relay"] = _wav(_relay(), false)

func _b2() -> void:
	streams["dog"] = _wav(_dog(), false)
	streams["shutter"] = _wav(_shutter(), false)

func _b3() -> void:
	streams["chairs"] = _wav(_chairs(), false)
	streams["bird"] = _wav(_bird(), false)

func _b4() -> void:
	streams["beep"] = _wav(_beep(880.0, 0.09, 2), false)
	streams["reply"] = _wav(_beep(660.0, 0.12, 1), false)
	streams["click"] = _wav(_beep(1400.0, 0.025, 1), false)

func _b5() -> void:
	streams["ding"] = _wav(_ding(), false)
	streams["door"] = _wav(_door(), false)
	streams["car"] = _wav(_car(), true)

func _b6() -> void:
	streams["amb_quartier"] = _wav(_amb_quartier(), true)

func _b7() -> void:
	streams["amb_plafond"] = _wav(_amb_plafond(), true)
	streams["laugh"] = _wav(_laugh(), false)

func _wav(data: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var n := data.size()
	var bytes := PackedByteArray()
	bytes.resize((n + PAD) * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n - 1
	return w

func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b

func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)

# ---- pas sur différentes surfaces
func _steps() -> void:
	var kinds := {"asphalte": [0.35, 900.0, 0.08], "herbe": [0.25, 2400.0, 0.12], "pierre": [0.4, 1400.0, 0.07],
		"carrelage": [0.45, 2600.0, 0.05], "metal": [0.4, 600.0, 0.16], "bois": [0.42, 400.0, 0.09], "plastique": [0.3, 1800.0, 0.05]}
	for k in kinds:
		var v: Array = kinds[k]
		var b := _buf(0.22)
		var lp := 0.0
		var cutoff: float = v[1]
		var a := 1.0 - exp(-TAU * cutoff / RATE)
		for i in b.size():
			var t := float(i) / RATE
			var env := exp(-t / float(v[2])) * float(v[0])
			lp += (_noise() - lp) * a
			var s := lp
			if k == "metal":
				s += sin(TAU * 520.0 * t) * 0.35 * exp(-t / 0.12)
			if k == "bois":
				s += sin(TAU * 140.0 * t) * 0.5 * exp(-t / 0.05)
			b[i] = s * env
		streams["step_" + k] = _wav(b, false)

func _motor() -> PackedFloat32Array:
	var b := _buf(0.8)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 118.0 * t) * 0.25 + sin(TAU * 236.0 * t + sin(TAU * 7.0 * t)) * 0.12 + _noise() * 0.04) * 0.6
	return b

func _relay() -> PackedFloat32Array:
	var b := _buf(0.35)
	for i in b.size():
		var t := float(i) / RATE
		var c := exp(-t / 0.004) + 0.6 * exp(-maxf(t - 0.06, 0.0) / 0.003) * float(t > 0.06)
		b[i] = (_noise() * 0.8 + sin(TAU * 2300.0 * t) * 0.4) * c + sin(TAU * 50.0 * t) * 0.05 * exp(-t / 0.2)
	return b

func _dog() -> PackedFloat32Array:
	var b := _buf(0.9)
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		for k in 2:
			var t0 := k * 0.38
			if t >= t0 and t < t0 + 0.22:
				var u := t - t0
				var f := 420.0 - u * 600.0
				s += (sin(TAU * f * u) + 0.5 * sin(TAU * 2.0 * f * u) + _noise() * 0.3) * sin(PI * u / 0.22) * 0.5
		b[i] = s
	return b

func _shutter() -> PackedFloat32Array:
	var b := _buf(0.5)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.3
		b[i] = (lp * 1.4 + sin(TAU * 95.0 * t) * 0.8) * exp(-t / 0.06) + sin(TAU * 180.0 * t) * 0.2 * exp(-t / 0.15)
	return b

func _chairs() -> PackedFloat32Array:
	var b := _buf(1.2)
	for i in b.size():
		var t := float(i) / RATE
		var scrape := (sin(TAU * (300.0 + 40.0 * sin(TAU * 3.0 * t)) * t) * 0.3 + _noise() * 0.25) * sin(PI * t / 1.2)
		b[i] = scrape * 0.5
	return b

func _bird() -> PackedFloat32Array:
	var b := _buf(0.6)
	for i in b.size():
		var t := float(i) / RATE
		var f := 2600.0 + 900.0 * sin(TAU * 9.0 * t)
		b[i] = sin(TAU * f * t) * 0.35 * sin(PI * t / 0.6)
	return b

func _beep(f: float, d: float, count: int) -> PackedFloat32Array:
	var b := _buf(d * count * 1.8)
	for i in b.size():
		var t := float(i) / RATE
		var k := int(t / (d * 1.8))
		var u := t - k * d * 1.8
		b[i] = sin(TAU * f * t) * 0.35 if u < d else 0.0
	return b

func _ding() -> PackedFloat32Array:
	var b := _buf(1.4)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 988.0 * t) * exp(-t / 0.5) + sin(TAU * 784.0 * maxf(t - 0.35, 0.0)) * exp(-maxf(t - 0.35, 0.0) / 0.5) * float(t > 0.35)) * 0.3
	return b

func _door() -> PackedFloat32Array:
	var b := _buf(0.4)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * (220.0 - t * 200.0) * t) * 0.3 + _noise() * 0.15) * exp(-t / 0.1)
	return b

func _car() -> PackedFloat32Array:
	var b := _buf(1.0)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 42.0 * t) * 0.4 + sin(TAU * 84.0 * t) * 0.2 + _noise() * 0.08) * 0.5
	return b

func _amb_quartier() -> PackedFloat32Array:
	var b := _buf(6.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.02
		lp2 += (_noise() - lp2) * 0.12
		var murmur := lp2 * (0.5 + 0.5 * sin(TAU * 0.7 * t) * sin(TAU * 1.3 * t)) * 0.12
		var chirp := 0.0
		var ph := fmod(t, 2.0)
		if ph < 0.08 and int(t / 2.0) % 2 == 0:
			chirp = sin(TAU * 3400.0 * t) * 0.05 * sin(PI * ph / 0.08)
		# raccord de boucle : fondu des 2000 dernières images sur le début
		b[i] = lp * 0.6 + murmur + chirp
	_smooth_loop(b)
	return b

func _amb_plafond() -> PackedFloat32Array:
	var b := _buf(4.0)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.05
		b[i] = sin(TAU * 60.0 * t) * 0.18 + sin(TAU * 120.0 * t) * 0.08 + lp * 0.35
	_smooth_loop(b)
	return b

func _laugh() -> PackedFloat32Array:
	var b := _buf(1.6)
	for i in b.size():
		var t := float(i) / RATE
		var pulses := maxf(sin(TAU * 5.5 * t), 0.0)
		b[i] = (sin(TAU * (260.0 + 30.0 * sin(TAU * 2.0 * t)) * t) * 0.3 + _noise() * 0.2) * pulses * sin(PI * t / 1.6) * 0.6
	return b

func _smooth_loop(b: PackedFloat32Array) -> void:
	var n := mini(2000, b.size() / 4)
	for i in n:
		var a := float(i) / n
		b[b.size() - n + i] = b[b.size() - n + i] * (1.0 - a) + b[i] * a

# ---- lecture
func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = streams[name]
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return

func play_at(name: String, pos: Vector3, vol_db := 0.0, bus := "Effets", parent: Node = null) -> AudioStreamPlayer3D:
	if not streams.has(name):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[name]
	p.volume_db = vol_db
	p.bus = bus
	p.unit_size = 6.0
	p.max_distance = 60.0
	(parent if parent else self).add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p

func loop_player(name: String, parent: Node3D, vol_db := -6.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = streams.get(name)
	p.volume_db = vol_db
	p.bus = "Effets"
	p.unit_size = 4.0
	p.max_distance = 30.0
	parent.add_child(p)
	return p

func ambience(name: String) -> void:
	if not streams.has(name):
		return
	if _amb.stream == streams[name] and _amb.playing:
		return
	_amb.stream = streams[name]
	_amb.volume_db = -8.0
	_amb.play()

func stop_ambience() -> void:
	_amb.stop()
