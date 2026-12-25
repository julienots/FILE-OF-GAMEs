class_name Bestiaire
## Tirs, supers et passifs des treize héros de la 3.0. Combat appelle ici, l'image est dans FXPlus.
## Tout ce qui compte vit dans actes, plus, effet ou les zones : c'est ce qui voyage en ligne.

const RESTE := {"scie": 0.7} ## temps passé à tourner sur place
const FINS := ["rivet", "aimant", "maelstrom"] ## zones qui finissent par quelque chose
const PASSE_MURS := ["tentacule"]
const COPIABLES := ["ruee", "boule", "grondement", "bond", "tunnel", "bourrasque", "halo", "rejeton", "averse", "deferlante", "ombre", "cocon", "racines", "foudre", "meteore", "eclipse",
	"barrage", "express", "bal", "ruche", "aimant", "nuee", "toupie", "roue", "coupes", "renaissance", "maelstrom", "lune"]

# ------------------------------------------------------------ outils

## Le geste à jouer pour ce tir : Fenrir enchaîne trois coups différents.
static func geste(a: Acteur) -> String:
	return ["tir", "tir_2", "tir_3"][int(a.plus.get("croc", 0)) % 3] if a.id == "fenrir" else "tir"

static func bruit_tir(a: Acteur) -> String:
	return "fenrir_faux" if a.id == "fenrir" and int(a.plus.get("croc", 0)) == 2 else a.id + "_tir"

## La fiche dont le super est en train de servir : la sienne, ou celle que Nuance a copiée.
static func fiche(a: Acteur) -> Dictionary:
	return Donnees.HEROS[a.plus.copie] if a.plus.has("copie") else a.s

## Qui Nuance imiterait maintenant.
static func modele(c: Combat, a: Acteur) -> String:
	var r := ""
	for ami in 2:
		var m := 1e9
		for b in c.acteurs:
			if b == a or b.sec or b.fixe or b.id == "nuance" or not b.vivant or (b.equipe == a.equipe) != (ami == 1): continue
			var d := b.pos.distance_to(a.pos)
			if d < m and (ami == 1 or d < 13.0): m = d; r = b.id
		if r != "": return r
	return "noisette"

static func _lourd(b: Acteur) -> float: return 0.3 if b.rayon > 0.8 else 1.0

static func _au_centre(z: Combat.Zone, p: Vector2) -> Vector2:
	var l: Vector2 = (z.plus.dir as Vector2).orthogonal()
	return z.pos + l * clampf((p - z.pos).dot(l), -float(z.plus.l), float(z.plus.l))

## Un barrage adverse coupe-t-il ce chemin ?
static func barre(c: Combat, a: Vector2, b: Vector2, equipe: int) -> bool:
	for z in c.barrages:
		if z.equipe == equipe: continue
		var n: Vector2 = z.plus.dir
		var l := n.orthogonal()
		var da: float = (a - z.pos).dot(n)
		var db: float = (b - z.pos).dot(n)
		if da * db > 0.0: continue
		if absf(((a.lerp(b, absf(da) / maxf(0.001, absf(da) + absf(db)))) - z.pos).dot(l)) < float(z.plus.l) + 0.2: return true
	return false

## Personne d'en face ne traverse les rondins.
static func repousse(c: Combat, a: Acteur) -> void:
	for z in c.barrages:
		if z.equipe == a.equipe or a.hauteur > 1.0: continue
		var q := _au_centre(z, a.pos)
		var d := a.pos - q
		var m := a.rayon * 0.8 + 0.4
		if d.length() >= m: continue
		if d.length() < 0.02: d = -(z.plus.dir as Vector2)
		a.pos = c.glisse(q + d.normalized() * m, Vector2.ZERO, a.rayon * 0.9)

## Ligne instantanée : renvoie la longueur parcourue avant un mur. f(b, distance) pour chaque touché.
static func ligne(c: Combat, a: Acteur, o: Vector2, dir: Vector2, lon: float, large: float, d: float, f: Callable, sup := false) -> float:
	var l := 0.2
	while l < lon:
		var p := o + dir * l
		if c.arene.mur(p) < 0.03 or barre(c, o, p, a.equipe): break
		l += 0.2
	l = minf(l, lon)
	for b in c.ennemis(a.equipe):
		if not b.ciblable() or b.hauteur > 1.2: continue
		var q := b.pos - o
		var x := q.dot(dir)
		if x < -b.rayon * 0.5 or x > l + b.rayon * 0.5 or absf(q.dot(dir.orthogonal())) > large + b.rayon: continue
		f.call(b, clampf(x, 0.0, l))
	if c.mode == "floraison":
		var q := c.arbre2(1 - a.equipe) - o
		if q.dot(dir) > 0.0 and q.dot(dir) < l + 1.6 and absf(q.dot(dir.orthogonal())) < large + 1.5: c.frappe_arbre(1 - a.equipe, d, a, sup)
	for k in c.cosses:
		if k.t <= 0.0:
			var q: Vector2 = k.pos - o
			if q.dot(dir) > 0.0 and q.dot(dir) < l + 0.5 and absf(q.dot(dir.orthogonal())) < large + 0.5: c.casse(k, a)
	return l

static func _abeille(c: Combat, a: Acteur, p: Vector2, dir: Vector2, d: float, sup: bool) -> void:
	var t := c._tir(a, "abeille", dir, 8.6, 8.5, 0.27, d)
	t.pos = p
	t.guide = 4.2
	t.est_super = sup

# ------------------------------------------------------------ tirs

static func tir(c: Combat, a: Acteur, dir: Vector2, dist: float) -> void:
	var s := a.s
	var f := c._force(a)
	match s.genre:
		"scie":
			a.file.append([s.delai, func():
				var t := c._tir(a, "scie", dir, s.v, s.portee, s.r, s.degats)
				t.perce = true
				t.effet = {"pose": RESTE.scie, "tic": 0.0}
				t.h = 0.55
				c._eclair(a, dir)])
		"ruade":
			a.delai = 0.26
			a.pousse = a.pousse.limit_length(6.0) + dir * 12.5
			a.file.append([s.delai, func():
				c._cone(a, dir, s.portee, s.ouverture, s.degats, 8.0)
				if c.visuel: c.fx.plus.ruade(a, dir, s.portee)])
		"note":
			a.file.append([s.delai, func():
				var t := c._tir(a, "note", dir, s.v, s.portee, s.r, s.degats)
				t.perce = true
				t.effet = {"grossit": 1.15}
				if c.visuel: c.fx.plus.notes(a.p3(1.0), dir)])
		"essaim":
			for i in int(s.n):
				a.file.append([s.delai + i * float(s.cadence), func():
					_abeille(c, a, a.pos + dir * 0.6, dir.rotated((i - 1) * float(s.ouverture)), s.degats, false)])
		"rivet":
			a.file.append([s.delai, func():
				c._tir(a, "rivet", dir, s.v, s.portee, s.r, s.degats)
				c._eclair(a, dir)])
		"cri":
			a.file.append([s.delai, func():
				var avant: int = a.stats.degats
				c._cone(a, dir, s.portee, s.ouverture, s.degats, 1.5)
				var bu := float(a.stats.degats - avant)
				if bu > 0.0:
					c.soin(a, bu * float(s.boit), a)
					c.son("vesper_boit", a.p3(), -5.0 if a.humain else -12.0)
				if c.visuel: c.fx.plus.cri(a, dir, s.portee, s.ouverture)])
		"langue":
			a.file.append([s.delai, func():
				var pris: Array = [null, 1e9]
				var l := ligne(c, a, a.pos, dir, s.portee, s.r, float(s.degats) * f, func(b: Acteur, x: float):
					if x < pris[1]: pris[0] = b; pris[1] = x)
				var b: Acteur = pris[0]
				if b:
					l = pris[1]
					c.blesse(b, float(s.degats) * f, a)
					if b.vivant and b != c.boss and l > 1.8: b.pousse += -dir * minf(11.0, 4.0 + l) * _lourd(b)
				if c.visuel: c.fx.plus.langue(a, dir, l, b != null)])
		"galet":
			a.file.append([s.delai, func():
				var t := c._tir(a, "galet", dir, s.v, s.portee, s.r, s.degats)
				t.perce = true
				t.h = 0.55
				t.effet = {"roule": s.v, "pousse": 4.0}
				c.son("rocaille_roule", a.p3(), -4.0 if a.humain else -10.0)])
		"eventoeil":
			a.file.append([s.delai, func():
				var but := a.pos + dir * clampf(dist, 3.0, float(s.portee) * 0.92)
				for i in int(s.n):
					var k := float(i) / (int(s.n) - 1) - 0.5
					var t := c._tir(a, "ocelle", dir.rotated(k * float(s.ouverture)), s.v, s.portee, s.r, s.degats)
					t.effet = {"vers": but}
				c._eclair(a, dir)])
		"iai":
			a.file.append([s.delai, func():
				var l := ligne(c, a, a.pos, dir, s.portee, s.r, float(s.degats) * f, func(b: Acteur, x: float):
					var bout := x > float(s.portee) * 0.62
					c.blesse(b, float(s.degats) * f * (1.0 + float(s.pointe) if bout else 1.0), a)
					if bout and c.visuel: c.fx.plus.pointe(b))
				if c.visuel: c.fx.plus.iai(a, dir, l)])
		"remiges":
			a.file.append([s.delai, func():
				for i in int(s.n):
					var k := float(i) / (int(s.n) - 1) - 0.5
					var t := c._tir(a, "remige", dir.rotated(k * float(s.ouverture)), s.v * (1.0 - 0.16 * absf(k)), s.portee, s.r, s.degats)
					t.effet = {"feu": s.brulure}
					if i == int(s.n) / 2: t.effet["seme"] = 2.0
				c._eclair(a, dir)])
		"tentacule":
			var touches: Array = []
			for i in int(s.n):
				a.file.append([s.delai + i * float(s.cadence), func():
					var p := a.plus.get("la", a.pos) as Vector2 + dir * (float(s.portee) * (i + 1.0) / int(s.n) - 0.7)
					_perce(c, a, p, s.r, float(s.degats) * f, touches, i)])
			a.plus["la"] = a.pos
		"croc":
			var k := int(a.plus.get("croc", 0)) % 3
			a.plus["croc"] = (k + 1) % 3
			a.plus["croc_t"] = 1.7
			var rage := 1.25 if a.plus.has("lune") else 1.0
			a.pousse = a.pousse.limit_length(4.0) + dir * (9.0 if k < 2 else 5.0)
			a.file.append([s.delai if k < 2 else 0.17, func():
				if k < 2:
					c._cone(a, dir, s.portee * rage, s.ouverture, s.degats, 2.5)
					if c.visuel: c.fx.plus.croc(a, dir, s.portee * rage, s.ouverture, k)
				else:
					c._cone(a, dir, s.portee * 1.5 * rage, 1.25, float(s.degats) * 1.45, 7.0)
					for b in c.ennemis(a.equipe):
						if b.vivant and b.calme == 0.0 and b.dernier == a and b.pos.distance_to(a.pos) < s.portee * 1.5 * rage + b.rayon:
							b.lent = maxf(b.lent, 1.1)
							b.lent_f = minf(b.lent_f, 0.62) if b.lent > 0.0 else 0.62
					if c.visuel: c.fx.plus.faux(a, dir, s.portee * 1.5 * rage)])

static func _perce(c: Combat, a: Acteur, p: Vector2, r: float, d: float, touches: Array, i: int) -> void:
	if absf(p.x) > c.arene.taille.x / 2 or absf(p.y) > c.arene.taille.y / 2: return
	if c.visuel:
		c.fx.plus.tentacule(p, atan2(p.x - a.pos.x, p.y - a.pos.y))
		if i == 0: c.son("abysse_tentacule", Vector3(p.x, 0, p.y), -3.0 if a.humain else -8.0)
	for b in c.ennemis(a.equipe):
		if touches.has(b) or not b.ciblable() or b.pos.distance_to(p) > r + b.rayon: continue
		touches.append(b)
		c.blesse(b, d, a)
		if b.vivant and b != c.boss:
			b.etourdi = maxf(b.etourdi, 0.32)
			b.pousse += (b.pos - p).normalized() * 3.0 * _lourd(b)
	if c.mode == "floraison" and not touches.has("arbre") and c.arbre2(1 - a.equipe).distance_to(p) < r + 1.5:
		touches.append("arbre")
		c.frappe_arbre(1 - a.equipe, d, a)
	c._casse_zone(p, r, a)

## Avant le déplacement du tir. Vrai : il ne bouge pas ce pas-ci.
static func vole(c: Combat, t: Combat.Tir, dt: float) -> bool:
	if t.effet.is_empty(): return false
	if t.genre == "scie" and not t.retour and t.effet.has("la"):
		t.effet.pose -= dt
		t.effet.tic -= dt
		if t.effet.tic <= 0.0:
			t.effet.tic = 0.3
			t.touches.clear()
			c._touche(t)
		if t.effet.pose <= 0.0:
			t.retour = true
			t.touches.clear()
			t.reste = 99.0
			if t.de: c.son("clapet_revient", Vector3(t.pos.x, 0, t.pos.y), -6.0 if t.de.humain else -14.0)
		return true
	if t.effet.has("grossit"): t.r = lerpf(t.r, float(t.effet.grossit), 1.0 - exp(-1.9 * dt))
	if t.effet.has("roule"): t.v = float(t.effet.roule) * (0.3 + 0.7 * t.reste / t.portee)
	if t.effet.has("vers"):
		var q: Vector2 = t.effet.vers - t.pos
		if q.length() < 0.5 or t.age > 0.12 and q.dot(t.dir) < 0.0: t.effet.erase("vers")
		elif t.age > 0.1: t.dir = t.dir.rotated(clampf(t.dir.angle_to(q), -6.5 * dt, 6.5 * dt))
	if t.effet.has("seme") and t.portee - t.reste > float(t.effet.seme):
		t.effet.seme += 2.2
		var z := c.zone("feu", t.pos, 0.75, 1.4, 150.0 * c._force(t.de), t.de)
		z.est_super = true
		z.tic = 0.3
	return false

## Le tir est au bout ou contre un mur. Vrai : il n'est pas fini pour autant.
static func bout(c: Combat, t: Combat.Tir) -> bool:
	match t.genre:
		"scie":
			if t.retour or t.effet.has("la"): return false
			t.effet["la"] = true
			t.effet.tic = 0.2
			return true
		"rivet":
			if not t.mort: _plante(c, t, null)
		"galet":
			if c.visuel: c.fx.plus.eclats(Vector3(t.pos.x, 0.5, t.pos.y))
	return false

static func _plante(c: Combat, t: Combat.Tir, b: Acteur) -> void:
	var z := c.zone("rivet", t.pos, 1.55, 0.55, float(Donnees.HEROS.bricole.boum) * c._force(t.de), t.de)
	z.tic = 9.0
	z.plus = {"sur": b, "dec": (t.pos - b.pos) * 0.6 if b else Vector2.ZERO}
	c.son("bricole_plante", Vector3(t.pos.x, 0, t.pos.y), -6.0)

## Ce que le tir fait en plus à celui qu'il touche.
static func touche(c: Combat, t: Combat.Tir, b: Acteur) -> void:
	match t.genre:
		"rivet": if b.vivant: _plante(c, t, b)
		"remige": if b.vivant: c.enflamme(b, float(t.effet.feu) * t.de.degats_f * 0.25, t.de)
		"ocelle": pass

## Les alliés que traverse une note repartent d'un bon pas.
static func ami(c: Combat, t: Combat.Tir, b: Acteur) -> void:
	if t.genre != "note" or b == t.de or b.fixe or b.pos.distance_to(t.pos) > b.rayon + t.r + 0.2: return
	t.touches.append(b)
	b.vif = maxf(b.vif, 1.6)
	c.soin(b, 240.0 * t.de.degats_f, t.de)

## Rocaille en toupie renvoie ce qu'on lui tire dessus.
static func renvoie(c: Combat, t: Combat.Tir, a: Acteur) -> bool:
	if a.actes.get("n", "") != "toupie" or t.est_super or t.duree > 0.0: return false
	t.equipe = a.equipe
	t.de = a
	t.dir = (-t.dir).rotated(c.rng.randf_range(-0.22, 0.22))
	t.touches = [a]
	t.reste = t.portee
	t.guide = 0.0
	t.retour = false
	t.arbre = false
	t.effet.erase("vers")
	c.son("impact_mur", a.p3(), -5.0)
	if c.visuel: c.fx.impact(t, null)
	return true

# ------------------------------------------------------------ zones

## À chaque pas, pour celles qui tirent ou suivent quelqu'un.
static func zone_pas(c: Combat, z: Combat.Zone, dt: float) -> void:
	match z.genre:
		"bal":
			if z.de and z.de.vivant: z.pos = z.de.pos
			else: z.age = z.duree
		"rivet":
			var b = z.plus.get("sur")
			if b is Acteur and is_instance_valid(b):
				if b.vivant: z.pos = b.pos + (z.plus.dec as Vector2)
				else: z.plus["sur"] = null
		"aimant", "maelstrom":
			var fort := 24.0 if z.genre == "aimant" else 30.0
			for b in c.ennemis(z.equipe):
				if not b.ciblable() or b == c.boss or b.hauteur > 1.0: continue
				var q := z.pos - b.pos
				var l := q.length()
				if l > z.r + b.rayon or l < 0.35: continue
				# la poussée s'use de 40 par seconde : on la compense, puis on tire
				var v := q / l
				if z.genre == "maelstrom": v = v.rotated(0.75)
				var vise := v * (3.1 if z.genre == "aimant" else 3.9) * _lourd(b)
				b.pousse = b.pousse.move_toward(vise, (40.0 + fort) * dt)
			for g in c.gouttes:
				if g.sol and g.vers == null and g.arbre < 0:
					var q := z.pos - g.pos
					if q.length() < z.r and q.length() > 0.5: g.vit = g.vit.move_toward(q.normalized() * 4.0, 30.0 * dt)
		"ruche_pas": pass

## Ce que fait une zone à ceux qui sont dedans, une fois par battement. Vrai : c'est réglé ici.
static func zone_tic(c: Combat, z: Combat.Zone, b: Acteur) -> bool:
	match z.genre:
		"barrage", "rivet": return true
		"bal":
			if b.equipe == z.equipe:
				b.vif = maxf(b.vif, 0.7)
				b.fort = maxf(b.fort, 0.7)
			elif b != c.boss and b.ciblable():
				if not z.plus.vus.has(b):
					z.plus.vus.append(b)
					b.etourdi = maxf(b.etourdi, 1.15)
					b.file.clear()
					if c.regles: c.regles.secoue(b)
					b.danse = 1.15
					b.anim("emote")
					c.blesse(b, z.degats, z.de, true)
				b.lent = maxf(b.lent, 0.6)
				b.lent_f = 0.6
			return true
		"miel":
			if b.equipe == z.equipe or b.hauteur > 1.0: return true
			b.lent = maxf(b.lent, 0.7)
			b.lent_f = 0.5
			c.blesse(b, z.degats, z.de, true)
			return true
		"aimant":
			if b.equipe != z.equipe and b.hauteur < 1.0: c.blesse(b, z.degats, z.de, true)
			return true
		"maelstrom":
			if b.equipe != z.equipe and b.hauteur < 1.0:
				if c.regles: c.regles.secoue(b)
				c.blesse(b, z.degats, z.de, true)
			return true
	return false

## Une fois par battement, qu'il y ait du monde ou non.
static func zone_bat(c: Combat, z: Combat.Zone) -> void:
	if z.genre != "miel" or z.de == null: return
	z.plus["n"] = int(z.plus.get("n", 0)) + 1
	if int(z.plus.n) % 2: return
	var b: Acteur
	var m := 7.0
	for x in c.ennemis(z.equipe):
		if x.ciblable() and x.pos.distance_to(z.pos) < m and c.visible_pour(x, z.equipe): m = x.pos.distance_to(z.pos); b = x
	if b: _abeille(c, z.de, z.pos, (b.pos - z.pos).normalized().rotated(c.rng.randf_range(-0.6, 0.6)), 260.0, true)

static func zone_fin(c: Combat, z: Combat.Zone) -> void:
	if not (z.genre in FINS) or z.de == null: return
	var p := Vector3(z.pos.x, 0, z.pos.y)
	match z.genre:
		"rivet":
			c._souffle(z.pos, z.r, z.degats, z.de, 5.0)
			c.son("bricole_explose", p, -5.0)
			if c.visuel: c.fx.plus.boum(z.pos, z.r, Color("ffb13a"))
		"aimant":
			c._souffle(z.pos, 2.2, 560.0 * c._force(z.de), z.de, 9.0, true)
			c.son("bricole_explose", p, 0.0, 0.8)
			if c.visuel: c.fx.plus.boum(z.pos, 2.2, Color("8fd0ff"))
		"maelstrom":
			for b in c.ennemis(z.equipe):
				if b.ciblable() and b != c.boss and b.pos.distance_to(z.pos) < 3.0 + b.rayon: b.etourdi = maxf(b.etourdi, 0.6)
			c._souffle(z.pos, 3.0, 580.0 * c._force(z.de), z.de, 17.0, true)
			c.son("abysse_recrache", p)
			if c.visuel: c.fx.plus.recrache(z.pos)

# ------------------------------------------------------------ supers

static func lance(c: Combat, a: Acteur, s: Dictionary, dir: Vector2, dist: float, d: float) -> void:
	match s.super:
		"barrage":
			for z in c.zones:
				if z.genre == "barrage" and z.de == a: z.age = z.duree
			var z := c.zone("barrage", a.pos + dir * maxf(1.5, dist), 2.7, 6.0, 0.0, a)
			z.plus = {"dir": dir, "l": 2.4, "pv": 3600.0 * a.degats_f}
			if c.visuel: c.fx.zone_refait(z)
			c.son("clapet_barrage", Vector3(z.pos.x, 0, z.pos.y), 0.0 if a.humain else -5.0)
			for b in c.ennemis(a.equipe):
				if b.ciblable() and b.pos.distance_to(_au_centre(z, b.pos)) < 1.1 + b.rayon:
					c.blesse(b, d, a, true)
					b.pousse += (dir if (b.pos - z.pos).dot(dir) >= 0.0 else -dir) * 9.0 * _lourd(b)
		"express":
			a.actes = {"n": "express", "t": 0.0, "i": 0, "dir": dir, "mene": true, "resiste": 0.35, "touches": [], "d": d, "pause": 0.08}
		"bal":
			var z := c.zone("bal", a.pos, s.super_portee, 4.2, s.super_degats * a.degats_f, a)
			z.pas = 0.4
			z.plus = {"vus": []}
			c.son("musette_bal", a.p3(), 0.0 if a.humain else -5.0)
		"ruche":
			a.file.append([0.12, func():
				var t := c._tir(a, "ruche", dir, 11.0, dist, 1.4, s.super_degats)
				t.depuis = a.pos
				t.but = a.pos + dir * dist
				t.duree = 0.3 + dist / 11.0
				t.est_super = true])
		"aimant":
			a.file.append([0.14, func():
				var t := c._tir(a, "aimant", dir, 13.0, dist, 1.0, 0.0)
				t.depuis = a.pos
				t.but = a.pos + dir * dist
				t.duree = 0.25 + dist / 13.0
				t.est_super = true])
		"nuee":
			a.actes = {"n": "nuee", "t": 0.0, "dir": dir, "mene": true, "resiste": 0.3, "touches": {}, "d": d}
			c.son("vesper_nuee", a.p3(), 0.0 if a.humain else -5.0)
		"toupie":
			a.actes = {"n": "toupie", "t": 0.0, "resiste": 0.3, "touches": {}, "d": d, "rayon": s.super_portee}
			c.son("rocaille_toupie", a.p3(), 0.0 if a.humain else -5.0)
		"roue":
			a.actes = {"n": "roue", "t": 0.0, "fige": true, "dir": dir, "i": 0, "d": d, "l": s.super_portee, "resiste": 0.6}
			c.son("argus_roue", a.p3(), 0.0 if a.humain else -5.0)
		"coupes":
			a.actes = {"n": "coupes", "t": 0.0, "mene": true, "intouchable": true, "dir": dir, "reste": s.super_portee, "de": a.pos, "touches": [], "d": d}
		"renaissance":
			a.actes = {"n": "renaissance", "t": 0.0, "mene": true, "intouchable": true, "dir": dir, "reste": s.super_portee, "touches": [], "d": d, "feu": 1.0}
		"maelstrom":
			var z := c.zone("maelstrom", a.pos + dir * dist, 4.0, 3.0, s.super_degats * a.degats_f, a)
			z.pas = 0.4
			z.tic = 0.3
			c.son("abysse_maelstrom", Vector3(z.pos.x, 0, z.pos.y), 0.0 if a.humain else -5.0)
		"lune":
			a.plus["lune"] = 6.0
			a.plus["croc"] = 0
			a.lent = 0.0
			a.enracine = 0.0
			if c.visuel: c.fx.anneau(a.p3(0.1), 3.2, Color("ff4a5a"), 0.5)
			for b in c.ennemis(a.equipe):
				if b.ciblable() and b != c.boss and b.pos.distance_to(a.pos) < 3.2 + b.rayon:
					b.pousse += (b.pos - a.pos).normalized() * 11.0 * _lourd(b)
					c.blesse(b, d, a, true)

## Les bombes lobées qui arrivent. Vrai : c'est réglé ici.
static func eclate(c: Combat, t: Combat.Tir) -> bool:
	match t.genre:
		"ruche":
			c._souffle(t.but, t.r, t.degats, t.de, 5.0, true)
			var z := c.zone("miel", t.but, 2.5, 5.6, 95.0 * t.de.degats_f, t.de)
			z.pas = 0.4
			z.tic = 0.2
			c.son("melie_ruche", Vector3(t.but.x, 0, t.but.y), -2.0)
			return true
		"aimant":
			var z := c.zone("aimant", t.but, 4.3, 2.6, 70.0 * t.de.degats_f, t.de)
			z.pas = 0.4
			c.son("bricole_aimant", Vector3(t.but.x, 0, t.but.y), -1.0)
			return true
	return false

static func avance(c: Combat, a: Acteur, x: Dictionary, dt: float) -> void:
	match x.n:
		"express":
			if float(x.pause) > 0.0:
				x.pause -= dt
				a.vit = Vector2.ZERO
				if x.pause <= 0.0:
					# chaque ruée se choisit quelqu'un
					var b: Acteur
					var m := 8.5
					for y in c.ennemis(a.equipe):
						if not y.ciblable() or not c.visible_pour(y, a.equipe): continue
						var n := y.pos.distance_to(a.pos) + (3.5 if x.touches.has(y) else 0.0)
						if n < m and c.vue(a.pos, y.pos, 0.2): m = n; b = y
					if b and b.pos != a.pos: x.dir = (b.pos - a.pos).normalized()
					elif int(x.i) > 0 and a.veut.length() > 0.3: x.dir = a.veut.normalized()
					x["reste"] = clampf(b.pos.distance_to(a.pos) + 1.4, 3.0, 5.2) if b else 4.6
					x["neuf"] = []
					a.regard = atan2(x.dir.x, x.dir.y)
					a.anim("tir")
					c.son("zigzag_ruee", a.p3(), -1.0 if a.humain else -7.0)
				return
			var d := minf(x.reste, 25.0 * dt)
			var av := a.pos
			a.pos = c.glisse(a.pos, x.dir * d, a.rayon * 0.9)
			a.vit = x.dir * 9.0
			x.reste -= d
			for b in c.ennemis(a.equipe):
				if not x.neuf.has(b) and b.pos.distance_to(a.pos) < b.rayon + 0.95 and b.ciblable():
					x.neuf.append(b)
					if not x.touches.has(b): x.touches.append(b)
					c.blesse(b, x.d, a, true)
					if b.vivant and b != c.boss: b.etourdi = maxf(b.etourdi, 0.22)
					b.pousse += (x.dir as Vector2) * 6.0 * _lourd(b)
					if c.visuel: c.fx.plus.choc(b)
			c._casse_zone(a.pos, 0.6, a)
			if c.mode == "floraison" and not x.neuf.has("arbre") and a.pos.distance_to(c.arbre2(1 - a.equipe)) < 2.6:
				x.neuf.append("arbre")
				c.frappe_arbre(1 - a.equipe, x.d, a, true)
			if x.reste <= 0.0 or av.distance_to(a.pos) < d * 0.2:
				x.i += 1
				x.pause = 0.11
				if int(x.i) >= 3: a.actes = {}
		"nuee":
			if a.veut.length() > 0.2: x.dir = (x.dir as Vector2).lerp(a.veut.normalized(), minf(1.0, dt * 6.0)).normalized()
			a.pos = c.survole(a.pos, x.dir * 7.6 * dt, a.rayon)
			a.hauteur = move_toward(a.hauteur, 1.2 if c.arene.mur(a.pos) < 0.5 else 0.0, dt * 7.0)
			a.vit = x.dir * 7.6
			a.regard = atan2(x.dir.x, x.dir.y)
			for b in c.ennemis(a.equipe):
				if b.ciblable() and b.pos.distance_to(a.pos) < b.rayon + 1.35 and x.t - float(x.touches.get(b, -9.0)) > 0.34:
					x.touches[b] = x.t
					var avant: int = a.stats.degats
					c.blesse(b, x.d, a, true)
					c.soin(a, (a.stats.degats - avant) * 0.75, a)
					c.son("vesper_boit", a.p3(), -4.0 if a.humain else -10.0)
			if x.t > 2.6 or x.t > 0.6 and x.has("sort"):
				a.actes = {}
				a.hauteur = 0.0
				a.pos = c.libre(a.pos)
				a.revele = 1.0
				a.anim("super_fin")
				if c.visuel: c.fx.fumee(a.p3(0.6), Color("5a3a6a"))
		"toupie":
			a.lent = 0.1
			a.lent_f = 1.4
			if x.t > 0.3 and not x.has("b"):
				x["b"] = true
				a.anim("super_boucle")
			for b in c.ennemis(a.equipe):
				if b.ciblable() and b.pos.distance_to(a.pos) < b.rayon + float(x.rayon) and x.t - float(x.touches.get(b, -9.0)) > 0.5:
					x.touches[b] = x.t
					c.blesse(b, x.d, a, true)
					b.pousse += (b.pos - a.pos).normalized() * 11.0 * _lourd(b)
			if c.mode == "floraison" and a.pos.distance_to(c.arbre2(1 - a.equipe)) < 2.9 and x.t - float(x.touches.get("arbre", -9.0)) > 0.6:
				x.touches["arbre"] = x.t
				c.frappe_arbre(1 - a.equipe, x.d, a, true)
			c._casse_zone(a.pos, 1.2, a)
			if x.t > 3.2 or x.t > 0.8 and x.has("sort"):
				a.actes = {}
				a.lent = 0.0
				a.anim("super_fin")
		"roue":
			a.vit = Vector2.ZERO
			if x.t > 0.34 and not x.has("vu"):
				x["vu"] = true
				if c.visuel: c.fx.plus.eblouit(a)
				for b in c.ennemis(a.equipe):
					var q := b.pos - a.pos
					if b.ciblable() and b != c.boss and q.length() < 7.5 and absf((x.dir as Vector2).angle_to(q)) < 1.15 and Vector2(sin(b.regard), cos(b.regard)).dot(-q.normalized()) > 0.15 and c.vue(a.pos, b.pos, 0.05):
						b.etourdi = maxf(b.etourdi, 0.95)
						b.file.clear()
						c.son("etourdi", b.p3(), -6.0)
			while int(x.i) < 7 and x.t > 0.5 + 0.075 * int(x.i):
				# les yeux tirent du bord vers le milieu, puis l'autre bord
				var k: float = [-3, 3, -2, 2, -1, 1, 0][int(x.i)] / 3.0
				var u: Vector2 = (x.dir as Vector2).rotated(k * 0.52)
				var o := a.pos + (x.dir as Vector2).orthogonal() * -k * 0.9
				var l := ligne(c, a, o, u, x.l, 0.3, x.d, func(b: Acteur, _x: float): c.blesse(b, x.d, a, true), true)
				if c.visuel: c.fx.plus.rayon(o, u, l, k)
				c.son("argus_rayon", a.p3(), -4.0 if a.humain else -9.0, 0.94 + 0.03 * int(x.i))
				x.i += 1
			if x.t > 1.25: a.actes = {}
		"coupes":
			if x.t < 0.13:
				a.vit = Vector2.ZERO
				return
			if x.reste > 0.0:
				if not x.has("file"):
					x["file"] = true
					a.anim("super_boucle")
				var d := minf(x.reste, 44.0 * dt)
				var av := a.pos
				a.pos = c.glisse(a.pos, x.dir * d, a.rayon * 0.9)
				a.vit = x.dir * 9.0
				x.reste -= d
				for b in c.ennemis(a.equipe):
					if not x.touches.has(b) and b.hauteur < 1.2 and Geometry2D.get_closest_point_to_segment(b.pos, av, a.pos).distance_to(b.pos) < b.rayon + 1.15: x.touches.append(b)
				if c.mode == "floraison" and not x.touches.has("arbre") and Geometry2D.get_closest_point_to_segment(c.arbre2(1 - a.equipe), av, a.pos).distance_to(c.arbre2(1 - a.equipe)) < 2.8: x.touches.append("arbre")
				for o in c.cosses:
					if o.t <= 0.0 and o.pos.distance_to(a.pos) < 1.4: c.casse(o, a)
				if av.distance_to(a.pos) < d * 0.2: x.reste = 0.0
				if x.reste <= 0.0:
					x["fin"] = x.t
					x["mene"] = false
					x["fige"] = true
					x["intouchable"] = false
					x["resiste"] = 0.5
					a.vit = Vector2.ZERO
					a.anim("super_fin")
					c.son("kabuto_coupes", a.p3(), 0.0 if a.humain else -5.0)
					if c.visuel: c.fx.plus.traversee(x.de, a.pos)
				return
			if x.t - float(x.fin) > 0.22 and not x.has("clac"):
				x["clac"] = true
				c.son("kabuto_clac", a.p3(), -3.0 if a.humain else -8.0)
			if x.t - float(x.fin) > 0.5:
				a.actes = {}
				for b in x.touches:
					if b is String: c.frappe_arbre(1 - a.equipe, x.d, a, true)
					elif b is Acteur and is_instance_valid(b) and b.vivant:
						if c.visuel: c.fx.plus.coupes(b)
						c.blesse(b, x.d, a, true)
				if c.visuel and x.touches.size(): c.fx.secoue(0.45)
		"renaissance":
			if x.t < 0.2:
				a.vit = Vector2.ZERO
				return
			if not x.has("vole"):
				x["vole"] = true
				a.anim("super_boucle")
			var d := minf(x.reste, 17.0 * dt)
			a.pos = c.survole(a.pos, x.dir * d, a.rayon)
			a.vit = x.dir * 9.0
			a.hauteur = move_toward(a.hauteur, 1.5 if c.arene.mur(a.pos + x.dir * 0.5) < 0.6 else (0.35 if x.reste > 1.5 else 0.0), dt * 9.0)
			x.reste -= d
			x.feu -= d
			if x.feu <= 0.0:
				x.feu = 1.7
				var z := c.zone("feu", a.pos, 1.2, 2.6, 210.0 * c._force(a), a)
				z.est_super = true
				z.tic = 0.35
			for b in c.ennemis(a.equipe):
				if not x.touches.has(b) and b.ciblable() and b.pos.distance_to(a.pos) < b.rayon + 1.6:
					x.touches.append(b)
					c.blesse(b, x.d, a, true)
					c.enflamme(b, 70.0 * a.degats_f, a)
					b.pousse += ((b.pos - a.pos).normalized() + x.dir) * 6.0 * _lourd(b)
			if c.mode == "floraison" and not x.touches.has("arbre") and a.pos.distance_to(c.arbre2(1 - a.equipe)) < 3.0:
				x.touches.append("arbre")
				c.frappe_arbre(1 - a.equipe, x.d, a, true)
			c._casse_zone(a.pos, 1.3, a)
			if x.reste <= 0.0:
				a.actes = {}
				a.hauteur = 0.0
				a.pos = c.libre(a.pos)
				a.anim("super_fin")
				c.soin(a, a.pv_max * 0.2, a)
				if c.visuel: c.fx.plus.boum(a.pos, 2.0, Color("ff9a2a"))
		"oeuf":
			a.vit = Vector2.ZERO
			if x.t > 2.5:
				a.actes = {}
				a.pv = maxf(a.pv, a.pv_max * 0.6)
				a.munitions = 3.0
				a.invuln = 0.6
				a.anim("apparition")
				c.son("ignis_voix_joie", a.p3(), -4.0)
				if c.visuel: c.fx.plus.renait(a)
				for b in c.ennemis(a.equipe):
					if b.ciblable() and b.pos.distance_to(a.pos) < 2.6 + b.rayon: c.enflamme(b, 60.0 * a.degats_f, a)
				c._souffle(a.pos, 2.6, 420.0 * c._force(a), a, 10.0, true)

# ------------------------------------------------------------ passifs

## Ce qui passe avec le temps, actes ou pas.
static func passe(c: Combat, a: Acteur, dt: float) -> void:
	if a.id == "abysse":
		a.lent = minf(a.lent, 0.5)
		a.enracine = minf(a.enracine, 0.5)
	if a.plus.is_empty(): return
	if a.plus.has("croc_t"):
		a.plus.croc_t -= dt
		if a.plus.croc_t <= 0.0:
			a.plus.erase("croc_t")
			a.plus.erase("croc")
	if a.plus.has("lune"):
		a.plus.lune -= dt
		if a.plus.lune <= 0.0:
			a.plus.erase("lune")
			if c.visuel: c.fx.fumee(a.p3(0.8), Color("7a3a8a"))
	if a.plus.has("copie") and a.actes.is_empty() and a.file.is_empty(): a.plus.erase("copie")

## Ignis tombe : une fois par vie, il reste un œuf. Vrai : ce n'est pas un KO.
static func sursaut(c: Combat, a: Acteur, de: Acteur) -> bool:
	if a.id != "ignis" or a.plus.has("oeuf") or a.actes.get("n", "") == "oeuf": return false
	a.plus["oeuf"] = true
	a.pv = a.pv_max * 0.34
	a.file.clear()
	a.brule = {}
	a.etourdi = 0.0
	a.enracine = 0.0
	a.lent = 0.0
	a.hauteur = 0.0
	a.pousse = Vector2.ZERO
	a.vit = Vector2.ZERO
	if c.regles: c.regles.secoue(a)
	a.pos = c.libre(a.pos)
	a.actes = {"n": "oeuf", "t": 0.0, "fige": true, "mene": true}
	if a.gouttes > 0:
		c.lache(a.pos, a.gouttes, Vector2.ZERO, 0.8, 5.0, a)
		a.gouttes = 0
	if de: a.dernier = de
	if c.visuel:
		c.fx.fumee(a.p3(0.8), Color("ff7a2a"))
		c.son("ignis_oeuf", a.p3(), 0.0 if a.humain else -4.0)
		if a.humain: Sauve.vibre(45)
	c.evenement.emit("oeuf", {"qui": a})
	return true
