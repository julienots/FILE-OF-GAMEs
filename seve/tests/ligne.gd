extends "res://tests/tactile.gd"
## Deux jeux entiers, au doigt : ouvrir un salon, taper le code, se dire prêt, jouer, résultats, rejouer ensemble, s'en aller.
## ligne h|i dossier (lancé deux fois par ligne.sh)
var role := ""
var dos := ""
func ecris(n: String, t := "x") -> void:
	var f := FileAccess.open(dos + "/" + n, FileAccess.WRITE)
	f.store_string(t)
	f.close()
func lis(n: String) -> String: return FileAccess.get_file_as_string(dos + "/" + n) if FileAccess.file_exists(dos + "/" + n) else ""

func _partie(k: int) -> void:
	v("manche %d : la partie démarre" % k, await attends(func(): return m.partie != null and m.partie.ligne and m.partie.c != null and m.partie.c.phase == "jeu", 40))
	if m.partie == null: return
	m.partie.c.joueur.ia = null
	var ia := IA.new(m.partie.c.joueur, 0, 0.6)
	var c: Combat = m.partie.c
	var d := Time.get_ticks_msec()
	var p := -1
	while is_instance_valid(c) and c.phase == "jeu" and Time.get_ticks_msec() - d < 80000:
		if c.lien and c.lien.pas != p:
			p = c.lien.pas
			var g := c.joueur.veut
			if c.joueur.vivant and c.joueur.etourdi <= 0.0: ia.pense(1.0 / 30.0)
			var w := c.joueur.veut
			c.joueur.veut = g
			c.pousse(w)
		if k == 2 and c.temps > 12.0: return
		await get_tree().process_frame

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	dos = a[1]
	Sauve.jetable = true
	Sauve.p = Sauve.neuf()
	Sauve.p.entraine = true
	Sauve.p.parties = 5
	Sauve.p.nom = "Hector" if role == "h" else "Inès"
	Sauve.p.mode = "couronnes"
	Sauve.verifier_jour()
	Canal.essai = {"courtiers": [["127.0.0.1", 18830, false]], "stuns": [], "local": true, "delai": 0.03, "gigue": 0.02, "perte": 0.02}
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await attends(func(): return m.menus.ecran == "accueil" and m.voile.k <= 0.0, 40)
	v("bouton en ligne", await appuie("Jouer en ligne"))
	v("les portes", await attends(func(): return m.menus.ecran == "enligne", 4))
	await att(0.4)
	if role == "h":
		await appuie("Ouvrir un salon")
		v("salon ouvert", await attends(func(): return m.menus.ecran == "reunion" and is_instance_valid(Salon.actif), 5))
		ecris("code", Salon.actif.code)
		v("l'invité arrive", await attends(func(): return Salon.actif.humains().size() == 2, 30))
		v("et se dit prêt", await attends(func(): return Salon.actif.tous_prets(), 20))
	else:
		await attends(func(): return lis("code").length() == Canal.LONG, 40)
		await appuie("Rejoindre un ami")
		await attends(func(): return m.menus.ecran == "code", 4)
		await att(0.4)
		for s in lis("code"):
			await appuie(s)
		v("dans le salon", await attends(func(): return m.menus.ecran == "reunion", 20))
		await att(0.6)
		v("prêt au doigt", await appuie("JE SUIS PRÊT"))
	if role == "h":
		await att(0.3)
		v("lancer au doigt", await appuie("LANCER"))
	Engine.time_scale = 2.5
	await _partie(1)
	v("des résultats", await attends(func(): return m.menus.ecran == "resultats" and m.partie == null and not m._occupe, 30))
	ecris("res_" + role, JSON.stringify([m.menus.resultat.gagnant, m.menus.resultat.joueurs.map(func(j): return [j.nom, j.stats.couronnes, j.stats.degats])]))
	v("des gains", m.menus.gains.get("graines", 0) > 0)
	Engine.time_scale = 1.0
	await attends(func(): return m.voile.k <= 0.0)
	v("rejouer ensemble est là", await attends(func(): return bouton("Rejouer ensemble") != null, 14))
	await att(0.5)
	await appuie("Rejouer ensemble")
	v("retour au salon", await attends(func(): return m.menus.ecran == "reunion", 6))
	await att(0.6)
	if role == "i": v("prêt encore", await appuie("JE SUIS PRÊT"))
	else:
		v("l'invité est revenu", await attends(func(): return Salon.actif.humains().size() == 2 and Salon.actif.tous_prets(), 20))
		await att(0.3)
		await appuie("LANCER")
	await _partie(2)
	if role == "i":
		# il s'en va : son téléphone doit revenir à l'accueil, la partie continue chez l'autre
		m._quitte()
		v("sorti proprement", await attends(func(): return m.menus.ecran == "accueil" and m.partie == null and not m._occupe, 20))
		v("plus de salon", not is_instance_valid(Salon.actif) or Salon.actif.etat == "ferme")
		ecris("parti")
	else:
		await attends(func(): return lis("parti") != "", 25)
		await att(1.0)
		v("son héros est repris", m.partie != null and m.partie.c.phase == "jeu" and m.partie.c.lien != null and m.partie.c.lien.invites[3].get("adieu", false))
		m._quitte()
		v("l'hôte sort aussi", await attends(func(): return m.menus.ecran == "accueil" and m.partie == null and not m._occupe, 20))
		v("mêmes résultats", lis("res_h") == lis("res_i") or _miroir(lis("res_h"), lis("res_i")))
	await att(1.5)
	print("LIGNE %s : %d bons, %d ratés" % [role, ok, ko])
	get_tree().quit()

## Chacun se voit du côté gauche : on compare joueur par joueur.
func _miroir(x: String, y: String) -> bool:
	var p = JSON.parse_string(x)
	var q = JSON.parse_string(y)
	if p == null or q == null: return false
	var d := {}
	for j in p[1]: d[j[0]] = j
	for j in q[1]:
		if d.get(j[0]) != j: print(d.get(j[0]), " / ", j); return false
	return true
