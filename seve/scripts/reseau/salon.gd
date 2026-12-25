class_name Salon extends Node
## Six places, un hôte. Qui joue quoi, dans quel camp, sur quelle arène ; puis la partie et le retour au salon.

signal change ## l'affichage du salon doit se refaire
signal arrive(nom: String)
signal parti(nom: String)
signal refuse(txt: String) ## l'entrée a échoué, ou le salon a fermé
signal lance(regle: Dictionary)
signal depart ## tout le monde a chargé

const NIVEAU := 5 ## en ligne, tous les héros jouent au même niveau
const RAPIDE := "seve/v%d/rapide" % Canal.VERSION
const MODES := ["floraison", "noix", "escargot", "cercle", "couronnes", "brume", "nuit"]
const REFUS := {"version": "Vos versions de Sève sont différentes. Mettez le jeu à jour tous les deux.", "commence": "La partie a déjà commencé. Réessaie dans un instant.", "complet": "Ce salon est complet.",
	"trois": "La Nuit blanche se joue à trois.", "sorti": "L'hôte t'a fait sortir du salon."}
static var actif: Salon

var canal: Canal
var hote := false
var code := ""
var rapide := false
var etat := "cherche" ## cherche, salon, charge, jeu, ferme
var mode := "floraison"
var arene := ""
var places: Array = [{}, {}, {}, {}, {}, {}] ## {id, nom, heros, hab, pret, jeton, lien}
var jeton := ""
var lien: Lien
var regle := {}
var manche := 0
var attente := 0.0 ## partie rapide : temps avant le coup d'envoi
var _t := 0.0
var _charges := {}
var _t_charge := 0.0
var _t_etat := 0.0
var _t_bonjour := 0.0
var _hote_id := 0
var _cri := PacketPeerUDP.new() ## recherche des salons du Wi-Fi
var _t_cri := 0.0
var _reprise := false
var _fermeture := -1.0
var derniers: Array = [] ## bulles reçues au salon

# ------------------------------------------------------------ entrer, sortir

static func quitter() -> void:
	if actif and is_instance_valid(actif): actif.part()
	actif = null

static func _nouveau(parent: Node) -> Salon:
	quitter()
	var s := Salon.new()
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(s)
	actif = s
	s.canal = Canal.new()
	s.add_child(s.canal)
	s.canal.recu.connect(s._recu)
	s.canal.inconnu.connect(s._on_m_a_oublie)
	return s

static func creer(parent: Node, c := "", m := "floraison", vite := false) -> Salon:
	var s := _nouveau(parent)
	s.hote = true
	s.jeton = Canal._hasard.generate_random_bytes(8).hex_encode()
	s.rapide = vite
	s.mode = m
	s.arene = Rencontre.arene_du_moment(m)
	s.code = c if c != "" else Canal.code_neuf()
	s.etat = "salon"
	s.canal.ouvrir(s.code, true)
	s.places[0] = s.ma_fiche()
	s.places[0]["id"] = s.canal.moi
	s.places[0]["pret"] = true
	s._montre_voisins()
	return s

static func rejoindre(parent: Node, c: String, voisin := {}, vite := false) -> Salon:
	var s := _nouveau(parent)
	s.code = c
	s.rapide = vite
	s.canal.ouvrir(c, false)
	if not voisin.is_empty(): s.canal.connais(voisin.ip, voisin.port)
	return s

## Revenir dans une partie d'où le téléphone a décroché.
static func reprendre(parent: Node) -> Salon:
	var r: Dictionary = Sauve.p.get("reprise", {})
	if not r.has("code"): return null
	var s := rejoindre(parent, str(r.code), {"ip": str(r.ip), "port": int(r.port)} if r.has("ip") else {})
	s.jeton = str(r.jeton)
	s._reprise = true
	return s

static func peut_reprendre() -> bool:
	var r: Dictionary = Sauve.p.get("reprise", {})
	return r.has("code") and absf(Time.get_unix_time_from_system() - float(r.get("quand", 0.0))) < 240.0

func _ready() -> void:
	_cri.bind(0)
	_cri.set_broadcast_enabled(true)

func part() -> void:
	if etat == "ferme": return
	if lien: lien._env(-1, PackedByteArray([81, 0]), true)
	_tous({"q": "adieu"})
	etat = "ferme"
	lien = null
	_plus_de_reprise()
	_fermeture = 1.2 # le temps que l'adieu arrive

func _plus_de_reprise() -> void:
	if Sauve.p.get("reprise", {}).is_empty(): return
	Sauve.p["reprise"] = {}
	Sauve.sauver()

## Trop longtemps sans nouvelles de moi : ma place est partie, j'en redemande une.
var _retrouve := false
func _on_m_a_oublie() -> void:
	if hote or etat != "salon": return
	etat = "cherche"
	jeton = ""
	_hote_id = 0
	_t = 0.0
	_t_bonjour = 0.0
	_retrouve = true
	canal.recommence()
	change.emit()

func ma_fiche() -> Dictionary:
	var h: String = Sauve.p.choix
	return {"id": canal.moi, "nom": nom_propre(Sauve.p.nom), "heros": h, "hab": Sauve.porte(h), "pret": false, "jeton": jeton, "lien": 0}

static func nom_propre(s: String) -> String:
	var r := ""
	for x in s.strip_edges().left(24):
		if x.to_lower() != x.to_upper() or x in "0123456789 -_.'": r += x
	r = r.strip_edges().left(14)
	var plat := ""
	for x in r.to_lower().replace("0", "o").replace("1", "i").replace("3", "e").replace("4", "a").replace("5", "s"):
		if x >= "a" and x <= "z" or x in "éèêàçùîïôû": plat += {"é": "e", "è": "e", "ê": "e", "à": "a", "ç": "c", "ù": "u", "î": "i", "ï": "i", "ô": "o", "û": "u"}.get(x, x)
	for m in ["merde", "putain", "encul", "connard", "connasse", "salope", "niqu", "batard", "pute", "pedo", "nazi", "hitler", "negr", "nigg", "fuck", "bitch", "pd", "tapette", "gouine", "bougnoul", "youpin", "viol", "penis", "bite", "chatte"]:
		if (m in ["pd", "viol", "bite", "pute", "chatte"] and plat == m) or (not (m in ["pd", "viol", "bite", "pute", "chatte"]) and plat.contains(m)): return "Pousse"
	return r if r.length() > 0 else "Pousse"

# ------------------------------------------------------------ lire le salon

func nb() -> int: return 3 if mode == "nuit" else 6
func humains() -> Array: return places.filter(func(p): return not p.is_empty())
func ma_place() -> int:
	if jeton == "": return -1
	for i in 6:
		if places[i].get("jeton", "") == jeton: return i
	return -1
func tous_prets() -> bool: return humains().all(func(p): return p.pret)
func est_hote(i: int) -> bool: return places[i].get("id", -1) == (canal.moi if hote else _hote_id)
func duree_lien() -> float: return canal.rtt(_hote_id)

# ------------------------------------------------------------ agir

func change_heros() -> void:
	var i := ma_place()
	if i < 0: return
	var f := ma_fiche()
	f.pret = hote or false
	if hote:
		for k in ["heros", "hab", "nom"]: places[i][k] = f[k]
		_publie()
	else: _hote({"q": "fiche", "nom": f.nom, "heros": f.heros, "hab": f.hab})

func dit_pret(v: bool) -> void:
	if hote: return
	_hote({"q": "pret", "v": v})

func vers_place(i: int) -> void:
	if hote: _deplace(ma_place(), i)
	else: _hote({"q": "place", "i": i})

func regle_mode(m: String, a := "") -> void:
	if not hote or not (m in MODES): return
	mode = m
	arene = a if a != "" and Donnees.ARENES.has(a) and (m == "nuit") == (a == "chene") else Rencontre.arene_du_moment(m)
	if m == "nuit":
		# trois places seulement : on se serre
		var l := humains()
		for i in range(3, l.size()):
			_un(l[i].id, {"q": "refus", "r": "trois"})
			canal.congedie(l[i].id)
		l = l.slice(0, 3)
		places = [{}, {}, {}, {}, {}, {}]
		for i in l.size(): places[i] = l[i]
	for p in places:
		if not p.is_empty() and p.id != canal.moi: p.pret = false
	_publie()

func exclut(i: int) -> void:
	if not hote or places[i].is_empty() or places[i].id == canal.moi: return
	_un(places[i].id, {"q": "refus", "r": "sorti"})
	canal.congedie(places[i].id)
	_sort_place(i)

func _deplace(de: int, a: int) -> void:
	if de < 0 or a < 0 or a >= nb() or not places[a].is_empty(): return
	places[a] = places[de]
	places[de] = {}
	_publie()

func _sort_place(i: int) -> void:
	var n: String = places[i].nom
	places[i] = {}
	parti.emit(n)
	_publie()

# ------------------------------------------------------------ messages

func _un(id: int, d: Dictionary) -> void: canal.envoie(id, PackedByteArray([1]) + var_to_bytes(d), true, d.q if d.q in ["etat", "bulle"] else "")
func _hote(d: Dictionary) -> void:
	if _hote_id: _un(_hote_id, d)
func _tous(d: Dictionary) -> void:
	if hote:
		for p in places:
			if not p.is_empty() and p.id != canal.moi and p.jeton != "parti" and (d.q != "etat" or canal.silence(p.id) < 10.0): _un(p.id, d)
	else: _hote(d)

func _publie() -> void:
	if not hote: return
	_t_etat = 2.0
	_montre_voisins()
	_tous(_etat())
	change.emit()

func _etat() -> Dictionary:
	return {"q": "etat", "mode": mode, "arene": arene, "rapide": rapide, "attente": attente, "manche": manche,
		"places": places.map(func(p): return {} if p.is_empty() else {"id": p.id, "nom": p.nom, "heros": p.heros, "hab": p.hab, "pret": p.pret, "jeton": p.jeton.sha256_text().left(16) , "lien": p.lien})}

func _montre_voisins() -> void:
	canal.infos = {"nom": places[0].get("nom", "") if ma_place() < 0 else places[ma_place()].nom, "n": humains().size(), "mode": mode} if hote and not rapide and etat == "salon" and humains().size() < nb() else {}

func _recu(id: int, b: PackedByteArray) -> void:
	if b.size() < 2 or etat == "ferme": return
	if b[0] != 1:
		# seul l'hôte dicte la partie : les gestes d'un autre invité ne nous regardent pas
		if lien and (hote or id == _hote_id): lien.recoit(rang_de(id), b)
		return
	if b.size() > 12000: return
	var d = bytes_to_var(b.slice(1))
	if not d is Dictionary or not d.get("q") is String: return
	if hote: _recu_hote(id, d)
	else: _recu_invite(id, d)

func rang_de(id: int) -> int:
	if not hote: return 0
	for i in 6:
		if places[i].get("id", 0) == id: return i
	return -1

func _heros_sur(h, k) -> Array:
	var x: String = h if h is String and Donnees.HEROS.has(h) else "braise"
	return [x, clampi(k, 0, Donnees.HABILLAGES[x].size() - 1) if k is int else 0]

func _recu_hote(id: int, d: Dictionary) -> void:
	var i := -1
	for k in 6:
		if places[k].get("id", 0) == id: i = k
	match d.q:
		"bonjour":
			if i >= 0: return # répété : il n'avait pas encore reçu la réponse
			if not d.get("v") is int or d.v != Canal.VERSION:
				_ecarte(id, "version")
				return
			# quelqu'un qui revient
			for k in 6:
				if d.get("preuve") is String and not places[k].is_empty() and places[k].id != canal.moi and places[k].jeton != "parti" and d.preuve == Canal.preuve(places[k].jeton, id, canal.pub_de(id)):
					canal.oublie(places[k].id)
					places[k].id = id
					_un(id, _etat())
					if etat in ["jeu", "charge"]:
						_un(id, {"q": "lance", "regle": regle, "retour": true})
						if lien: lien.revient(k)
						_charges[id] = true
					change.emit()
					return
			if etat != "salon":
				_ecarte(id, "commence")
				return
			var libre := -1
			for k in ([0, 3, 1, 4, 2, 5] if mode != "nuit" else [0, 1, 2]):
				if places[k].is_empty(): libre = k; break
			if libre < 0:
				_ecarte(id, "complet")
				return
			var h := _heros_sur(d.get("heros"), d.get("hab"))
			places[libre] = {"id": id, "nom": nom_propre(d.nom) if d.get("nom") is String else "Pousse", "heros": h[0], "hab": h[1], "pret": rapide, "jeton": canal.jeton_de(id), "lien": 0}
			arrive.emit(places[libre].nom)
			if rapide: attente = minf(attente, 14.0) if humains().size() < nb() else 2.5
			_publie()
		"adieu":
			if i >= 0:
				canal.oublie(id)
				if etat == "salon": _sort_place(i)
				else:
					if lien: lien.recoit(i, PackedByteArray([81, 0]))
					places[i].jeton = "parti"
		"fiche":
			if i < 0 or etat != "salon": return
			var h := _heros_sur(d.get("heros"), d.get("hab"))
			places[i].heros = h[0]
			places[i].hab = h[1]
			if d.get("nom") is String: places[i].nom = nom_propre(d.nom)
			_publie()
		"pret":
			if i >= 0 and etat == "salon" and d.get("v") is bool:
				places[i].pret = d.v
				_publie()
		"place":
			if i >= 0 and etat == "salon" and d.get("i") is int: _deplace(i, clampi(d.i, 0, 5))
		"bulle":
			if i >= 0 and d.get("e") is String and Saison.EMOTES.has(d.e) and _t - float(_t_bulles.get(i, -9.0)) > 0.35:
				_t_bulles[i] = _t
				_bulle(i, d.e)
		"charge": if i >= 0: _charges[id] = true

var _t_bulles := {}
func _ecarte(id: int, r: String) -> void:
	_un(id, {"q": "refus", "r": r})
	canal.congedie(id)

func _bulle(i: int, e: String) -> void:
	derniers.append({"i": i, "e": e, "t": 0.0})
	if hote: _tous({"q": "bulle", "i": i, "e": e})
	change.emit()

func envoie_bulle(e: String) -> void:
	if hote: _bulle(ma_place(), e)
	else: _hote({"q": "bulle", "e": e})

func _recu_invite(id: int, d: Dictionary) -> void:
	if _hote_id and id != _hote_id: return
	match d.q:
		"refus":
			_echoue(REFUS.get(d.get("r"), "Entrée refusée."))
		"etat":
			if not (d.get("places") is Array and d.places.size() == 6 and d.get("mode") is String and MODES.has(d.mode) and d.get("arene") is String and Donnees.ARENES.has(d.arene)): return
			var l: Array = []
			# ma place porte l'empreinte de mon jeton : celui d'avant si je reviens, sinon le tout neuf
			if not d.places.any(func(p): return p is Dictionary and p.get("jeton") is String and p.jeton == jeton.sha256_text().left(16)): jeton = canal.jeton_de(id)
			var cle := jeton.sha256_text().left(16)
			for p in d.places:
				if not p is Dictionary: return
				if p.is_empty() or not (p.get("id") is int and p.get("nom") is String and p.get("pret") is bool and p.get("jeton") is String):
					l.append({})
					continue
				var h := _heros_sur(p.get("heros"), p.get("hab"))
				l.append({"id": p.id, "nom": nom_propre(p.nom), "heros": h[0], "hab": h[1], "pret": p.pret, "jeton": jeton if p.jeton == cle else p.jeton, "lien": clampi(p.lien, 0, 9999) if p.get("lien") is int else 0})
			var avant := places
			var premier := _hote_id == 0
			_hote_id = id
			places = l
			if not premier:
				for k in 6:
					if avant[k].is_empty() != l[k].is_empty() and etat == "salon":
						var n: String = (l[k] if avant[k].is_empty() else avant[k]).nom
						if not (avant if avant[k].is_empty() else l).any(func(p): return p.get("nom", "") == n): (arrive if avant[k].is_empty() else parti).emit(n)
			mode = d.mode
			arene = d.arene
			rapide = d.get("rapide") is bool and d.rapide
			attente = clampf(d.attente, 0.0, 60.0) if d.get("attente") is float else 0.0
			if d.get("manche") is int: manche = d.manche
			if etat == "cherche": etat = "salon"
			change.emit()
		"lance":
			var r := _regle_sure(d.get("regle"))
			if r.is_empty() or etat in ["jeu", "charge"] and not d.get("retour", false): return
			_hote_id = id
			regle = r
			if d.get("retour", false): r["retour"] = true
			_commence()
		"depart":
			if etat == "charge":
				etat = "jeu"
				depart.emit()
		"bulle":
			if d.get("i") is int and d.i >= 0 and d.i < 6 and d.get("e") is String and Saison.EMOTES.has(d.e): _bulle(d.i, d.e)
		"adieu":
			if lien: lien.recoit(0, PackedByteArray([81, 0]))
			else: _echoue("L'hôte a fermé le salon.")

func _echoue(txt: String) -> void:
	if etat == "ferme": return
	_plus_de_reprise()
	if lien: return
	etat = "ferme"
	_fermeture = 0.6
	if actif == self: actif = null
	refuse.emit(txt)

# ------------------------------------------------------------ la partie

func peut_lancer() -> bool: return hote and etat == "salon" and tous_prets()

func lance_partie() -> void:
	if not hote or etat != "salon": return
	manche += 1
	var f: Array = []
	var dif := clampf(Rencontre.difficulte(Sauve.p.choix) + 0.1, 0.35, 0.8)
	var l := Rencontre._invites(6, [])
	var pris := [[], []]
	for i in nb():
		if not places[i].is_empty(): pris[0 if mode == "brume" else i / 3].append(places[i].heros)
	for i in nb():
		if not places[i].is_empty(): f.append({"id": places[i].heros, "habillage": places[i].hab, "niveau": NIVEAU, "nom": places[i].nom, "vrai": true})
		else:
			var x := Rencontre._fiche(l.pop_back(), dif, NIVEAU, pris[0 if mode == "brume" else i / 3])
			x.niveau = NIVEAU
			f.append(x)
	regle = {"mode": mode, "arene": arene, "graine": randi() & 0x7fffffff, "difficulte": 0.35 if mode == "nuit" else dif, "releve": dif, "duree": float(Donnees.MODES[mode].get("duree", 180.0)), "rapide": true, "en_ligne": true,
		"equipes": f.map(func(x): return [x]) if mode == "brume" else ([f] if mode == "nuit" else [f.slice(0, 3), f.slice(3)])}
	_charges.clear()
	for p in places:
		if not p.is_empty() and p.id != canal.moi: _un(p.id, {"q": "lance", "regle": regle})
	_commence()

## Tout ce qui vient d'ailleurs est refait pièce par pièce.
static func _regle_sure(r) -> Dictionary:
	if not r is Dictionary or not (r.get("mode") is String and MODES.has(r.mode) and r.get("arene") is String and Donnees.ARENES.has(r.arene) and r.get("graine") is int and r.get("equipes") is Array): return {}
	var e: Array = []
	var n := 0
	for q in r.equipes:
		if not q is Array or q.size() > 3 or e.size() >= 6: return {}
		var l: Array = []
		for x in q:
			if not x is Dictionary or not (x.get("id") is String and Donnees.HEROS.has(x.id) and x.get("nom") is String): return {}
			var f := {"id": x.id, "nom": nom_propre(x.nom) if x.get("vrai", false) else (x.nom as String).left(20), "niveau": NIVEAU, "habillage": clampi(x.habillage, 0, Donnees.HABILLAGES[x.id].size() - 1) if x.get("habillage") is int else 0}
			if x.get("vrai", false): f["vrai"] = true
			elif x.get("habitue") is String and Habitues.TOUS.has(x.habitue):
				f["habitue"] = x.habitue
				f["nom"] = Habitues.TOUS[x.habitue][0]
			else: return {}
			l.append(f)
			n += 1
		e.append(l)
	if n != (3 if r.mode == "nuit" else 6) or e.size() != ({"nuit": 1, "brume": 6}.get(r.mode, 2)): return {}
	return {"mode": r.mode, "arene": r.arene, "graine": r.graine, "difficulte": clampf(r.difficulte, 0.0, 1.0) if r.get("difficulte") is float else 0.5, "releve": clampf(r.releve, 0.0, 1.0) if r.get("releve") is float else 0.5,
		"duree": float(Donnees.MODES[r.mode].get("duree", 180.0)), "rapide": true, "en_ligne": true, "equipes": e}

func _commence() -> void:
	var i := ma_place()
	if i < 0: return
	etat = "charge"
	_t_charge = 0.0
	_montre_voisins()
	var r := regle.duplicate(true)
	var k := 0
	for q in r.equipes:
		for f in q:
			if k == i: f["humain"] = true
			k += 1
	if not hote or humains().size() > 1:
		Sauve.p["reprise"] = {"code": code, "jeton": jeton, "quand": Time.get_unix_time_from_system()}
		if canal._a_frapper.size(): Sauve.p.reprise.merge({"ip": canal._a_frapper[0], "port": canal._a_frapper[1]})
		if hote: Sauve.p["reprise"] = {}
	Sauve.sauver()
	lance.emit(r)

## La partie est construite : on relie les gestes.
func branche(c: Combat) -> Lien:
	lien = Lien.new()
	lien.brancher(c, hote, ma_place(), _envoi_lien)
	lien.retard = func(_i): return canal.rtt(_hote_id)
	return lien

const SUJETS := {66: "bulle", 68: "demande", 69: "partie"}
func _envoi_lien(rang: int, b: PackedByteArray, fiable: bool) -> void:
	if not hote:
		if _hote_id: canal.envoie(_hote_id, b, fiable, SUJETS.get(b[0], ""))
	elif rang < 0:
		if humains().size() > 1: canal.envoie(Canal.TOUS, b, fiable, SUJETS.get(b[0], ""))
	elif not places[rang].is_empty() and places[rang].id != canal.moi: canal.envoie(places[rang].id, b, fiable, SUJETS.get(b[0], ""))

func a_charge() -> void:
	if hote: _charges[canal.moi] = true
	else:
		_hote({"q": "charge"})
		if regle.get("retour", false) or etat == "jeu": # on revient, ou le départ est passé pendant qu'on chargeait
			etat = "jeu"
			depart.emit.call_deferred()

## Partie finie : tout le monde retrouve le salon.
func partie_finie() -> void:
	lien = null
	_plus_de_reprise()
	if etat == "ferme": return
	etat = "salon"
	regle = {}
	if hote:
		for i in 6:
			if places[i].is_empty(): continue
			if places[i].jeton == "parti" or places[i].id != canal.moi and canal.silence(places[i].id) > 8.0: places[i] = {}
			elif places[i].id != canal.moi: places[i].pret = false
		if rapide: rapide = false # on reste entre nous : le salon devient un salon d'amis
		_publie()
	change.emit()

## La partie a perdu son hôte : plus de salon où revenir.
func plus_d_hote() -> void:
	lien = null
	_plus_de_reprise()
	etat = "ferme"
	_fermeture = 0.5
	if actif == self: actif = null

# ------------------------------------------------------------ au fil du temps

func _process(dt: float) -> void:
	dt = minf(dt, 0.5) # un téléphone qui se réveille n'a pas tout vécu d'un coup
	_t += dt
	if _fermeture >= 0.0:
		_fermeture -= dt
		if _fermeture < 0.0: queue_free()
		return
	for k in range(derniers.size() - 1, -1, -1):
		derniers[k].t += dt
		if derniers[k].t > 2.6: derniers.remove_at(k)
	if etat == "cherche":
		_t_bonjour -= dt
		if _t_bonjour <= 0.0:
			_t_bonjour = 0.6
			var f := ma_fiche()
			var m := {"q": "bonjour", "v": Canal.VERSION, "nom": f.nom, "heros": f.heros, "hab": f.hab}
			if Canal.cle() == null: _t_bonjour = 0.05
			elif _reprise: m["preuve"] = Canal.preuve(jeton, canal.moi, Canal.cle().save_to_string(true))
			canal.appelle(PackedByteArray([1]) + var_to_bytes(m))
		_t_cri -= dt
		if _t_cri <= 0.0 and canal._a_frapper.is_empty():
			_t_cri = 1.0
			Canal.crie(_cri)
		while _cri.get_available_packet_count() > 0:
			var b := _cri.get_packet()
			var v := Canal.lit_voisin(b, _cri.get_packet_ip())
			if v.get("code", "") == code: canal.connais(v.ip, v.port)
		if _t > (9.0 if canal.relais_pret() else 14.0): _echoue("L'hôte ne répond plus." if _retrouve else "La partie est finie, ou l'hôte n'y est plus." if _reprise else ("Aucun salon avec ce code." if canal.relais_pret() else "Pas de connexion. Vérifie ton internet, ou mettez-vous sur le même Wi-Fi."))
		return
	if rapide and etat == "salon": attente = maxf(0.0, attente - dt)
	if hote:
		if rapide and etat == "salon" and attente <= 0.0: lance_partie()
		_t_etat -= dt
		if _t_etat <= 0.0 and etat != "ferme":
			for p in places:
				if not p.is_empty() and p.id != canal.moi: p.lien = int(canal.rtt(p.id) * 1000.0)
			if etat == "salon":
				for i in 6:
					if not places[i].is_empty() and places[i].id != canal.moi and canal.silence(places[i].id) > 9.0:
						canal.oublie(places[i].id)
						_sort_place(i)
			for id: int in canal.pairs.keys(): # ceux qui n'ont pas de place et ne disent plus rien
				if rang_de(id) < 0 and canal.silence(id) > 10.0: canal.oublie(id)
			_publie()
		if etat == "charge":
			_t_charge += dt
			if humains().all(func(p): return _charges.has(p.id) or p.jeton == "parti") or _t_charge > 14.0:
				etat = "jeu"
				_tous({"q": "depart"})
				depart.emit()
	elif etat == "salon" and canal.silence(_hote_id) > 11.0: _on_m_a_oublie() # on retente sa chance avant de renoncer
	elif etat == "charge":
		_t_charge += dt
		if _t_charge > 25.0 and lien:
			etat = "jeu"
			depart.emit()
