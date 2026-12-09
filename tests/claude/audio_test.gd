extends SceneTree
## CRASH-001 (Claude) : les sons synthétisés ne doivent jamais faire lire Godot hors du tampon.
## Godot 4.5 lit l'image d'indice loop_end incluse (sons en boucle) et l'image len - 1 (sons simples).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/audio_test.gd
const Atmosphere = preload("res://atmosphere.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("audio: " + msg)

func _initialize() -> void:
	var bank: Dictionary = Atmosphere._synthesize()
	# REQ-010 (Claude Inter) : la chasse libre ajoute « scream » et « strike » ; au moins les 14 sons d'origine.
	check(bank.size() >= 14, "at least 14 sounds synthesized (%d)" % bank.size())
	var loops := 0
	for k in bank:
		var s: AudioStreamWAV = bank[k]
		var frames := s.data.size() / 2
		check(s.format == AudioStreamWAV.FORMAT_16_BITS and not s.stereo, "%s: 16-bit mono" % k)
		if s.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			loops += 1
			check(s.loop_end <= frames - 1 - Atmosphere.PAD_FRAMES, "%s: loop end %d inside the sound (%d frames)" % [k, s.loop_end, frames])
			check(s.loop_end > s.loop_begin + 1000, "%s: loop keeps its length" % k)
		var tail := s.data.slice(s.data.size() - Atmosphere.PAD_FRAMES * 2)
		var silent := true
		for b in tail:
			if b != 0:
				silent = false
		check(silent, "%s: ends with %d frames of silence" % [k, Atmosphere.PAD_FRAMES])
	check(loops == 3, "wind, rain and strings loop (%d)" % loops)
	print("audio checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
