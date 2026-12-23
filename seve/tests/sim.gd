extends Node
## Parties simulées sans image. res://tests/sim.tscn -- mode n [adresse] [arene]
func _ready() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var mode: String = a[0] if a.size() else "floraison"
	var n := int(a[1]) if a.size() > 1 else 4
	var adr := float(a[2]) if a.size() > 2 else 0.6
	Sauve.jetable = true
	var vic := {}; var jou := {}; var gauche := 0; var durees := 0.0; var fleurs := 0; var ko := 0; var dep := 0; var vols := 0; var dern := 0; var motifs := {}
	var parar := {}
	for h in Donnees.ORDRE: vic[h] = 0; jou[h] = 0
	var graine := int(a[4]) if a.size() > 4 else 1
	seed(graine)
	for k in n:
		var l := []
		for e in 2:
			var t := Donnees.ORDRE.duplicate(); t.shuffle()
			var eq := []
			for i in 3: eq.append({"id": t[i], "adresse": adr, "nom": t[i]})
			l.append(eq)
		var ar: String = a[3] if a.size() > 3 and a[3] != "-" else Donnees.ROTATION[k % 4]
		var r := {"mode": mode, "arene": ar, "equipes": l, "visuel": false, "difficulte": adr, "graine": graine * 1000 + k}
		if mode == "nuit": r.arene = "chene"; r.equipes = [l[0]]; r["vagues"] = int(a[5]) if a.size() > 5 else 0
		if mode == "final": r.arene = "chene"; r.equipes = [l[0]]; r["objectif"] = 40; r["duree"] = 300.0
		var c := Combat.new()
		add_child(c)
		c.prepare(r)
		if c.joueur and c.joueur.ia == null: c.joueur.ia = IA.new(c.joueur, 0, adr)
		var pas := 0
		while c.phase == "jeu" and pas < 30 * 900:
			c.avancer(1.0 / 30.0)
			pas += 1
		var res := c.resultat()
		durees += c.ecoule
		if mode == "floraison":
			for j in res.joueurs:
				jou[j.id] += 1
				if j.equipe == res.gagnant: vic[j.id] += 1
				ko += j.stats.ko; dep += j.stats.depots; vols += j.stats.vols
			if res.gagnant == 0: gauche += 1
			if maxi(res.score[0], res.score[1]) >= 55: fleurs += 1
			if c.derniere: dern += 1
			if not parar.has(ar): parar[ar] = [0, 0, 0.0]
			parar[ar][0] += 1; parar[ar][1] += int(res.gagnant == 0); parar[ar][2] += c.ecoule
		else: print(mode, " gagnant=", res.gagnant, " vague=", res.vague, " duree=", int(c.ecoule), " points=", res.points, " verse=", res.verse, " ", l[0].map(func(x): return x.id))
		c.free()
	if mode == "floraison":
		print("SIM n=%d gauche=%d fleurs=%d derniere=%d duree=%.0f ko=%.1f depots=%.1f vols=%.1f" % [n, gauche, fleurs, dern, durees / n, ko / float(n), dep / float(n), vols / float(n)])
		for h in Donnees.ORDRE: print("H %s %d %d" % [h, vic[h], jou[h]])
		for x in parar: print("A %s %d %d %.0f" % [x, parar[x][0], parar[x][1], parar[x][2]])
	get_tree().quit()
