class_name Mqtt extends RefCounted
## Un courtier public gratuit : on s'y abonne à un sujet et on s'y laisse des paquets (MQTT 3.1.1, sans accusé).
## Ce qui passe ici est déjà chiffré par Canal.

signal recu(sujet: String, octets: PackedByteArray)
signal pret

const ATTENTE := 8.0
static var _hasard := Crypto.new()
var hote := ""
var port := 8883
var tls := true
var mandataire := "" ## "hôte:port" d'un mandataire HTTP, pour les essais seulement
var etat := "ferme" ## ferme, nom, tcp, mandataire, tls, salut, pret
var sujets: Array[String] = []
var _tcp: StreamPeerTCP
var _tls: StreamPeerTLS
var _nom := -1
var _t := 0.0
var _repos := 0.0
var _echecs := 0
var _tampon := PackedByteArray()
var _ping := 0.0
var _vu := 0.0
var _id := 1
var arrete := false

static func neuf(h: String, p := 8883, s := true) -> Mqtt:
	var m := Mqtt.new()
	m.hote = h
	m.port = p
	m.tls = s
	return m

func est_pret() -> bool: return etat == "pret"

func abonne(s: String) -> void:
	if sujets.has(s): return
	sujets.append(s)
	if est_pret(): _abonne(s)

func desabonne(s: String) -> void:
	if not sujets.has(s): return
	sujets.erase(s)
	if est_pret(): _envoie(0xA2, _u16(_suivant()) + _texte(s))

func publie(s: String, b: PackedByteArray) -> bool:
	if not est_pret(): return false
	return _envoie(0x30, _texte(s) + b)

func ferme() -> void:
	arrete = true
	if est_pret(): _envoie(0xE0, PackedByteArray())
	_coupe()

func _coupe() -> void:
	if _nom >= 0: IP.erase_resolve_item(_nom)
	_nom = -1
	if _tls: _tls.disconnect_from_stream()
	if _tcp: _tcp.disconnect_from_host()
	_tls = null
	_tcp = null
	_tampon.clear()
	etat = "ferme"

func _rate() -> void:
	_coupe()
	_echecs += 1
	_repos = minf(20.0, 0.8 * pow(1.8, mini(_echecs, 6)))

func avance(dt: float) -> void:
	if arrete: return
	_t += dt
	match etat:
		"ferme":
			_repos -= dt
			if _repos > 0.0: return
			_t = 0.0
			if mandataire != "":
				var q := mandataire.split(":")
				_ouvre(IP.resolve_hostname(q[0], IP.TYPE_IPV4), int(q[1]))
				return
			if hote.is_valid_ip_address(): _ouvre(hote, port)
			else:
				_nom = IP.resolve_hostname_queue_item(hote, IP.TYPE_ANY)
				etat = "nom"
		"nom":
			var s := IP.get_resolve_item_status(_nom)
			if s == IP.RESOLVER_STATUS_DONE:
				var ip := IP.get_resolve_item_address(_nom)
				IP.erase_resolve_item(_nom)
				_nom = -1
				if ip == "": _rate()
				else: _ouvre(ip, port)
			elif s == IP.RESOLVER_STATUS_ERROR or _t > ATTENTE: _rate()
		"tcp":
			_tcp.poll()
			var s := _tcp.get_status()
			if s == StreamPeerTCP.STATUS_CONNECTED:
				_tcp.set_no_delay(true)
				if mandataire != "":
					_tcp.put_data(("CONNECT %s:%d HTTP/1.1\r\nHost: %s:%d\r\n\r\n" % [hote, port, hote, port]).to_ascii_buffer())
					etat = "mandataire"
				else: _chiffre()
			elif s == StreamPeerTCP.STATUS_ERROR or s == StreamPeerTCP.STATUS_NONE or _t > ATTENTE: _rate()
		"mandataire":
			_tcp.poll()
			while _tcp.get_available_bytes() > 0: _tampon.append(_tcp.get_u8())
			var s := _tampon.get_string_from_ascii()
			if s.contains("\r\n\r\n"):
				_tampon.clear()
				if s.contains(" 200"): _chiffre()
				else: _rate()
			elif _t > ATTENTE: _rate()
		"tls":
			_tls.poll()
			var s := _tls.get_status()
			if s == StreamPeerTLS.STATUS_CONNECTED: _salue()
			elif s != StreamPeerTLS.STATUS_HANDSHAKING or _t > ATTENTE: _rate()
		"salut", "pret":
			_lit()
			if etat == "salut" and _t > ATTENTE: _rate()
			elif etat == "pret":
				_vu += dt
				_ping -= dt
				if _ping <= 0.0:
					_ping = 12.0
					_envoie(0xC0, PackedByteArray())
				if _vu > 30.0: _rate()

func _ouvre(ip: String, p: int) -> void:
	_tcp = StreamPeerTCP.new()
	_t = 0.0
	if _tcp.connect_to_host(ip, p) != OK: _rate()
	else: etat = "tcp"

func _chiffre() -> void:
	_t = 0.0
	if not tls:
		_salue()
		return
	_tls = StreamPeerTLS.new()
	if _tls.connect_to_stream(_tcp, hote, TLSOptions.client()) != OK: _rate()
	else: etat = "tls"

func _salue() -> void:
	_t = 0.0
	etat = "salut"
	var c := _hasard.generate_random_bytes(9).hex_encode()
	_envoie(0x10, _texte("MQTT") + PackedByteArray([4, 2, 0, 30]) + _texte("sv" + c))

static func _u16(n: int) -> PackedByteArray: return PackedByteArray([n >> 8 & 255, n & 255])
static func _texte(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	return _u16(b.size()) + b
func _suivant() -> int:
	_id = _id % 65000 + 1
	return _id

func _abonne(s: String) -> void: _envoie(0x82, _u16(_suivant()) + _texte(s) + PackedByteArray([0]))

func _flux() -> StreamPeer: return _tls if _tls else _tcp

func _envoie(tete: int, corps: PackedByteArray) -> bool:
	var f := _flux()
	if f == null: return false
	var b := PackedByteArray([tete])
	var n := corps.size()
	while true:
		var x := n % 128
		n /= 128
		b.append(x | 128 if n > 0 else x)
		if n == 0: break
	b.append_array(corps)
	if f.put_data(b) != OK:
		_rate()
		return false
	return true

func _lit() -> void:
	if _tls:
		_tls.poll()
		if _tls.get_status() != StreamPeerTLS.STATUS_CONNECTED: _rate(); return
	else:
		_tcp.poll()
		if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED: _rate(); return
	var f := _flux()
	var n := f.get_available_bytes()
	if n > 0:
		var r := f.get_partial_data(mini(n, 65536))
		if r[0] != OK: _rate(); return
		_tampon.append_array(r[1])
		_vu = 0.0
	if _tampon.size() > 600000: _rate(); return
	var o := 0
	while _tampon.size() - o >= 2:
		var l := 0
		var k := 1
		var m := 1
		var ok := false
		while k <= 4 and o + k < _tampon.size():
			l += (_tampon[o + k] & 127) * m
			m *= 128
			k += 1
			if _tampon[o + k - 1] < 128: ok = true; break
		if not ok:
			if k > 4: _rate(); return
			break
		if o + k + l > _tampon.size(): break
		_paquet(_tampon[o], _tampon.slice(o + k, o + k + l))
		if etat != "pret" and etat != "salut": return
		o += k + l
	if o: _tampon = _tampon.slice(o)

func _paquet(tete: int, b: PackedByteArray) -> void:
	match tete >> 4:
		2:
			if b.size() < 2 or b[1] != 0: _rate(); return
			etat = "pret"
			_echecs = 0
			_vu = 0.0
			_ping = 12.0
			for s in sujets: _abonne(s)
			pret.emit()
		3:
			if b.size() < 2: return
			var n := b[0] << 8 | b[1]
			var o := 2 + n + (2 if tete >> 1 & 3 else 0)
			if o > b.size(): return
			recu.emit(b.slice(2, 2 + n).get_string_from_utf8(), b.slice(o))
