class_name Joueur extends CharacterBody3D
## Iskar : déplacements, vol, caméra et les dix pouvoirs du fer.
signal mort
signal message(t: String)
var p: Perso
var cam: Camera3D
var lacet := 0.0
var sans_eclats := false       # gros plans du film
var tangage := -0.12
var dep := Vector2.ZERO        # manche : x droite, y avant
var monte := 0.0
var tient_eclats := false
var veut_bouclier := false
var modele := "iskar"
var pv := 120.0
var flux := 100.0
var vol := false
var bouclier := 0.0
var tempete := 0.0
var tenus: Array = []
var actif := true
var invul := 0.0
var cible = null               # ennemi visé
var prise = null               # objet saisissable visé
var cd := {}
var bat = null                 # immeuble arraché {b, t, xf, phase}
var suivi := true
var fov := 57.0
var _ce := 0.0
var _dernier := 0.0
var _des := 0.0
var _dv := Vector3.ZERO
var _mm: MultiMesh
var _nb := 0
var _ang := 0.0
var _plaques: MultiMesh
var _dome: MeshInstance3D
var _pas := 0.0
var _camp := Vector3.ZERO
var _dist := 3.4
var _air := 0.0
var _taper := 0.0
var _tt := 0.0
var _debris: MultiMesh
var lev: Levitation            # rue en lévitation
var _champ := 0.0
var _eau_t := 0.0
var _cote := "r"
var main_cam := 0.0            # temps depuis le dernier geste de caméra
const CD := {"emprise": 0.25, "onde": 5.0, "dash": 1.1, "broyer": 5.0, "pieux": 6.0, "tempete": 26.0, "arrache": 14.0, "meteore": 40.0}
const COUT := {"onde": 22.0, "dash": 9.0, "broyer": 22.0, "pieux": 20.0, "tempete": 50.0, "arrache": 45.0, "meteore": 75.0}

func _ready() -> void:
	collision_layer = 8; collision_mask = 1 | 4 | 16; var c := CollisionShape3D.new(); var k := CapsuleShape3D.new(); k.radius = 0.38; k.height = 1.86; c.shape = k; c.position.y = 0.95; add_child(c); floor_max_angle = deg_to_rad(52); floor_snap_length = 0.5; safe_margin = 0.03
	habiller(modele); cam = Camera3D.new(); cam.far = 2400; cam.near = 0.12; cam.fov = fov; cam.top_level = true; add_child(cam)
	var f := Objets.foule("eclat", [], [], 0, false); f.top_level = true; f.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(f); _mm = f.multimesh; _mm.instance_count = 40
	var g := Objets.foule("eclat", [], [], 0, false); g.top_level = true; g.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(g); _plaques = g.multimesh; _plaques.instance_count = 14; _plaques.visible_instance_count = 0
	var h := Objets.foule("eclat", [], [], 0, false); h.top_level = true; h.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(h); _debris = h.multimesh; _debris.instance_count = 150; _debris.visible_instance_count = 0
	for m in [_mm, _plaques, _debris]: for i in m.instance_count: m.set_instance_custom_data(i, Color(0.5, 0.5, 0.5)); m.set_instance_color(i, Color.WHITE)
	_dome = MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 2.2; s.height = 4.4; s.radial_segments = 40; s.rings = 20; _dome.mesh = s; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/bouclier.gdshader"); _dome.material_override = sm; _dome.position.y = 1.0; _dome.visible = false; _dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_dome)
	pv = Etat.vie_max(); flux = Etat.flux_max()
func habiller(n: String) -> void:
	modele = n; if p: p.queue_free()
	p = Perso.creer(n, Color(1.0, 0.48, 0.16)); p.proche = 60; add_child(p)
func centre() -> Vector3: return global_position + Vector3.UP * 1.15
func avant() -> Vector3: return Vector3(-sin(lacet) * cos(tangage), sin(tangage), -cos(lacet) * cos(tangage))
func pret(n: String) -> bool: return cd.get(n, 0.0) <= 0 and flux >= COUT.get(n, 0.0)
func _user(n: String) -> bool:
	if not actif or pv <= 0: return false
	if Etat.POUVOIRS.has(n) and not Etat.a(n): message.emit("Débloqué au niveau %d" % Etat.POUVOIRS[n]); Son.joue("clic", -6, 0.7); return false
	if cd.get(n, 0.0) > 0: return false
	if flux < COUT.get(n, 0.0): message.emit("Flux insuffisant"); Son.joue("clic", -6, 0.7); return false
	flux -= COUT.get(n, 0.0); cd[n] = CD.get(n, 0.3); return true

func _physics_process(dt: float) -> void:
	_tt += dt
	for k in cd: cd[k] = maxf(0, cd[k] - dt)
	invul = maxf(0, invul - dt); _dernier += dt; var fm := Etat.flux_max(); var regen := 15.0 + Etat.niveau * 1.1
	if bouclier > 0.5: regen = -9.0
	elif not tenus.is_empty(): regen *= 0.45
	flux = clampf(flux + regen * dt, 0, fm)
	if pv > 0 and _dernier > 4.0: pv = minf(Etat.vie_max(), pv + dt * (9.0 + Etat.niveau * 1.8))
	if actif and pv > 0: _bouger(dt); _pouvoirs(dt)
	elif pv > 0:
		velocity = velocity.lerp(Vector3.ZERO, 1 - exp(-5 * dt)); velocity.y -= 0.0 if vol else 22 * dt; move_and_slide(); p.vit = 0.0; p.pench = 0.0; p.allure = Vector3.ZERO
	if global_position.y < Jeu.moi.monde.h(global_position.x, global_position.z) - 1.5 and global_position.y > -40: global_position.y = Jeu.moi.monde.h(global_position.x, global_position.z) + 0.5
	global_position.x = clampf(global_position.x, -1000, 1000); global_position.z = clampf(global_position.z, -1000, 1000); global_position.y = minf(global_position.y, 330)
func _bouger(dt: float) -> void:
	var f := Vector3(-sin(lacet), 0, -cos(lacet)); var d := Vector3(cos(lacet), 0, -sin(lacet)); var m := dep.limit_length(1); var dv := (f * m.y + d * m.x)
	if _des > 0:
		_des -= dt; velocity = _dv; move_and_slide(); if _des <= 0: velocity *= 0.4
		p.pench = 0.0; p.allure = Vector3.ZERO; return
	var mer := Jeu.moi.monde.h(global_position.x, global_position.z) < 0.2
	if vol:
		var vm := 27.0 + Etat.niveau * 2.2; var av := avant(); var v3 := (av * m.y + d * m.x) * vm; v3.y += monte * vm * 0.55; if m.y > 0.2 and absf(tangage) < 0.2: v3.y -= av.y * m.y * vm
		velocity = velocity.lerp(v3, 1 - exp(-3.6 * dt)); move_and_slide(); var sp := velocity.length(); p.mode = "vol"; p.pench = clampf(Vector3(velocity.x, 0, velocity.z).dot(Vector3(-sin(rotation.y), 0, -cos(rotation.y))) / vm, -0.2, 1.0)
		var but := lacet; if m.length() > 0.3 and m.y > -0.2: but = atan2(-velocity.x, -velocity.z) if absf(velocity.x) + absf(velocity.z) > 2 else lacet
		var ecart := angle_difference(rotation.y, but); p.roulis = clampf(ecart * 1.3, -0.7, 0.7); rotation.y = lerp_angle(rotation.y, but, 1 - exp(-6 * dt)); Son.boucle("b_vol", clampf(0.12 + sp / vm * 0.5, 0, 0.65)); FX.secouer(0.02 * sp / vm)
		p.chute = false; p.allure = Vector3.ZERO; if is_on_floor() and (monte < 0 or m.length() < 0.1 and sp < 3): atterrir(sp)
	else:
		var vm := 7.6 + Etat.niveau * 0.12; if m.length() < 0.55: vm = 2.1 if m.length() > 0.1 else 0.0
		var h := Vector3(velocity.x, 0, velocity.z).lerp(dv.normalized() * vm if m.length() > 0.1 else Vector3.ZERO, 1 - exp(-(11.0 if is_on_floor() else 3.0) * dt)); velocity = Vector3(h.x, velocity.y - 23 * dt, h.z)
		var ch := velocity.y; move_and_slide(); if is_on_floor() and _air > 0.35: p.action("atterrit" if ch < -16 else "recoit", 1.0, ch < -16 or h.length() < 2)
		if is_on_floor() and ch < -14: FX.gerbe("poussiere", global_position, 0.9); FX.anneau(global_position + Vector3.UP * 0.2, 4, Color(0.8, 0.6, 0.45), 0.35); Son.la("lourd", global_position, -2); FX.secouer(0.3)
		_air = 0.0 if is_on_floor() else _air + dt; p.mode = "vol" if _air > 0.18 else "sol"; p.chute = _air > 0.18; p.allure = h; p.pench = 0.0; p.roulis = 0; p.vit = h.length(); Son.boucle("b_vol", 0)
		if m.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(-dv.x, -dv.z), 1 - exp(-11 * dt))
		if h.length() > 1 and is_on_floor(): _pas += h.length() * dt; if _pas > (1.95 if h.length() > 5.8 else (1.45 if h.length() > 2.7 else 0.8)): _pas = 0; Son.la("pas_pierre" if Jeu.moi.monde.region_de(global_position) in ["ville", "port", "usine"] else "pas_terre", global_position, -9)
		if mer:
			if Etat.a("vol"): decoller()
			else: velocity += Vector3(-global_position.x, 0, -global_position.z).normalized() * 40 * dt; velocity.y = maxf(velocity.y, 2)
	p.combat = cible != null or _dernier < 5.0 or not Jeu.moi.boss.is_empty()
	if tient_eclats or bouclier > 0.5 or not tenus.is_empty():
		if not vol or m.length() < 0.2: rotation.y = lerp_angle(rotation.y, lacet, 1 - exp(-12 * dt))
func decoller() -> void:
	vol = true; velocity.y = 17; p.action("saut", 1.0, true); FX.distord(global_position, 5.0, 0.4); FX.gerbe("poussiere", global_position, 1.1); FX.anneau(global_position + Vector3.UP * 0.2, 6, Color(1, 0.6, 0.3), 0.5); Son.joue("dash", -2, 0.8); Etat.vibrer(30)
func atterrir(sp := 0.0) -> void: vol = false; p.action("atterrit" if sp > 14 else "recoit", 1.0, true); p.pench = 0; p.roulis = 0; Son.la("impact", global_position, -8); FX.gerbe("poussiere", global_position, 0.7)
## Bouton d'envol : bond magnétique tant que le vol n'est pas acquis.
func sauter() -> void:
	if not actif or pv <= 0: return
	if vol: atterrir(); velocity.y = -6; return
	if Etat.a("vol"): decoller()
	elif is_on_floor(): velocity.y = 12.5; p.action("saut", 1.0, true); FX.anneau(global_position + Vector3.UP * 0.2, 3, Color(1, 0.6, 0.3), 0.4); Son.joue("dash", -8, 1.2)
func dash() -> void:
	if not _user("dash"): return
	var f := avant() if vol else Vector3(-sin(lacet), 0.02, -cos(lacet)); var d := Vector3(cos(lacet), 0, -sin(lacet)); var m := dep; var v := (f * m.y + d * m.x) if m.length() > 0.2 else f
	_dv = v.normalized() * (62.0 if vol else 40.0); _des = 0.22; invul = maxf(invul, 0.35); if not vol: p.action("dash", 1.0, true)
	Son.joue("dash"); FX.distord(centre(), 4.0, 0.35); FX.anneau(centre(), 3.2, Color(1, 0.6, 0.3), 0.35, _dv.normalized()); FX.trait_(centre() - _dv * 0.02, centre() + _dv * 0.12, Color(1, 0.5, 0.2), 0.5, 0.3); Etat.vibrer(20)
	for c in Jeu.moi.proches(centre() + _dv * 0.1, 5.0): c.blesser(18 * Etat.degats(), _dv.normalized())

func _pouvoirs(dt: float) -> void:
	_viser(); _ce -= dt; var j := Jeu.moi
	if tient_eclats and _ce <= 0 and flux >= 2 and bouclier < 0.5:
		var n := 1 + mini(4, Etat.niveau / 3); _ce = 0.17; flux -= 1.6; var o := p.main_(_cote); var c: Vector3 = cible.centre() if cible and is_instance_valid(cible) else _point(120)
		p.action("tir_" + _cote, 1.25); _cote = "l" if _cote == "r" else "r"
		for i in n: var d := (c - o).normalized() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (0.015 + 0.018 * i); j.tirs.tirer("eclat", o + d * 0.4, d, 9.0 * Etat.degats() * (1.0 if i == 0 else 0.6), 0, cible, self)
		Son.la("eclat", o, -6); FX.gerbe("etincelles", o, 0.22); j.bruit()
	var vb := veut_bouclier and flux > 1; bouclier = move_toward(bouclier, 1.0 if vb else 0.0, dt * (7 if vb else 5)); if flux < 1: veut_bouclier = false
	if vb: p.tenir("halte_tient"); p.geste("r", avant(), 0.12); Son.boucle("b_magnetisme", 0.5)
	elif not tenus.is_empty() or tempete > 0: Son.boucle("b_magnetisme", 0.4)
	else: Son.boucle("b_magnetisme", 0.0)
	# Objets tenus
	tenus = tenus.filter(func(e): return is_instance_valid(e) and e.tenu); var i := 0
	for e in tenus:
		var a := avant(); var d := Vector3(cos(lacet), 0, -sin(lacet)); if e is Soldat: var av := Vector3(-sin(lacet), 0, -cos(lacet)); e.but = centre() + av * (5.6 + (i % 2) * 1.3) + d * ((i - (tenus.size() - 1) * 0.5) * 2.1 + 0.5) + Vector3.UP * (1.7 + 0.35 * sin(_tt * 1.4 + i * 1.7)); i += 1; continue
		var r: float = 2.6 + e.rayon * 1.25; var th := (float(i) - (tenus.size() - 1) * 0.5) * 0.75; var u := Vector3.UP; e.but = centre() + a * (1.0 + e.rayon * 0.6) + d * sin(th + (0.45 if tenus.size() == 1 else 0.0)) * r + u * (1.7 + e.rayon * 0.55 + cos(th) * r * 0.35); i += 1
		if Engine.get_physics_frames() % 5 == 0: FX.trait_(p.main_("r"), e.global_position, Color(1, 0.5, 0.2), 0.025, 0.07, 0.0, randf_range(0.3, 1.0))
	if not tenus.is_empty() and not vb: p.tenir("leve_tient" if tenus.size() > 2 or tenus[0].masse > 6 else "tient_boucle")
	var ch := maxf(maxf(0.35 * bouclier, 1.0 if tempete > 0 or bat else 0.0), minf(0.7, 0.25 * tenus.size())); _champ = move_toward(_champ, ch, dt * 1.6); RenderingServer.global_shader_parameter_set("champ", Vector4(global_position.x, global_position.y, global_position.z, _champ))
	if tempete > 0: _souffle(dt)
	if bat: _arracher(dt)
func _point(d: float) -> Vector3: return cam.global_position + avant() * d
func _viser() -> void:
	if Engine.get_physics_frames() % 4 != 0: return
	var o := cam.global_position; var a := avant(); var best := 0.0; cible = null; var j := Jeu.moi
	for c in j.cibles:
		if not is_instance_valid(c) or not c.vivant or not c.hostile: continue
		var v: Vector3 = c.centre() - o; var d := v.length(); if d > 150: continue
		var k := v.dot(a) / d; var tol := clampf(0.94 - 3.0 / maxf(d, 6), 0.75, 0.94); if k < tol: continue
		var s := (k - tol) / (1 - tol) + 12.0 / (d + 12); if s > best: best = s; cible = c
	best = 0; prise = null; var m := Etat.masse(); var trop := 1e9
	for e in j.engins:
		if not is_instance_valid(e) or e.tenu: continue
		var v: Vector3 = e.global_position - o; var d := v.length(); var dj: float = e.global_position.distance_to(global_position); if dj > 60: continue
		var k := v.dot(a) / d; if k < 0.72 and dj > 9: continue
		var s := k * 2.0 + 14.0 / (dj + 14) + (0.35 if e.hostile and e.vivant else 0.0) - (0.4 if e.epave else 0.0); if e.masse > m: trop = minf(trop, e.masse); continue
		if s > best: best = s; prise = e
## Soldats groupés sous le réticule : ils s'élèvent ensemble.
func _groupe() -> Array:
	var l := []; var o := cam.global_position; var a := avant()
	for c in Jeu.moi.cibles: if is_instance_valid(c) and c is Soldat and c.vivant and not c.tenu and c._lance <= 0 and c.global_position.distance_to(global_position) < 42: var k: float = (c.centre() - o).normalized().dot(a); if k > 0.86: l.append([k, c])
	l.sort_custom(func(x, y): return x[0] > y[0]); return l
func capacite() -> int: return 1 if Etat.niveau < 6 else (2 if Etat.niveau < 8 else (3 if Etat.niveau < 10 else 5))
## Saisit ce qui est visé ; s'il tient déjà quelque chose et que rien n'est à prendre, lance.
func emprise() -> void:
	if not actif or pv <= 0 or cd.get("emprise", 0.0) > 0: return
	if bat: lancer_bat(); return
	cd["emprise"] = 0.25; _viser_force()
	if tenus.size() >= capacite() or (not tenus.is_empty() and prise == null): lancer(); return
	if tenus.size() > 0 and Etat.niveau < 6: lancer(); return
	var j := Jeu.moi; var gr := _groupe(); var e: Engin = prise
	if not gr.is_empty() and (e == null or gr[0][0] >= (e.global_position - cam.global_position).normalized().dot(avant()) - 0.01):
		var n := 0
		for q in gr: if n < 2 + Etat.niveau / 2: q[1].saisir(); tenus.append(q[1]); n += 1; FX.trait_(p.main_("r"), q[1].centre(), Color(1, 0.55, 0.25), 0.05, 0.25, 0, 1.0)
		p.action("leve", 1.5); FX.distord(gr[0][1].centre(), 3.0, 0.4); Son.la("saisir", centre(), 1, 1.0); Etat.vibrer(50); j.bruit(); return
	if e == null:
		e = Engin.creer("eclat", j.monde.sol(global_position + avant() * 4) + Vector3.UP * 0.5); j.scene.add_child(e); FX.gerbe("poussiere", e.global_position, 0.7); FX.gerbe("debris", e.global_position, 0.5)
	e.saisir(); tenus.append(e); p.action("leve" if e.masse > 1 else "tient", 1.5); FX.distord(e.global_position, e.rayon * 1.8, 0.45); FX.eclair_lum(e.global_position, Color(1, 0.5, 0.2), 4, 12); Etat.vibrer(35); j.bruit()
	if e.masse > 5: FX.secouer(0.25)
func _viser_force() -> void:
	var f := Engine.get_physics_frames(); if f % 4 == 0: return
	var o = prise; if o == null or not is_instance_valid(o) or o.tenu: prise = null
func lancer() -> void:
	tenus = tenus.filter(func(e): return is_instance_valid(e)); if tenus.is_empty(): return
	var c: Vector3 = cible.centre() if cible and is_instance_valid(cible) else Vector3.INF
	if c == Vector3.INF: var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, _point(220), 1)); c = r["position"] if r else _point(120)
	for e in tenus:
		var d: Vector3 = c - e.global_position; var v := 44.0 + Etat.niveau * 3.0
		if is_instance_valid(cible) and "velocity" in cible: d += cible.velocity * (d.length() / v) * 0.7
		e.lancer((d.normalized() + Vector3.UP * 0.012).normalized(), v)
	tenus.clear(); p._an = ""; p.action("lance_r" if _cote == "r" else "lance_l", 1.5); FX.distord(centre() + avant() * 2, 4.0, 0.3); Son.joue("lancer", 1); FX.secouer(0.25); Etat.vibrer(40); FX.anneau(centre() + avant() * 1.5, 3, Color(1, 0.6, 0.3), 0.3, avant())
func onde() -> void:
	if not _user("onde"): return
	var R := 13.0 + Etat.niveau * 1.3; Son.joue("onde", 3); FX.anneau(centre(), R, Color(1, 0.55, 0.22), 0.6); FX.anneau(centre(), R * 0.8, Color(1, 0.8, 0.6), 0.45); FX.gerbe("poussiere", global_position, 2.0); FX.eclair_lum(centre(), Color(1, 0.55, 0.2), 9, R * 1.6); FX.secouer(0.55); Etat.vibrer(80); p._an = ""; p.action("onde", 1.0); p._at = 0.16; FX.distord(centre(), R, 0.55); FX.ralenti(0.16, 0.4)
	var j := Jeu.moi; for t in j.tirs.l: if t["camp"] == 1 and t["p"].distance_to(centre()) < R: t["camp"] = 0; t["v"] = (t["p"] - centre()).normalized() * 80; t["vise"] = t["auteur"] if is_instance_valid(t["auteur"]) else null; t["t"] = 0
	for c in j.proches(centre(), R):
		var d: Vector3 = (c.centre() - centre()).normalized(); c.blesser(48 * Etat.degats(), (d + Vector3.UP * 0.5).normalized(), "onde"); if c is Soldat and c.vivant: c.desarmer()
	for e in j.engins.duplicate(): if is_instance_valid(e) and not e.tenu and not e.hostile and e.global_position.distance_to(centre()) < R and e.masse < Etat.masse() * 3: var d: Vector3 = (e.global_position - centre()).normalized() + Vector3.UP * 0.6; e.ia = ""; e.freeze = false; e.lancer(d.normalized(), 22)
func broyer() -> void:
	if not _user("broyer"): return
	if not tenus.is_empty(): # ce qu'il tient se referme sur soi-même
		p.action("ecrase"); FX.secouer(0.4); Etat.vibrer(90); Etat.gagner(4)
		for e in tenus: if is_instance_valid(e): e.broyer()
		tenus = tenus.filter(func(e): return is_instance_valid(e) and e is Engin); return
	var n := 0; p.action("dechire")
	for e in Jeu.moi.engins.duplicate(): if is_instance_valid(e) and not e.boule and e.genre != "eclat" and e.global_position.distance_to(centre()) < 62 and (e.tenu or (e.global_position - cam.global_position).normalized().dot(avant()) > 0.62) and e.masse <= Etat.masse() * 1.5: FX.trait_(p.main_("l"), e.global_position, Color(1, 0.4, 0.12), 0.2, 0.5, 0, 1.5); FX.trait_(p.main_("r"), e.global_position, Color(1, 0.4, 0.12), 0.2, 0.5, 0, 1.5); e.demonter(); n += 1; if n >= 1 + Etat.niveau / 5: break
	if n == 0: cd["broyer"] = 1.0; flux += COUT["broyer"]; message.emit("Aucune machine à démonter")
	else: FX.distord(centre(), 9.0, 0.5); FX.secouer(0.4); Etat.vibrer(90)
## Une ligne de fer jaillit du sol vers la cible.
func pieux() -> void:
	if not _user("pieux"): return
	var c := _vise_sol(48); p.action("jaillit", 1.2); Pieux.jaillir(global_position + (c - global_position).normalized() * 2.5, c, 7 + Etat.niveau / 2); Son.joue("lourd", 2, 0.7); FX.secouer(0.45); Etat.vibrer(120); Jeu.moi.bruit()
func _vise_sol(d: float) -> Vector3:
	if cible and is_instance_valid(cible) and cible.centre().distance_to(centre()) < d + 8: return cible.centre()
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, _point(d + 20), 1)); return r["position"] if r else Jeu.moi.monde.sol(global_position + Vector3(-sin(lacet), 0, -cos(lacet)) * d * 0.7)
## Les projectiles figés repartent.
func renvoi(n: int) -> void:
	p._an = ""; p.action("onde" if n > 6 else "tir_r", 1.2); if n > 6: p._at = 0.16; FX.secouer(0.35); FX.ralenti(0.2, 0.35); Son.joue("onde", 0, 1.3)
	FX.distord(centre(), 5.0 + n * 0.1, 0.4); Son.joue("lancer", 2, 1.2); Etat.vibrer(60)
func lancer_tempete() -> void:
	if tempete > 0.5: tempete = 0.01; return
	if not _user("tempete"): return
	lev = Levitation.new(); Jeu.moi.scene.add_child(lev); if not vol: decoller()
	velocity.y = 6; FX.distord(centre(), 40, 1.2); p._an = ""; tempete = 9.0; Son.joue("onde", 0, 0.6); Son.joue("tonnerre", 0); FX.secouer(0.6); Etat.vibrer(150)
func _souffle(dt: float) -> void:
	var av := tempete; tempete -= dt; var R := 17.0; var j := Jeu.moi; j.monde.orage = move_toward(j.monde.orage, 1.0, dt * 0.8); Son.boucle("b_tempete", 0.9); FX.secouer(0.16)
	if int(av * 4) != int(tempete * 4):
		for c in j.proches(centre(), R): c.blesser(13 * Etat.degats(), (c.centre() - centre()).cross(Vector3.UP).normalized() * -1 + Vector3.UP * 0.4, "tempete"); FX.gerbe("etincelles", c.centre(), 0.7)
		if randf() < 0.5: var a := randf() * TAU; var q := centre() + Vector3(cos(a), 0, sin(a)) * R; FX.gerbe("poussiere", j.monde.sol(q), 1.6)
		if randf() < 0.35: var a := randf() * TAU; var q := j.monde.sol(centre() + Vector3(cos(a), 0, sin(a)) * randf_range(8, 24)); FX.trait_(q + Vector3.UP * 60, q, Color(1, 0.7, 0.5), 0.5, 0.2, 2.5); FX.gerbe("etincelles", q, 1.4); FX.eclair_lum(q + Vector3.UP * 3, Color(1, 0.75, 0.6), 9, 35); Son.la("eclair", q, 2)
	if tempete <= 0: Son.boucle("b_tempete", 0.0); p._an = ""; p.action("abat", 2.0, true); p._at = 0.9; FX.ralenti(0.3, 0.3); if is_instance_valid(lev): lev.abattre()
	else: p.tenir("souverain", true)
func arrachement() -> void:
	if bat: lancer_bat(); return
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, _point(240), 1)); var b = null
	if r and r["collider"].has_meta("bat"): b = r["collider"].get_meta("bat")
	else:
		var s := 1e9
		for q in Jeu.moi.monde.batiments: if q["chute"] < 0 and q["g"] != 13: var v: Vector3 = q["pos"] + Vector3.UP * 12 - cam.global_position; var d := v.length(); if d < 200 and v.normalized().dot(avant()) > 0.72 and d < s: s = d; b = q
	if not Etat.a("arrache"): _user("arrache"); return
	if b == null: message.emit("Vise un immeuble"); return
	if b["g"] == 13 and Etat.etape < 4: message.emit("La tour est trop bien ancrée"); return
	if b["h"] * 24.0 > Etat.masse() * 1.05: message.emit("Trop lourd : %d t" % int(b["h"] * 24)); return
	if not _user("arrache"): return
	b["chute"] = 99.0; b["corps"].queue_free(); bat = {"b": b, "t": 0.0, "xf": b["xf"], "phase": 0, "v": Vector3.ZERO}; Son.la("lourd", b["pos"], 10, 0.5); Son.la("broyer", b["pos"], 8, 0.6); FX.secouer(0.9); Etat.vibrer(400); Etat.bilan["immeubles"] += 1; Jeu.moi.chaleur(12)
	for k in 6: var a := TAU * k / 6; var q := Jeu.moi.monde.sol(b["pos"] + Vector3(cos(a) * b["l"] * 0.6, 0, sin(a) * b["p"] * 0.6)); FX.gerbe("poussiere", q, 3.4); if k % 2 == 0: FX.gerbe("debris", q, 2.4)
func _arracher(dt: float) -> void:
	var b: Dictionary = bat["b"]; bat["t"] += dt; var t: float = bat["t"]; var x: Transform3D = b["xf"]
	if bat["phase"] == 0:
		var k := smoothstep(0, 1.6, t); var but = centre() + avant() * (18.0 + b["l"] * 0.5) + Vector3.UP * (14 + b["h"] * 0.1); var o: Vector3 = b["pos"] + Vector3.UP * k * 16; if t > 1.6: o = o.lerp(but, smoothstep(1.6, 3.4, t))
		var tilt := smoothstep(0.4, 3.0, t) * 1.15; var ax := Vector3(cos(lacet), 0, -sin(lacet)); var ba := Basis(ax, -tilt + 0.02 * sin(t * 3)) * Basis(Vector3.UP, b["rot"]); var bs := ba * Basis.from_scale(Vector3(1, b["sy"], 1)); bat["xf"] = Transform3D(bs, o - ba * Vector3(0, b["h"] * 0.5 * smoothstep(1.2, 3.4, t), 0)); p.tenir("leve_tient", true); FX.secouer(0.12)
		if Engine.get_physics_frames() % 7 == 0: var q: Vector3 = bat["xf"] * Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)); FX.gerbe("poussiere", q, 1.8); if randf() < 0.4: FX.gerbe("debris", q, 1.4)
		if Engine.get_physics_frames() % 2 == 0: FX.trait_(p.main_("l"), bat["xf"] * Vector3(randf_range(-8, 8), randf_range(0, 18), randf_range(-8, 8)), Color(1, 0.45, 0.14), 0.16, 0.12, 0, 3); FX.trait_(p.main_("r"), bat["xf"] * Vector3(randf_range(-8, 8), randf_range(0, 18), randf_range(-8, 8)), Color(1, 0.45, 0.14), 0.16, 0.12, 0, 3)
		if t > 7: lancer_bat()
	else:
		bat["v"] += Vector3.DOWN * 9 * dt; var X: Transform3D = bat["xf"]; var c: Vector3 = X * Vector3(0, b["h"] * 0.5 / b["sy"], 0); c += bat["v"] * dt; var ro := Basis(Vector3(cos(lacet), 0, -sin(lacet)), -1.1 * dt); X.basis = ro * X.basis; X.origin = c - X.basis * Vector3(0, b["h"] * 0.5 / b["sy"], 0); bat["xf"] = X; var sol_ := Jeu.moi.monde.h(c.x, c.z)
		if c.y < maxf(sol_, 0) + 7 or t > 5 or (bat["but"] != null and c.distance_to(bat["but"]) < 12):
			var q := Vector3(c.x, maxf(sol_, 0) + 2, c.z) if bat["but"] == null or c.y < sol_ + 14 else c; var deg: float = 420.0 * Etat.degats() * (0.6 + b["h"] * 0.012); FX.explosion(q, 15); for k in 7: var a := TAU * k / 7; FX.gerbe("poussiere", q + Vector3(cos(a), 0.1, sin(a)) * 13, 4.0); if k % 2 == 0: FX.gerbe("debris", q + Vector3(cos(a), 0.3, sin(a)) * 6, 3)
			FX.anneau(q, 46, Color(1, 0.7, 0.45), 0.9); FX.secouer(1.0); Son.la("explosion", q, 12, 0.55); Etat.vibrer(500); Jeu.moi.zone(q, 27, deg, 0)
			for o in Jeu.moi.monde.batiments: if o != b and o["chute"] < 0 and Vector2(o["pos"].x - q.x, o["pos"].z - q.z).length() < 26: Jeu.moi.choc_immeuble(o, deg * 0.8, q)
			b["mm"].set_instance_transform(b["i"], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -80, 0))); bat = null; Etat.gagner(60); return
	b["mm"].set_instance_transform(b["i"], bat["xf"])
func lancer_bat() -> void:
	if bat == null or bat["phase"] == 1 or bat["t"] < 1.8: return
	var b: Dictionary = bat["b"]; var c = cible.centre() if cible and is_instance_valid(cible) else null; var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position + avant() * 30, _point(300), 1)) if c == null else {}; var but: Vector3 = c if c != null else (r["position"] if r else _point(160)); var o: Vector3 = bat["xf"] * Vector3(0, b["h"] * 0.5 / b["sy"], 0); bat["phase"] = 1; bat["t"] = 0.0; bat["but"] = but; bat["v"] = (but - o).normalized() * 62 + Vector3.UP * (but - o).length() / 62 * 4.5
	p._an = ""; p.action("abat", 2.0, true); p._at = 0.8; FX.distord(centre(), 14, 0.6); Son.joue("lancer", 4, 0.6); Son.crier(["i3", "i6"][randi() % 2])
func meteore() -> void:
	if not Etat.a("meteore"): _user("meteore"); return
	var c: Vector3 = cible.centre() if cible and is_instance_valid(cible) else Vector3.INF
	if c == Vector3.INF: var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, _point(300), 1)); c = r["position"] if r else _point(110)
	if not _user("meteore"): return
	Jeu.moi.meteore(c); p._an = ""; p.action("appelle", 0.8, true)
func bouclier_choc(q: Vector3) -> void: _taper = 1.0; _dome.material_override.set_shader_parameter("impact", _dome.to_local(q))
func blesser(deg: float, _dir := Vector3.ZERO, src := "") -> void:
	if invul > 0 or pv <= 0 or not actif: return
	if bouclier > 0.5 and src != "rayon": deg *= 0.45
	pv -= deg * Jeu.moi.dif_deg(); _dernier = 0; p.choc(minf(1, deg / 25)); FX.secouer(minf(0.6, deg * 0.018)); Jeu.moi.hud.douleur(deg); if deg > 6: Etat.vibrer(25)
	if pv <= 0: pv = 0; tomber()
func tomber() -> void:
	for e in tenus: if is_instance_valid(e): e.lacher()
	tenus.clear(); tempete = 0; veut_bouclier = false; bouclier = 0; vol = false; p.mourir(); Son.couper_boucles(); mort.emit()
func relever(pos: Vector3) -> void: global_position = pos; velocity = Vector3.ZERO; pv = Etat.vie_max(); flux = Etat.flux_max(); p.mode = "sol"; p.clip = ""; vol = false; invul = 3.0; cd.clear()

func _process(dt: float) -> void:
	_ang += dt; var c := centre(); _taper = maxf(0, _taper - dt * 3)
	# Éclats en orbite
	var n := 0 if modele == "evade" and Etat.xp < 20 else mini(16, 5 + Etat.niveau); if not visible or sans_eclats: n = 0
	for i in n:
		var a := i * 2.39996 + _ang * (0.9 + (i % 3) * 0.25); var r := 0.95 + (i % 5) * 0.13; var y := sin(i * 1.7 + _ang * 0.8) * 0.55 - 0.15; var o := c + Vector3(cos(a) * r, y - 0.1, sin(a) * r); _mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_ang + i, a, i)).scaled(Vector3.ONE * (0.20 + 0.06 * (i % 4))), o))
	_mm.visible_instance_count = n
	if bouclier > 0.02:
		_dome.visible = true; _dome.material_override.set_shader_parameter("k", bouclier); _dome.material_override.set_shader_parameter("choc", _taper); var f := avant(); var b := Basis.looking_at(f, Vector3.UP); _plaques.visible_instance_count = 14
		for i in 14: var u := (i + 0.5) / 14.0; var ph := i * 2.39996 + _ang * 1.3; var th := acos(1.0 - u * 0.95); var d := b * Vector3(sin(th) * cos(ph), sin(th) * sin(ph), -cos(th)); _plaques.set_instance_transform(i, Transform3D(Basis.looking_at(d.cross(b.y if absf(d.dot(b.y)) < 0.9 else b.x).rotated(d, 0.5 + 0.25 * sin(_ang + i)), d) * Basis.from_scale(Vector3(1.9, 1.5, 0.8) * bouclier), c + d * lerpf(0.8, 1.75, bouclier)))
	else: _dome.visible = false; _plaques.visible_instance_count = 0
	if tempete > 0 or _debris.visible_instance_count > 0:
		var k := smoothstep(0, 1.5, 9.0 - tempete) * smoothstep(0, 1.2, tempete); _debris.visible_instance_count = 150 if tempete > 0 else 0
		if tempete > 0: for i in 150: var h := fmod(i * 0.137 + _ang * 0.12 * (1 + i % 3), 1.0); var a := i * 2.4 + _ang * (2.6 - h * 0.9); var r := (5.0 + 13.0 * pow(h, 0.7) + (i % 7) * 0.5) * (0.4 + 0.6 * k); var o := global_position + Vector3(cos(a) * r, h * 26 - 0.5, sin(a) * r); _debris.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_ang * 4 + i, a, i)).scaled(Vector3.ONE * (1.2 + (i % 5) * 0.9) * k), o))
	if tempete <= 0 and Jeu.moi.monde.orage > 0 and not Jeu.moi.orage_force: Jeu.moi.monde.orage = move_toward(Jeu.moi.monde.orage, 0, dt * 0.2)
	main_cam += dt; if suivi: _suivre_boss(dt); _camera(dt)
## Caméra assistée : sans geste du joueur, elle revient doucement sur le héros affronté ou la cible.
func _suivre_boss(dt: float) -> void:
	if main_cam < 0.9 or pv <= 0 or not actif: return
	var b = null; var dm := 200.0; for h in Jeu.moi.boss: if is_instance_valid(h) and h.vivant and h.centre().distance_to(centre()) < dm: dm = h.centre().distance_to(centre()); b = h
	if b == null and tient_eclats and cible and is_instance_valid(cible): b = cible
	if b == null or bat: return
	var v: Vector3 = b.centre() - centre(); var k := 1 - exp(-2.6 * dt); lacet = lerp_angle(lacet, atan2(-v.x, -v.z), k); tangage = lerpf(tangage, clampf(atan2(v.y, Vector2(v.x, v.z).length()) - 0.06, -0.9, 0.8), k)
func _camera(dt: float) -> void:
	tangage = clampf(tangage, -1.25, 1.1); var a := avant(); var d := Vector3(cos(lacet), 0, -sin(lacet)); var gros := 0.0; for e in tenus: if is_instance_valid(e): gros = maxf(gros, e.rayon)
	var but := (4.5 if vol else 3.0) + velocity.length() * (0.055 if vol else 0.05) + gros * 0.75 + (12.0 if bat else 0.0) + (6.5 if tempete > 0 else 0.0); _dist = lerpf(_dist, but, 1 - exp(-3.5 * dt)); var o := global_position + Vector3.UP * (1.62 if not vol else 1.5) + d * 0.52; var q := o - a * _dist + Vector3.UP * 0.12; var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.6, q, 1)); if r: q = r["position"] + r["normal"] * 0.25
	if not vol and velocity.length() > 5 and is_on_floor(): q += d * sin(_tt * 9.0) * 0.018 + Vector3.UP * absf(sin(_tt * 9.0)) * 0.03
	var hs := Jeu.moi.monde.h(q.x, q.z) + 0.3; q.y = maxf(q.y, hs); q.y = maxf(q.y, 0.7); cam.global_position = q; cam.look_at(q + a, Vector3.UP); var s := pow(Jeu.moi.fx.secousse, 1.6); var T := _tt * 31; cam.rotation += Vector3(sin(T * 1.3) + sin(T * 2.9), sin(T * 1.7 + 1) + sin(T * 3.1), sin(T * 1.1)) * 0.018 * s; cam.fov = lerpf(cam.fov, fov + clampf(velocity.length() * 0.28, 0, 16) * (1.0 if vol else 0.4) + (8 if _des > 0 else 0), 1 - exp(-6 * dt)); p.visible = cam.global_position.distance_to(global_position + Vector3.UP * 1.4) > 0.9
