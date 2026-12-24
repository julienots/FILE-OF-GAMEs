extends Node
## Une partie de Brume racontée : qui tombe, quand, par qui. -- graine arene
func _ready() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]))
	var t := Donnees.ORDRE.duplicate(); t.shuffle()
	var six := []
	for i in 6: six.append([{"id": t[i], "adresse": 0.6, "nom": t[i]}])
	var c := Combat.new()
	add_child(c)
	c.prepare({"mode": "brume", "arene": a[1], "equipes": six, "visuel": false, "difficulte": 0.6, "graine": int(a[0]), "duree": 150.0})
	c.joueur.ia = IA.new(c.joueur, 0, 0.6)
	for x in c.acteurs: print(x.id, " ", x.pos, " pv ", x.pv, " ", x.ia.car.nom)
	c.evenement.connect(func(n, i): if n == "ko": print("%.1f %s par %s, reste %d, rayon %.1f dehors %s, degats %s" % [c.ecoule, i.qui.id, i.par.id if i.par else "-", c.regles.restants, c.regles.rayon, c.regles.dehors(i.qui.pos), i.par.degats_f if i.par else 0]))
	while c.phase == "jeu" and c.ecoule < 200.0: c.avancer(1.0 / 30.0)
	for x in c.acteurs: print(x.id, " ", x.stats, " puissance ", x.puissance)
	get_tree().quit()
