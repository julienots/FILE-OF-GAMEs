extends Node3D
## Le film d'ouverture et les deux fins, joués dans le bourg lui-même. Un toucher propose de passer.
const Human = preload("res://kit/human/human.gd")
const Props = preload("res://kit/props/props.gd")
var monde: Node
var cam: Camera3D
var _c: CanvasLayer
var _haut: ColorRect
var _bas: ColorRect
var _noir: ColorRect
var _txt: Label
var _titre: Label
var _passe: Button
var _saute := false
var _acteurs: Array[Node3D] = []
var vitesse := 1.0             # les tests accélèrent
var seuls := []               # les tests ne jouent que certains plans
var signal_plan := Callable()  # les tests photographient

func _ready() -> void:
	cam = Camera3D.new(); cam.near = 0.05; cam.far = 200; cam.fov = 45
	add_child(cam); cam.current = true
	_c = CanvasLayer.new(); _c.layer = 7; add_child(_c)
	_noir = _rect(0, 1); _noir.color = Color(0.004, 0.004, 0.007)
	_haut = _rect(0, 0.105); _bas = _rect(0.895, 1)
	_txt = _label(Menus.ITALIQUE, 31, 0.79, 0.89)
	_titre = _label(Menus.ROMAIN, 132, 0.36, 0.6)
	_passe = Button.new()
	_passe.text = "Passer"
	_passe.flat = true; _passe.focus_mode = Control.FOCUS_NONE
	_passe.add_theme_font_override("font", Menus.ITALIQUE); _passe.add_theme_font_size_override("font_size", 28)
	_passe.anchor_left = 1; _passe.anchor_right = 1; _passe.offset_left = -190; _passe.offset_right = -50; _passe.offset_top = 6; _passe.offset_bottom = 70
	_passe.modulate.a = 0.0
	_passe.pressed.connect(func(): if _passe.modulate.a > 0.3: _saute = true)
	_c.add_child(_passe)
	monde.sans_coupe()
	Human.focus = null
	monde.hud.fondu = 0.0; monde.hud.fondu_but = 0.0

func _rect(a: float, b: float) -> ColorRect:
	var r := ColorRect.new(); r.color = Color.BLACK
	r.anchor_right = 1; r.anchor_top = a; r.anchor_bottom = b
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.add_child(r); return r

func _label(f: Font, s: int, a: float, b: float) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", s); l.add_theme_color_override("font_color", Menus.OS_)
	l.add_theme_constant_override("outline_size", 9); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.anchor_right = 1; l.anchor_top = a; l.anchor_bottom = b
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.modulate.a = 0.0
	_c.add_child(l); return l

func _input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey) and e.is_pressed(): _passe.modulate.a = 1.0

# ------------------------------------------------------------ outils

## Un plan : durée, fonction de caméra et d'action (reçoit 0..1 et les secondes), répliques [[à, jusqu'à, texte]].
func plan(nom: String, duree: float, f: Callable, dits := [], entree := 0.8, sortie := 0.6) -> void:
	if "robot" in monde and monde.robot and Engine.time_scale > 1.0: duree = minf(duree, 0.6)
	if _saute or not seuls.is_empty() and not nom in seuls: return
	var t := 0.0
	var fait := {}
	while t < duree and not _saute:
		f.call(t / duree, t)
		_noir.color.a = maxf(1.0 - smoothstep(0.0, entree, t) if entree > 0 else 0.0, smoothstep(duree - sortie, duree, t) if sortie > 0 else 0.0)
		var a := 0.0
		for d in dits:
			if t >= d[0] and t < d[1]:
				_txt.text = d[2]
				a = smoothstep(d[0], d[0] + 0.5, t) * smoothstep(d[1], d[1] - 0.4, t)
		_txt.modulate.a = a
		if signal_plan.is_valid() and t >= duree * 0.55 and not fait.has(1): fait[1] = true; await signal_plan.call(nom)
		await get_tree().process_frame
		t += minf(get_process_delta_time(), 0.1) * vitesse
		_passe.modulate.a = maxf(0.0, _passe.modulate.a - get_process_delta_time() * 0.25)
	_txt.modulate.a = 0.0

func acteur(corps: String, p: Vector3, cap: float, couche := 1, act := "") -> Node3D:
	var h := Human.new()
	h.body = corps; h.variant = 2 if act == "couche" else 1; h.act = act if act != "couche" else ""
	add_child(h)
	h.material.set_shader_parameter("tint", Color.WHITE)
	h.global_position = p; h.rotation.y = cap
	_couche(h, couche)
	_acteurs.append(h)
	return h

func _couche(h: Node3D, c: int) -> void:
	for g in h.find_children("*", "GeometryInstance3D", true, false): g.layers = c

func _face(h: Node3D, p: Vector3) -> void: h.rotation.y = atan2(-(p.x - h.global_position.x), -(p.z - h.global_position.z))

func tete(h: Node3D) -> Vector3:
	return h.skeleton.global_transform * h.skeleton.get_bone_global_pose(h._b["head"]).origin + Vector3.UP * 0.07

func _lanterne(h: Node3D) -> OmniLight3D:
	h.hold(Human.prop("lantern"), "lantern")
	var l := OmniLight3D.new(); l.light_color = Color("ffc680"); l.light_energy = 2.0; l.omni_range = 8.0; l.position = Vector3(0.35, 1.2, -0.45)
	h.add_child(l)
	return l

## Le corps de la Malnuit règle lui-même sa hauteur et sa taille : on déplace un support.
func spectre(p: Vector3, cap: float) -> Array:
	var n := Node3D.new(); add_child(n)
	n.global_position = p; n.rotation.y = cap
	var o := Ombre.new(); n.add_child(o)
	return [n, o]

func vider() -> void:
	for a in _acteurs: if is_instance_valid(a): a.queue_free()
	_acteurs.clear()

func filme(o: Vector3, vers: Vector3, fov := 45.0) -> void:
	cam.global_position = o; cam.look_at(vers); cam.fov = fov

func rue(x: float, z: float, y := 0.0) -> Vector3: return Vector3(x, y - 0.12, Village.zr(x) + z)

# ------------------------------------------------------------ prologue

func prologue() -> void:
	var v: Village = monde.village
	monde.joueur.visible = false
	for h in monde.habitants: h.visible = false; h.set_process(false)
	Son.ambiance({"m_film": 1.0, "wind": 0.4})
	for m in v.maisons: m.ranger()
	monde._lampes("nuit")
	for r in v.reverberes: r.eteindre_vite()
	v.lumiere(0.22, 0.9)
	# 1. La rue, au soir. Il allume.
	var elie := acteur("jeune", rue(-34, 0.6), -PI / 2)
	_lanterne(elie)
	elie.speed = 1.25
	await plan("rue", 12.0, func(k: float, t: float):
		var x := -34.0 + t * 1.25
		elie.global_position = rue(x, 0.6); _face(elie, rue(x + 2, 0.6))
		for r in v.reverberes: if r.position.x < x + 1.0 and not r.allume: r.allumer(); Son.joue("allumette", r.global_position, -2.0)
		filme(rue(x + lerpf(5.6, 4.2, k), lerpf(-1.8, 2.4, k), 1.25), elie.global_position + Vector3(0, 1.25, 0), lerpf(50, 42, k)),
		[[1.0, 4.6, "Sombreval, novembre 1911."], [5.2, 8.0, "Je m'appelais Élie Garance."], [8.4, 11.6, "Chaque soir, j'allumais les lampes."]], 2.0)
	# 2. Le réverbère, son visage.
	elie.speed = 0.0
	var rv: Objet = v.reverberes[2]
	rv.eteindre_vite()
	elie.global_position = rv.global_position + Vector3(0.55, 0.0, 0.75); _face(elie, rv.global_position + Vector3(-0.3, 0, 0)); elie.act = "shelf"
	await plan("lampe", 7.0, func(k: float, t: float):
		if t > 2.0 and not rv.allume: rv.allumer(); Son.joue("allumette", rv.global_position, 0.0)
		filme(rv.global_position + Vector3(-2.6 + 0.4 * k, 1.35, 2.3), rv.global_position + Vector3(0.25, 2.15 + 0.35 * k, 0.4), 50),
		[[1.2, 6.6, "Pour que personne n'ait peur du noir."]])
	vider()
	# 3. Rose, qui ne dort plus.
	var pr: Maison = v.maison("presbytere")
	v.lumiere(0.0, 0.0)
	var li: Dictionary = pr.lits[pr.lits.size() - 1]
	var bx: Transform3D = pr.global_transform * (li["xf"] as Transform3D)
	var rose := acteur("heritiere", Vector3.ZERO, 0, 16, "couche")
	rose.pose = "sleep"
	rose.global_transform = bx * Transform3D(Basis.IDENTITY, Vector3(0, 0.57, 0.74))
	await get_tree().process_frame
	_couche(rose, 16)
	var cote := bx * Vector3(1.15, 0, -0.35) if pr.piece_de(bx * Vector3(1.15, 0.5, -0.35)) == 3 else bx * Vector3(-1.15, 0, -0.35)
	elie = acteur("jeune", cote, 0, 16, "pray")
	_face(elie, bx * Vector3(0, 0, -0.5))
	var dir: Vector3 = (cote - bx.origin); dir.y = 0; dir = dir.normalized()
	await plan("rose", 11.0, func(k: float, _t: float):
		filme(bx * Vector3(0, 0, 1.0) + dir * lerpf(0.15, -0.1, k) + Vector3(0, 1.75, 0), bx * Vector3(0, 1.08, -0.7) + dir * 0.42, lerpf(54, 47, k)),
		[[0.8, 3.8, "Rose ne dormait plus."], [4.2, 7.2, "Onze nuits. Le docteur était reparti."], [7.5, 10.6, "La Veille, disait l'abbé. On n'en guérit pas."]])
	vider()
	# 4. Les sept maisons.
	var re: Maison = v.repaire
	var ch := re.pieces[2]
	var c := re.to_global(re.V((ch["x0"] + ch["x1"]) / 2 + 0.1, Maison.Y1, 0.55))
	var ax := re.global_basis
	re.pieces[2]["lampe"].eteindre_vite()
	var caches := []
	for o in re.objets:
		if o.piece == 2: o.visible = false; caches.append(o)
	var lit := MeshInstance3D.new(); lit.mesh = Props.mesh("lit_gothique"); lit.material_override = Objet.matiere(Props.catalog()["lit_gothique"]["planche"], false); lit.layers = 8
	add_child(lit); lit.global_transform = Transform3D(ax, c)
	var bougies := []
	for q in [Vector3(-0.85, 0, -1.25), Vector3(0.85, 0, -1.25), Vector3(0.95, 0, 1.2), Vector3(-0.95, 0, 1.2)]:
		var b := Objet.new(); b.genre = "lampe"; add_child(b); b.global_position = c + ax * q
		var mb := MeshInstance3D.new(); mb.mesh = Props.mesh("bougeoir"); mb.material_override = Objet.matiere(Props.catalog()["bougeoir"]["planche"], false); mb.layers = 8; mb.scale = Vector3.ONE * 1.4; b.add_child(mb)
		b.flamme(Vector3(0, Props.size("bougeoir").y * 1.4, 0), 8, 0.85, 5.0)
		bougies.append(b)
	elie = acteur("jeune", Vector3.ZERO, 0, 8, "couche")
	elie.pose = "sleep"
	elie.global_transform = Transform3D(ax, c + ax * Vector3(0, 0.57, 0.74))
	await get_tree().process_frame
	_couche(elie, 8)
	var gens := []
	var corps := ["fermier", "forgeron", "grandmere", "bourgeois", "paysan", "garde", "anselme"]
	for i in 7:
		var a := -PI * 0.5 + TAU * (i + 0.5) / 7.0
		var p := c + ax * Vector3(cos(a) * 1.45, 0, sin(a) * 1.85)
		var g := acteur(corps[i], p, 0, 8, "pray" if i in [2, 6] else ("worry" if i in [0] else "idle"))
		_face(g, c)
		gens.append(g)
	if not _saute: Son.joue("rituel", null, 0.0)
	await plan("cercle", 12.0, func(k: float, _t: float):
		filme(c + ax * Vector3(0.9 * sin(k * 0.9 - 0.4), lerpf(2.3, 2.15, k), -2.9 + 0.35 * k), c + ax * Vector3(0, 0.65, 0.2), 60),
		[[0.8, 3.6, "Sept maisons."], [4.0, 6.6, "Sept mèches de mes cheveux."], [7.0, 11.4, "« Qu'il rêve à notre place. »"]])
	for i in [[2, "« Un tour pour Odile. »"], [1, "« Un tour pour la forge. »"], [6, "« Et le dernier, pour Dieu. »"]]:
		var g: Node3D = gens[i[0]]
		await plan("visage%d" % i[0], 3.4, func(k: float, _t: float):
			var f := -g.global_basis.z
			var te := tete(g)
			filme(te + f * lerpf(1.0, 0.8, k) + Vector3(0, -0.14, 0) + g.global_basis.x * 0.2, te + Vector3(0, 0.0, 0), 34),
			[[0.4, 3.2, i[1]]], 0.0, 0.0)
	await plan("elie", 4.0, func(k: float, _t: float): filme(c + ax * Vector3(0.75, 1.75 - 0.25 * k, -0.05), c + ax * Vector3(0.02, 0.72, -0.6), 40), [[0.4, 3.6, "Je n'ai pas crié. Je crois."]], 0.0, 0.0)
	# 5. Les flammes meurent. Quelque chose se lève.
	var sp := spectre(c + ax * Vector3(0, 0.35, 0.1), re.global_rotation.y)
	var op: Node3D = sp[0]
	var om: Ombre = sp[1]
	om.voile = 1.0
	var lu := OmniLight3D.new(); lu.light_color = Color("6f8fd8"); lu.light_energy = 0.0; lu.omni_range = 6.0; lu.light_cull_mask = 8; add_child(lu); lu.global_position = c + ax * Vector3(0.8, 2.1, -1.5)
	var etat := {"n": 0}
	await plan("naissance", 11.0, func(k: float, t: float):
		if etat["n"] < 4 and t > 1.0 + etat["n"] * 0.9: bougies[etat["n"]].eteindre(); Son.joue("souffle_flamme", null, 2.0); etat["n"] += 1
		lu.light_energy = 1.3 * smoothstep(3.5, 6.0, t)
		om.voile = 1.0 - smoothstep(4.6, 8.0, t)
		op.global_position = c + ax * Vector3(0, lerpf(-0.9, 0.25, smoothstep(4.4, 8.4, t)), 0.1)
		om.colere = 0.55 * smoothstep(8.6, 9.4, t)
		if t > 4.0 and elie.visible: elie.visible = false; Son.joue("coeur_noir", null, 0.0); Fx.bouffee(self, c + Vector3.UP * 0.8, Color(0.01, 0.012, 0.02, 0.9), 40, 1.5, 3.5, 1.2, true)
		if t > 6.6 and etat["n"] == 4:
			etat["n"] = 5
			for g in gens: g.fright = 0.9; g.startle()
			Son.joue("effroi", null, 0.0)
		filme(c + ax * Vector3(0.05, lerpf(1.6, 1.35, k), -2.95), c + ax * Vector3(0, lerpf(0.9, 1.75, smoothstep(0.35, 0.8, k)), 0.4), 60),
		[], 0.0, 0.25)
	vider(); op.queue_free(); lu.queue_free()
	# 6. Le matin, un lit vide.
	for b in bougies: b.queue_free()
	v.lumiere(0.9, 0.35)
	await plan("vide", 7.5, func(k: float, _t: float):
		filme(c + ax * Vector3(-1.35, 1.65, lerpf(-1.9, -1.6, k)), c + ax * Vector3(0.15, 0.4, 0.2), 48),
		[[0.8, 3.4, "Au matin, le lit était vide."], [3.8, 7.0, "Personne ne m'a cherché."]], 1.2)
	lit.queue_free()
	for o in caches: o.visible = true
	# 7. La nuit suivante.
	v.lumiere(0.0, 0.0)
	sp = spectre(rue(-14, 0.2, 0.1), -PI / 2)
	var oq: Node3D = sp[0]
	var on: Ombre = sp[1]
	on.voile = 1.0
	Son.ambiance({"m_film": 0.35, "m_nuit": 0.8, "wind": 0.5})
	etat = {"n": 0}
	await plan("nuit", 11.0, func(k: float, t: float):
		on.voile = 1.0 - smoothstep(0.5, 3.5, t)
		oq.rotation.y = lerp_angle(-PI / 2, PI / 2 - 0.1, smoothstep(5.2, 6.6, t))
		if t > 6.4 and etat["n"] == 0: etat["n"] = 1; Son.joue("titre", null, 2.0)
		filme(rue(-14, 0.2) + Vector3(lerpf(-5.0, -2.5, smoothstep(0.0, 0.62, k)), lerpf(1.3, 1.7, k), 0.55), rue(-14, 0.2, 1.75) + Vector3(0, 0, -0.1), lerpf(50, 38, k))
		_titre.text = "Malnuit"; _titre.modulate.a = smoothstep(7.6, 8.8, t),
		[[1.0, 4.6, "Ils ont noué leurs cauchemars à mon nom."]], 1.2, 1.0)
	_titre.modulate.a = 0.0
	_noir.color.a = 1.0
	oq.queue_free()
	monde.hud.fondu = 1.0
	for h in monde.habitants: h.visible = true; h.set_process(true)
	for o in caches: o.visible = true
	Son.ambiance({"m_nuit": 0.6})
	vider()

# ------------------------------------------------------------ fins

func fin(c: String) -> void:
	var v: Village = monde.village
	for h in monde.habitants: h.visible = false; h.set_process(false)
	monde.joueur.visible = false
	if monde.rose_puits: monde.rose_puits.visible = false
	Son.ambiance({"m_fin": 1.0, "wind": 0.3})
	v.lumiere(0.0, 0.0)
	var puits := rue(-2.0, 0.0)
	var sp := spectre(Vector3.ZERO, 0)
	var op: Node3D = sp[0]
	var om: Ombre = sp[1]
	var rose := acteur("heritiere", puits + Vector3(1.9, 0, 1.6), 0)
	var lr := _lanterne(rose)
	op.global_position = puits + Vector3(-0.2, 0.05, 2.4)
	_face(rose, op.global_position); _face(op, rose.global_position)
	if c == "rendre": await _rendre(v, op, om, rose, puits)
	else: await _regner(v, op, om, rose, lr, puits)
	# Dernière carte.
	vider(); op.queue_free()
	_noir.color.a = 1.0
	Son.ambiance({"m_fin": 0.8})
	var s: Dictionary = Etat.stats
	_passe.visible = false
	var fait := "Élie Garance, allumeur de réverbères." if c == "rendre" else "Il n'y a plus d'aube à Sombreval."
	await monde.menus.carte("Fin", "%s\n\n%d nuits, %d cris, %d rêves éteints." % [fait, Etat.jour, int(s["cris"]), int(s["reves"])], 1.0, "Revenir au titre")

func _rendre(v: Village, op: Node3D, om: Ombre, rose: Node3D, puits: Vector3) -> void:
	# Les cauchemars quittent les maisons, un ruban noir par toit, et reviennent à lui.
	var rubans := []
	for m in v.maisons:
		var p := CPUParticles3D.new()
		p.amount = 26; p.lifetime = 1.6; p.local_coords = false
		p.mesh = Fx.carte(1.0, Fx.mat_fumee(true)); p.scale_amount_min = 0.5; p.scale_amount_max = 1.1
		p.gravity = Vector3.ZERO; p.initial_velocity_max = 0.3
		p.color = Color(0.008, 0.01, 0.016, 0.75)
		p.scale_amount_curve = Fx.courbe([[0, 0.6], [1, 0.1]])
		add_child(p); p.global_position = m.global_position + Vector3.UP * 7
		rubans.append([p, p.global_position])
	Son.joue("coeur_noir", null, -2.0)
	await plan("rubans", 11.0, func(k: float, t: float):
		for r in rubans:
			var a := smoothstep(0.05, 0.85, k)
			var but := op.global_position + Vector3.UP * 1.3
			r[0].global_position = r[1].lerp(but, a) + Vector3(sin(t * 1.3 + r[1].x), 3.0 * sin(a * PI) * 0.8, cos(t + r[1].x)) * (1.0 - a)
			r[0].emitting = a < 0.98
		om.colere = 0.3 * sin(PI * k)
		filme(puits + Vector3(lerpf(8.0, 5.6, k), lerpf(3.4, 1.9, k), lerpf(3.0, 3.4, k)), puits + Vector3(0.0, lerpf(3.6, 1.5, k), 1.8), 56),
		[[1.0, 5.2, "J'ai repris leurs cauchemars."], [5.6, 10.2, "Tous. Jusqu'au dernier, jusqu'au sien."]], 1.5)
	for r in rubans: r[0].queue_free()
	Son.joue("aube", null, 0.0)
	await plan("aube", 12.0, func(k: float, _t: float):
		v.lumiere(smoothstep(0.0, 0.9, k) * 0.85, sin(PI * minf(k * 0.7 + 0.2, 1.0)) * 0.9)
		om.voile = smoothstep(0.45, 0.95, k)
		var m := (op.global_position + rose.global_position) * 0.5
		filme(m + Vector3(0.9 + 0.5 * k, 1.5, 3.1 - 0.5 * k), m + Vector3(0, 1.4, 0), 42),
		[[1.0, 5.0, "Le soleil s'est levé sur moi."], [5.6, 10.6, "Ça ne brûlait plus."]])
	om.visible = false
	var gens := []
	var i := 0
	for q in ["fermier", "domestique", "forgeron", "fille", "grandmere", "paysanne", "bourgeois", "bourgeoise", "paysan", "garde", "chasseuse", "anselme"]:
		var a := -PI * 0.42 + i * 0.27
		var g := acteur(q, puits + Vector3(cos(a) * (3.2 + 0.7 * (i % 3)), 0, sin(a) * (2.6 + 0.5 * (i % 3)) + 0.3), 0, 1, "idle")
		_face(g, puits + Vector3(0, 0, 0)); gens.append(g); i += 1
	rose.global_position = puits + Vector3(0.2, 0, 1.75); rose.rotation.y = PI
	await plan("jour", 10.0, func(k: float, _t: float):
		v.lumiere(1.0, 0.0)
		filme(puits + Vector3(lerpf(-8.6, -6.4, k), 1.7 + 0.4 * k, 2.6), puits + Vector3(1.4, 1.15, 1.6), 46),
		[[0.8, 4.6, "Cette nuit-là, tout le bourg avait dormi."], [5.2, 9.4, "Alors ils se sont souvenus de moi."]])
	vider()
	for r in v.reverberes: r.eteindre_vite()
	monde._lampes("nuit")
	for r in v.reverberes: r.eteindre_vite()
	var ro := acteur("heritiere", rue(-20, 0.7), 0); _lanterne(ro)
	ro.speed = 1.2
	await plan("lampes", 13.0, func(k: float, t: float):
		v.lumiere(0.2 * (1.0 - k), 0.85 * (1.0 - k * 0.6))
		var x := -20.0 + t * 1.2
		ro.global_position = rue(x, 0.7); _face(ro, rue(x + 2, 0.7))
		for r in v.reverberes: if r.position.x < x + 0.8 and not r.allume: r.allumer(); Son.joue("allumette", r.global_position, -2.0)
		filme(rue(x - lerpf(3.2, 6.5, k), 1.4, lerpf(1.5, 2.6, k)), ro.global_position + Vector3(1.0, 1.3, 0), 48),
		[[1.0, 5.6, "Rose a repris les lampes."], [6.4, 11.8, "À chacune, elle dit mon nom."]], 1.2, 1.6)

func _regner(v: Village, op: Node3D, om: Ombre, rose: Node3D, lr: OmniLight3D, puits: Vector3) -> void:
	var l := v.reverberes.duplicate()
	l.sort_custom(func(a, b): return a.position.distance_to(puits) > b.position.distance_to(puits))
	for r in l: r.allumer()
	var ms := v.maisons.duplicate()
	ms.sort_custom(func(a, b): return a.position.distance_to(puits) > b.position.distance_to(puits))
	var e := {"n": 0, "m": 0}
	await plan("eteint", 13.0, func(k: float, t: float):
		if e["n"] < l.size() and t > 1.5 + e["n"] * 1.1: l[e["n"]].eteindre(); Son.joue("souffle_flamme", l[e["n"]].global_position, 8.0); e["n"] += 1
		if e["m"] < ms.size() and t > 2.0 + e["m"] * 1.0:
			for p in ms[e["m"]].pieces:
				for q in ["lampe", "feu"]: if p[q]: p[q].eteindre_vite()
			ms[e["m"]].vitres(); e["m"] += 1
		v.angoisse = k
		v.lumiere(0.0, 0.0)
		filme(puits + Vector3(lerpf(6.6, 5.4, k), lerpf(4.4, 3.0, k), 3.0), puits + Vector3(-4, 1.6, 0.8), 60),
		[[1.0, 5.4, "Ils avaient raison d'avoir peur."], [6.4, 11.6, "Cette fois, personne n'effacera mon nom."]], 1.5, 0.3)
	rose.fright = 0.6
	await plan("rose", 8.0, func(k: float, t: float):
		_face(rose, op.global_position)
		lr.light_energy = 2.0 * (1.0 - smoothstep(4.6, 5.0, t))
		if t > 4.6 and e["n"] < 100: e["n"] = 100; Son.joue("souffle_flamme", null, 4.0)
		filme(rose.global_position + Vector3(-0.9, 1.5, 1.5 - 0.3 * k), rose.global_position + Vector3(0.0, 1.45, 0), 36),
		[[0.8, 4.2, "« Élie. Non. »"]], 0.0, 0.0)
	rose.visible = false
	var oeil := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(70, 70)
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/oeil.gdshader"); m.set_shader_parameter("iris", Color("ff4a1c")); q.material = m
	oeil.mesh = q; oeil.extra_cull_margin = 100; add_child(oeil)
	op.global_position = rue(30, 0.0, 0.0)
	for x in om._m: x.set_shader_parameter("lisere", Color(1.0, 0.16, 0.07))
	Son.joue("titre", null, 2.0)
	await plan("regne", 12.0, func(k: float, _t: float):
		v.env.fog_light_color = Color("2a0a08"); v.env.ambient_light_color = Color("a03a28"); v.env.ambient_light_energy = 0.5
		op.global_position = rue(27, 0.0, lerpf(-6.0, 0.5, smoothstep(0.0, 0.55, k)))
		op.scale = Vector3.ONE * 5.0
		op.rotation.y = PI / 2
		om.colere = 0.35
		var o := rue(-4.0 + 5 * k, 0.8, 1.3)
		filme(o, rue(27, 0.0, 9.0), 60)
		m.set_shader_parameter("ouverture", smoothstep(0.35, 0.8, k))
		oeil.global_position = o + Vector3(70, 42, 0); oeil.look_at(oeil.global_position * 2.0 - o),
		[[1.2, 5.4, "Il n'y aura plus d'aube à Sombreval."], [6.4, 11.0, "Rien que la nuit, et moi dedans."]], 0.8, 0.2)
	oeil.queue_free()
	var o2 := {"n": 0}
	await plan("cri", 5.0, func(k: float, t: float):
		op.scale = Vector3.ONE
		op.global_position = rue(4, 0.6); op.rotation.y = PI / 2
		om.colere = smoothstep(3.0, 3.25, t)
		if t > 3.0 and o2["n"] == 0: o2["n"] = 1; Son.joue("apparition", null, 6.0); Etat.vibrer(400)
		var j := 0.02 * om.colere
		filme(rue(4 - lerpf(2.1, 1.25, k), 0.6, 1.95) + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * j, rue(4, 0.6, 2.0 + 0.1 * om.colere), 40),
		[[0.6, 2.8, "Dis mon nom."]], 0.6, 0.0)
	v.angoisse = 0.0
