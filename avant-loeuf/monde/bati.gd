extends Node3D
## Les constructions (outils/blender/batiments.py) : maillages, matières, collisions, pièces mobiles.
const GLB := "res://matieres/batiments.glb"
## Portée d'affichage des morceaux de détail (m).
const PORTEE := {"poulailler_detail": 14.0, "litiere": 30.0, "grange_foin": 65.0, "grillage": 90.0, "linge": 120.0, "vitres_poulailler": 40.0}
const SANS_OMBRE := ["poulailler_detail", "litiere", "grillage", "grillage_portail", "vitres_poulailler", "vitres_maison", "eaux", "grange_foin"]

var points := {}
var mat: ShaderMaterial
var mat_fenetre: ShaderMaterial
var mat_eau: ShaderMaterial
var mat_grillage: ShaderMaterial
var mailles := {}
var pieces := {}          # nom -> nœud mobile
var _repos := {}
var _bruit: Texture2D

func charge(sol: Node3D) -> void:
	_bruit = sol.tex["m_bruit"]
	mat = _mat("bati"); mat.set_shader_parameter("col", load("res://matieres/bati_col.jpg")); mat.set_shader_parameter("rel", load("res://matieres/bati_nor.webp"))
	var linge: ShaderMaterial = mat.duplicate(); linge.set_shader_parameter("echelle", 4.0); linge.set_shader_parameter("vent", 1.0); linge.set_shader_parameter("mousse", 0.0)
	mat_fenetre = _mat("fenetre")
	mat_grillage = _mat("grillage"); mat_grillage.set_shader_parameter("tex", load("res://matieres/grillage.png"))
	mat_eau = _mat("eau"); sol.branche(mat_eau)
	var ma := {"linge": linge, "vitres_maison": mat_fenetre, "vitres_poulailler": _mat("vitre"), "grillage": mat_grillage, "grillage_portail": mat_grillage, "eaux": mat_eau}
	var d: Dictionary = (load("res://matieres/batiments.json") as JSON).data
	points = d["points"]
	var sc: Node = (load(GLB) as PackedScene).instantiate()
	for n: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		mailles[String(n.name)] = n.mesh
		if String(n.name) in ["poteau_electrique", "piquet", "balle_ronde"]: continue
		var m := MeshInstance3D.new(); m.name = n.name; m.mesh = n.mesh; m.material_override = ma.get(String(n.name), mat)
		if String(n.name) in SANS_OMBRE: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if PORTEE.has(String(n.name)):
			m.visibility_range_end = PORTEE[String(n.name)]
		add_child(m); pieces[String(n.name)] = m
	sc.free()
	# Collisions
	var corps := StaticBody3D.new(); corps.name = "Bati"; corps.collision_layer = 1; corps.collision_mask = 0; add_child(corps)
	for b: Dictionary in d["boites"]: corps.add_child(_boite(b))
	# Pièces mobiles, chacune avec sa collision
	_mobile("trappe", points["trappe_pos"], Vector3(0, .30, 0), Vector3(.47, .60, .03))
	_mobile("porte", points["porte_pos"], Vector3(-.42, .9, 0), Vector3(.84, 1.8, .04))
	_mobile("portail", points["portail_pos"], Vector3(0, .75, -.5), Vector3(.06, 1.5, 1.0))
	pieces["grillage_portail"].reparent(pieces["portail"], false); pieces["grillage_portail"].position = Vector3.ZERO
	_mobile("planche_trou", [points["trou"][0], 0.0, points["trou"][2] + .06], Vector3(0, .22, 0), Vector3(.8, .46, .05))

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://monde/%s.gdshader" % n); m.set_shader_parameter("bruit", _bruit); return m

static func _boite(b: Dictionary) -> CollisionShape3D:
	var s := CollisionShape3D.new(); var f := BoxShape3D.new(); f.size = Vector3(b["t"][0], b["t"][1], b["t"][2]); s.shape = f
	var k: Array = b["b"]
	s.transform = Transform3D(Basis(Vector3(k[0], k[1], k[2]), Vector3(k[3], k[4], k[5]), Vector3(k[6], k[7], k[8])).orthonormalized(), Vector3(b["c"][0], b["c"][1], b["c"][2]))
	return s

func _mobile(n: String, p: Array, c: Vector3, t: Vector3) -> void:
	var m: MeshInstance3D = pieces[n]
	m.position = Vector3(p[0], p[1], p[2]); _repos[n] = m.transform
	var a := AnimatableBody3D.new(); a.collision_layer = 1; a.collision_mask = 0; a.sync_to_physics = false; a.name = "Corps"
	var s := CollisionShape3D.new(); var f := BoxShape3D.new(); f.size = t; s.shape = f; s.position = c; a.add_child(s); m.add_child(a)

func bouge(n: String, t: Transform3D, duree: float) -> Tween:
	## Amène une pièce mobile à sa position fermée composée avec t.
	var m: Node3D = pieces[n]; var a := m.transform; var b: Transform3D = _repos[n] * t
	if duree <= 0.0: m.transform = b; return null
	var w := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	w.tween_method(func(k: float): m.transform = a.interpolate_with(b, k), 0.0, 1.0, duree)
	return w

func qualite(n: int) -> void:
	for k: String in PORTEE:
		if pieces.has(k): pieces[k].visibility_range_end = PORTEE[k] * [.6, .8, 1.0, 1.4][n]
