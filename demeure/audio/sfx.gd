extends Node
## Sons synthétisés au démarrage (aucun fichier audio) : toucher, carillon, goutte, graine.

var players: Array = []
var streams := {}
var enabled := true

func _ready() -> void:
	streams["tap"] = _make(0.07, func(t): return sin(TAU * 520.0 * t) * exp(-t * 70.0) * 0.5 + _noise(t) * exp(-t * 200.0) * 0.25)
	streams["press"] = _make(0.05, func(t): return sin(TAU * 380.0 * t) * exp(-t * 90.0) * 0.45)
	streams["chime"] = _make(0.9, func(t): return (sin(TAU * 880.0 * t) * 0.5 + sin(TAU * 1320.0 * t) * 0.25 + sin(TAU * 1760.0 * t) * 0.12) * exp(-t * 4.5) * 0.45)
	streams["drop"] = _make(0.35, func(t): return sin(TAU * (1200.0 - 900.0 * minf(t / 0.12, 1.0)) * t) * exp(-t * 12.0) * 0.5)
	streams["seed"] = _make(1.4, func(t): return (sin(TAU * 196.0 * t) + sin(TAU * 294.0 * t) * 0.6 + sin(TAU * 392.0 * t) * 0.3) * minf(t * 20.0, 1.0) * exp(-t * 2.2) * 0.3)
	streams["page"] = _make(0.18, func(t): return _noise(t) * sin(PI * t / 0.18) * 0.18)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

static var _seed := 12345
static func _noise(_t: float) -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed) / 0x3fffffff - 1.0

func _make(length: float, f: Callable) -> AudioStreamWAV:
	var rate := 22050
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(float(f.call(float(i) / rate)), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s

func play(name: String, pitch := 1.0) -> void:
	if not enabled or not streams.has(name):
		return
	for p in players:
		if not p.playing:
			p.stream = streams[name]
			p.pitch_scale = pitch
			p.play()
			return
