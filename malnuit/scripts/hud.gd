class_name Hud extends Control
## L'écran de jeu : manette flottante, boutons d'encre, essence, heure, cœurs vus à travers les murs. Tout est tracé ici.
const ROMAIN = preload("res://fonts/IMFePIrm28P.ttf")
const ITALIQUE = preload("res://fonts/IMFePIit28P.ttf")
const PETITES = preload("res://fonts/IMFePIsc28P.ttf")
const OS_ := Color("e9dfca")
const SANG := Color("c8402e")
const FROID := Color("9fbce8")
var monde: Node
var u := 1.0
var bord := Rect2()
var boutons := {}
var doigts := {}               # index -> ["manette"/"vue"/nom, position]
var ancre := Vector2.ZERO
var pouce := Vector2.ZERO
var presse := {}
var fondu := 0.0               # noir
var fondu_but := 0.0
var _encre: Texture2D
var _halo: Texture2D
var _fumee: Texture2D
var _t := 0.0
var _mots := []                # [texte, sous-texte, temps]
var _gains := []
var _manque := 0.0
var _conseil := ""
var _conseil_a := 0.0
var _essence := 1.0
var _coeur := 0.0
var _verbe := ""
var _verbe_a := 0.0
var actif := false
var reve: Node = null

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_halo = Fx.tex_halo(); _fumee = Fx.tex_fumee(); _encre = _tache()
	resized.connect(_placer)
	_placer()

static func _tache() -> Texture2D:
	var n := FastNoiseLite.new(); n.seed = 9; n.frequency = 0.022; n.fractal_octaves = 3
	var im := Image.create_empty(192, 192, false, Image.FORMAT_RGBA8)
	for y in 192:
		for x in 192:
			var p := (Vector2(x, y) - Vector2(95.5, 95.5)) / 96.0
			var a := p.angle()
			var q := n.get_noise_2d(cos(a) * 60 + x * 0.35, sin(a) * 60 + y * 0.35)
			var r := p.length() + q * 0.16
			var c := smoothstep(0.92, 0.70, r) * 0.60 + 0.22 * smoothstep(1.0, 0.8, r)
			var l := exp(-pow((r - 0.76) / 0.022, 2.0)) * (0.35 + 0.65 * smoothstep(-0.2, 0.3, n.get_noise_2d(cos(a) * 90 + 300, sin(a) * 90)))
			im.set_pixel(x, y, Color(0.03, 0.035, 0.05).lerp(OS_, l * 0.75) * Color(1, 1, 1, 0) + Color(0, 0, 0, clampf(c + l * 0.6, 0, 1)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _placer() -> void:
	u = size.y / 720.0
	var s := DisplayServer.get_display_safe_area()
	var f := DisplayServer.window_get_size()
	var g := 22.0 * u
	var d := 22.0 * u
	if OS.has_feature("mobile") and f.x > 0:
		var k := size.x / f.x
		g = maxf(g, s.position.x * k + 8 * u); d = maxf(d, (f.x - s.end.x) * k + 8 * u)
	bord = Rect2(g, 18 * u, size.x - g - d, size.y - 36 * u)
	var c := Vector2(bord.end.x - 88 * u, bord.end.y - 92 * u)
	boutons = {
		"hanter": [c, 68.0 * u], "apparition": [c + Vector2(-150, 12) * u, 47.0 * u], "murmure": [c + Vector2(-118, -104) * u, 47.0 * u], "fracas": [c + Vector2(-6, -152) * u, 47.0 * u],
		"haut": [Vector2(bord.end.x - 34 * u, bord.end.y - 392 * u), 33.0 * u], "bas": [Vector2(bord.end.x - 34 * u, bord.end.y - 316 * u), 33.0 * u],
		"pause": [Vector2(bord.end.x - 26 * u, bord.position.y + 26 * u), 27.0 * u], "livre": [Vector2(bord.end.x - 96 * u, bord.position.y + 26 * u), 27.0 * u]}

func visible_(k: String) -> bool:
	if reve: return k in ["hanter", "pause"]
	if k == "fracas": return Etat.a("fracas")
	return true

func lacher_tout() -> void:
	doigts.clear(); presse.clear(); pouce = Vector2.ZERO
	if monde.joueur: monde.joueur.entree = Vector2.ZERO; monde.joueur.montee = 0.0

func _input(e: InputEvent) -> void:
	if not actif: return
	if e is InputEventScreenTouch:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		if e.pressed:
			for k in boutons:
				if visible_(k) and p.distance_to(boutons[k][0]) < boutons[k][1] * 1.18:
					doigts[e.index] = [k, p]; presse[k] = true
					monde.bouton(k)
					return
			if p.x < size.x * 0.45:
				for i in doigts:
					if doigts[i][0] == "manette": return
				doigts[e.index] = ["manette", p]; ancre = p; pouce = Vector2.ZERO
			else: doigts[e.index] = ["vue", p]
		elif doigts.has(e.index):
			var k: String = doigts[e.index][0]
			if k == "manette": pouce = Vector2.ZERO
			presse.erase(k)
			doigts.erase(e.index)
	elif e is InputEventScreenDrag and doigts.has(e.index):
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		var q: Array = doigts[e.index]
		if q[0] == "manette":
			var r := 78.0 * u
			var v := p - ancre
			if v.length() > r * 1.35: ancre = p - v.normalized() * r * 1.35
			pouce = ((p - ancre) / r).limit_length()
		elif q[0] == "vue" or q[0] in ["hanter", "apparition", "murmure", "fracas"]:
			monde.tourner((p - q[1]) / u)
		q[1] = p

func mot(texte: String, sous := "") -> void:
	_mots.append([texte, sous, 0.0])
	if _mots.size() > 4: _mots.remove_at(1)

func gain(n: int, pourquoi: String) -> void:
	_gains.append(["+%d" % n, pourquoi, 0.0])
	if _gains.size() > 4: _gains.pop_front()

func conseil(t: String) -> void:
	if t != _conseil and t != "": _conseil_a = 0.0; _conseil = t
	elif t == "": _conseil = ""

func manque() -> void: _manque = 1.0

func _process(dt: float) -> void:
	_t += dt
	fondu = move_toward(fondu, fondu_but, dt * 1.4)
	_manque = maxf(0, _manque - dt * 1.5)
	_conseil_a = minf(1.0, _conseil_a + dt * 1.2)
	for m in _gains: m[2] += dt
	# Une annonce à la fois : la suivante attend, mais presse un peu celle qui est à l'écran.
	if not _mots.is_empty():
		_mots[0][2] += dt
		if _mots.size() > 1 and _mots[0][2] > 2.4 and _mots[0][2] < 4.0: _mots[0][2] = 4.0
	_mots = _mots.filter(func(m): return m[2] < 5.0)
	_gains = _gains.filter(func(m): return m[2] < 2.6)
	var j = monde.joueur
	if j and actif:
		var cl := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		var e := pouce if pouce != Vector2.ZERO else cl
		if reve: reve.entree = e
		else:
			j.entree = e
			j.montee = float(presse.has("haut")) - float(presse.has("bas"))
		_essence = lerpf(_essence, (reve.vie if reve else j.essence / j.maxi_()), 1.0 - exp(-8.0 * dt))
		var v: String = reve.verbe() if reve else j.verbe()
		if v != "": _verbe = v
		_verbe_a = move_toward(_verbe_a, 1.0 if v != "" else 0.0, dt * 6.0)
	queue_redraw()

func _txt(f: Font, p: Vector2, t: String, taille: float, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, l := -1.0, ombre := true) -> void:
	var s := maxi(1, int(taille * u))
	if al == HORIZONTAL_ALIGNMENT_CENTER and l < 0: l = 900 * u; p.x -= l / 2
	if al == HORIZONTAL_ALIGNMENT_RIGHT and l < 0: l = 700 * u; p.x -= l
	if ombre: draw_string_outline(f, p, t, al, l, s, int(7 * u), Color(0.01, 0.01, 0.02, 0.55 * c.a))
	draw_string(f, p, t, al, l, s, c)

func _trait(a: Vector2, b: Vector2, k: float, c: Color, h: float) -> void:
	## Une barre tracée au pinceau : le bord tremble, le bout s'effile.
	var n := 26
	var haut := PackedVector2Array(); var bas := PackedVector2Array()
	for i in n + 1:
		var x := float(i) / n
		if x > k: x = k
		var p := a.lerp(b, x)
		var w := h * (0.72 + 0.28 * sin(i * 2.3) * cos(i * 1.1)) * smoothstep(0.0, 0.03, x + 0.012) * smoothstep(k + 0.002, k - 0.05, x)
		haut.append(p - Vector2(0, w)); bas.append(p + Vector2(0, w * 0.8))
		if x >= k: break
	bas.reverse(); haut.append_array(bas)
	if k > 0.03 and haut.size() > 6: 
		for i in range(1, haut.size() / 2):
			var o := haut.size() - 1 - i
			draw_colored_polygon(PackedVector2Array([haut[i - 1], haut[i] + Vector2(0.01, 0), haut[o], haut[o + 1] + Vector2(-0.01, 0.01)]), c) if haut[i - 1].distance_to(haut[o + 1]) > 0.5 and haut[i].distance_to(haut[o]) > 0.5 and haut[i].distance_to(haut[i - 1]) > 0.3 else null

func _draw() -> void:
	if size.y < 10.0: return
	if monde.joueur and actif and monde.joueur._vue <= 0.0:
		if monde.etat == "jeu" and not reve: _coeurs()
		_jauges()
		_boutons()
	_messages()
	if fondu > 0.001: draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.004, 0.007, fondu))

func _coeurs() -> void:
	var cam: Camera3D = monde.joueur.cam
	var j: Esprit = monde.joueur
	var proche: Habitant = null
	var pd := 5.5
	for h: Habitant in monde.habitants:
		if h.parti: continue
		var b := h.buste()
		var d := j.coeur().distance_to(b)
		if d < pd and h.ici == j.maison and h.piece == j.piece: pd = d; proche = h
		if d > 30.0 or cam.is_position_behind(b): continue
		var p := cam.unproject_position(b)
		var al := clampf((30.0 - d) / 12.0, 0, 1) * (0.35 if h.brise() else 0.85)
		var bat := 0.85 + 0.15 * sin(_t * (3.0 + h.peur * 0.12) + d)
		var c := (FROID if h.dort() else Color("e8a455")).lerp(Color("ff3b22"), clampf(h.peur / 80.0, 0, 1))
		if h.brise(): c = Color(0.5, 0.52, 0.56)
		var r := clampf(150.0 / maxf(d, 3.0), 9.0, 30.0) * u * bat
		draw_texture_rect(_halo, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false, Color(c, al * (0.55 if d > 3.0 else 0.25)))
	var pris: Array[Rect2] = []
	if not _mots.is_empty(): pris.append(Rect2(size.x / 2 - 330 * u, size.y * 0.30 - 44 * u, 660 * u, 92 * u))
	for h: Habitant in monde.habitants:
		if h._bt <= 0.0 or h.parti: continue
		var t := h.tete() + Vector3.UP * 0.42
		var d := cam.global_position.distance_to(t)
		if d > 16.0 or cam.is_position_behind(t): continue
		var p := cam.unproject_position(t)
		p.x = clampf(p.x, bord.position.x + 190 * u, bord.end.x - 190 * u); p.y = clampf(p.y, 128 * u, size.y - 150 * u)
		# Deux répliques ne s'écrivent jamais l'une sur l'autre.
		var ta := clampf(150.0 / d, 21, 32)
		var la := ITALIQUE.get_string_size(h.parole, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(ta * u))).x
		var place := false
		for k in [0, -1, 1, -2, 2, 3, -3, 4]:
			var re := Rect2(p.x - la / 2, p.y + (k * 38 - 28) * u, la, 36 * u)
			if re.position.y < 90 * u or pris.any(func(q): return q.intersects(re)): continue
			pris.append(re); p.y += k * 38 * u; place = true
			break
		if not place: continue
		_txt(ITALIQUE, p, h.parole, ta, Color(OS_, clampf(h._bt * 2.0, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER)
	if monde.noeud_visible: _repere(monde.noeud_visible.global_position, "Le nœud", SANG)
	if monde.rose_puits: _repere(monde.rose_puits.global_position + Vector3.UP * 1.6, "Rose", FROID)
	elif monde.but_maison: _repere(monde.but_maison.position + Vector3.UP * 5.0, "", Color(0.8, 0.75, 0.6))
	if proche:
		var o := Vector2(size.x / 2, bord.position.y + 34 * u)
		_txt(PETITES, o, proche.d["nom"], 27, OS_, HORIZONTAL_ALIGNMENT_CENTER)
		var etat := "brisé" if not proche.feminin() else "brisée"
		if not proche.brise():
			etat = "endormi" if proche.dort() else ("terrifié" if proche.peur > 70 else ("inquiet" if proche.peur > 25 else "tranquille"))
			if proche.feminin(): etat = {"endormi": "endormie", "terrifié": "terrifiée", "inquiet": "inquiète"}.get(etat, etat)
			var l := 118.0 * u
			var y := 60 * u + bord.position.y
			_txt(ITALIQUE, Vector2(size.x / 2 - l - 14 * u, y + 6 * u), "peur", 19, Color(OS_, 0.75), HORIZONTAL_ALIGNMENT_RIGHT)
			_trait(Vector2(size.x / 2 - l, y), Vector2(size.x / 2 - 8 * u, y), 1.0, Color(0, 0, 0, 0.45), 4.5 * u)
			_trait(Vector2(size.x / 2 - l, y), Vector2(size.x / 2 - 8 * u, y), proche.peur / 100.0, SANG, 4.0 * u)
			_trait(Vector2(size.x / 2 + 8 * u, y), Vector2(size.x / 2 + l, y), 1.0, Color(0, 0, 0, 0.45), 4.5 * u)
			_trait(Vector2(size.x / 2 + 8 * u, y), Vector2(size.x / 2 + l, y), proche.fiche["raison"] / 100.0, OS_, 4.0 * u)
			_txt(ITALIQUE, Vector2(size.x / 2 + l + 14 * u, y + 6 * u), "raison", 19, Color(OS_, 0.75))
			_txt(ITALIQUE, Vector2(size.x / 2, y + 30 * u), etat, 20, Color(OS_, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
		else: _txt(ITALIQUE, o + Vector2(0, 26 * u), etat, 20, Color(OS_, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	elif j.maison: _txt(PETITES, Vector2(size.x / 2, bord.position.y + 34 * u), j.maison.d["nom"], 24, Color(OS_, 0.75), HORIZONTAL_ALIGNMENT_CENTER)

func _repere(p3: Vector3, t: String, c: Color) -> void:
	var cam: Camera3D = monde.joueur.cam
	var q := cam.global_transform.affine_inverse() * p3
	var p := cam.unproject_position(p3) if q.z < -0.1 else Vector2(size.x * (0.0 if q.x < 0 else 1.0), size.y * 0.5)
	p = p.clamp(Vector2(bord.position.x + 30 * u, 110 * u), Vector2(bord.end.x - 90 * u, size.y - 230 * u))
	var b := 0.7 + 0.3 * sin(_t * 3.0)
	draw_texture_rect(_halo, Rect2(p - Vector2(34, 34) * u, Vector2(68, 68) * u), false, Color(c, 0.55 * b))
	draw_arc(p, 8 * u, 0, TAU, 20, Color(c.lightened(0.3), b), 2.0 * u, true)
	if t != "": _txt(ITALIQUE, p + Vector2(0, 34 * u), "%s, %d m" % [t, int(monde.joueur.global_position.distance_to(p3))], 19, Color(OS_, 0.85), HORIZONTAL_ALIGNMENT_CENTER)

func _jauges() -> void:
	var o := bord.position + Vector2(8, 22) * u
	# Essence.
	var l := 236.0 * u
	var tr := Vector2(sin(_t * 60.0) * 4.0 * u * _manque, 0)
	var c := Color("b8c8e6").lerp(Color("ff7a3a"), clampf(monde.joueur.brule + _manque, 0, 1)) if not reve else Color("e6c98a")
	_trait(o + Vector2(0, 2 * u) + tr, o + Vector2(l, 2 * u) + tr, 1.0, Color(0.01, 0.012, 0.02, 0.6), 9.0 * u)
	_trait(o + tr, o + Vector2(l, 0) + tr, clampf(_essence, 0, 1), c, 7.0 * u)
	_txt(ITALIQUE, o + Vector2(2, 32) * u, "essence" if not reve else "emprise", 20, Color(OS_, 0.8))
	if reve: _txt(PETITES, Vector2(size.x / 2, bord.position.y + 34 * u), reve.titre(), 28, OS_, HORIZONTAL_ALIGNMENT_CENTER); _txt(ITALIQUE, Vector2(size.x / 2, bord.position.y + 62 * u), reve.compte(), 21, Color(OS_, 0.85), HORIZONTAL_ALIGNMENT_CENTER); return
	_txt(PETITES, o + Vector2(94, 33) * u, "effroi", 20, Color(OS_, 0.8))
	_txt(ROMAIN, o + Vector2(150, 34) * u, str(Etat.effroi), 26, Color("e0523c"))
	# Cadran : la lune ou le soleil glisse sur un arc.
	var m := o + Vector2(294, 26) * u
	draw_arc(m, 27 * u, PI, TAU, 24, Color(OS_, 0.55), 1.6 * u, true)
	var k := clampf(monde.temps / monde.duree(), 0, 1)
	var a := PI + PI * k
	var p := m + Vector2(cos(a), sin(a)) * 27 * u
	draw_circle(p, 7.5 * u, Color("f2c46a") if monde.phase == "jour" else Color("dfe7f5"), true, -1.0, true)
	if monde.phase == "nuit": draw_circle(p + Vector2(3.4, -1.5) * u, 6.2 * u, Color(0.05, 0.06, 0.1), true, -1.0, true)
	_txt(ITALIQUE, m + Vector2(36, 2) * u, ("Nuit %d" if monde.phase == "nuit" else "Jour %d") % Etat.jour, 21, Color(OS_, 0.85))

func _boutons() -> void:
	for k in boutons:
		if not visible_(k): continue
		var c: Vector2 = boutons[k][0]
		var r: float = boutons[k][1]
		var ok := true
		var rec := 0.0
		if not reve and k in ["hanter", "apparition", "murmure", "fracas"]:
			ok = monde.joueur.essence >= monde.joueur.cout(k)
			rec = monde.joueur.recharge[k]
			if k == "hanter": ok = ok and monde.joueur.cible != null
		elif reve and k == "hanter": ok = reve.verbe() != ""
		var al := 1.0 if ok else 0.42
		var s := r * 1.32 * (0.93 if presse.has(k) else 1.0)
		draw_texture_rect(_encre, Rect2(c - Vector2(s, s), Vector2(s, s) * 2), false, Color(1, 1, 1, 0.55 + 0.45 * al))
		if k == "hanter" and ok: draw_arc(c, r * 1.02, 0, TAU, 48, Color(FROID, 0.35 + 0.25 * sin(_t * 4.0)), 2.4 * u, true)
		var t: float = {"apparition": 5.0, "murmure": 2.6, "fracas": 9.0}.get(k, 0.0)
		if rec > 0.0 and t > 0.0: draw_arc(c, r * 0.98, -PI / 2, -PI / 2 + TAU * (1.0 - rec / t), 40, Color(OS_, 0.8), 3.0 * u, true)
		_icone(k, c, r * 0.44, Color(OS_, al * (0.45 if rec > 0 and t > 0 else 1.0)))
		if k in ["apparition", "murmure", "fracas"]: _txt(ITALIQUE, c + Vector2(0, r * 1.12 + 6 * u), {"apparition": "Apparaître", "murmure": "Murmurer", "fracas": "Fracas"}[k], 17, Color(OS_, 0.72 * al), HORIZONTAL_ALIGNMENT_CENTER)
	if _verbe_a > 0.01:
		var c: Vector2 = boutons["hanter"][0]
		var nom: String = "" if reve else monde.joueur.nom_cible()
		_txt(ITALIQUE, Vector2(bord.end.x - 2 * u, c.y + 92 * u), _verbe + ((", " + nom.to_lower().substr(0, 1) + nom.substr(1)) if nom != "" and not (monde.joueur.cible is Habitant) else ""), 24, Color(OS_, _verbe_a), HORIZONTAL_ALIGNMENT_RIGHT)
	for i in doigts:
		if doigts[i][0] == "manette":
			draw_texture_rect(_encre, Rect2(ancre - Vector2(98, 98) * u, Vector2(196, 196) * u), false, Color(1, 1, 1, 0.55))
			var p := ancre + pouce * 60 * u
			draw_texture_rect(_halo, Rect2(p - Vector2(52, 52) * u, Vector2(104, 104) * u), false, Color(FROID, 0.55))
			draw_circle(p, 17 * u, Color(OS_, 0.75), true, -1, true)

func _icone(k: String, c: Vector2, r: float, co: Color) -> void:
	var w := 2.8 * u
	match k:
		"hanter":
			# Une main aux doigts trop longs.
			for i in 5:
				var a: float = [-2.62, -2.02, -1.62, -1.24, -0.72][i]
				var l: float = [0.95, 1.32, 1.42, 1.30, 0.92][i]
				var b := c + Vector2(cos(a) * 0.36, sin(a) * 0.25 + 0.35) * r
				var m := b + Vector2(cos(a), sin(a)) * r * l * 0.55
				var f := m + Vector2(cos(a + 0.25 * (i - 2)), sin(a)) * r * l * 0.5
				draw_polyline([b, m, f], co, w * 1.2, true)
			draw_arc(c + Vector2(0, 0.42) * r, r * 0.42, 0.1, PI - 0.1, 14, co, w * 1.2, true)
			draw_polyline([c + Vector2(-0.4, 0.45) * r, c + Vector2(-0.3, 1.05) * r], co, w, true)
			draw_polyline([c + Vector2(0.4, 0.45) * r, c + Vector2(0.3, 1.05) * r], co, w, true)
		"apparition":
			var p := PackedVector2Array()
			for i in 25:
				var t := PI * i / 24.0
				p.append(c + Vector2(-cos(t) * 1.15, -sin(t) * 0.72) * r)
			for i in 25:
				var t := PI * i / 24.0
				p.append(c + Vector2(cos(t) * 1.15, sin(t) * 0.72) * r)
			draw_polyline(p, co, w, true)
			draw_circle(c, r * 0.34, co, true, -1, true)
			for i in 5: draw_line(c + Vector2(-0.8 + i * 0.4, -0.75 - 0.22 * sin(PI * i / 4.0)) * r, c + Vector2(-1.0 + i * 0.5, -1.15 - 0.25 * sin(PI * i / 4.0)) * r, co, w * 0.8, true)
		"murmure":
			for i in 3:
				var q := 0.4 + i * 0.38
				draw_arc(c + Vector2(-0.75, 0) * r, r * (q + 0.35), -0.62, 0.62, 14, Color(co, co.a * (1.0 - i * 0.22)), w, true)
			draw_polyline([c + Vector2(-1.05, -0.32) * r, c + Vector2(-0.72, -0.05) * r, c + Vector2(-1.05, 0.05) * r, c + Vector2(-0.75, 0.2) * r, c + Vector2(-1.0, 0.45) * r], co, w, true)
		"fracas":
			for i in 9:
				var a := TAU * i / 9.0 + 0.2
				var l := 1.2 if i % 2 else 0.8
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.32, c + Vector2(cos(a), sin(a)) * r * l, co, w * (1.1 if i % 2 else 0.8), true)
		"haut": draw_polyline([c + Vector2(-0.8, 0.4) * r, c + Vector2(0, -0.5) * r, c + Vector2(0.8, 0.4) * r], co, w, true)
		"bas": draw_polyline([c + Vector2(-0.8, -0.4) * r, c + Vector2(0, 0.5) * r, c + Vector2(0.8, -0.4) * r], co, w, true)
		"pause":
			for x in [-0.4, 0.4]: draw_line(c + Vector2(x, -0.75) * r, c + Vector2(x * 0.9, 0.75) * r, co, w * 1.3, true)
		"livre":
			draw_polyline([c + Vector2(0, -0.55) * r, c + Vector2(-0.5, -0.8) * r, c + Vector2(-1.1, -0.6) * r, c + Vector2(-1.1, 0.65) * r, c + Vector2(-0.5, 0.5) * r, c + Vector2(0, 0.75) * r, c + Vector2(0.5, 0.5) * r, c + Vector2(1.1, 0.65) * r, c + Vector2(1.1, -0.6) * r, c + Vector2(0.5, -0.8) * r, c + Vector2(0, -0.55) * r, c + Vector2(0, 0.75) * r], co, w * 0.85, true)

func _messages() -> void:
	var y := size.y * 0.30
	for m in _mots.slice(0, 1):
		var a := smoothstep(0.0, 0.6, m[2]) * smoothstep(5.0, 4.0, m[2])
		_txt(ROMAIN, Vector2(size.x / 2, y), m[0], 44, Color(OS_, a), HORIZONTAL_ALIGNMENT_CENTER)
		if m[1] != "": _txt(ITALIQUE, Vector2(size.x / 2, y + 36 * u), m[1], 24, Color(OS_, a * 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	if not actif: return
	var i := 0
	for g in _gains:
		var a := smoothstep(0.0, 0.25, g[2]) * smoothstep(2.6, 1.8, g[2])
		var p := bord.position + Vector2(8, 96 + i * 30) * u
		_txt(ROMAIN, p, g[0], 26, Color("e0523c", a))
		_txt(ITALIQUE, p + Vector2(48, 0) * u, g[1], 21, Color(OS_, a * 0.9))
		i += 1
	if _conseil != "":
		var p := Vector2(size.x * 0.47, size.y - 62 * u)
		var a := _conseil_a
		draw_texture_rect(_fumee, Rect2(p - Vector2(330, 62) * u, Vector2(660, 100) * u), false, Color(0.01, 0.012, 0.02, 0.8 * a))
		var l := _conseil.split("\n")
		for n in l.size(): _txt(ITALIQUE, p + Vector2(0, (n - (l.size() - 1) * 0.5) * 28 * u), l[n], 24, Color(OS_, a), HORIZONTAL_ALIGNMENT_CENTER)
