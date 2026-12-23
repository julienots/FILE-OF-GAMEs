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
var _pied := -1
var _camp := Vector3.ZERO
var _dist := 3.4
var _air := 0.0
var _taper := 0.0
var _tt := 0.0
var _debris: MultiMesh
var effort := {}               # objet lourd en train de céder
var tient_emprise := false
var tient_lancer := false
var trace := false
var _fil_t := 0
var _part := 0.0               # charge portée / force
var _tour := 0.0
var _nbe := 0.0
var lev: Levitation            # rue en lévitation
var _champ := 0.0
var _eau_t := 0.0
var _cote := "r"
var champ_: Champ
var _cine := {}                # plan de caméra bref pendant un grand pouvoir
var _cfin := 0.0
var _cxf := Transform3D()
var turbo := 0.0               # élan : au-delà du mur du son
var pique := false             # chute choisie, poing vers le sol
var _bang := false
var _mp := {}
var _cap := 0.0
var _ep := Vector2(0.52, 0)
var _rc := 0.0
var _hc := 0.0
var _pic := 0.0               # dernier pouvoir lancé, retombe en une seconde
var _lance := 0.0              # secondes de vol plein avant sans interruption : il ne se couche qu'ensuite
var _arme := 0.0              # il se ramasse avant de partir
var _frein := 0.0
var _vmax := 0.0
var _cour := 0.0
const CD := {"emprise": 0.25, "onde": 5.0, "dash": 1.1, "broyer": 5.0, "pieux": 6.0, "fil": 3.0, "tempete": 26.0, "arrache": 14.0, "meteore": 40.0}
const COUT := {"onde": 22.0, "dash": 9.0, "broyer": 22.0, "pieux": 20.0, "fil": 14.0, "tempete": 50.0, "arrache": 45.0, "meteore": 75.0}

func _ready() -> void:
	collision_layer = 8; collision_mask = 1 | 4 | 16; var c := CollisionShape3D.new(); var k := CapsuleShape3D.new(); k.radius = 0.38; k.height = 1.86; c.shape = k; c.position.y = 0.95; add_child(c); floor_max_angle = deg_to_rad(52); floor_snap_length = 0.5; safe_margin = 0.03
	habiller(modele); cam = Camera3D.new(); cam.far = 2400; cam.near = 0.12; cam.fov = fov; cam.top_level = true; add_child(cam)
	var f := Objets.foule("eclat", [], [], 0, false); f.top_level = true; f.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(f); _mm = f.multimesh; _mm.instance_count = 40
	var g := Objets.foule("eclat", [], [], 0, false); g.top_level = true; g.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(g); _plaques = g.multimesh; _plaques.instance_count = 14; _plaques.visible_instance_count = 0
	var h := Objets.foule("eclat", [], [], 0, false); h.top_level = true; h.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(h); _debris = h.multimesh; _debris.instance_count = 150; _debris.visible_instance_count = 0; var ma := StandardMaterial3D.new(); ma.albedo_color = Color(0.50, 0.52, 0.56); ma.metallic = 0.55; ma.roughness = 0.38; for q in [f, g, h]: q.material_override = ma
	for m in [_mm, _plaques, _debris]: for i in m.instance_count: m.set_instance_custom_data(i, Color(0.5, 0.5, 0.5)); m.set_instance_color(i, Color.WHITE)
	champ_ = Champ.new(); add_child(champ_)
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
	flux -= COUT.get(n, 0.0); cd[n] = CD.get(n, 0.3); _pic = 1.2; return true

func _physics_process(dt: float) -> void:
	_tt += dt; var cm := 33 if vol else 1; if collision_mask != cm: collision_mask = cm
	for k in cd: cd[k] = maxf(0, cd[k] - dt)
	invul = maxf(0, invul - dt); _dernier += dt; var fm := Etat.flux_max(); var regen := 15.0 + Etat.niveau * 1.1
	if bouclier > 0.5: regen = -9.0
	elif not effort.is_empty(): regen = 0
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
		p.pench = 0.8 if vol else 0.0; p.allure = Vector3.ZERO; p.vv = velocity
		return
	var mer := Jeu.moi.monde.h(global_position.x, global_position.z) < 0.2
	if _arme > 0:
		_arme -= dt; velocity = Vector3(velocity.x * 0.8, -2.0, velocity.z * 0.8); move_and_slide(); p.vit = 0.0; if _arme <= 0: _jaillir()
		return
	if vol:
		var droit := m.y > 0.8 and _part < 0.6 and bouclier < 0.5 and tempete <= 0 and not tient_eclats; _lance = minf(6.0, _lance + dt) if droit and velocity.length() > 14 else maxf(0, _lance - dt * 5.0); p.allonge = smoothstep(2.6, 4.2, _lance); var elan := droit and _lance > 3.0
		turbo = move_toward(turbo, 1.0 if elan else 0.0, dt * (0.62 if elan else 1.8)); var vt := smoothstep(0.45, 1.0, turbo)
		var vm := (27.0 + Etat.niveau * 2.2) * lerpf(1.0, 0.55, minf(1, _part)) * (1.0 + 0.9 * vt); var av := avant(); var v3 := (av * m.y + d * m.x) * vm; v3.y += monte * vm * 0.55; if m.y > 0.2 and absf(tangage) < 0.2: v3.y -= av.y * m.y * vm
		velocity = velocity.lerp(v3, 1 - exp(-lerpf(3.2, 2.2, vt) * dt)); var va := velocity; move_and_slide(); var sp := velocity.length(); p.mode = "vol"; p.turbo = turbo; p.vv = velocity; p.pench = clampf(Vector3(velocity.x, 0, velocity.z).dot(Vector3(-sin(rotation.y), 0, -cos(rotation.y))) / minf(vm, 40.0), -0.2, 1.0)
		_frein = maxf(0, _frein - dt); var spl := Vector2(velocity.x, velocity.z).length(); if m.length() < 0.15 and spl > 15 and _frein <= 0 and _vmax > 22: p.action("frein", 1.0, true); _frein = 1.2; Son.joue("dash", -14, 0.6)
		_vmax = maxf(spl, _vmax - 40 * dt)
		if turbo > 0.72 and not _bang and sp > 34: _bang = true; FX.bang(centre(), velocity); _hc = 1.0
		elif turbo < 0.3: _bang = false
		# Le corps regarde toujours où regarde le joueur, à 35° près : jamais de volte-face ni de toupie, même en enchaînant les élans ou contre un mur.
		_cap = lerpf(_cap, -clampf(atan2(m.x, maxf(m.y, 0.35)) * 0.75, -0.61, 0.61) if m.length() > 0.2 else 0.0, 1 - exp(-4 * dt)); var but := lacet + _cap
		var ecart := angle_difference(rotation.y, but); p.roulis = clampf(ecart * 2.0 - m.x * 0.32, -0.62, 0.62); rotation.y = lerp_angle(rotation.y, but, 1 - exp(-6 * dt)); Son.boucle("b_vol", clampf(0.12 + sp / vm * (0.5 + 0.4 * vt), 0, 0.95)); FX.secouer(0.02 * sp / vm + 0.10 * vt)
		_sillage(sp); p.chute = false; p.allure = Vector3.ZERO; if is_on_floor() and (va.y < -14 or monte < 0 or m.length() < 0.1 and sp < 3): atterrir(maxf(sp, -va.y))
	else:
		var vm := (7.6 + Etat.niveau * 0.12) * lerpf(1.0, 0.6, minf(1, _part)); if m.length() < 0.55: vm = 2.1 if m.length() > 0.1 else 0.0
		var h := Vector3(velocity.x, 0, velocity.z).lerp(dv.normalized() * vm if m.length() > 0.1 else Vector3.ZERO, 1 - exp(-(11.0 if is_on_floor() else 3.0) * dt)); velocity = Vector3(h.x, velocity.y - 23 * dt, h.z)
		if pique: velocity = Vector3(h.x, minf(velocity.y - 160 * dt, -30), h.z); velocity.y = maxf(velocity.y, -95); invul = maxf(invul, 0.2); FX.secouer(0.12); _sillage(-velocity.y)
		var ch := velocity.y; move_and_slide(); if is_on_floor() and _air > 0.35: p.action("atterrit" if ch < -16 else "recoit", 1.0, ch < -16 or h.length() < 2)
		if is_on_floor() and pique: pique = false; _ecraser(-ch)
		elif is_on_floor() and ch < -14: FX.fissure(global_position, 1.8, 0.4, 6.0); FX.gerbe("poussiere", global_position, 0.9); FX.anneau(global_position + Vector3.UP * 0.2, 4, Color(0.8, 0.6, 0.45), 0.35); Son.la("lourd", global_position, -2); FX.secouer(0.3)
		_air = 0.0 if is_on_floor() else _air + dt; p.mode = "vol" if _air > 0.18 else "sol"; p.chute = _air > 0.18; p.allure = h; p.pench = 0.0; p.roulis = 0; p.vit = h.length(); p.vv = velocity; Son.boucle("b_vol", 0)
		# Arrêt net après une course : un pied planté devant, le buste en arrière.
		_cour = minf(1.0, _cour + dt) if h.length() > 6.0 and is_on_floor() else maxf(0, _cour - dt * 3.0); if m.length() < 0.1 and _cour > 0.35 and h.length() > 3.5 and is_on_floor() and p._an == "": p.action("freine", 1.0, true); _cour = 0.0; FX.gerbe("poussiere", global_position + h * 0.06, 0.35)
		if m.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(-dv.x, -dv.z), 1 - exp(-11 * dt))
		var pi := p.pied(); if pi != _pied: _pied = pi; if pi >= 0 and h.length() > 1 and is_on_floor(): Son.la("pas_pierre" if Jeu.moi.monde.region_de(global_position) in ["ville", "port", "usine"] else "pas_terre", global_position, -9)
		if mer:
			if Etat.a("vol"): decoller()
			else: velocity += Vector3(-global_position.x, 0, -global_position.z).normalized() * 40 * dt; velocity.y = maxf(velocity.y, 2)
	p.combat = cible != null or _dernier < 5.0 or not Jeu.moi.boss.is_empty()
	if tient_eclats or bouclier > 0.5 or not tenus.is_empty():
		if not vol or m.length() < 0.2: rotation.y = lerp_angle(rotation.y, lacet, 1 - exp(-12 * dt))
func decoller() -> void:
	vol = true; pique = false; turbo = 0.0; _lance = 0.0; p.mode = "sol"; p.chute = false; p.action("envol", 1.0, true)
	if is_on_floor(): _arme = 0.13; Etat.vibrer(20)
	else: p._at = 0.13; _arme = 0.0; velocity.y = 9; p.mode = "vol"; FX.distord(global_position, 6.0, 0.4); Son.joue("dash", -2, 0.8); _hc = 0.6
## Le sol cède sous l'appui et il part.
func _jaillir() -> void:
	_arme = 0.0; p.mode = "vol"; velocity.y = 26; FX.distord(global_position, 6.0, 0.4); Son.joue("dash", -2, 0.8); Etat.vibrer(40); _hc = 0.6
	FX.fissure(global_position, 2.6, 0.9); FX.gerbe("poussiere", global_position, 1.8); FX.gerbe("debris", global_position, 0.8); FX.anneau(global_position + Vector3.UP * 0.2, 8, Color(1, 0.7, 0.45), 0.5); FX.secouer(0.4); Son.la("lourd", global_position, 0, 1.1)
func atterrir(sp := 0.0) -> void:
	vol = false; turbo = 0.0; _lance = 0.0; _arme = 0.0; p.allonge = 0.0; p.turbo = 0.0; p.action("atterrit" if sp > 14 else "recoit", 1.0, true); p.pench = 0; p.roulis = 0; Son.la("impact", global_position, -8); FX.gerbe("poussiere", global_position, 0.7); if sp > 24: _ecraser(sp)
## Il tombe du ciel et le sol cède : genou à terre, onde de choc.
func _ecraser(v: float) -> void:
	var k := clampf(v / 70.0, 0.4, 1.0); var R := 4.0 + 9.0 * k; p.action("atterrit", 0.85, true); _pic = 1.2; FX.fissure(global_position, 3.0 + 4.0 * k); FX.gerbe("poussiere", global_position, 3.2 * k); FX.gerbe("debris", global_position + Vector3.UP * 0.3, 2.2 * k); FX.anneau(global_position + Vector3.UP * 0.3, R * 1.3, Color(1, 0.72, 0.5), 0.55); FX.distord(global_position, R, 0.5); FX.eclair_lum(global_position + Vector3.UP, Color(1, 0.5, 0.2), 8, R * 2); FX.secouer(0.95 * k); FX.ralenti(0.32, 0.25); Son.la("explosion", global_position, 0, 0.7); Son.la("lourd", global_position, 6, 0.6); Etat.vibrer(260); velocity = Vector3.ZERO; Jeu.moi.bruit()
	for c in Jeu.moi.proches(centre(), R): var d: Vector3 = (c.centre() - global_position).normalized(); c.blesser(70 * k * Etat.degats(), (d + Vector3.UP * 0.9).normalized(), "onde")
	for e in Jeu.moi.engins.duplicate(): if is_instance_valid(e) and not e.tenu and not e.hostile and e.global_position.distance_to(global_position) < R and e.masse < 30: e.ia = ""; e.freeze = false; e.lancer(((e.global_position - global_position).normalized() + Vector3.UP * 1.2).normalized(), 9 + 8 * k)
## Rubans d'air aux mains, poussière ou écume soulevée en rase-mottes.
func _sillage(sp: float) -> void:
	var f := Engine.get_physics_frames(); if f % 2: return
	for c in ["l", "r"]:
		var q := p.main_(c); if _mp.has(c) and sp > 30 and q.distance_to(_mp[c]) < 12: FX.trait_(_mp[c], q, Color(0.42, 0.24, 0.13) if turbo > 0.6 else Color(0.13, 0.15, 0.18), 0.022 + 0.014 * turbo, 0.34)
		_mp[c] = q
	if f % 6 == 0 and sp > 24:
		var h := Jeu.moi.monde.h(global_position.x, global_position.z); var y := maxf(h, 0.0); if global_position.y - y < 6.0: FX.gerbe("neige" if h < 0.1 or Jeu.moi.monde.region_de(global_position) == "neige" else "poussiere", Vector3(global_position.x, y + 0.2, global_position.z), 1.6)
## Bouton d'envol : bond magnétique tant que le vol n'est pas acquis.
func sauter() -> void:
	if not actif or pv <= 0: return
	if vol:
		var hs := global_position.y - Jeu.moi.monde.h(global_position.x, global_position.z); vol = false; turbo = 0; _lance = 0; _arme = 0; p.allonge = 0; p.turbo = 0; p.pench = 0; p.roulis = 0
		if hs > 9 and tenus.is_empty(): pique = true; velocity.y = -30; Son.joue("dash", 0, 0.6); FX.distord(centre(), 5, 0.4)
		else: velocity.y = -6
		return
	if Etat.a("vol"): decoller()
	elif is_on_floor(): velocity.y = 12.5; p.action("saut", 1.0, true); FX.anneau(global_position + Vector3.UP * 0.2, 3, Color(1, 0.6, 0.3), 0.4); Son.joue("dash", -8, 1.2)
func dash() -> void:
	if not _user("dash"): return
	var f := avant() if vol else Vector3(-sin(lacet), 0.02, -cos(lacet)); var d := Vector3(cos(lacet), 0, -sin(lacet)); var m := dep; var v := (f * m.y + d * m.x) if m.length() > 0.2 else f
	_pic = 0.0 # l'élan n'allume pas les lignes de champ : rien ne tourne autour de lui
	_dv = v.normalized() * (62.0 if vol else 40.0); _des = 0.22; invul = maxf(invul, 0.35); if not vol: p.action("dash", 1.0, true)
	_hc = 0.5; Son.joue("dash"); FX.distord(centre(), 4.0, 0.35); FX.trait_(centre() - _dv * 0.02, centre() + _dv * 0.12, Color(1, 0.5, 0.2), 0.5, 0.3); Etat.vibrer(20)
	if vol: # traits de vitesse droits, parallèles à l'élan
		var u := _dv.normalized(); var l := u.cross(Vector3.UP).normalized() if absf(u.y) < 0.95 else Vector3.RIGHT; var h := l.cross(u)
		for i in 9: var k := TAU * i / 9.0 + randf() * 0.5; var o := centre() + (l * cos(k) + h * sin(k)) * randf_range(1.1, 2.4) + u * randf_range(-1.0, 3.0); FX.trait_(o, o + u * randf_range(4.0, 9.0), Color(0.55, 0.36, 0.22), 0.03, randf_range(0.16, 0.30))
	else: FX.anneau(centre(), 3.2, Color(1, 0.6, 0.3), 0.35, _dv.normalized())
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
	_orbite(dt)
	if not tenus.is_empty() and not vb: p.tenir("leve_tient" if tenus.size() > 3 or _part > 0.35 else "tient_boucle")
	var ch := maxf(maxf(0.35 * bouclier, 1.0 if tempete > 0 or bat else 0.0), minf(0.7, 0.25 * tenus.size())); _champ = move_toward(_champ, ch, dt * 1.6); _pic = maxf(0, _pic - dt); p.puiss = maxf(minf(1, _pic), maxf(_champ, 0.45 if tient_eclats else 0.0)) if effort.is_empty() else 1.0; RenderingServer.global_shader_parameter_set("champ", Vector4(global_position.x, global_position.y, global_position.z, _champ))
	if not effort.is_empty(): _forcer(dt)
	elif tient_emprise and cd.get("emprise", 0.0) <= 0 and prise and tenus.size() < capacite(): emprise()
	if tient_lancer and cd.get("lancer", 0.0) <= 0 and not tenus.is_empty(): cd["lancer"] = 0.24; lancer_un()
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
	best = 0; prise = null; var m := Etat.masse(); var l := j.engins + j.monde.metaux
	for e in l:
		if not is_instance_valid(e) or e.tenu or (e is Metal and e.pris): continue
		var v: Vector3 = e.global_position - o; var d := v.length(); var dj: float = e.global_position.distance_to(global_position) - e.rayon; if dj > 62: continue
		var r: float = e.masse / m; var an := acos(clampf(v.dot(a) / maxf(d, 0.1), -1, 1)) - asin(minf(0.95, e.rayon * 0.7 / maxf(d, 0.1))); if r > 1.6 and an > 0.10: continue
		if an > 0.62 and dj > 7: continue
		var s := 2.2 - maxf(an, 0) * 2.6 + 12.0 / (maxf(dj, 0) + 12) + (0.35 if e.hostile and e.vivant else 0.0) - (0.6 if e.epave else 0.0) - (0.9 if r > 1.6 else 0.25 * minf(r, 1.0)); if s > best: best = s; prise = e
## Soldats groupés sous le réticule : ils s'élèvent ensemble.
func _groupe() -> Array:
	var l := []; var o := cam.global_position; var a := avant()
	for c in Jeu.moi.cibles: if is_instance_valid(c) and c is Soldat and c.vivant and not c.tenu and c._lance <= 0 and c.global_position.distance_to(global_position) < 42: var k: float = (c.centre() - o).normalized().dot(a); if k > 0.86: l.append([k, c])
	l.sort_custom(func(x, y): return x[0] > y[0]); return l
func capacite() -> int: return 4 + int(Etat.niveau * 1.4) + Etat.poigne * 2
func charge_() -> float: return tenus.reduce(func(t, e): return t + (e.masse if is_instance_valid(e) else 0.0), 0.0)
## Tout ce qu'il a pris tourne autour de lui, les lourds plus haut et plus loin.
func _orbite(dt: float) -> void:
	_part = charge_() / Etat.masse(); if tenus.is_empty(): return
	_tour += dt * (0.55 if tenus.size() > 1 else 0.0); var n := tenus.size(); var per := 0.0; var gros := 0.0
	for e in tenus: per += e.rayon * 2.0 + 0.7; gros = maxf(gros, e.rayon)
	var av := Vector3(-sin(lacet), 0, -cos(lacet)); var d := Vector3(cos(lacet), 0, -sin(lacet)); var cc := centre(); var R := maxf(per / TAU, 2.6 + gros); var an := _tour; var u := 0
	for e in tenus:
		var de: float = (e.rayon * 2.0 + 0.7) / per * TAU; an += de * 0.5; var h: float = 0.9 + 0.5 * sin(_tt * 1.3 + u * 2.1) + e.rayon * 0.55
		if n == 1: e.but = cc + av * (2.4 + e.rayon * 1.3) + d * (1.2 + e.rayon * 0.6) + Vector3.UP * (0.9 + e.rayon * 0.75 + 0.12 * sin(_tt * 1.6))
		elif e.rayon > 6: e.but = cc + av * (6.0 + e.rayon) + Vector3.UP * (4.0 + e.rayon * 0.8)
		else: var ar := -cos(an); e.but = cc + (av * cos(an) + d * sin(an)) * (R + e.rayon * 0.3) + Vector3.UP * (h + smoothstep(0.2, 0.9, ar) * (2.6 + e.rayon))
		an += de * 0.5; u += 1
		if (Engine.get_physics_frames() + u * 3) % 11 == 0: FX.trait_(p.main_("r" if u % 2 else "l"), e.global_position, Color(1, 0.5, 0.2), 0.022, 0.09, 0.0, randf_range(0.3, 1.0))
	flux -= dt * (3.0 + 16.0 * minf(_part, 1.6)) * 0.6
	if flux <= 0.5 and _part > 0.25 and is_instance_valid(tenus.back()): var e = tenus.pop_back(); e.lacher(); message.emit("Il t'échappe : %s" % Engin.T[e.genre]["n"] if e is Engin else "Il t'échappe"); flux = 8; Son.la("lourd", e.global_position, 0); Etat.vibrer(120)
## Prend ce qui est visé et le garde en orbite. Plus c'est lourd, plus il faut forcer.
func emprise() -> void:
	if not actif or pv <= 0 or cd.get("emprise", 0.0) > 0: return
	if bat: lancer_bat(); return
	if not effort.is_empty(): return
	cd["emprise"] = 0.28; _viser_force(); var j := Jeu.moi; if tenus.size() >= capacite(): message.emit("Tu portes déjà %d objets : lance !" % tenus.size()); return
	var gr := _groupe(); var e = prise
	if not gr.is_empty() and (e == null or gr[0][0] >= (e.global_position - cam.global_position).normalized().dot(avant()) - 0.01):
		var n := 0
		for q in gr: if n < 2 + Etat.niveau / 2 and tenus.size() < capacite(): q[1].saisir(); tenus.append(q[1]); n += 1; FX.trait_(p.main_("r"), q[1].centre(), Color(1, 0.55, 0.25), 0.05, 0.25, 0, 1.0)
		p.action("leve", 1.5); FX.distord(gr[0][1].centre(), 3.0, 0.4); Son.la("saisir", centre(), 1, 1.0); Etat.vibrer(50); j.bruit(); return
	if e == null:
		if tenus.size() >= 3 and Etat.niveau < 3: message.emit("Rien à prendre ici"); return
		e = Engin.creer("eclat", j.monde.sol(global_position + avant() * 4) + Vector3.UP * 0.5); j.scene.add_child(e); FX.gerbe("poussiere", e.global_position, 0.7); FX.gerbe("debris", e.global_position, 0.5)
	var r: float = e.masse / Etat.masse(); if charge_() + e.masse > Etat.masse() * 1.6 and not tenus.is_empty(): message.emit("Trop lourd avec ce que tu portes : lance d'abord"); return
	var dur := 0.0 if r < 0.12 else lerpf(0.35, 4.6, pow(minf(r, 1.6) / 1.6, 0.85)) / (1.0 + 0.16 * Etat.poigne + 0.04 * Etat.rang()); var trop := r > 1.6; if trop: dur = 1.4
	if e is Metal and not trop: e = e.eveiller()
	if dur < 0.3: _saisi(e, r); return
	if e is Engin and e.hostile and e.vivant: e.vivant = false; e._compter()
	if e is Engin: e.ia = ""; e.freeze = true; e._emprise(0.3)
	effort = {"e": e, "t": 0.0, "d": dur, "r": r, "trop": trop, "o": e.global_position, "b": e.global_basis if e is Engin else Basis()}; Son.la("saisir", e.global_position, 2, clampf(1.0 - r * 0.3, 0.5, 1)); j.bruit()
func _saisi(e, r: float) -> void:
	e.saisir(); tenus.append(e); p.action("leve" if e.masse > 1 else "tient", 1.5); FX.distord(e.global_position, e.rayon * 1.8 + 1.0, 0.45); FX.eclair_lum(e.global_position, Color(1, 0.6, 0.35), 3, 12); Etat.vibrer(35 + int(minf(r, 1.6) * 160)); Jeu.moi.bruit(); Etat.exercer(minf(r, 1.6))
	if e.masse > 5: FX.secouer(0.25 + minf(0.6, r * 0.5)); FX.gerbe("poussiere", e.global_position - Vector3.UP * e.rayon * 0.5, 1.0 + minf(4, e.rayon * 0.3))
## Forcer : l'objet tremble, gémit, se décolle peu à peu.
func _forcer(dt: float) -> void:
	var f := effort; var e = f["e"]; if not is_instance_valid(e) or pv <= 0: effort = {}; return
	f["t"] += dt; var k: float = clampf(f["t"] / f["d"], 0, 1); flux -= dt * (6.0 + 13.0 * minf(f["r"], 1.6)); p.tenir("leve_tient", vol); velocity *= exp(-5 * dt); FX.secouer(0.05 + 0.16 * k * minf(1, f["r"])); Son.boucle("b_magnetisme", 0.45 + 0.4 * k); _champ = maxf(_champ, 0.3 + 0.6 * k)
	var am := 0.03 + 0.05 * k; if e is Engin: e.global_transform = Transform3D(Basis(Vector3(sin(_tt * 31), 0, cos(_tt * 27)).normalized(), 0.012 * k * sin(_tt * 43)) * f["b"], f["o"] + Vector3(randf_range(-am, am), pow(k, 2.2) * minf(2.0, 0.4 + e.rayon * 0.12), randf_range(-am, am)))
	if Engine.get_physics_frames() % 4 == 0: FX.trait_(p.main_("l" if randf() < 0.5 else "r"), e.global_position + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * e.rayon * 0.5, Color(1, 0.5, 0.2), 0.03 + 0.05 * k, 0.12, 0, 1.4)
	if Engine.get_physics_frames() % 14 == 0: var a := randf() * TAU; var q := Jeu.moi.monde.sol(f["o"] + Vector3(cos(a), 0, sin(a)) * e.rayon); q.y = maxf(q.y, 0.2); FX.gerbe("poussiere", q, 0.8 + minf(3, e.rayon * 0.25)); if randf() < 0.4: FX.gerbe("debris", q, 0.8); Son.la("lourd", q, -6, randf_range(0.6, 1.0))
	if flux <= 0.5 or (f["trop"] and k >= 1): effort = {}; message.emit("%s : %s. Ta limite : %s" % [e.nom_().capitalize(), e.texte_masse(), Etat.texte_masse()] if f["trop"] else "À bout de force : il retombe"); Etat.exercer(0.5); Son.la("lourd", e.global_position, 2, 0.7); Etat.vibrer(140); p.action("touche_b"); _retombe(e); return
	if k >= 1: effort = {}; _saisi(e, f["r"]); message.emit("%s : %s" % [e.nom_().capitalize(), e.texte_masse()])
func _retombe(e) -> void: if e is Engin: e.freeze = false; e.lacher()
func _viser_force() -> void:
	var o = prise; if o == null or not is_instance_valid(o) or o.tenu: prise = null
func _but_lancer() -> Vector3:
	if cible and is_instance_valid(cible) and cible.vivant: return cible.centre()
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, _point(220), 1)); return r["position"] if r else _point(120)
func _jeter(e, c: Vector3) -> void:
	var d: Vector3 = c - e.global_position; var v := (46.0 + Etat.niveau * 3.0) * lerpf(1.0, 0.72, minf(1, e.masse / Etat.masse()))
	if is_instance_valid(cible) and "velocity" in cible: d += cible.velocity * (d.length() / v) * 0.7
	e.lancer((d.normalized() + Vector3.UP * 0.012).normalized(), v)
## Un objet part vers le viseur ; bouton maintenu : tout part à la suite.
func lancer_un() -> void:
	tenus = tenus.filter(func(e): return is_instance_valid(e)); if tenus.is_empty(): return
	var c := _but_lancer(); var b = tenus[0]; for e in tenus: if e.global_position.distance_to(c) < b.global_position.distance_to(c): b = e
	tenus.erase(b); _jeter(b, c); _cote = "l" if _cote == "r" else "r"; p._an = ""; p.action("lance_" + _cote, 1.7); Son.joue("lancer", 1, clampf(1.2 - b.masse * 0.01, 0.6, 1.2)); FX.secouer(0.18 + minf(0.5, b.masse * 0.004)); Etat.vibrer(40); FX.distord(b.global_position, b.rayon + 2.0, 0.3)
func lancer() -> void:
	tenus = tenus.filter(func(e): return is_instance_valid(e)); if tenus.is_empty(): return
	var c := _but_lancer(); for e in tenus: _jeter(e, c)
	tenus.clear(); p._an = ""; p.action("lance_r" if _cote == "r" else "lance_l", 1.5); FX.distord(centre() + avant() * 2, 4.0, 0.3); Son.joue("lancer", 1); FX.secouer(0.25); Etat.vibrer(40)
# ---------- Tracer : le temps ralentit, le doigt dessine, le métal suit ----------
func fil_debut() -> bool:
	if trace: fil_fin(PackedVector2Array()); return false
	if not _user("fil"): return false
	trace = true; Engine.time_scale = 0.06; _fil_t = Time.get_ticks_msec(); p.action("tient", 6.0); Son.joue("onde", -6, 0.5); return true
func fil_fin(l: PackedVector2Array) -> void:
	if not trace: return
	trace = false; Engine.time_scale = 1.0; if l.size() < 2: cd["fil"] = 0.6; flux = minf(Etat.flux_max(), flux + COUT["fil"]); return
	tracer_monde(_projeter(l))
## Le tracé à l'écran devient un chemin dans l'espace ; il s'accroche aux ennemis qu'il touche.
func _projeter(l: PackedVector2Array) -> PackedVector3Array:
	var o := PackedVector3Array(); var pr := PackedFloat32Array(); var ac := []; var es := get_world_3d().direct_space_state; var pas := maxi(1, l.size() / 44); var pts := PackedVector2Array()
	for i in range(0, l.size(), pas): pts.append(l[i])
	pts.append(l[-1])
	for q in pts:
		var c = sous(q); var ro := cam.project_ray_origin(q); var rd := cam.project_ray_normal(q); ac.append(c)
		if c: pr.append((c.centre() - ro).length()); continue
		var r := es.intersect_ray(PhysicsRayQueryParameters3D.create(ro, ro + rd * 70, 1)); pr.append(clampf((r["position"] - ro).length() - 1.2 if r else 34.0, 4.0, 60.0))
	for t in 3: for i in range(1, pr.size() - 1): if ac[i] == null: pr[i] = (pr[i - 1] + pr[i] + pr[i + 1]) / 3.0
	for i in pts.size():
		if ac[i]:
			if i == 0 or ac[i] != ac[i - 1]: o.append(ac[i].centre())
		else: o.append(cam.project_ray_origin(pts[i]) + cam.project_ray_normal(pts[i]) * pr[i])
	return o
func sous(q: Vector2) -> Variant:
	var b = null; var dm := 58.0
	for c in Jeu.moi.cibles: if is_instance_valid(c) and c.vivant and c.hostile and not cam.is_position_behind(c.centre()) and c.centre().distance_to(centre()) < 90: var d := cam.unproject_position(c.centre()).distance_to(q); if d < dm: dm = d; b = c
	return b
func tracer_monde(l: PackedVector3Array) -> void:
	if l.is_empty(): return
	var s = null; for e in tenus: if is_instance_valid(e) and e is Engin and e.masse < 30 and (s == null or e.masse < s.masse): s = e
	var de: Vector3 = s.global_position if s else centre() + Vector3.UP * 0.6 + avant(); if not s: FX.gerbe("debris", Jeu.moi.monde.sol(global_position), 0.6)
	l.insert(0, de); Fil.partir(l, s); p._an = ""; p.action("lance_r", 1.4); FX.distord(de, 4.0, 0.35); FX.ralenti(0.9, 0.42); Etat.vibrer(60)
func onde() -> void:
	if not _user("onde"): return
	var R := 13.0 + Etat.niveau * 1.3; Son.joue("onde", 3); FX.anneau(centre(), R, Color(1, 0.55, 0.22), 0.6); FX.anneau(centre(), R * 0.8, Color(1, 0.8, 0.6), 0.45); FX.gerbe("poussiere", global_position, 2.0); FX.eclair_lum(centre(), Color(1, 0.55, 0.2), 9, R * 1.6); FX.secouer(0.55); Etat.vibrer(80); p._an = ""; p.action("onde", 1.0); p._at = 0.16; FX.distord(centre(), R, 0.55); FX.ralenti(0.16, 0.4)
	var j := Jeu.moi; for t in j.tirs.l: if t["camp"] == 1 and t["p"].distance_to(centre()) < R: t["camp"] = 0; t["v"] = (t["p"] - centre()).normalized() * 80; t["vise"] = t["auteur"] if is_instance_valid(t["auteur"]) else null; t["t"] = 0
	for c in j.proches(centre(), R):
		var d: Vector3 = (c.centre() - centre()).normalized(); c.blesser(48 * Etat.degats(), (d + Vector3.UP * 0.5).normalized(), "onde"); if c is Soldat and c.vivant: c.desarmer()
	var nm := 0; for m in j.monde.metaux: if nm < 10 and not m.pris and m.masse < Etat.masse() and m.masse < 20 and m.global_position.distance_to(centre()) < R: m.eveiller(); nm += 1
	for e in j.engins.duplicate(): if is_instance_valid(e) and not e.tenu and not e.hostile and e.global_position.distance_to(centre()) < R and e.masse < Etat.masse() * 3: var d: Vector3 = (e.global_position - centre()).normalized() + Vector3.UP * 0.6; e.ia = ""; e.freeze = false; e.lancer(d.normalized(), 22)
func broyer() -> void:
	if not _user("broyer"): return
	if not tenus.is_empty(): # ce qu'il tient se referme sur soi-même
		p.action("ecrase"); FX.secouer(0.4); Etat.vibrer(90); Etat.gagner(4)
		for e in tenus: if is_instance_valid(e): e.broyer()
		tenus = tenus.filter(func(e): return is_instance_valid(e) and e is Engin); return
	var n := 0; p.action("dechire")
	if prise is Metal and not prise.pris and prise.masse <= Etat.masse() * 1.5 and prise.global_position.distance_to(centre()) < 62: prise.eveiller()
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
	cine(1.9, func(k): return [centre() + _rep(3.4 - 0.6 * k, -1.5 + 1.2 * k, -1.7 + 0.5 * k), centre() + Vector3.UP * (0.15 + 0.4 * k), 54.0 - 8 * k], 0.45); Son.crier("i9")
	velocity.y = 6; FX.distord(centre(), 40, 1.2); p._an = ""; tempete = 9.0; Son.joue("onde", 0, 0.6); Son.joue("tonnerre", 0); FX.secouer(0.6); Etat.vibrer(150)
func _souffle(dt: float) -> void:
	var av := tempete; tempete -= dt; var R := 17.0; var j := Jeu.moi; j.monde.orage = move_toward(j.monde.orage, 0.62, dt * 0.6); Son.boucle("b_tempete", 0.9); FX.secouer(0.16)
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
	cine(1.7, func(k): return [centre() + _rep(-2.6 + 0.8 * k, 2.6 - 0.9 * k, -0.9), centre() + _rep(5.0, -0.4, 2.2 + 2.6 * k), 58.0], 0.55)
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
			Jeu.moi.monde.poser(b, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -80, 0))); bat = null; Etat.gagner(60); return
	Jeu.moi.monde.poser(b, bat["xf"])
func lancer_bat() -> void:
	if bat == null or bat["phase"] == 1 or bat["t"] < 1.8: return
	var b: Dictionary = bat["b"]; var c = cible.centre() if cible and is_instance_valid(cible) else null; var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position + avant() * 30, _point(300), 1)) if c == null else {}; var but: Vector3 = c if c != null else (r["position"] if r else _point(160)); var o: Vector3 = bat["xf"] * Vector3(0, b["h"] * 0.5 / b["sy"], 0); bat["phase"] = 1; bat["t"] = 0.0; bat["but"] = but; bat["v"] = (but - o).normalized() * 62 + Vector3.UP * (but - o).length() / 62 * 4.5
	p._an = ""; p.action("abat", 2.0, true); p._at = 0.8; FX.distord(centre(), 14, 0.6); Son.joue("lancer", 4, 0.6); Son.crier(["i3", "i6"][randi() % 2])
func meteore() -> void:
	if not Etat.a("meteore"): _user("meteore"); return
	var c: Vector3 = cible.centre() if cible and is_instance_valid(cible) else Vector3.INF
	if c == Vector3.INF: var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, _point(300), 1)); c = r["position"] if r else _point(110)
	if not _user("meteore"): return
	cine(1.5, func(k): return [centre() + _rep(3.0 - 0.5 * k, 1.5 - 0.5 * k, -1.15 + 0.25 * k), centre() + Vector3.UP * (0.45 + 0.45 * k), 52.0], 0.7); Jeu.moi.meteore(c); p._an = ""; p.action("appelle", 0.8, true)
func bouclier_choc(q: Vector3) -> void: _taper = 1.0; _dome.material_override.set_shader_parameter("impact", _dome.to_local(q))
func blesser(deg: float, _dir := Vector3.ZERO, src := "") -> void:
	if invul > 0 or pv <= 0 or not actif: return
	if bouclier > 0.5 and src != "rayon": deg *= 0.45
	pv -= deg * Jeu.moi.dif_deg(); _dernier = 0; p.choc(minf(1, deg / 25)); FX.secouer(minf(0.6, deg * 0.018)); Jeu.moi.hud.douleur(deg); if deg > 6: Etat.vibrer(25)
	if pv <= 0: pv = 0; tomber()
func tomber() -> void:
	for e in tenus: if is_instance_valid(e): e.lacher()
	tenus.clear(); effort = {}; trace = false; Engine.time_scale = 1.0 if Engine.time_scale < 0.2 else Engine.time_scale; tempete = 0; veut_bouclier = false; bouclier = 0; vol = false; pique = false; turbo = 0; p.mourir(); Son.couper_boucles(); mort.emit()
func relever(pos: Vector3) -> void: global_position = pos; velocity = Vector3.ZERO; pv = Etat.vie_max(); flux = Etat.flux_max(); p.mode = "sol"; p.clip = ""; vol = false; invul = 3.0; cd.clear()

func _process(dt: float) -> void:
	_ang += dt; var c := centre(); _taper = maxf(0, _taper - dt * 3)
	# Éclats en orbite
	var n := 0 if modele == "evade" and Etat.xp < 20 else mini(16, 5 + Etat.niveau); if not visible or sans_eclats or not _cine.is_empty() or not (tient_eclats or (cible and is_instance_valid(cible)) or bouclier > 0.3): n = 0
	if not _cine.is_empty(): _nbe = 0.0 # rien ne passe devant l'objectif pendant un plan
	_nbe = move_toward(_nbe, n, dt * 22); n = int(_nbe)
	for i in n:
		var a := i * 2.39996 + _ang * (0.9 + (i % 3) * 0.25); var r := 0.95 + (i % 5) * 0.13; var y := sin(i * 1.7 + _ang * 0.8) * 0.55 - 0.15; var o := c + Vector3(cos(a) * r, y - 0.1, sin(a) * r); _mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_ang + i, a, i)).scaled(Vector3.ONE * (0.20 + 0.06 * (i % 4))), o))
	_mm.visible_instance_count = n
	if bouclier > 0.02:
		_dome.visible = true; _dome.material_override.set_shader_parameter("k", bouclier); _dome.material_override.set_shader_parameter("choc", _taper); var f := avant(); var b := Basis.looking_at(f, Vector3.UP); _plaques.visible_instance_count = 9
		for i in 9: var u := (i + 0.5) / 9.0; var ph := i * 2.39996 + _ang * 1.3; var th := acos(1.0 - u * 0.95); var d := b * Vector3(sin(th) * cos(ph), sin(th) * sin(ph), -cos(th)); _plaques.set_instance_transform(i, Transform3D(Basis.looking_at(d.cross(b.y if absf(d.dot(b.y)) < 0.9 else b.x).rotated(d, 0.5 + 0.25 * sin(_ang + i)), d) * Basis.from_scale(Vector3(0.62, 0.5, 0.34) * bouclier), c + d * lerpf(0.8, 2.25, bouclier)))
	else: _dome.visible = false; _plaques.visible_instance_count = 0
	if tempete > 0 or _debris.visible_instance_count > 0:
		var k := smoothstep(0, 1.5, 9.0 - tempete) * smoothstep(0, 1.2, tempete); _debris.visible_instance_count = 150 if tempete > 0 else 0
		if tempete > 0: for i in 150: var h := fmod(i * 0.137 + _ang * 0.12 * (1 + i % 3), 1.0); var a := i * 2.4 + _ang * (2.6 - h * 0.9); var r := (5.0 + 13.0 * pow(h, 0.7) + (i % 7) * 0.5) * (0.4 + 0.6 * k); var o := global_position + Vector3(cos(a) * r, h * 26 - 0.5, sin(a) * r); _debris.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_ang * 4 + i, a, i)).scaled(Vector3.ONE * (0.45 + (i % 5) * 0.32) * k), o))
	if tempete <= 0 and Jeu.moi.monde.orage > 0 and not Jeu.moi.orage_force: Jeu.moi.monde.orage = move_toward(Jeu.moi.monde.orage, 0, dt * 0.2)
	champ_.f = p.puiss if visible and pv > 0 else 0.0; champ_.suivre(c, dt)
	if suivi: _camera(dt); _jouer_cine(dt)
## Plan de coupe : f(k, dt) → [position, regard, focale]. Le jeu continue, au ralenti ; le geste reste lisible.
func cine(d: float, f: Callable, lent := 0.4) -> void:
	if not Etat.opt["cinema"] or not suivi or not actif or not _cine.is_empty() or Jeu.moi.fige_qualite and not OS.has_environment("CINE"): return
	_cine = {"t": 0.0, "d": d, "f": f, "l": lent}; Jeu.moi.hud.bandes(true); Jeu.moi.hud.discret = true; if Engine.time_scale == Jeu.moi._ech: Engine.time_scale = lent * Jeu.moi._ech
func _jouer_cine(dt: float) -> void:
	if _cine.is_empty():
		if _cfin > 0: _cfin = maxf(0, _cfin - dt * 2.6); cam.global_transform = cam.global_transform.interpolate_with(_cxf, smoothstep(0, 1, _cfin))
		return
	var r := dt / maxf(Engine.time_scale, 0.01) * Jeu.moi._ech; _cine["t"] += r; var k := clampf(_cine["t"] / _cine["d"], 0, 1); var q: Array = _cine["f"].call(k); var es := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(centre(), q[0], 1)); var po: Vector3 = q[0]; if es: po = es["position"] + (centre() - po).normalized() * 0.3
	po.y = maxf(po.y, Jeu.moi.monde.h(po.x, po.z) + 0.25); var s := Jeu.moi.fx.secousse * 0.05; cam.global_position = po + Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s)); cam.look_at(q[1], Vector3.UP); cam.fov = q[2]; p.visible = true
	if k >= 1 or pv <= 0 or not actif: finir_cine()
func finir_cine() -> void:
	if _cine.is_empty(): return
	if Engine.time_scale == _cine["l"] * Jeu.moi._ech: Engine.time_scale = Jeu.moi._ech
	_cine = {}; _cfin = 1.0; _cxf = cam.global_transform; Jeu.moi.hud.discret = false; if actif: Jeu.moi.hud.bandes(false)
## Repère du plan : avant, droite, haut par rapport au regard.
func _rep(a: float, d: float, h: float) -> Vector3: return Vector3(-sin(lacet), 0, -cos(lacet)) * a + Vector3(cos(lacet), 0, -sin(lacet)) * d + Vector3.UP * h
const EPAULES := [Vector2(0.52, 0), Vector2(-0.62, 0), Vector2(-1.5, 0.3), Vector2(1.5, 0.3), Vector2(0, 1.5)]
## Part du trajet joueur-caméra sans mur, en gardant 35 cm de marge.
func _libre(de: Vector3, a: Vector3) -> float:
	var v := a - de; var L := maxf(v.length(), 0.01); var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, a + v / L * 0.35, 33)); return 1.0 if r.is_empty() else clampf((de.distance_to(r["position"]) - 0.35) / L, 0.05, 1.0)
func _camera(dt: float) -> void:
	tangage = clampf(tangage, -1.25, 1.1); var a := avant(); var d := Vector3(cos(lacet), 0, -sin(lacet)); var gros := minf(3.0, tenus.size() * 0.35); for e in tenus: if is_instance_valid(e): gros = maxf(gros, e.rayon)
	var but := (3.7 if vol else 3.0) + minf(velocity.length() * (0.012 if vol else 0.05), 0.8) + gros * 0.75 + (12.0 if bat else 0.0) + (6.5 if tempete > 0 else 0.0); _dist = lerpf(_dist, but, 1 - exp(-3.5 * dt)); var o := global_position + Vector3.UP * (1.62 if not vol else 1.62 + 0.45 * p._al) - d * (0.30 * p.roulis if vol else 0.0); var tt := global_position + Vector3.UP * 1.6
	# Près d'un mur, la caméra change d'épaule ou monte pour garder du recul. L'angle de vue, lui, ne bouge pas.
	var mieux := -1.0; var ep := EPAULES[0]
	for e in EPAULES:
		var L := _libre(tt, o + d * e.x + Vector3.UP * (0.12 + e.y) - a * _dist); if L > mieux + 0.12: mieux = L; ep = e
		if L > 0.98: break
	_ep = _ep.lerp(ep, 1 - exp(-7 * dt)); var q := o + d * _ep.x + Vector3.UP * (0.12 + _ep.y) - a * _dist; var lb := _libre(tt, q); if lb < 1.0: q = tt.lerp(q, lb)
	if not vol and velocity.length() > 5 and is_on_floor(): q += d * sin(_tt * 9.0) * 0.018 + Vector3.UP * absf(sin(_tt * 9.0)) * 0.03
	var hs := Jeu.moi.monde.h(q.x, q.z) + 0.3; q.y = maxf(q.y, hs); q.y = maxf(q.y, 0.7); cam.global_position = q; cam.look_at(q + a, Vector3.UP); var s := pow(Jeu.moi.fx.secousse, 1.6); var T := _tt * 31; cam.rotation += Vector3(sin(T * 1.3) + sin(T * 2.9), sin(T * 1.7 + 1) + sin(T * 3.1), sin(T * 1.1)) * 0.018 * s; _rc = lerpf(_rc, p._rx * 0.30 if vol else 0.0, 1 - exp(-4 * dt)); _hc = maxf(0, _hc - dt * 1.4); cam.rotate_object_local(Vector3.BACK, _rc); cam.fov = lerpf(cam.fov, fov + clampf(velocity.length() * 0.28, 0, 16) * (1.0 if vol else 0.4) + 5.0 * smoothstep(0.5, 1.0, turbo) + 12.0 * _hc + (8 if _des > 0 else 0), 1 - exp(-6 * dt)); p.visible = cam.global_position.distance_to(global_position + Vector3.UP * 1.4) > 0.9
