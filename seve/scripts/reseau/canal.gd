class_name Canal extends Node
## Les tuyaux d'un salon : UDP direct quand on peut, courtier public sinon. Tout est chiffré et signé avec une clé
## tirée du code. L'hôte parle à chacun, les invités ne parlent qu'à l'hôte.
## Chaque paire hôte-invité a en plus son secret à elle : avoir le code ne suffit pas pour parler au nom d'un autre.

signal recu(id: int, octets: PackedByteArray)
signal inconnu ## l'hôte ne sait plus qui je suis : il faut se présenter à nouveau

const VERSION := 30 ## change dès que deux versions ne peuvent plus jouer ensemble
const COURTIERS := [["broker.hivemq.com", 8883], ["broker.emqx.io", 8883], ["test.mosquitto.org", 8886]]
const STUNS := [["stun.l.google.com", 19302], ["stun.cloudflare.com", 3478]]
const PORTS := [47810, 47811, 47812, 47813, 47814, 47815]
const SIGNES := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const LONG := 6 ## signes dans un code de salon
const MORCEAU := 900
const TOUS := 0

static var _hasard := Crypto.new()
static var essai := {} ## réglages d'essai : courtiers, stuns, perte, delai, gigue, sans_udp, coupe
var moi := 0
var hote := false
var code := ""
var infos := {} ## ce que l'hôte montre à ses voisins de Wi-Fi
var pairs := {} ## id -> état du lien
var courtiers: Array[Mqtt] = []
var _udp := PacketPeerUDP.new()
var _cri: PacketPeerUDP ## écoute des voisins (hôte)
var _aes := PackedByteArray()
var _mac := PackedByteArray()
var _sujet := ""
var _t := 0.0
var _t_stun := 0.0
var _t_ping := 0.0
var _stun := [] ## [ip, port] résolus
var _noms := {} ## demandes de nom en cours
var _dehors := [] ## mon adresse vue d'internet
var _jeton_stun := PackedByteArray()
var _retenus: Array = [] ## réseau abîmé exprès : [quand, Callable]
var ouvert := false
var _anciens := {} ## id -> secret de ceux qu'on a oubliés, pour pouvoir le leur dire
var _dit_inconnu := {} ## id -> quand

static var _rsa: CryptoKey
static var _rsa_fil: Thread
## La clé à deux faces de ce téléphone. Nulle tant qu'elle se fabrique, à côté.
static func cle() -> CryptoKey:
	if _rsa == null:
		if _rsa_fil == null:
			_rsa_fil = Thread.new()
			_rsa_fil.start(func(): return Crypto.new().generate_rsa(1024))
		elif not _rsa_fil.is_alive(): finis_cle()
	return _rsa

static func finis_cle() -> void:
	if _rsa_fil == null: return
	_rsa = _rsa_fil.wait_to_finish()
	_rsa_fil = null

static func _hmac(k: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	return _hasard.hmac_digest(HashingContext.HASH_SHA256, k, b)

## La preuve qu'on tient déjà une place, sans jamais la dire tout haut.
static func preuve(jeton: String, id: int, pub: String) -> String:
	return _hmac(jeton.to_utf8_buffer(), ("%d %s" % [id, pub]).to_utf8_buffer()).hex_encode().left(32)

## Le jeton de place, que seuls l'hôte et cet invité peuvent calculer.
func jeton_de(id: int) -> String: return _hmac(pairs[id].cle, "place".to_ascii_buffer()).hex_encode().left(16) if pairs.has(id) else ""
func pub_de(id: int) -> String: return pairs[id].pub if pairs.has(id) else ""

static func code_neuf(n := LONG) -> String:
	var b := _hasard.generate_random_bytes(n * 2)
	var s := ""
	for i in n: s += SIGNES[(b[i * 2] << 8 | b[i * 2 + 1]) % SIGNES.length()]
	return s

static func propre(s: String) -> String:
	var r := ""
	for x in s.to_upper().replace("0", "O"):
		if SIGNES.contains(x): r += x
	return r.left(LONG)

static func _empreinte(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()

## Du code à la clé, exprès lentement : 4 Mo à mâcher par code, pour décourager qui voudrait tous les essayer.
static func _etire(c: String) -> PackedByteArray:
	var k := _empreinte(("seve %d %s" % [VERSION, c]).to_utf8_buffer())
	for i in 32:
		var b := k.duplicate()
		while b.size() < 131072: b.append_array(b)
		k = _empreinte(b)
	return k

func ouvrir(c: String, est_hote: bool) -> void:
	code = c
	hote = est_hote
	ouvert = true
	moi = _hasard.generate_random_bytes(4).decode_u32(0) | 1
	var k := _etire(c)
	if not hote: cle()
	_aes = _empreinte(k + PackedByteArray([1]))
	_mac = _empreinte(k + PackedByteArray([2]))
	_sujet = "seve/v%d/s/%s" % [VERSION, _empreinte(k + PackedByteArray([3])).hex_encode().left(24)]
	_udp.bind(0)
	_udp.set_broadcast_enabled(true)
	for x: Array in essai.get("courtiers", COURTIERS):
		var m := Mqtt.neuf(x[0], x[1], x[2] if x.size() > 2 else true)
		m.mandataire = essai.get("mandataire", "")
		m.abonne(_sujet + ("/h" if hote else "/i"))
		m.recu.connect(func(_s, b): _arrive(b, m, "", 0))
		courtiers.append(m)
	if hote:
		for p: int in PORTS:
			_cri = PacketPeerUDP.new()
			if _cri.bind(p) == OK: break
			_cri = null
		if _cri: _cri.set_broadcast_enabled(true)
	for x: Array in essai.get("stuns", STUNS):
		if (x[0] as String).is_valid_ip_address(): _stun.append(x)
		else: _noms[IP.resolve_hostname_queue_item(x[0], IP.TYPE_IPV4)] = x[1]

func fermer() -> void:
	if not ouvert: return
	ouvert = false
	for m in courtiers: m.ferme()
	courtiers.clear()
	for k: int in _noms: IP.erase_resolve_item(k)
	_noms.clear()
	_udp.close()
	if _cri: _cri.close()
	_cri = null
	pairs.clear()

func _exit_tree() -> void:
	fermer()
	finis_cle()

func relais_pret() -> bool: return courtiers.any(func(m: Mqtt): return m.est_pret())

# ------------------------------------------------------------ boucle

func _process(dt: float) -> void:
	if not ouvert: return
	_t += minf(dt, 0.5) # au réveil du téléphone, on laisse aux autres le temps de se manifester
	for m in courtiers: m.avance(dt)
	if not ouvert: return
	while _retenus.size() and _retenus[0][0] <= _t: _retenus.pop_front()[1].call()
	_noms_prets()
	var garde := 0
	while _udp.get_available_packet_count() > 0 and garde < 200:
		garde += 1
		var b := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if b.size() >= 20 and b[0] == 1 and b[1] == 1 and _stun_reponse(b): continue
		_arrive(b, null, ip, port)
		if not ouvert: return
	if _cri:
		while _cri.get_available_packet_count() > 0 and garde < 260:
			garde += 1
			_repond_cri(_cri.get_packet(), _cri.get_packet_ip(), _cri.get_packet_port())
	_t_stun -= dt
	if _t_stun <= 0.0:
		_t_stun = 0.7 if _dehors.is_empty() else 20.0
		_demande_stun()
	_t_ping -= dt
	if _t_ping <= 0.0:
		_t_ping = 0.25
		for id: int in pairs: _entretien(id)
	for id: int in pairs.keys():
		_relance(id)
		var q: float = pairs[id].conge
		if q >= 0.0 and (pairs[id].attente.is_empty() or _t - q > 8.0): oublie(id)

func _pair(id: int, secret: PackedByteArray, pub := "") -> void:
	pairs[id] = {"cle": secret, "pub": pub, "t_muet": -9.0, "conge": -1.0,"adresses": [], "direct": [], "vu_direct": -99.0, "vu": _t, "relais": null, "rtt": 0.12, "gigue": 0.0, "tours": 0,
		"mid": 0, "attente": {}, "attendu": 1, "recus": {}}
	_anciens.erase(id)

func oublie(id: int) -> void:
	if not pairs.has(id): return
	_anciens[id] = pairs[id].cle
	if _anciens.size() > 40: _anciens.erase(_anciens.keys()[0])
	pairs.erase(id)

## Oublie quelqu'un, mais seulement quand il a bien reçu le dernier mot.
func congedie(id: int) -> void:
	if pairs.has(id): pairs[id].conge = _t

## Se présenter comme un nouveau venu.
func recommence() -> void:
	pairs.clear()
	moi = _hasard.generate_random_bytes(4).decode_u32(0) | 1

func direct(id: int) -> bool: return pairs.has(id) and _t - pairs[id].vu_direct < 1.3 and pairs[id].direct.size() == 2
func rtt(id: int) -> float: return pairs[id].rtt if pairs.has(id) else 0.0
func silence(id: int) -> float: return _t - pairs[id].vu if pairs.has(id) else 99.0

func _entretien(id: int) -> void:
	var p: Dictionary = pairs[id]
	p.tours += 1
	var b := PackedByteArray([3, 0, 0, 0, 0])
	b.encode_u32(1, Time.get_ticks_msec())
	# on perce : tant que le direct ne marche pas, on frappe à toutes les adresses connues
	if direct(id):
		if p.tours % 4 == 0: _envoi_udp(p.direct, _ferme_pli(id, b))
	elif not essai.get("sans_udp", false) and (p.tours < 60 or p.tours % 20 == 0):
		for a: Array in p.adresses: _envoi_udp(a, _ferme_pli(id, b))
	if p.tours % (8 if direct(id) else 4) == 0: _par_relais(id, _ferme_pli(id, b))
	if p.tours % 6 == 1 and p.tours < 40 or p.tours % 40 == 0: _donne_adresses(id)

func _donne_adresses(id: int) -> void:
	var l: Array = []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254.") and l.size() < 5: l.append([ip, _udp.get_local_port()])
	if _dehors.size(): l.append(_dehors)
	if essai.has("local"): l.append(["127.0.0.1", _udp.get_local_port()])
	var b := PackedByteArray([5, l.size()])
	for a: Array in l:
		for x in (a[0] as String).split("."): b.append(int(x))
		b.append_array([a[1] & 255, a[1] >> 8])
	var pli := _ferme_pli(id, b)
	_par_relais(id, pli)
	if direct(id): _envoi_udp(pairs[id].direct, pli)

# ------------------------------------------------------------ envoyer

## sujet : un message fiable du même sujet rend les précédents inutiles ; "bulle" ne vaut que sur le moment.
func envoie(id: int, b: PackedByteArray, fiable := false, sujet := "") -> void:
	if not ouvert: return
	if fiable:
		if id == TOUS:
			for k: int in pairs: _fiable(k, b, sujet)
		else: _fiable(id, b, sujet)
		return
	var x := PackedByteArray([0]) + b
	if id != TOUS:
		_expedie(id, x)
		return
	var relaye := false
	for k: int in pairs:
		if direct(k): _envoi_udp(pairs[k].direct, _ferme_pli(k, x))
		else: relaye = true
	if relaye: _par_relais(TOUS, _ferme_pli(TOUS, x))

func _expedie(id: int, x: PackedByteArray) -> void:
	var pli := _ferme_pli(id, x)
	if direct(id): _envoi_udp(pairs[id].direct, pli)
	else: _par_relais(id, pli)

func _fiable(id: int, b: PackedByteArray, sujet: String) -> void:
	if not pairs.has(id): return
	var p: Dictionary = pairs[id]
	if sujet != "" and sujet != "bulle":
		for k: int in p.attente:
			if p.attente[k].sujet == sujet: _vide(p, k)
	p.mid += 1
	var n := maxi(1, ceili(b.size() / float(MORCEAU)))
	var l: Array = []
	for i in n:
		var m := PackedByteArray([1, 0, 0, 0, 0, 0, 0, 0, 0])
		m.encode_u32(1, p.mid)
		m.encode_u16(5, i)
		m.encode_u16(7, n)
		m.append_array(b.slice(i * MORCEAU, (i + 1) * MORCEAU))
		l.append(m)
	p.attente[p.mid] = {"l": l, "t": -9.0, "debut": _t, "sujet": sujet}

## Un message périmé garde son numéro mais perd son contenu : jamais de trou dans la suite.
func _vide(p: Dictionary, mid: int) -> void:
	var m := PackedByteArray([1, 0, 0, 0, 0, 0, 0, 1, 0])
	m.encode_u32(1, mid)
	p.attente[mid] = {"l": [m], "t": -9.0, "debut": _t, "sujet": ""}

func _relance(id: int) -> void:
	var p: Dictionary = pairs[id]
	# quelqu'un qui ne répond plus : on toque de loin en loin, sans inonder le relais
	var muet: bool = _t - p.vu > 2.5
	if muet:
		if _t - p.t_muet < 1.2: return
		p.t_muet = _t
	var budget := 1 if muet else 14
	for mid: int in p.attente.keys():
		var a: Dictionary = p.attente[mid]
		if a.sujet == "bulle" and _t - a.debut > 5.0:
			_vide(p, mid)
			a = p.attente[mid]
		if _t - a.t < maxf(0.2, p.rtt * 1.6 + 0.05): continue
		a.t = _t
		for m in a.l:
			if m == null: continue
			_expedie(id, m)
			budget -= 1
			if budget <= 0: return

func _marque(secret: PackedByteArray, de: int, a: int, corps: PackedByteArray) -> PackedByteArray:
	var t := PackedByteArray()
	t.resize(8)
	t.encode_u32(0, de)
	t.encode_u32(4, a)
	return _hmac(secret, t + corps).slice(0, 8)

func _ferme_pli(a: int, corps: PackedByteArray, secret := PackedByteArray()) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(9)
	b.encode_u32(0, moi)
	b.encode_u32(4, a)
	# une marque par destinataire, faite avec le secret de la paire
	var pour := {}
	if a == TOUS:
		for k: int in pairs: pour[k] = pairs[k].cle
	elif secret.size(): pour[a] = secret
	elif pairs.has(a): pour[a] = pairs[a].cle
	b[8] = pour.size()
	for k: int in pour:
		var o := b.size()
		b.resize(o + 4)
		b.encode_u32(o, k)
		b.append_array(_marque(pour[k], moi, a, corps))
	b.append_array(corps)
	var n := 16 - b.size() % 16
	for i in n: b.append(n)
	var iv := _hasard.generate_random_bytes(16)
	var x := AESContext.new()
	x.start(AESContext.MODE_CBC_ENCRYPT, _aes, iv)
	var z := iv + x.update(b)
	x.finish()
	return z + _signe(z)

func _signe(z: PackedByteArray) -> PackedByteArray:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, _mac)
	h.update(z)
	return h.finish().slice(0, 10)

## [de, a, corps, ma marque], vide si ce n'est pas pour nous ou si c'est faux.
func _ouvre_pli(b: PackedByteArray) -> Array:
	if b.size() < 42 or b.size() > 60000 or (b.size() - 26) % 16 != 0: return []
	var z := b.slice(0, b.size() - 10)
	var s := _signe(z)
	var ecart := 0
	for i in 10: ecart |= s[i] ^ b[b.size() - 10 + i]
	if ecart != 0: return []
	var x := AESContext.new()
	x.start(AESContext.MODE_CBC_DECRYPT, _aes, z.slice(0, 16))
	var c := x.update(z.slice(16))
	x.finish()
	var n := c[c.size() - 1]
	if n < 1 or n > 16 or c.size() - n < 10: return []
	var o := 9 + c[8] * 12
	if c.size() - n <= o: return []
	var marque := PackedByteArray()
	for k in c[8]:
		if c.decode_u32(9 + k * 12) == moi: marque = c.slice(13 + k * 12, 21 + k * 12)
	return [c.decode_u32(0), c.decode_u32(4), c.slice(o, c.size() - n), marque]

func _abime(f: Callable) -> void:
	if essai.has("delai") or essai.has("perte"):
		if randf() < essai.get("perte", 0.0): return
		_retenus.append([_t + essai.get("delai", 0.0) + randf() * essai.get("gigue", 0.0), f])
		_retenus.sort_custom(func(x, y): return x[0] < y[0])
	else: f.call()

func _envoi_udp(a: Array, pli: PackedByteArray) -> void:
	if a.size() < 2 or essai.get("coupe", false) or essai.get("sans_udp", false): return
	_abime(func():
		if not ouvert: return
		_udp.set_dest_address(a[0], a[1])
		_udp.put_packet(pli))

func _par_relais(id: int, pli: PackedByteArray) -> void:
	if essai.get("coupe", false): return
	var s := _sujet + ("/i" if hote else "/h")
	_abime(func():
		if not ouvert: return
		var m: Mqtt = pairs[id].relais if id != TOUS and pairs.has(id) else null
		if m and m.est_pret():
			m.publie(s, pli)
			return
		# à tous, ou adresse inconnue : chaque courtier où quelqu'un écoute
		var vus: Array = []
		if id == TOUS:
			for k: int in pairs:
				if pairs[k].relais and not vus.has(pairs[k].relais): vus.append(pairs[k].relais)
		if vus.is_empty(): vus = courtiers
		for x: Mqtt in vus: x.publie(s, pli))

# ------------------------------------------------------------ recevoir

func _arrive(b: PackedByteArray, relais: Mqtt, ip: String, port: int) -> void:
	if essai.get("coupe", false): return
	var l := _ouvre_pli(b)
	if l.is_empty() or l[0] == moi or l[0] == 0 or (l[1] != moi and l[1] != TOUS): return
	var id: int = l[0]
	var c: PackedByteArray = l[2]
	if not pairs.has(id):
		if hote and c[0] == 8 and l[1] == TOUS: _presente(id, c, relais, ip, port)
		elif hote and _anciens.has(id) and l[3] == _marque(_anciens[id], id, l[1], c) and _t - _dit_inconnu.get(id, -9.0) > 1.0:
			_dit_inconnu[id] = _t
			var pli := _ferme_pli(id, PackedByteArray([7, 0]), _anciens[id])
			if relais: _par_relais(id, pli)
			else: _envoi_udp([ip, port], pli)
		elif not hote and pairs.is_empty() and c[0] == 6 and _rsa:
			var k := _hasard.decrypt(_rsa, c.slice(1))
			if k.size() == 32: _pair(id, k)
		return
	var p: Dictionary = pairs[id]
	if l[3] != _marque(p.cle, id, l[1], c):
		if hote and c[0] == 8: _donne_secret(id) # il n'a pas encore reçu son secret
		return
	p.vu = _t
	if relais: p.relais = relais
	else:
		p.direct = [ip, port]
		p.vu_direct = _t
	match c[0]:
		0: recu.emit(id, c.slice(1))
		1: _morceau(id, p, c)
		2:
			if c.size() < 9: return
			var mid := c.decode_u32(1)
			var i := c.decode_u16(5)
			if p.attente.has(mid) and i < p.attente[mid].l.size() and c.decode_u16(7) == p.attente[mid].l.size():
				p.attente[mid].l[i] = null
				if p.attente[mid].l.all(func(m): return m == null): p.attente.erase(mid)
		7: if not hote: inconnu.emit()
		3:
			c[0] = 4
			var pli := _ferme_pli(id, c)
			if relais: _par_relais(id, pli)
			else: _envoi_udp([ip, port], pli)
		4:
			if c.size() < 5: return
			var r := ((Time.get_ticks_msec() & 0xffffffff) - c.decode_u32(1)) / 1000.0
			if r < 0.0 or r > 10.0: return
			if relais and direct(id): return # la mesure du direct est la bonne
			p.gigue = lerpf(p.gigue, absf(r - p.rtt), 0.2)
			p.rtt = lerpf(p.rtt, r, 0.3)
		5:
			var n := c[1] if c.size() > 1 else 0
			if n > 8 or c.size() < 2 + n * 6: return
			var a: Array = []
			for i in n:
				var o := 2 + i * 6
				a.append(["%d.%d.%d.%d" % [c[o], c[o + 1], c[o + 2], c[o + 3]], c.decode_u16(o + 4)])
			if a != p.adresses:
				p.adresses = a
				p.tours = mini(p.tours, 8)

## Un nouveau venu : on lui fabrique un secret, que lui seul peut lire.
func _presente(id: int, c: PackedByteArray, relais: Mqtt, ip: String, port: int) -> void:
	if pairs.size() >= 16 or c.size() < 4: return
	var n := c.decode_u16(1)
	if n < 100 or n > 600 or c.size() < 3 + n: return
	var pub := c.slice(3, 3 + n).get_string_from_ascii()
	if not pub.begins_with("-----BEGIN PUBLIC KEY-----"): return
	var k := CryptoKey.new()
	if k.load_from_string(pub, true) != OK: return
	_pair(id, _hasard.generate_random_bytes(32), pub)
	pairs[id]["scelle"] = PackedByteArray([6]) + _hasard.encrypt(k, pairs[id].cle)
	if relais: pairs[id].relais = relais
	else:
		pairs[id].direct = [ip, port]
		pairs[id].vu_direct = _t
	_donne_secret(id)
	recu.emit(id, c.slice(3 + n))

func _donne_secret(id: int) -> void:
	_expedie(id, pairs[id].scelle)

func _morceau(id: int, p: Dictionary, c: PackedByteArray) -> void:
	if c.size() < 9: return
	var mid := c.decode_u32(1)
	var i := c.decode_u16(5)
	var n := c.decode_u16(7)
	if n < 1 or n > 320 or i >= n: return
	var acc := c.slice(0, 9)
	acc[0] = 2
	_expedie(id, acc)
	if mid < p.attendu or mid > p.attendu + 200: return
	if p.recus.has(mid) and p.recus[mid].size() != n and p.recus[mid].any(func(m): return m == null): p.recus.erase(mid) # il a changé de contenu en route
	if not p.recus.has(mid):
		var l := []
		l.resize(n)
		p.recus[mid] = l
	if p.recus[mid].size() != n: return
	p.recus[mid][i] = c.slice(9)
	while p.recus.has(p.attendu) and p.recus[p.attendu].all(func(m): return m != null):
		var b := PackedByteArray()
		for m: PackedByteArray in p.recus[p.attendu]: b.append_array(m)
		p.recus.erase(p.attendu)
		p.attendu += 1
		recu.emit(id, b)
		if not ouvert: return

# ------------------------------------------------------------ mon adresse vue d'internet

func _noms_prets() -> void:
	for k: int in _noms.keys():
		var s := IP.get_resolve_item_status(k)
		if s == IP.RESOLVER_STATUS_WAITING: continue
		var ip := IP.get_resolve_item_address(k) if s == IP.RESOLVER_STATUS_DONE else ""
		if ip != "": _stun.append([ip, _noms[k]])
		IP.erase_resolve_item(k)
		_noms.erase(k)

func _demande_stun() -> void:
	if _stun.is_empty() or essai.get("sans_udp", false): return
	_jeton_stun = _hasard.generate_random_bytes(12)
	var b := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]) + _jeton_stun
	for a: Array in _stun:
		_udp.set_dest_address(a[0], a[1])
		_udp.put_packet(b)

func _stun_reponse(b: PackedByteArray) -> bool:
	if b.slice(4, 8) != PackedByteArray([0x21, 0x12, 0xA4, 0x42]) or b.slice(8, 20) != _jeton_stun: return false
	var o := 20
	while o + 4 <= b.size():
		var t := b[o] << 8 | b[o + 1]
		var l := b[o + 2] << 8 | b[o + 3]
		if o + 4 + l > b.size(): break
		if t == 0x20 and l >= 8 and b[o + 5] == 1:
			var port := (b[o + 6] << 8 | b[o + 7]) ^ 0x2112
			var ip := "%d.%d.%d.%d" % [b[o + 8] ^ 0x21, b[o + 9] ^ 0x12, b[o + 10] ^ 0xA4, b[o + 11] ^ 0x42]
			if _dehors != [ip, port]:
				_dehors = [ip, port]
				for id: int in pairs: _donne_adresses(id)
			return true
		o += 4 + (l + 3) / 4 * 4
	return true

# ------------------------------------------------------------ même Wi-Fi

## Demande à la cantonade qui tient un salon. À répéter de temps en temps.
static func crie(u: PacketPeerUDP) -> void:
	var b := ("SEVE?%d" % VERSION).to_ascii_buffer()
	var ips := ["255.255.255.255"]
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127."): ips.append(ip.substr(0, ip.rfind(".")) + ".255")
	if essai.has("local"): ips.append("127.0.0.1")
	for ip in ips:
		for p: int in PORTS:
			u.set_dest_address(ip, p)
			u.put_packet(b)

func _repond_cri(b: PackedByteArray, ip: String, port: int) -> void:
	if infos.is_empty() or b.size() > 12 or b.get_string_from_ascii() != "SEVE?%d" % VERSION: return
	var d := infos.duplicate()
	d["code"] = code
	d["port"] = _udp.get_local_port()
	_cri.set_dest_address(ip, port)
	_cri.put_packet("SEVE!".to_ascii_buffer() + var_to_bytes(d))

## Lit la réponse d'un salon voisin. Vide si elle ne ressemble à rien.
static func lit_voisin(b: PackedByteArray, ip: String) -> Dictionary:
	if b.size() < 8 or b.size() > 600 or b.slice(0, 5).get_string_from_ascii() != "SEVE!": return {}
	var d = bytes_to_var(b.slice(5))
	if not d is Dictionary or not (d.get("code") is String and d.get("nom") is String and d.get("port") is int and d.get("n") is int and d.get("mode") is String): return {}
	return {"code": propre(d.code), "nom": Salon.nom_propre(d.nom), "n": clampi(d.n, 1, 6), "mode": d.mode if Donnees.MODES.has(d.mode) else "floraison", "ip": ip, "port": clampi(d.port, 1, 65535)}

## L'adresse d'un hôte trouvé sur le Wi-Fi : on frappe directement, sans courtier.
func connais(ip: String, port: int) -> void:
	_a_frapper = [ip, port]

var _a_frapper: Array = []
## Premier bonjour, tant qu'on ne connaît pas encore l'identifiant de l'hôte.
func appelle(b: PackedByteArray) -> void:
	if cle() == null: return
	var pub := _rsa.save_to_string(true).to_ascii_buffer()
	var pli := _ferme_pli(TOUS, PackedByteArray([8, pub.size() & 255, pub.size() >> 8]) + pub + b)
	if _a_frapper.size(): _envoi_udp(_a_frapper, pli)
	_par_relais(TOUS, pli)
