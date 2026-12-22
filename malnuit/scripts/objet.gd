class_name Objet extends Node3D
## Un objet que la Malnuit peut hanter. Chute, vol et casse calculés à la main : jamais d'objet perdu dans un mur.
const Props = preload("res://kit/props/props.gd")
const FRAGILES := ["assiette", "tasse", "theiere", "vase", "cruche", "bol", "bouteille_a", "bouteille_b", "bouteille_c", "miroir", "lanterne", "buste"]
const METAL := ["marmite", "bougeoir", "bougeoir_double", "chandelier", "hache", "pioche", "pelle", "machette", "fusil", "poele"]
static var _mats := {}

var genre := ""            # jeter, renverser, casser, tomber, secouer, secouer_fort, porte, lampe, feu
var modele := ""
var aime := ""
var maison: Maison
var piece := 0
var corps: MeshInstance3D
var centre := Vector3.ZERO
var taille := Vector3.ONE * 0.4
var allume := false
var detruit := false
var defait := false        # renversé ou lancé, sera rangé au matin
var ouverte := false
var sens := 1.0
var entree := false
var lumiere: OmniLight3D
var _feu: MeshInstance3D
var _halo: MeshInstance3D
var _e := 0.0
var _etat := ""
var _v := Vector3.ZERO
var _w := Vector3.ZERO
var _t := 0.0
var _axe := Vector3.RIGHT
var _pivot := Vector3.ZERO
var _ang := 0.0
var _va := 0.0
var _base: Transform3D
var _rebonds := 0
var _auto := 0.0
var _porte_a := 0.0
var _cible := false
var _toile: Node3D

static func matiere(planche: int, cible: bool) -> ShaderMaterial:
	var k := planche * 2 + int(cible)
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/meuble.gdshader")
		for c in [["albedo_tex", "col"], ["normal_tex", "nor"], ["orm_tex", "orm"]]:
			m.set_shader_parameter(c[0], load("res://kit/props/props%d_%s.jpg" % [planche, c[1]]))
		m.set_shader_parameter("cible", 1.0 if cible else 0.0)
		_mats[k] = m
	return _mats[k]

func pret() -> void:
	_base = transform
	if modele != "":
		var c: Dictionary = Props.catalog()[modele]
		corps = MeshInstance3D.new()
		corps.mesh = c["mesh"]
		corps.material_override = matiere(c["planche"], false)
		corps.layers = maison.pieces[piece]["couche"]
		add_child(corps)
		taille = c["taille"]
		centre = Vector3(0, taille.y / 2, 0)
	set_process(false)

func portrait(n: int) -> void:
	Props.portrait(corps, Transform3D.IDENTITY, n)
	for e in corps.get_children(): e.layers = corps.layers

func flamme(pos: Vector3, couche: int, energie: float, portee: float, foyer := false) -> void:
	lumiere = OmniLight3D.new()
	lumiere.position = pos + (Vector3(0.45 * (-1.0 if maison and maison.mir else 1.0), 0.3, 0) if foyer else Vector3(0, 0.22, 0))
	lumiere.light_color = Color("ff8a3c") if foyer else Color("ffb066")
	lumiere.light_energy = energie
	lumiere.omni_range = portee
	lumiere.omni_attenuation = 1.25
	lumiere.light_cull_mask = couche
	lumiere.shadow_enabled = false
	lumiere.shadow_bias = 0.06
	lumiere.light_specular = 0.4
	add_child(lumiere)
	_e = energie
	_feu = MeshInstance3D.new()
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://kit/fire.gdshader")
	q.material = m
	q.center_offset = Vector3(0, 0.5, 0)
	_feu.mesh = q
	_feu.position = pos
	_feu.scale = Vector3(0.75, 0.62, 0.75) if foyer else Vector3(0.05, 0.1, 0.05)
	_feu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_feu)
	if foyer:
		_feu.position = pos + Vector3(-0.05, -0.2, 0)
		for z in [-0.28, 0.26]:
			var f := _feu.duplicate()
			f.position += Vector3(0.05, 0, z)
			f.scale *= 0.75
			_feu.add_child(f)
			f.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.75), Vector3(0.05, 0, z / 0.75))
	_halo = Fx.halo(self, pos + Vector3(0, 0.05, 0), 1.5 if foyer else 0.55, Color(1.0, 0.5, 0.2, 0.30))
	centre = pos
	allume = true
	if lumiere: set_process(true)

func eteindre() -> void:
	if not allume: return
	allume = false
	_feu.visible = false; _halo.visible = false; lumiere.visible = false
	Fx.bouffee(self, to_global(centre), Color(0.6, 0.62, 0.66, 0.35), 8, 0.3, 1.8, 0.35)
	if maison: maison.vitres()

func eteindre_vite() -> void:
	if not allume: return
	allume = false
	_feu.visible = false; _halo.visible = false; lumiere.visible = false

func allumer() -> void:
	if allume or detruit: return
	allume = true
	_feu.visible = true; _halo.visible = true; lumiere.visible = true
	set_process(true)
	if maison: maison.vitres()

func cibler(oui: bool) -> void:
	if _cible == oui or corps == null: return
	_cible = oui
	if modele != "": corps.material_override = matiere(Props.catalog()[modele]["planche"], oui)

func point() -> Vector3: return to_global(centre) if _etat == "" or modele == "" else corps.global_transform * centre

func dispo() -> bool:
	if _etat != "" or detruit: return false
	match genre:
		"lampe", "feu": return allume
		"porte": return true
		"secouer", "secouer_fort": return true
	return not defait

func verbe() -> String:
	match genre:
		"lampe", "feu": return "Souffler"
		"porte": return "Claquer"
		"jeter": return "Lancer"
		"renverser": return "Renverser"
		"casser", "secouer_fort": return "Briser"
		"tomber": return "Décrocher"
	return "Secouer"

## Renvoie ce que ça provoque : type, portée du bruit (m), peur, personne à qui l'objet est cher.
func hanter(par: Vector3) -> Dictionary:
	var r := {"type": genre, "bruit": 7.0, "peur": 12.0, "aime": "", "pos": point(), "objet": self}
	_t = 0.0
	var loc := maison.to_local(par) if maison else par
	match genre:
		"lampe", "feu":
			eteindre()
			Son.joue("souffle_flamme", point())
			r["bruit"] = 5.0; r["peur"] = 9.0 if genre == "lampe" else 13.0
			return r
		"porte":
			_auto = 0.0
			ouverte = not ouverte
			_etat = "claque"
			_porte_a = rotation.y
			Son.joue("claque", point(), 2.0)
			r["bruit"] = 13.0; r["peur"] = 13.0
		"jeter":
			var dir := (position - loc)
			dir.y = 0.0
			if dir.length() < 0.1: dir = Vector3(randf() - 0.5, 0, randf() - 0.5)
			dir = dir.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
			_v = dir * randf_range(2.6, 4.4) + Vector3.UP * randf_range(1.8, 3.0)
			_w = Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
			_etat = "vol"; _rebonds = 0; defait = true
			r["bruit"] = 10.0; r["peur"] = 15.0
		"renverser", "casser":
			var dir := basis.z.normalized()
			if taille.y < 1.05 and genre == "renverser":
				dir = position - loc
				dir.y = 0.0
				dir = dir.normalized() if dir.length() > 0.05 else basis.z.normalized()
			var ldir := basis.inverse() * dir
			_axe = Vector3.UP.cross(ldir).normalized()
			_pivot = Vector3(clampf(ldir.x * 9.0, -1, 1) * taille.x / 2, 0, clampf(ldir.z * 9.0, -1, 1) * taille.z / 2) * 0.9
			_ang = 0.0; _va = 0.9 if taille.y > 1.2 else 1.8
			_etat = "chute"; _rebonds = 0; defait = true
			Son.joue("grince_bois", point(), -2.0)
			r["bruit"] = 14.0 if taille.y > 1.2 else 10.0; r["peur"] = 20.0 if taille.y > 1.2 else 14.0
		"tomber":
			_v = basis.z * 0.5; _w = basis.x * 2.0
			_etat = "vol"; _rebonds = 0; defait = true
			r["bruit"] = 11.0; r["peur"] = 15.0
		"secouer":
			_etat = "tremble"
			Son.joue("tremble", point())
			r["bruit"] = 9.0; r["peur"] = 14.0
		"secouer_fort":
			_etat = "tremble"
			Son.joue("tremble", point())
			r["bruit"] = 12.0; r["peur"] = 16.0
	if aime != "":
		detruit = true
		r["aime"] = aime
		r["peur"] += 14.0
	set_process(true)
	return r

func ouvrir(pour := 1.4) -> void:
	if genre != "porte": return
	if not ouverte and _etat == "":
		ouverte = true
		Son.joue("porte", point(), -7.0)
	_auto = pour
	set_process(true)

func remettre() -> void:
	if aime != "" and detruit: return
	if genre == "porte":
		ouverte = false; rotation.y = _base.basis.get_euler().y; _etat = ""
		return
	if defait:
		defait = false; _etat = ""; detruit = false
		transform = _base
		corps.transform = Transform3D.IDENTITY
		corps.visible = true

func casser_deja() -> void:
	## Reprise d'une partie : l'objet aimé est déjà perdu.
	detruit = true; defait = true
	if corps: corps.visible = false

func _briser() -> void:
	var c := Color("cfc6b4")
	if modele.begins_with("bouteille"): c = Color("28382c")
	elif modele == "miroir": c = Color("aab8c4")
	elif not modele in FRAGILES: c = Color("5a4029")
	Fx.eclats(maison, corps.global_transform * centre, c, clampi(int(taille.length() * 34), 12, 44), clampf(taille.length() * 0.13, 0.045, 0.2), 2.6, corps.layers)
	Fx.bouffee(maison, corps.global_transform * centre, Color(0.5, 0.46, 0.4, 0.3), 8, maxf(0.4, taille.length() * 0.5), 1.4, 0.6)
	Son.joue("verre" if modele.begins_with("bouteille") or modele == "miroir" else ("faience" if modele in FRAGILES else "bois_brise"), corps.global_position, 1.0)
	corps.visible = false
	_etat = ""

func _choc(f: float) -> void:
	Son.joue("metal" if modele in METAL else "choc_bois", corps.global_position, linear_to_db(clampf(f, 0.15, 1.0)))

func _process(dt: float) -> void:
	_t += dt
	var actif := false
	if allume:
		actif = true
		var v := 0.88 + 0.08 * sin(_t * 9.0 + position.x * 7.0) + 0.07 * sin(_t * 15.3 + position.z * 5.0)
		lumiere.light_energy = _e * v
	match _etat:
		"vol":
			actif = true
			dt = minf(dt, 0.033)
			_v.y -= 9.8 * dt
			position += _v * dt
			rotate(_w.normalized(), _w.length() * dt)
			var p := maison.pieces[piece]
			var xa := minf(maison.X(p["x0"]), maison.X(p["x1"])) + 0.1
			var xb := maxf(maison.X(p["x0"]), maison.X(p["x1"])) - 0.1
			var mur := false
			if position.x < xa or position.x > xb: _v.x *= -0.35; position.x = clampf(position.x, xa, xb); mur = true
			if position.z < p["z0"] + 0.1 or position.z > p["z1"] - 0.1: _v.z *= -0.35; position.z = clampf(position.z, p["z0"] + 0.1, p["z1"] - 0.1); mur = true
			var sol: float = p["y"] + 0.03
			var touche := position.y <= sol and _v.y < 0.0
			if (mur or touche) and (modele in FRAGILES or aime != "" and not modele in METAL):
				_briser()
			elif touche:
				position.y = sol
				_choc(absf(_v.y) / 4.0)
				_rebonds += 1
				_v.y *= -0.32; _v.x *= 0.6; _v.z *= 0.6; _w *= 0.5
				if _rebonds > 3:
					_etat = ""
					# Repos : couché sur le grand côté.
					var y := basis.y.normalized()
					var plat := Vector3(y.x, 0, y.z).normalized() if Vector2(y.x, y.z).length() > 0.1 else Vector3.RIGHT
					if taille.y > maxf(taille.x, taille.z): 
						var q := Quaternion(y, plat)
						basis = Basis(q) * basis
						position.y = sol + minf(taille.x, taille.z) / 2 - 0.03
			elif mur: _choc(0.7)
		"chute":
			actif = true
			_va += (3.2 + 7.0 * sin(_ang)) * dt / maxf(0.55, taille.y * 0.7)
			_ang += _va * dt
			var fin := PI / 2 - 0.02
			if _ang > fin:
				_ang = fin
				_rebonds += 1
				if _rebonds == 1:
					Son.joue("chute", corps.global_position, 0.0 if taille.y > 1.2 else -6.0)
					Fx.bouffee(maison, to_global(centre), Color(0.5, 0.46, 0.4, 0.28), 12, 0.9, 1.6, 0.8)
					if genre == "casser" or (aime != "" and not modele in ["rouet", "horloge"]) or modele in FRAGILES:
						_briser()
						set_process(allume)
						return
				_va *= -0.22
				if _rebonds > 3: _etat = ""
			corps.transform = Transform3D(Basis.IDENTITY, _pivot) * Transform3D(Basis(_axe, _ang), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -_pivot)
		"tremble":
			actif = true
			var k := sin(minf(_t / 1.1, 1.0) * PI)
			corps.position = Vector3(sin(_t * 71.0), absf(sin(_t * 47.0)) * 0.8, cos(_t * 63.0)) * 0.018 * k
			corps.rotation = Vector3(sin(_t * 53.0), 0, cos(_t * 59.0)) * 0.018 * k
			if _t > 1.1:
				corps.transform = Transform3D.IDENTITY
				_etat = ""
				if aime != "" and genre == "secouer_fort": _briser()
		"claque":
			actif = true
			var but := _base.basis.get_euler().y + (1.65 * sens if ouverte else 0.0)
			rotation.y = move_toward(rotation.y, but, dt * 9.5)
			if absf(angle_difference(rotation.y, but)) < 0.01:
				_etat = ""
				_auto = 0.0
	if genre == "porte" and _etat == "":
		if _auto > 0.0:
			actif = true
			_auto -= dt
			if _auto <= 0.0: ouverte = false
		var but := _base.basis.get_euler().y + (1.65 * sens if ouverte else 0.0)
		if absf(angle_difference(rotation.y, but)) > 0.004:
			actif = true
			rotation.y = lerp_angle(rotation.y, but, 1.0 - exp(-7.0 * dt))
	if not actif: set_process(false)
