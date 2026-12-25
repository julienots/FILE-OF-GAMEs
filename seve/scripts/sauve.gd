extends Node
## Profil du joueur, enregistré en double pour survivre à une coupure.

const CHEMIN := "user://profil.json"
signal change
var p: Dictionary
var jetable := false ## tests : rien n'est écrit

func _ready() -> void:
	charger()

func neuf() -> Dictionary:
	return {"version": 3, "nom": "Toi", "graines": 50, "petales": {}, "record_petales": 0, "chemin": 0, "heros": ["braise", "pic", "mousse"], "niveaux": {}, "habillages": {"braise": [0], "pic": [0], "mousse": [0]}, "porte": {},
		"choix": "braise", "mode": "floraison", "chapitre": 0, "entraine": false, "nuit_record": 0, "parties": 0, "victoires": 0, "serie": 0, "quetes": [], "jour": "",
		"ambre": 20, "cosses": [1, 0, 0], "garantie": 0, "garantie_m": 0, "vers_cosse": 0, "emotes": Saison.EMOTES_BASE.duplicate(), "roue": Saison.EMOTES_BASE.duplicate(), "titre": "", "titres": [], "compte": {}, "succes": {},
		"saison": 0, "points": 0, "or": false, "pris": [], "pris_or": [], "cadeau_jour": 0, "cadeau_n": 0, "boutique_jour": 0, "offres": [], "premier": 0, "boutique_pris": [], "victoire_jour": 0,
		"habitues": {}, "courrier": [], "modes_jour": [], "vus": [], "icone": "braise", "mode_jour": 0, "reprise": {},
		"reglages": {"musique": 0.8, "effets": 1.0, "vibration": true, "qualite": 1, "secousse": true, "gaucher": false, "auto_qualite": true}}

func charger() -> void:
	p = neuf()
	for f: String in [CHEMIN, CHEMIN + ".bak"]:
		if not FileAccess.file_exists(f): continue
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(f)) != OK or typeof(j.data) != TYPE_DICTIONARY: continue
		_fusion(p, j.data)
		break
	var avant := int(p.version)
	if avant < 3: p.chemin = clampi(p.chemin, 0, Donnees.CHEMIN.size()) # rang dans l'ancien chemin
	_assainir()
	if avant < 2: _passe_en_deux()
	if avant < 3: _passe_en_trois()
	verifier_jour()

## Une partie de la 1.0 garde tout, et reçoit de quoi découvrir la suite.
func _passe_en_deux() -> void:
	p.version = 2
	p.ambre = 60
	p.cosses = [2, 1, 1]
	p.compte = {"parties": p.parties, "victoires": p.victoires, "nuit": p.nuit_record, "chapitre": p.chapitre, "heros": p.heros.size()}
	p.icone = p.choix
	ecrit_courrier("", "La forêt s'est réveillée. Tes héros, tes graines et tes pétales sont là. On t'a laissé quatre cosses et un peu d'ambre.")

## Treize héros de plus : ceux qui se sont glissés sur le chemin déjà parcouru sont offerts.
func _passe_en_trois() -> void:
	p.version = 3
	var vieux: Array = Donnees.CHEMIN.filter(func(x): return x[0] <= 9600 and not (x[1] == "heros" and Donnees.NOUVEAUX.has(x[2])))
	var fait: int = mini(p.chemin, vieux.size())
	var seuil: int = vieux[fait - 1][0] if fait > 0 else 0
	p.chemin = 0
	var recus: Array = []
	while p.chemin < Donnees.CHEMIN.size() and Donnees.CHEMIN[p.chemin][0] <= seuil:
		var x: Array = Donnees.CHEMIN[p.chemin]
		if x[1] == "heros" and Donnees.NOUVEAUX.has(x[2]) and not possede(x[2]):
			debloque(x[2])
			recus.append(Donnees.nom(x[2]))
		p.chemin += 1
	p.cosses[2] += 1
	ecrit_courrier("", "Treize inconnus ont passé la lisière, dont trois qu'on croyait inventés. %sOn t'a mis une cosse royale de côté. Et la porte En ligne est ouverte." % ("" if recus.is_empty() else "%s t'attend%s déjà. " % [", ".join(recus), "ent" if recus.size() > 1 else ""]))

func _fusion(base: Dictionary, lu: Dictionary) -> void:
	for k: String in lu:
		if not base.has(k): continue
		var a = base[k]
		var b = lu[k]
		if typeof(a) == TYPE_DICTIONARY:
			if typeof(b) != TYPE_DICTIONARY: continue
			if k == "reglages": _fusion(a, b)
			else: base[k] = b
		elif typeof(a) == TYPE_INT and typeof(b) in [TYPE_FLOAT, TYPE_INT]: base[k] = int(b)
		elif typeof(a) == typeof(b): base[k] = b

func _assainir() -> void:
	p.graines = maxi(0, p.graines)
	p.chapitre = clampi(p.chapitre, 0, Donnees.CHAPITRES.size())
	p.chemin = clampi(p.chemin, 0, Donnees.CHEMIN.size())
	var h: Array = []
	for id in ["braise", "pic", "mousse"] + Array(p.heros):
		if typeof(id) == TYPE_STRING and Donnees.HEROS.has(id) and not h.has(id): h.append(id)
	p.heros = h
	if not h.has(p.choix): p.choix = "braise"
	for d: String in ["petales", "niveaux", "porte"]:
		var net := {}
		for k in p[d]:
			if Donnees.HEROS.has(k) and typeof(p[d][k]) in [TYPE_INT, TYPE_FLOAT]: net[k] = maxi(0, int(p[d][k]))
		p[d] = net
	for id: String in h:
		var l: Array = [0]
		if typeof(p.habillages.get(id)) == TYPE_ARRAY:
			for x in p.habillages[id]:
				if typeof(x) in [TYPE_INT, TYPE_FLOAT] and int(x) in [1, 2] and not l.has(int(x)): l.append(int(x))
		p.habillages[id] = l
		if not l.has(int(p.porte.get(id, 0))): p.porte[id] = 0
	if not Donnees.MODES.has(p.mode): p.mode = "floraison"
	p.ambre = maxi(0, p.ambre)
	var co: Array = []
	for i in 3: co.append(maxi(0, int(p.cosses[i])) if i < p.cosses.size() and typeof(p.cosses[i]) in [TYPE_INT, TYPE_FLOAT] else 0)
	p.cosses = co
	for k: String in ["emotes", "roue"]:
		var l: Array = []
		for x in (Saison.EMOTES_BASE if k == "emotes" else []) + Array(p[k]):
			if typeof(x) == TYPE_STRING and Saison.EMOTES.has(x) and not l.has(x): l.append(x)
		p[k] = l
	p.roue = p.roue.filter(func(x): return p.emotes.has(x)).slice(0, Saison.BULLES)
	if p.roue.is_empty(): p.roue = Saison.EMOTES_BASE.duplicate()
	p.reglages.qualite = clampi(int(p.reglages.qualite), 0, 2)
	p.offres = p.offres.map(Saison.offre)
	if p.offres.size() != 4 or p.offres.has([]): p.offres = []
	p.vus = p.vus.filter(func(x): return typeof(x) == TYPE_STRING)
	p.modes_jour = p.modes_jour.filter(func(x): return typeof(x) == TYPE_STRING)
	p.titres = p.titres.filter(func(x): return typeof(x) == TYPE_STRING and Saison.TITRES.has(x))
	if not p.titres.has(p.titre): p.titre = ""
	for k: String in ["pris", "pris_or", "boutique_pris"]:
		var l: Array = []
		for x in p[k]:
			if typeof(x) in [TYPE_INT, TYPE_FLOAT]: l.append(int(x))
		p[k] = l
	for k: String in ["compte", "succes"]:
		var net := {}
		for x in p[k]:
			if typeof(p[k][x]) in [TYPE_INT, TYPE_FLOAT]: net[x] = int(p[k][x])
		p[k] = net
	var hb := {}
	for x in p.habitues:
		if Habitues.TOUS.has(x) and typeof(p.habitues[x]) == TYPE_DICTIONARY:
			hb[x] = {}
			for c: String in ["avec", "gagne", "contre", "perdu"]: hb[x][c] = int(p.habitues[x].get(c, 0))
	p.habitues = hb
	p.courrier = p.courrier.filter(func(x): return typeof(x) == TYPE_DICTIONARY and x.has_all(["de", "txt", "lu"]))
	if not Donnees.HEROS.has(p.icone): p.icone = p.choix
	var q: Array = []
	for x in p.quetes:
		if typeof(x) == TYPE_DICTIONARY and x.has_all(["id", "n", "fait", "pris", "gain"]): q.append({"id": str(x.id), "n": int(x.n), "fait": int(x.fait), "pris": bool(x.pris), "gain": int(x.gain)})
	p.quetes = q

func sauver() -> void:
	change.emit()
	if jetable: return
	var t := JSON.stringify(p)
	var f := FileAccess.open(CHEMIN + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(t)
	f.close()
	var d := DirAccess.open("user://")
	if FileAccess.file_exists(CHEMIN):
		if FileAccess.file_exists(CHEMIN + ".bak"): d.remove("profil.json.bak")
		d.rename("profil.json", "profil.json.bak")
	d.rename("profil.json.tmp", "profil.json")

func verifier_jour() -> void:
	verifier_saison()
	if p.premier == 0: p.premier = Saison.jour()
	var j := Time.get_date_string_from_system()
	if p.jour == j and p.quetes.size() == 3: return
	p.jour = j
	# une quête finie hier est payée même si on a oublié de la prendre
	var du := 0
	for q in p.quetes:
		if q.fait >= q.n and not q.pris: du += q.gain
	if du > 0:
		p.graines += du
		ecrit_courrier("", "Tu avais fini des quêtes sans passer les prendre. Voilà tes %d graines." % du)
	p.modes_jour = []
	_nouvelles()
	var r := RandomNumberGenerator.new()
	r.seed = hash(j)
	var l := Donnees.QUETES.duplicate()
	p.quetes = []
	for i in 3:
		var q: Dictionary = l.pop_at(r.randi() % l.size())
		p.quetes.append({"id": q.id, "n": q.n[r.randi() % 2], "fait": 0, "pris": false, "gain": q.gain})
	sauver()

func quete_txt(q: Dictionary) -> String:
	for d in Donnees.QUETES:
		if d.id == q.id: return d.txt % q.n
	return ""

func avance_quete(id: String, n := 1) -> void:
	for q in p.quetes:
		if q.id == id and not q.pris: q.fait = mini(q.n, q.fait + n)

func quetes_pretes() -> int:
	var n := 0
	for q in p.quetes:
		if q.fait >= q.n and not q.pris: n += 1
	return n

func total() -> int:
	var t := 0
	for k in p.petales: t += int(p.petales[k])
	return t

func petales(id: String) -> int: return int(p.petales.get(id, 0))
func niveau(id: String) -> int: return clampi(int(p.niveaux.get(id, 1)), 1, Donnees.NIVEAU_MAX)
func porte(id: String) -> int: return int(p.porte.get(id, 0))
func possede(id: String) -> bool: return p.heros.has(id)

func ajoute_petales(id: String, n: int) -> void:
	p.petales[id] = maxi(0, petales(id) + n)
	p.record_petales = maxi(p.record_petales, total())

## Paliers du chemin atteints et pas encore encaissés
func paliers_prets() -> int:
	var n := 0
	for i in range(p.chemin, Donnees.CHEMIN.size()):
		if p.record_petales >= Donnees.CHEMIN[i][0]: n += 1
		else: break
	return n

func prendre_palier() -> Array:
	if paliers_prets() == 0: return []
	var r: Array = Donnees.CHEMIN[p.chemin]
	p.chemin += 1
	var d := donne(r[1], r[2])
	sauver()
	return [r[0]] + d

## Donne une récompense. Renvoie [genre, valeur] de ce qui a vraiment été reçu, plus la valeur d'origine si c'était un doublon.
func donne(genre: String, v) -> Array:
	match genre:
		"graines": p.graines += int(v)
		"ambre": p.ambre += int(v)
		"cosse": p.cosses[int(v)] += 1
		"titre": if not p.titres.has(v): p.titres.append(v)
		"emote":
			if p.emotes.has(v):
				p.ambre += 10
				return ["ambre", 10, v]
			p.emotes.append(v)
			if p.roue.size() < Saison.BULLES: p.roue.append(v)
		"heros":
			if possede(v):
				var n: int = Donnees.RARETES[Donnees.HEROS[v].rarete].doublon
				p.ambre += n
				return ["ambre", n, v]
			debloque(v)
		"habillage":
			var a: PackedStringArray = str(v).split(":")
			if habille(a[0], int(a[1])):
				var n: int = Donnees.PRIX_HABILLAGE[int(a[1])] / 2
				p.graines += n
				return ["graines", n, v]
	return [genre, v]

func paie(monnaie: String, n: int) -> bool:
	if p[monnaie] < n: return false
	p[monnaie] -= n
	return true

# ------------------------------------------------------------ cosses surprises

## Ouvre une cosse du stock : liste de [genre, valeur, (origine si doublon)].
func ouvre_cosse(k: int) -> Array:
	if p.cosses[k] < 1: return []
	p.cosses[k] -= 1
	var s: Dictionary = Saison.COSSES[k]
	var l: Array = [donne("graines", snappedi(randi_range(s.grain[0], s.grain[1]), 5))]
	p.garantie += s.points
	p.garantie_m += s.points
	for i in int(s.tirages): l.append(_tirage(k))
	compte("cosses")
	# le plus beau pour la fin
	var rang := func(x: Array) -> int:
		if x[0] == "heros": return 10 + Donnees.RANGS.find(Donnees.HEROS[x[1]].rarete)
		return {"graines": 0, "ambre": 1, "emote": 2, "habillage": 3}.get(x[0], 0)
	l.sort_custom(func(a, b): return rang.call(a) < rang.call(b))
	sauver()
	return l

func _tirage(k: int) -> Array:
	var c: Dictionary = Saison.CHANCES[k]
	var r := randf() * 100.0
	if p.garantie_m >= Saison.GARANTIE_M: r = -1.0
	elif p.garantie >= Saison.GARANTIE: r = float(c.mythique)
	for x: String in ["mythique", "legendaire", "epique", "rare"]:
		if r < float(c[x]):
			if x == "legendaire": p.garantie = 0
			if x == "mythique": p.garantie_m = 0
			var tous: Array = Donnees.ORDRE.filter(func(h): return Donnees.HEROS[h].rarete == x)
			var neufs: Array = tous.filter(func(h): return not possede(h))
			return donne("heros", (neufs if neufs.size() else tous).pick_random())
		r -= float(c[x])
	if r < float(c.habillage):
		var l: Array = []
		for id: String in p.heros:
			for h in [1, 2]:
				if not p.habillages[id].has(h): l.append("%s:%d" % [id, h])
		if l.size(): return donne("habillage", l.pick_random())
		return donne("graines", 150)
	r -= float(c.habillage)
	if r < float(c.emote):
		var l: Array = Saison.EMOTES.keys().filter(func(x): return not p.emotes.has(x))
		if l.size(): return donne("emote", l.pick_random())
	return donne("ambre", randi_range(Saison.AMBRE_TIRAGE[k][0], Saison.AMBRE_TIRAGE[k][1]))

# ------------------------------------------------------------ passe

func verifier_saison() -> void:
	var n := Saison.numero()
	if p.saison == n: return
	if p.saison > n: # horloge remise en arrière : on garde tout
		p.saison = n
		return
	if p.saison > 0 and p.points > 0:
		# ce qui n'avait pas été pris n'est pas perdu
		var nb := 0
		for i in palier_atteint():
			if not p.pris.has(i): donne.callv(Saison.palier(p.saison, i, false)); nb += 1
			if p.or and not p.pris_or.has(i): donne.callv(Saison.palier(p.saison, i, true)); nb += 1
		if nb > 0: ecrit_courrier("", "La saison « %s » est finie. %s dans ta besace." % [Saison.nom(p.saison), "La récompense que tu avais laissée est" if nb == 1 else "Les %d récompenses que tu avais laissées sont" % nb])
	p.saison = n
	p.points = 0
	p.or = false
	p.pris = []
	p.pris_or = []

func palier_atteint() -> int: return mini(Saison.PALIERS, int(p.points) / Saison.COUT_PALIER)
func passe_prets() -> int:
	var n := 0
	for i in palier_atteint():
		if not p.pris.has(i): n += 1
		if p.or and not p.pris_or.has(i): n += 1
	return n

func prend_passe(i: int, or_: bool) -> Array:
	var l: Array = p.pris_or if or_ else p.pris
	if i >= palier_atteint() or l.has(i) or (or_ and not p.or): return []
	l.append(i)
	var d: Array = donne.callv(Saison.palier(p.saison, i, or_))
	sauver()
	return d

# ------------------------------------------------------------ compteurs, succès, cadeaux

func compte(id: String, n := 1) -> void: p.compte[id] = int(p.compte.get(id, 0)) + n
func compteur(id: String) -> int:
	match id:
		"heros": return p.heros.size()
		"nuit": return p.nuit_record
		"chapitre": return p.chapitre
	return int(p.compte.get(id, 0))
func succes_prets() -> int:
	var n := 0
	for s in Saison.SUCCES:
		var k := int(p.succes.get(s.id, 0))
		if k < 3 and compteur(s.id) >= s.n[k]: n += 1
	return n
func prend_succes(s: Dictionary) -> Array:
	var k := int(p.succes.get(s.id, 0))
	if k >= 3 or compteur(s.id) < s.n[k]: return []
	p.succes[s.id] = k + 1
	var l: Array = [donne("ambre", Saison.GAIN_SUCCES[k])]
	if k == 2: l.append(donne("titre", s.titre))
	sauver()
	return l

func cadeau_pret() -> bool: return p.cadeau_jour != Saison.jour()
func prend_cadeau() -> Array:
	if not cadeau_pret(): return []
	p.cadeau_jour = Saison.jour()
	var c: Array = Saison.CADEAUX[p.cadeau_n % 7]
	p.cadeau_n += 1
	var d := donne(c[0], c[1])
	sauver()
	return d

## Les offres du jour, tirées une fois et gardées jusqu'au lendemain.
func offres() -> Array:
	if p.boutique_jour != Saison.jour() or p.offres.is_empty():
		p.offres = Saison.boutique(Saison.jour())
		if p.boutique_jour != Saison.jour(): p.boutique_pris = []
		p.boutique_jour = Saison.jour()
		sauver()
	return p.offres
func offre_prise(i: int) -> bool:
	if p.boutique_pris.has(i): return true
	var o: Array = offres()[i]
	match o[0]:
		"heros": return possede(o[1])
		"emote": return p.emotes.has(o[1])
		"habillage":
			var a := str(o[1]).split(":")
			return p.habillages.get(a[0], []).has(int(a[1]))
	return false
func prend_offre(i: int) -> Array:
	var o: Array = offres()[i]
	if offre_prise(i) or not paie(o[2], o[3]): return []
	p.boutique_pris.append(i)
	var d := donne(o[0], o[1])
	sauver()
	return d

# ------------------------------------------------------------ habitués et courrier

func note_habitue(h: String, avec: bool, gagne: bool) -> void:
	if not Habitues.TOUS.has(h): return
	if not p.habitues.has(h): p.habitues[h] = {"avec": 0, "gagne": 0, "contre": 0, "perdu": 0}
	var x: Dictionary = p.habitues[h]
	if avec:
		x.avec += 1
		if gagne: x.gagne += 1
	else:
		x.contre += 1
		if not gagne: x.perdu += 1

func ecrit_courrier(de: String, txt: String) -> void:
	p.courrier.push_front({"de": de, "txt": txt, "lu": false})
	while p.courrier.size() > 24: p.courrier.pop_back()

func non_lus() -> int: return p.courrier.filter(func(x): return not x.lu).size()

func petales_habitue(h: String) -> int:
	var x: Dictionary = p.habitues.get(h, {})
	return Habitues.petales(h, clampi(Saison.jour() - int(p.premier) + 8, 0, 400), int(x.get("perdu", 0)) + int(x.get("gagne", 0)))

## Un mot des habitués, chaque matin.
func _nouvelles() -> void:
	if p.parties < 2: return
	var r := RandomNumberGenerator.new()
	r.seed = hash(Saison.jour())
	var l: Array = p.habitues.keys()
	if l.size():
		l.sort()
		var h: String = l[r.randi() % l.size()]
		var x: Dictionary = p.habitues[h]
		if x.perdu > 0 and x.perdu >= x.contre - x.perdu and x.contre > 0: ecrit_courrier(h, ["Déjà %d fois que je te bats. Entraîne-toi, je t'attends." % x.perdu, "Je suis aux %s toute la journée. Viens prendre ta revanche." % ["ruines", "bords du marais", "cerisiers", "rochers du canyon"][r.randi() % 4]][r.randi() % 2])
		elif x.gagne > 1: ecrit_courrier(h, ["On a gagné %d fois ensemble. On remet ça ?" % x.gagne, "Bonne équipe, toi et moi. Je garde la place à ta gauche."][r.randi() % 2])
		else: ecrit_courrier(h, ["Je t'ai vu jouer hier. Pas mal, le coup dans les herbes.", "Il y a du monde au Lagon ce matin.", "Quelqu'un a encore nourri l'escargot. Il ne passe plus la porte."][r.randi() % 3])

func debloque(id: String) -> void:
	if not p.heros.has(id): p.heros.append(id)
	if not p.habillages.has(id): p.habillages[id] = [0]

## Ajoute un habillage. Vrai s'il était déjà là.
func habille(id: String, n: int) -> bool:
	if not p.habillages.has(id): p.habillages[id] = [0]
	if p.habillages[id].has(n): return true
	p.habillages[id].append(n)
	return false

func acheter_niveau(id: String) -> bool:
	var n := niveau(id)
	if n >= Donnees.NIVEAU_MAX or p.graines < Donnees.PRIX_NIVEAU[n + 1]: return false
	p.graines -= Donnees.PRIX_NIVEAU[n + 1]
	p.niveaux[id] = n + 1
	sauver()
	return true

func acheter_habillage(id: String, n: int) -> bool:
	if p.habillages[id].has(n) or p.graines < Donnees.PRIX_HABILLAGE[n]: return false
	p.graines -= Donnees.PRIX_HABILLAGE[n]
	p.habillages[id].append(n)
	p.porte[id] = n
	sauver()
	return true

func reglage(k: String): return p.reglages[k]
func vibre(ms: int) -> void:
	if p.reglages.vibration: Input.vibrate_handheld(ms)
