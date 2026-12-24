class_name RenardCorps
extends Node3D
## Corps du renard : charge modeles/renard.glb, choisit le niveau de détail, anime tout par calcul (allures, pattes au sol, colonne, queue, oreilles).
## Le jeu déplace et oriente ce nœud (il regarde vers -Z, origine au sol) et règle vitesse, virage, etat, regard. Tout est fondu, rien ne saute.
## etat : "auto" "guet" "bond" "mord" "porte" "peur" "cri" "dort" "mort". Redonner le même état relance "bond", "mord" et "cri".

const GLB := "res://modeles/renard.glb"
const COTES := ["_g", "_d"]
const MAT_AV := ["omoplate", "bras", "avantbras", "paturon", "patte"]
const MAT_AR := ["cuisse", "jambe", "jarret", "pied"]
## Réglages par état : h hauteur, tg tangage, arc dos voûté, cou, tete (rad, + vers le haut), g gueule, oa oreilles arrière, oe écart, op pivot, q queue (5 angles sous l'horizontale), av avance des mains, ec écart, w vivacité
const ETATS := {
	"auto": {"h": 0.0, "tg": 0.0, "arc": 0.0, "cou": 0.0, "tete": 0.0, "g": 0.0, "oa": 0.0, "oe": 0.0, "op": 0.0, "q": [-38, -56, -58, -46, -30], "av": 0.0, "ec": 0.0, "w": 7.0},
	"guet": {"h": -0.120, "tg": -0.05, "arc": 0.02, "cou": -0.62, "tete": 0.10, "g": 0.0, "oa": -0.16, "oe": -0.10, "op": 0.35, "q": [-20, -30, -26, -14, -4], "av": 0.02, "ec": 0.008, "w": 6.0},
	"bond": {"h": 0.0, "tg": 0.0, "arc": 0.0, "cou": -0.2, "tete": -0.1, "g": 0.0, "oa": -0.10, "oe": 0.0, "op": 0.3, "q": [-10, -8, 0, 8, 12], "av": 0.0, "ec": 0.0, "w": 16.0},
	"mord": {"h": -0.045, "tg": -0.13, "arc": 0.05, "cou": -0.45, "tete": -0.12, "g": 0.1, "oa": 0.75, "oe": 0.25, "op": -0.3, "q": [-8, -14, -8, 2, 10], "av": 0.045, "ec": 0.016, "w": 14.0},
	"porte": {"h": 0.004, "tg": 0.03, "arc": -0.01, "cou": 0.30, "tete": 0.10, "g": 0.30, "oa": 0.30, "oe": 0.08, "op": 0.0, "q": [-22, -32, -28, -16, -6], "av": 0.0, "ec": 0.0, "w": 7.0},
	"peur": {"h": -0.085, "tg": 0.05, "arc": 0.17, "cou": -0.42, "tete": 0.06, "g": 0.10, "oa": 1.18, "oe": 0.55, "op": -0.5, "q": [-86, -112, -128, -138, -146], "av": -0.02, "ec": 0.006, "w": 8.0},
	"cri": {"h": -0.012, "tg": 0.02, "arc": 0.04, "cou": -0.10, "tete": 0.30, "g": 0.85, "oa": 0.70, "oe": 0.30, "op": -0.2, "q": [-24, -40, -44, -36, -24], "av": 0.02, "ec": 0.008, "w": 10.0},
	"dort": {"h": -0.244, "tg": 0.0, "arc": 0.10, "cou": -0.72, "tete": -0.18, "g": 0.0, "oa": 0.35, "oe": 0.05, "op": 0.0, "q": [-34, -22, -8, 0, 0], "av": 0.0, "ec": 0.0, "w": 2.6},
	"mort": {"h": -0.262, "tg": 0.0, "arc": 0.03, "cou": 0.05, "tete": -0.05, "g": 0.20, "oa": 0.30, "oe": 0.10, "op": 0.0, "q": [-14, -16, -10, -6, -4], "av": 0.0, "ec": 0.0, "w": 5.5},
}
## Allures : vitesse (m/s) -> foulée (m), appui (part du cycle), décalages arg, ard, avg, avd
const FOULEE := [[0.0, 0.26], [0.25, 0.36], [0.6, 0.50], [1.0, 0.63], [1.6, 0.80], [2.5, 1.08], [3.2, 1.34], [4.5, 1.80], [6.0, 2.15], [9.0, 2.75], [13.0, 3.4]]
const PAS := {"appui": 0.64, "dec": [0.0, 0.5, 0.25, 0.75]}
const TROT := {"appui": 0.43, "dec": [0.0, 0.5, 0.5, 0.0]}
const GALOP := {"appui": 0.27, "dec": [0.0, 0.13, 0.50, 0.63]}

var vitesse := 0.0
var virage := 0.0
var etat := "auto": set = _change_etat
var regard := Vector3.INF          ## point du monde à regarder, INF : aucun
var sol := Callable()              ## func(x, z) -> hauteur du sol, coordonnées du monde
var prise: Node3D                  ## point d'accroche dans la gueule : y suspendre la poule
var aspire := Vector3.ZERO         ## point du monde qui avale le renard pendant mange()
var luisance := 0.0                ## éclat des yeux la nuit
var mouille := 0.0
var vie := true                    ## petits gestes d'attente (regards, oreilles)
var niveau_force := -1             ## -1 automatique, 0 proche, 1 lointain
var distance_loin := 6.5
var allure := "arret"              ## lecture seule : arret, pas, trot, galop
var appui := [true, true, true, true]  ## lecture seule : avg, avd, arg, ard ; pour les sons de pas
signal pose_patte(patte: int, point: Vector3)

var _sk: Skeleton3D
var _m := {}
var _os := {}
var _n := 0
var _par := PackedInt32Array()
var _r0 := PackedVector3Array()    # positions de repos, repère du modèle
var _gp := PackedVector3Array()
var _gq: Array[Quaternion] = []
var _gs := PackedFloat32Array()
var _yeux: ShaderMaterial
var _mats: Array[ShaderMaterial] = []
var _c := {}                       # paramètres courants
var _v := {}                       # leurs vitesses
var _te := 0.0
var _tb := 0.0                     # temps de l'état aux pattes libres
var _t := 0.0
var _ph := 0.0
var _dec := [0.0, 0.5, 0.25, 0.75]
var _duty := 0.64
var _gal := 0.0
var _tro := 0.0
var _mar := 0.0
var _pw := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # contact courant, monde
var _pl := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # point de lever, repère du renard
var _sw := [1.0, 1.0, 1.0, 1.0]    # avancée du vol, 1 : posé
var _lib := 0.0
var _el := "mort"                  # dernier état aux pattes libres, gardé pendant le fondu de sortie
var _kl := 0.0                     # part « flanc » : toute l'orientation du tronc passe aux pattes
var _q := []                       # queue : points du monde
var _qv := []
var _x0 := Transform3D()
var _vm := Vector3.ZERO
var _lac := 0.0
var _pret := false
var _reg := Vector2.ZERO
var _tete_y := 0.0
var _ore := [Vector2.ZERO, Vector2.ZERO]
var _orev := [Vector2.ZERO, Vector2.ZERO]
var _rf := Vector2.ZERO
var _rt := 0.0
var _flick := [0.0, 0.0]
var _clin := 0.0
var _clint := 2.0
var _sag := 0.0
var _mange := 0.0
var _cache := false
var _fige: Array[Quaternion] = []
var _fk := 0.0
var _rng := RandomNumberGenerator.new()
var _pente := Vector3.ZERO         # tangage, roulis, hauteur
var _tp := Quaternion()

func _ready() -> void:
	_rng.seed = hash(get_instance_id())
	var s: Node3D = load(GLB).instantiate(); add_child(s)
	_sk = s.find_children("*", "Skeleton3D", true, false)[0]
	for m in s.find_children("*", "MeshInstance3D", true, false): _m[String(m.name)] = m
	_n = _sk.get_bone_count()
	for i in _n:
		_os[_sk.get_bone_name(i)] = i; _par.append(_sk.get_bone_parent(i)); _r0.append(_sk.get_bone_global_rest(i).origin)
	_gp = _r0.duplicate(); _gs.resize(_n); _gs.fill(1.0); _gq.resize(_n)
	for i in _n: _gq[i] = Quaternion.IDENTITY
	var peau := _mat("corps", {"robe": "couleur", "relief": "relief"}); var poils := _mat("poils", {"meches": "poils"}); _yeux = _mat("yeux", {}); var div := _mat("divers", {})
	var loin := poils.duplicate(); loin.set_shader_parameter("seuil", 0.32); _mats = [peau, poils, loin]
	for k in _m:
		var g: MeshInstance3D = _m[k]; g.extra_cull_margin = 0.6
		g.material_override = {"corps": peau, "poils": poils if k.begins_with("proche") else loin, "yeux": _yeux, "divers": div}[k.get_slice("_", 1)]
		if not k.ends_with("corps"): g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prise = Node3D.new(); prise.name = "prise"; add_child(prise)
	for k in ETATS.auto: _c[k] = ETATS.auto[k].duplicate() if ETATS.auto[k] is Array else ETATS.auto[k]; _v[k] = [0.0, 0.0, 0.0, 0.0, 0.0] if ETATS.auto[k] is Array else 0.0
	for k in ["roul", "lat", "y", "secL", "secR", "agit", "coul"]: _c[k] = 0.0; _v[k] = 0.0

func _mat(nom: String, tex: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://modeles/renard_%s.gdshader" % nom)
	for k in tex: m.set_shader_parameter(k, load("res://modeles/renard_%s.png" % tex[k]))
	return m

func _change_etat(e: String) -> void:
	if not ETATS.has(e): push_warning("renard : état inconnu " + e); return
	if e != etat or e in ["bond", "mord", "cri"]: _te = 0.0
	if etat == "mort" and e != "mort" and _sk:  # il se relève : fondu depuis la pose couchée
		_fige.clear(); _fk = 1.0
		for i in _n: _fige.append(_sk.get_bone_pose_rotation(i))
	etat = e

## t de 0 à 1 : 0 à 0,45 il se débat, puis il est étiré et avalé vers `aspire` (monde). 0 le remet en état.
func mange(t: float) -> void: _mange = clampf(t, 0.0, 1.0)

func _process(dt: float) -> void: avance(dt)

## Une image d'animation. Appelée par _process ; un test peut l'appeler lui-même après set_process(false).
func avance(dt: float) -> void:
	if _sk == null: return
	dt = clampf(dt, 0.0001, 0.1); _t += dt; _te += dt; _tb = _te if etat == _el else _tb + dt
	_fk = maxf(0.0, _fk - dt / 0.9)
	_niveau()
	_mesure(dt); _parametres(dt); _cadence(dt); _colonne(dt); _pattes(dt); _tete(dt); _queue(dt)
	if _mange > 0.0: _avale()
	_ecrit()
	for m in _mats: m.set_shader_parameter("mouille", mouille)
	var ferme := 1.0 if etat == "dort" else 0.0
	_clint -= dt
	if _clint < 0.0: _clint = _rng.randf_range(1.8, 6.0); _clin = 1.0
	_clin = maxf(0.0, _clin - dt * 6.5); _c.pau = lerpf(_c.get("pau", 0.0), ferme, 1.0 - exp(-dt * 2.0))
	var mo: float = _c.get("mo", 0.0); mo = move_toward(mo, 1.0 if etat == "mort" else 0.0, dt * 0.7); _c.mo = mo
	_yeux.set_shader_parameter("clos", clampf(maxf(_c.pau, sin(_clin * PI) * (1.0 - mo) if _clin > 0.0 else 0.0) + mo * 0.30 + (0.18 if etat in ["mord", "cri"] else 0.0), 0.0, 1.0))
	_yeux.set_shader_parameter("luisance", luisance * (1.0 - _c.pau)); _yeux.set_shader_parameter("mort", mo)

func _niveau() -> void:
	var loin := niveau_force == 1
	if niveau_force < 0:
		var cam := get_viewport().get_camera_3d()
		if cam: var d := cam.global_position.distance_to(global_position) * tan(deg_to_rad(cam.fov) * 0.5) / 0.6; loin = d > distance_loin * (0.92 if _m["loin_corps"].visible else 1.08)
	for k in _m: _m[k].visible = k.begins_with("loin") == loin

func _h(p: Vector3) -> float: return float(sol.call(p.x, p.z)) if sol.is_valid() else global_position.y
func _bone(n: String) -> int: return _os[n]

func _mesure(dt: float) -> void:
	var x := global_transform
	if not _pret or x.origin.distance_to(_x0.origin) > 1.5:
		_pret = true; _x0 = x; _vm = Vector3.ZERO
		for i in 4: _pw[i] = _pose_maison(i, x); _pw[i].y = _h(_pw[i]); _pl[i] = _pw[i]; _sw[i] = 1.0
		_q = []; _qv = []
	var v := (x.origin - _x0.origin) / dt; v.y = 0.0
	_vm = _vm.lerp(v, 1.0 - exp(-dt * 25.0)); _lac = lerpf(_lac, clampf(wrapf(x.basis.get_euler().y - _x0.basis.get_euler().y, -PI, PI) / dt, -6.0, 6.0), 1.0 - exp(-dt * 12.0)); _x0 = x
	# pente du terrain sous les mains et sous les pieds
	var a := x * Vector3(0, 0, -0.16); var b := x * Vector3(0, 0, 0.21); var g := x * Vector3(-0.07, 0, 0); var d := x * Vector3(0.07, 0, 0)
	var ha := _h(a); var hb := _h(b); var p := Vector3(atan2(ha - hb, 0.37), atan2(_h(d) - _h(g), 0.14) * 0.45, (ha + hb) * 0.5 - x.origin.y)
	_pente = _pente.lerp(p, 1.0 - exp(-dt * 10.0))

func _ressort(k: String, but: float, w: float, dt: float) -> void:  # suiveur amorti critique, stable à tout pas
	var x: float = _c[k] - but; var e := exp(-w * dt); var j: float = (_v[k] + w * x) * dt; _v[k] = (_v[k] - w * j) * e; _c[k] = but + (x + j) * e

func _parametres(dt: float) -> void:
	var e: Dictionary = ETATS[etat]; var w: float = e.w; var t := _te; var o := {}
	for k in ["h", "tg", "arc", "cou", "tete", "g", "oa", "oe", "op", "av", "ec"]: o[k] = e[k]
	o.roul = 0.0; o.lat = 0.0; o.y = 0.0; o.secL = 0.0; o.secR = 0.0; o.agit = 0.0; o.coul = 0.0; var lib := 0.0
	var av := absf(vitesse)
	match etat:
		"auto":
			# à l'allure, le cou s'abaisse et s'étire
			o.cou = -0.16 * smoothstep(0.2, 1.4, av) - 0.26 * smoothstep(2.5, 6.0, av); o.oa = 0.55 * smoothstep(3.0, 7.0, av); o.h = -0.012 * smoothstep(0.8, 5.0, av); o.g = 0.16 * smoothstep(3.5, 7.0, av)
		"guet": o.h += 0.006 * sin(_t * 1.3)
		"bond":  # ramassé, détente, arc en vol, mains en piqué, réception
			var r := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.20, 0.32, t)); var vol := smoothstep(0.24, 0.36, t) * (1.0 - smoothstep(0.74, 0.84, t)); var u := clampf((t - 0.26) / 0.56, 0.0, 1.0); var rec := smoothstep(0.78, 0.86, t) * (1.0 - smoothstep(0.92, 1.35, t))
			o.h = -0.11 * r - 0.075 * rec; o.y = 0.40 * 4.0 * u * (1.0 - u); o.tg = 0.16 * r + (0.62 * cos(u * PI) - 0.10) * vol - 0.12 * rec; o.arc = 0.16 * r + vol * (-0.10 + 0.30 * smoothstep(0.35, 0.7, u)); o.cou = -0.35 * r - 0.45 * vol * u - 0.3 * rec; o.tete = -0.45 * vol * u
			o.g = 0.75 * smoothstep(0.62, 0.78, t) * (1.0 - smoothstep(0.84, 0.90, t)); lib = vol; w = 26.0
			if t > 1.4: w = 7.0
		"mord":  # il ouvre, happe, serre, puis secoue
			var ou := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.17, 0.24, t)); var sec := smoothstep(0.32, 0.5, t) * (1.0 - smoothstep(2.4, 2.9, t)); var env := 0.6 + 0.4 * sin(t * 3.1)
			o.g = 0.95 * ou + 0.26 * (1.0 - ou); o.av += 0.02 * ou; o.cou += 0.25 * ou + 0.10 * sin(t * 9.0) * sec; o.secL = sin(t * TAU * 4.3) * 0.62 * sec * env; o.secR = sin(t * TAU * 4.3 + 0.9) * 0.30 * sec * env; o.lat = -sin(t * TAU * 4.3 - 0.6) * 0.05 * sec; o.h += 0.008 * sin(t * TAU * 4.3) * sec; w = 30.0 if t > 0.02 else 14.0
		"porte": o.tete += 0.03 * sin(_t * 2.1)
		"peur": o.h += 0.0025 * sin(_t * 41.0); o.lat = 0.03 * sin(_t * 0.9); o.g += 0.05 * sin(_t * 2.3)
		"cri":  # cri rauque, long, répété
			var c := fmod(t, 2.3); var k := smoothstep(0.0, 0.22, c) * (1.0 - smoothstep(1.15, 1.5, c)); o.g = 0.08 + 0.80 * k + 0.045 * sin(_t * 47.0) * k; o.cou = -0.30 + 0.28 * k; o.tete = 0.05 + 0.34 * k; o.arc = 0.07 - 0.05 * k; o.h += -0.018 * k; o.oa = 0.35 + 0.55 * k
		"dort": o.lat = 0.57; o.roul = 0.22; lib = 1.0; o.coul = 1.0
		"mort": o.roul = 1.50 * smoothstep(0.05, 0.75, t); o.h = -0.262 * smoothstep(0.0, 0.62, t); o.lat = -0.05; lib = smoothstep(0.05, 0.5, t); o.coul = 1.0; w = 11.0 if t < 1.2 else 5.0
	if _mange > 0.0:
		var f := smoothstep(0.0, 0.06, _mange); o.agit = f * (1.0 - smoothstep(0.55, 0.9, _mange)); o.oa = 1.1; o.oe = 0.5; o.g = 0.35 + 0.45 * absf(sin(_t * 6.3)); o.h = -0.06 + 0.02 * sin(_t * 17.0); o.arc = 0.10 * sin(_t * 11.0); o.lat = 0.12 * sin(_t * 8.3); o.secL = 0.35 * sin(_t * 9.7); o.cou = 0.05 + 0.3 * sin(_t * 7.1); o.roul = 0.18 * sin(_t * 6.1); lib = maxf(lib, smoothstep(0.35, 0.6, _mange)); w = 18.0
	o.lat += clampf(virage * 0.10 + _lac * 0.05, -0.2, 0.2); o.roul += clampf(_lac * _vm.length() * 0.035, -0.22, 0.22)
	for k in o: _ressort(k, o[k], w, dt)
	if etat in ["bond", "dort", "mort"]: _el = etat
	elif _mange > 0.0 and lib > 0.0: _el = "avale"
	_kl = lerpf(_kl, 1.0 if etat == "mort" else 0.0, 1.0 - exp(-dt * 7.0))
	_lib = lerpf(_lib, lib, 1.0 - exp(-dt * (22.0 if etat in ["bond", "mort"] else 5.0)))
	# queue : au trot et au galop elle file à l'horizontale
	var q: Array = e.q; var al := smoothstep(0.3, 1.6, av) if etat in ["auto", "porte"] else 0.0; var ga := smoothstep(3.0, 6.0, av)
	for i in 5:
		var b: float = lerpf(q[i], [-20.0, -26.0, -20.0, -10.0, -2.0][i], al); b = lerpf(b, [-6.0, -8.0, -4.0, 2.0, 6.0][i], ga * al); b += 2.5 * sin(_t * 1.1 - i * 0.7)
		_c.q[i] = lerpf(_c.q[i], deg_to_rad(b), 1.0 - exp(-dt * minf(w, 9.0)))

func _table(v: float) -> float:
	for i in range(1, FOULEE.size()):
		if v < FOULEE[i][0]: return remap(v, FOULEE[i - 1][0], FOULEE[i][0], FOULEE[i - 1][1], FOULEE[i][1])
	return FOULEE[-1][1]

func _cadence(dt: float) -> void:
	var v := maxf(absf(vitesse), 0.0); var vr := _vm.length(); var k := 1.0 - exp(-dt * 5.0)
	if v < 0.05: v = vr if vr > 0.05 else 0.0
	allure = "arret" if v < 0.05 else ("pas" if v < 1.15 else ("trot" if v < 3.1 else "galop"))
	if etat in ["guet", "peur"] and v < 1.8 and v > 0.05: allure = "pas"
	var a: Dictionary = {"arret": PAS, "pas": PAS, "trot": TROT, "galop": GALOP}[allure]
	var fr := v / _table(v) if v > 0.05 else 1.0   # l'appui raccourcit pour rester dans l'allonge des pattes
	_duty = lerpf(_duty, minf(a.appui, (0.36 if allure == "galop" else 0.32) * fr / maxf(v, 0.1)), k); _gal = lerpf(_gal, 1.0 if allure == "galop" else 0.0, k); _tro = lerpf(_tro, 1.0 if allure == "trot" else 0.0, k); _mar = lerpf(_mar, 1.0 if allure == "pas" else 0.0, k)
	for i in 4: _dec[i] = fposmod(_dec[i] + wrapf(a.dec[i] - _dec[i], -0.5, 0.5) * k, 1.0)
	var f := v / (_table(v) * (0.80 if etat in ["guet", "peur"] else 1.0)) if v > 0.05 else 0.0
	if f == 0.0:  # à l'arrêt : il replace une patte trop loin, puis s'immobilise
		var x := global_transform; var err := 0.0; var vole := false
		for i in 4: err = maxf(err, Vector2(_pw[i].x - _pose_maison(i, x).x, _pw[i].z - _pose_maison(i, x).z).length()); vole = vole or _sw[i] < 1.0
		if (err > 0.045 or vole) and _lib < 0.4: f = 1.5
	if _c.agit > 0.05: f = maxf(f, 3.6 * _c.agit)
	_ph = fposmod(_ph + f * dt, 1.0); _c.f = f

func _pose_maison(i: int, x: Transform3D) -> Vector3:  # point de contact au repos, i : 0 avg, 1 avd, 2 arg, 3 ard
	var s := -1.0 if i % 2 == 0 else 1.0
	return x * (Vector3(s * (0.034 + _c.get("ec", 0.0) - 0.010 * _gal), 0, -0.163 - _c.get("av", 0.0)) if i < 2 else Vector3(s * (0.038 + _c.get("ec", 0.0) - 0.006 * _gal), 0, 0.208 + _c.get("av", 0.0) * 0.5))

func _rx(a: float) -> Quaternion: return Quaternion(Vector3.RIGHT, a)
func _ry(a: float) -> Quaternion: return Quaternion(Vector3.UP, a)
func _rz(a: float) -> Quaternion: return Quaternion(Vector3.BACK, a)
func _enfant(n: String, q: Quaternion, dp := Vector3.ZERO) -> void:  # pose un os par rapport à son parent, rotation locale
	var i := _bone(n); var p := _par[i]; _gq[i] = _gq[p] * q; _gp[i] = _gp[p] + _gq[p] * (_r0[i] - _r0[p] + dp)

func _colonne(_dt: float) -> void:
	var w := TAU * _ph; var amp := clampf(_vm.length() / 6.0, 0.35, 1.0) if _c.f > 0.0 else 0.0
	# oscillations de l'allure ; dans le galop, dos creusé après la poussée arrière et ramassé après la poussée avant
	var bob := 0.004 * _mar * cos(2.0 * w + 0.5) - 0.011 * _tro * cos(2.0 * (w - TAU * _duty * 0.5)) + 0.028 * _gal * amp * sin(w - TAU * 0.86)
	var tg := 0.012 * _mar * sin(2.0 * w) + 0.10 * _gal * amp * sin(w - TAU * 0.05); var arc := (0.20 * _gal * amp * cos(w - TAU * 0.93) + 0.05 * _gal); var souf := sin(_t * TAU * (0.42 + 0.9 * _gal + 0.25 * _tro) * (0.55 if etat == "dort" else 1.0))
	souf *= 1.0 - _kl
	var ond := (0.055 * _mar + 0.03 * _tro) * sin(w)  # le bassin ondule avec les pas
	arc += _c.arc; var lat: float = _c.lat; var couche: float = _c.coul
	var base := _rz(-_c.roul - _pente.y * (1.0 - couche * 0.5)) * _rx(_c.tg + tg + _pente.x * (1.0 - _lib * (1.0 - couche)))
	var ib := _bone("bassin"); _gq[_bone("racine")] = Quaternion.IDENTITY; _gp[_bone("racine")] = Vector3.ZERO
	_gq[ib] = base * _ry(-lat * 1.5 + ond) * _rx(arc * 1.5) * _rz(-0.05 * _mar * sin(w)); _gp[ib] = _r0[ib]
	for n in ["dos1", "dos2", "dos3"]: _enfant(n, _rx(-arc) * _ry(lat - ond * 0.75))
	# le milieu du tronc suit la hauteur voulue ; il ne dépasse pas l'allonge des pattes
	var m := (_gp[ib] + _gp[_bone("dos3")]) * 0.5; var m0 := (_r0[ib] + _r0[_bone("dos3")]) * 0.5
	_sag = lerpf(_sag, _allonge(), 0.35)
	var d := m0 + Vector3(0, _c.h + _c.y + bob * (1.0 - _lib) + _pente.z - _sag + 0.0012 * souf, 0) - m
	d.x += 0.10 * sin(_c.roul) * _kl
	for n in ["bassin", "dos1", "dos2", "dos3"]: _gp[_bone(n)] += d
	var e := 1.0 + 0.012 * souf; _gs[_bone("dos2")] = e; _gs[_bone("dos3")] = e

func _allonge() -> float:  # de combien baisser le tronc pour que chaque patte posée touche
	var b := 0.0; if _lib > 0.5: return 0.0
	var inv := global_transform.affine_inverse()
	for i in 4:
		if _sw[i] < 1.0: continue
		var h := _gp[_bone("bras" + COTES[i % 2])] if i < 2 else _gp[_bone("cuisse" + COTES[i % 2])]; var c: Vector3 = inv * _pw[i] + Vector3(0, 0.026, 0); var l := 0.292 if i < 2 else 0.345
		var pl := Vector2(c.x - h.x, c.z - h.z).length(); var y := sqrt(maxf(l * l - pl * pl, 0.01)); b = maxf(b, h.y + _sag - c.y - y)
	return clampf(b, 0.0, 0.09)

func _base(d: Vector3, cote: Vector3) -> Basis:
	if not d.is_finite() or d.length_squared() < 1e-12: d = Vector3.BACK
	var y := d.normalized(); var x := cote - y * cote.dot(y); if x.length_squared() < 1e-8: x = Vector3.RIGHT if absf(y.x) < .7 else Vector3.UP; x -= y * x.dot(y)
	x = x.normalized(); return Basis(x, y, x.cross(y))
func _tourne(i: int, j: int, d: Vector3, cote: Vector3) -> void:  # oriente l'os i pour que l'os j soit dans la direction d
	_gq[i] = (_base(d, cote) * _base(_r0[j] - _r0[i], Vector3.RIGHT).inverse()).get_rotation_quaternion()

func _pattes(dt: float) -> void:
	var x := global_transform; var inv := x.affine_inverse(); var f: float = _c.f; var tt := 1.0 / maxf(f, 0.01); var ordre := [2, 3, 0, 1]
	var qb := _gq[_bone("dos2")]
	for i in 4:
		var avant := i < 2; var c: String = COTES[i % 2]; var ph := fposmod(_ph + _dec[ordre[i]], 1.0); var s := 1.0; var res := 0.0
		var maison := _pose_maison(i, x)
		if f > 0.0 and ph >= _duty and _lib < 0.6:
			s = (ph - _duty) / (1.0 - _duty)
			if _sw[i] >= 1.0: _pl[i] = inv * (_pw[i] as Vector3)   # le vol se fait dans le repère du corps, l'appui dans celui du monde
			var de := x * (_pl[i] as Vector3); var but := maison + (_vm * _duty * tt * 0.5).limit_length(0.22); if _c.agit > 0.1: but += x.basis * Vector3(sin(_t * 13.0 + i * 2.0) * 0.03, 0, -0.05 + 0.05 * cos(_t * 9.0 + i)) * _c.agit
			var k := s * s * (3.0 - 2.0 * s); k = lerpf(s, k, 0.75); var p: Vector3 = de.lerp(but, k)
			var lev := (0.024 + 0.010 * _mar if avant else 0.018 + 0.008 * _mar) + 0.030 * _tro + (0.075 if avant else 0.055) * _gal
			p.y = lerpf(_h(de), _h(but), k) + lev * sin(PI * pow(s, 0.85)); p.y = maxf(p.y, _h(p)); _pw[i] = p; appui[i] = false
		else:
			if _sw[i] < 1.0: _pw[i].y = _h(_pw[i]); appui[i] = true; pose_patte.emit(i, _pw[i])
			if f > 0.0: res = clampf(ph / _duty, 0.0, 1.0)
			if _lib > 0.6: _pw[i] = maison; _pw[i].y = _h(maison)
		_sw[i] = s
		var loc := inv * (_pw[i] as Vector3); var vol := 0.0 if s >= 1.0 else sin(PI * s)
		# mains et pieds libres : vol, sommeil, mort, avalé
		var pied := 0.0; var flex := 0.0
		if _lib > 0.001:
			var but := _libre(i, avant, qb); loc = loc.lerp(but[0], _lib); pied = but[1] * _lib; flex = but[2] * _lib
		var tl := 1.0 - _lib
		var fort := clampf(0.55 * _mar + 0.85 * _tro + 1.0 * _gal + 0.6 * _c.agit, 0.5, 1.0)
		if s < 1.0: pied += tl * lerpf(-1.25 * fort * (1.0 - smoothstep(0.35, 0.95, s)), 0.22, smoothstep(0.55, 0.9, s)) ; flex += tl * fort * ((1.45 if avant else 0.55) * sin(PI * pow(s, 0.72)))
		else:
			var talon := smoothstep(0.62, 1.0, res) * minf(f, 1.0) * clampf(_vm.length() * 2.0, 0.0, 1.0); pied += -0.85 * talon * tl; flex += 0.10 * talon * tl
			pied += 0.22 * (1.0 - smoothstep(0.0, 0.12, res)) * minf(f, 1.0) * tl if f > 0.0 else 0.0
		if avant: _patte_av(c, loc, pied, flex, vol)
		else: _patte_ar(c, loc, pied, flex)

func _libre(i: int, avant: bool, qb: Quaternion) -> Array:  # cible hors sol : position (modèle), angle du pied, flexion
	var s := -1.0 if i % 2 == 0 else 1.0; var o := _gp[_bone("dos3" if avant else "bassin")]; var p := Vector3.ZERO; var a := 0.0; var fl := 0.0; var g := _pente.z
	match _el:
		"bond":
			var u := clampf((_tb - 0.26) / 0.56, 0.0, 1.0); var r := smoothstep(0.45, 0.95, u)
			p = o + qb * (Vector3(s * 0.036, lerpf(-0.205, -0.30, r), lerpf(-0.17, -0.20, r)) if avant else Vector3(s * 0.045, lerpf(-0.235, -0.20, r), lerpf(0.17, -0.02, r))); a = -0.9 * (1.0 - r) if avant else -0.9 + 0.7 * r; fl = 1.3 * (1.0 - r) if avant else 0.3
		"dort":
			p = o + _ry(-0.2) * (Vector3(s * 0.030 + 0.02, 0, -0.045 + 0.02 * s) if avant else Vector3(s * 0.054, 0, -0.125)); p.y = g + 0.004; a = -0.15; fl = 1.25 if avant else 0.0
		"mort":
			var d := i % 2 == 1; p = o + qb * (Vector3(s * 0.03, -0.262 if d else -0.245, -0.135 if d else -0.075) if avant else Vector3(s * 0.034, -0.262 if d else -0.27, 0.075 if d else 0.015)); a = -0.55; fl = 0.35 if avant else 0.05
			p.y = lerpf(p.y, maxf(p.y - 0.03, g + 0.012), smoothstep(0.6, 1.2, _tb)); p.y = maxf(p.y, g + 0.010)
		_:
			p = o + qb * (Vector3(s * 0.05, -0.21 + 0.05 * sin(_t * 15.0 + i * 1.9), -0.14 + 0.09 * cos(_t * 15.0 + i * 1.9)) if avant else Vector3(s * 0.05, -0.24 + 0.05 * sin(_t * 13.0 + i * 2.3), 0.06 + 0.10 * cos(_t * 13.0 + i * 2.3))); a = -0.5; fl = 0.6
	return [p, a, fl]

func _deux_os(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:  # position de l'articulation du milieu
	var d := c - a; var l := clampf(d.length(), absf(l1 - l2) + 0.004, (l1 + l2) * 0.9985); d = d.normalized(); var p := (pole - d * pole.dot(d)).normalized(); var k := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l); return a + d * k + p * sqrt(maxf(l1 * l1 - k * k, 0.0))

func _patte_av(c: String, ct: Vector3, pied: float, flex: float, vol: float) -> void:
	var o := _bone("omoplate" + c); var b := _bone("bras" + c); var a := _bone("avantbras" + c); var p := _bone("paturon" + c); var t := _bone("patte" + c); var tr := _gq[_bone("dos3")]; var lat := tr * Vector3.RIGHT; var haut := tr * Vector3.UP; var dv := tr * Vector3.FORWARD
	_enfant("omoplate" + c, Quaternion.IDENTITY); var e := _gp[o] + tr * (_r0[b] - _r0[o]); var ang := atan2((ct - e).dot(dv), maxf(-(ct - e).dot(haut), 0.02)) + 0.09   # angle de la patte par rapport au repos
	# l'omoplate glisse et bascule avec la patte ; en appui bas elle dépasse du dos
	var tas: float = clampf(-_c.h / 0.12, 0.0, 1.0) * (1.0 - _c.coul); _enfant("omoplate" + c, _rx(clampf(ang * 0.38, -0.32, 0.36) - 0.16 * tas), Vector3(0, (0.020 * tas - 0.004) * (1.0 - vol), 0)); _gp[b] = _gp[o] + _gq[o] * (_r0[b] - _r0[o])
	var qp := _yaw(tr) * _rx(pied); var bou := ct + qp * (_r0[t] - Vector3(_r0[t].x, 0, _r0[t].z - 0.018))   # boulet : on roule sur la pelote
	var qm := _yaw(tr) * _rx(clampf(ang * 0.8, -0.75, 0.75) * (1.0 - 0.6 * _lib) - flex + 0.25 * tas); var poi := bou - qm * (_r0[t] - _r0[p]); var l1 := _r0[a].distance_to(_r0[b]); var l2 := _r0[p].distance_to(_r0[a])
	for k in 2:  # si la patte est trop courte, le canon se redresse vers l'épaule
		var ex := poi.distance_to(_gp[b]) - (l1 + l2) * 0.995
		if ex <= 0.0: break
		var v := (_gp[b] - bou).normalized(); poi = bou + (poi - bou).normalized().slerp(v, clampf(ex / 0.02, 0.2, 1.0)) * _r0[t].distance_to(_r0[p])
	var cou := _deux_os(_gp[b], poi, l1, l2, tr * Vector3(0.12 if c == "_d" else -0.12, 0.15, 1.0)); _tourne(b, a, cou - _gp[b], lat); _gp[a] = cou; _tourne(a, p, poi - cou, lat); _gp[p] = cou + (poi - cou).normalized() * l2
	_tourne(p, t, bou - _gp[p], lat); _gp[t] = _gp[p] + (bou - _gp[p]).normalized() * _r0[t].distance_to(_r0[p]); _gq[t] = qp

func _patte_ar(c: String, ct: Vector3, pied: float, flex: float) -> void:
	var b := _bone("cuisse" + c); var a := _bone("jambe" + c); var p := _bone("jarret" + c); var t := _bone("pied" + c); var tr := _gq[_bone("bassin")]; var lat := tr * Vector3.RIGHT; _gp[b] = _gp[_bone("bassin")] + tr * (_r0[b] - _r0[_bone("bassin")])
	var ang := atan2((ct - _gp[b]).dot(tr * Vector3.FORWARD), maxf(-(ct - _gp[b]).dot(tr * Vector3.UP), 0.02)) - 0.01; var bas := clampf(-_c.h / 0.22, 0.0, 1.0)
	var qp := _yaw(tr) * _rx(pied); var bou := ct + qp * (_r0[t] - Vector3(_r0[t].x, 0, _r0[t].z - 0.018)); var qm := _yaw(tr) * _rx(clampf(ang * 0.85, -0.9, 0.5) * (1.0 - 0.6 * _lib) - flex + (1.40 if _el == "dort" and _lib > 0.3 else 0.95) * bas * (1.0 if _lib < 0.5 or _el == "dort" else 0.0)); var ja := bou - qm * (_r0[t] - _r0[p]); var l1 := _r0[a].distance_to(_r0[b]); var l2 := _r0[p].distance_to(_r0[a])
	for k in 2:
		var ex := ja.distance_to(_gp[b]) - (l1 + l2) * 0.995
		if ex <= 0.0: break
		var v := (_gp[b] - bou).normalized(); ja = bou + (ja - bou).normalized().slerp(v, clampf(ex / 0.02, 0.2, 1.0)) * _r0[t].distance_to(_r0[p])
	var ge := _deux_os(_gp[b], ja, l1, l2, tr * Vector3(0.22 if c == "_d" else -0.22, 0.25, -1.0)); _tourne(b, a, ge - _gp[b], lat); _gp[a] = ge; _tourne(a, p, ja - ge, lat); _gp[p] = ge + (ja - ge).normalized() * l2
	_tourne(p, t, bou - _gp[p], lat); _gp[t] = _gp[p] + (bou - _gp[p]).normalized() * _r0[t].distance_to(_r0[p]); _gq[t] = qp

func _yaw(q: Quaternion) -> Quaternion:  # cap du tronc ; couché sur le flanc, on garde toute l'orientation
	var f := q * Vector3.FORWARD; var y := _ry(atan2(-f.x, -f.z)) * _rx(_pente.x); return y.slerp(q, _lib * (1.0 if _el != "dort" else 0.0))

func _tete(dt: float) -> void:
	var it := _bone("tete"); var tr := _gq[_bone("dos3")]; var nt := _ry(atan2(-(tr * Vector3.FORWARD).x, -(tr * Vector3.FORWARD).z)); var c := _c.coul as float
	# regard : point demandé, sinon coups d'oeil spontanés à l'arrêt
	var but := Vector2.ZERO
	if regard.is_finite() and etat not in ["dort", "mort", "mord"]:
		var l := nt.inverse() * (global_transform.affine_inverse() * regard - _gp[it]); but = Vector2(clampf(atan2(-l.x, -l.z), -1.25, 1.25), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.8, 0.7))
		if l.z > 0.3 and absf(l.x) < 0.1: but.x = 0.0
	elif vie and etat in ["auto", "guet", "porte"]:
		_rt -= dt
		if _rt < 0.0: _rt = _rng.randf_range(1.2, 4.0); _rf = Vector2(_rng.randf_range(-0.75, 0.75), _rng.randf_range(-0.12, 0.15)) * (1.0 if absf(vitesse) < 0.1 and etat == "auto" else 0.18)
		but = _rf
	but.x += clampf(virage * 0.25 + _lac * 0.12, -0.4, 0.4); _reg = _reg.lerp(but, 1.0 - exp(-dt * (9.0 if regard.is_finite() else 6.0)))
	# tête stable dans l'espace : tangage propre, indépendant du tronc
	var vise := nt * _ry(_reg.x + _c.secL) * _rx(_reg.y + _c.tete + _pente.x * 0.5) * _rz(_c.secR - _reg.x * 0.12); vise = vise.slerp(tr * _rx(_c.tete) * _ry(_c.secL + (0.55 * (1.0 - _kl))), clampf(c, 0.0, 1.0))
	var base := tr.slerp(nt * _rx(_pente.x), 0.55 * (1.0 - c)); var cy: float = _reg.x * 0.35 + _c.lat * (1.0 + 0.9 * c); var i1 := _bone("cou1"); var i2 := _bone("cou2"); var id := _bone("dos3"); var lon := 0.165
	_gp[i1] = _gp[id] + tr * (_r0[i1] - _r0[id])
	var corr := 0.0
	for k in 2:  # deux passes : la seconde corrige la hauteur de la tête
		_gq[i1] = base * _ry(cy) * _rx(_c.cou + corr); _gp[i2] = _gp[i1] + _gq[i1] * (_r0[i2] - _r0[i1]); _gq[i2] = (_gq[i1] * _ry(cy * 0.6) * _rx(_c.cou * 0.25 + corr * 0.4)).slerp(vise, 0.30 * (1.0 - c * 0.5)); _gp[it] = _gp[i2] + _gq[i2] * (_r0[it] - _r0[i2])
		if k == 0:
			var y := _gp[it].y; if _tete_y == 0.0: _tete_y = y
			_tete_y = lerpf(_tete_y, y, 1.0 - exp(-dt * (4.0 if _c.f > 0.0 and etat != "bond" else 14.0))); corr = clampf((_tete_y - y) / lon, -0.22, 0.22) * (1.0 - _lib)
	vise = _gq[i2].slerp(vise, 1.0 - 0.2 * c)
	_gq[it] = vise
	var solt := _pente.z + 0.034; _gp[it].y = lerpf(_gp[it].y, maxf(_gp[it].y, solt + 0.012), clampf(c, 0.0, 1.0))
	_gp[it].y = lerpf(_gp[it].y, maxf(_gp[it].y, solt), _kl)
	_enfant("machoire", _rx(-_c.g))
	# oreilles : posture, frémissements, inertie
	var va := (_tp.inverse() * vise).get_euler() / dt; _tp = vise
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		if vie and etat not in ["mort"] and _rng.randf() < dt * 0.22: _flick[i] = 1.0
		_flick[i] = maxf(0.0, _flick[i] - dt * 4.0); var f: float = sin(_flick[i] * PI * 3.0) * _flick[i] * 0.30
		var a := Vector2(clampf(va.x * 0.03, -0.25, 0.25), clampf(va.z * 0.03, -0.2, 0.2)); _orev[i] += (-(_ore[i] - a) * 900.0 - _orev[i] * 34.0) * minf(dt, 0.02); _ore[i] += _orev[i] * minf(dt, 0.02)
		_enfant("oreille" + COTES[i], _ry(-s * (_c.op * (1.0 - 0.3 * i * sin(_t * 0.7)) + f)) * _rx(_c.oa + _ore[i].x + f * 0.4) * _rz(-s * _c.oe + _ore[i].y))
	prise.transform = Transform3D(Basis(vise), _gp[it] + vise * Vector3(0, -0.044, -0.098) + (_gq[_bone("machoire")] * Vector3(0, -0.004, 0)))

func _queue(dt: float) -> void:
	var x := global_transform; var inv := x.affine_inverse(); var ib := _bone("bassin"); var b := _gq[ib]; var i0 := _bone("queue1"); _gp[i0] = _gp[ib] + b * (_r0[i0] - _r0[ib]); var l := _r0[i0].distance_to(_r0[_bone("queue2")]); var but := [_gp[i0]]; var c: float = _c.coul; var dort := c * (1.0 - _kl)
	var nb := b.slerp(_ry(atan2(-(b * Vector3.FORWARD).x, -(b * Vector3.FORWARD).z)), 0.5 * (1.0 - c)); var bal := (0.10 * _mar + 0.05 * _tro) * sin(TAU * _ph - 0.6)
	for i in 5:
		var a: float = _c.q[i]; var d := Vector3(0, sin(a), cos(a)); d = _ry(bal * (i + 1) * 0.6 - _c.lat * 0.30 * (i + 1) - dort * (0.45 + 0.36 * i)) * d; but.append(but[i] + nb * d * l)
	if _q.is_empty():
		for i in 6: _q.append(x * but[i]); _qv.append(Vector3.ZERO)
	var n := maxi(1, ceili(dt / 0.012)); var h := dt / n; var vb: Vector3 = ((x * (but[0] as Vector3)) - _q[0]) / dt   # l'amortissement suit la croupe : la queue traîne sans s'enrouler
	if not vb.is_finite() or vb.length() > 20.0:       # déplacé d'un coup : la queue le suit d'un bloc
		vb = Vector3.ZERO; for i in 6: _q[i] = x * but[i]; _qv[i] = Vector3.ZERO
	for i in range(1, 6): _q[i] += vb * dt * 0.88
	_q[0] = x * but[0]; var bas := _h(_q[1]); var bout := _h(_q[5])   # deux mesures du sol suffisent pour la queue
	for k in n:
		for i in range(1, 6):
			var r: float = [0, 340.0, 230.0, 160.0, 115.0, 90.0][i]; var cib: Vector3 = x * (but[i] as Vector3); var f: Vector3 = (cib - _q[i]) * r - _qv[i] * (2.0 * sqrt(r) * 0.62); var av: Vector3 = _q[i]; _qv[i] += f * h; var p: Vector3 = _q[i] + _qv[i] * h
			var pr: Vector3 = _q[i - 1]; p = pr + (p - pr).normalized() * l; var y: float = lerpf(bas, bout, (i - 1) * 0.25) + [0, 0.022, 0.036, 0.040, 0.030, 0.012][i]; if p.y < y and _mange < 0.4: p.y = y
			_qv[i] = ((p - av) / h).limit_length(14.0); _q[i] = p
	var lat := b * Vector3.RIGHT
	for i in 5:
		var j := _bone("queue%d" % (i + 1)); if i > 0: _gp[j] = _gp[j - 1] + _gq[j - 1] * (_r0[j] - _r0[j - 1])
		var d: Vector3 = inv.basis * (_q[i + 1] - _q[i]); var v0 := _r0[_bone("queue2")] - _r0[_bone("queue1")]; _gq[j] = (_base(d, lat) * _base(v0, Vector3.RIGHT).inverse()).get_rotation_quaternion()

func _avale() -> void:  # la partie la plus proche du gouffre part en premier : chaque os est tiré, aminci, puis englouti
	var c := global_transform.affine_inverse() * aspire; var t := clampf((_mange - 0.42) / 0.58, 0.0, 1.0); var mn := INF; var mx := 0.0; var tire := smoothstep(0.02, 0.4, _mange)
	for i in range(1, _n): var d := _gp[i].distance_to(c); mn = minf(mn, d); mx = maxf(mx, d)
	for i in range(1, _n):
		var o := (_gp[i].distance_to(c) - mn) / maxf(mx - mn, 0.01); var k := clampf(t * 2.2 - o * 1.2, 0.0, 1.0); var e := k * k * (3.0 - 2.0 * k); var v := c - _gp[i]; var ap := (1.0 - o) * (1.0 - o) * 0.05 * tire
		_gp[i] += v * e + v.normalized() * minf(ap, v.length() * 0.5) * (1.0 - e) + Vector3(sin(_t * 23.0 + i), cos(_t * 19.0 + i * 1.3), sin(_t * 17.0 + i * 0.7)) * 0.05 * e * (1.0 - e)
		_gs[i] *= lerpf(1.0, 0.03, pow(e, 0.8))
	_cache = _mange >= 1.0; _sk.visible = not _cache

func _ecrit() -> void:
	var fo := _fk * _fk * (3.0 - 2.0 * _fk)
	for i in _n:
		var p := _par[i]
		if p < 0: _sk.set_bone_pose_position(i, _gp[i]); _sk.set_bone_pose_rotation(i, _gq[i]); continue
		var q := _gq[p].inverse(); var s := maxf(_gs[p], 0.001)
		_sk.set_bone_pose_position(i, q * (_gp[i] - _gp[p]) / s); var ro := (q * _gq[i]).normalized(); _sk.set_bone_pose_rotation(i, ro.slerp(_fige[i], fo) if fo > 0.0 else ro); _sk.set_bone_pose_scale(i, Vector3.ONE * (_gs[i] / s))
	_gs.fill(1.0)
	if _cache and _mange < 1.0: _cache = false; _sk.visible = true
