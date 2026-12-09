extends SceneTree
## Tests des rumeurs différées (Claude, lot 4). Lancer :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/claude/rumors_test.gd
const Rumors = preload("res://social/rumors.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("rumors: " + msg)

func _initialize() -> void:
	run.call_deferred()

## Fait avancer le temps par pas d'une seconde et cumule les transmissions.
func wait(r, seconds: int, pos: Array, gathering := false) -> Array:
	var all := []
	for s in seconds:
		all.append_array(r.tick(1.0, pos, gathering))
	return all

func run() -> void:
	var far := [Vector3(0, 0, 0), Vector3(30, 0, 0), Vector3(0, 0, 30), Vector3(-30, 0, 0)]
	var r = Rumors.new()
	var emitted := [0]
	r.changed.connect(func(): emitted[0] += 1)

	# --- Entrées refusées
	check(r.witness(-1, "Murmure", "lac") == -1, "bad witness index")
	check(r.witness(4, "Murmure", "lac") == -1, "witness index too high")
	check(r.witness(0, "Chant", "lac") == -1, "unknown power")
	check(r.witness(0, "Murmure", "grenier") == -1, "unknown place")
	check(r.count() == 0 and emitted[0] == 0, "nothing created by bad input")
	check(r.line_for(1) == "" and r.line_for(9) == "", "no line without rumor")

	# --- Témoin direct : rien ne circule avant le délai
	var id: int = r.witness(0, "Murmure", "lac")
	check(id == 0 and r.count() == 1 and r.hop_of(0, id) == 0, "rumor born with its witness")
	check(emitted[0] == 1, "changed on witness")
	check(r.line_for(0) == "", "witness has no hearsay line about own rumor")
	var near := [Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 30), Vector3(-30, 0, 0)]
	var out := wait(r, int(Rumors.DELAY) - 1, near)
	check(out.is_empty() and not r.knows(1, id), "kept secret during the delay")
	out = wait(r, 2, near)
	check(out.size() == 1 and r.knows(1, id), "told to the close neighbour after the delay")
	check(out[0]["to"] == 1 and out[0]["from"] == 0 and out[0]["hop"] == 1, "transmission fields")
	check(out[0]["fear"] == Rumors.FEAR_BY_HOP[1] and out[0]["power"] == "Murmure" and out[0]["place"] == "lac", "fear and content")
	check(not r.knows(2, id) and not r.knows(3, id), "far witnesses do not hear")
	var l1: String = r.line_for(1)
	check(l1.contains("Alma") and l1.contains("un murmure") and l1.contains("au bord du lac"), "first-hand line: " + l1)

	# --- Personne n'est à portée : rien ne se passe, même longtemps
	out = wait(r, 120, far)
	check(out.is_empty(), "no spread when everyone is apart")

	# --- Le nouveau porteur attend lui aussi avant de répéter
	var chain := [Vector3(0, 0, 0), Vector3(30, 0, 0), Vector3(33, 0, 0), Vector3(-30, 0, 0)]
	out = wait(r, 1, chain)
	check(out.size() == 1 and out[0]["to"] == 2 and out[0]["hop"] == 2, "second hop once Soline meets Basile")
	var l2: String = r.line_for(2)
	check(l2.contains("Soline raconte") and l2.contains("une voix qui chuchotait son nom"), "story distorted at hop 2: " + l2)
	check(l2 != l1, "different wording per hop")
	out = wait(r, 5, [Vector3(0, 0, 0), Vector3(30, 0, 0), Vector3(60, 0, 0), Vector3(62, 0, 0)])
	check(out.is_empty(), "fresh hearer waits the delay too")
	out = wait(r, int(Rumors.DELAY), [Vector3(0, 0, 0), Vector3(30, 0, 0), Vector3(60, 0, 0), Vector3(62, 0, 0)])
	check(out.size() == 1 and out[0]["to"] == 3 and out[0]["hop"] == 3 and out[0]["fear"] == Rumors.FEAR_BY_HOP[3], "third hop")
	var l3: String = r.line_for(3)
	check(l3.begins_with("Tout le monde le dit") and l3.contains("des dizaines de voix"), "hop 3 exaggerated: " + l3)

	# --- Limite de sauts : une 2e rumeur lancée par Noé ne dépasse pas MAX_HOPS
	var r2 = Rumors.new()
	r2.witness(3, "Clameur", "foret")
	var all := wait(r2, 200, near, true)
	var max_hop := 0
	for t in all:
		max_hop = maxi(max_hop, t["hop"])
	check(all.size() == 3 and max_hop == 1, "gathering spreads to everyone at once (hop 1)")
	for i in 4:
		check(r2.knows(i, 0), "witness %d knows after gathering" % i)

	# --- Hop maximum en ligne : 0 → 1 → 2 → 3, puis plus rien
	var r3 = Rumors.new()
	r3.witness(0, "Double", "repaire")
	var line := [Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(8, 0, 0), Vector3(12, 0, 0)]
	all = wait(r3, 200, line)
	var hops := [0, 0, 0, 0]
	for t in all:
		hops[t["to"]] = t["hop"]
	check(hops == [0, 1, 2, 3], "hop counts follow the chain: %s" % [hops])
	check(r3.line_for(1).contains("une silhouette qui lui ressemblait") and r3.line_for(1).contains("avoir vu"), "Double uses « vu »")
	check(r3.line_for(1).contains("près des grandes racines"), "lair place wording")

	# --- Doublon : même témoin, même pouvoir, même lieu → ravivée, pas dupliquée
	var r4 = Rumors.new()
	var a: int = r4.witness(1, "Murmure", "village")
	var b: int = r4.witness(1, "Murmure", "village")
	var c: int = r4.witness(1, "Clameur", "village")
	check(a == b and c != a and r4.count() == 2, "duplicate refreshed, different power kept")

	# --- Plafond : les plus anciennes rumeurs sont oubliées
	var r5 = Rumors.new()
	var n := 0
	for i in 4:
		for p in Rumors.POWERS:
			for pl in ["village", "lac"]:
				r5.witness(i, p, pl)
				n += 1
	check(n > Rumors.MAX_RUMORS and r5.count() == Rumors.MAX_RUMORS, "cap at MAX_RUMORS")
	check(not r5.knows(0, 0) and r5.knows(3, n - 1), "oldest forgotten, newest kept")

	# --- Aubes : une rumeur s'éteint après FADE_DAWNS levers du jour
	var r6 = Rumors.new()
	r6.witness(2, "Murmure", "lac")
	check(r6.dawn() == 0 and r6.count() == 1, "survives the first dawn")
	r6.witness(0, "Double", "foret")
	check(r6.dawn() == 1 and r6.count() == 1 and r6.knows(0, 1) and not r6.knows(2, 0), "fades on the second dawn")
	r6.witness(0, "Double", "foret")
	check(r6.dawn() == 0, "refreshed rumor gets a new life")

	# --- Garde-fous de tick
	var r7 = Rumors.new()
	r7.witness(0, "Murmure", "lac")
	check(r7.tick(-1.0, near).is_empty() and r7.tick(NAN, near).is_empty(), "invalid dt ignored")
	check(r7.tick(100.0, [Vector3.ZERO]).is_empty(), "short position array tolerated")
	check(r7.tick(1.0, [Vector3.ZERO, null, 3, "x"]).is_empty(), "non-vector positions ignored")

	# --- Sauvegarde : aller-retour JSON fidèle, et la propagation reprend
	var saved: Dictionary = r.serialize_state()
	var text := JSON.stringify(saved)
	var back = Rumors.new()
	check(back.restore_state(JSON.parse_string(text)), "restore from JSON")
	check(JSON.stringify(back.serialize_state()) == text, "round trip identical")
	check(back.line_for(3) == l3 and back.hop_of(2, id) == 2, "restored knowledge")
	var id2: int = back.witness(2, "Clameur", "village")
	check(id2 == 1, "ids continue after restore")

	# --- Données corrompues refusées, état intact
	var before := JSON.stringify(back.serialize_state())
	var ok_r := [[0, 0, 0, 1, 0]]
	var ok_k := [[[0, 0, 0, 5.0]], [[0, 1, 0, 6.0]], [], []]
	check(Rumors.new().restore_state({"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": ok_k}), "minimal valid state accepted")
	var bad := [
		null, 3, "x", [], {},
		{"v": 2, "t": 10.0, "next": 1, "r": ok_r, "k": ok_k},
		{"v": 1, "t": -1.0, "next": 1, "r": ok_r, "k": ok_k},
		{"v": 1, "t": INF, "next": 1, "r": ok_r, "k": ok_k},
		{"v": 1, "t": 10.0, "next": 0, "r": ok_r, "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": {}, "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": [[0, 4, 0, 1, 0]], "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": [[0, 0, 3, 1, 0]], "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": [[0, 0, 0, 9, 0]], "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": [[0, 0, 0, 1, 2]], "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": [[0, 0, 0, 1.5, 0]], "k": ok_k},
		{"v": 1, "t": 10.0, "next": 2, "r": [[0, 0, 0, 1, 0], [0, 1, 0, 1, 0]], "k": ok_k},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[], [[0, 1, 0, 6.0]], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 1, 1, 5.0]], [], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, 5.0]], [[0, 0, 1, 6.0]], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, 5.0]], [[0, 1, 1, 6.0]], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, 5.0]], [[0, 4, 0, 6.0]], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, 5.0]], [[0, 1, 0, 60.0]], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, 5.0]], [[7, 1, 0, 6.0]], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, 5.0], [0, 0, 0, 5.0]], [], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0]], [], [], []]},
		{"v": 1, "t": 10.0, "next": 1, "r": ok_r, "k": [[[0, 0, 0, "5"]], [], [], []]},
	]
	for i in bad.size():
		check(not back.restore_state(bad[i]), "corrupt case %d rejected" % i)
	check(JSON.stringify(back.serialize_state()) == before, "state untouched after rejected data")

	# --- Remise à zéro
	back.reset()
	check(back.count() == 0 and back.line_for(3) == "" and back.witness(0, "Murmure", "lac") == 0, "reset clears everything")

	print("rumors checks %d, failures %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
