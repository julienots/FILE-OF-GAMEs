extends CharacterBody3D
## La poule qu'on joue. Commandes posées par le HUD (ou le robot de test) : commande, course, saut.
signal picore(point: Vector3)
signal gratte(point: Vector3)
signal pose
signal envole
signal atterrit(choc: float)
signal foule_sol(p: Vector3)          # une patte de géante s’abat
const Corps = preload("res://scripts/poule_corps.gd")
var jeu: Node3D
var corps: Node3D
var age := ""
var commande := Vector2.ZERO          # x droite, y avant, dans le repère de la caméra
var course := false
var saut := false                     # bouton tenu
var bloquee := false                  # film, pose tenue
var ech := 1.0
var cap := 0.0                        # orientation
var geste := ""                       # pose tenue en cours
var _fin := 0.0
var _cible = null                     # grain visé
var _batt := 0.0
# --- Vol
var ailes := 0.0                      # secondes de battements d’affilée ; 0 : elle ne sait pas voler
var ech_vue := 1.0: set = _grossit      # au cinéma : le corps gonfle, pas les collisions
func _grossit(x: float) -> void: ech_vue = x; if corps: corps.scale = Vector3.ONE * (ech / corps.ech) * x
var souffle := 0.0                    # ce qu’il en reste
var en_vol := false
var vol_t := 0.0                      # durée du vol en cours
var plafond := 160.0                  # altitude permise
var limites := Rect2(-360, -360, 720, 720)     # au-delà, elle vire toute seule
var _coince := 0.0
var _forme: CapsuleShape3D
var _col: CollisionShape3D
var _surface := "terre"
var machoire := 0.0                   # 0 fermée, 1 surgie
var ventre := 0.0                     # après un repas : le jabot gonfle
var lente := 1.0

func _ready() -> void:
	collision_layer = 2; collision_mask = 1; floor_max_angle = deg_to_rad(56); floor_snap_length = .10; safe_margin = .004
	_col = CollisionShape3D.new(); _forme = CapsuleShape3D.new(); _col.shape = _forme; add_child(_col)

func devient(a: String) -> void:
	if a == age: return
	age = a
	if corps: corps.queue_free()
	corps = Corps.new(); corps.modele = "poussin" if a == "poussin" else "poule"; corps.robe = "poussin" if a == "poussin" else ("monstre" if a == "monstre" else "rousse"); corps.propre = true; corps.fixe = true
	add_child(corps); ech = corps.ech; corps.sol = _sol
	_forme.radius = .125 * ech; _forme.height = .40 * ech; _col.position.y = .21 * ech + .004; floor_snap_length = .12 * ech + .02
	corps.pas.connect(_pas); corps.battement.connect(_bat_aile); corps.bec.connect(_bec); corps.griffe.connect(_griffe); corps.rotation.y = cap

func _sol(x: float, z: float) -> float:
	var y := global_position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + .22 * ech, z), Vector3(x, y - .22 * ech, z), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else y

## Au-delà de deux fois sa taille, tout ralentit : les pas sont longs et lourds.
func geante() -> float: return maxf(1.0, ech / 1.7)
func _bat_aile() -> void: Son.joue("grande_aile" if ech > 1.3 else "aile", global_position, -3.0, clampf(1.15 - .12 * log(ech + 1.0), .5, 1.1))
func _pas(c: int) -> void:
	if ech > 2.4:
		if is_on_floor():
			var cote := 1.0 if c == 1 else -1.0; var p := global_position + Basis(Vector3.UP, cap) * Vector3(.09 * cote, 0, -.05) * ech; Son.joue("pas_geant" if ech > 6.0 else "pas_poule", p, clampf(-10.0 + ech * .5, -10.0, 3.0), clampf(1.25 - ech * .006, .6, 1.2)); foule_sol.emit(p)
			if jeu: jeu.vue.secoue(clampf(ech * .012, .05, .5)); jeu.fx.bouffee(p, ech * .8)
		return
	if is_on_floor(): Son.joue("pas_poule", global_position, (-9.0 if age != "poussin" else -18.0) + (3.0 if _surface in ["bois", "paille"] else 0.0), 1.0 if age != "poussin" else 1.5)
	if jeu and _v() > 1.4 * ech and _surface in ["terre", "chemin"]: jeu.fx.bouffee(global_position, .35 * ech)
func _v() -> float: return Vector2(velocity.x, velocity.z).length()
var _compte := true                    # le geste en cours a-t-il déjà touché le sol ?
func _bec() -> void: _compte = true; Son.joue("picore", global_position, -4.0); picore.emit(point_bec())
func _griffe() -> void:
	_compte = true
	Son.joue("gratte", global_position, -5.0); gratte.emit(point_bec())
	if jeu: jeu.fx.terre(global_position + corps.global_basis.z * .12 * ech, corps.global_basis.z, ech)
func point_bec() -> Vector3:
	var p := global_position - Basis(Vector3.UP, cap).z * .285 * ech; p.y = _sol(p.x, p.z); return p

## Tient une pose un moment. cible : point du monde vers lequel se tourner et s'ajuster (grain).
func fait(pose: String, duree: float, cible = null) -> void:
	_compte = not pose in ["picore", "gratte"]; geste = pose; _fin = duree; _cible = cible; corps.etat = pose; corps.vitesse = 0.0
func tete() -> Vector3: return corps.tete_monde() if corps else global_position + Vector3.UP * .4 * ech
func gorge() -> Vector3: return global_position + Vector3.UP * .36 * ech - Basis(Vector3.UP, cap).z * .16 * ech
func taille(t: float) -> void:
	corps.scale = Vector3.ONE * t; ech = corps.ech * t; _forme.radius = .125 * ech; _forme.height = .40 * ech; _col.position.y = .21 * ech + .004; floor_snap_length = .12 * ech + .02
func lache() -> void:
	geste = ""; _fin = 0.0; _cible = null
	if corps: corps.etat = "vol" if en_vol else "auto"

func place(p: Vector3, c := 0.0) -> void:
	pose_toi(); global_position = p; cap = c; velocity = Vector3.ZERO; if corps: corps.rotation.y = c
	reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	if corps == null: return
	var sol := is_on_floor(); var but := Vector3.ZERO
	if geste != "":
		_fin -= dt
		if _cible != null:
			var d: Vector3 = _cible - global_position; d.y = 0
			if d.length() > .02: cap = lerp_angle(cap, atan2(-d.x, -d.z), 1.0 - exp(-16.0 * dt)); var man := d.length() - .285 * ech; if absf(man) > .012 * ech and _fin > .1: but = d.normalized() * clampf(man * 9.0, -.9, .9)
		if _fin <= 0.0:
			# Sur un téléphone lent, l'image du coup peut être sautée : le geste compte quand même, une fois.
			if not _compte:
				if geste == "picore": _bec()
				else: _griffe()
			lache()
	elif not bloquee and commande.length() > .08:
		var b := Basis(Vector3.UP, jeu.vue.lacet if jeu else 0.0); var d := (b * Vector3(commande.x, 0, -commande.y)); var m := minf(d.length(), 1.0)
		var vmax := (3.0 if course or m > .93 else .62) if age != "poussin" else (1.05 if course or m > .93 else .26)
		but = d.normalized() * vmax * (m if m < .93 else 1.0) * lente
		var a := atan2(-d.x, -d.z); var av := wrapf(a - cap, -PI, PI); corps.virage = clampf(av * 4.0, -3, 3); cap += av * (1.0 - exp(-(9.0 if age == "poussin" else 7.0) * dt))
		# La vitesse suit le corps : on ne marche pas de côté.
		but = -Basis(Vector3.UP, cap).z * but.length() * clampf(cos(av) * 1.15, .15, 1.0)
	else: corps.virage = 0.0
	if en_vol: _vole(dt); return
	var G := pow(geante(), .62); but *= G if ech > 1.7 else 1.0
	var h := Vector3(velocity.x, 0, velocity.z); h = h.move_toward(but, (9.0 if sol else 4.0) * dt * maxf(minf(ech, 1.7), .5) * G); velocity.x = h.x; velocity.z = h.z
	if sol:
		_batt = move_toward(_batt, 0.0, dt * 4.0)
		souffle = ailes
		if saut and not bloquee and geste == "": saute()
	else:
		var g := 9.8 * G
		if ailes > 0.0 and souffle > .1 and saut and not bloquee and velocity.y < 1.6 * G: _decolle(); return
		if saut and _batt > .05 and not bloquee: _batt -= dt * .85; velocity.y = move_toward(velocity.y, 1.15 * sqrt(ech), 14.0 * dt); g = 1.0
		elif velocity.y < 0.0: g = 4.6 * G; velocity.y = maxf(velocity.y, -2.4 * G * (1.0 if ech < 2.4 else 4.0))
		velocity.y -= g * dt
	var air := not sol; var chute := velocity.y; move_and_slide()
	if air and is_on_floor() and ech > 2.4: _choc(-chute)
	# Petit bond automatique devant un obstacle bas (marche, planche).
	if ech < 3.0 and sol and but.length() > .15 * ech and get_real_velocity().length() < but.length() * .25: _coince += dt
	else: _coince = 0.0
	if _coince > .16 and geste == "":
		_coince = 0.0; var f := -Basis(Vector3.UP, cap).z; var e := get_world_3d().direct_space_state; var o := global_position + f * .26 * ech + Vector3.UP * .40 * maxf(ech, .5)
		var r := e.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * .5, 1))
		if r and r.position.y - global_position.y > .015 and r.position.y - global_position.y < .30 * maxf(ech, .6) and not e.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .40 * maxf(ech, .5), o, 1)): velocity.y = 2.5 * sqrt(maxf(ech, .45)); Son.joue("aile", global_position, -8.0)
	_degage(dt, sol)
	if global_position.y < -30.0 - ech and jeu: place(jeu.repli() + Vector3.UP * .3)
	if jeu and Engine.get_physics_frames() % 12 == 0: _surface = jeu.sol_nom(global_position)
	corps.rotation.y = cap

# --- Le vol : le manche donne le cap, Battre fait monter, relâcher fait planer.
func _decolle() -> void:
	en_vol = true; vol_t = 0.0; corps.etat = "vol"; corps.en_air = 1.0; corps.envergure = lerpf(1.0, 1.55, clampf((ech - 1.0) / .8, 0, 1)); Son.joue("decolle" if ech > 1.3 else "aile", global_position, 0.0); envole.emit()
	if jeu: jeu.fx.plumes(global_position + Vector3.UP * .3 * ech, jeu.couleur("rousse"), .3)
func pose_toi() -> void:
	if not en_vol: return
	en_vol = false; corps.etat = "auto"; corps.plane = 0.0; corps.rotation = Vector3(0, cap, 0)
func vmax_vol() -> float: return 9.5 * pow(maxf(ech, .8) / 1.5, .62)
func _vole(dt: float) -> void:
	vol_t += dt; var V := vmax_vol(); var bas := bloquee; var a := cap; var pousse := .62
	if not bas and commande.length() > .08:
		var d := Basis(Vector3.UP, jeu.vue.lacet if jeu else 0.0) * Vector3(commande.x, 0, -commande.y); a = atan2(-d.x, -d.z); pousse = lerpf(.62, 1.0, minf(1.0, commande.length()))
	var ici := Vector2(global_position.x, global_position.z)
	if not limites.has_point(ici): var c := limites.get_center() - ici; a = atan2(-c.x, -c.y)
	var e := wrapf(a - cap, -PI, PI); var tour := clampf(e * 1.7, -1.25, 1.25) * pow(geante(), -.25); cap += tour * dt; corps.virage = lerpf(corps.virage, tour * 2.0, 1.0 - exp(-4.0 * dt))
	var monte := saut and not bas and souffle > 0.0
	if monte: souffle -= dt
	elif ailes < 900.0: souffle = minf(ailes, souffle + dt * .12)
	var vy := V * .42 if monte else -V * (.10 if ailes > 900.0 or souffle > .4 else .30)
	if global_position.y > plafond: vy = minf(vy, (plafond - global_position.y) * .5)
	var f := -Basis(Vector3.UP, cap).z; var h := Vector3(velocity.x, 0, velocity.z).lerp(f * V * pousse, 1.0 - exp(-1.9 * dt)); velocity = Vector3(h.x, lerpf(velocity.y, vy, 1.0 - exp(-(2.6 if monte else 1.5) * dt)), h.z)
	corps.plane = lerpf(corps.plane, 0.0 if monte or vol_t < .8 else 1.0, 1.0 - exp(-5.0 * dt)); corps.pique = clampf(-velocity.y / V * 2.2, -1, 1)
	move_and_slide(); var fond: float = jeu.haut(global_position.x, global_position.z) + .25 * ech if jeu else -1e6; if global_position.y < fond - .3 * ech: global_position.y = fond; velocity.y = maxf(velocity.y, V * .2)
	if is_on_floor() and vol_t > .35: var c := -velocity.y; pose_toi(); _choc(c); atterrit.emit(c)
	elif is_on_wall() and vol_t > .3: velocity = velocity.slide(get_wall_normal()); velocity.y = maxf(velocity.y, V * .15)
	corps.rotation.y = cap
	if jeu and Engine.get_physics_frames() % 12 == 0: _surface = jeu.sol_nom(global_position)
func _choc(v: float) -> void:
	if v < .6: return
	Son.joue("atterrit", global_position, clampf(-8.0 + v, -8.0, 3.0), clampf(1.2 - .15 * log(ech + 1.0), .5, 1.2))
	if jeu: jeu.fx.bouffee(global_position, 1.5 * ech); jeu.vue.secoue(clampf(v * .05 * maxf(1.0, ech * .1), 0, 1.0))
	if ech > 2.4: foule_sol.emit(global_position)

## Sécurité : bloquée de tous côtés (coincée entre deux bottes de foin), elle bat des ailes et ressort au dernier endroit libre.
var _surs: Array[Vector3] = []
var _piege := 0.0; var _ici := Vector3.ZERO
func _degage(dt: float, sol: bool) -> void:
	if sol and _piege == 0.0 and (_surs.is_empty() or _surs[-1].distance_to(global_position) > 1.2 * ech):
		_surs.append(global_position)
		if _surs.size() > 8: _surs.pop_front()
	if bloquee or geste != "" or commande.length() < .3 or Vector2(global_position.x - _ici.x, global_position.z - _ici.z).length() > .10 * ech: _piege = 0.0; _ici = global_position; return
	_piege += dt
	if _piege < 1.3: return
	_piege = .0001; var murs := 0
	for i in 8: if test_move(global_transform.translated(Vector3.UP * .03), Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8) * .20 * ech): murs += 1
	if murs < 6: return
	while not _surs.is_empty():
		var p: Vector3 = _surs.pop_back()
		if p.distance_to(global_position) > .7 * ech: place(p + Vector3.UP * .05, cap); _ici = p; _piege = 0.0; saute(.8); if jeu: jeu.fx.plumes(p + Vector3.UP * .3, jeu.couleur("rousse"), .5)
		if _piege == 0.0: return
func saute(force := 1.0) -> void:
	velocity.y = (2.5 if age != "poussin" else 1.5) * force * pow(geante(), .62); _batt = .9; Son.joue("grande_aile" if ech > 2.4 else "aile", global_position, -3.0 if age != "poussin" else -16.0)

func _process(dt: float) -> void:
	if corps == null: return
	var f := -Basis(Vector3.UP, cap).z; var h := Vector3(get_real_velocity().x, 0, get_real_velocity().z)
	var lent := pow(geante(), -.34); corps.lourd = pow(geante(), -.42)
	if en_vol: corps.vitesse = 3.0 * ech; corps.anime(dt); return
	if geste == "": corps.vitesse = clampf(h.dot(f) / lent, -1.0 * ech, 6.0 * ech) if is_on_floor() else 0.0
	dt *= lent
	var air := 0.0 if is_on_floor() else 1.0; corps.en_air = air; corps.bat = 1.0 if air > 0.0 and (velocity.y > -.4 or saut) else 0.0
	corps.gueule = machoire
	corps.anime(dt * (1.0 if lente >= 1.0 else lente))
