extends Node
## Keeps the frame rate smooth on phones: caps the 3D render resolution to a pixel budget,
## scales it dynamically from the measured FPS, and if that is not enough sheds expensive
## features (shadows, then glow/MSAA) and finally locks a steady 30 fps.

signal tier_changed(tier: int)

const TARGET_HEIGHT := [540.0, 720.0, 900.0] # 3D render height per quality level
const CHECK_EVERY := 2.0

var quality := 1
var scale_max := 1.0
var scale_min := 0.5
var scale := 1.0
var tier := 0 # 0 = full, 1 = no shadows, 2 = no glow/MSAA, 3 = 30 fps lock
var enabled := true
var _acc := 0.0
var _frames := 0
var _bad := 0
var _warmup := 4.0

func setup(q: int) -> void:
	quality = clampi(q, 0, 2)
	var h := float(mini(DisplayServer.window_get_size().x, DisplayServer.window_get_size().y))
	if h <= 0.0:
		h = 1080.0
	scale_max = clampf(TARGET_HEIGHT[quality] / h, 0.4, 1.0)
	scale_min = maxf(scale_max * 0.62, 0.38)
	scale = scale_max
	_apply_scale()
	# high refresh screens (90/120 Hz) would otherwise render twice as many frames and overheat
	Engine.max_fps = 60

func _apply_scale() -> void:
	get_viewport().scaling_3d_scale = scale

func reset_measure() -> void:
	_acc = 0.0
	_frames = 0
	_warmup = 2.0

func _process(delta: float) -> void:
	if not enabled or get_tree().paused:
		return
	if _warmup > 0.0:
		_warmup -= delta # skip loading hitches
		return
	_acc += delta
	_frames += 1
	if _acc < CHECK_EVERY:
		return
	var fps := float(_frames) / _acc
	_acc = 0.0
	_frames = 0
	var goal := 30.0 if tier >= 3 else 60.0
	if fps < goal * 0.86:
		if scale > scale_min + 0.001:
			scale = maxf(scale - 0.07, scale_min)
			_apply_scale()
		else:
			_bad += 1
			if _bad >= 2 and tier < 3:
				_bad = 0
				tier += 1
				tier_changed.emit(tier)
				if tier >= 3:
					Engine.max_fps = 30
					scale = scale_max # at 30 fps there is room for the full budget again
					_apply_scale()
	else:
		_bad = 0
		if fps > goal * 0.96 and scale < scale_max - 0.001:
			scale = minf(scale + 0.04, scale_max)
			_apply_scale()
