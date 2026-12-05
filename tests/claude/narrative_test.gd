extends SceneTree
## Tests des quêtes secondaires (Claude). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/narrative_test.gd
const Quests = preload("res://narrative/side_quests.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("narrative: " + msg)

func _initialize() -> void:
	run.call_deferred()

func feed(q, events: Array) -> Array:
	var all := []
	for e in events:
		all.append_array(q.push(e))
	return all

func run() -> void:
	# --- Données : chaque quête est bien formée
	var ids := {}
	for d in Quests.QUESTS:
		check(not ids.has(d["id"]), "unique id " + d["id"])
		ids[d["id"]] = true
		check(d["steps"].size() > 0, "steps for " + d["id"])
		check(d["start"] is String and d["start"] != "", "start event for " + d["id"])
		for st in d["steps"]:
			check(st.has("text") and st.has("need"), "step fields in " + d["id"])

	# --- Motifs
	check(Quests.matches("scare:*:Murmure", "scare:Alma:Murmure"), "wildcard match")
	check(not Quests.matches("scare:*:Murmure", "scare:Alma:Double"), "wildcard mismatch")
	check(not Quests.matches("visit:lake", "visit:lake:extra"), "segment count must match")
	check(Quests.matches("relic:*", "relic:2"), "relic wildcard")

	var q = Quests.new()
	var emitted := [0]
	q.changed.connect(func(): emitted[0] += 1)
	check(q.objective() == "", "no objective at start")
	check(q.completed_count() == 0, "nothing completed")

	# --- La lettre qui revient : l'événement de départ ne compte pas comme étape
	var out := feed(q, ["visit:lake"])
	check(out.is_empty() and not q.is_active("lettre"), "steps ignored before start")
	out = feed(q, ["talk:Alma"])
	check(q.is_active("lettre") and out.size() == 1 and out[0].begins_with("Nouvelle quête"), "lettre starts")
	check(q.objective().contains("lac"), "objective shows first step")
	feed(q, ["scare:Alma:Murmure"])
	check(q.serialize_state()["q"]["lettre"]["step"] == 0, "steps are ordered")
	feed(q, ["visit:lake", "scare:Alma:Double"])
	check(not q.is_done("lettre"), "wrong power does not count")
	out = feed(q, ["scare:Alma:Murmure"])
	check(q.is_done("lettre") and out[-1].begins_with("Quête terminée"), "lettre done")
	feed(q, ["talk:Alma", "scare:Alma:Murmure"])
	check(q.completed_count() == 1, "done quest does not restart")

	# --- Le meunier : condition « de nuit »
	feed(q, ["talk:Basile", "talk:Basile"])
	check(q.serialize_state()["q"]["meunier"]["step"] == 0, "day talk does not count")
	feed(q, ["night", "talk:Basile", "scare:Basile:Double"])
	check(q.is_done("meunier"), "meunier done at night")

	# --- Trois voix : témoins distincts, remise à zéro au lever du jour
	feed(q, ["form:monster"])
	check(q.is_active("rumeur"), "rumeur starts on first transformation")
	feed(q, ["scare:Soline:Clameur", "scare:Soline:Murmure", "scare:Noé:Murmure"])
	check(q.serialize_state()["q"]["rumeur"]["n"] == 2, "same witness counted once")
	feed(q, ["day"])
	check(q.serialize_state()["q"]["rumeur"]["n"] == 0, "progress resets at dawn")
	feed(q, ["night", "scare:Soline:Clameur", "scare:Noé:Murmure", "scare:Alma:Double"])
	check(q.is_done("rumeur"), "rumeur done with three witnesses in one night")

	# --- Un nid pour l'hiver : variantes distinctes
	feed(q, ["visit:lair", "lair:slot:0:1", "lair:slot:0:1", "lair:slot:0:2"])
	check(q.is_active("nid") and q.objective() != "", "nid in progress")
	feed(q, ["lair:slot:1:1"])
	check(q.is_active("nid"), "other slot does not count")
	feed(q, ["lair:slot:0:0"])
	check(q.is_done("nid"), "nid done after three distinct beds")

	# --- Le reflet : forme créature requise
	feed(q, ["secret:lake", "form:human", "visit:altar"])
	check(q.is_active("reflet"), "human form cannot finish reflet")
	feed(q, ["form:monster", "visit:altar"])
	check(q.is_done("reflet"), "reflet done as monster")

	# --- État partiel pour la sauvegarde : battant à l'étape 2, vanne à l'étape 2
	feed(q, ["talk:Soline", "lair:slot:1:1", "talk:Noé", "relic:0"])
	check(q.serialize_state()["q"]["battant"]["step"] == 1, "battant mid-way")
	check(q.serialize_state()["q"]["vanne"]["step"] == 1, "vanne mid-way")
	check(q.journal().contains("Quêtes secondaires · 5/8"), "journal counter")
	check(emitted[0] > 10, "changed emitted on progress")

	# --- Sauvegarde : aller-retour JSON
	var saved: Dictionary = q.serialize_state()
	var text := JSON.stringify(saved)
	var r = Quests.new()
	check(r.restore_state(JSON.parse_string(text)), "restore from JSON")
	check(JSON.stringify(r.serialize_state()) == text, "round trip identical")
	check(r.completed_count() == 5 and r.is_active("battant"), "restored progress")
	feed(r, ["scare:Soline:Clameur"])
	check(r.is_done("battant"), "restored quest can be finished")
	feed(r, ["visit:lake", "talk:Noé"])
	check(r.is_done("vanne") and r.completed_count() == 7, "all seven chapter quests done")

	# --- Données corrompues refusées, état inchangé
	var before := JSON.stringify(r.serialize_state())
	var bad := [
		null, 3, "x", {},
		{"v": 2, "night": false, "monster": false, "q": {}},
		{"v": 1, "night": 0, "monster": false, "q": {}},
		{"v": 1, "night": false, "monster": false, "q": []},
		{"v": 1, "night": false, "monster": false, "q": {"lettre": {"step": 5, "n": 0, "seen": [], "done": false}}},
		{"v": 1, "night": false, "monster": false, "q": {"nid": {"step": 0, "n": 3, "seen": [], "done": false}}},
		{"v": 1, "night": false, "monster": false, "q": {"nid": {"step": 0, "n": 1.5, "seen": [], "done": false}}},
		{"v": 1, "night": false, "monster": false, "q": {"lettre": {"step": 0, "n": 0, "seen": [1], "done": false}}},
		{"v": 1, "night": false, "monster": false, "q": {"lettre": {"step": 0, "n": 0, "seen": [], "done": "oui"}}},
		{"v": 1, "night": false, "monster": false, "q": {"lettre": "terminée"}},
	]
	for i in bad.size():
		check(not r.restore_state(bad[i]), "corrupt case %d rejected" % i)
	check(JSON.stringify(r.serialize_state()) == before, "state untouched after rejected data")

	# --- Quête inconnue (version future) ignorée sans invalider le reste
	var future := {"v": 1, "night": true, "monster": false, "q": {
		"quete_future": {"step": 0, "n": 0, "seen": [], "done": false},
		"lettre": {"step": 1, "n": 0, "seen": [], "done": false}}}
	var f = Quests.new()
	check(f.restore_state(future), "unknown quest ignored")
	check(f.is_active("lettre") and not f.serialize_state()["q"].has("quete_future"), "known quest kept")

	# --- Le cinquième nom : le premier fragment démarre et compte, doublons ignorés
	var c = Quests.new()
	feed(c, ["fragment:Puits"])
	check(c.is_active("cinquieme") and c.objective().contains("(1/3)"), "first fragment starts and counts")
	feed(c, ["fragment:Puits", "visit:lair", "fragment:Bornes"])
	check(c.serialize_state()["q"]["cinquieme"]["n"] == 2 and c.serialize_state()["q"]["cinquieme"]["step"] == 0, "duplicate fragment ignored")
	feed(c, ["fragment:Barque"])
	check(c.serialize_state()["q"]["cinquieme"]["step"] == 1, "then go back to the lair")
	feed(c, ["visit:lair"])
	check(c.is_done("cinquieme"), "fifth name done")

	# --- Nouvelle partie : la forme repasse à humain
	var n2 = Quests.new()
	feed(n2, ["form:monster"])
	n2.reset()
	feed(n2, ["secret:lake", "visit:altar"])
	check(n2.is_active("reflet") and not n2.is_done("reflet"), "reset clears monster form")
	check(not n2.is_active("rumeur"), "reset clears started quests")

	print("narrative checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
