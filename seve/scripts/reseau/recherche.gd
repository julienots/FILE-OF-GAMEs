class_name Recherche extends Node
## Partie rapide : on regarde qui attend déjà, sinon on ouvre et on attend soi-même.
## Le secret du salon n'est donné qu'à celui qui entre, chiffré avec sa clé à lui.

signal trouve(s: Salon)
signal rate(txt: String)
const BASE := "seve/v%d/" % Canal.VERSION
const ATTENTE := 24.0

var mode := "" ## vide : n'importe lequel
var salon: Salon
var etape := "lien" ## lien, regarde, demande, hote, fini
var courtiers: Array[Mqtt] = []
var vus := {} ## id -> {n, mode, t, m}
var _t := 0.0
var _te := 0.0
var _ta := 0.0
var _moi := ""
var _id := ""
var _cle: CryptoKey
var _fil: Thread
var _voulu := ""
var _refus := {}

static func neuf(parent: Node, m := "") -> Recherche:
	var r := Recherche.new()
	r.mode = m
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(r)
	return r

func _ready() -> void:
	_moi = Canal._hasard.generate_random_bytes(6).hex_encode()
	_fil = Thread.new()
	_fil.start(func(): return Crypto.new().generate_rsa(1024))
	for x: Array in Canal.essai.get("courtiers", Canal.COURTIERS):
		var m := Mqtt.neuf(x[0], x[1], x[2] if x.size() > 2 else true)
		m.mandataire = Canal.essai.get("mandataire", "")
		m.abonne(BASE + "rapide")
		m.recu.connect(func(s, b): _recu(m, s, b))
		courtiers.append(m)

func arrete() -> void:
	etape = "fini"
	for m in courtiers: m.ferme()
	courtiers.clear()
	queue_free()

func _exit_tree() -> void:
	if _fil and _fil.is_started(): _fil.wait_to_finish()

func _process(dt: float) -> void:
	_t += dt
	_te += dt
	for m in courtiers: m.avance(dt)
	if etape == "fini": return
	if _fil and _fil.is_started() and not _fil.is_alive(): _cle = _fil.wait_to_finish()
	for k: String in vus.keys():
		if _t - vus[k].t > 4.0: vus.erase(k)
	match etape:
		"lien":
			if courtiers.any(func(m): return m.est_pret()): _va("regarde")
			elif _te > 12.0:
				rate.emit("Pas de connexion. Vérifie ton internet, ou mettez-vous sur le même Wi-Fi.")
				arrete()
		"regarde":
			if _te > 1.6 and _cle:
				var k := _meilleur()
				if k != "": _demande(k)
				elif _te > 3.4: _ouvre()
		"demande":
			if _te > 4.0: # il ne répond pas : on l'oublie et on reprend
				_refus[_voulu] = true
				_va("regarde")
		"hote":
			if not is_instance_valid(salon) or salon.etat == "ferme":
				arrete()
				return
			if salon.etat != "salon":
				arrete()
				return
			_ta -= dt
			var n := salon.humains().size()
			if _ta <= 0.0 and n < salon.nb():
				_ta = 1.0
				var b := var_to_bytes({"id": _id, "n": n, "m": salon.mode})
				for m in courtiers: m.publie(BASE + "rapide", b)
			# deux personnes seules qui s'attendent chacune de leur côté : l'une rejoint l'autre
			if n == 1 and _cle:
				var k := _meilleur()
				if k != "" and (vus[k].n > 1 or k < _id):
					Salon.quitter()
					salon = null
					_demande(k)

func _va(e: String) -> void:
	etape = e
	_te = 0.0

func _meilleur() -> String:
	var r := ""
	for k: String in vus:
		if k == _id or _refus.has(k) or mode != "" and vus[k].mode != mode or vus[k].n >= (3 if vus[k].mode == "nuit" else 6): continue
		if r == "" or vus[k].n > vus[r].n or vus[k].n == vus[r].n and k < r: r = k
	return r

func _demande(k: String) -> void:
	_voulu = k
	var m: Mqtt = vus[k].m
	m.abonne(BASE + "q/%s/%s" % [k, _moi])
	m.publie(BASE + "q/" + k, var_to_bytes({"de": _moi, "cle": _cle.save_to_string(true)}))
	_va("demande")

func _ouvre() -> void:
	_id = Canal._hasard.generate_random_bytes(6).hex_encode()
	var md: String = mode if mode != "" else Salon.MODES[randi() % 6]
	salon = Salon.creer(get_parent(), Canal._hasard.generate_random_bytes(12).hex_encode(), md, true)
	salon.attente = ATTENTE
	for m in courtiers: m.abonne(BASE + "q/" + _id)
	_va("hote")
	trouve.emit(salon)

func _recu(m: Mqtt, s: String, b: PackedByteArray) -> void:
	if b.size() > 1200 or etape == "fini": return
	if s == BASE + "rapide":
		var d = bytes_to_var(b)
		if d is Dictionary and d.get("id") is String and d.id.length() == 12 and d.id.is_valid_hex_number() and d.get("n") is int and d.get("m") is String and Salon.MODES.has(d.m) and vus.size() < 200:
			vus[d.id] = {"n": clampi(d.n, 1, 6), "mode": d.m, "t": _t, "m": m}
	elif etape == "hote" and s == BASE + "q/" + _id:
		var d = bytes_to_var(b)
		if not (d is Dictionary and d.get("de") is String and d.de.length() == 12 and d.de.is_valid_hex_number() and d.get("cle") is String): return
		if not is_instance_valid(salon) or salon.etat != "salon" or salon.humains().size() >= salon.nb(): return
		var k := CryptoKey.new()
		if k.load_from_string(d.cle, true) != OK: return
		m.publie(BASE + "q/%s/%s" % [_id, d.de], Canal._hasard.encrypt(k, salon.code.to_ascii_buffer()))
	elif etape == "demande" and s == BASE + "q/%s/%s" % [_voulu, _moi]:
		var c := Canal._hasard.decrypt(_cle, b).get_string_from_ascii()
		if c.length() != 24 or not c.is_valid_hex_number(): return
		salon = Salon.rejoindre(get_parent(), c, {}, true)
		etape = "fini"
		trouve.emit(salon)
		arrete()
