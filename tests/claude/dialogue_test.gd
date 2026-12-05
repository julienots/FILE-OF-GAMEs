extends SceneTree
## Tests des dialogues des témoins (Claude). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/dialogue_test.gd
const Dialogue = preload("res://narrative/dialogue.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("dialogue: " + msg)

func _initialize() -> void:
	run.call_deferred()

func in_pool(line: String, pool: Array) -> bool:
	return pool.has(line)

func run() -> void:
	# --- Données : chaque témoin a tous les registres, aucune réplique vide ni dupliquée
	var all := {}
	for n in Dialogue.NAMES:
		check(Dialogue.FIRST.has(n), "first line for " + n)
		for mood in ["calme", "inquiet", "terrifie", "nuit", "apaise"]:
			var pool: Array = Dialogue.LINES[n][mood]
			check(pool.size() >= 2, "%s has %s lines" % [n, mood])
			for l in pool:
				check(l is String and l.length() > 10, "non-empty line")
				check(not all.has(l), "duplicate line: " + l)
				all[l] = true

	var d = Dialogue.new()
	d.rng.seed = 7
	var base := {"heard": true, "fear": 0.0, "echo": false, "night": false}

	# --- Première rencontre : réplique canonique d'Astra
	check(d.line_for("Alma", {"heard": false}) == Dialogue.FIRST["Alma"], "first meeting is canonical")
	check(d.line_for("Inconnu", base) == "", "unknown witness gives empty line")

	# --- Registres selon la peur (sans rumeur possible : personne n'a encore été effrayé)
	check(in_pool(d.line_for("Basile", base), Dialogue.LINES["Basile"]["calme"]), "calm at fear 0")
	var mid := base.duplicate()
	mid["fear"] = 40.0
	check(in_pool(d.line_for("Basile", mid), Dialogue.LINES["Basile"]["inquiet"]), "worried at fear 40")
	var high := base.duplicate()
	high["fear"] = 80.0
	check(in_pool(d.line_for("Basile", high), Dialogue.LINES["Basile"]["terrifie"]), "terrified at fear 80")
	var calm_echo := high.duplicate()
	calm_echo["echo"] = true
	check(in_pool(d.line_for("Basile", calm_echo), Dialogue.LINES["Basile"]["apaise"]), "echo overrides fear")
	var night := base.duplicate()
	night["night"] = true
	var night_seen := false
	for i in 30:
		var l: String = d.line_for("Noé", night)
		check(in_pool(l, Dialogue.LINES["Noé"]["calme"]) or in_pool(l, Dialogue.LINES["Noé"]["nuit"]), "night pool")
		if in_pool(l, Dialogue.LINES["Noé"]["nuit"]):
			night_seen = true
	check(night_seen, "night lines are used at night")

	# --- Anti-répétition : jamais deux fois de suite, et pas dans les 3 dernières si possible
	var history: Array = []
	var worried := base.duplicate()
	worried["fear"] = 30.0
	worried["night"] = true
	for i in 60:
		history.append(d.line_for("Soline", worried))
	var repeats := 0
	for i in range(1, history.size()):
		if history[i] == history[i - 1]:
			repeats += 1
	check(repeats == 0, "no immediate repetition (%d)" % repeats)
	var window_ok := true
	for i in range(3, history.size()):
		if history[i] in [history[i - 1], history[i - 2], history[i - 3]]:
			window_ok = false
	check(window_ok, "no repetition within 3 lines when the pool allows it")
	var distinct := {}
	for l in history:
		distinct[l] = true
	check(distinct.size() == 5, "all 5 lines of the pool are used (%d)" % distinct.size())

	# --- Mémoire des pouvoirs : commentée une fois, puis retour au registre normal
	d.remember("Alma", "Double")
	d.remember("Alma", "Inconnu")
	check(d.times("Alma", "Double") == 1 and d.times("Alma", "Inconnu") == 0, "memory counts valid powers only")
	check(in_pool(d.line_for("Alma", base), Dialogue.MEMORY["Double"]), "pending power is commented")
	var after: String = d.line_for("Alma", base)
	check(not in_pool(after, Dialogue.MEMORY["Double"]), "power commented only once")

	# --- Rumeurs : citent l'autre témoin, jamais soi-même
	var rumors := 0
	for i in 60:
		var l: String = d.line_for("Noé", base)
		if l.contains("Alma"):
			rumors += 1
			check(not l.contains("%s"), "rumor placeholder filled")
	check(rumors > 5 and rumors < 45, "rumors appear sometimes (%d/60)" % rumors)
	var self_rumor := false
	for i in 60:
		if d.line_for("Alma", base).contains("Alma"):
			self_rumor = true
	check(not self_rumor, "a witness never spreads a rumor about itself")

	# --- Sauvegarde
	d.remember("Basile", "Clameur")
	var saved: Dictionary = d.serialize_state()
	var text := JSON.stringify(saved)
	var r = Dialogue.new()
	check(r.restore_state(JSON.parse_string(text)), "restore from JSON")
	check(JSON.stringify(r.serialize_state()) == text, "round trip identical")
	check(r.times("Basile", "Clameur") == 1 and r.times("Alma", "Double") == 1, "memory restored")
	check(in_pool(r.line_for("Basile", base), Dialogue.MEMORY["Clameur"]), "pending power restored")

	var before := JSON.stringify(r.serialize_state())
	var bad := [
		null, [], {}, "x",
		{"v": 2, "memory": {}, "recent": {}, "pending": {}, "last": ""},
		{"v": 1, "memory": [], "recent": {}, "pending": {}, "last": ""},
		{"v": 1, "memory": {}, "recent": {}, "pending": {}, "last": "Inconnu"},
		{"v": 1, "memory": {"Alma": {"Feu": 1}}, "recent": {}, "pending": {}, "last": ""},
		{"v": 1, "memory": {"Alma": {"Double": -1}}, "recent": {}, "pending": {}, "last": ""},
		{"v": 1, "memory": {}, "recent": {"Alma": ["a", "b", "c", "d"]}, "pending": {}, "last": ""},
		{"v": 1, "memory": {}, "recent": {"Alma": [3]}, "pending": {}, "last": ""},
		{"v": 1, "memory": {}, "recent": {}, "pending": {"Alma": "Feu"}, "last": ""},
		{"v": 1, "memory": {}, "recent": {}, "pending": {"Zoé": "Double"}, "last": ""},
	]
	for i in bad.size():
		check(not r.restore_state(bad[i]), "corrupt case %d rejected" % i)
	check(JSON.stringify(r.serialize_state()) == before, "state untouched after rejected data")

	print("dialogue checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
