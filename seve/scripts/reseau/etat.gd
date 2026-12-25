class_name Etat
## La partie entière dans un paquet d'octets : de quoi vérifier que deux téléphones voient la même chose,
## et recoller celui qui s'est écarté. Rien n'est désérialisé en objet : que des nombres, des mots et des renvois.

const COMBAT := ["ecoule", "temps", "t_source", "t_fruit", "score", "stades", "fissure", "crue", "derniere", "dix", "_inverse", "vague", "t_vague", "a_venir", "chene_pv", "points", "verse", "_nz"]
const ACTEUR := ["pos", "vit", "veut", "regard", "pv", "pv_max", "bouclier", "bouclier_t", "munitions", "delai", "charge", "gouttes", "vivant", "t_retour", "invuln", "etourdi", "lent", "lent_f", "revele", "calme", "pousse", "actes", "depot_t", "hauteur", "degats_f", "enracine", "brule", "furtif", "coup_double", "vif", "fort", "passage", "puissance", "couronnes", "serie_ko", "pique", "vie_duree", "dernier", "vrai", "stats", "plus"]
const TIR := ["genre", "pos", "dir", "v", "reste", "portee", "r", "degats", "equipe", "de", "touches", "h", "age", "bonus", "depuis", "but", "duree", "perce", "tour", "est_super", "arbre", "rebonds", "guide", "retour", "effet"]
const ZONE := ["num", "genre", "pos", "r", "duree", "age", "degats", "tic", "pas", "equipe", "de", "est_super", "plus"]
const GOUTTE := ["pos", "h", "vit", "vh", "age", "vers", "arbre", "t", "de", "sol", "interdit", "interdit_t", "valeur", "genre", "camp"]
const SEC := ["t", "t_chemin", "route", "i", "cadence", "cible", "sur_arbre", "tours", "ebranlement", "sonne", "cote"]
const MAX := 262144

# ------------------------------------------------------------ écrire

static var _gros := false
## De quoi comparer deux téléphones. Arrondi au soixante-quatrième : leurs sinus peuvent différer au dernier chiffre.
static func empreinte(c: Combat) -> int:
	_gros = true
	var h := hash(prend(c))
	_gros = false
	return h

static func prend(c: Combat) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_64(c.rng.state)
	b.put_u16(c._num)
	for n: String in COMBAT: _met(b, c.get(n))
	b.put_u16(c.acteurs.size())
	for a in c.acteurs:
		b.put_u16(a.num)
		_met(b, a.id)
		b.put_u8(a.equipe)
		for n: String in ACTEUR:
			if n != "stats": _met(b, a.get(n))
			else:
				var s := a.stats.duplicate()
				s.erase("bulles") # les bulles ne passent pas par les pas de la partie
				_met(b, s)
		if a.ia is IASec:
			for n: String in SEC: _met(b, a.ia.get(n))
		elif a.ia is IARejeton: _met(b, a.ia.t)
	_met(b, c.boss)
	for l: Array in [[c.tirs, TIR], [c.zones, ZONE], [c.gouttes, GOUTTE]]:
		b.put_u16(l[0].size())
		for x in l[0]:
			for n: String in l[1]: _met(b, x.get(n))
	b.put_u16(c.cosses.size())
	for o in c.cosses: b.put_double((roundf(o.t * 64.0) if _gros else o.t) if o.t > 0.0 else 0.0)
	b.put_u16(c.fruits.size())
	for f in c.fruits:
		for n in ["genre", "pos", "t", "garde"]: _met(b, f[n])
	if c.regles:
		for n: String in c.regles.etat(): _met(b, c.regles.get(n))
	return b.data_array

static func _r(x: float) -> int: return roundi(clampf(x, -1e12, 1e12) * 64.0)

static func _met(b: StreamPeerBuffer, x) -> void:
	if _gros:
		match typeof(x):
			TYPE_FLOAT:
				b.put_64(_r(x))
				return
			TYPE_VECTOR2:
				b.put_64(_r(x.x))
				b.put_64(_r(x.y))
				return
			TYPE_VECTOR3:
				for i in 3: b.put_64(_r(x[i]))
				return
			TYPE_PACKED_VECTOR2_ARRAY:
				for p: Vector2 in x:
					b.put_64(_r(p.x))
					b.put_64(_r(p.y))
				return
	match typeof(x):
		TYPE_NIL: b.put_u8(0)
		TYPE_BOOL: b.put_u8(2 if x else 1)
		TYPE_INT:
			if absi(x) < 32000:
				b.put_u8(11)
				b.put_16(x)
			else:
				b.put_u8(3)
				b.put_64(x)
		TYPE_FLOAT:
			if x == 0.0: b.put_u8(12)
			else:
				b.put_u8(4)
				b.put_double(x)
		TYPE_VECTOR2:
			b.put_u8(5)
			b.put_float(x.x + 0.0)
			b.put_float(x.y + 0.0)
		TYPE_VECTOR3:
			b.put_u8(10)
			for i in 3: b.put_float(x[i])
		TYPE_STRING, TYPE_STRING_NAME:
			b.put_u8(6)
			var s := String(x).to_utf8_buffer()
			b.put_u8(mini(255, s.size()))
			b.put_data(s.slice(0, 255))
		TYPE_PACKED_VECTOR2_ARRAY:
			b.put_u8(13)
			b.put_u16(x.size())
			for p: Vector2 in x:
				b.put_float(p.x)
				b.put_float(p.y)
		TYPE_ARRAY:
			b.put_u8(8)
			b.put_u16(x.size())
			for y in x: _met(b, y)
		TYPE_DICTIONARY:
			b.put_u8(9)
			b.put_u16(x.size())
			for k in x:
				_met(b, k)
				_met(b, x[k])
		TYPE_OBJECT:
			if is_instance_valid(x) and x is Acteur and not x.is_queued_for_deletion():
				b.put_u8(7)
				b.put_u16(x.num)
			else: b.put_u8(0)
		_: b.put_u8(0)

# ------------------------------------------------------------ lire

class Lecture extends RefCounted:
	var b := StreamPeerBuffer.new()
	var qui := {} ## num -> Acteur
	var rate := false
	func reste() -> int: return b.get_size() - b.get_position()
	func lit(prof := 0) -> Variant:
		if rate or prof > 6 or reste() < 1:
			rate = true
			return null
		var t := b.get_u8()
		if reste() < {3: 8, 4: 8, 5: 8, 6: 1, 7: 2, 8: 2, 9: 2, 10: 12, 11: 2, 13: 2}.get(t, 0) as int:
			rate = true
			return null
		match t:
			0: return null
			1: return false
			2: return true
			3: return b.get_64()
			4: return _sain(b.get_double())
			5:
				var x := _sain(b.get_float())
				return Vector2(x, _sain(b.get_float()))
			6:
				var n := b.get_u8()
				if reste() < n: rate = true; return ""
				return (b.get_data(n)[1] as PackedByteArray).get_string_from_utf8() if n else ""
			7: return qui.get(b.get_u16())
			8, 9, 13:
				var n := b.get_u16()
				if n > reste(): rate = true; return null
				if t == 13:
					var l := PackedVector2Array()
					if n * 8 > reste(): rate = true; return l
					for i in n:
						var x := _sain(b.get_float())
						l.append(Vector2(x, _sain(b.get_float())))
					return l
				if t == 8:
					var l: Array = []
					for i in n:
						l.append(lit(prof + 1))
						if rate: break
					return l
				var d := {}
				for i in n:
					var k = lit(prof + 1)
					d[k] = lit(prof + 1)
					if rate: break
				d.erase(null)
				return d
			10:
				var v := Vector3.ZERO
				for i in 3: v[i] = _sain(b.get_float())
				return v
			11: return b.get_16()
			12: return 0.0
		rate = true
		return null
	func _sain(x: float) -> float:
		if is_finite(x) and absf(x) < 1e12: return x
		rate = true
		return 0.0

## Pose x dans o.n si le type convient. Les tableaux typés gardent leur type.
static func _pose(o: Object, n: String, x, l: Lecture) -> void:
	var y = o.get(n)
	if y is Array and x is Array:
		if y.is_typed():
			for z in x:
				if typeof(z) != y.get_typed_builtin(): l.rate = true; return
		y.assign(x)
	elif typeof(y) == typeof(x) or y is int and x is float or y is float and x is int: o.set(n, x)
	elif x == null and (y == null or y is Object): o.set(n, null)
	elif x is Acteur and (y == null or y is Acteur): o.set(n, x)
	elif y == null and x is Vector2: o.set(n, x)
	else: l.rate = true

## Remet la partie dans l'état donné. Faux si le paquet est abîmé : la partie reste alors comme elle était.
static func pose(c: Combat, octets: PackedByteArray) -> bool:
	var avant := prend(c)
	var ok := _pose_tout(c, octets)
	if not ok: _pose_tout(c, avant)
	for a in c.acteurs: a.file.clear()
	return ok

static func _pose_tout(c: Combat, octets: PackedByteArray) -> bool:
	if octets.size() < 12 or octets.size() > MAX: return false
	var l := Lecture.new()
	l.b.data_array = octets
	var graine := l.b.get_64()
	var num := l.b.get_u16()
	for a in c.acteurs: l.qui[a.num] = a
	for n: String in COMBAT:
		var x = l.lit()
		if l.rate: return false
		_pose(c, n, x, l)
	if l.reste() < 2: return false
	var nb := l.b.get_u16()
	if nb > 200: return false
	# premier passage : les nouveaux venus doivent exister avant qu'on parle d'eux
	var ici := l.b.get_position()
	var ordre: Array[Acteur] = []
	var neufs := {}
	for passe in 2:
		l.b.seek(ici)
		for i in nb:
			if l.reste() < 4: return false
			var k := l.b.get_u16()
			var id = l.lit()
			if l.rate or not id is String or l.reste() < 1: return false
			var e := l.b.get_u8()
			var a: Acteur = l.qui.get(k)
			if a == null:
				if not (Donnees.SECS.has(id) or id == "rejeton"): return false
				a = c.ajoute(id, e, {}, Vector2.ZERO)
				a.num = k
				a.ia = IARejeton.new(a) if id == "rejeton" else IASec.new(a)
				l.qui[k] = a
				neufs[a] = true
			elif a.id != id or passe == 1 and ordre.has(a): return false
			var debout := a.vivant
			for n: String in ACTEUR:
				var x = l.lit()
				if l.rate: return false
				if passe == 1:
					if n == "stats" and x is Dictionary: x["bulles"] = a.stats.bulles
					_pose(a, n, x, l)
			if a.ia is IASec:
				for n: String in SEC:
					var x = l.lit()
					if passe == 1: _pose(a.ia, n, x, l)
			elif a.ia is IARejeton:
				var x = l.lit()
				if passe == 1: _pose(a.ia, "t", x, l)
			if passe == 1:
				ordre.append(a)
				if neufs.has(a): a.avant = a.pos
				if c.visuel and debout != a.vivant and not a.fixe:
					if a.vivant: a.corps.revivre()
					else: a.corps.mourir()
	for a in c.acteurs:
		if not ordre.has(a) and not (a.sec or a.id == "rejeton"): return false # un héros ne s'efface pas
	for a in c.acteurs:
		if not ordre.has(a): a.queue_free()
	c.acteurs = ordre
	var chef = l.lit()
	if l.rate: return false
	c.boss = chef if chef is Acteur else null
	# tirs, zones, gouttes : on refait la liste, les zones gardent leur image
	var vues := {}
	for z in c.zones: vues[z.num] = z
	var listes: Array = [[], [], []]
	var genres := [[Combat.Tir, TIR], [Combat.Zone, ZONE], [Combat.Goutte, GOUTTE]]
	for q in 3:
		if l.reste() < 2: return false
		var n := l.b.get_u16()
		if n > 600: return false
		for i in n:
			var o: RefCounted = genres[q][0].new()
			for p: String in genres[q][1]:
				_pose(o, p, l.lit(), l)
				if l.rate: return false
			if q == 1 and vues.has(o.num):
				o.vue = vues[o.num].vue
				vues.erase(o.num)
			listes[q].append(o)
	c.tirs.assign(listes[0])
	c.gouttes.assign(listes[2])
	for z: Combat.Zone in vues.values():
		if c.visuel: c.fx.zone_fin(z)
	c.zones.assign(listes[1])
	if c.visuel:
		for z in c.zones:
			if z.vue == null: c.fx.zone(z)
	if l.reste() < 2: return false
	var nc := l.b.get_u16()
	if nc != c.cosses.size() or l.reste() < nc * 8: return false
	for o in c.cosses:
		o.t = l.b.get_double()
		if o.noeud: o.noeud.visible = o.t <= 0.0
	if l.reste() < 2: return false
	var nf := l.b.get_u16()
	if nf > 60: return false
	var anciens := c.fruits.duplicate()
	c.fruits.clear()
	for i in nf:
		var g = l.lit()
		var p = l.lit()
		var t = l.lit()
		var garde = l.lit()
		if l.rate or not (g is String and p is Vector2 and garde is bool and (g in Combat.FRUITS)): return false
		var f := {"genre": g, "pos": p, "t": float(t), "noeud": null, "garde": garde}
		for v in anciens:
			if v.genre == g and v.pos.distance_to(p) < 0.05:
				f.noeud = v.noeud
				anciens.erase(v)
				break
		if f.noeud == null and c.visuel: f.noeud = c.montre_fruit(g, p)
		c.fruits.append(f)
	for v in anciens:
		if v.noeud: v.noeud.queue_free()
	if c.regles:
		for n: String in c.regles.etat():
			var x = l.lit()
			if l.rate: return false
			_pose(c.regles, n, x, l)
	if c.regles is ModeBrume and c.joueur: c.place = c.regles.places.get(c.joueur, c.place)
	c.rng.state = graine
	c._num = num
	for e in 2: c._montre_arbre(e)
	return not l.rate
