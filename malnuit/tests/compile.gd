extends Node
func _ready():
	var e := 0
	for d in ["scripts", "tests"]:
		for f in DirAccess.get_files_at("res://" + d):
			if f.ends_with(".gd"):
				var s = load("res://%s/%s" % [d, f])
				if s == null or not s.can_instantiate(): e += 1; print("ECHEC ", f)
	print("COMPILE ", "OK" if e == 0 else "KO")
	get_tree().quit()
