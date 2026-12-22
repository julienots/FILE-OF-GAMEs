extends SceneTree
## Banque sonore : chaque nom a ses fichiers, durée et boucle correctes, sol bien reconnu.
const SON = preload("res://kit/son/banque.gd")
var failures := 0
var checks := 0
func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("sound: " + msg)
func _initialize() -> void:
	var kinds: Array = SON.NAMES.keys()
	for k in 8:
		kinds += ["rale%d" % k, "attaque%d" % k]
	for k in kinds:
		for f in SON.files(k):
			check(ResourceLoader.exists(f), "missing " + f)
		var s := SON.pick(k)
		check(s is AudioStreamOggVorbis and s.get_length() > 0.12, "plays: " + k)
		check(s != null and s.loop == (k in SON.LOOPS), "loop flag: " + k)
	var a := SON.pick("step")
	for i in 20:
		var b := SON.pick("step")
		check(b != a, "never the same footstep twice in a row")
		a = b
	check(SON.pick("inconnu") == null, "unknown sounds fall back to synthesis")
	print("sound checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
