class_name IASec extends RefCounted
## Les Secs : ils vont à l'arbre. Le Grand Sec a ses propres coups.

var a: Acteur
var c: Combat
var t := 0.0
var t_chemin := 0.0
var route := PackedVector2Array()
var i := 0
var cadence := 0.0
var cible: Acteur
var sur_arbre := false
var tours := 0
var ebranlement := 0.0
var sonne := 0.0
var cote := 1.0

func _init(acteur: Acteur) -> void:
	a = acteur
	c = a.c
	cadence = 1.0 + c.rng.randf()
	cote = -1.0 if c.rng.randf() < 0.5 else 1.0

func ebranle(d: float, de: Acteur) -> void:
	ebranlement += d
	if ebranlement >= 9000.0 and sonne <= 0.0:
		ebranlement = 0.0
		sonne = 3.2
		a.etourdi = 3.2
		a.anim("touche")
		c.son("grand_sec_cri", a.p3())
		var dir := (de.pos - a.pos).normalized() if de else Vector2.LEFT
		c.lache(a.pos + dir * 2.0, 3, dir * 3.0, 2.5, 6.0)
		c.annonce.emit("Il chancelle", "Verse maintenant !", Donnees.SEVE)

func pense(dt: float) -> void:
	t -= dt
	cadence -= dt
	t_chemin -= dt
	sonne = maxf(0.0, sonne - dt)
	var grand := a.id == "grand_sec"
	if t <= 0.0:
		t = 0.3
		_cible(grand)
	var but := cible.pos if cible and is_instance_valid(cible) else c.arbre2(0)
	var portee: float = a.s.portee
	var d := but.distance_to(a.pos) - (1.4 if sur_arbre else 0.5)
	if a.file.size() > 0:
		a.veut = Vector2.ZERO
		return
	if d < portee * 0.85 and (portee < 5.0 or c.vue(a.pos, but) or sur_arbre):
		a.veut = Vector2.ZERO
		if portee > 5.0 and d < portee * 0.5 and not sur_arbre: a.veut = (a.pos - but).normalized() * 0.7
		a.regard = lerp_angle(a.regard, atan2(but.x - a.pos.x, but.y - a.pos.y), minf(1.0, dt * 8.0))
		if cadence <= 0.0: _frappe(but, grand)
		return
	if t_chemin <= 0.0:
		t_chemin = 0.8 + c.rng.randf() * 0.4
		route = c.chemin(a.pos, but)
		i = 1 if route.size() > 1 else 0
	while i < route.size() and route[i].distance_to(a.pos) < 0.5: i += 1
	var v := (route[i] - a.pos).normalized() if i < route.size() else (but - a.pos).normalized()
	a.veut = v
	if grand and cadence <= -1.5: _frappe(but, true)

func _cible(grand: bool) -> void:
	cible = null
	sur_arbre = c.mode == "nuit"
	var dm := 5.5 if a.id != "sec_cracheur" else 8.0
	if a.id == "sec_colosse": dm = 3.0
	if grand: dm = 7.0 if c.mode == "nuit" else 60.0
	var mieux := 1e9
	for b in c.ennemis(1):
		if not c.visible_pour(b, 1) or b.invuln > 0.0 or b.actes.get("intouchable", false): continue
		var d := b.pos.distance_to(a.pos)
		if d < dm and d < mieux:
			mieux = d
			cible = b
	if cible: sur_arbre = false

func _frappe(but: Vector2, grand: bool) -> void:
	var s := a.s
	cadence = float(s.cadence) * c.rng.randf_range(0.9, 1.15)
	var dir := (but - a.pos).normalized()
	a.regard = atan2(dir.x, dir.y)
	a.delai = 0.5
	var f := a.degats_f
	var arb := sur_arbre
	if grand:
		_grand(but, dir)
		return
	a.anim("tir")
	c.son(a.id + "_attaque", a.p3(), -5.0)
	if a.id == "sec_cracheur":
		a.file.append([s.delai, func():
			if arb and c.arbre2(0).distance_to(a.pos) < 8.0: c.frappe_chene(s.degats * f)
			var tir := c._tir(a, "echarde", dir, 11.0, s.portee, 0.22, s.degats)
			c._eclair(a, dir)
			tir.pos += dir * 0.2])
		return
	if c.visuel and a.id == "sec_colosse": c.fx.menace(a.pos + dir * 1.5, 1.7, float(s.delai))
	a.file.append([s.delai, func():
		if arb: c.frappe_chene(s.degats * f)
		var r := 1.7 if a.id == "sec_colosse" else 1.1
		var p := a.pos + dir * (1.5 if a.id == "sec_colosse" else 0.9)
		for b in c.ennemis(1):
			if b.pos.distance_to(p) < r + b.rayon * 0.6 and b.ciblable():
				c.blesse(b, s.degats * f, a)
				b.pousse += (b.pos - a.pos).normalized() * (10.0 if r > 1.5 else 3.0)
		if r > 1.5 and c.visuel:
			c.fx.anneau(Vector3(p.x, 0.1, p.y), r, Color("ff9a3c"), 0.35)
			c.fx.secoue(0.18)])

func _grand(but: Vector2, dir: Vector2) -> void:
	var s := a.s
	var f := a.degats_f
	tours += 1
	var arb := sur_arbre
	c.son("grand_sec_attaque", a.p3(), -2.0)
	if tours % 3 == 0:
		# racines : trois cercles annoncés sous les joueurs
		a.anim("super")
		var l := c.ennemis(1)
		for k in mini(3, l.size()):
			var p := l[k].pos + l[k].vit * 0.4
			if c.visuel: c.fx.menace(p, 1.9, 1.05)
			a.file.append([1.05, func():
				if c.visuel: c.fx.racines(p)
				c.son("explosion", Vector3(p.x, 0, p.y), -5.0)
				for b in c.ennemis(1):
					if b.pos.distance_to(p) < 1.9 + b.rayon * 0.5 and b.ciblable():
						c.blesse(b, 950.0 * f, a)
						b.etourdi = maxf(b.etourdi, 0.6)])
		if arb: a.file.append([1.1, func(): c.frappe_chene(900.0 * f)])
		if c.mode == "final" and c.acteurs.size() < 9:
			for e in 3: a.file.append([1.2, func(): c._entre("sec_rampant")])
		return
	a.anim("tir")
	var p := a.pos + dir * minf(but.distance_to(a.pos), 3.0)
	if c.visuel: c.fx.menace(p, 2.5, float(s.delai) + 0.1)
	a.file.append([float(s.delai) + 0.1, func():
		if arb: c.frappe_chene(s.degats * f)
		if c.visuel:
			c.fx.anneau(Vector3(p.x, 0.1, p.y), 2.6, Color("ff9a3c"), 0.45)
			c.fx.poussiere(Vector3(p.x, 0.2, p.y), 12)
			c.fx.secoue(0.45)
		c.son("explosion", Vector3(p.x, 0, p.y), -2.0)
		for b in c.ennemis(1):
			if b.pos.distance_to(p) < 2.5 + b.rayon * 0.5 and b.ciblable():
				c.blesse(b, s.degats * f, a)
				b.pousse += (b.pos - a.pos).normalized() * 15.0])
