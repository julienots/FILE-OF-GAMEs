class_name Film extends Node
## Scènes jouées par le moteur : intro, entrées des grands, révélations, dernier tonnerre. Un appui les passe.
var j: Jeu; var actif := false; var _saut := false; var _a := Vector3.ZERO; var _b := Vector3.ZERO; var _a0 := Vector3.ZERO; var _b0 := Vector3.ZERO; var _tp := 1.0; var _dp := 1.0; var _fov := 50.0; var _f0 := 50.0; var _tenue := 0.0; var insaut := false; var _suit: Node3D = null; var _dec := Vector3.ZERO; var _impn := 0
func preparer(x: Jeu) -> void: j = x
func passer() -> void: if actif and not insaut and _tenue > 0.6: _saut = true
func impact(_n: int) -> void: _impn += 1
func att(t: float) -> void: # secondes réelles, interrompues si le joueur passe
	while t > 0.0 and not _saut and is_inside_tree(): await get_tree().process_frame; t -= get_process_delta_time() / maxf(Engine.time_scale, 0.05)
func dire(id: String, plus := 0.25) -> void:
	if _saut: return
	var d := Son.voix(id); j.hud.sous_titre(id, d); await att(d + plus); if _saut: Son.taire(); j.hud.sous_titre("", 0.0)
func _nets(x: float) -> void: for e in j.ennemis: if is_instance_valid(e): e.mod.param("efface", x)
func debut(cine := true) -> void:
	_nets(0.0)
	actif = true; _saut = false; insaut = false; _tenue = 0.0; j._file.clear(); j.cam.film = true; j.cam.cible = null; j.hud.bandes(true); if cine: j.thor.etat = Thor.CINE; j.thor.act = {}; j.thor.corps.fige = false; j.thor.velocity = Vector3.ZERO; j.thor.tenu.clear(); j.thor.stick = Vector2.ZERO; j.thor.sprint = false
	_a = j.cam.global_position; _b = _a - j.cam.global_basis.z * 10.0; _a0 = _a; _b0 = _b; _f0 = j.cam.fov; _fov = _f0; _tp = 1.0; _suit = null
func fin() -> void:
	_nets(1.0)
	actif = false; j.cam.film = false; j.hud.bandes(false); j.ralenti(1.0, 0.0); Engine.time_scale = 1.0; j._ral = 0.0; if j.thor.etat == Thor.CINE: j.thor.act = {}; j.thor.au_sol = absf(j.thor.global_position.y - j.monde.hp(j.thor.global_position)) < 0.6; j.thor._repos(); j.thor.inv = 1.0
	j.cam.lac = j.thor.lac; j.cam.tan_ = -0.12; j.cam.placer(); j._zone = ""; j._combat = 0.0
func plan(a: Vector3, b: Vector3, d := 0.0, f := 50.0) -> void: # va de l'image courante à celle-ci
	_a0 = j.cam.global_position; _b0 = _a0 - j.cam.global_basis.z * maxf(a.distance_to(b), 2.0); _f0 = j.cam.fov; _a = _hors_sol(a); _b = b; _fov = f; _dp = maxf(d, 0.001); _tp = 0.0 if d > 0.0 else 1.0; _suit = null; if d <= 0.0: _a0 = _a; _b0 = _b; _f0 = f; _placer(1.0)
func _hors_sol(p: Vector3) -> Vector3: p.y = maxf(p.y, j.monde.hp(p) + 0.35); return p
func _placer(k: float) -> void:
	var s := k * k * (3.0 - 2.0 * k); var c := j.cam; c.global_position = _a0.lerp(_a, s); var b := _b0.lerp(_b, s); if c.global_position.distance_to(b) > 0.05: c.look_at(b, Vector3.UP)
	c.fov = lerpf(_f0, _fov, s)
func _process(dt: float) -> void:
	if not actif: return
	_tenue += dt; var r := dt / maxf(Engine.time_scale, 0.05); if _tp < 1.0: _tp = minf(1.0, _tp + r / _dp)
	_placer(_tp)
func T() -> Thor: return j.thor
func dev(l: float, h := 1.6, a := 0.0) -> Vector3: var d := T().av().rotated(Vector3.UP, a); return T().global_position + d * l + Vector3.UP * h
# --- réveil ---
func intro() -> void:
	var t := T(); debut(); j.hud.noir(1.0, 0.0); t.corps.jouer("reveil", 0.0, 1.0, true); t.corps.ap.advance(0.03); t.corps.fige = true; t.act = {"fige": false}; Son.ambiance("amb_pluie"); Son.silence(0.0); var p := t.global_position; j.monde.orage = 0.0
	plan(p + Vector3(-2.6, 0.5, 1.6), p + Vector3(0.2, 0.35, 0.0), 0.0, 38.0); await att(1.6); j.hud.texte_noir("Le Ragnarök a eu lieu."); await att(2.8); j.hud.texte_noir("Les dieux ont perdu."); await att(2.8); j.hud.texte_noir("")
	j.hud.noir(0.0, 3.0); plan(p + Vector3(-1.9, 0.75, 2.0), p + Vector3(0.1, 0.5, 0.0), 6.0, 40.0); await att(2.2); _loin(1.0); await att(1.6); await dire("v01"); plan(p + Vector3(3.6, 2.6, 9.5), p + Vector3(0.0, 3.0, -12.0), 6.0, 58.0); await att(1.5); _loin(1.4); await att(2.5)
	t.corps.fige = false; plan(p + Vector3(1.4, 0.8, -2.6), p + Vector3(0.0, 0.9, 0.0), 3.6, 42.0); Son.jouer("effort", p, 0.0, 0.8); await att(2.6); Son.jouer("souffle_heros", p, 2.0); await att(1.0); await dire("v02"); await dire("v03")
	var m := t.mj.global_position; plan(m + Vector3(-1.5, 0.7, -1.7), m + Vector3(0.1, 0.2, 0.5), 2.2, 40.0); await att(0.6); _loin(1.1); Fx.i.eclair(m + Vector3(0, 60, 0), m, t.couleur(), 0.5, 0.35, 4); await att(1.8); j.monde.orage = 1.0; Etat.s.etape = "marteau"; t.corps.jouer("idle", 0.2); fin(); t.lac = PI; j.cam.lac = PI; j.cam.placer(); j._marquer(); Etat.sauver(); Son.musique("mus_asgard"); j.hud.conseil("marteau", "Appuie sur le marteau. Il se souvient de toi.")
func _loin(f: float) -> void: var c := j.cam.global_position; var a := randf_range(-0.6, 0.6); var d := (-j.cam.global_basis.z).rotated(Vector3.UP, a); d.y = 0.0; j.monde.eclair_loin(c + d.normalized() * randf_range(300, 620), f)
func eveil() -> void: # le marteau est revenu : le ciel se déchire, quelque chose regarde
	var t := T(); debut(); t.corps.jouer("attrape", 0.05, 1.0, true); var p := t.global_position; plan(dev(3.4, 0.9, 0.5), p + Vector3.UP * 1.5, 0.0, 46.0); j.ralenti(0.35, 1.1); await att(0.8); t.corps.jouer("sort_ciel", 0.2, 0.8, true); plan(dev(5.0, 0.6, 0.35), p + Vector3.UP * 2.4, 1.2, 56.0); await att(1.0)
	for k in 3: Fx.i.foudroie(t.mj.global_position if k == 0 else t.sol_sous(p + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))), t.couleur(), 1.3, k > 0); await att(0.22)
	j.monde.tempete = 1.6; await dire("v04"); t.corps.jouer("idle_combat", 0.3); var d := Vector3(0.45, 0, -1).normalized(); plan(p - d * 5.5 + Vector3(1.0, 2.6, 0.0), p + d * 60.0 + Vector3.UP * 9.0, 2.2, 52.0); await att(2.6)
	var q := p + d * 1500.0; q.y = 20.0; j.monde.eclairer(d + Vector3.UP * 0.35, Vector3(0.85, 0.92, 1.0), 3.0); j.regard.silhouette(q, 52.0, 0.5); Son.jouer("tonnerre_proche", null, 3.0); Son.jouer("regard_present", null, 3.0); Etat.vib(500, 1.0); await att(1.9); await dire("v05"); await dire("v06"); fin(); j.suite("braises"); j.hud.titre_chapitre(1); j.hud.conseil("combat", "Attaque légère, attaque lourde. Leur ordre change la fin du combo.")
# --- rencontres ---
const ENTREE := {"heimdall": ["h01", "h02"], "mere": ["m01"], "hrungnir": ["g01"], "serpent": ["e03"], "nidhogg": [], "imitateur": ["r06"], "regard": ["r08"]}
func boss_entre(b: Boss) -> void:
	debut(); var t := T(); var h := b.hauteur; Son.musique(""); t.corps.jouer("idle_combat", 0.2); if t.global_position.y > j.monde.hp(t.global_position) + 1.0: t.global_position.y = j.monde.hp(t.global_position)
	var d := (t.global_position - b.global_position); d.y = 0.0; var ec := d.length(); d = d.normalized() if ec > 0.1 else Vector3.BACK
	var mini := b.rayon + 9.0 # jamais dans le corps d'un grand : on recule jusqu'à le voir en entier
	if ec < mini and b.genre != "serpent":
		var q := b.global_position + d * mini; q.y = j.monde.hp(q); t.global_position = q; t.velocity = Vector3.ZERO; t.cape.replacer()
	var maxi_ := b.hauteur * 1.5 + 11.0
	if ec > maxi_ and not b.genre in ["serpent", "hrungnir"]:
		var q := b.global_position + d * maxi_; q.y = j.monde.hp(q)
		if q.y > -900.0 and q.y > j.monde.eau: t.global_position = q; t.velocity = Vector3.ZERO; t.cape.replacer()
	if b.genre == "serpent": # sur la grève, au bord de l'eau
		d = Vector3.BACK; var q := b.global_position + d * 34.0; q.y = j.monde.hp(q); t.global_position = q; t.velocity = Vector3.ZERO; t.cape.replacer()
	b.lac = atan2(d.x, d.z); t.lac = atan2(-d.x, -d.z); var l := h * 1.15 + 5.0; if b.genre == "serpent": l = 58.0
	if b.genre == "hrungnir": b.global_position.y -= 26.0; plan(b.arene + d * 52.0 + Vector3.UP * 4.0, b.arene + Vector3.UP * 6.0, 0.0, 56.0); Fx.i.secouer(0.8); Son.jouer("hrungnir_pas", null, 4.0); await att(0.9)
	b._jouer("apparait", 0.0, 1.0, true); Son.jouer(b.D.cri, null, 2.0, 0.9); b.mod.basis = Basis(Vector3.UP, b.lac).scaled(Vector3.ONE * b.ech_)
	if b.genre == "hrungnir": var w := create_tween(); w.tween_property(b, "global_position:y", j.monde.hp(b.global_position), 3.2).set_trans(Tween.TRANS_SINE); for k in 6: Fx.i.gerbe("neige", b.global_position + Vector3(randf_range(-9, 9), 26, randf_range(-9, 9)), Vector3.UP, 5.0)
	if b.genre == "serpent": Fx.i.gerbe("eau", Vector3(b.global_position.x, j.monde.eau, b.global_position.z), Vector3.UP, 7.0); b._prof = 44.0; var w := create_tween(); w.tween_property(b, "_prof", 0.0, 1.8)
	if b.genre == "serpent": # vu d'en bas, derrière Thor : la tête passe au-dessus des nuages bas
		var o := t.global_position; var te := b.global_position + Vector3.UP * (Boss.FOND + 17.0); plan(o + d * 5.2 + d.cross(Vector3.UP) * 2.6 + Vector3.UP * 0.7, b.global_position + Vector3.UP * (Boss.FOND + 9.0), 0.0, 62.0); plan(o + d * 3.6 + d.cross(Vector3.UP) * 1.6 + Vector3.UP * 1.0, te, 4.2, 56.0)
	else:
		plan(b.global_position + d * l + d.cross(Vector3.UP) * h * 0.45 + Vector3.UP * h * 0.16, b.global_position + Vector3.UP * h * 0.55, 0.0, 52.0); plan(b.global_position + d * l * 0.86 - d.cross(Vector3.UP) * h * 0.35 + Vector3.UP * h * 0.30, b.global_position + Vector3.UP * h * 0.68, 4.6, 46.0)
	await att(1.1); j.hud.titre_boss(b.D.nom); Fx.i.secouer(0.6); await att(1.5)
	for id in ENTREE.get(b.genre, []): await dire(id)
	if b.genre == "imitateur": await dire("t09")
	await att(0.6); if b.genre == "hrungnir": b.global_position.y = j.monde.hp(b.global_position)
	fin(); if b.genre == "serpent": b._prof = 0.0
	b.commencer(); j.hud.boss(b); j._combat = 20.0; if b.D.get("grand", true): j.cam.tan_ = 0.24 if b.genre == "serpent" else 0.02
	if b.genre == "imitateur": j.hud.conseil("parade", "Pare au dernier instant : il ne sait pas faire ça.")
func boss_tombe(g: String) -> void:
	await get_tree().create_timer(2.6, true, false, true).timeout; if not is_inside_tree() or j.thor == null or j.thor.etat == Thor.MORT: return
	var t := T(); if j.thor.saisi: j.thor.saisi = null
	debut(); if t.global_position.y > j.monde.hp(t.global_position): t.global_position.y = maxf(j.monde.hp(t.global_position), j.monde.eau - 1.25)
	t.corps.jouer("idle", 0.3); Son.musique(""); plan(dev(4.2, 1.5, 0.7), t.global_position + Vector3.UP * 1.5, 0.0, 44.0); plan(dev(3.4, 1.7, 0.4), t.global_position + Vector3.UP * 1.6, 7.0, 42.0)
	match g:
		"heimdall": await dire("h04"); j.donner_armure("veilleur"); await _forme(2, "v09"); await dire("v10"); await dire("v11"); fin(); j.debloquer(2); j.suite("coeurs"); j.hud.titre_chapitre(2)
		"mere": await dire("v13"); t.corps.jouer("genoux", 0.3); await att(1.4); await dire("r01"); await dire("t04"); await dire("v14"); fin(); j.donner_armure("pendus"); j.suite("cornes"); j.hud.titre_chapitre(3)
		"hrungnir": await dire("t05"); fin(); j.donner_armure("geant"); j.suite("tombe_odin")
		"serpent": await dire("t06"); await dire("e04"); fin(); j.donner_armure("hel"); j.suite("ygg")
		"nidhogg": await _forme(4, "t08"); fin(); j.debloquer(4); j.donner_armure("racine"); j.suite("echos"); await _passage("vide")
		"imitateur": await dire("t10"); await _forme(5, ""); fin(); j.debloquer(5); j.suite("etincelle"); await _passage("sanctuaire")
		"regard": await epilogue()
func _forme(f: int, id: String) -> void: # première venue d'une forme : elle prend son temps
	var t := T(); if id != "": await dire(id)
	t.corps.jouer("genoux", 0.3); plan(dev(4.6, 0.8, -0.4), t.global_position + Vector3.UP * 1.2, 1.4, 48.0); await att(1.2); Etat.s.formes = maxi(Etat.s.formes, f); t.etat = Thor.SOL; t.transformer(f); insaut = true; plan(dev(6.5, 0.9, 0.3), t.global_position + Vector3.UP * 1.7, 2.2, 54.0); _saut = false; await att(3.0); insaut = false; t.etat = Thor.CINE; t.act = {}; t.corps.jouer("idle_combat", 0.3)
func _passage(carte: String) -> void: await get_tree().create_timer(3.5).timeout; if is_inside_tree() and not j.film.actif: j.hud.noir(1.0, 1.2); await get_tree().create_timer(1.4).timeout; j.voyager(carte)
func montagne() -> void: # une montagne respire
	debut(false); var c := j.cam.global_position; var b := Vector3(660, 300, -470); plan(c + Vector3.UP * 3.0, b, 1.8, 38.0); await att(1.8); Fx.i.secouer(0.9); Son.jouer("hrungnir_cri", null, 2.0, 0.6); j.monde.eclairer(Vector3(0.4, 0.8, -0.6), Vector3(0.7, 0.8, 1.0), 1.6); await dire("v15"); fin()
func tombe_odin() -> void:
	var t := T(); var p := Jeu._p(j.pts.tombe_odin); debut(); t._tourner(p - t.global_position); t.corps.jouer("genoux", 0.35); Son.musique("mus_montagnes"); plan(dev(-4.5, 2.4, 0.4), p + Vector3.UP * 1.5, 1.6, 48.0); await att(1.6); await dire("o01"); plan(dev(2.6, 1.0, 0.7), t.global_position + Vector3.UP * 1.1, 4.0, 42.0); await dire("o02"); await _forme(3, ""); await dire("v16"); await dire("v17"); fin(); j.debloquer(3); j.suite("bateaux"); j.hud.titre_chapitre(4)
func revelation() -> void: # la voix du début n'était pas la sienne
	debut(); var t := T(); Son.musique(""); Son.silence(0.5); t.corps.jouer("idle", 0.3); plan(dev(3.2, 1.6, 0.4), t.global_position + Vector3.UP * 1.6, 1.0, 40.0); await dire("r02"); await dire("t07"); j.regard._poser(t.sol_sous(t.global_position - t.av() * 7.0), 1.0); j.regard.n.rotation.y = t.lac; j.regard.n.param("oeil", 0.0)
	plan(dev(4.4, 1.5, -0.15), t.global_position - t.av() * 3.0 + Vector3.UP * 3.4, 2.4, 46.0); await att(1.4); j.regard.n.param("oeil", 1.8); Son.jouer("regard_oeil", null, 3.0); await dire("r03"); await dire("r04"); j.hud.noir(1.0, 0.1); Son.jouer("regard_cri", null, 0.0, 0.8); await att(0.8); j.regard.n.visible = false; j.regard.actif = ""; Son.silence(0.0); j.hud.noir(0.0, 1.0); fin(); j.suite("boss_nidhogg")
func etincelle(_id: String) -> void:
	debut(); var t := T(); t.corps.jouer("genoux", 0.4); plan(dev(4.0, 1.2, 0.5), t.global_position + t.av() * 1.5 + Vector3.UP * 1.4, 1.6, 44.0); await att(1.4); await dire("o03"); fin(); j.suite("boss_regard"); j._seuils()
func forme6() -> void: # au plus bas, l'étincelle le choisit
	var b := j.boss; debut(); var t := T(); t.vie = maxf(t.vie, 30.0); t.corps.jouer("genoux", 0.2); Engine.time_scale = 0.4; plan(dev(3.0, 0.8, 0.5), t.global_position + Vector3.UP * 1.0, 1.0, 40.0); await dire("r10"); await dire("t12"); Engine.time_scale = 1.0; await _forme(6, ""); fin(); j.debloquer(6); t.vie = Etat.vie_max(); t.foudre = Etat.foudre_max(); t.ulti = 100.0; if b and is_instance_valid(b): b.final_ = true; b.commencer()
	j.hud.conseil("ultime", "LE DERNIER TONNERRE est prêt. Fais-le regarder.")
# --- LE DERNIER TONNERRE ---
func dernier_tonnerre() -> void:
	var t := T(); var m := j.monde; debut(); insaut = true; t.act = {"libre_y": true}; t.inv = 14.0; var p := t.global_position; var gr := t.sol_sous(p); var c := t.couleur(); Son.jouer("ultime_silence", null, 3.0); await att(0.35); Son.silence(1.0); Son.musique(""); Engine.time_scale = 0.25; j.tps = 0.12; j.voile("gris", 0.55, 9.0)
	plan(dev(4.2, 0.7, 0.35), p + Vector3.UP * 2.0, 0.0, 48.0); plan(dev(6.8, 0.5, 0.15), p + Vector3.UP * 3.6, 3.4, 60.0); t.corps.jouer("ultime", 0.15, 1.0, true); t.corps.vit = 2.2; var o := {"v": 0.0}
	for k in 46: Fx.i.morceau(randi() % 3, gr + Vector3(randf_range(-16, 16), 0.3, randf_range(-16, 16)), Vector3(0, randf_range(10, 20), 0), randf_range(0.4, 2.2))
	var w := create_tween().set_ignore_time_scale(true); w.tween_method(func(x): m.ciel.set_shader_parameter("ouverture", Vector3(x, x, 0)), 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE); await att(2.6)
	Fx.i.sceau(gr, 26.0, 1, c, 9.0, 1.2); plan(p + t.av() * -11.0 + Vector3.UP * 1.2, p + t.av() * 6.0 + Vector3.UP * 34.0, 1.6, 74.0); var w2 := create_tween().set_ignore_time_scale(true); w2.tween_method(func(x): m.ciel.set_shader_parameter("rune", Vector4(c.r, c.g * 0.86, c.b * 0.6, x)), 0.0, 1.6, 1.8); Son.silence(0.75); Son.jouer("aura_6", null, 0.0); await att(2.6); Son.silence(1.0)
	t.corps.vit = 0.35; plan(dev(2.6, 1.2, 0.55), p + Vector3.UP * 2.3, 0.0, 40.0); plan(dev(2.1, 1.3, 0.5), p + Vector3.UP * 2.4, 2.4, 38.0); Son.silence(0.35); await dire("t13", 0.5); Son.silence(1.0); await att(0.7)
	# la colonne
	Son.silence(0.0); Engine.time_scale = 1.0; j.tps = 1.0; t.corps.vit = 1.4; Son.jouer("ultime_impact", null, 5.0); j.flash(Color.WHITE, 1.1); Etat.vib(1600, 1.0); plan(p - t.av() * 34.0 + Vector3(9, 13, 0), p + Vector3.UP * 12.0, 0.0, 66.0); plan(p - t.av() * 62.0 + Vector3(14, 26, 0), p + Vector3.UP * 14.0, 5.2, 72.0)
	m.cratere(gr, 17.0, 6.0, c, 1.6); var K := {"r": 0.0}
	for k in 7: var a := k * TAU / 7.0 + 0.3; var q := gr + Vector3(cos(a), 0, sin(a)) * randf_range(21.0, 34.0); q.y = m.hp(q); m.cratere(q, randf_range(5.0, 9.0), randf_range(0.8, 2.0), c, 1.5)
	var cy := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 6.0; cm.bottom_radius = 5.0; cm.height = 420.0; cm.radial_segments = 24; cm.rings = 40; cm.cap_top = false; cm.cap_bottom = false; cy.mesh = cm; var cs := ShaderMaterial.new(); cs.shader = load("res://shaders/colonne.gdshader"); cs.set_shader_parameter("bruit", m.bruit); cs.set_shader_parameter("couleur", Fx.v3(c)); cy.material_override = cs; add_child(cy); cy.global_position = gr + Vector3.UP * 205.0
	var wc := create_tween(); wc.tween_method(func(x): cs.set_shader_parameter("t", x); cs.set_shader_parameter("force", clampf(x * 12.0, 0.0, 1.0) * (1.0 - smoothstep(2.1, 3.0, x)) * 1.5); cy.scale = Vector3(1.0 - 0.75 * smoothstep(1.9, 3.0, x), 1.0, 1.0 - 0.75 * smoothstep(1.9, 3.0, x)), 0.0, 3.0, 3.0); wc.tween_callback(cy.queue_free)
	for k in 60:
		if k < 34: Fx.i.eclair(p + Vector3.UP * 240.0, gr, c, 9.0 - k * 0.2, 0.2, 5, 0.25); Fx.i.eclair(p + Vector3.UP * 240.0, gr, Color.WHITE, 3.6, 0.12, 0, 0.1); m.eclairer(Vector3.UP, Vector3(1.0, 0.94, 0.8), 2.6); Fx.i.secouer(1.4); if k % 3 == 0: Fx.i.foudroie(t.sol_sous(gr + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))), c, 1.8, false, false)
		K.r = 7.0 + k * 3.6; if k % 4 == 0: Fx.i.onde(gr, K.r + 10.0, c, 0.9, 14.0, 1.6); m.decor.frapper(gr, K.r, 99.0)
		if k % 3 == 0: for x in 5: var a := randf() * TAU; Fx.i.gerbe("poussiere", t.sol_sous(gr + Vector3(cos(a), 0, sin(a)) * K.r), Vector3(cos(a), 0.6, sin(a)), 4.0, {"n": 0})
		for e in j.ennemis.duplicate():
			if not e.mort and e.global_position.distance_to(gr) < K.r and not K.has(e):
				K[e] = 1
				if e is Boss: e.degats(1e9 if e.final_ or Etat.s.libre else e.vie_max * 0.3, gr, {"type": "fin"})
				else: e.effacer()
		await att(0.055)
	var w3 := create_tween(); w3.tween_method(func(x): m.ciel.set_shader_parameter("rune", Vector4(c.r, c.g * 0.86, c.b * 0.6, x)), 1.6, 0.0, 1.5); w3.parallel().tween_method(func(x): m.ciel.set_shader_parameter("ouverture", Vector3(x, x, 0)), 1.0, 0.55, 9.0)
	Fx.i.gerbe("poussiere", gr, Vector3.UP, 5.0, {"n": 2, "rayon": 14.0}); Fx.i.gerbe("braises", gr, Vector3.UP, 5.0, {"n": 2, "rayon": 16.0}); await att(1.8); t.global_position = Vector3(p.x, maxf(m.hp(p), p.y if t.au_sol == false and p.y > m.hp(p) + 3.0 else -999.0), p.z); m.am.co = 0.35; j.ciel_ouvert = true; insaut = false; var fin_: bool = j.boss == null and Etat.s.etape == "boss_regard"; if fin_: await epilogue()
	else: fin()
func epilogue() -> void:
	var t := T(); var m := j.monde; Son.tout_arreter(); Son.ambiance("amb_pluie"); Son.musique("mus_fin"); m.am_v = m.am_v.duplicate(); m.am_v.pl = 0.0; m.am_v.pd = 0.8; m.am.pl = 0.0; t.global_position.y = m.hp(t.global_position); t.corps.jouer("genoux", 0.3); plan(dev(3.6, 0.9, 0.5), t.global_position + Vector3.UP * 1.1, 0.0, 42.0); plan(dev(4.8, 1.6, 0.2), t.global_position + Vector3.UP * 1.4, 12.0, 44.0); await att(3.0); await dire("o04", 1.2); t.corps.jouer("idle", 0.6); await dire("t14", 1.5)
	plan(dev(-16.0, 7.0, 0.1), t.global_position + t.av() * 30.0 + Vector3.UP * 9.0, 9.0, 60.0); await att(4.0); m.eclairer(Vector3(0.3, 0.6, -1), Vector3(0.7, 0.82, 1.0), 2.0); Son.jouer("tonnerre_loin"); await att(1.4); j.hud.noir(1.0, 2.5); await att(2.6); j.hud.generique(); await att(24.0); j.hud.texte_noir(""); Etat.s.fini = true; Etat.s.etape = "fin"; Etat.s.formes = 6; Etat.sauver(); j.hud.noir(0.0, 1.2); fin(); j._marquer(); j.hud.message("LE MONDE EST À TOI", "Les autels mènent partout. Ce qui reste attend.")
