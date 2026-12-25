class_name IA extends RefCounted
## Un bot qui joue comme quelqu'un : il ne voit que son écran, réagit en retard, vise en suivant,
## se trompe, garde un coup, se vexe, fête, aide, tend des pièges. adresse 0..1 règle la main, car le caractère.

var a: Acteur
var c: Combat
var adresse := 0.5
var place := 0
var car: Dictionary
var role := "objectif" ## objectif, garde, chasse, sape
var humeur := 0.5
var ecart := Vector2.ZERO ## place personnelle dans le groupe

var but := Vector2.ZERO
var motif := ""
var cible: Acteur
var proches := 0
var amis := 0

var t_pense := 0.0
var t_tir := 0.0
var t_chemin := 0.0
var t_role := 0.0
var fige := 0.0 ## hésitation : les pouces ne bougent plus
var pitre := 0.0 ## tourne sur lui-même
var route := PackedVector2Array()
var iroute := 0
var cote := 1.0
var t_cote := 0.0
var pause_pas := 0.0
var esquive := Vector2.ZERO
var bloque := 0.0
var derniere_pos := Vector2.ZERO
var _reste_salve := 2
var seuil := 5

var vus := {} ## acteur -> temps depuis qu'il est à l'écran
var memoire := {} ## acteur -> {pos, t} : où il a disparu
var juges := {} ## tir -> je l'ai vu venir ou non
var v_est := Vector2.ZERO ## vitesse supposée de la cible, toujours un peu en retard
var err := Vector2.ZERO
var acquis := 0.0
var _avant: Acteur
var repli := false
var ennemi_jure: Acteur
var t_jure := 0.0
var morts_suite := 0
var t_embuscade := 0.0
var t_social := 3.0
var _dire: Array = [] ## [dans, quand]
var nerfs := 0.0 ## agacement : tire trop vite, vise moins bien

func _init(acteur: Acteur, i: int, adr: float) -> void:
	a = acteur
	c = a.c
	place = i
	adresse = clampf(adr, 0.0, 1.0)
	humeur = c.hasard.randf()
	if a.habitue != "": car = Habitues.caractere(a.habitue)
	else: car = Habitues.CARACTERES[Habitues.CARACTERES.keys()[c.hasard.randi() % Habitues.CARACTERES.size()]]
	seuil = clampi(int(car.seuil) + c.hasard.randi_range(-1, 1), 2, Donnees.PORTAGE - 1)
	ecart = Vector2.from_angle(TAU * (i / 3.0 + humeur * 0.3)) * lerpf(0.6, 1.0, humeur)
	t_pense = c.hasard.randf() * 0.4
	fige = c.hasard.randf_range(0.0, 0.7) * (1.2 - adresse) # le temps de poser les pouces
	_role()
	if c.hasard.randf() < 0.3 + 0.4 * float(car.farce): _dire.append([c.hasard.randf_range(0.4, 2.5), "salut"])

func _role() -> void:
	t_role = c.hasard.randf_range(9.0, 18.0)
	role = car.role if c.hasard.randf() < 0.72 else ["objectif", "garde", "chasse", "sape"][c.hasard.randi() % 4]
	# il faut toujours quelqu'un sur l'objectif
	if role != "objectif":
		for b in c.acteurs:
			if b != a and b.equipe == a.equipe and b.ia is IA and b.ia.role == "objectif": return
		if c.hasard.randf() < 0.6: role = "objectif"

func reaction() -> float: return lerpf(0.42, 0.16, adresse)
func ose(p: float) -> bool: return c.hasard.randf() < p

func pense(dt: float) -> void:
	t_pense -= dt
	t_tir -= dt
	t_cote -= dt
	t_chemin -= dt
	t_role -= dt
	t_jure -= dt
	fige -= dt
	pitre -= dt
	pause_pas -= dt
	nerfs = maxf(0.0, nerfs - dt * 0.06)
	if t_jure <= 0.0: ennemi_jure = null
	if t_role <= 0.0: _role()
	if t_cote <= 0.0:
		t_cote = c.hasard.randf_range(0.28, 1.15)
		if c.hasard.randf() < 0.66: cote = -cote
		if c.hasard.randf() < 0.12 * (1.3 - adresse): pause_pas = c.hasard.randf_range(0.1, 0.3)
	_regarde(dt)
	if t_pense <= 0.0:
		t_pense = lerpf(0.42, 0.2, adresse) * c.hasard.randf_range(0.75, 1.35)
		var m := motif
		_choisit()
		if motif != m and m != "" and c.hasard.randf() < 0.22 * (1.25 - adresse): fige = c.hasard.randf_range(0.08, 0.3)
		_esquive()
	_marche(dt)
	if t_tir <= 0.0 and fige <= 0.0: _tire()
	if c.visuel: _parle(dt)

# ------------------------------------------------------------ voir

func _regarde(dt: float) -> void:
	for b in c.acteurs:
		if b.equipe == a.equipe: continue
		var q := b.pos - a.pos
		# ce que montre un écran de téléphone, pas la carte entière
		var la: bool = b.vivant and absf(q.x) < 12.5 and absf(q.y) < 7.5 and c.visible_pour(b, a.equipe)
		if la:
			vus[b] = float(vus.get(b, 0.0)) + dt
			memoire.erase(b)
		elif vus.has(b):
			if b.vivant: memoire[b] = {"pos": b.pos, "t": c.ecoule}
			vus.erase(b)
	for b in memoire.keys():
		if not is_instance_valid(b) or not b.vivant or c.ecoule - float(memoire[b].t) > 5.0: memoire.erase(b)
	for b in vus.keys():
		if not is_instance_valid(b): vus.erase(b)
	if cible and (not is_instance_valid(cible) or not vus.has(cible)): cible = null
	if cible != _avant:
		_avant = cible
		acquis = 0.0
		if cible:
			v_est = Vector2.ZERO
			err = Vector2.from_angle(c.hasard.randf() * TAU) * lerpf(1.3, 0.35, adresse)
			_reste_salve = 1 + c.hasard.randi() % 3
	if cible:
		acquis += dt
		# l'œil suit la cible avec un temps de retard : un crochet le trompe
		v_est = v_est.lerp(cible.vit, 1.0 - exp(-lerpf(2.2, 7.5, adresse) * dt))
		var calme := lerpf(0.62, 0.1, adresse) * (1.0 + nerfs * 0.8)
		err = err.lerp(Vector2(c.hasard.randfn(0.0, calme), c.hasard.randfn(0.0, calme)), 1.0 - exp(-3.2 * dt))

func connu(b: Acteur) -> bool: return float(vus.get(b, 0.0)) > reaction()

func buisson(autour: Vector2, r: float) -> Vector2:
	for i in 14:
		var p := autour + Vector2.from_angle(c.hasard.randf() * TAU) * r * sqrt(c.hasard.randf())
		if c.arene.herbe(p) and c.arene.mur(p) > 0.5: return p
	return Vector2.INF

# ------------------------------------------------------------ décider

func _choisit() -> void:
	var dc := 1e9
	proches = 0
	amis = 0
	var prise: Acteur
	for b in c.acteurs:
		if not b.vivant: continue
		if b.equipe == a.equipe:
			if b != a and not b.fixe and b.pos.distance_to(a.pos) < 8.0: amis += 1
			continue
		if not connu(b): continue
		var d := b.pos.distance_to(a.pos)
		if d < 8.0: proches += 1
		if d > 16.0: continue
		var n := d - b.gouttes * 0.5 + b.pv / b.pv_max * 3.0 + (4.0 if b.invuln > 0.0 else 0.0) + (2.0 if b.fixe else 0.0) - 0.35 * b.couronnes
		if b == cible: n -= 2.0 # on ne change pas de cible toutes les secondes
		if b == ennemi_jure: n -= 3.5 * float(car.rancune)
		if c.mode == "floraison" and b.pos.distance_to(c.arbre2(a.equipe)) < 6.0: n -= 3.0
		if c.mode == "nuit" and b.pos.distance_to(c.arbre2(0)) < 6.0: n -= 4.0
		if b == c.boss and c.mode == "final": n += 12.0
		if n < dc: dc = n; prise = b
	cible = prise
	var maison := c.arbre2(a.equipe) if c.mode != "brume" else a.pos
	if c.mode == "final" and c.boss: maison = c.boss.pos
	var dm := a.pos.distance_to(maison)
	var vie := a.pv / a.pv_max
	var danger := cible != null and cible.pos.distance_to(a.pos) < float(cible.s.get("portee", 5.0)) + 2.5
	# se retirer, et ne revenir que remis d'aplomb
	var peur := lerpf(0.12, 0.46, float(car.prudence)) * lerpf(0.7, 1.05, adresse) - (0.12 if ennemi_jure and t_jure > 0.0 else 0.0) + (0.22 if c.mode == "brume" else 0.0)
	if vie < peur and (danger or proches > 0): repli = true
	elif vie > lerpf(0.62, 0.85, float(car.prudence)) or (not danger and vie > 0.55 and a.calme > 2.5 and float(car.audace) > 0.6): repli = false
	var sans_objet: bool = c.regles == null or c.regles.peut_tirer(a)
	if repli and sans_objet and c.mode != "nuit" and (a.gouttes == 0 or c.mode != "floraison"):
		if danger or a.calme < 4.0:
			var loin := maison if c.mode in ["floraison", "noix", "couronnes", "cercle", "escargot"] and dm > 3.0 else a.pos + ((a.pos - cible.pos).normalized() if cible else Vector2.UP) * 6.0
			if c.regles is ModeBrume and c.regles.dehors(loin, 1.0): loin = c.regles.centre
			_va(loin.clamp(-c.arene.taille / 2 + Vector2.ONE, c.arene.taille / 2 - Vector2.ONE), "fuir")
			return
		if t_embuscade <= 0.0:
			var b := buisson(a.pos, 5.0)
			t_embuscade = 1.5
			if b != Vector2.INF:
				_va(b, "souffler")
				return
	t_embuscade -= t_pense
	if c.regles:
		if c.regles.bot(self): return
		if _aider(): return
		if cible and cible.pos.distance_to(a.pos) < lerpf(9.0, 14.0, float(car.audace)):
			_va(cible.pos, "chasser")
			return
		if _fruit(8.0): return
		if _guetter(Vector2(c.arene.source.x, c.arene.source.z)): return
		_va(Vector2(c.arene.source.x, c.arene.source.z) + ecart * 3.5 + Vector2(-2.5 if a.equipe == 0 else 2.5, 0), "centre")
		return
	# rentrer verser
	var assez := a.gouttes >= seuil
	if c.mode == "floraison":
		if c.score[a.equipe] + a.gouttes >= c.objectif: assez = a.gouttes > 0
		if c.temps < dm / 3.6 + 5.0 and not c.derniere: assez = a.gouttes > 0
		if c.derniere: assez = a.gouttes > 0
		if dm < 6.0 and a.gouttes > 0: assez = true
	else: assez = a.gouttes >= mini(seuil, 3) or (dm < 7.0 and a.gouttes > 0)
	if assez or (a.gouttes >= 2 and (vie < 0.3 + 0.3 * float(car.prudence) or proches > amis + 1)):
		_va(maison + (a.pos - maison).normalized() * 2.4, "verser")
		return
	if c.mode == "nuit":
		_nuit(maison)
		return
	# défendre
	if c.mode == "floraison":
		for b in c.ennemis(a.equipe):
			if connu(b) and b.pos.distance_to(maison) < 7.5 and (role == "garde" or dm < 14.0):
				cible = b
				_va(b.pos, "defendre")
				return
	# saper leur arbre dès que la voie est libre
	if c.mode == "floraison" and (role == "sape" or place == 1) and vie > 0.65 and a.gouttes < 3 and c.score[1 - a.equipe] > 3:
		var leur := c.arbre2(1 - a.equipe)
		var garde := 0
		for b in c.ennemis(a.equipe):
			if vus.has(b) and b.pos.distance_to(leur) < 8.0: garde += 1
		if garde == 0 or (motif == "saper" and garde == 1 and vie > 0.8):
			_va(leur + (a.pos - leur).normalized() * clampf(float(a.s.portee) * 0.75, 2.2, 5.5), "saper")
			return
	if _aider(): return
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
				elif b.equipe != a.equipe and b != c.boss and vus.has(b) and b.pos.distance_to(x.pos) < 4.0: d += 3.0 * (1.3 - vie) * (1.5 - float(car.audace))
		if d < vg: vg = d; g = x
	var envie := 5.0 - 3.5 * (float(car.audace) - 0.5) - (1.5 if role == "chasse" else 0.0)
	var chasse: bool = cible != null and (cible.gouttes >= 3 or cible.pv / cible.pv_max < 0.45 or a.s.portee < 5.0 or role == "chasse" or cible == ennemi_jure) and cible.pos.distance_to(a.pos) < 9.0 and vie > 0.5
	if c.mode == "final" and cible == c.boss: chasse = false
	if chasse and (g == null or vg > envie):
		_va(cible.pos, "chasser")
		return
	if _fruit(minf(5.0, vg)): return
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
	if _guetter(s): return
	_va(s + ecart * 3.4 + Vector2(-2.0 if a.equipe == 0 else 2.0, 0), "centre")

## Un fruit à portée de pas.
func _fruit(dmax: float) -> bool:
	for f in c.fruits:
		if f.pos.distance_to(a.pos) < dmax:
			_va(f.pos, "ramasser")
			return true
	return false

## Un copain se bat pas loin : on y va.
func _aider() -> bool:
	if float(car.entraide) < 0.35 or a.pv < a.pv_max * 0.5: return false
	for b in c.acteurs:
		if b == a or b.equipe != a.equipe or not b.vivant or b.fixe or b.calme > 1.5: continue
		var d := b.pos.distance_to(a.pos)
		if d > 5.0 + 7.0 * float(car.entraide) or d < 3.5 or b.pv > b.pv_max * 0.7: continue
		if b.dernier and is_instance_valid(b.dernier) and b.dernier.vivant and b.dernier.equipe != a.equipe:
			if motif != "aider" and b.vrai: _dire.append([0.4, "viens"])
			_va(b.dernier.pos.lerp(b.pos, 0.4), "aider")
			return true
	return false

## Personne en vue : les patients se cachent dans l'herbe et attendent.
func _guetter(pres: Vector2) -> bool:
	if motif == "guetter":
		if t_embuscade > 0.0 and cible == null: return true
		t_embuscade = -8.0
		return false
	if t_embuscade > -4.0 or cible or float(car.patience) < 0.5 or not ose(0.12 * float(car.patience)): return false
	var b := buisson(pres, 6.0)
	if b == Vector2.INF: return false
	t_embuscade = c.hasard.randf_range(2.5, 5.0)
	_va(b, "guetter")
	return true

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
		if _fruit(9.0): return
		for x in c.gouttes:
			if x.vers == null and x.arbre < 0:
				_va(x.pos, "ramasser")
				return
		if a.gouttes > 0: _va(maison + (a.pos - maison).normalized() * 2.4, "verser")
		else: _va(maison + Vector2.from_angle(place * 2.3 + 0.6) * 5.0, "centre")

func va(p: Vector2, m: String) -> void: _va(p, m)
func _va(p: Vector2, m: String) -> void:
	var change := m != motif or p.distance_to(but) > 1.0
	motif = m
	but = p
	if t_chemin <= 0.0 or (change and t_chemin < 0.35):
		t_chemin = c.hasard.randf_range(0.55, 0.95)
		route = c.chemin(a.pos, _raccourci(p))
		iroute = 1 if route.size() > 1 else 0

## Un ressort ou un terrier qui fait gagner du chemin.
func _raccourci(p: Vector2) -> Vector2:
	var l := a.pos.distance_to(p)
	if l < 9.0 or a.passage > 0.0 or adresse < 0.25 or not (motif in ["verser", "porter", "chasser", "fuir", "defendre", "escorte", "tenir", "ramasser", "centre", "aider"]): return p
	var mieux := l * 0.8
	var r := p
	for x: Dictionary in c.arene.ressorts:
		var n: float = a.pos.distance_to(x.de) * 1.15 + 1.5 + (x.vers as Vector2).distance_to(p) * 1.05
		if n < mieux: mieux = n; r = x.de
	if c.regles is ModeNoix and (c.regles as ModeNoix).porteur == a: return r # la noix ne passe pas sous terre
	for t: Array in c.arene.terriers:
		for k in 2:
			var n: float = a.pos.distance_to(t[k]) * 1.15 + 1.5 + (t[1 - k] as Vector2).distance_to(p) * 1.05
			if n < mieux: mieux = n; r = t[k]
	return r

# ------------------------------------------------------------ bouger

func _voit_venir(t: Combat.Tir) -> bool:
	if not juges.has(t): juges[t] = c.hasard.randf() < 0.18 + adresse * 0.62
	return juges[t] and t.age > reaction() * 0.7

func _esquive() -> void:
	esquive = Vector2.ZERO
	if juges.size() > 60: juges.clear()
	for z in c.zones:
		if z.equipe != a.equipe and z.genre != "halo" and z.pos.distance_to(a.pos) < z.r + 0.4 and z.age > reaction():
			esquive = (a.pos - z.pos).normalized()
			return
	for t in c.tirs:
		if t.equipe == a.equipe: continue
		if t.duree > 0.0:
			if t.but.distance_to(a.pos) < t.r + 0.6 and _voit_venir(t):
				esquive = (a.pos - t.but).normalized() if a.pos != t.but else Vector2.RIGHT
				return
			continue
		var q := a.pos - t.pos
		var av := q.dot(t.dir)
		if av < 0.0 or av > minf(t.reste, 7.0): continue
		var lat := q - t.dir * av
		if lat.length() < a.rayon + t.r + 0.35 and _voit_venir(t):
			var n := t.dir.orthogonal()
			esquive = n if lat.dot(n) >= 0.0 else -n
			return

func _marche(dt: float) -> void:
	var v := Vector2.ZERO
	if fige > 0.0:
		a.veut = a.veut.move_toward(Vector2.ZERO, dt * 8.0)
		return
	if pitre > 0.0 and esquive == Vector2.ZERO and cible == null:
		a.veut = Vector2.from_angle(c.ecoule * 13.0 * cote) * 0.8
		return
	var dc := cible.pos.distance_to(a.pos) if cible and is_instance_valid(cible) and cible.vivant else 1e9
	var portee: float = a.s.portee
	var garde := portee * (lerpf(0.88, 0.66, float(car.audace)) if portee > 5.0 else 0.35)
	var a_vue: bool = dc < portee + 1.0 and (a.s.genre in Combat.LOBES or a.s.genre in Bestiaire.PASSE_MURS or c.vue(a.pos, cible.pos))
	if motif in ["chasser", "defendre", "aider"] and a_vue and dc < garde:
		var q := (cible.pos - a.pos).normalized()
		v = q.orthogonal() * cote * 0.9
		if portee > 5.0 and dc < garde * 0.72: v -= q
		elif portee <= 5.0: v += q * 0.7
		# à vide, on recule le temps de recharger
		if a.munitions < 0.8 and adresse > 0.35 and portee > 5.0: v -= q * 0.8
		if pause_pas > 0.0: v *= 0.1
	elif motif in ["guetter", "souffler", "attendre"] and a.pos.distance_to(but) < 0.7: v = Vector2.ZERO
	elif motif == "saper" and a.pos.distance_to(but) < 1.0 and a_vue == false: v = Vector2.ZERO
	else:
		while iroute < route.size() and route[iroute].distance_to(a.pos) < 0.45: iroute += 1
		if iroute < route.size(): v = (route[iroute] - a.pos).normalized()
		elif but.distance_to(a.pos) > 0.3 and not (motif in ["centre", "tenir", "escorte", "appui", "garde"]): v = (but - a.pos).normalized()
		elif but.distance_to(a.pos) > 1.2: v = (but - a.pos).normalized()
		# la main n'est jamais une règle : la trajectoire ondule un peu
		if v != Vector2.ZERO: v = v.rotated(sin(c.ecoule * (1.7 + humeur) + humeur * 9.0) * lerpf(0.24, 0.07, adresse))
		if a_vue and dc < 7.0 and motif != "fuir": v += (cible.pos - a.pos).normalized().orthogonal() * cote * 0.45
		elif motif in ["centre", "tenir", "escorte", "appui", "garde", "fete"] and v == Vector2.ZERO: v = Vector2.from_angle(c.ecoule * (0.5 + humeur) + place * 2.0) * (0.35 if sin(c.ecoule * 0.8 + humeur * 7.0) > 0.0 else 0.0)
	if esquive != Vector2.ZERO: v = v * 0.4 + esquive * 1.2
	# décoince
	if v.length() > 0.5 and a.pos.distance_to(derniere_pos) < 0.6 * dt and a.enracine <= 0.0:
		bloque += dt
		if bloque > 0.5:
			v = v.rotated(PI / 2 * cote)
			if bloque > 0.9:
				bloque = 0.0
				t_chemin = 0.0
	else: bloque = maxf(0.0, bloque - dt)
	derniere_pos = a.pos
	# le pouce glisse, il ne se téléporte pas
	a.veut = a.veut.lerp(v.limit_length(1.0), 1.0 - exp(-16.0 * dt)) if v != Vector2.ZERO else a.veut.move_toward(Vector2.ZERO, dt * 10.0)

# ------------------------------------------------------------ tirer

func _vise(b: Acteur) -> Vector2:
	var s := a.s
	var d := b.pos.distance_to(a.pos)
	var t := d / maxf(8.0, s.v) + float(s.delai) + (0.28 if s.genre in Combat.LOBES else 0.0)
	var suivi := b == cible
	var v := (v_est if suivi else b.vit * 0.5) * t * lerpf(0.55, 1.0, adresse)
	return b.pos + v + (err if suivi else Vector2.ZERO) * clampf(d / 6.0, 0.35, 1.5) * (1.0 + 0.9 * exp(-3.0 * acquis))

## Lance la noix, pas un tir : même main, même tremblement.
func geste_vers(p: Vector2, dist: float) -> void:
	var d := (p - a.pos)
	var e := lerpf(0.2, 0.04, adresse)
	if c.attaque(a, d.rotated(c.hasard.randfn(0.0, e)), dist): t_tir = 0.5

func _tire() -> void:
	if a.delai > 0.0 or a.etourdi > 0.0: return
	if c.regles and not c.regles.peut_tirer(a): return
	var portee: float = a.s.portee
	var cloche: bool = a.s.genre in Combat.LOBES or a.s.genre in Bestiaire.PASSE_MURS
	var b: Acteur = cible if cible and is_instance_valid(cible) and cible.vivant and vus.has(cible) else null
	if b and (b.invuln > 0.0 or b.actes.get("intouchable", false)): b = null
	if a.actes.get("n", "") == "nuee" or a.plus.has("lune") and a.charge >= 1.0 and a.munitions < 1.0: return
	if a.actes.get("n", "") == "tunnel":
		if b and b.pos.distance_to(a.pos) < 1.6: c.sort_du_super(a)
		return
	if a.charge >= 1.0 and acquis > reaction() and _super(b): return
	if a.munitions < 1.0: return
	if a.id == "luce":
		for x in c.acteurs:
			if x.equipe == a.equipe and x != a and x.vivant and not x.fixe and x.pv < x.pv_max * 0.6 and x.pos.distance_to(a.pos) < portee and c.vue(a.pos, x.pos):
				c.attaque(a, _vise(x) - a.pos)
				t_tir = 0.4
				return
	if motif == "guetter" and b and b.pos.distance_to(a.pos) > portee * 0.75: return
	if b:
		var d := b.pos.distance_to(a.pos) - b.rayon
		# les moins doués tirent trop loin, les bons attendent d'être sûrs
		if d < portee * lerpf(1.06, 0.94, adresse) and (c.regles == null or c.regles.tire_sur(self, b)) and (cloche or c.vue(a.pos, b.pos)):
			if motif == "verser" and a.munitions < 2.0 and d > 4.0: return
			var fini := b.pv < float(a.s.degats) * int(a.s.n) * 0.9 * a.degats_f
			# garder une cartouche pour se défendre
			if a.munitions < 2.0 and not fini and d > 3.5 and not repli and nerfs < 0.6 and float(car.patience) * (0.4 + adresse) > 0.45 and a.pv < a.pv_max * 0.8:
				t_tir = 0.25
				return
			var p := _vise(b)
			c.attaque(a, p - a.pos, p.distance_to(a.pos))
			_reste_salve -= 1
			t_tir = c.hasard.randf_range(0.1, 0.32) * lerpf(1.7, 0.8, adresse)
			if _reste_salve <= 0 and not fini:
				_reste_salve = 1 + c.hasard.randi() % 3
				t_tir += c.hasard.randf_range(0.25, 0.9) * lerpf(1.1, 0.35, adresse) * (0.4 if nerfs > 0.6 else 1.0)
			return
	# vérifier le buisson où quelqu'un vient de disparaître
	if b == null and a.munitions > 2.2 and adresse > 0.3:
		for x: Acteur in memoire:
			var m: Dictionary = memoire[x]
			if c.ecoule - float(m.t) < 2.2 and a.pos.distance_to(m.pos) < portee and c.arene.herbe(m.pos) and ose(0.35):
				c.attaque(a, (m.pos as Vector2) + Vector2(c.hasard.randfn(0, 0.5), c.hasard.randfn(0, 0.5)) - a.pos, a.pos.distance_to(m.pos))
				m.t = -9.0
				t_tir = 0.6
				return
	if c.mode == "floraison":
		var ar := c.arbre2(1 - a.equipe)
		if ar.distance_to(a.pos) < portee + 1.3 and a.munitions >= 1.6 and (cloche or c.arene.mur(a.pos.lerp(ar, 0.45)) > 0.1):
			c.attaque(a, ar - a.pos, ar.distance_to(a.pos))
			t_tir = c.hasard.randf_range(0.35, 0.6)
			return
	if motif == "cosse":
		var d := but.distance_to(a.pos)
		if d < portee * 0.9 and (cloche or c.vue(a.pos, but)):
			c.attaque(a, but - a.pos, d)
			t_tir = 0.5

func _super(b: Acteur) -> bool:
	if a.fixe: return false
	var s := a.s
	if s.super == "copie": s = Donnees.HEROS[Bestiaire.modele(c, a)]
	var d := b.pos.distance_to(a.pos) if b else 1e9
	var n := 0
	for x in c.ennemis(a.equipe):
		if vus.has(x) and x.pos.distance_to(a.pos) < float(s.super_portee): n += 1
	var ok := false
	var dir := (b.pos + v_est * 0.3 - a.pos) if b else Vector2.ZERO
	var vie := a.pv / a.pv_max
	match s.super:
		"ruee": ok = b != null and d < 6.0 and c.vue(a.pos, b.pos) and vie > 0.3 or (motif == "fuir" and b != null)
		"boule": ok = b != null and d < 6.5 and c.vue(a.pos, b.pos)
		"grondement": ok = n >= 2 or (n == 1 and d < 3.4)
		"bond": ok = b != null and d < 8.0 and d > 1.5 and vie > 0.35
		"tunnel": ok = b != null and d > 2.5 and d < 11.0 and vie > 0.35 or (motif == "fuir" and b != null)
		"bourrasque": ok = b != null and d < 8.0 and (b.gouttes >= 2 or d < 4.0 or c.regles != null or b.pos.distance_to(c.arbre2(a.equipe)) < 6.0)
		"halo":
			var bl := 0
			for x in c.acteurs:
				if x.equipe == a.equipe and x.vivant and not x.fixe and x.pos.distance_to(a.pos) < 3.6 and x.pv < x.pv_max * 0.62: bl += 1
			ok = bl >= 2 or (bl == 1 and n > 0 and vie < 0.6)
		"rejeton": ok = b != null and d < 8.5
		"averse", "eclipse": ok = b != null and d < float(s.super_portee) + 1.0 and (n >= 2 or d < 5.0 or b.vit.length() < 1.5)
		"deferlante": ok = b != null and d < 8.0 and (n >= 2 or d < 4.5 or b.gouttes >= 2)
		"ombre": ok = b != null and d < 9.0 and d > 2.0 or (motif == "fuir" and b != null)
		"cocon", "racines": ok = b != null and d < float(s.super_portee) * 0.85 and (s.super == "racines" or c.vue(a.pos, b.pos, 0.3))
		"foudre", "meteore": ok = b != null and d < float(s.super_portee) and vie > 0.3 and (n >= 2 or b.pv < b.pv_max * 0.75 or d > 4.0)
		"barrage": ok = b != null and (motif == "fuir" and d < 7.0 or vie < 0.55 and d < 6.0 or n >= 2 and d > 2.5 and d < 7.0)
		"express": ok = b != null and d < 7.5 and vie > 0.3 and c.vue(a.pos, b.pos, 0.2)
		"bal": ok = b != null and (n >= 2 or d < 3.6)
		"ruche", "aimant", "maelstrom": ok = b != null and d < float(s.super_portee) + 1.0 and (n >= 2 or d < 5.5 or b.pv < b.pv_max * 0.6)
		"nuee": ok = b != null and d < 6.0 and (vie < 0.7 or n >= 2) or motif == "fuir" and b != null
		"toupie": ok = b != null and d < 4.5 or motif == "fuir" and b != null and d < 7.0
		"roue": ok = b != null and d < 7.0 and (n >= 2 or d < 5.0)
		"coupes": ok = b != null and d < 7.0 and vie > 0.25 and c.vue(a.pos, b.pos, 0.25)
		"renaissance": ok = b != null and d < 9.0 and (n >= 2 or b.pv < b.pv_max * 0.8 or vie < 0.5)
		"lune": ok = b != null and d < 5.0
	if s.super == "barrage" and b: d = minf(d * 0.6, 3.2) if motif == "fuir" or vie < 0.55 else d * 0.5
	if s.super in ["coupes", "renaissance"] and b: d = float(s.super_portee)
	if motif == "fuir" and s.super in ["ruee", "tunnel", "ombre", "nuee"]: dir = -dir
	if ok and c.hasard.randf() < 0.3 + adresse * 0.7:
		t_tir = 0.4
		return c.lance_super(a, dir, minf(d, s.super_portee) if d < 1e8 else -1.0)
	if ok: t_tir = 0.3
	return false

# ------------------------------------------------------------ vivre

func apprend_ko(qui: Acteur, par: Acteur) -> void:
	if qui == a:
		repli = false
		morts_suite += 1
		vus.clear()
		memoire.clear()
		nerfs = minf(1.0, nerfs + 0.3)
		if par and is_instance_valid(par) and not par.sec:
			if ose(float(car.rancune) * 0.6) or par == ennemi_jure or morts_suite >= 2:
				ennemi_jure = par
				t_jure = 26.0
				if morts_suite >= 2: _dire.append([4.6, "venge"])
		if ose(0.35): _dire.append([0.5, "mort"])
		fige = 0.35
	elif par == a and not qui.sec and not qui.fixe:
		morts_suite = 0
		nerfs = maxf(0.0, nerfs - 0.4)
		if qui == ennemi_jure: ennemi_jure = null
		if ose(0.16 + 0.5 * float(car.farce)): _dire.append([c.hasard.randf_range(0.3, 0.9), "ko"])
		if proches <= 1 and ose(0.55 * float(car.farce)): pitre = c.hasard.randf_range(0.5, 1.1)
	elif par and par.equipe == a.equipe and par.vrai and not qui.sec and ose(0.22): _dire.append([c.hasard.randf_range(0.5, 1.2), "bravo"])

## Le joueur vient d'envoyer une bulle : les copains répondent, les autres parfois.
func entend(de: Acteur, txt: String) -> void:
	if not a.vivant or de.pos.distance_to(a.pos) > 13.0: return
	if de.equipe == a.equipe:
		if txt == "aide":
			_dire.append([c.hasard.randf_range(0.4, 1.0), "viens"])
			_va(de.pos, "aider")
			t_pense = 1.6
		elif ose(0.65): _dire.append([c.hasard.randf_range(0.5, 1.4), {"pouce": "merci", "coeur": "merci", "feu": "bravo", "rire": "ko"}.get(txt, "salut")])
	elif ose(0.15 + 0.4 * float(car.farce)): _dire.append([c.hasard.randf_range(0.6, 1.5), "ko" if txt in ["pleure", "colere"] else "salut"])

func reagit(quand: String, chance := 0.5) -> void:
	if ose(chance): _dire.append([c.hasard.randf_range(0.3, 1.3), quand])

func _parle(dt: float) -> void:
	t_social -= dt
	for i in range(_dire.size() - 1, -1, -1):
		_dire[i][0] -= dt
		if _dire[i][0] > 0.0: continue
		var q: String = _dire[i][1]
		_dire.remove_at(i)
		if t_social > 0.0 or a.cache: continue
		# on ne parle pas tous en même temps
		if c.acteurs.reduce(func(n, x): return n + (0 if x.bulle.is_empty() else 1), 0) >= 2: continue
		t_social = c.hasard.randf_range(5.0, 11.0)
		_dit(q)
	if a.pv < a.pv_max * 0.28 and proches >= 2 and t_social <= 0.0 and ose(0.01):
		t_social = 12.0
		_dit("aide")
	if t_social < -14.0 and cible == null and ose(0.004 * float(car.farce)):
		t_social = 10.0
		if ose(0.5) and a.vit.length() < 1.0: a.danser()
		else: _dit("attend")

func _dit(q: String) -> void:
	var m := Habitues.mot(a.habitue, q) if a.habitue != "" else ""
	if m != "" and ose(0.55): a.dit("mot", m)
	else: a.dit("emote", Habitues.EMOTES.get(q, ["pouce"])[c.hasard.randi() % Habitues.EMOTES.get(q, ["pouce"]).size()])
