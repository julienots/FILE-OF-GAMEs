extends Node
## La géante en ville : elle mord, elle piétine, elle grandit. Tout ce qui se mange rapporte, tout ce qui tire fait mal.
signal repue
signal terrassee
const PRIX := {"gens": 1.0, "voitures": 3.0, "arbres": 2.0, "maisons": 8.0, "immeubles": 25.0}
var icone := "machoire"; var mot := "Engloutir"
var jeu: Node3D
var j: CharacterBody3D
var ville: Node3D
var hud: CanvasLayer
var de := 1.2                         # hauteur au début et à la fin de l’étape, en mètres
var a := 4.0
var besoin := 100.0
var pts := 0.0
var vie := 1.0
var bilan := {"gens": 0, "voitures": 0, "arbres": 0, "maisons": 0, "immeubles": 0}
var but = null
var large := 1.0                     # portée de la gueule et des serres
var vise := Callable()                # l’étape impose sa cible
var _force := 1.0
var _mord := 0.0; var _calme := 9.0; var _t := 0.0; var _pied := 0.0; var _taille := 1.2; var _fini := false; var _cri := 0.0; var _aile := 0.0

func _ready() -> void:
	_taille = de; j.taille(de / .45 / j.corps.ech); ville.touche.connect(_touchee); ville.explose.connect(_explose); ville.tombe.connect(_tombe); ville.avale.connect(_avale); ville.tir.connect(_tir); j.foule_sol.connect(_foule); j.corps.battement.connect(_bat); hud.geante = true; hud.vie = 1.0
func _exit_tree() -> void:
	hud.geante = false
	for x in [[j.foule_sol, _foule], [j.corps.battement, _bat]]: if x[0].is_connected(x[1]): x[0].disconnect(x[1])
func force() -> float: return _taille * _force
func devant(k := .5) -> Vector3: return j.global_position + Basis(Vector3.UP, j.cap) * Vector3(0, 0, -k * _taille) + Vector3.UP * (.0 if j.is_on_floor() else -.1 * _taille)
func _bouche() -> Vector3: return j.gorge()
func presse(n: String) -> void:
	match n:
		"action": _croque()
		"gratte":
			if j.geste == "" and j.is_on_floor(): j.fait("gratte", 1.05); _racle()
		"cri": _rugit()
func _racle() -> void:
	await jeu.pause(.35)
	for i in 2: if is_inside_tree(): _gagne(ville.ecrase(devant(-.1), _taille * 1.15 * large, force() * 1.3)); jeu.fx.terre(devant(-.2), j.global_basis.z, _taille); jeu.vue.secoue(.35); await jeu.pause(.4)
func _rugit() -> void:
	if _cri > 0.0: return
	_cri = 2.2; j.corps.crie(1.2); Son.joue("rugit_geant" if _taille > 3.0 else "rugit", j.global_position, 3.0); jeu.vue.secoue(.8); ville.cri(j.global_position, _taille * 6.0 + 12.0); create_tween().tween_property(j, "machoire", .45, .15); await jeu.pause(.8); if is_inside_tree() and _mord <= 0.0: create_tween().tween_property(j, "machoire", 0.0, .3)
func _croque() -> void:
	if _mord > 0.0: return
	_mord = .62; Son.joue("machoire_ouvre", j.global_position, -8.0, .9); var w := create_tween(); w.tween_property(j, "machoire", 1.0, .13).set_ease(Tween.EASE_OUT); w.tween_interval(.20); w.tween_property(j, "machoire", 0.0, .14).set_ease(Tween.EASE_IN)
	await jeu.pause(.14); if not is_inside_tree(): return
	var p := devant(.55); var r := (_taille * .72 + .5) * large; var d: Dictionary = ville.mange(p, r, force(), _bouche); ville.frappe(p + Vector3.UP * _taille * .4, r * 1.2); var g := _gagne(d)
	if g > 0.0: Son.joue("engloutit", j.global_position, clampf(-6.0 + g, -6.0, 3.0), clampf(1.15 - _taille * .008, .6, 1.2)); vie = minf(1.0, vie + g / besoin * .8)
	await jeu.pause(.32); if is_inside_tree(): Son.joue("machoire_claque", j.global_position, 1.0, clampf(1.1 - _taille * .01, .55, 1.1)); jeu.vue.secoue(.25)
	if g > 0.0 and Etat.reglages["vibre"]: Input.vibrate_handheld(30)
func _gagne(d: Dictionary) -> float:
	var g := 0.0; for k in PRIX: var n: int = int(d.get(k, 0)); g += PRIX[k] * n; bilan[k] += n; Etat.partie["ville"][k] = int(Etat.partie["ville"].get(k, 0)) + n
	pts += g; return g
func _foule(p: Vector3) -> void: _gagne(ville.ecrase(p, _taille * .30, force() * .9))
func _bat() -> void: if j.en_vol or _taille > 3.0 and not j.is_on_floor(): ville.souffle(j.global_position, Vector3.DOWN, _taille * 1.6, force() * .5)
func _touchee(f: float) -> void:
	_calme = 0.0; vie -= f * 1.25; hud.touche_coup(.35 + f * 3.0); jeu.vue.secoue(clampf(.2 + f * 4.0, 0, 1)); jeu.fx.plumes(j.global_position + Vector3.UP * _taille * .5, Color(.12, .09, .09), _taille * .8); if Etat.reglages["vibre"]: Input.vibrate_handheld(40)
	if vie <= 0.0 and not _fini: vie = .001; terrassee.emit()
func _explose(p: Vector3, r: float) -> void: Son.joue("explosion", p, 2.0, clampf(1.3 - r * .02, .7, 1.2)); jeu.vue.secoue(clampf(r * 2.0 / maxf(4.0, p.distance_to(j.global_position)), 0, .9))
func _tombe(p: Vector3, h: float) -> void: Son.joue("immeuble_tombe" if h > 12.0 else "mur_craque", p, clampf(-2.0 + h * .2, -2, 5)); jeu.vue.secoue(clampf(h * .8 / maxf(6.0, p.distance_to(j.global_position)), 0, .9)); if h > 7.0: Son.joue("gravats", p, 0.0)
var _voix := 0.0
func _avale(genre: String, p: Vector3) -> void:
	if _voix > 0.0: return
	_voix = .12
	match genre:
		"gens": Son.joue(["cri_homme", "cri_femme"].pick_random(), p, -4.0, randf_range(.9, 1.15))
		"voitures": Son.joue("voiture_froisse", p, 0.0); if randf() < .4: Son.joue("klaxon", p, -4.0)
		"arbres", "objets": Son.joue("secoue", p, 0.0, .6)
		_: Son.joue("mur_craque", p, 2.0)
func _tir(d: Vector3, _v: Vector3, genre: String) -> void: Son.joue({"balle": "coup_feu", "rafale": "mitrailleuse", "obus": "char_tir", "missile": "missile_part"}.get(genre, "coup_feu"), d, -4.0)
## La proie montrée au joueur : la meilleure bouchée pour le chemin, pas la plus proche. Une géante ne court pas après les réverbères.
func _proie(f: float):
	if vise.is_valid(): var c = vise.call(); if c != null: return c
	var m = null; var s := 1e9; var o := j.global_position
	for g: String in PRIX:
		if _taille > 3.5 and g in ["gens", "arbres"]: continue
		var q = ville.proche(o, f, g)
		if q == null: continue
		var x: float = o.distance_to(q) / pow(PRIX[g], .55) * (1.6 if g == "arbres" else 1.0) * (.7 if but != null and q.distance_to(but) < 1.0 else 1.0)
		if x < s: s = x; m = q
	return m if m != null or _taille <= 3.5 else ville.proche(o, f)
func _process(dt: float) -> void:
	_mord -= dt; _cri -= dt; _voix -= dt; _calme += dt; _t -= dt; var k := clampf(pts / besoin, 0, 1); var v := lerpf(de, a, k); if absf(v - _taille) > .001: _taille = move_toward(_taille, v, maxf(.05, absf(v - _taille)) * 2.0 * dt); j.taille(_taille / .45 / (j.corps.ech))
	ville.taille = _taille; if _calme > 3.0: vie = minf(1.0, vie + dt * .10)
	hud.taille = _taille; hud.croit = k; hud.vie = vie
	if _t < 0.0:
		_t = .4; but = _proie(force()); if but == null: _force = minf(_force * 1.25, 3.0); but = _proie(force() * 2.0)
		else: _force = move_toward(_force, 1.0, .02)
		hud.but = but if but != null and Vector2(but.x - j.global_position.x, but.z - j.global_position.z).length() > _taille * 1.6 else null
	if k >= 1.0 and not _fini: _fini = true; repue.emit()
