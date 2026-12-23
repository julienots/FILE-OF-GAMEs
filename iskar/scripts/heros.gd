class_name Heros extends Node3D
## Le Zénith. Quatre façons de résister au métal, quatre faiblesses à trouver.
signal vaincu(h: Heros)
const D := {
	"volta": {"nom": "VOLTA", "titre": "La foudre", "pv": 3000.0, "col": Color(0.35, 0.62, 1.0), "res": {"eclat": 0.36, "masse": 1.25, "onde": 0.7, "tempete": 0.8, "zone": 0.6}, "v": ["vo1", "vo2", "vo3"], "astuce": "Garde un objet en main : il attire la foudre. Lance-le ensuite."},
	"cendre": {"nom": "CENDRE", "titre": "Le verre", "pv": 2700.0, "col": Color(0.35, 1.0, 0.85), "res": {"eclat": 0.34, "masse": 1.0, "onde": 1.8, "tempete": 1.1, "zone": 0.7}, "v": ["ce1", "ce2", "ce3"], "astuce": "Ses lames traversent le bouclier. Brise sa charge avec l'Onde."},
	"bastion": {"nom": "BASTION", "titre": "La muraille", "pv": 6200.0, "col": Color(1.0, 0.66, 0.30), "res": {"eclat": 0.16, "masse": 1.6, "onde": 0.5, "tempete": 0.8, "zone": 1.0}, "v": ["ba1", "ba2", "ba3"], "astuce": "Les éclats ne lui font presque rien. Frappe-le avec du lourd."},
	"aster": {"nom": "ASTER", "titre": "La lumière", "pv": 6000.0, "col": Color(1.0, 0.84, 0.46), "res": {"eclat": 0.34, "masse": 1.2, "onde": 0.8, "tempete": 0.9, "zone": 0.7}, "v": ["as1", "as2", "as3"], "astuce": "Lève ton bouclier quand son rayon part : il lui revient."},
	"nox": {"nom": "NOX", "titre": "L'arme de Vael", "pv": 7500.0, "col": Color(1.0, 0.20, 0.10), "res": {"eclat": 0.30, "masse": 0.9, "onde": 1.3, "tempete": 0.7, "zone": 0.8}, "v": ["nx1", "nx3", "nx5"], "astuce": "Elle tient le métal comme toi. Renvoie-lui ses éclats au bouclier, brise ses prises avec l'Onde."}}
var genre := "volta"
var p: Perso
var pv := 1500.0
var pvm := 1500.0
var vivant := true
var hostile := true
var rayon := 0.9
var velocity := Vector3.ZERO
var actif := false
var couche := false
var etat := "intro"
var t := 0.0
var _c := 0.0
var _n := 0
var _but := Vector3.ZERO
var _rayon_dir := Vector3.FORWARD
var _phase := 0
var _cote := 1.0
var _tic := 0.0
var _coul := Color.WHITE
var _h := 0.0
var _imm := 0.0
static func creer(g: String, pos: Vector3, k := 1.0) -> Heros: var h := Heros.new(); h.genre = g; h.position = pos; h.pvm = D[g]["pv"] * k * (1.0 + 0.10 * maxi(0, Etat.niveau - 4)); return h
func _ready() -> void:
	pv = pvm; _coul = D[genre]["col"]; p = Perso.creer(genre, _coul); p.proche = 80; add_child(p); if genre == "bastion": p.scale = Vector3.ONE * 1.22; rayon = 1.3
	Jeu.moi.cibles.append(self); etat = "intro"; _entree()
func centre() -> Vector3: return global_position + Vector3.UP * 1.2 * p.scale.y
func nom_() -> String: return D[genre]["nom"]
func _entree() -> void:
	if genre == "nox": Son.la("onde", global_position, 6, 0.6); FX.fissure(global_position, 5.0, 1.0); FX.distord(centre(), 14, 0.8)
	Son.la("eclair" if genre == "volta" else ("rayon" if genre == "aster" else "lourd"), global_position, 6); FX.gerbe("lumiere", centre(), 2.0, _coul); FX.anneau(global_position + Vector3.UP * 0.3, 9, _coul, 0.8); FX.eclair_lum(centre(), _coul, 9, 26)
	if genre == "volta": FX.trait_(global_position + Vector3.UP * 70, global_position, _coul, 0.7, 0.35, 3.0)
	if genre == "bastion": FX.gerbe("poussiere", global_position, 2.6); FX.gerbe("debris", global_position, 2); FX.secouer(0.8, global_position)
	if genre in ["aster", "volta", "nox"]: p.mode = "vol"
func blesser(deg: float, dir: Vector3, src := "zone") -> void:
	if not vivant or not actif: return
	var k: float = D[genre]["res"].get(src, 0.6); if etat == "sonne": k *= 1.4
	deg = minf(deg * k, pvm * 0.11); deg = minf(deg, maxf(_marge * pvm, deg * 0.15)); _marge = maxf(0, _marge - deg / pvm); pv -= deg; p.choc(clampf(deg / 80, 0.15, 1)); velocity += dir * minf(9, deg * 0.03) * (0.3 if genre == "bastion" else 1.0); Jeu.moi.hud.touche(centre(), deg)
	if etat != "sonne" and _imm <= 0 and ((src == "masse" and deg > pvm * 0.035 and genre != "bastion") or (src == "masse" and deg > pvm * 0.09) or (src == "onde" and genre == "cendre")): sonner(2.4)
	if pv < pvm * 0.5 and _phase == 0: _phase = 1; if not Jeu.moi.final_en_cours or genre == "nox": Son.dire(D[genre]["v"][2]); if genre == "nox": sonner(3.2); Son.dire("nx4")
	if pv <= 0: pv = 0; tomber_()
func sonner(d: float) -> void:
	_lache_prise(); _imm = d + 6.0; etat = "sonne"; t = d; p.force_clip = "cower" if genre != "bastion" else "worry"; p.mode = "sol"; Son.la("coup", centre(), 5); FX.gerbe("lumiere", centre(), 1.2, _coul); FX.secouer(0.35, centre()); Jeu.moi.hud.bandeau_court("%s EST SONNÉ%s" % [nom_(), "" if genre == "bastion" else "E"])
func tomber_() -> void:
	_lache_prise()
	vivant = false; hostile = false; actif = false; couche = true; etat = "vaincu"; p.mode = "sol"; p.force_clip = "cower"; FX.gerbe("lumiere", centre(), 2.6, _coul); FX.anneau(centre(), 16, _coul, 0.9); FX.secouer(0.7); Son.la("explosion", centre(), 2, 1.3); Etat.vibrer(200); Jeu.moi.cibles.erase(self); vaincu.emit(self)
func partir() -> void:
	couche = false; p.force_clip = ""; p.mode = "vol"; FX.gerbe("lumiere", centre(), 2, _coul); FX.trait_(centre(), centre() + Vector3(20, 90, 20), _coul, 0.6, 0.5); var tw := create_tween(); tw.tween_property(self, "position", position + Vector3(40, 130, 40), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN); tw.tween_callback(queue_free)
func _sol(v: Vector3) -> Vector3: var h := Jeu.moi.monde.h(v.x, v.z); return Vector3(v.x, maxf(h, 0.2), v.z)
func _vers(d: Vector3, dt: float, v := 9.0) -> void: rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1 - exp(-v * dt))
func _libre(a: Vector3, b: Vector3) -> bool: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
func _suivant(e: String, d: float) -> void: etat = e; t = d; _tic = 0
func _degats(k: float) -> float: return k * (1.0 + 0.055 * Etat.niveau)

func _physics_process(dt: float) -> void:
	_marge = minf(0.24, _marge + dt * 0.055)
	var j := Jeu.moi; var jo := j.joueur; var ec := jo.centre() - centre(); var d := ec.length(); t -= dt; _imm -= dt; var y := _sol(global_position).y
	p.regard = jo.centre() if d < 60 else Vector3.INF
	if not actif or not vivant:
		_vers(ec, dt, 4); p.vit = 0; p.pench = 0
		if couche: global_position.y = move_toward(global_position.y, y, dt * 22)
		return
	if d > 170: global_position = _sol(jo.global_position + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))) + (Vector3.UP * 14 if genre == "aster" else Vector3.ZERO); _entree(); return
	if etat == "sonne":
		global_position.y = move_toward(global_position.y, y, dt * 20); velocity = Vector3.ZERO; p.vit = 0
		if randf() < 0.15: FX.gerbe("lumiere", centre() + Vector3.UP * 0.8, 0.3, _coul)
		if t <= 0: p.force_clip = ""; _suivant("choix", 0.2); if genre in ["aster", "volta", "nox"]: p.mode = "vol"
		return
	if etat == "intro": _suivant("choix", 0.6)
	match genre:
		"volta": _volta(dt, j, jo, ec, d, y)
		"cendre": _cendre(dt, j, jo, ec, d, y)
		"bastion": _bastion(dt, j, jo, ec, d, y)
		"aster": _aster(dt, j, jo, ec, d, y)
		"nox": _nox(dt, j, jo, ec, d, y)

func _volta(dt: float, j: Jeu, jo: Joueur, ec: Vector3, d: float, y: float) -> void:
	_vers(ec, dt); p.mode = "vol"; var hv := maxf(y + 0.5, jo.global_position.y - (0.0 if jo.vol else 0.6)); velocity = velocity.lerp(ec.cross(Vector3.UP).normalized() * 5 * _cote + ec.normalized() * clampf(d - 15, -6, 9), 1 - exp(-2 * dt)); var n := global_position + velocity * dt; n.y = lerpf(global_position.y, hv, 1 - exp(-3 * dt)); global_position = n
	if randf() < 0.10: FX.trait_(centre() + Vector3(randf_range(-0.6, 0.6), randf_range(-1, 0.8), 0), centre() + Vector3(randf_range(-1.6, 1.6), -1.2, randf_range(-1.6, 1.6)), _coul, 0.05, 0.08, 0.22)
	match etat:
		"choix":
			if t <= 0:
				if _n % 3 == 2: _suivant("charge_sol", 0.85)
				else: _teleporter(jo); _suivant("arme", 0.62 if _phase == 0 else 0.45)
				_n += 1
		"arme":
			p.geste("r", ec, 0.3); p.geste("l", Vector3.UP, 0.3); FX.trait_(p.main_("l"), p.main_("l") + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)), _coul, 0.10, 0.06, 0.4)
			if t <= 0:
				_foudre(jo, _degats(17)); _tic += 1
				if _tic < (2 if _phase == 0 else 3): t = 0.34
				else: _suivant("choix", 1.15 if _phase == 0 else 0.8)
		"charge_sol":
			p.geste("l", Vector3.UP, 0.3); p.geste("r", Vector3.UP, 0.3); if Engine.get_physics_frames() % 4 == 0: var a := randf() * TAU; FX.trait_(_but + Vector3(cos(a), 0.1, sin(a)) * 7, _but + Vector3(cos(a + 0.7), 0.1, sin(a + 0.7)) * 7, _coul, 0.12, 0.1, 0.5)
			if _tic == 0: _tic = 1; _but = _sol(jo.global_position); FX.anneau(_but + Vector3.UP * 0.3, 7, _coul, 0.85)
			if t <= 0:
				for k in 7: var a := TAU * k / 7; var q := _but + Vector3(cos(a), 0, sin(a)) * 5; FX.trait_(q + Vector3(randf_range(-6, 6), 45, randf_range(-6, 6)), q, _coul, 0.45, 0.25, 2.0)
				FX.gerbe("lumiere", _but, 2.2, _coul); FX.eclair_lum(_but + Vector3.UP * 3, _coul, 12, 30); FX.secouer(0.5, _but); Son.la("eclair", _but, 6); if Vector2(jo.global_position.x - _but.x, jo.global_position.z - _but.z).length() < 7 and jo.global_position.y - _but.y < 14: jo.blesser(_degats(26), Vector3.UP, "foudre")
				_suivant("choix", 1.3)
func _teleporter(jo: Joueur) -> void:
	FX.gerbe("lumiere", centre(), 1, _coul); var a0 := centre(); for k in 8: var a := randf() * TAU; var q := _sol(jo.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(10, 18)); q.y = maxf(q.y + 0.5, jo.global_position.y); if _libre(q + Vector3.UP, jo.centre()): global_position = q; break
	FX.trait_(a0, centre(), _coul, 0.25, 0.22, 1.2); FX.gerbe("lumiere", centre(), 1, _coul); Son.la("eclair", centre(), -4, 1.5); _cote = -_cote
func _foudre(jo: Joueur, deg: float) -> void:
	var a := p.main_("r"); var but := jo.centre(); var abs_ = null; Son.la("eclair", a, 4); FX.eclair_lum(a, _coul, 8, 22)
	if not jo.tenus.is_empty(): abs_ = jo.tenus[0]; but = abs_.global_position
	elif not _libre(a, but): var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, but, 1)); if r: but = r["position"]; deg = 0
	for k in 3: FX.trait_(a, but, _coul, 0.22 - 0.05 * k, 0.16 + 0.05 * k, 0.9 + 0.3 * k)
	FX.gerbe("lumiere", but, 0.9, _coul)
	if abs_:
		abs_.charge = 1.0; Jeu.moi.hud.bandeau_court("OBJET CHARGÉ : LANCE-LE"); if randf() < 0.35: Son.crier("vo4")
	elif deg > 0: jo.blesser(deg * (1.35 if jo.bouclier > 0.5 else 1.0), (but - a).normalized(), "foudre")

func _cendre(dt: float, j: Jeu, jo: Joueur, ec: Vector3, d: float, y: float) -> void:
	var plat := Vector3(ec.x, 0, ec.z)
	match etat:
		"choix":
			_vers(velocity if velocity.length() > 2 else ec, dt, 12); var v := (plat.cross(Vector3.UP).normalized() * _cote * 13 + plat.normalized() * clampf(plat.length() - 13, -7, 12)); velocity = velocity.lerp(v, 1 - exp(-5 * dt)); var n := global_position + velocity * dt; n.y = move_toward(global_position.y, y, dt * 26); global_position = n; p.mode = "sol" if n.y < y + 0.3 else "vol"; p.vit = velocity.length()
			if randf() < 0.3: FX.trait_(centre() - velocity * 0.05, centre() - velocity * 0.16, _coul, 0.16, 0.2)
			if Engine.get_physics_frames() % 6 == 0 and not _libre(centre(), centre() + velocity.normalized() * 3): _cote = -_cote; velocity = -velocity * 0.5
			if t <= 0:
				_n += 1
				if _n % 3 == 0: _suivant("vise", 0.55 if _phase == 0 else 0.42)
				else: _suivant("lames", 0.22)
		"lames":
			_vers(ec, dt, 16); p.vit = 0; velocity *= 0.85; p.geste("r", ec, 0.3)
			if t <= 0:
				p.geste("l" if int(_tic) % 2 == 0 else "r", ec, 0.3); for k in range(-1, 2): j.tirs.tirer("lame", centre() + ec.normalized() * 0.8, ec.normalized().rotated(Vector3.UP, k * 0.09) + Vector3(0, randf_range(-0.02, 0.02), 0), _degats(8), 1, null, self)
				Son.la("verre", centre(), -3, 1.3); _tic += 1; t = 0.28; if _tic >= (2 if _phase == 0 else 3): _suivant("choix", randf_range(1.0, 1.7)); _cote = -_cote if randf() < 0.5 else _cote
		"vise":
			_vers(ec, dt, 20); p.vit = 0; _but = ec.normalized(); FX.trait_(centre(), centre() + _but * (d + 8), Color(_coul, 1) * 0.5, 0.05, 0.03); p.geste("r", -ec, 0.2)
			if t <= 0: _suivant("fend", (d + 12) / 48.0); Son.la("dash", centre(), 3, 1.4); _tic = 0
		"fend":
			p.mode = "vol"; p.pench = 1.0; velocity = _but * 48; global_position += velocity * dt; global_position.y = maxf(global_position.y, y); FX.trait_(centre(), centre() - _but * 3.2, _coul, 0.4, 0.22)
			if _tic == 0 and d < 2.6: _tic = 1; jo.blesser(_degats(24), _but, "verre"); FX.gerbe("lumiere", jo.centre(), 1.2, _coul); Son.la("verre", jo.centre(), 4)
			if t <= 0: p.pench = 0; velocity = Vector3.ZERO; _suivant("choix", randf_range(1.2, 2.0))

func _bastion(dt: float, j: Jeu, jo: Joueur, ec: Vector3, d: float, y: float) -> void:
	var plat := Vector3(ec.x, 0, ec.z); var L := plat.length()
	match etat:
		"choix":
			_vers(ec, dt, 5); p.mode = "sol"; var v := plat.normalized() * (5.5 if L > 5 else 0.0); velocity = velocity.lerp(v, 1 - exp(-4 * dt)); velocity.y = 0; global_position += velocity * dt; global_position.y = move_toward(global_position.y, y, dt * 30); p.vit = velocity.length(); _tic += dt * velocity.length(); if _tic > 2.3: _tic = 0; Son.la("lourd", global_position, -10, 1.2); FX.secouer(0.12, global_position)
			if t <= 0:
				_n += 1; if ec.y > 7 or (L > 30 and _n % 2 == 0): _suivant("souleve", 0.8)
				elif L < 8: _suivant("frappe", 0.6)
				elif _n % 3 == 0: _suivant("bond", 0.45)
				else: _suivant("elan", 0.6)
		"elan":
			_vers(ec, dt, 10); p.vit = 0; p.pench = 0; _but = plat.normalized(); if Engine.get_physics_frames() % 8 == 0: FX.gerbe("poussiere", global_position, 0.6)
			p.geste("l", _but - Vector3.UP * 0.4, 0.2); p.geste("r", _but - Vector3.UP * 0.4, 0.2)
			if t <= 0: _suivant("charge", minf(1.8, (L + 8) / 21.0)); _h = 0
		"charge":
			velocity = _but * 21; global_position += velocity * dt; global_position.y = y; p.vit = 7.5; p.geste("l", _but, 0.2); p.geste("r", _but + Vector3.UP * 0.2, 0.2); if Engine.get_physics_frames() % 6 == 0: FX.gerbe("poussiere", global_position, 0.8); FX.secouer(0.2, global_position)
			if d < 3.0 and _h == 0: _h = 1; jo.blesser(_degats(30), _but, "choc"); jo.velocity += _but * 26 + Vector3.UP * 9; Son.la("coup", jo.centre(), 6)
			if not _libre(centre(), centre() + _but * 2.4): FX.gerbe("debris", centre(), 1.6); Son.la("lourd", centre(), 6); sonner(2.6); return
			if t <= 0: _suivant("choix", randf_range(0.8, 1.5))
		"frappe":
			_vers(ec, dt, 8); p.vit = 0; p.geste("l", Vector3.UP, 0.2); p.geste("r", Vector3.UP, 0.2); if t <= 0: _choc_sol(jo, 11.0, _degats(26)); _suivant("choix", 1.2)
		"bond":
			_vers(ec, dt, 8); p.vit = 0; if t <= 0: _but = _sol(jo.global_position); velocity = (_but - global_position) / 0.9; velocity.y = 13; _suivant("vole", 0.9); Son.la("lourd", global_position, 2); FX.gerbe("poussiere", global_position, 1.4); FX.anneau(_but + Vector3.UP * 0.3, 10, _coul, 0.9)
		"vole":
			p.mode = "vol"; velocity.y -= 29 * dt; global_position += velocity * dt; p.geste("l", Vector3.UP, 0.2); p.geste("r", Vector3.UP, 0.2); if t <= 0 or global_position.y <= y and velocity.y < 0: global_position = _sol(global_position); p.mode = "sol"; velocity = Vector3.ZERO; _choc_sol(jo, 12.0, _degats(30)); _suivant("choix", 1.4)
		"souleve":
			_vers(ec, dt, 8); p.vit = 0; p.geste("l", Vector3.UP, 0.2); p.geste("r", Vector3.UP, 0.2); if Engine.get_physics_frames() % 9 == 0: FX.gerbe("debris", global_position + Vector3.UP * 2.6, 0.5)
			if t <= 0:
				var a := centre() + Vector3.UP * 1.4; var tp := (jo.centre() - a).length() / 34.0; for k in (1 if _phase == 0 else 2): j.tirs.tirer("roche", a, jo.centre() + jo.velocity * tp * 0.6 * (1 - k) - a, _degats(24), 1, null, self)
				p.geste("r", ec, 0.4); Son.la("lancer", a, 3, 0.7); _suivant("choix", randf_range(1.0, 1.6))
func _choc_sol(jo: Joueur, r: float, deg: float) -> void:
	var g := global_position; FX.anneau(g + Vector3.UP * 0.4, r, _coul, 0.55); FX.gerbe("poussiere", g, 2.6); FX.gerbe("debris", g, 1.8); FX.secouer(0.75, g); Son.la("explosion", g, 2, 0.8); Etat.vibrer(60)
	if jo.global_position.distance_to(g) < r and jo.global_position.y - g.y < 2.6: jo.blesser(deg, (jo.global_position - g).normalized(), "choc"); jo.velocity += (jo.global_position - g).normalized() * 14 + Vector3.UP * 9

func _aster(dt: float, j: Jeu, jo: Joueur, ec: Vector3, d: float, y: float) -> void:
	p.mode = "vol"; _h += dt; var a := _h * 0.45 * _cote; var but := jo.global_position + Vector3(cos(a) * 22, 9 + sin(_h * 0.8) * 3, sin(a) * 22); but.y = maxf(but.y, y + 4)
	if etat in ["choix", "orbes"]:
		velocity = velocity.lerp((but - global_position).limit_length(24), 1 - exp(-1.8 * dt)); if Engine.get_physics_frames() % 6 == 0 and not _libre(centre(), centre() + velocity.normalized() * 6): velocity.y += 14
		_vers(ec, dt, 7); var lo := global_basis.inverse() * velocity; p.pench = clampf(-lo.z / 22, -0.2, 0.7); p.roulis = clampf(-lo.x / 40, -0.5, 0.5)
	else: velocity = velocity.lerp(Vector3.ZERO, 1 - exp(-5 * dt)); _vers(ec, dt, 7); p.pench = 0; p.roulis = 0
	global_position += velocity * dt; global_position.y = maxf(global_position.y, y + 1)
	if randf() < 0.12: FX.gerbe("lumiere", centre() - velocity * 0.05, 0.35, _coul)
	match etat:
		"choix": if t <= 0: _n += 1; _suivant("prepare" if _n % 2 == 0 and _libre(centre(), jo.centre()) else "orbes", 0.8 if _n % 2 == 0 else 0.3)
		"orbes":
			p.geste("r" if int(_tic) % 2 == 0 else "l", ec, 0.25)
			if t <= 0: _tic += 1; var o := p.main_("r" if int(_tic) % 2 == 0 else "l"); j.tirs.tirer("orbe", o, ec.normalized().rotated(Vector3.UP, randf_range(-0.25, 0.25)) + Vector3(0, 0.12, 0), _degats(10), 1, null, self); Son.la("rayon", o, -8, 1.7); FX.gerbe("lumiere", o, 0.4, _coul); t = 0.2; if _tic >= (6 if _phase == 0 else 9): _suivant("choix", randf_range(1.0, 1.7)); _cote = -_cote if randf() < 0.4 else _cote
		"prepare":
			_rayon_dir = ec.normalized(); p.geste("l", ec, 0.3); p.geste("r", ec, 0.3); var m := (p.main_("l") + p.main_("r")) * 0.5; FX.trait_(m, m + _rayon_dir * (d + 10), _coul * 0.6, 0.05, 0.03); if Engine.get_physics_frames() % 5 == 0: FX.gerbe("lumiere", m, 0.3, _coul)
			if t <= 0: _suivant("rayon", 1.15 if _phase == 0 else 1.6); Son.la("rayon", m, 7)
		"rayon":
			_rayon_dir = _rayon_dir.lerp(ec.normalized(), 1 - exp(-2.6 * dt)).normalized(); p.geste("l", _rayon_dir, 0.3); p.geste("r", _rayon_dir, 0.3); var m := (p.main_("l") + p.main_("r")) * 0.5; var fin := m + _rayon_dir * 130; var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(m, fin, 1)); if r: fin = r["position"]
			var c := jo.centre(); var k := clampf((c - m).dot(_rayon_dir), 0, m.distance_to(fin)); var pr := (m + _rayon_dir * k).distance_to(c) < 1.5; if pr: fin = c - _rayon_dir * (2.1 if jo.bouclier > 0.5 else 0.4)
			FX.trait_(m, fin, _coul, 0.55, 0.05); FX.trait_(m, fin, Color(1, 1, 0.9), 0.24, 0.05); _tic += dt
			if _tic > 0.1:
				_tic = 0; FX.gerbe("etincelles", fin, 0.6); FX.secouer(0.12, fin)
				if pr and jo.bouclier > 0.5: FX.trait_(fin, centre(), _coul, 0.5, 0.11); blesser(34 * Etat.degats(), -_rayon_dir, "masse"); jo.bouclier_choc(fin); jo.flux -= 1.2
				elif pr: jo.blesser(_degats(6.5), _rayon_dir, "rayon")
			if t <= 0 and etat == "rayon": _suivant("choix", 1.3)

# ---------- Nox : le même pouvoir que lui ----------
var _marge := 0.24             # part de vie qu'une rafale peut lui prendre d'un coup ; se recharge avec le temps
var _prise = null              # voiture ou épave qu'elle tient
func _nox(dt: float, j: Jeu, jo: Joueur, ec: Vector3, d: float, y: float) -> void:
	p.mode = "vol"; _h += dt; var a := _h * 0.6 * _cote; var but := jo.global_position + Vector3(cos(a) * 15, 3.5 + sin(_h * 1.1) * 2.2, sin(a) * 15); but.y = maxf(but.y, y + 2.0)
	if etat in ["choix", "volee"]:
		velocity = velocity.lerp((but - global_position).limit_length(20), 1 - exp(-2.2 * dt)); if Engine.get_physics_frames() % 6 == 0 and not _libre(centre(), centre() + velocity.normalized() * 5): _cote = -_cote; velocity.y += 9
		var lo := global_basis.inverse() * velocity; p.pench = clampf(-lo.z / 22, -0.2, 0.8); p.roulis = clampf(-lo.x / 26, -0.8, 0.8)
	else: velocity = velocity.lerp(Vector3.ZERO, 1 - exp(-4 * dt)); p.pench = 0; p.roulis = 0
	_vers(ec, dt, 8); global_position += velocity * dt; global_position.y = maxf(global_position.y, y + 0.6)
	if randf() < 0.10: var c := centre(); var u := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(); FX.trait_(c + u * 1.7, c - u * 0.4, _coul, 0.03, 0.12, 0, 1.2)
	match etat:
		"choix":
			if t <= 0:
				_n += 1; match _n % 4:
					1, 3: _suivant("volee", 0.3)
					2: _suivant("prend", 0.1)
					0: _suivant("onde", 0.75) if d < 20 else _suivant("fer", 0.7)
		"volee": # éventail d'éclats : le bouclier les fige et les renvoie
			p.geste("r" if int(_tic) % 2 == 0 else "l", ec, 0.25)
			if t <= 0:
				_tic += 1; var o := p.main_("r" if int(_tic) % 2 == 0 else "l"); var u := (jo.centre() + jo.velocity * d / 88.0 * 0.6 - o).normalized(); for k in 3: j.tirs.tirer("eclat", o + Vector3(randf_range(-0.5, 0.5), randf_range(-0.3, 0.6), randf_range(-0.5, 0.5)), u.rotated(Vector3.UP, (k - 1) * 0.055) + Vector3(0, randf_range(-0.015, 0.015), 0), _degats(6.5), 1, null, self)
				Son.la("lancer", o, -3, 1.4); t = 0.26; if _tic >= (4 if _phase == 0 else 6): _suivant("choix", randf_range(0.9, 1.5)); _cote = -_cote if randf() < 0.4 else _cote
		"prend": # arrache une voiture et la jette
			if _tic == 0:
				_tic = 1; _prise = null; var bd := 60.0; for e in j.engins + j.monde.metaux: if is_instance_valid(e) and not e.tenu and not (e is Metal and e.pris) and e.masse > 0.3 and e.masse < 14 and e.global_position.distance_to(global_position) < bd: bd = e.global_position.distance_to(global_position); _prise = e
				if _prise == null: _prise = Engin.creer("voiture", _sol(global_position + ec.cross(Vector3.UP).normalized() * 6) + Vector3.UP * 0.8, 0.0, "", Color(0.2, 0.2, 0.22)); j.scene.add_child(_prise)
				if _prise is Metal: _prise = _prise.eveiller()
				if is_instance_valid(_prise) and _prise is Engin: _prise.ia = ""; _prise.saisir(); Son.la("saisir", _prise.global_position, 3, 0.7); FX.gerbe("poussiere", _prise.global_position, 1.6)
				t = 1.25 if _phase == 0 else 0.95
			if not is_instance_valid(_prise) or not _prise.tenu: _suivant("choix", 0.6); return
			_prise.but = centre() + Vector3.UP * 3.6 - ec.normalized() * 0.5; p.geste("l", Vector3.UP + ec.normalized() * 0.3, 0.2); p.geste("r", Vector3.UP + ec.normalized() * 0.3, 0.2); if Engine.get_physics_frames() % 3 == 0: FX.trait_(p.main_("l" if randf() < 0.5 else "r"), _prise.global_position, _coul, 0.05, 0.12, 0, 1.0)
			if t <= 0: _jet(jo); _suivant("choix", randf_range(1.0, 1.6))
		"onde":
			p.geste("l", Vector3(0, -1, 0) + ec.normalized(), 0.2); p.geste("r", Vector3(0, -1, 0) + ec.normalized(), 0.2); if _tic == 0: _tic = 1; FX.anneau(centre(), 13, _coul * 0.6, 0.7)
			if t <= 0:
				FX.anneau(centre(), 16, _coul, 0.5); FX.distord(centre(), 15, 0.5); FX.eclair_lum(centre(), _coul, 9, 26); FX.secouer(0.5, centre()); Son.la("onde", centre(), 5, 0.8); if d < 14: jo.blesser(_degats(20) * (0.35 if jo.bouclier > 0.5 else 1.0), ec.normalized(), "choc"); jo.velocity += ec.normalized() * 24 + Vector3.UP * 5
				_suivant("choix", 1.2)
		"fer": # le sol se hérisse sous lui
			if _tic == 0: _tic = 1; _but = _sol(jo.global_position + jo.velocity * 0.35); FX.anneau(_but + Vector3.UP * 0.3, 6, _coul, 0.7)
			p.geste("r", Vector3.DOWN + ec.normalized() * 0.5, 0.2); if Engine.get_physics_frames() % 5 == 0: FX.gerbe("debris", _but + Vector3(randf_range(-3, 3), 0.1, randf_range(-3, 3)), 0.5)
			if t <= 0:
				FX.fissure(_but, 5.0); FX.gerbe("poussiere", _but, 2.4); FX.gerbe("debris", _but, 2.0); FX.secouer(0.5, _but); Son.la("lourd", _but, 5, 0.7)
				for k in 9: var an := k * 2.39996; j.tirs.tirer("eclat", _but + Vector3(cos(an), 0, sin(an)) * sqrt(k) * 1.2 + Vector3.UP * 0.4, Vector3(randf_range(-0.1, 0.1), 1, randf_range(-0.1, 0.1)), _degats(5), 1, null, self)
				if Vector2(jo.global_position.x - _but.x, jo.global_position.z - _but.z).length() < 5.5 and jo.global_position.y - _but.y < 7: jo.blesser(_degats(22), Vector3.UP, "choc"); jo.velocity.y += 12
				_suivant("choix", 1.2)
func _lache_prise() -> void:
	if is_instance_valid(_prise) and _prise is Engin and _prise.tenu: _prise.lacher()
	_prise = null
func _jet(jo: Joueur) -> void:
	var e = _prise; _prise = null; if not is_instance_valid(e): return
	var c := jo.centre(); var o: Vector3 = e.global_position; var v := 40.0; var u := (c + jo.velocity * o.distance_to(c) / v * 0.7 - o).normalized(); e.lancer(u, v); e.lanceur = self; p._an = ""; p.action("abat", 1.8, true); p._at = 0.8; Son.la("lancer", o, 3, 0.7)
