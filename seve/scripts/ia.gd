class_name IA extends RefCounted
## Cerveau d'un bot héros. Regarde, choisit un but, marche, tire. adresse 0..1 règle réflexes et précision.

var a: Acteur
var c: Combat
var adresse := 0.5
var place := 0
var t_pense := 0.0
var t_tir := 0.0
var t_chemin := 0.0
var but := Vector2.ZERO
var motif := ""
var cible: Acteur
var route := PackedVector2Array()
var iroute := 0
var seuil := 5
var humeur := 0.5
var cote := 1.0
var t_cote := 0.0
var esquive := Vector2.ZERO
var bloque := 0.0
var derniere_pos := Vector2.ZERO

func _init(acteur: Acteur, i: int, adr: float) -> void:
	a = acteur
	c = a.c
	place = i
	adresse = clampf(adr, 0.0, 1.0)
	humeur = c.rng.randf()
	seuil = [4, 6, 5][i % 3]
	t_pense = c.rng.randf() * 0.3

func pense(dt: float) -> void:
	t_pense -= dt
	t_tir -= dt
	t_cote -= dt
	t_chemin -= dt
	if t_cote <= 0.0:
		t_cote = c.rng.randf_range(0.6, 1.5)
		cote = -cote if c.rng.randf() < 0.7 else cote
	if t_pense <= 0.0:
		t_pense = lerpf(0.38, 0.16, adresse)
		_choisit()
		_esquive()
	_marche(dt)
	if t_tir <= 0.0: _tire()

func _choisit() -> void:
	cible = null
	var dc := 1e9
	var proches := 0
	var amis := 0
	for b in c.acteurs:
		if not b.vivant: continue
		if b.equipe == a.equipe:
			if b != a and not b.fixe and b.pos.distance_to(a.pos) < 8.0: amis += 1
			continue
		if not c.visible_pour(b, a.equipe): continue
		var d := b.pos.distance_to(a.pos)
		if d < 8.0: proches += 1
		if d > 16.0: continue
		var n := d - b.gouttes * 0.5 + b.pv / b.pv_max * 3.0 + (4.0 if b.invuln > 0.0 else 0.0) + (2.0 if b.fixe else 0.0)
		if c.mode == "floraison" and b.pos.distance_to(c.arbre2(a.equipe)) < 6.0: n -= 3.0
		if c.mode == "nuit" and b.pos.distance_to(c.arbre2(0)) < 6.0: n -= 4.0
		if b == c.boss and c.mode == "final": n += 12.0
		if n < dc: dc = n; cible = b
	var maison := c.arbre2(a.equipe)
	if c.mode == "final" and c.boss: maison = c.boss.pos
	var dm := a.pos.distance_to(maison)
	var vie := a.pv / a.pv_max
	var danger := cible != null and cible.pos.distance_to(a.pos) < float(cible.s.get("portee", 5.0)) + 2.5
	# rentrer verser
	var assez := a.gouttes >= seuil
	if c.mode == "floraison":
		if c.score[a.equipe] + a.gouttes >= c.objectif: assez = a.gouttes > 0
		if c.temps < dm / 3.6 + 5.0 and not c.derniere: assez = a.gouttes > 0
		if c.derniere: assez = a.gouttes > 0
		if dm < 6.0 and a.gouttes > 0: assez = true
	else: assez = a.gouttes >= mini(seuil, 3) or (dm < 7.0 and a.gouttes > 0)
	if assez or (a.gouttes >= 2 and (vie < 0.45 or proches > amis + 1)):
		_va(maison + (a.pos - maison).normalized() * 2.4, "verser")
		return
	# se soigner
	if vie < lerpf(0.22, 0.4, adresse) and danger:
		var loin := maison if c.mode == "floraison" and dm > 3.0 else a.pos + (a.pos - cible.pos).normalized() * 6.0
		if c.mode != "floraison": loin = loin.clamp(-c.arene.taille / 2, c.arene.taille / 2)
		_va(loin, "fuir")
		return
	if c.mode == "nuit":
		_nuit(maison)
		return
	# défendre
	if c.mode == "floraison":
		for b in c.ennemis(a.equipe):
			if c.visible_pour(b, a.equipe) and b.pos.distance_to(maison) < 7.5 and (place != 1 or dm < 14.0):
				cible = b
				_va(b.pos, "defendre")
				return
	# saper leur arbre : le deuxième bot y va dès que la voie est libre
	if c.mode == "floraison" and place == 1 and vie > 0.65 and a.gouttes < 3 and c.score[1 - a.equipe] > 3:
		var leur := c.arbre2(1 - a.equipe)
		var garde := 0
		for b in c.ennemis(a.equipe):
			if b.pos.distance_to(leur) < 8.0: garde += 1
		if garde == 0 or (motif == "saper" and garde == 1 and vie > 0.8):
			_va(leur + (a.pos - leur).normalized() * clampf(float(a.s.portee) * 0.75, 2.2, 5.5), "saper")
			return
	# goutte la plus rentable
	var g: Combat.Goutte = null
	var vg := 13.0
	for x in c.gouttes:
		if x.vers or x.arbre >= 0: continue
		var d := x.pos.distance_to(a.pos)
		if d < 1.4: d = 0.0
		for b in c.acteurs:
			if b != a and b.vivant and not b.fixe:
				if b.equipe == a.equipe and b.pos.distance_to(x.pos) < d * 0.8: d += 3.5
				elif b.equipe != a.equipe and b != c.boss and c.visible_pour(b, a.equipe) and b.pos.distance_to(x.pos) < 4.0: d += 3.0 * (1.3 - vie)
		if d < vg: vg = d; g = x
	var chasse: bool = cible != null and (cible.gouttes >= 3 or cible.pv / cible.pv_max < 0.45 or a.s.portee < 4.0) and cible.pos.distance_to(a.pos) < 9.0 and vie > 0.5
	if c.mode == "final" and cible == c.boss: chasse = false
	if chasse and (g == null or vg > 5.0):
		_va(cible.pos, "chasser")
		return
	if g:
		_va(g.pos, "ramasser")
		return
	if cible and cible.pos.distance_to(a.pos) < 11.0 and not (c.mode == "final" and cible == c.boss):
		_va(cible.pos, "chasser")
		return
	# cosses
	var o_m: Dictionary = {}
	var dox := 9.0
	for o in c.cosses:
		if o.t <= 0.0 and o.pos.distance_to(a.pos) < dox and signf(o.pos.x) == (-1.0 if a.equipe == 0 else 1.0): dox = o.pos.distance_to(a.pos); o_m = o
	if not o_m.is_empty():
		_va(o_m.pos, "cosse")
		return
	var s := Vector2(c.arene.source.x, c.arene.source.z)
	_va(s + Vector2.from_angle(place * 2.1 + humeur * 6.0) * 3.2 + Vector2(-2.0 if a.equipe == 0 else 2.0, 0), "centre")

func _nuit(maison: Vector2) -> void:
	var pire: Acteur = null
	var d := 1e9
	for b in c.ennemis(a.equipe):
		var k := b.pos.distance_to(maison) + b.pos.distance_to(a.pos) * 0.5
		if k < d: d = k; pire = b
	if pire:
		for x in c.gouttes:
			if x.vers == null and x.arbre < 0 and x.pos.distance_to(a.pos) < 4.0 and a.pv > a.pv_max * 0.4:
				_va(x.pos, "ramasser")
				return
		cible = pire if cible == null else cible
		_va(pire.pos, "chasser")
	else:
		for x in c.gouttes:
			if x.vers == null and x.arbre < 0:
				_va(x.pos, "ramasser")
				return
		if a.gouttes > 0: _va(maison + (a.pos - maison).normalized() * 2.4, "verser")
		else: _va(maison + Vector2.from_angle(place * 2.3 + 0.6) * 5.0, "centre")

func _va(p: Vector2, m: String) -> void:
	var change := m != motif or p.distance_to(but) > 1.0
	motif = m
	but = p
	if t_chemin <= 0.0 or (change and t_chemin < 0.35):
		t_chemin = 0.7
		route = c.chemin(a.pos, but)
		iroute = 1 if route.size() > 1 else 0

func _esquive() -> void:
	esquive = Vector2.ZERO
	if c.rng.randf() > 0.25 + adresse * 0.75: return
	for t in c.tirs:
		if t.equipe == a.equipe: continue
		if t.duree > 0.0:
			if t.but.distance_to(a.pos) < t.r + 0.6:
				esquive = (a.pos - t.but).normalized() if a.pos != t.but else Vector2.RIGHT
				return
			continue
		var q := a.pos - t.pos
		var av := q.dot(t.dir)
		if av < 0.0 or av > minf(t.reste, 7.0): continue
		var lat := q - t.dir * av
		if lat.length() < a.rayon + t.r + 0.35:
			var n := t.dir.orthogonal()
			esquive = n if lat.dot(n) >= 0.0 else -n
			return
	for z in c.zones:
		if z.equipe != a.equipe and z.genre != "halo" and z.pos.distance_to(a.pos) < z.r + 0.5:
			esquive = (a.pos - z.pos).normalized()
			return

func _marche(dt: float) -> void:
	var v := Vector2.ZERO
	var dc := cible.pos.distance_to(a.pos) if cible and is_instance_valid(cible) and cible.vivant else 1e9
	var portee: float = a.s.portee
	var garde := portee * (0.8 if portee > 4.0 else 0.35)
	var a_vue: bool = dc < portee + 1.0 and (a.s.genre in ["cloche", "nuage"] or c.vue(a.pos, cible.pos))
	if motif in ["chasser", "defendre"] and a_vue and dc < garde:
		var q := (cible.pos - a.pos).normalized()
		v = q.orthogonal() * cote * 0.9
		if portee > 4.0 and dc < garde * 0.75: v -= q
		elif portee <= 4.0: v += q * 0.7
	elif motif == "saper" and a.pos.distance_to(but) < 1.0 and a_vue == false: v = Vector2.ZERO
	else:
		while iroute < route.size() and route[iroute].distance_to(a.pos) < 0.45: iroute += 1
		if iroute < route.size(): v = (route[iroute] - a.pos).normalized()
		elif but.distance_to(a.pos) > 0.3 and motif != "centre": v = (but - a.pos).normalized()
		if motif == "ramasser" and a_vue and dc < 5.0: v += (cible.pos - a.pos).normalized().orthogonal() * cote * 0.35
		elif motif == "centre" and v == Vector2.ZERO: v = Vector2.from_angle(c.ecoule * 0.9 + place * 2.0) * 0.35
	if esquive != Vector2.ZERO: v = v * 0.4 + esquive * 1.2
	# décoince
	if v.length() > 0.5 and a.pos.distance_to(derniere_pos) < 0.6 * dt:
		bloque += dt
		if bloque > 0.5:
			v = v.rotated(PI / 2 * cote)
			if bloque > 0.9:
				bloque = 0.0
				t_chemin = 0.0
	else: bloque = maxf(0.0, bloque - dt)
	derniere_pos = a.pos
	a.veut = v.limit_length(1.0)

func _vise(b: Acteur) -> Vector2:
	var s := a.s
	var d := b.pos.distance_to(a.pos)
	var v: float = maxf(8.0, s.v)
	var t := d / v + float(s.delai) + (0.28 if s.genre in ["cloche", "nuage"] else 0.0)
	var p := b.pos + b.vit * t * lerpf(0.15, 0.95, adresse)
	var e := lerpf(0.16, 0.025, adresse) * d
	return p + Vector2(c.rng.randfn(0.0, e), c.rng.randfn(0.0, e))

func _tire() -> void:
	if a.delai > 0.0 or a.etourdi > 0.0: return
	var portee: float = a.s.portee
	var cloche: bool = a.s.genre in ["cloche", "nuage"]
	var b: Acteur = cible if cible and is_instance_valid(cible) and cible.vivant and c.visible_pour(cible, a.equipe) else null
	if b and (b.invuln > 0.0 or b.actes.get("intouchable", false)): b = null
	if a.actes.get("n", "") == "tunnel":
		if b and b.pos.distance_to(a.pos) < 1.6: a.actes["sort"] = true
		return
	if a.charge >= 1.0 and _super(b): return
	if a.munitions < 1.0: return
	if a.id == "luce":
		for x in c.acteurs:
			if x.equipe == a.equipe and x != a and x.vivant and not x.fixe and x.pv < x.pv_max * 0.6 and x.pos.distance_to(a.pos) < portee and c.vue(a.pos, x.pos):
				c.attaque(a, _vise(x) - a.pos)
				t_tir = 0.4
				return
	if b:
		var d := b.pos.distance_to(a.pos) - b.rayon
		if d < portee * 0.97 and (cloche or c.vue(a.pos, b.pos)):
			if motif == "verser" and a.munitions < 2.0 and d > 4.0: return
			var p := _vise(b)
			c.attaque(a, p - a.pos, p.distance_to(a.pos))
			t_tir = lerpf(0.75, 0.12, adresse) * c.rng.randf_range(0.7, 1.4)
			return
	if c.mode == "floraison":
		var ar := c.arbre2(1 - a.equipe)
		if ar.distance_to(a.pos) < portee + 1.3 and a.munitions >= 1.6 and (cloche or c.arene.mur(a.pos.lerp(ar, 0.45)) > 0.1):
			c.attaque(a, ar - a.pos, ar.distance_to(a.pos))
			t_tir = 0.4
			return
	if motif == "cosse":
		var d := but.distance_to(a.pos)
		if d < portee * 0.9 and (cloche or c.vue(a.pos, but)):
			c.attaque(a, but - a.pos, d)
			t_tir = 0.5

func _super(b: Acteur) -> bool:
	var s := a.s
	var d := b.pos.distance_to(a.pos) if b else 1e9
	var n := 0
	for x in c.ennemis(a.equipe):
		if c.visible_pour(x, a.equipe) and x.pos.distance_to(a.pos) < float(s.super_portee): n += 1
	if a.fixe: return false
	var ok := false
	var dir := (b.pos - a.pos) if b else Vector2.ZERO
	match s.super:
		"ruee": ok = b != null and d < 6.0 and c.vue(a.pos, b.pos) and a.pv > a.pv_max * 0.3 or (motif == "fuir" and b != null)
		"boule": ok = b != null and d < 6.5 and c.vue(a.pos, b.pos)
		"grondement": ok = n >= 2 or (n == 1 and d < 3.4)
		"bond": ok = b != null and d < 8.0 and d > 1.5 and a.pv > a.pv_max * 0.35
		"tunnel": ok = b != null and d > 2.5 and d < 11.0 and a.pv > a.pv_max * 0.35 or (motif == "fuir" and b != null)
		"bourrasque": ok = b != null and d < 8.0 and (b.gouttes >= 2 or d < 4.0 or b.pos.distance_to(c.arbre2(a.equipe)) < 6.0)
		"halo":
			var bl := 0
			for x in c.acteurs:
				if x.equipe == a.equipe and x.vivant and not x.fixe and x.pos.distance_to(a.pos) < 3.6 and x.pv < x.pv_max * 0.62: bl += 1
			ok = bl >= 2 or (bl == 1 and n > 0 and a.pv < a.pv_max * 0.6)
		"rejeton": ok = b != null and d < 8.5
	if motif == "fuir" and s.super in ["ruee", "tunnel"]: dir = -dir
	if ok and c.rng.randf() < 0.3 + adresse * 0.7:
		t_tir = 0.4
		return c.lance_super(a, dir, minf(d, s.super_portee) if d < 1e8 else -1.0)
	if ok: t_tir = 0.3
	return false
