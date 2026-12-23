class_name Engin extends RigidBody3D
## Tout ce qui est en métal et se déplace : trafic, blindés, chars, hélicoptères, drones, conteneurs. Piloté, puis saisi, broyé, lancé.
const T := {
	"voiture": {"m": 1.4, "pv": 90.0, "b": Vector3(1.9, 1.4, 4.4), "xp": 3, "n": "voiture"}, "camion": {"m": 8.0, "pv": 220.0, "b": Vector3(2.3, 3.0, 7.4), "xp": 8, "n": "camion"}, "bus": {"m": 11.0, "pv": 260.0, "b": Vector3(2.4, 3.1, 11.0), "xp": 10, "n": "bus"},
	"container": {"m": 4.0, "pv": 300.0, "b": Vector3(2.4, 2.5, 6.0), "xp": 2, "n": "conteneur"}, "eclat": {"m": 0.25, "pv": 9999.0, "b": Vector3(1.1, 0.7, 1.4), "xp": 0, "n": "ferraille"},
	"drone": {"m": 0.12, "pv": 45.0, "b": Vector3(1.7, 0.5, 1.5), "xp": 14, "n": "drone"}, "blinde": {"m": 12.0, "pv": 330.0, "b": Vector3(2.5, 2.0, 6.0), "xp": 45, "n": "blindé"}, "char": {"m": 48.0, "pv": 850.0, "b": Vector3(3.7, 2.3, 6.8), "xp": 95, "n": "char"}, "helico": {"m": 5.0, "pv": 360.0, "b": Vector3(2.2, 2.4, 8.0), "xp": 75, "n": "hélicoptère"}, "wagon": {"m": 24.0, "pv": 500.0, "b": Vector3(2.8, 4.0, 9.4), "xp": 10, "n": "wagon"},
	"lampadaire": {"m": 0.35, "pv": 60.0, "b": Vector3(0.5, 7.2, 1.2), "xp": 1, "n": "lampadaire"}, "grue": {"m": 900.0, "pv": 3000.0, "b": Vector3(5.0, 41.0, 20.0), "xp": 60, "n": "grue portuaire"}, "navire": {"m": 6500.0, "pv": 9000.0, "b": Vector3(22.0, 37.0, 118.0), "xp": 200, "n": "cargo"},
	"cuve": {"m": 60.0, "pv": 900.0, "b": Vector3(13.0, 13.5, 13.0), "xp": 25, "n": "cuve"}, "halle": {"m": 320.0, "pv": 2500.0, "b": Vector3(26.0, 13.4, 44.0), "xp": 40, "n": "hangar"}, "cheminee": {"m": 240.0, "pv": 2000.0, "b": Vector3(7.0, 46.0, 7.0), "xp": 30, "n": "cheminée d'acier"}, "loco": {"m": 85.0, "pv": 1500.0, "b": Vector3(2.9, 4.4, 10.2), "xp": 25, "n": "locomotive"},
	"kiosque": {"m": 1.9, "pv": 160.0, "b": Vector3(3.2, 3.6, 3.2), "xp": 2, "n": "kiosque"}, "banc": {"m": 0.09, "pv": 40.0, "b": Vector3(1.8, 0.9, 0.7), "xp": 1, "n": "banc"}, "poubelle": {"m": 0.05, "pv": 40.0, "b": Vector3(0.6, 1.1, 0.6), "xp": 1, "n": "corbeille"}, "borne": {"m": 0.18, "pv": 60.0, "b": Vector3(0.5, 0.95, 0.5), "xp": 1, "n": "borne d'incendie"}, "feu_rouge": {"m": 0.28, "pv": 60.0, "b": Vector3(0.5, 5.4, 1.6), "xp": 1, "n": "feu tricolore"},
	"pylone": {"m": 9.0, "pv": 500.0, "b": Vector3(5.0, 29.5, 5.0), "xp": 14, "n": "pylône électrique"}, "eolienne": {"m": 160.0, "pv": 2200.0, "b": Vector3(4.0, 51.0, 7.0), "xp": 45, "n": "éolienne"}, "pompe": {"m": 14.0, "pv": 500.0, "b": Vector3(2.2, 5.0, 8.8), "xp": 14, "n": "chevalet de pompage"}, "chateau_eau": {"m": 45.0, "pv": 900.0, "b": Vector3(8.0, 23.0, 8.0), "xp": 25, "n": "château d'eau"},
	"silo": {"m": 6.0, "pv": 400.0, "b": Vector3(5.6, 12.9, 5.6), "xp": 10, "n": "silo"}, "tracteur": {"m": 3.2, "pv": 160.0, "b": Vector3(2.3, 2.7, 4.6), "xp": 5, "n": "tracteur"}, "bidon": {"m": 0.02, "pv": 40.0, "b": Vector3(0.6, 0.9, 0.6), "xp": 1, "n": "bidon"}, "tuyaux": {"m": 2.2, "pv": 260.0, "b": Vector3(1.9, 1.7, 6.0), "xp": 4, "n": "tubes d'acier"},
	"abribus": {"m": 0.6, "pv": 90.0, "b": Vector3(4.2, 2.6, 1.7), "xp": 1, "n": "abribus"}, "mat_drapeau": {"m": 0.15, "pv": 60.0, "b": Vector3(0.6, 13.0, 0.6), "xp": 1, "n": "mât"}, "voilier": {"m": 4.0, "pv": 180.0, "b": Vector3(2.6, 11.5, 8.6), "xp": 8, "n": "voilier"}, "glissiere": {"m": 0.12, "pv": 60.0, "b": Vector3(4.0, 0.8, 0.3), "xp": 1, "n": "glissière"}}
var genre := "voiture"
var masse := 1.4
var pv := 90.0
var pvm := 90.0
var ia := ""
var vivant := true
var hostile := false
var rayon := 1.6
var couleur := Color(0.6, 0.6, 0.6)
var tenu := false
var but := Vector3.ZERO
var lance := 0.0
var boule := false
var epave := false
var route := []
var ri := 0
var vit := 0.0
var cap := 0.0
var ech := 1.0
var lourd := 0.0            # part de la force d'Iskar que l'objet réclame
var charge := 0.0           # foudre absorbée
var _corps: Node3D
var _mats := []
var _tour: Node3D
var _rot: Node3D
var _c := 0.0
var _raf := 0
var _tt := 0.0
var _orb := 1.0
var _av := Vector3.ZERO
var _fin := -1.0
var _bloque := 0.0

static func creer(g: String, pos: Vector3, rot := 0.0, ia_ := "", col := Color(0, 0, 0, 0)) -> Engin:
	var e := Engin.new(); e.genre = g; e.ia = ia_; e.position = pos; e.rotation.y = rot; e.cap = rot; e.couleur = col if col.a > 0 else [Color(0.55, 0.08, 0.06), Color(0.05, 0.12, 0.26), Color(0.62, 0.62, 0.64), Color(0.07, 0.07, 0.08), Color(0.24, 0.26, 0.28), Color(0.55, 0.42, 0.22), Color(0.10, 0.24, 0.18)][randi() % 7]; return e
func _ready() -> void:
	var t: Dictionary = T[genre]; masse = t["m"] * pow(ech, 3); pv = t["pv"]; pvm = pv; hostile = ia in ["blinde", "char", "helico", "drone"]; rayon = maxf(t["b"].x, t["b"].z) * 0.42 * ech; if t["b"].y > 4 * t["b"].x and t["b"].y < 10: rayon = 1.6
	mass = clampf(masse * 1000.0, 120.0, 60000.0)
	if hostile: couleur = Color(0.62, 0.62, 0.60); pv *= 1.0 + 0.09 * (Etat.niveau - 1); pvm = pv
	_corps = Node3D.new(); add_child(_corps); _corps.scale = Vector3.ONE * ech; _corps.position.y = -t["b"].y * ech / 2 if genre != "drone" else 0.0; if genre == "navire": _corps.position.y += 5.0
	_piece(genre if genre != "eclat" else "tas", _corps)
	if genre == "blinde": _tour = Node3D.new(); _tour.position = Vector3(0, 1.72, 0.3); _corps.add_child(_tour); _piece("tourelle", _tour)
	if genre == "char": _tour = Node3D.new(); _tour.position = Vector3(0, 0, 0); _corps.add_child(_tour); _piece("tchar", _tour)
	if genre == "eolienne": _rot = Node3D.new(); _rot.position = Vector3(0, 49.4, -1.9); _corps.add_child(_rot); _piece("pales", _rot)
	if genre == "pompe": var bl := Node3D.new(); bl.position = Vector3(0, 4.95, 0); _corps.add_child(bl); _piece("balancier", bl)
	if genre == "helico": _rot = Node3D.new(); _rot.position = Vector3(0, 3.35, 0); _corps.add_child(_rot); _piece("rotor", _rot)
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = t["b"] * ech; c.shape = b; add_child(c); collision_layer = 4; collision_mask = 1 | 4; continuous_cd = rayon < 8; contact_monitor = false; max_contacts_reported = 4; can_sleep = true; linear_damp = 0.15; angular_damp = 0.8
	var pm := PhysicsMaterial.new(); pm.friction = 0.8; pm.bounce = 0.08; physics_material_override = pm; freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; body_entered.connect(_contact)
	freeze = ia != ""; _c = randf_range(1.0, 3.0); _orb = -1.0 if randf() < 0.5 else 1.0; _tt = randf() * 9
	Jeu.moi.engins.append(self); if hostile: Jeu.moi.cibles.append(self)
func _piece(n: String, p: Node3D) -> void:
	if n == "tas":
		for i in 5: var o := Objets.noeud("eclat", Color(0.5, 0.5, 0.5)); o.material_override = o.material_override.duplicate(); o.scale = Vector3(4.2, 5.0, 2.6); o.rotation = Vector3(randf() * 6, randf() * 6, randf() * 6); o.position = Vector3(randf_range(-0.3, 0.3), 0.35 + randf_range(-0.2, 0.2), randf_range(-0.35, 0.35)); p.add_child(o); _mats.append(o.material_override)
		return
	var o := Objets.noeud(n, couleur, 420.0 if genre != "helico" else 700.0); o.material_override = o.material_override.duplicate(); for l in o.get_children(): l.material_override = o.material_override
	p.add_child(o); _mats.append(o.material_override)
func centre() -> Vector3: return global_position
func nom_() -> String: return T[genre]["n"]
func texte_masse() -> String: return texte_t(masse)
static func texte_t(m: float) -> String: return "%d kg" % int(round(m * 100) * 10) if m < 1 else (("%.1f t" % m).replace(".", ",") if m < 10 else ("%d t" % int(m) if m < 1000 else "%d %03d t" % [int(m) / 1000, int(m) % 1000]))
func _emprise(k: float) -> void: for m in _mats: m.set_shader_parameter("emprise", k)

var lanceur = null           # Nox, quand c'est elle qui l'a jeté
func saisir() -> void:
	if hostile and vivant: vivant = false; _compter()
	ia = ""; tenu = true; freeze = false; gravity_scale = 0.0; collision_layer = 0; collision_mask = 0 if rayon > 3.2 else 1; lance = 0; sleeping = false; can_sleep = false; _fin = -1; _emprise(0.35); lourd = clampf(masse / Etat.masse(), 0, 1.6); linear_velocity = Vector3.UP * 4; angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	Son.la("saisir", global_position, 0, clampf(1.3 - masse * 0.02, 0.6, 1.3))
func lancer(dir: Vector3, v: float) -> void:
	tenu = false; gravity_scale = 0.35; linear_velocity = dir * v; angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5)); lance = 2.4; contact_monitor = true; collision_layer = 4; collision_mask = 1; _emprise(0.8); _av = linear_velocity
func lacher() -> void: tenu = false; gravity_scale = 1.0; collision_layer = 4; collision_mask = 5; can_sleep = true; _emprise(0.0); _fin = 14.0
func broyer() -> void:
	if boule: return
	boule = true; if hostile and vivant: vivant = false; _compter()
	ia = ""; freeze = false; epave = true; for m in _mats: m.set_shader_parameter("peinture", couleur * 0.35)
	var s: Vector3 = T[genre]["b"]; var k := pow(s.x * s.y * s.z, 0.333) * 0.62; var tw := create_tween(); tw.set_trans(Tween.TRANS_QUART); tw.tween_property(_corps, "scale", Vector3(k / s.x * 1.35, k / s.y * 1.25, k / s.z * 1.35), 0.45); tw.parallel().tween_property(_corps, "position:y", -k * 0.6, 0.45); tw.parallel().tween_property(_corps, "rotation", Vector3(0.5, 0.9, 0.35), 0.45)
	(get_child(1).shape as BoxShape3D).size = Vector3.ONE * k * 1.3; Son.la("broyer", global_position, 4); FX.gerbe("etincelles", global_position, 1.6); FX.gerbe("debris", global_position, 0.8); FX.secouer(0.35, global_position)
## La machine se démonte entièrement ; ses pièces deviennent des projectiles.
func demonter() -> void:
	if hostile and vivant: vivant = false; _compter()
	vivant = false; ia = ""; tenu = false; Son.la("broyer", global_position, 5, 0.85); Son.la("lourd", global_position, 0, 0.8); FX.gerbe("poussiere", global_position, 1.6); Demontage.de(self); retirer()
func _compter() -> void:
	Etat.gagner(T[genre]["xp"]); Jeu.moi.abattu(self); if genre != "drone": Etat.bilan["blindes"] += 1
func blesser(deg: float, dir: Vector3, src := "") -> void:
	if epave or tenu: return
	pv -= deg * (0.45 if src == "eclat" and genre in ["char", "blinde"] else 1.0)
	if ia == "trafic": Jeu.moi.chaleur(1.0)
	if pv <= 0: exploser(dir)
func exploser(dir := Vector3.UP) -> void:
	if epave: return
	epave = true; if vivant and hostile: _compter()
	vivant = false; ia = ""; freeze = false; gravity_scale = 1.0; can_sleep = true; collision_mask = 5; set_deferred("contact_monitor", false); tenu = false; _emprise(0)
	for m in _mats: m.set_shader_parameter("peinture", Color(0.05, 0.05, 0.05)); m.set_shader_parameter("lueur", 0.0)
	if genre != "eclat": FX.explosion(global_position, clampf(3.0 + pow(masse, 0.4) * 1.6, 3, 10)); Jeu.moi.zone(global_position, 6.5, 70.0 + masse * 2, 0)
	linear_velocity = dir * 6 + Vector3.UP * 7; angular_velocity = Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3)); _fin = 12.0
func _contact(b: Node) -> void:
	if lance <= 0 or b == Jeu.moi.joueur: return
	impact(b)
## Une masse jetée par Nox arrive sur lui : bouclier levé, il l'attrape au vol.
func _sur_joueur(jo: Joueur) -> void:
	lanceur = null; if jo.bouclier > 0.5 and jo.tenus.size() < jo.capacite(): lance = 0; saisir(); jo.tenus.append(self); jo.bouclier_choc(global_position); jo.message.emit("Attrapé : renvoie-le-lui"); FX.distord(global_position, rayon * 2 + 1, 0.4); FX.ralenti(0.35, 0.35); FX.secouer(0.5); Son.la("saisir", global_position, 4, 0.8); Etat.vibrer(120); return
	jo.blesser(18.0 + 5.0 * pow(masse, 0.4), _av.normalized(), "choc"); jo.velocity += _av.normalized() * 14 + Vector3.UP * 5; exploser(_av.normalized())
func impact(b) -> void:
	lanceur = null
	var v := maxf(_av.length(), linear_velocity.length()); if v < 9: return
	var deg := 80.0 * pow(masse, 0.42) * (v / 42.0) * Etat.degats() * (1.5 if boule else 1.0) * (1.7 if charge > 0 else 1.0); var p := global_position; var d := _av.normalized()
	if is_instance_valid(b) and b.has_method("blesser") and not (b is Joueur): b.blesser(deg, d, "masse")
	if b is Node and b.has_meta("bat"): Jeu.moi.choc_immeuble(b.get_meta("bat"), deg * 0.7, p)
	Jeu.moi.zone(p, 3.0 + pow(masse, 0.36) * 1.5, deg * 0.55, 0, b); lance = 0; _fin = 10.0 if masse < 100 else 45.0; collision_mask = 5; gravity_scale = 1.0; can_sleep = true; _emprise(0.0)
	Son.la("lourd" if masse > 1 else "impact", p, 5, clampf(1.25 - masse * 0.012, 0.55, 1.2)); FX.gerbe("etincelles", p, 1.0 + pow(masse, 0.3) * 0.4); FX.gerbe("poussiere", p, 1.0 + pow(masse, 0.3) * 0.35); FX.anneau(p, 4 + pow(masse, 0.4) * 2, Color(1, 0.7, 0.45), 0.4, -d); FX.secouer(0.2 + minf(0.5, pow(masse, 0.35) * 0.12), p)
	if charge > 0: FX.gerbe("lumiere", p, 1.6, Color(0.5, 0.7, 1)); charge = 0
	linear_velocity *= 0.25
	if genre in ["voiture", "camion", "bus", "helico", "char", "blinde"] and not epave: exploser(d)
func _physics_process(dt: float) -> void:
	if global_position.y < -14 or not global_position.is_finite(): retirer(); return
	if _fin > 0: _fin -= dt; if _fin <= 0: retirer(); return
	if tenu:
		var d := but - global_position; linear_velocity = linear_velocity.lerp((d * lerpf(7.0, 2.4, minf(1, lourd))).limit_length(90), 1 - exp(-lerpf(9.0, 2.6, minf(1, lourd)) * dt)); angular_velocity = angular_velocity.lerp(Vector3(0.25, 0.7, 0.15) * (1.0 if rayon < 6 else 0.15), 1 - exp(-1.5 * dt))
		if charge > 0 and randf() < 0.2: FX.trait_(global_position, global_position + Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)), Color(0.5, 0.7, 1), 0.07, 0.08, 0.3)
		return
	if lance > 0:
		lance -= dt; var v := linear_velocity; _av = v
		if lanceur != null:
			var jo := Jeu.moi.joueur; var cj := jo.centre(); var sj := v * dt; var kj := clampf((cj - global_position).dot(sj) / maxf(sj.length_squared(), 0.001), 0, 1)
			if (global_position + sj * kj).distance_to(cj) < rayon * 0.8 + 1.0 and jo.pv > 0: _sur_joueur(jo); return
		elif v.length() > 9:
			for c in Jeu.moi.cibles:
				if not is_instance_valid(c) or c == self or not c.vivant: continue
				var cc: Vector3 = c.centre(); var seg := v * dt; var k := clampf((cc - global_position).dot(seg) / maxf(seg.length_squared(), 0.001), 0, 1)
				if (global_position + seg * k).distance_to(cc) < c.rayon + rayon * 0.8: impact(c); return
		if lance <= 0: lacher()
		return
	if ia == "": return
	_piloter(dt)
func retirer() -> void:
	if vivant and hostile: vivant = false; Jeu.moi.abattu(self)
	Jeu.moi.engins.erase(self); Jeu.moi.cibles.erase(self); queue_free()

func _piloter(dt: float) -> void:
	var j := Jeu.moi; var m := j.monde; var p := global_position; var cj := j.joueur.centre(); var ec := cj - p; var plat := Vector2(ec.x, ec.z).length(); _tt += dt; _c -= dt
	if p.distance_to(cj) > (300.0 if ia == "trafic" else 340.0): retirer(); return
	var by: float = T[genre]["b"].y / 2
	match ia:
		"trafic":
			if ri >= route.size(): retirer(); return
			var b: Vector2 = route[ri]; var v := b - Vector2(p.x, p.z); if v.length() < 4.0: ri += 1; return
			var vm := 12.0; var av := Vector3(-sin(cap), 0, -cos(cap))
			for e in j.engins: if e != self and is_instance_valid(e) and (e.global_position - p).dot(av) > 0 and (e.global_position - p).dot(av) < 10 + vit * 0.6 and absf((e.global_position - p).cross(av).y) < 1.9: vm = 0.0; break
			if vm > 0 and j.alerte > 1 and plat < 70: vm = 20.0
			if vm == 0:
				_bloque += dt; if _bloque > 9: retirer(); return
			else: _bloque = 0
			vit = move_toward(vit, vm, dt * (7 if vm > vit else 16)); cap = rotate_toward(cap, atan2(-v.x, -v.y), dt * (0.6 + vit * 0.16)); _sol(p + Vector3(-sin(cap), 0, -cos(cap)) * vit * dt, by, dt)
		"blinde", "char":
			var voulu := 34.0 if ia == "blinde" else 48.0; var dirv := atan2(-ec.x, -ec.z); var vm := (9.0 if ia == "blinde" else 5.0)
			if plat < voulu: dirv += PI / 2 * _orb; vm *= 0.55
			if plat < voulu * 0.45: dirv = atan2(ec.x, ec.z)
			if _bloque > 0: _bloque -= dt; dirv = cap + 1.3 * _orb
			elif Engine.get_physics_frames() % 6 == 0:
				var av := Vector3(-sin(cap), 0, -cos(cap)); var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.UP * 0.8 + av * 9.0, 1)); if r and r["normal"].y < 0.5: _bloque = 1.6; if randf() < 0.4: _orb = -_orb
			vit = move_toward(vit, vm, dt * 5); cap = rotate_toward(cap, dirv, dt * 0.95); _sol(p + Vector3(-sin(cap), 0, -cos(cap)) * vit * dt, by, dt)
			var loc := _corps.global_transform.affine_inverse() * cj; _tour.rotation.y = rotate_toward(_tour.rotation.y, atan2(-loc.x, -loc.z), dt * 1.9)
			var ax := -_tour.global_basis.z; var bouche := _tour.global_position + ax * (2.3 if ia == "blinde" else 5.6) + Vector3.UP * (0.35 if ia == "blinde" else 1.85)
			if _c <= 0 and plat < 130 and _voit(bouche, cj):
				if ia == "blinde":
					j.tirs.tirer("balle", bouche, cj - bouche + _ecart(1.3), 5.0 + Etat.niveau * 0.8, 1, null, self); Son.la("tir", bouche, 1, 0.75); FX.gerbe("etincelles", bouche, 0.25); _raf += 1; _c = 0.11; if _raf > 6: _raf = 0; _c = randf_range(1.6, 2.8)
				else:
					j.tirs.tirer("obus", bouche, cj - bouche + _ecart(1.6), 30.0 + Etat.niveau * 3.0, 1, null, self); Son.la("canon", bouche, 5); FX.gerbe("feu", bouche, 0.5); FX.gerbe("poussiere", bouche, 0.9); FX.secouer(0.25, bouche); _c = randf_range(3.6, 5.2)
		"helico", "drone":
			var he := ia == "helico"; var R := 46.0 if he else 15.0; var a := _tt * (0.24 if he else 0.55) * _orb; var but2 := cj + Vector3(cos(a) * R, (20.0 if he else 6.0) + sin(_tt * 0.7) * 2.5, sin(a) * R); but2.y = maxf(but2.y, m.h(but2.x, but2.z) + (16 if he else 4)); var v := (but2 - p); _av = _av.lerp(v.limit_length(20.0 if he else 13.0), 1 - exp(-1.3 * dt)); var np := p + _av * dt
			if Engine.get_physics_frames() % 5 == 0 and _av.length() > 1: var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + _av.normalized() * 14.0, 1)); if r: _av += Vector3.UP * 11 + r["normal"] * 8
			cap = rotate_toward(cap, atan2(-ec.x, -ec.z), dt * 1.6); var bb := Basis(Vector3.UP, cap); var lo := bb.inverse() * _av; global_transform = Transform3D(bb * Basis(Vector3.RIGHT, clampf(lo.z * 0.022, -0.4, 0.4)) * Basis(Vector3.FORWARD, clampf(lo.x * 0.03, -0.45, 0.45)), np)
			if _rot: _rot.rotation.y += dt * 26
			if _c <= 0 and p.distance_to(cj) < (120.0 if he else 45.0) and _voit(p, cj):
				var o := p - global_basis.z * (3.4 if he else 0.8) - Vector3.UP * 0.6
				if he and _raf % 9 == 0 and _raf > 0: for s in [-1, 1]: j.tirs.tirer("roquette", p + global_basis.x * s * 2.0, cj - p + _ecart(2), 20.0 + Etat.niveau * 2.2, 1, null, self); Son.la("roquette", p, 3)
				else: j.tirs.tirer("balle", o, cj - o + _ecart(1.6), 4.0 + Etat.niveau * 0.6, 1, null, self); Son.la("tir", o, -2, 1.1 if not he else 0.85)
				_raf += 1; _c = 0.12; if _raf % 9 == 0: _c = randf_range(1.8, 3.0) if not he else 1.3
				if _raf % 9 == 1 and _raf > 1: _c = randf_range(1.6, 2.6)
func _ecart(k: float) -> Vector3: var q := k * (1.6 - 0.05 * Etat.niveau); return Vector3(randf_range(-q, q), randf_range(-q * 0.6, q * 0.6), randf_range(-q, q))
func _voit(a: Vector3, b: Vector3) -> bool: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
func _sol(p: Vector3, by: float, dt: float) -> void:
	var m := Jeu.moi.monde; var y := m.h(p.x, p.z); if y < 0.4: cap += dt * 3; return
	var n := m.normale(p.x, p.z); var av := Vector3(-sin(cap), 0, -cos(cap)); var b := Basis.looking_at((av - n * av.dot(n)).normalized(), n); var q := global_basis.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), 1 - exp(-9 * dt)); global_transform = Transform3D(Basis(q), Vector3(p.x, y + by + 0.02, p.z))
