class_name Lien extends RefCounted
## Une partie partagée. Tous les téléphones jouent les mêmes pas de 1/30 s avec les mêmes gestes :
## l'hôte range les gestes par pas et les envoie, les autres les rejouent dans l'ordre.
## Les bots pensent chez l'hôte seulement. Chaque seconde, une empreinte vérifie que tout le monde voit pareil.

signal message(qui: int, quoi: String) ## parti, revenu, seul
const PAS := 1.0 / 30.0
const TIR := 0
const SUPER := 1
const SORT := 2
const RELEVE := 3 ## un habitué prend la main
const REPREND := 4 ## le joueur la récupère
const FENETRE := 6 ## pas répétés dans chaque paquet : une perte isolée ne se voit pas
const ABSENT := 4.0
const PERDU := 7.0

var c: Combat
var hote := false
var moi := 0 ## rang de mon héros
var nb := 6 ## héros de la partie
var envoie: Callable ## (dest: int, octets, fiable: bool). dest -1 : tout le monde ; sinon un rang de héros
var retard: Callable ## (rang) -> secondes d'aller-retour

var veut := Vector2.ZERO
var pas := 0 ## prochain pas à jouer
var journal: Array[PackedByteArray] = []
var _acc := 0.0
var _cur := {}
var _dit_veut := PackedByteArray() ## dernier veut connu de chaque héros, arrondi
var temps := 0.0

# hôte
var invites := {} ## rang -> {seq, veut, file, vu, ack, act, rattrape, absent, etat}
var _empreintes := 0
var _note := false
var _t_env := 0.0

# invité
var recu := {} ## pas -> octets
var dernier := -1 ## plus grand pas connu
var suite := -1 ## dernier pas sans trou
var horloge := -1.0
var _marge := 9.0
var _marge_t := 0.0
var rythme := 1.0
var seq := 0
var _acc_g := 0.0
var _seqs := {} ## pas -> geste appliqué chez l'hôte à ce pas
var _act := 0
var _actes: Array = [] ## coups pas encore reconnus : [id, type, angle, dist]
var _annonces: Array = [] ## coups déjà montrés ici : temps
var _hist: Array = [] ## [seq, position prévue]
var _prevu := Vector2.ZERO
var _prevu_av := Vector2.ZERO
var _pvit := Vector2.ZERO
var _guide := false
var _demande := 0.0
var silence := 0.0
var attend := false ## rien reçu depuis un moment : on le dit au joueur
var recolle := 0 ## nombre d'états reçus (pour les tests)
var _etat_recu := {}
var _fin := PackedByteArray() ## l'hôte a sifflé la fin
var _fin_t := 0.0 ## on laisse aux derniers pas le temps d'arriver
var trace: Callable ## pour les tests
var ferme := false

func brancher(combat: Combat, est_hote: bool, rang: int, envoi: Callable) -> void:
	c = combat
	hote = est_hote
	moi = rang
	envoie = envoi
	c.lien = self
	nb = c.acteurs.size() if c.boss == null else c.acteurs.size() - 1
	_dit_veut.resize(nb * 2)
	for a in c.acteurs:
		if a.num >= nb: continue
		if not hote: a.ia = null
		elif a.vrai:
			a.ia = null
			if a.num != moi: invites[a.num] = {"seq": 0, "veut": Vector2.ZERO, "file": [], "vu": 0.0, "ack": -1, "act": 0, "rattrape": 0.0, "absent": false, "etat": false}

## Quelqu'un retrouve sa place : son compteur de gestes repart de zéro, on lui renvoie l'état.
func revient(rang: int) -> void:
	if not invites.has(rang): return
	var x: Dictionary = invites[rang]
	x.merge({"seq": 0, "ack": -1, "act": 0, "file": [], "etat": true, "rattrape": 0.6, "fait": 0, "adieu": false}, true)

func tient(a: Acteur) -> bool: return a.num < nb

static func arrondi(v: Vector2) -> Vector2: return Vector2(_i8(v.x), _i8(v.y)) / 127.0
static func _i8(x: float) -> int: return clampi(roundi(x * 127.0), -127, 127)
static func _angle(d: Vector2) -> int: return posmod(roundi(d.angle() / TAU * 65536.0), 65536)
static func _dir(q: int) -> Vector2: return Vector2.from_angle(q * TAU / 65536.0)
static func _dist(d: float) -> int: return clampi(roundi(d * 10.0), 1, 255)

# ------------------------------------------------------------ pendant un pas

## Tour d'un héros dans le pas en cours.
func joue(a: Acteur, dt: float) -> void:
	if hote:
		if a.ia:
			_note = true
			if a.vivant and a.etourdi <= 0.0: a.ia.pense(dt)
			_note = false
			a.veut = arrondi(a.veut)
		else:
			var i: Dictionary = invites.get(a.num, {})
			a.veut = arrondi((veut if a.num == moi else i.get("veut", Vector2.ZERO)).limit_length(1.0))
			var f: Array = _miens if a.num == moi else i.get("file", [])
			var k := 0
			while k < f.size():
				var x: Array = f[k]
				if _applique(a, x[0], x[1], x[2]):
					_cur.actes.append([a.num, x[0], x[1], x[2]])
					f.remove_at(k)
				else:
					x[3] += 1
					if x[3] > 5: f.remove_at(k)
					else: k += 1
		_cur.veut[a.num] = a.veut
	else:
		a.veut = _cur.veut[a.num]
		for x: Array in _cur.actes:
			if x[0] == a.num and x[1] < RELEVE: _applique(a, x[1], x[2], x[3])

var _miens: Array = [] ## mes coups, chez l'hôte : [type, angle, dist, essais]

func _applique(a: Acteur, t: int, q: int, d: int) -> bool:
	match t:
		TIR: return c._attaque(a, _dir(q), d / 10.0)
		SUPER: return c._lance_super(a, _dir(q), d / 10.0)
		SORT: return c._sort(a)
		RELEVE:
			a.vrai = false
			if hote: a.ia = c.nouvelle_ia(a)
			message.emit(a.num, "parti")
			return true
		REPREND:
			a.vrai = true
			if hote: a.ia = null
			message.emit(a.num, "revenu")
			return true
	return false

## Un héros veut frapper : bot de l'hôte, ou joueur de ce téléphone.
func coup(a: Acteur, t: int, dir: Vector2, dist: float) -> bool:
	if dir.length() < 0.01: dir = Vector2(sin(a.regard), cos(a.regard))
	var q := _angle(dir)
	var d := _dist(dist)
	if _note:
		if not _applique(a, t, q, d): return false
		_cur.actes.append([a.num, t, q, d])
		return true
	if a.num != moi or c.phase != "jeu": return false
	if hote:
		if _miens.size() < 3: _miens.append([t, q, d, 0])
		return true
	if _actes.size() > 3: return false
	_act += 1
	_actes.append([_act, t, q, d])
	_montre_coup(a, t, _dir(q))
	return true

## Mon coup se voit tout de suite, sans attendre l'hôte.
func _montre_coup(a: Acteur, t: int, dir: Vector2) -> void:
	if t != TIR or not a.vivant or a.etourdi > 0.0 or not a.actes.is_empty() or munitions(a) < 1.0 or a.delai > 0.1: return
	if c.regles and not c.regles.peut_tirer(a): return
	_annonces.append(0.0)
	regard_vue = atan2(dir.x, dir.y)
	_vise_vue = 0.3
	a.anim(Bestiaire.geste(a))
	c.son(Bestiaire.bruit_tir(a), a.p3(), -2.0)

func deja_joue(a: Acteur) -> bool:
	if hote or a.num != moi or _annonces.is_empty(): return false
	_annonces.pop_front()
	return true

## Munitions telles que le joueur doit les voir : celles déjà tirées ici sont parties.
func munitions(a: Acteur) -> float: return maxf(0.0, a.munitions - (_annonces.size() if a.num == moi and not hote else 0))

func bulle(a: Acteur, genre: String, txt: String) -> void:
	if a.num >= nb or not (hote or a.num == moi): return
	_env(-1, _paquet_bulle(a.num, genre, txt), true)

func _paquet_bulle(i: int, genre: String, txt: String) -> PackedByteArray:
	var b := PackedByteArray([66, i, ["emote", "mot", "danse"].find(genre)])
	if genre == "mot": # le numéro de la réplique, jamais son texte
		var k := Habitues.toutes_les_repliques().find(txt)
		b.append_array([k & 255, k >> 8 & 255])
		return b
	b.append_array(txt.left(40).to_utf8_buffer())
	return b

func aller_retour() -> float: return 0.0 if hote or not retard.is_valid() else float(retard.call(0))

func _env(dest: int, b: PackedByteArray, fiable := false) -> void:
	if envoie.is_valid(): envoie.call(dest, b, fiable)

# ------------------------------------------------------------ horloge

func avance(dt: float) -> void:
	temps += dt
	if hote: _avance_hote(dt)
	else: _avance_invite(dt)
	_images(dt)

func _un_pas() -> void:
	for a in c.acteurs: a.avant = a.pos
	c.avancer(PAS)

func _avance_hote(dt: float) -> void:
	for i: int in invites:
		var x: Dictionary = invites[i]
		x.vu += dt
		x.rattrape -= dt
		if x.vu > 0.5: x.veut = Vector2.ZERO
	_acc = minf(_acc + dt, PAS * 4.0)
	while _acc >= PAS:
		_acc -= PAS
		if c.phase == "jeu": _pas_hote()
		else: _un_pas()
	c.recule = PAS - _acc
	_t_env -= dt
	if journal.size() and _t_env <= 0.0 and temps - _derniere_neuve < 6.0:
		_t_env = 0.028
		_envoie_pas()

var _derniere_neuve := 0.0
func _pas_hote() -> void:
	_cur = {"veut": [], "actes": []}
	_cur.veut.resize(nb)
	_cur.veut.fill(Vector2.ZERO)
	for i: int in invites:
		var x: Dictionary = invites[i]
		var a := c.acteurs[i] if i < c.acteurs.size() and c.acteurs[i].num == i else _acteur(i)
		if a == null: continue
		if not x.absent and x.vu > ABSENT:
			x.absent = true
			x.file.clear()
			_applique(a, RELEVE, 0, 1)
			_cur.actes.append([i, RELEVE, 0, 1])
		elif x.absent and x.vu < 1.0 and x.ack >= pas - 45:
			x.absent = false
			_applique(a, REPREND, 0, 1)
			_cur.actes.append([i, REPREND, 0, 1])
	_un_pas()
	_empreintes = Etat.empreinte(c) if pas % 30 == 29 else 0
	journal.append(_ecrit(_cur, _empreintes))
	for i: int in invites: invites[i]["fait"] = invites[i].seq
	if trace.is_valid(): trace.call(self)
	pas += 1
	_derniere_neuve = temps
	if c.phase == "fin":
		var b := PackedByteArray([70, c.gagnant + 2, 0, 0, 0, 0])
		b.encode_s16(2, c.score[0])
		b.encode_s16(4, c.score[1])
		_env(-1, b, true)

func _acteur(i: int) -> Acteur:
	for a in c.acteurs:
		if a.num == i: return a
	return null

func _ecrit(p: Dictionary, emp: int) -> PackedByteArray:
	var b := PackedByteArray([0])
	for i in nb:
		var x := _i8(p.veut[i].x) & 255
		var y := _i8(p.veut[i].y) & 255
		if _dit_veut[i * 2] != x or _dit_veut[i * 2 + 1] != y:
			b[0] |= 1 << i
			_dit_veut[i * 2] = x
			_dit_veut[i * 2 + 1] = y
			b.append(x)
			b.append(y)
	var n: int = mini(p.actes.size(), 60)
	b.append(n | (128 if emp else 0))
	for k in n:
		var a: Array = p.actes[k]
		b.append_array([a[0] | a[1] << 4, a[2] & 255, a[2] >> 8, a[3]])
	if emp: b.append_array([emp & 255, emp >> 8 & 255, emp >> 16 & 255, emp >> 24 & 255])
	return b

## Longueur d'un pas dans un paquet, -1 s'il déborde.
func _longueur(b: PackedByteArray, o: int) -> int:
	if o >= b.size(): return -1
	var l := 1
	if b[o] >> nb: return -1
	for i in nb:
		if b[o] >> i & 1: l += 2
	if o + l >= b.size(): return -1
	var n := b[o + l]
	l += 1 + (n & 127) * 4 + (4 if n & 128 else 0)
	return l if o + l <= b.size() else -1

func _envoie_pas() -> void:
	var de := maxi(0, journal.size() - FENETRE)
	_env(-1, _bloc(de, journal.size()))
	# ceux qui ont un trou plus vieux que la fenêtre
	for i: int in invites:
		var x: Dictionary = invites[i]
		if x.vu > 2.0 or x.rattrape > 0.0 or x.ack >= de - 1: continue
		x.rattrape = 0.12
		if x.etat or journal.size() - x.ack > 150: _envoie_etat(i)
		else: _env(i, _bloc(x.ack + 1, mini(x.ack + 41, de)))

func _bloc(de: int, a: int) -> PackedByteArray:
	var b := PackedByteArray([80, 0, 0, 0, 0, 0, 0])
	b.encode_u32(1, de)
	b[5] = a - de
	var n := 0
	for i: int in invites:
		if a == journal.size():
			b.append(i)
			var o := b.size()
			b.resize(o + 6)
			b.encode_u32(o, invites[i].get("fait", 0))
			b.encode_u16(o + 4, invites[i].act)
			n += 1
	b[6] = n
	for k in range(de, a): b.append_array(journal[k])
	return b

func _envoie_etat(i: int) -> void:
	# de préférence quand aucun coup n'est en l'air dans les mains
	var x: Dictionary = invites[i]
	x["patience"] = x.get("patience", 0) + 1
	if x.patience < 12 and c.acteurs.any(func(a): return a.file.size() > 0): x.rattrape = 0.03; return
	x.patience = 0
	x.etat = false
	x.rattrape = 1.2
	var brut := Etat.prend(c)
	var z := brut.compress(FileAccess.COMPRESSION_DEFLATE)
	var b := PackedByteArray([69, 0, 0, 0, 0, 0, 0, 0, 0])
	b.encode_u32(1, pas)
	b.encode_u32(5, brut.size())
	for v in _dit_veut: b.append(v)
	b.append_array(z)
	_env(i, b, true)

# ------------------------------------------------------------ messages

## qui : rang du héros de l'expéditeur, -1 si inconnu.
func recoit(qui: int, b: PackedByteArray) -> void:
	if b.size() < 2: return
	match b[0]:
		71: if hote: _recoit_gestes(qui, b)
		80: if not hote: _recoit_pas(b)
		69: if not hote: _recoit_etat(b)
		70: if not hote and b.size() == 6 and b[1] < 9: _fin = b
		66: _recoit_bulle(qui, b)
		68: # on me demande l'état
			if hote and invites.has(qui): invites[qui].etat = true; invites[qui].rattrape = 0.0; _envoie_etat(qui)
		81: # quelqu'un s'en va pour de bon
			if hote:
				if invites.has(qui): invites[qui].vu = 99.0; invites[qui]["adieu"] = true
			else: seul("l'hôte est parti")

func _recoit_gestes(qui: int, b: PackedByteArray) -> void:
	if not invites.has(qui) or b.size() < 12 or invites[qui].get("adieu", false): return
	var x: Dictionary = invites[qui]
	x.vu = 0.0
	var s := b.decode_u32(1)
	var ack := b.decode_s32(7)
	if ack < journal.size() and ack >= -1 and (ack > x.ack or s > x.seq): x.ack = ack
	if s > x.seq:
		x.seq = s
		x.veut = Vector2(b.decode_s8(5), b.decode_s8(6)) / 127.0
	var n := b[11]
	if b.size() < 12 + n * 6 or n > 6: return
	for k in n:
		var o := 12 + k * 6
		var id := b.decode_u16(o)
		if id <= x.act: continue
		x.act = id
		if b[o + 2] <= SORT and x.file.size() < 6 and not x.absent: x.file.append([b[o + 2], b.decode_u16(o + 3), maxi(1, b[o + 5]), 0])

func _recoit_pas(b: PackedByteArray) -> void:
	if b.size() < 8: return
	silence = 0.0
	var de := b.decode_u32(1)
	var n := b[5]
	var o := 7
	if b.size() < 7 + b[6] * 7 or de > 40000: return
	for k in b[6]:
		if b[o] == moi:
			_seqs[de + n - 1] = b.decode_u32(o + 1)
			var act := b.decode_u16(o + 5)
			while _actes.size() and _actes[0][0] <= act: _actes.pop_front()
		o += 7
	for k in n:
		var l := _longueur(b, o)
		if l < 0: return
		var p := de + k
		if p >= pas and not recu.has(p): recu[p] = b.slice(o, o + l)
		dernier = maxi(dernier, p)
		o += l
	while recu.has(suite + 1): suite += 1

func _recoit_etat(b: PackedByteArray) -> void:
	if b.size() < 10 + nb * 2: return
	silence = 0.0
	var p := b.decode_u32(1)
	var taille := b.decode_u32(5)
	if taille > Etat.MAX or p < pas - 200 or p > 40000: return
	_etat_recu = {"p": p, "v": b.slice(9, 9 + nb * 2), "d": b.slice(9 + nb * 2).decompress(taille, FileAccess.COMPRESSION_DEFLATE)}

func _recoit_bulle(qui: int, b: PackedByteArray) -> void:
	if b.size() < 3 or b.size() > 170 or b[1] >= nb or b[2] > 2: return
	if hote and b[1] != qui: return
	var a := _acteur(b[1])
	if a == null or a.num == moi: return
	var txt := b.slice(3).get_string_from_utf8() if b.size() > 3 and b[2] != 1 else ""
	var g: String = ["emote", "mot", "danse"][b[2]]
	if g == "emote" and not Saison.EMOTES.has(txt): return
	if g == "mot": # seuls les habitués parlent, et ils sont chez l'hôte
		var l := Habitues.toutes_les_repliques()
		if hote or b.size() != 5 or b.decode_u16(3) >= l.size(): return
		txt = l[b.decode_u16(3)]
	if hote:
		if temps - float(invites.get(qui, {}).get("bulle", -9.0)) < 0.5: return
		if invites.has(qui): invites[qui]["bulle"] = temps
		_env(-1, b, true)
		for x in c.acteurs:
			if x.ia is IA: x.ia.entend(a, txt)
	if g == "danse": a.danse = 2.2; a.anim("emote")
	else: a.montre_bulle(g, txt)

# ------------------------------------------------------------ invité

func _avance_invite(dt: float) -> void:
	silence = 0.0 if c.phase == "intro" else silence + minf(dt, 0.25) # au réveil on écoute avant de conclure ; pendant le décompte, l'hôte n'a encore rien à dire
	_demande -= dt
	for k in range(_annonces.size() - 1, -1, -1):
		_annonces[k] += dt
		if _annonces[k] > 0.9: _annonces.remove_at(k) # l'hôte n'en a pas voulu
	if not _etat_recu.is_empty(): _pose_etat()
	# mes gestes partent à pas réguliers
	_acc_g = minf(_acc_g + dt, PAS * 3.0)
	while _acc_g >= PAS:
		_acc_g -= PAS
		seq += 1
		_prevoit()
		_envoie_gestes()
	if c.phase == "fin":
		_acc += dt
		while _acc >= PAS:
			_acc -= PAS
			_un_pas()
		c.recule = PAS - _acc
		attend = false
		return
	attend = c.phase == "jeu" and suite < pas and silence > 1.0
	if silence > PERDU:
		seul("plus de nouvelles de l'hôte")
		return
	if suite < pas: # rien à jouer
		if _fin.size(): _fin_t += dt
		if _fin_t > 0.6 and c.phase == "jeu": # on s'était écarté : c'est l'hôte qui compte les points
			c.score.assign([_fin.decode_s16(2), _fin.decode_s16(4)])
			c.termine(_fin[1] - 2)
			return
		horloge = float(pas)
		_marge = 0.0
		c.recule = 0.0
		return
	if c.phase == "intro": return # le décompte n'est pas fini, Partie lancera
	# on se tient juste assez loin derrière l'hôte pour ne jamais manquer de pas
	if horloge < pas - 1: horloge = pas - 1.0
	_marge = minf(_marge, suite + 1 - horloge)
	_marge_t += dt
	if _marge_t > 0.7:
		_marge_t = 0.0
		var e := _marge - 1.3
		rythme = 1.0 + clampf(e * 0.06, -0.08, 0.5)
		_marge = 99.0
	horloge += dt / PAS * rythme
	var retard_pas := suite - pas
	if retard_pas > 40: horloge = maxf(horloge, pas + minf(12.0, retard_pas - 6)) # gros retard : on rejoue vite
	var n := 0
	while pas <= suite and pas < horloge and n < 14 and c.phase == "jeu":
		_pas_invite()
		n += 1
	if n >= 14 or horloge > pas + 1.0: horloge = minf(horloge, pas + 1.0)
	c.recule = clampf(pas - horloge, 0.0, 1.0) * PAS

func _pas_invite() -> void:
	var b: PackedByteArray = recu[pas]
	recu.erase(pas)
	_cur = {"veut": [], "actes": []}
	var o := 1
	for i in nb:
		if b[0] >> i & 1:
			_dit_veut[i * 2] = b[o]
			_dit_veut[i * 2 + 1] = b[o + 1]
			o += 2
		_cur.veut.append(Vector2(_dit_veut.decode_s8(i * 2), _dit_veut.decode_s8(i * 2 + 1)) / 127.0)
	var q := b[o]
	o += 1
	for k in q & 127:
		var x: Array = [b[o] & 15, b[o] >> 4, b.decode_u16(o + 1), b[o + 3]]
		_cur.actes.append(x)
		if x[1] >= RELEVE and x[0] < nb: _applique(_acteur(x[0]), x[1], 0, 1)
		o += 4
	_un_pas()
	if q & 128 and c.phase == "jeu":
		var e := b.decode_u32(o)
		if Etat.empreinte(c) != e and _demande <= 0.0:
			_demande = 1.5
			_env(0, PackedByteArray([68, 0]), true)
	if trace.is_valid(): trace.call(self)
	pas += 1
	_reconcilie()

func _envoie_gestes() -> void:
	var b := PackedByteArray()
	b.resize(12)
	b[0] = 71
	b.encode_u32(1, seq)
	b.encode_s8(5, _i8(veut.x))
	b.encode_s8(6, _i8(veut.y))
	b.encode_s32(7, suite)
	b[11] = mini(6, _actes.size())
	for k in b[11]:
		var x: Array = _actes[k]
		b.append_array([x[0] & 255, x[0] >> 8, x[1], x[2] & 255, x[2] >> 8, x[3]])
	_env(0, b)

func _pose_etat() -> void:
	var e := _etat_recu
	_etat_recu = {}
	if e.p < pas and pas - e.p > 60: return
	if not Etat.pose(c, e.d):
		_demande = 0.0
		return
	recolle += 1
	_dit_veut = e.v
	var de := pas
	pas = e.p
	for k in recu.keys():
		if k < pas: recu.erase(k)
	suite = pas - 1
	while recu.has(suite + 1): suite += 1
	horloge = float(pas)
	_guide = false
	if c.phase == "intro": return
	# si on avait déjà vécu ces pas, on les rejoue sans bruit
	c.muet = true
	while pas < de and pas <= suite and c.phase == "jeu": _pas_invite()
	c.muet = false

## Plus d'hôte : la partie continue ici, les habitués prennent la place des absents.
func seul(pourquoi := "") -> void:
	if ferme: return
	ferme = true
	c.lien = null
	c.recule = 0.0
	for a in c.acteurs:
		if a.num < nb and a.num != moi:
			a.vrai = false
			a.ia = c.nouvelle_ia(a)
		a.decal = Vector2.ZERO
	message.emit(-1, pourquoi)

# ------------------------------------------------------------ mon héros répond tout de suite

func _libre(j: Acteur) -> bool:
	return c.phase == "jeu" and j.vivant and j.etourdi <= 0.0 and j.actes.is_empty() and j.enracine <= 0.0

func _prevoit() -> void:
	var j := c.joueur
	if j == null or not _libre(j):
		_guide = false
		_hist.clear()
		return
	if not _guide:
		_guide = true
		_prevu = j.pos + j.decal
		_pvit = j.vit
	_prevu_av = _prevu
	var cible := arrondi(veut.limit_length(1.0)) * j.vitesse_max()
	_pvit = _pvit.move_toward(cible, PAS * (34.0 if cible != Vector2.ZERO else 26.0))
	var d := (_pvit + j.pousse) * PAS
	if d != Vector2.ZERO: _prevu = c.glisse(_prevu, d, j.rayon * 0.9)
	_hist.append([seq, _prevu])
	if _hist.size() > 60: _hist.pop_front()

func _reconcilie() -> void:
	if not _seqs.has(pas - 1): return
	var s: int = _seqs[pas - 1]
	for k in _seqs.keys():
		if k < pas: _seqs.erase(k)
	while _hist.size() and _hist[0][0] < s: _hist.pop_front()
	if _hist.is_empty() or _hist[0][0] != s or not _guide: return
	var e: Vector2 = c.joueur.pos - _hist[0][1]
	var k := 1.0 if e.length() > 2.5 else 0.12
	_prevu += e * k
	if k < 1.0: _prevu_av += e * k
	else: _prevu_av = _prevu
	for h: Array in _hist: h[1] += e * k

var vit_vue := Vector2.ZERO
var regard_vue := 0.0
var _vise_vue := 0.0
## Allure à montrer pour mon héros : [vitesse, regard].
func allure(a: Acteur) -> Array:
	return [vit_vue, regard_vue] if a.num == moi and not hote and _guide else [a.vit, a.regard]

func _images(dt: float) -> void:
	var al := clampf(1.0 - c.recule / PAS, 0.0, 1.0)
	_vise_vue -= dt
	if not hote:
		vit_vue = _pvit
		if not _guide: regard_vue = c.joueur.regard
		elif _vise_vue <= 0.0 and _pvit.length() > 0.4: regard_vue = lerp_angle(regard_vue, atan2(_pvit.x, _pvit.y), 1.0 - exp(-14.0 * dt))
	for a in c.acteurs:
		var but := a.pos
		if a.avant.distance_to(a.pos) < 1.4: but = a.avant.lerp(a.pos, al)
		if a.num == moi and not hote and _guide: but = _prevu_av.lerp(_prevu, clampf(_acc_g / PAS, 0.0, 1.0))
		# un changement de source (fin de bond, recollage) s'efface en douceur, un vrai saut reste un saut
		var reste: Vector2 = a.get_meta("reste", Vector2.ZERO)
		var src := _guide and a.num == moi and not hote
		if a.has_meta("src") and a.get_meta("src") != src: reste = a.pos + a.decal - but
		if a.has_meta("vu") and a.num != moi:
			var saut: Vector2 = a.get_meta("vu") - but
			if saut.length() > 0.9 and saut.length() < 3.5 and a.actes.is_empty() and a.invuln <= 0.0: reste = saut
		if reste.length() > 3.0: reste = Vector2.ZERO
		reste *= exp(-11.0 * dt)
		a.set_meta("reste", reste)
		a.set_meta("src", src)
		a.set_meta("vu", but + reste)
		a.decal = but + reste - a.pos
