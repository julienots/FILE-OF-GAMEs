extends Node
## Messages faux, tronqués, trop longs, d'une autre version, ou venus de quelqu'un qui n'est pas l'hôte. faux [tours]
## Une erreur de script compte comme un raté (verif : grep "SCRIPT ERROR").
var g := RandomNumberGenerator.new()
var rat := 0
var bon := 0

func dit(ok: bool, quoi: String) -> void:
	if ok: bon += 1
	else: rat += 1; print("raté  ", quoi)

func brut(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(n)
	for i in n: b[i] = g.randi() & 255
	return b

func abime(b: PackedByteArray) -> PackedByteArray:
	b = b.duplicate()
	match g.randi() % 4:
		0: b = b.slice(0, g.randi() % maxi(1, b.size()))
		1: b.append_array(brut(1 + g.randi() % 60))
		_:
			for i in 1 + g.randi() % 6:
				if b.size(): b[g.randi() % b.size()] = g.randi() & 255
	return b

func chose(p := 0) -> Variant:
	match g.randi() % (9 if p < 3 else 6):
		0: return g.randi_range(-99999, 99999)
		1: return ["", "braise", "x".repeat(900), "\n\u0000é", "jeu"][g.randi() % 5]
		2: return null
		3: return g.randf() * 1e30
		4: return true
		5: return Vector2(INF, NAN)
		6: return [chose(p + 1), chose(p + 1), chose(p + 1), chose(p + 1), chose(p + 1), chose(p + 1)]
		7: return {"id": chose(p + 1), "nom": chose(p + 1), "heros": chose(p + 1), "hab": chose(p + 1), "pret": chose(p + 1), "jeton": chose(p + 1), "lien": chose(p + 1)}
	return PackedByteArray([1, 2, 3])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() else 400
	Sauve.jetable = true
	g.seed = 4
	Canal.essai = {"courtiers": [], "stuns": [], "local": true}
	# 1. le transport
	var s := Salon.creer(self, "ABCDEF", "couronnes")
	await get_tree().process_frame
	var ca := s.canal
	var recus := [0]
	ca.recu.connect(func(_i, _b): recus[0] += 1)
	for i in n:
		ca._arrive(brut(g.randi() % 700), null, "127.0.0.1", 4000)
		ca._stun_reponse(brut(20 + g.randi() % 80))
		ca._repond_cri(brut(g.randi() % 30), "127.0.0.1", 4000)
		Canal.lit_voisin("SEVE!".to_ascii_buffer() + (brut(g.randi() % 300) if i % 2 else abime(var_to_bytes({"code": "ABCDEF", "nom": "Zo", "port": 4, "n": 2, "mode": "noix"}))), "127.0.0.1")
	var autre := Canal.new()
	autre.ouvrir("ABCDEG", false)
	ca._arrive(autre._ferme_pli(0xffffffff if Canal.TOUS != 0 else 0, PackedByteArray([0, 1, 2, 3])), null, "127.0.0.1", 4000)
	dit(recus[0] == 0, "un pli d'une autre clé est passé")
	autre.fermer()
	var ami := Canal.new()
	ami.ouvrir("ABCDEF", false)
	for i in n: ca._arrive(abime(ami._ferme_pli(Canal.TOUS, brut(1 + g.randi() % 90))), null, "127.0.0.1", 4000)
	dit(recus[0] == 0, "un pli abîmé est passé")
	for i in n: ca._arrive(ami._ferme_pli(Canal.TOUS, PackedByteArray([i % 7]) + brut(g.randi() % 90)), null, "127.0.0.1", 4000)
	dit(ca.pairs.size() <= 16, "trop de monde retenu : %d" % ca.pairs.size())
	# avoir le code ne permet pas de parler au nom d'un autre
	while Canal.cle() == null: await get_tree().process_frame
	var pub := Canal.cle().save_to_string(true).to_ascii_buffer()
	ca.pairs.clear()
	ca._arrive(ami._ferme_pli(Canal.TOUS, PackedByteArray([8, pub.size() & 255, pub.size() >> 8]) + pub + PackedByteArray([1, 2, 3])), null, "127.0.0.1", 4000)
	dit(ca.pairs.has(ami.moi), "l'hôte n'a pas accueilli le nouveau venu")
	ami._arrive(ca._ferme_pli(ami.moi, ca.pairs[ami.moi].scelle), null, "127.0.0.1", 4000)
	dit(ami.pairs.has(ca.moi) and ami.pairs[ca.moi].cle == ca.pairs[ami.moi].cle, "le secret n'est pas partagé")
	var lus := [0]
	ami.recu.connect(func(_i, _b): lus[0] += 1)
	var voleur := Canal.new()
	voleur.ouvrir("ABCDEF", false)
	voleur.moi = ca.moi
	voleur._pair(ami.moi, Canal._hasard.generate_random_bytes(32))
	for d: int in [ami.moi, Canal.TOUS]: ami._arrive(voleur._ferme_pli(d, PackedByteArray([0, 80, 1, 2])), null, "127.0.0.1", 4000)
	dit(lus[0] == 0, "quelqu'un a parlé au nom de l'hôte")
	for d: int in [ami.moi, Canal.TOUS]: ami._arrive(ca._ferme_pli(d, PackedByteArray([0, 80, 1, 2])), null, "127.0.0.1", 4000)
	dit(lus[0] == 2, "l'hôte n'est plus entendu")
	var avant_r: int = recus[0]
	voleur.moi = ami.moi
	voleur._pair(ca.moi, Canal._hasard.generate_random_bytes(32))
	ca._arrive(voleur._ferme_pli(ca.moi, PackedByteArray([0, 71, 1, 2])), null, "127.0.0.1", 4000)
	dit(recus[0] == avant_r, "quelqu'un a joué à la place d'un invité")
	# un message périmé ne laisse pas de trou
	for i in 3: ca._fiable(ami.moi, brut(2000), "etat")
	ca._fiable(ami.moi, PackedByteArray([1, 9, 9]), "")
	lus[0] = 0
	for k: int in ca.pairs[ami.moi].attente.keys():
		for x: PackedByteArray in ca.pairs[ami.moi].attente[k].l: ami._arrive(ca._ferme_pli(ami.moi, x), null, "127.0.0.1", 4000)
	dit(lus[0] == 4, "la suite des messages est bloquée : %d sur 4" % lus[0])
	voleur.fermer()
	ca.oublie(ami.moi)
	var oublie := [false]
	ami.inconnu.connect(func(): oublie[0] = true)
	ami._arrive(ca._ferme_pli(ami.moi, PackedByteArray([7, 0]), ca._anciens[ami.moi]), null, "127.0.0.1", 4000)
	dit(oublie[0], "un oublié n'est pas prévenu")
	ami.fermer()
	var m := Mqtt.neuf("127.0.0.1", 1, false)
	for i in n: m._paquet([0x20, 0x30, 0x32, 0x90, 0xd0, 0xff][i % 6], brut(g.randi() % 60))
	# 2. le salon, côté hôte
	var qs := ["bonjour", "adieu", "fiche", "pret", "place", "bulle", "charge", "etat", "lance", "depart", "refus", "?"]
	s._recu(77, PackedByteArray([1]) + var_to_bytes({"q": "bonjour", "v": -5, "jeton": "123456789", "nom": "Vieux"}))
	dit(s.humains().size() == 1, "une autre version est entrée")
	for i in n * 3:
		var d := {"q": qs[g.randi() % qs.size()]}
		for k in ["v", "jeton", "nom", "heros", "hab", "i", "e", "places", "mode", "arene", "regle", "txt", "attente", "manche", "retour"]:
			if g.randf() < 0.6: d[k] = chose()
		if g.randf() < 0.3: d["v"] = Canal.VERSION
		s._recu(50 + g.randi() % 9, PackedByteArray([1]) + (var_to_bytes(d) if i % 5 else abime(var_to_bytes(d))))
	dit(s.hote and s.places.size() == 6 and s.humains().size() <= 6, "salon abîmé")
	for p in s.humains(): dit(Donnees.HEROS.has(p.heros) and p.hab >= 0 and p.hab < 3 and p.nom.length() <= 14, "fiche douteuse %s" % p)
	Salon.quitter()
	await get_tree().create_timer(1.5).timeout
	# 3. le salon, côté invité
	var v := Salon.rejoindre(self, "ABCDEF")
	await get_tree().process_frame
	var etat := {"q": "etat", "mode": "noix", "arene": "lagon", "rapide": false, "attente": 3.0, "manche": 1, "places": [{"id": 9, "nom": "Zo", "heros": "pic", "hab": 0, "pret": true, "jeton": "abc", "lien": 3}, {}, {}, {}, {}, {}]}
	v._recu(9, PackedByteArray([1]) + var_to_bytes(etat))
	dit(v._hote_id == 9, "le bon hôte n'est pas reconnu")
	for i in n * 2:
		var d := etat.duplicate(true)
		for k in ["mode", "arene", "rapide", "attente", "manche", "places"]:
			if g.randf() < 0.3: d[k] = chose()
		if g.randf() < 0.3 and d.places is Array and d.places.size() == 6: d.places[g.randi() % 6] = chose()
		v._recu(9, PackedByteArray([1]) + var_to_bytes(d))
		v._recu(9, PackedByteArray([1]) + var_to_bytes({"q": "lance", "regle": chose()}))
		v._recu(9, PackedByteArray([1]) + var_to_bytes({"q": "bulle", "i": chose(), "e": chose()}))
	dit(v.places.size() == 6, "places de l'invité abîmées")
	var h := v.places.duplicate(true)
	v._recu(33, PackedByteArray([1]) + var_to_bytes({"q": "etat", "mode": "brume", "arene": "lagon", "places": [{}, {}, {}, {}, {}, {}]}))
	dit(v.places == h, "un autre que l'hôte a changé le salon")
	Salon.quitter()
	# 4. la partie : paquets vrais, puis abîmés, chez l'hôte et chez l'invité
	var cs: Array[Combat] = []
	var ls: Array[Lien] = []
	var vus: Array = []
	for r in [0, 3]:
		var f: Array = []
		for i in 6: f.append({"id": Donnees.ORDRE[16 + i], "nom": "J%d" % i, "niveau": 5, "adresse": 0.6, "vrai": i in [0, 3], "humain": i == r})
		var c := Combat.new()
		add_child(c)
		c.set_process(false)
		c.prepare({"mode": "couronnes", "arene": "lagon", "equipes": [f.slice(0, 3), f.slice(3)], "visuel": false, "graine": 5, "duree": 60.0})
		var li := Lien.new()
		li.brancher(c, r == 0, r, func(_d: int, b: PackedByteArray, _fi: bool):
			vus.append([r, b])
			if ls.size() == 2: ls[1 if r == 0 else 0].recoit(r, b))
		li.retard = func(_i): return 0.05
		cs.append(c)
		ls.append(li)
	for k in 900:
		for q in 2:
			ls[q].avance(1.0 / 60.0)
			if k % 40 == 0: ls[q].veut = Vector2.from_angle(g.randf() * TAU)
		if k % 200 == 0: ls[0]._envoie_etat(3)
	dit(cs[1].temps > 5.0 or cs[1].phase == "jeu", "la partie d'essai n'a pas démarré (%s)" % cs[1].phase)
	var avant := JSON.stringify([cs[0].score, cs[0].acteurs.map(func(x): return [x.pos, x.pv])])
	for i in n * 4: ls[0].recoit(-1, brut(2 + g.randi() % 60))
	dit(avant == JSON.stringify([cs[0].score, cs[0].acteurs.map(func(x): return [x.pos, x.pv])]), "un inconnu a changé la partie")
	var lot := vus.duplicate()
	for i in n * 4:
		var x: Array = lot[g.randi() % lot.size()]
		ls[1 if x[0] == 0 else 0].recoit(x[0], abime(x[1]))
		if i % 8 == 0:
			for q in 2: ls[q].avance(1.0 / 60.0)
	for k in 600:
		for q in 2: ls[q].avance(1.0 / 60.0)
	dit(cs[0].acteurs.all(func(x): return x.pos.is_finite() and is_finite(x.pv)), "l'hôte a des positions folles")
	# 5. un état entier abîmé
	var e := Etat.prend(cs[0])
	var refus := 0
	for i in n:
		if not Etat.pose(cs[1], abime(e)): refus += 1
		if i % 10 == 0: Etat.pose(cs[1], e); cs[1].avancer(1.0 / 30.0)
	for i in 60: Etat.pose(cs[1], brut(g.randi() % 4000))
	dit(Etat.pose(cs[1], e), "un bon état est refusé après les mauvais")
	print("FAUX : %d bons, %d ratés, %d états abîmés refusés sur %d" % [bon, rat, refus, n])
	get_tree().quit()
