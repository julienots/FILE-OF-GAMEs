extends Node
## Sons : banque enregistrée (kit/son), bruitages et musique calculés (son/). Voix placées dans l'espace, nappes qui se fondent.
const Banque = preload("res://kit/son/banque.gd")
const MAISON := {"claque": 3, "verre": 3, "faience": 3, "bois_brise": 2, "choc_bois": 4, "metal": 3, "chute": 2, "grince_bois": 3, "tremble": 2, "souffle_flamme": 2,
	"apparition": 2, "chuchote": 4, "passe_mur": 3, "bouton": 1, "effroi": 1, "noeud": 1, "aube": 1, "crepuscule": 1, "allumette": 1, "coeur_noir": 1, "reve_entre": 1, "lueur": 3, "brule": 1, "titre": 1, "brisee": 1, "rituel": 0}
const VOIX := {"scream_m": ["cri_3", "cri_4", "mort_3"], "scream_f": ["cri_2", "cri_5", "cri_1", "mort_1"], "gasp_m": ["souffle_2"], "gasp_f": ["souffle_1"]}
const NAPPES := {"m_nuit": -9.0, "m_jour": -12.0, "m_reve": -7.0, "m_film": -5.0, "m_peur": -8.0, "m_fin": -6.0}
var _v3: Array[AudioStreamPlayer3D] = []
var _v2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _s := {}
var _dernier := {}
var _nappes := {}
var _buts := {}
var coupe := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Monde", "Musique"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	var r := AudioEffectReverb.new()
	r.room_size = 0.55; r.damping = 0.6; r.wet = 0.16; r.dry = 0.95
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Monde"), r)
	var li := AudioEffectHardLimiter.new(); li.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, li)
	AudioServer.set_bus_volume_db(0, -2.0)
	for k in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 5.0; p.max_distance = 45.0; p.max_db = 3.0; p.bus = "Monde"
		p.attenuation_filter_cutoff_hz = 6500
		add_child(p); _v3.append(p)
	for k in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Monde"
		add_child(p); _v2.append(p)
	volumes()
	Etat.change.connect(volumes)

func volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Musique"), linear_to_db(maxf(0.0001, Etat.reglages["musique"])))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Monde"), linear_to_db(maxf(0.0001, Etat.reglages["sons"])))

func _flux(k: String) -> AudioStream:
	if VOIX.has(k):
		var l: Array = VOIX[k]
		var f := "res://kit/son/%s.ogg" % l[randi() % l.size()]
		if not _s.has(f): _s[f] = load(f)
		return _s[f]
	if MAISON.has(k):
		var n: int = MAISON[k]
		var i := randi() % maxi(n, 1)
		if n > 1 and i == _dernier.get(k, -1): i = (i + 1) % n
		_dernier[k] = i
		var f := "res://son/%s_%d.ogg" % [k, i + 1] if n > 0 else "res://son/%s.ogg" % k
		if not _s.has(f): _s[f] = load(f) if ResourceLoader.exists(f) else null
		return _s[f]
	return Banque.pick(k)

func joue(k: String, pos = null, db := 0.0, ton := 1.0) -> void:
	if k == "porte": k = "creak"
	var f := _flux(k)
	if f == null: return
	var g := (Banque.gain(k) if not MAISON.has(k) and not VOIX.has(k) else 0.0) + db
	var h := ton * randf_range(0.94, 1.06)
	if pos == null:
		var p := _v2[_i2]
		_i2 = (_i2 + 1) % _v2.size()
		p.stream = f; p.volume_db = g; p.pitch_scale = h
		p.play()
	else:
		var p := _v3[_i3]
		for e in _v3.size():
			var c := _v3[(_i3 + e) % _v3.size()]
			if not c.playing: p = c; break
		_i3 = (_i3 + 1) % _v3.size()
		p.stream = f; p.volume_db = g; p.pitch_scale = h
		p.global_position = pos
		p.play()

## Nappes de fond : {nom: volume 0..1}. Ce qui n'est pas cité s'éteint.
func ambiance(b: Dictionary) -> void:
	_buts = b
	for k in b:
		if not _nappes.has(k):
			var p := AudioStreamPlayer.new()
			var s: AudioStream
			if NAPPES.has(k):
				var f := "res://son/%s.ogg" % k
				s = load(f) if ResourceLoader.exists(f) else null
				if s: s.loop = true
				p.bus = "Musique"
			else:
				s = Banque.pick(k)
				p.bus = "Monde"
			if s == null: continue
			p.stream = s
			p.volume_db = -60
			add_child(p)
			p.play()
			_nappes[k] = p

func _process(dt: float) -> void:
	for k in _nappes:
		var p: AudioStreamPlayer = _nappes[k]
		var but := float(_buts.get(k, 0.0))
		var lin := move_toward(db_to_linear(p.volume_db - NAPPES.get(k, -6.0)), but, dt * 0.45)
		p.volume_db = linear_to_db(maxf(lin, 0.0001)) + NAPPES.get(k, -6.0)
		if lin <= 0.001 and p.playing: p.stop()
		elif but > 0.0 and not p.playing: p.play()
