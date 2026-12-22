class_name Habitant extends Node3D
## Une personne de Sombreval : sa journée, son sommeil, ce qu'elle entend, sa peur du moment et sa raison qui s'use.
const Human = preload("res://kit/human/human.gd")
const PARTENT := ["berthe", "adele", "solene"]
const FINS := {"honore": "cower", "gaspard": "worry", "odile": "knit", "jeanne": "cry", "armand": "write", "hortense": "eat", "firmin": "worry", "lucas": "cower", "baptiste": "look", "anselme": "pray", "rose": "idle"}
const LANTERNE := 6.5

var id := ""
var d: Dictionary
var fiche: Dictionary       # Etat.personne(id)
var monde: Node
var village: Village
var maison: Maison
var h: Node3D
var etat := ""
var peur := 0.0
var sommeil := 1.0
var calme := 0.0            # secondes depuis la dernière frayeur
var ici: Maison             # maison où elle se trouve, null dehors
var piece := -1
var lit: Dictionary
var place: Dictionary
var parti := false
var reve_fait := false
var dispute_faite := false
var lanterne: MeshInstance3D
var lum: OmniLight3D
var souffle := 0.0          # la lanterne de l'abbé reste éteinte tant que > 0
var _ch := PackedVector3Array()
var _k := 0
var _vit := 1.1
var _fin: Callable
var _t := 0.0
var _duree := 0.0
var _cap := 0.0
var _habitude := {}
var parole := ""
var _bt := 0.0
var _muet := 0.0
var _scan := 0.0
var _couche := 0
var _coucher := 30.0
var _alerte = null
var _de: Transform3D
var _dort_en: Transform3D
var _parti_en_vue := false
var _lampe: Objet
var _rng := RandomNumberGenerator.new()

func naitre(m: Maison, data: Dictionary, k: int, mo: Node) -> void:
	maison = m; d = data; id = data["id"]; monde = mo; village = mo.village
	fiche = Etat.personne(id)
	name = "H_" + id
	_rng.seed = hash(id)
	lit = m.lits[mini(k if m.lits.size() < 3 else k, m.lits.size() - 1)]
	if not d["id"] in ["honore", "berthe", "armand", "hortense", "baptiste", "solene"]: lit = m.lits[0 if k == 0 else m.lits.size() - 1]
	h = Human.new()
	h.body = d["corps"]
	h.variant = absi(hash(id)) % 90 + 1
	if h.body == "fermier" or h.body == "anselme" or h.body == "grandmere": h.set_meta("lent", true)
	add_child(h)
	h.material.set_shader_parameter("tint", Color.WHITE)
	if d.get("abbe", false):
		lanterne = Human.prop("lantern")
		h.hold(lanterne, "lantern")
		lum = OmniLight3D.new()
		lum.light_color = Color("ffd58a"); lum.light_energy = 3.0; lum.omni_range = 9.0; lum.omni_attenuation = 1.1
		lum.position = Vector3(0.35, 1.15, -0.45)
		lum.light_cull_mask = 31
		add_child(lum)
		Fx.halo(lum, Vector3.ZERO, 1.5, Color(1.0, 0.72, 0.3, 0.55))

func brise() -> bool: return fiche["brise"]
func dort() -> bool: return etat == "dort"
func eveille() -> bool: return not dort() and not parti
func abbe() -> bool: return lanterne != null
func porte_flamme() -> bool: return abbe() and lum.visible
func tete() -> Vector3: return global_position + (Vector3(0, 0.35, 0) - global_basis.z * 1.35 if dort() else Vector3(0, 1.55, 0))
func buste() -> Vector3: return global_position + (Vector3(0, 0.25, 0) - global_basis.z * 0.9 if dort() else Vector3(0, 1.1, 0))

# ------------------------------------------------------------ phases

func commencer(phase: String) -> void:
	## Début de nuit ou de jour : chacun à sa place, sans qu'on le voie se déplacer.
	peur = 0.0; reve_fait = false; dispute_faite = false; _habitude.clear(); _alerte = null; calme = 99.0
	_ch.clear(); _fin = Callable()
	_lacher()
	h.pose = "auto"; h.sitting = 0.0; h.act = ""
	if brise() and id in PARTENT:
		partir_tout_de_suite()
		return
	if brise():
		_se_poser(_place_brisee())
		_attitude_brisee()
		return
	_coucher = _rng.randf_range(16.0, 48.0) if not abbe() else 125.0
	if phase == "nuit" and not abbe() and _rng.randf() < 0.45:
		_au_lit()
		return
	_se_poser(_choisir_place())
	_vaquer_ici(_rng.randf_range(4, 14))
	if abbe() and phase == "nuit": decider()

func partir_tout_de_suite() -> void:
	parti = true; visible = false; etat = "parti"; set_process(false)

func _se_poser(p: Dictionary) -> void:
	place = p
	if not p.is_empty(): p["pris"] = self
	global_transform = _pose_place(p)
	_cap = rotation.y
	_situer(true)

func _pose_place(p: Dictionary) -> Transform3D:
	return maison.global_transform * Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"])

func _lacher() -> void:
	if not place.is_empty() and place.get("pris") == self: place["pris"] = null
	place = {}

func _choisir_place(p := -1) -> Dictionary:
	var l := maison.places.filter(func(q): return (q["pris"] == null or q["pris"] == self) and q != place and (p < 0 or q["piece"] == p))
	if l.is_empty(): l = maison.places
	return l[_rng.randi() % l.size()]

func _place_brisee() -> Dictionary:
	var a: String = FINS.get(id, "cower")
	for q in maison.places:
		if q["assis"] == (a in ["knit", "write", "eat"]) and q["pris"] == null: return q
	return _choisir_place()

func _attitude_brisee() -> void:
	etat = "brise"
	var a: String = FINS.get(id, "cower")
	peur = 0.0
	h.sitting = 1.0 if a in ["knit", "write", "eat"] else 0.0
	if a in ["cower", "cry"]: h.pose = a
	else: h.act = a

func _au_lit() -> void:
	etat = "dort"; sommeil = 1.0
	h.sitting = 0.0; h.act = ""; h.speed = 0.0; h.pose = "sleep"
	global_transform = _lit_xf()
	_situer(true)
	var seul := true
	for q in maison.habitants:
		if q != self and q.piece == piece and q.ici == maison and not q.dort() and not q.parti: seul = false
	if seul and piece >= 0 and maison.pieces[piece]["lampe"]: maison.pieces[piece]["lampe"].eteindre()

func _lit_xf() -> Transform3D:
	return maison.global_transform * (lit["xf"] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, 0.57, 0.74))

func _nid(n: String) -> int: return village.ids["%s:%s" % [maison.d["id"], n]]

# ------------------------------------------------------------ décisions

func decider() -> void:
	if parti: return
	_lacher()
	h.sitting = 0.0; h.act = ""; h.pose = "auto"
	if brise():
		if id in PARTENT: _quitter()
		else:
			var p := _place_brisee()
			_aller_place(p, _attitude_brisee)
		return
	if abbe() and _alerte != null and monde.phase == "nuit":
		var m: Maison = _alerte
		_alerte = null
		etat = "secours"
		dire("abbe")
		aller(village.ids["%s:arg" % m.d["id"]] if m.piece_de(monde.joueur.global_position) < 2 else village.ids["%s:ch1" % m.d["id"]], null, 1.9, func(): _attendre("veille", 7.0))
		return
	if monde.phase == "nuit":
		if monde.temps > _coucher:
			etat = "va_au_lit"
			aller(_nid(lit["noeud"]), null, 1.0, func(): etat = "glisse"; _t = 0.0; _de = global_transform; _dort_en = _lit_xf())
			return
		if abbe():
			etat = "ronde"
			var l := village.maisons.filter(func(m): return m != maison)
			var m: Maison = l[_rng.randi() % l.size()]
			aller(village.ids["%s:dehors" % m.d["id"]], null, 1.15, func(): _attendre("veille", _rng.randf_range(2, 5)))
			return
	elif _rng.randf() < 0.30 and peur < 20.0:
		_sortir()
		return
	_aller_place(_choisir_place(), func(): _vaquer_ici(_rng.randf_range(9, 22)))

func _aller_place(p: Dictionary, apres: Callable) -> void:
	place = p
	p["pris"] = self
	etat = "va"
	aller(_nid(p["noeud"]), maison.to_global(p["pos"]), 1.05, func(): _cap = maison.global_rotation.y + p["yaw"]; apres.call())

func _vaquer_ici(t: float) -> void:
	etat = "vaque"; _t = 0.0; _duree = t
	if place.is_empty(): return
	h.sitting = 1.0 if place["assis"] else 0.0
	h.act = place["act"]

func _attendre(e: String, t: float) -> void:
	etat = e; _t = 0.0; _duree = t; h.speed = 0.0

func _sortir() -> void:
	etat = "va"
	var lieux: Array = village.flaneries
	var q: Dictionary = lieux[_rng.randi() % lieux.size()]
	aller(q["id"], q["pos"] + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)), 1.15, func():
		_cap = q["cap"] + _rng.randf_range(-0.5, 0.5)
		_attendre("dehors", _rng.randf_range(10, 20))
		if _rng.randf() < 0.7: dire("jour"))

func _quitter() -> void:
	etat = "quitte"
	aller(village.rue[0], Vector3(-58, 0, village.zr(-58)), 1.5, partir_tout_de_suite)

func aller(vers: int, fin, vit: float, apres := Callable()) -> void:
	_ch = village.chemin(global_position, ici, vers)
	if fin != null: _ch.append(fin)
	_k = 0; _vit = vit; _fin = apres
	h.sitting = 0.0; h.pose = "auto"
	# Ne pas revenir sur ses pas si le deuxième point est déjà devant, dans la même pièce.
	if _ch.size() > 1 and ici and ici.piece_de(_ch[0]) == piece and ici.piece_de(_ch[1]) == piece and global_position.distance_to(_ch[1]) < _ch[0].distance_to(_ch[1]): _k = 1

func _marcher(dt: float) -> bool:
	if _k >= _ch.size():
		h.speed = 0.0
		return true
	var but := _ch[_k]
	var v := but - global_position
	var plat := Vector2(v.x, v.z).length()
	var pas := _vit * dt
	if v.length() <= pas + 0.02:
		global_position = but
		_k += 1
	else:
		global_position += v.normalized() * pas
		if plat > 0.05: _cap = atan2(-v.x, -v.z)
	h.speed = _vit
	return false

# ------------------------------------------------------------ peur

func sombre() -> bool:
	if porte_flamme(): return false
	if ici: return not ici.eclairee(piece) and monde.phase == "nuit"
	if monde.phase == "jour": return false
	for r in village.reverberes:
		if r.allume and r.global_position.distance_to(global_position) < 5.0: return false
	return true

func seul() -> bool:
	for q in monde.habitants:
		if q != self and q.eveille() and q.ici == ici and q.piece == piece and q.global_position.distance_to(global_position) < 7.0: return false
	return true

func effrayer(v: float, sorte: String, de: Vector3) -> float:
	## Renvoie la peur réellement ressentie.
	if parti or brise() or etat in ["hurle", "fuit", "reve"]: return 0.0
	if d.get("rose", false):
		if _muet <= 0.0: dire("rose")
		return 0.0
	var k := 1.5 if sombre() else (0.75 if monde.phase == "nuit" else 0.7)
	if seul(): k *= 1.3
	if porte_flamme(): k *= 0.5
	k *= 1.0 + (100.0 - fiche["raison"]) / 200.0
	var n: float = _habitude.get(sorte, 0.0)
	k *= pow(0.62, n)
	_habitude[sorte] = n + 1.0
	var r := v * k
	peur = minf(100.0, peur + r)
	calme = 0.0
	if peur >= 100.0: terreur()
	return r

func entendre(pos: Vector3, portee: float, v: float, sorte: String, m: Maison, p: int, choc := true) -> void:
	if parti or brise() or etat == "reve": return
	var dist := pos.distance_to(global_position)
	var meme := m == ici and p == piece
	if m != ici: dist += 5.0
	elif not meme: dist += 2.5
	if dist > portee: return
	var att := 1.0 if meme else 0.55 * (1.0 - dist / portee) + 0.15
	if dort():
		sommeil -= att * portee * 0.045
		if sommeil <= 0.0: reveiller(pos, m, p)
		return
	var r := effrayer(v * att, sorte, pos)
	if etat in ["hurle", "fuit", "va_au_lit", "glisse", "leve", "terre", "dispute"] or d.get("rose", false): return
	if r > 6.0 and meme and choc and _rng.randf() < 0.6: h.startle()
	if r > 2.0 and _muet <= 0.0: dire("peur" if peur > 55 else ("casse" if sorte in ["jeter", "renverser", "casser", "tomber"] else "doute"))
	if peur > 72.0 and _rng.randf() < 0.5: return
	if m == maison or abbe(): chercher(pos, m, p)

func chercher(pos: Vector3, m: Maison, p: int) -> void:
	_lacher()
	etat = "cherche"; h.act = ""
	if m == ici and p == piece:
		_ch.clear(); _k = 0; h.sitting = 0.0; h.speed = 0.0
		_cap = atan2(-(pos.x - global_position.x), -(pos.z - global_position.z))
		_attendre("regarde", _rng.randf_range(2.5, 4.5))
		return
	aller(_noeud_de(m, p, pos), null, 1.25, func(): _attendre("regarde", _rng.randf_range(2.5, 5.0)))

func _noeud_de(m: Maison, p: int, pos: Vector3) -> int:
	if m == null:
		var b := 0
		var bd := 1e9
		for r in village.rue:
			var e := village.astar.get_point_position(r).distance_to(pos)
			if e < bd: bd = e; b = r
		return b
	var n := ""
	var nd := 1e9
	for k in m.noeuds:
		if k == "dehors" or k == "pied": continue
		var g := m.to_global(m.noeuds[k])
		if m.piece_de(g) != p: continue
		var e := g.distance_to(pos)
		if e < nd: nd = e; n = k
	return village.ids["%s:%s" % [m.d["id"], n if n != "" else "seuil"]]

func reveiller(pos: Vector3, m: Maison, p: int, cauchemar := false) -> void:
	if not dort(): return
	sommeil = 0.0
	etat = "leve"; _t = 0.0
	_de = global_transform
	h.pose = "auto"
	var g := maison.to_global(maison.noeuds[lit["noeud"]])
	_cap = atan2(-(g.x - global_position.x), -(g.z - global_position.z))
	_dort_en = Transform3D(Basis(Vector3.UP, _cap), g)
	calme = 0.0
	if cauchemar: dire("reveil"); peur = maxf(peur, 45.0); h.scream(); Son.joue("gasp_f" if feminin() else "gasp_m", tete())
	else: dire("doute"); peur = maxf(peur, 14.0)
	_fin = func():
		if cauchemar: _attendre("regarde", 6.0)
		else: chercher(pos, m, p)

func feminin() -> bool: return d["corps"] in ["domestique", "fille", "grandmere", "paysanne", "bourgeoise", "chasseuse", "heritiere"]

func terreur() -> void:
	if etat in ["hurle", "fuit"]: return
	if dort(): h.pose = "auto"; global_position = maison.to_global(maison.noeuds[lit["noeud"]])
	_lacher()
	_ch.clear(); _fin = Callable()
	h.sitting = 0.0; h.act = ""; h.speed = 0.0
	etat = "hurle"; _t = 0.0; _duree = 1.25
	h.fright = 1.0
	h.scream()
	Son.joue("scream_f" if feminin() else "scream_m", tete(), 3.0, 1.12 if d["corps"] in ["fille", "jeune"] else 1.0)
	dire("terreur")
	peur = 100.0
	monde.sur_cri(self)
	perdre(11.0)

func perdre(n: float) -> void:
	if brise() or parti: return
	fiche["raison"] = maxf(0.0, fiche["raison"] - n)
	if fiche["raison"] <= 0.0:
		fiche["brise"] = true
		monde.sur_brise(self)
		if etat == "dort" or etat == "vaque" or etat == "regarde": _t = 0.0; _duree = 2.0; if etat == "dort": reveiller(global_position, maison, piece, true)

func _fuir() -> void:
	etat = "fuit"
	var choix := []
	if ici:
		choix.append(village.ids["%s:dehors" % ici.d["id"]])
		choix.append(village.ids["%s:dehors" % ici.d["id"]])
		for n in (["ch1", "pc1"] if piece < 2 else ["arg", "at1"]): choix.append(village.ids["%s:%s" % [ici.d["id"], n]])
	else: choix = [_nid("arg"), _nid("ch1")]
	var v: int = choix[_rng.randi() % choix.size()]
	aller(v, null, _rng.randf_range(3.3, 4.0) * (0.75 if h.has_meta("lent") else 1.0), func(): _attendre("terre", _rng.randf_range(4.5, 7.0)))

func appeler(pos: Vector3) -> void:
	## Murmure : la voix attire, et fait peur doucement.
	if parti or brise(): return
	if dort():
		peur = minf(90.0, peur + 14.0); sommeil -= 0.12
		if sommeil <= 0.0: reveiller(pos, maison, piece)
		return
	if d.get("rose", false): dire("rose"); return
	if etat in ["hurle", "fuit", "dispute", "leve", "glisse", "terre"]: return
	effrayer(10.0, "murmure", pos)
	if etat == "hurle": return
	dire("murmure")
	var m := village.maison_de(pos)
	chercher(pos, m, m.piece_de(pos) if m else -1)

func se_disputer(avec: Habitant, premier: bool) -> void:
	_lacher(); _ch.clear(); _fin = Callable()
	h.sitting = 0.0; h.act = ""; h.speed = 0.0; h.pose = "auto"
	dispute_faite = true
	var v := avec.global_position - global_position
	_cap = atan2(-v.x, -v.z)
	_attendre("dispute", 6.5)
	_t = 0.0 if premier else -1.6
	dire("discorde" if premier else "dispute")
	perdre(14.0)
	peur = minf(95.0, peur + 15.0)

func dire(k: String) -> void:
	if not is_inside_tree() or parti: return
	var l: Array = Donnees.PAROLES[k]
	parole = l[_rng.randi() % l.size()]
	_bt = 3.2 + parole.length() * 0.035
	_muet = 4.0
	if k in ["doute", "peur", "murmure"]: Son.joue("gasp_f" if feminin() else "gasp_m", tete(), -10.0)

# ------------------------------------------------------------ à chaque image

func _situer(force := false) -> void:
	if etat == "reve": return
	ici = maison if maison.piece_de(global_position) >= 0 else village.maison_de(global_position)
	piece = ici.piece_de(global_position) if ici else -1
	var c := 1
	if ici:
		c = Maison.COUCHES[piece]
		if global_position.distance_to(ici.to_global(ici.noeuds["seuil"])) < 1.2: c |= 1
		if piece == 0 or piece == 2:
			if global_position.distance_to(ici.to_global(ici.noeuds["pied"])) < 3.2 or global_position.distance_to(ici.to_global(ici.noeuds["haut"])) < 1.4: c = 2 | 8
	if h._cover: h._cover.layers = c
	if c != _couche or force:
		_couche = c
		for n in h.find_children("*", "GeometryInstance3D", true, false): n.layers = c

func _portes() -> void:
	if ici == null and global_position.distance_to(maison.position) > 9.0 and not abbe() and etat != "quitte": return
	var m := ici if ici else village.maison_proche(global_position)
	if m == null: return
	for o in m.portes:
		if o.point().distance_to(global_position + Vector3.UP) < 1.35: o.ouvrir()

func _process(dt: float) -> void:
	if monde.fige: 
		h.speed = 0.0
		return
	_t += dt
	_muet -= dt
	calme += dt
	souffle = maxf(0.0, souffle - dt)
	for k in _habitude: _habitude[k] = maxf(0.0, _habitude[k] - dt / 22.0)
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.12 + _rng.randf() * 0.04
		_situer()
		if h.speed > 0.1: _portes()
		if abbe():
			lum.visible = monde.phase == "nuit" and souffle <= 0.0 and not dort() and not brise() and not etat in ["fuit", "terre", "glisse"]
			lanterne.visible = not dort() and not (brise())
			if etat in ["ronde", "veille", "chasse"]: _guetter()
	# Présence : l'air se glace près d'elle.
	var j: Node3D = monde.joueur
	if j and eveille() and not brise() and not etat in ["hurle", "fuit"] and j.piece == piece and j.maison == ici and not d.get("rose", false):
		var dist := j.global_position.distance_to(global_position)
		if dist < 2.6 and not porte_flamme():
			peur = minf(99.0, peur + dt * (5.0 if sombre() else 1.6) * (1.0 - dist / 3.2) * 2.0)
			calme = minf(calme, 1.0)
	if calme > 3.0: peur = maxf(0.0, peur - dt * (2.2 if dort() else 4.5))
	h.fright = move_toward(h.fright, clampf(peur / 100.0, 0.0, 0.84) if etat != "terre" and etat != "hurle" else 1.0, dt * 2.0)
	_bt -= dt
	match etat:
		"va", "va_au_lit", "cherche", "fuit", "ronde", "secours", "chasse", "quitte", "rallume":
			if _marcher(dt):
				var f := _fin
				_fin = Callable()
				if f.is_valid(): f.call()
				else: decider()
		"vaque":
			if _t > _duree: decider()
			elif monde.phase == "nuit" and ici and piece >= 0 and _t > 2.5 and not ici.eclairee(piece) and ici.pieces[piece]["lampe"]: _rallumer()
		"regarde":
			if _t > _duree:
				if ici and monde.phase == "nuit" and not ici.eclairee(piece) and peur < 70.0 and ici.pieces[piece]["lampe"]: _rallumer()
				else:
					if peur < 25.0 and _muet <= 0.0: dire("calme")
					decider()
		"veille", "dehors", "dispute":
			if etat == "dispute" and _t > 2.6 and _t - dt <= 2.6: dire("dispute")
			if _t > _duree: decider()
		"terre":
			if _t > _duree: peur = minf(peur, 48.0); decider()
		"hurle":
			if _t > _duree: _fuir()
		"leve":
			var k := smoothstep(0.0, 1.0, _t / 0.9)
			global_transform = _de.interpolate_with(_dort_en, k)
			if _t > 0.9:
				var f := _fin
				_fin = Callable()
				if f.is_valid(): f.call()
				else: decider()
			return
		"glisse":
			global_transform = _de.interpolate_with(_dort_en, smoothstep(0.0, 1.0, _t / 0.8))
			if _t > 0.8: _au_lit()
			return
		"dort":
			sommeil = minf(1.0, sommeil + dt * 0.03)
			return
		"brise":
			if d.get("rose", false) and j and j.piece == piece and j.maison == ici:
				_cap = atan2(-(j.global_position.x - global_position.x), -(j.global_position.z - global_position.z))
	rotation = Vector3(0, lerp_angle(rotation.y, _cap, 1.0 - exp(-7.0 * dt)), 0)

func _rallumer() -> void:
	_lampe = ici.pieces[piece]["lampe"]
	_lacher()
	h.act = ""; h.sitting = 0.0
	if _muet <= 0.0: dire("lumiere")
	etat = "rallume"
	var m := ici
	var o := _lampe
	aller(_noeud_de(m, piece, o.point()), null, 1.15, func():
		_cap = atan2(-(o.point().x - global_position.x), -(o.point().z - global_position.z))
		h.act = "shelf"
		_attendre("dehors", 1.8)
		Son.joue("allumette", o.point(), -4.0)
		get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(o) and etat == "dehors" and o.global_position.distance_to(global_position) < 4.5: o.allumer()))

# ------------------------------------------------------------ l'abbé

func alerter(m: Maison) -> void:
	if not abbe() or brise() or m == null or etat in ["dort", "hurle", "fuit", "terre", "glisse", "leve"]: return
	_alerte = m
	if etat in ["ronde", "veille", "vaque", "va"]: decider()

func voit(j: Node3D) -> bool:
	if not porte_flamme(): return false
	var dist := j.global_position.distance_to(global_position)
	if dist > LANTERNE: return false
	return j.maison == ici and (ici == null or j.piece == piece)

func _guetter() -> void:
	var j: Node3D = monde.joueur
	if j == null: return
	var dist := j.global_position.distance_to(global_position)
	if etat != "chasse" and voit(j):
		if _muet <= 0.0: dire("abbe")
		etat = "chasse"; _t = 0.0
		_scan = 0.3
	if etat == "chasse":
		if dist > 11.0 or _t > 14.0 or j.maison != ici and dist > 5.0: decider(); return
		if dist > 1.6 and (_k >= _ch.size() or fmod(_t, 1.2) < 0.2):
			aller(_noeud_de(j.maison, j.piece, j.global_position), null, 1.75, func(): _attendre("veille", 1.5))
