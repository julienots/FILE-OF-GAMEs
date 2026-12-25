extends Node
## Un hôte et des invités dans la même machine, réseau abîmé exprès. duo mode invites delai_ms gigue_ms pertes% parties [ecart|coupure|depart|perdu|hote|flou|-]
var files := {} ## destinataire -> [[quand, de, octets]]
var t := 0.0
var delai := 0.05
var gigue := 0.02
var pertes := 0.0
var g := RandomNumberGenerator.new()
var octets := 0
var coupe := -1

func poste(de: int, a: int, b: PackedByteArray, fiable: bool, tous: Array) -> void:
	for x: int in (tous if a < 0 else [a]):
		if x == de or not files.has(x): continue
		octets += b.size()
		if (de == coupe or x == coupe) and not fiable: continue
		if (de == coupe or x == coupe) and fiable: files[x].append([t + 2.0, de, b]); continue
		if g.randf() < pertes and not fiable: continue
		files[x].append([t + delai + g.randf() * gigue + (delai if fiable and g.randf() < pertes else 0.0), de, b])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Sauve.jetable = true
	var mode := a[0]
	var ni := int(a[1])
	delai = float(a[2]) / 1000.0
	gigue = float(a[3]) / 1000.0
	pertes = float(a[4]) / 100.0
	var cas := a[6] if a.size() > 6 else "-"
	var faux := 0
	for k in int(a[5]): faux += _joue(mode, ni, k, cas)
	print("DUO %s %s : %d ratés" % [mode, cas, faux])
	get_tree().quit()

func _joue(mode: String, ni: int, k: int, cas: String) -> int:
	g.seed = k + 5
	seed(k + 77)
	t = 0.0
	octets = 0
	coupe = -1
	files.clear()
	var ids := Donnees.ORDRE.duplicate()
	ids.shuffle()
	if OS.has_environment("IDS"): # héros imposés, décalés d'une partie à l'autre
		var im := Array(OS.get_environment("IDS").split(","))
		for i in im.size(): ids.push_front(im[(i + k * 5) % im.size()])
	var ar: String = "chene" if mode == "nuit" else Donnees.ROTATION[k % Donnees.ROTATION.size()]
	var rangs: Array = [0, 3, 1, 4, 2, 5].slice(0, ni + 1) if mode not in ["nuit"] else [0, 1, 2].slice(0, ni + 1)
	var f: Array = []
	for i in 6: f.append({"id": ids[i], "nom": "J%d" % i, "niveau": 5, "adresse": 0.6, "vrai": rangs.has(i)})
	var cs: Array[Combat] = []
	var liens: Array[Lien] = []
	var iaj: Array[IA] = []
	for r: int in rangs:
		var l := f.duplicate(true)
		l[r]["humain"] = true
		var eq: Array = [l.slice(0, 3), l.slice(3)] if mode != "brume" else l.map(func(x): return [x])
		if mode == "nuit": eq = [l.slice(0, 3)]
		var c := Combat.new()
		add_child(c)
		c.set_process(false)
		c.prepare({"mode": mode, "arene": ar, "equipes": eq, "visuel": false, "graine": 991 + k, "difficulte": 0.5, "duree": Donnees.MODES[mode].get("duree", 180.0), "vagues": 4 if mode == "nuit" else 0})
		var li := Lien.new()
		files[r] = []
		li.brancher(c, r == 0, r, func(d: int, b: PackedByteArray, fi: bool): poste(r, d if r == 0 else 0, b, fi, rangs))
		li.retard = func(_i): return delai * 2.0
		cs.append(c)
		liens.append(li)
		iaj.append(IA.new(c.joueur, 0, 0.6))
	var ecarts := 0.0
	var ne := 0
	var pire := 0.0
	var saut := 0.0
	var vus: Array = []
	vus.resize(cs.size())
	var bloque := 0
	var dt := 1.0 / 60.0
	var tour := 0
	while t < 260.0:
		tour += 1
		t += dt
		if cas == "coupure": coupe = rangs[1] if fmod(t, 14.0) > 12.0 else -1
		if cas in ["depart", "perdu"] and t > 15.0: coupe = rangs[1] if t < 27.0 else -1
		for q in cs.size():
			var li := liens[q]
			var c := cs[q]
			if cas == "hote" and q == 0 and t > 20.0: continue
			if cas == "depart" and q == 1 and t > 15.0 and t < 27.0: continue # téléphone en veille
			var r: int = rangs[q]
			var l: Array = files[r]
			l.sort_custom(func(x, y): return x[0] < y[0])
			while l.size() and l[0][0] <= t:
				var m: Array = l.pop_front()
				li.recoit(m[1], m[2])
			if c.lien == null:
				c.avancer(dt)
				continue
			var av := li.pas
			li.trace = _trace if OS.has_environment("TRACE") else Callable()
			li.avance(dt)
			if cas == "ecart" and q == 1 and tour % 500 == 0 and c.phase == "jeu":
				for x in c.acteurs: x.pos += Vector2(0.4, 0.2); x.pv -= 100
			if cas == "flou" and q > 0 and av != li.pas: # un téléphone dont les sinus diffèrent au dernier chiffre
				for x in c.acteurs: x.pos += Vector2(g.randf() - 0.5, g.randf() - 0.5) * 2e-6
			if c.phase == "jeu" and av == li.pas: bloque += int(q > 0 and t > 2.0)
			if li.pas != av and c.phase == "jeu" and tour % 2 == 0:
				var gar := c.joueur.veut
				if c.joueur.vivant and c.joueur.etourdi <= 0.0: iaj[q].pense(1.0 / 30.0)
				li.veut = c.joueur.veut
				c.joueur.veut = gar
			var im := c.joueur.pos + c.joueur.decal
			if vus[q] != null and c.phase == "jeu" and q > 0:
				var d: float = im.distance_to(vus[q])
				if d < 1.6 and c.joueur.actes.is_empty() and c.joueur.vivant: pire = maxf(pire, d)
				if d > 0.35 and d < 3.0 and c.joueur.actes.is_empty() and c.joueur.passage <= 0.0 and c.joueur.invuln <= 0.0: saut += 1
				ecarts += im.distance_to(c.joueur.pos)
				ne += 1
			vus[q] = im
		if cs.all(func(c): return c.phase == "fin") or (cas == "hote" and cs.slice(1).all(func(c): return c.phase == "fin")): break
	var res := cs.map(func(c): return c.resultat())
	var faux := 0
	var ref := JSON.stringify([cs[0].gagnant, cs[0].score, cs[0].temps, cs[0].acteurs.map(func(a): return a.stats)])
	for q in range(1, cs.size()):
		var s := JSON.stringify([cs[q].gagnant, cs[q].score, cs[q].temps, cs[q].acteurs.map(func(a): return a.stats)])
		if cas == "hote":
			if cs[q].phase != "fin": faux += 1; print("  jamais fini")
		elif cas == "perdu" and q == 1: faux += int(cs[q].phase != "fin" or cs[q].lien != null)
		elif cas in ["ecart", "flou"] and cs[q].gagnant == cs[0].gagnant and cs[q].score == cs[0].score: pass
		elif s != ref:
			faux += 1
			print("  écart ", rangs[q], "\n   ", ref.left(300), "\n   ", s.left(300))
	print("  %s %s durée %.0f gagnant %d score %s | recollés %s | attente %d/%d | devance %.2f m, plus grand déplacement %.2f, sauts %d | %.1f ko/s" % [mode, ar, cs[0].ecoule, cs[0].gagnant, cs[0].score, liens.slice(1).map(func(l): return l.recolle), bloque, tour, ecarts / maxi(1, ne), pire, saut, octets / 1024.0 / t])
	print("   vrais : ", cs.map(func(c): return c.acteurs.map(func(a): return int(a.vrai))))
	for c in cs: c.free()
	return faux

var _tr := {}
var _montre := 0
## Compare chaque pas de l'invité à celui de l'hôte, champ par champ.
func _trace(li: Lien) -> void:
	var c := li.c
	var d := {"rng": c.rng.state}
	for n: String in Etat.COMBAT: d[n] = str(c.get(n))
	for a in c.acteurs:
		for n: String in Etat.ACTEUR: d["%d.%s.%s" % [a.num, a.id, n]] = _texte(a.get(n))
	for q in c.tirs.size():
		for n: String in Etat.TIR: d["tir%d.%s" % [q, n]] = _texte(c.tirs[q].get(n))
	for q in c.gouttes.size():
		for n: String in Etat.GOUTTE: d["goutte%d.%s" % [q, n]] = _texte(c.gouttes[q].get(n))
	if li.hote: _tr[li.pas] = d
	elif _tr.has(li.pas) and _montre < 4:
		var l: Array = []
		for k in _tr[li.pas]:
			if str(_tr[li.pas][k]) != str(d.get(k)): l.append("%s %s / %s" % [k, _tr[li.pas][k], d.get(k)])
		if l.size():
			_montre += 1
			print("PAS ", li.pas, " invité ", li.moi, " ", l.slice(0, 14))
func _texte(x) -> String:
	if x is Acteur: return "A%d" % x.num
	if x is Array: return str(x.map(_texte))
	if x is Dictionary:
		var s := ""
		for k in x: s += _texte(k) + ":" + _texte(x[k]) + ","
		return s
	if x is float: return "%.12f" % x
	if x is Vector2: return "%.9f,%.9f" % [x.x, x.y]
	return str(x)
