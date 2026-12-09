extends SceneTree
## Le Registre (Claude) : épreuves différentielles contre SQLite.
## Rejoue registre/epreuves/cas.json (ou le fichier de REGISTRE_CASES, généré en CI avec une graine
## nouvelle par registre/oracle/generer.py) et compare chaque instruction à SQLite.
## XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/claude/registre_diff_test.gd
const E = preload("res://registre/epreuves.gd")

func _initialize() -> void:
	var paths := [E.CASES]
	var extra := OS.get_environment("REGISTRE_CASES")
	if extra != "":
		paths.append(extra)
	var failures := 0
	var checks := 0
	for path in paths:
		var data := E.load_cases(path)
		if data.is_empty():
			push_error("registre_diff: cas illisibles " + path)
			failures += 1
			continue
		var t0 := Time.get_ticks_msec()
		var total := 0
		var passed := 0
		var shown := 0
		for c in data.cases:
			var r := E.run_case(c)
			total += r.total
			passed += r.passed
			for f in r.fails:
				failures += 1
				if shown < 25:
					shown += 1
					push_error("registre_diff: graine %d pas %d\n  %s\n  SQLite : %s\n  Registre : %s" % [f.seed, f.i, f.sql, f.want, f.got])
		checks += total
		print("registre_diff %s : %d/%d identiques à SQLite %s (graine %s, %d scénarios, %d ms)" % [path.get_file(), passed, total, data.get("sqlite", "?"), str(int(data.get("graine", 0))), data.cases.size(), Time.get_ticks_msec() - t0])
	print("registre_diff checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
