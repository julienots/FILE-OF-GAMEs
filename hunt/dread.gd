extends Node
## Ambiance d'horreur de la chasse (Claude Inter, demande de Julien du 2026-12-06 : « encore plus effrayant,
## ambiance horreur vraiment »). Ce nœud ne touche à aucun système existant : il assombrit les nuits par
## atmosphere.dread, pose un grondement sourd, fait entendre le cœur des proies quand la créature s'approche,
## lâche des bruits lointains (coups à une porte, sanglots, glas, souffle), fait vaciller les lumières du
## manoir et assombrit les bords de l'écran (vignette, grain, rougeur qui bat avec le cœur).

const SON = preload("res://kit/son/banque.gd")
const Trace = preload("res://common/trace.gd")
const RATE := 12000
const PAD_FRAMES := 64  # silence de fin de tampon, voir CRASH-001
const SOUNDS := {"drone": 6.0, "heart": 0.9, "sting": 1.6, "knock": 1.3, "sob": 2.6, "bell": 4.0, "breath": 2.2, "rattle": 1.5,
	"stomp": 1.3, "roar": 3.2, "shot": 1.8, "owl": 1.7, "wind": 5.0, "crow": 1.5, "dog": 1.3}
## Distance à laquelle on entend battre le cœur d'un habitant vivant.
const HEART_RANGE := 7.0

var hunt: Node            # hunt/hunt.gd (player, village, air, manor)
var bank := {}
var bed := AudioStreamPlayer.new()
var heart := AudioStreamPlayer.new()
var far := AudioStreamPlayer3D.new()
var veil := ColorRect.new()
var veil_mat := ShaderMaterial.new()
var pulse := 0.0           # 0..1, battement en cours (rougeur de la vignette)
var splat := 0.0           # 0..1, giclée de sang sur l'écran à la mise à mort
var prey := 0.0            # 0..1, proximité de la proie la plus proche
var _beat := 0.0
var _next_sting := 22.0
## Râle de la créature (cliquetis de gorge et grondement), qui part d'elle quand une proie est proche.
var voice := AudioStreamPlayer3D.new()
var _next_rattle := 6.0
## Vie de la forêt et sons du monde (Claude Inter) : quatre lecteurs 3D à tour de rôle.
var pool: Array[AudioStreamPlayer3D] = []
var _pool_i := 0
var _next_life := 8.0
var _flicker := 0.0
var _next_flicker := 30.0
var _rng := RandomNumberGenerator.new()
var _synth := Thread.new()

const VEIL_CODE := """shader_type canvas_item;
uniform float dark = 0.5;
uniform float pulse = 0.0;
uniform float t = 0.0;
uniform float splat = 0.0;
float grain(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 q = UV - 0.5;
	float r = dot(q, q) * 2.2;
	float edge = smoothstep(0.18, 1.0, r);
	float a = edge * (0.24 + 0.34 * dark) + pulse * edge * 0.35;
	vec3 col = mix(vec3(0.0), vec3(0.35, 0.0, 0.02), pulse * 0.8 + dark * 0.15);
	float n = grain(floor(FRAGCOORD.xy * 0.5) + floor(t * 24.0)) - 0.5;
	// Giclée : taches rondes aux bords, qui coulent vers le bas en s'effaçant.
	float blot = 0.0;
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		vec2 c = vec2(fract(sin(fi * 7.31) * 91.7), fract(sin(fi * 3.17) * 47.3));
		c = mix(vec2(0.08), vec2(0.92), c);
		c.y += (1.0 - splat) * 0.12;
		vec2 dq = (UV - c) * vec2(1.78, 1.0);
		float rr = 0.05 + 0.07 * fract(fi * 0.618);
		blot = max(blot, 1.0 - smoothstep(rr * 0.7, rr, length(dq + vec2(0.0, max(dq.y, 0.0) * -0.6))));
	}
	blot *= smoothstep(0.15, 0.6, r * 2.0 + 0.2) * splat;
	col = mix(col, vec3(0.32, 0.0, 0.02), blot);
	COLOR = vec4(col + n * 0.05, clamp(max(a + n * 0.03 * dark, blot * 0.85), 0.0, 0.92));
}"""

func _ready() -> void:
	_rng.seed = 6661
	for p in [bed, heart]:
		add_child(p)
	bed.volume_db = -60.0
	heart.volume_db = -60.0
	far.unit_size = 10.0
	far.max_distance = 80.0
	far.max_db = 0.0
	add_child(far)
	for i in 7:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 12.0
		a.max_distance = 110.0
		add_child(a)
		pool.append(a)
	voice.unit_size = 6.0
	voice.max_distance = 40.0
	add_child(voice)
	var layer := CanvasLayer.new()
	layer.layer = -1  # sous l'interface, au-dessus de la scène
	add_child(layer)
	var sh := Shader.new()
	sh.code = VEIL_CODE
	veil_mat.shader = sh
	veil.material = veil_mat
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)
	_synth.start(_synthesize)

func _exit_tree() -> void:
	if _synth.is_started():
		_synth.wait_to_finish()

func night() -> float:
	return float(hunt.air.night) if hunt and hunt.air else 0.0

func _process(dt: float) -> void:
	if hunt == null or hunt.player == null:
		return
	if bank.is_empty() and _synth.is_started() and not _synth.is_alive():
		bank = _synth.wait_to_finish()
		bed.stream = SON.pick("drone") if SON.pick("drone") else bank["drone"]
		bed.play()
		heart.stream = SON.pick("heart") if SON.pick("heart") else bank["heart"]
		Trace.once("son : ambiance d'horreur")
	var n := night()
	hunt.air.dread = 1.0
	var player: Node3D = hunt.player
	var village = hunt.village
	# La proie la plus proche : son cœur s'entend d'autant plus fort qu'elle est près.
	var best := INF
	for r in village.residents:
		if r["state"] == "dead":
			continue
		var d: float = (r["pos"] as Vector3).distance_to(player.global_position)
		if d < best and absf(r["pos"].y - player.global_position.y) < 2.5:
			best = d
	var near := clampf(1.0 - best / HEART_RANGE, 0.0, 1.0) if player.monster else 0.0
	prey = move_toward(prey, near, dt * 1.5)
	var watched: float = village.watched()
	var below: bool = hunt.manor != null and hunt.manor.level in ["cave", "grenier"]
	# Grondement : plus présent la nuit, dans la cave et au grenier.
	var drone := 0.04 + 0.16 * n + (0.22 if below else 0.0) + 0.1 * watched
	bed.volume_db = lerpf(bed.volume_db, linear_to_db(maxf(0.0001, drone)), 0.05)
	# Cœur : la proie près de soi, ou le sien quand on est observé.
	var beat_level := maxf(prey, watched)
	_beat -= dt
	if beat_level > 0.05 and _beat <= 0.0 and not bank.is_empty():
		_beat = lerpf(1.15, 0.42, beat_level)
		heart.volume_db = linear_to_db(0.15 + 0.75 * beat_level)
		heart.pitch_scale = 0.9 + 0.25 * beat_level
		heart.play()
		pulse = 0.6 + 0.4 * beat_level
	pulse = move_toward(pulse, 0.0, dt * 1.8)
	splat = move_toward(splat, 0.0, dt * 0.35)
	veil_mat.set_shader_parameter("splat", splat)
	veil_mat.set_shader_parameter("dark", 0.25 + 0.6 * n + (0.25 if below else 0.0))
	veil_mat.set_shader_parameter("pulse", pulse * beat_level)
	veil_mat.set_shader_parameter("t", Time.get_ticks_msec() * 0.001)
	# Bruits lointains, seulement quand il fait sombre.
	_next_sting -= dt * (0.3 + n)
	if _next_sting <= 0.0 and not bank.is_empty():
		_next_sting = _rng.randf_range(20.0, 45.0)
		var kind: String = ["knock", "sob", "bell", "breath", "whisper", "branch", "branch", "sob"][_rng.randi() % 8]
		var away := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(9.0, 22.0)
		if kind == "bell":
			away = Vector3(0, 12, -45) - player.global_position  # le clocher de Sainte-Cendre
		elif kind == "breath":
			away = away.normalized() * 1.6  # juste derrière soi
		play_far(kind, player.global_position + away)
	# La créature râle : plus souvent quand une proie est tout près.
	_next_rattle -= dt * (0.4 + 1.6 * prey)
	if player.monster and _next_rattle <= 0.0 and not bank.is_empty():
		_next_rattle = _rng.randf_range(7.0, 14.0)
		rattle()
	# La forêt vit : hibou, vent, corbeaux, chiens du bourg quand la créature rôde près des maisons.
	_next_life -= dt
	if _next_life <= 0.0 and not bank.is_empty():
		_next_life = _rng.randf_range(8.0, 18.0)
		var kinds: Array = ["branch", "crow", "crow"] if n < 0.5 else ["owl", "owl", "branch", "wolf", "frog"]
		if n >= 0.5 and player.monster and village.inside(player.global_position) < 0 and player.global_position.length() < 50.0:
			kinds.append("dog")
			kinds.append("dog")
		var kind: String = kinds[_rng.randi() % kinds.size()]
		var away := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(14.0, 40.0)
		if kind == "wolf":
			away = away.normalized() * 70.0
		if kind == "dog":
			away = (Vector3(_rng.randf_range(-30, 30), 0, _rng.randf_range(-30, 30)) - player.global_position)
		play_at(kind, player.global_position + away + Vector3.UP * (6.0 if kind in ["owl", "crow"] else 1.0), -2.0)
	# Les lumières du manoir vacillent parfois la nuit.
	_next_flicker -= dt * n
	if _next_flicker <= 0.0:
		_next_flicker = _rng.randf_range(18.0, 40.0)
		_flicker = 0.9
	if hunt.manor:
		_flicker = maxf(0.0, _flicker - dt)
		hunt.manor.dim = 0.12 if _flicker > 0.0 and fmod(_flicker, 0.22) < 0.12 else 1.0

func play_far(kind: String, pos: Vector3) -> void:
	var clip := SON.pick(kind)
	if clip == null and not bank.has(kind):
		return
	far.global_position = pos
	far.stream = clip if clip else bank[kind]
	far.pitch_scale = _rng.randf_range(0.92, 1.05)
	far.volume_db = (-4.0 if kind in ["breath", "sting"] else -1.0) + SON.gain(kind)
	Trace.once("son : " + kind)
	far.play()

func play_at(kind: String, pos: Vector3, db := 0.0) -> void:
	var clip := SON.pick(kind)
	if (clip == null and not bank.has(kind)) or pool.is_empty():
		return
	var a: AudioStreamPlayer3D = pool[_pool_i]
	_pool_i = (_pool_i + 1) % pool.size()
	a.global_position = pos
	a.stream = clip if clip else bank[kind]
	a.pitch_scale = _rng.randf_range(0.9, 1.06)
	a.volume_db = db + SON.gain(kind)
	Trace.once("son : " + kind)
	a.play()

func rattle() -> void:
	if not bank.has("rattle"):
		return
	voice.global_position = hunt.player.global_position + Vector3.UP * 1.3
	var clip := SON.pick("rale%d" % hunt.player.model.species)
	voice.stream = clip if clip else bank["rattle"]
	voice.pitch_scale = _rng.randf_range(0.93, 1.05) if clip else _rng.randf_range(0.8, 1.0)
	voice.volume_db = -3.0
	Trace.once("son : rattle")
	voice.play()

func snarl() -> void:
	## Cri d'attaque propre à chaque créature.
	var clip := SON.pick("attaque%d" % hunt.player.model.species)
	if clip == null:
		return
	voice.global_position = hunt.player.global_position + Vector3.UP * 1.3
	voice.stream = clip
	voice.pitch_scale = _rng.randf_range(0.92, 1.06)
	voice.volume_db = 0.0
	Trace.once("son : attaque")
	voice.play()

func sting() -> void:
	## Coup d'archet dissonant au moment d'une mise à mort.
	play_far("sting", hunt.player.global_position + Vector3.UP * 1.5)
	pulse = 1.0

# La synthèse tourne une fois hors du fil de rendu et ne touche à aucun nœud.
static func _synthesize() -> Dictionary:
	var out := {}
	var noise := RandomNumberGenerator.new()
	noise.seed = 4013
	for k in SOUNDS:
		var span: float = SOUNDS[k]
		var samples := int(RATE * span)
		var buf := PackedByteArray()
		buf.resize((samples + PAD_FRAMES) * 2)
		var raw := PackedFloat32Array()
		raw.resize(samples)
		var slow := 0.0
		var band := 0.0
		for i in samples:
			var t := float(i) / RATE
			var u := t / span
			var w := TAU * t
			var nz := noise.randf_range(-1, 1)
			slow += (nz - slow) * 0.02
			band += (nz - band) * 0.25
			var y := 0.0
			match k:
				"drone":
					# Deux graves qui se frottent (battement lent) et un souffle de cave ; boucle sans couture.
					y = 0.26 * sin(w * 41.0) + 0.2 * sin(w * 43.5 + sin(TAU * u) * 0.8) + 0.12 * sin(w * 61.5) * (0.5 + 0.5 * sin(TAU * u * 2.0)) + slow * 1.6
				"heart":
					var a := exp(-pow((t - 0.06) / 0.035, 2.0)) + 0.75 * exp(-pow((t - 0.31) / 0.04, 2.0))
					y = a * (0.7 * sin(w * 48.0) + 0.35 * sin(w * 31.0))
				"sting":
					y = (0.18 * sin(w * 587.0) + 0.16 * sin(w * 622.0) + 0.14 * sin(w * 880.0 + 3.0 * sin(w * 6.0)) + 0.1 * band) * exp(-1.6 * t) * minf(1.0, t * 40.0)
				"knock":
					for c in 3:
						var tc: float = t - 0.12 - c * 0.33
						if tc > 0.0:
							y += (0.55 * sin(w * 95.0) + 0.4 * band) * exp(-38.0 * tc)
				"sob":
					var breath := pow(maxf(0.0, sin(TAU * u * 3.0)), 3.0)
					y = (0.16 * sin(w * (520.0 - 90.0 * fmod(u * 3.0, 1.0)) + 2.0 * sin(w * 7.0)) + 0.12 * (band - slow)) * breath
				"bell":
					y = (0.3 * sin(w * 110.0) + 0.18 * sin(w * 264.0) + 0.12 * sin(w * 330.5) + 0.07 * sin(w * 557.0)) * exp(-0.9 * t)
				"rattle":
					# Cliquetis de gorge irréguliers sur un grondement qui monte puis s'étrangle.
					var click := 0.0
					var ct := fmod(t * (9.0 + 5.0 * sin(t * 3.1)), 1.0)
					click = band * exp(-60.0 * ct) * 1.4
					var growl := (0.25 * sin(w * 58.0 + 2.5 * sin(w * 3.7)) + 0.4 * slow * 6.0) * sin(PI * u)
					y = click * (1.0 - u * 0.4) + growl * 0.55
				"stomp":
					y = (0.85 * sin(w * 36.0 * (1.0 - 0.3 * u)) + slow * 7.0) * exp(-4.5 * t) + band * exp(-28.0 * t) * 0.55
				"roar":
					var env := pow(sin(PI * u), 0.7)
					var g := 0.4 * sin(w * 70.0 + 4.0 * sin(w * 31.0)) + 0.28 * sin(w * 104.0 + 2.0 * sin(w * 7.0)) + 0.5 * band + slow * 2.0
					y = tanh(g * 2.6) * 0.62 * env
				"shot":
					y = band * exp(-55.0 * t) * 1.3 + 0.7 * sin(w * 52.0) * exp(-7.0 * t) + slow * 3.0 * exp(-3.0 * t)
				"owl":
					var hoot := 0.0
					for c in [[0.1, 0.35], [0.75, 0.2], [1.05, 0.38]]:
						var tc: float = t - c[0]
						if tc > 0.0 and tc < c[1]:
							hoot += sin(PI * tc / c[1])
					y = 0.32 * sin(w * (370.0 - 25.0 * u)) * hoot + 0.03 * band * hoot
				"wind":
					y = (slow * 3.2 + band * 0.18) * pow(sin(PI * u), 2.0) * (0.6 + 0.4 * sin(TAU * u * 3.0))
				"crow":
					var caw := 0.0
					for c in [0.05, 0.48, 0.9]:
						var tc: float = t - c
						if tc > 0.0 and tc < 0.28:
							caw += sin(PI * tc / 0.28)
					var saw := fmod(t * (430.0 - 120.0 * fmod(t * 3.4, 1.0)), 1.0) * 2.0 - 1.0
					y = (0.22 * saw + 0.25 * band) * caw
				"dog":
					var bark := 0.0
					for c in [0.05, 0.42]:
						var tc: float = t - c
						if tc > 0.0 and tc < 0.2:
							bark += exp(-14.0 * tc) * minf(1.0, tc * 200.0)
					y = (0.35 * sin(w * (520.0 - 600.0 * fmod(t, 0.37))) + 0.4 * band) * bark
				"breath":
					var env := pow(sin(PI * fmod(u * 2.0, 1.0)), 2.0)
					y = (band - slow) * 0.9 * env + 0.05 * sin(w * 70.0) * env
			raw[i] = y
		# Réverbération de forêt (filtres en peigne) sur tout sauf le grondement en boucle : les sons
		# portent et traînent entre les troncs. L'écho du coup de fusil revient des collines.
		if k != "drone":
			var wet := raw.duplicate()
			for dl in [443, 557, 661, 797]:
				var g := 0.5
				var comb := PackedFloat32Array()
				comb.resize(samples)
				for i in samples:
					comb[i] = raw[i] + (comb[i - dl] * g if i >= dl else 0.0)
				for i in samples:
					wet[i] += comb[i] * 0.16
			if k == "shot" or k == "roar":
				var far := int(RATE * 0.38)
				for i in range(far, samples):
					wet[i] += wet[i - far] * 0.35
			raw = wet
		for i in samples:
			var t := float(i) / RATE
			var y := raw[i]
			y *= minf(1.0, t * 120.0) * minf(1.0, (span - t) * (6.0 if k == "drone" else 30.0)) if k != "drone" else 1.0
			buf.encode_s16(i * 2, int(clampf(y, -0.9, 0.9) * 32767))
		var s := AudioStreamWAV.new()
		s.mix_rate = RATE
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.data = buf
		if k == "drone":
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = samples - 1
		out[k] = s
	return out
