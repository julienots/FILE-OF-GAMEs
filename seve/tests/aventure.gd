extends Node
## Joue chaque chapitre avec un robot à la place du joueur. aventure n adresse [heros] [premier] [dernier]
func _ready() -> void:
	Sauve.jetable = true
	var a := OS.get_cmdline_user_args()
	var n := int(a[0])
	var adr := float(a[1])
	Sauve.p = Sauve.neuf()
	Sauve.p.choix = a[2] if a.size() > 2 else "braise"
	var m := Menus.new()
	var d := int(a[3]) if a.size() > 3 else 0
	var f := int(a[4]) if a.size() > 4 else 11
	for ch in range(d, f + 1):
		m.chapitre = ch
		Sauve.p.niveaux = {Sauve.p.choix: 1 + ch / 3}
		var g := 0
		var t := 0.0
		var x := ""
		for k in n:
			seed(ch * 100 + k)
			var r := m._regle_chapitre()
			r["visuel"] = false
			var c := Combat.new()
			add_child(c)
			c.prepare(r)
			c.joueur.ia = IA.new(c.joueur, 0, adr)
			var pas := 0
			while c.phase == "jeu" and pas < 30 * 900:
				c.avancer(1.0 / 30.0)
				pas += 1
			var q := c.resultat()
			if q.gagnant == 0: g += 1
			t += c.ecoule
			x += " %s" % ("v%d" % q.vague if q.mode == "nuit" else ("%d" % q.verse if q.mode == "final" else "%d-%d" % [q.score[0], q.score[1]]))
			c.free()
		print("CH%02d %-28s gagne %d/%d  %.0f s %s" % [ch + 1, Donnees.CHAPITRES[ch].titre, g, n, t / n, x])
	m.free()
	get_tree().quit()
