extends Node3D
## Un vol d’oies sauvages en V : corps lissés, ailes battues par le shader. Elles ouvrent la route, et elles se mangent.
var jeu: Node3D
var chemin: Array = []                # points au sol ; elles volent au-dessus
var haut := 34.0
var allure := 9.0
var s := 0.0                          # mètres parcourus
var oies: Array = []
var fuit := false
var _long := 0.0
var _cri := 1.0
static var _m: ArrayMesh
static func _dessin() -> ArrayMesh:
	if _m: return _m
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Corps : z, rayon, hauteur. Le bec est vers -Z, le cou tendu.
	var c := [[-.62, .004, .02], [-.56, .018, .02], [-.52, .030, .022], [-.47, .031, .02], [-.42, .021, .01], [-.28, .020, .0], [-.16, .034, -.005], [-.08, .070, -.01], [.04, .100, -.015], [.16, .096, -.01], [.28, .062, .005], [.36, .030, .015], [.42, .006, .02]]; var N := 10
	for k in c.size() - 1:
		for i in N:
			var q := []
			for z: Array in [[k, i], [k + 1, i], [k + 1, i + 1], [k, i + 1]]:
				var a: float = TAU * (z[1] % N) / N; var e: Array = c[z[0]]; q.append(Vector3(cos(a) * e[1], e[2] + sin(a) * e[1] * .92, e[0]))
			var t := Color(.16, .13, .11).lerp(Color(.62, .57, .50), smoothstep(2.0, 8.0, k)) if k > 1 else Color(.80, .42, .16)
			for o in [0, 2, 1, 0, 3, 2]: st.set_color(Color(t, 0.0)); st.add_vertex(q[o])
	# Ailes et queue : lames bombées, alpha = part de battement
	for cote: float in [-1.0, 1.0]:
		var b := [[.05, -.10, .16], [.24, -.13, .15], [.46, -.12, .12], [.66, -.05, .10], [.82, .03, .10], [.90, .09, .11]]
		for k in b.size() - 1:
			var p := []; for z: Array in [[k, 1], [k + 1, 1], [k + 1, 2], [k, 2]]: p.append([Vector3(b[z[0]][0] * cote, .03 + .03 * sin(b[z[0]][0] * 3.0), b[z[0]][z[1]]), b[z[0]][0] / .9])
			for o in ([0, 1, 2, 0, 2, 3] if cote > 0 else [0, 2, 1, 0, 3, 2]): st.set_color(Color(Color(.40, .36, .32).lerp(Color(.13, .11, .10), p[o][1]), p[o][1])); st.add_vertex(p[o][0])
	for o in [Vector3(-.03, .015, .36), Vector3(.03, .015, .36), Vector3(.09, .015, .54), Vector3(-.03, .015, .36), Vector3(.09, .015, .54), Vector3(-.09, .015, .54)]: st.set_color(Color(.85, .82, .78, 0)); st.add_vertex(o)
	st.index(); st.generate_normals(); _m = st.commit(); return _m
func _ready() -> void:
	var sh: Shader = load("res://shaders/oie.gdshader")
	for i in 9:
		var m := MeshInstance3D.new(); m.mesh = _dessin(); var s2 := ShaderMaterial.new(); s2.shader = sh; s2.set_shader_parameter("dephase", i * 1.7); m.material_override = s2; m.scale = Vector3.ONE * 1.5; add_child(m); oies.append({"n": m, "r": ceili(i / 2.0), "c": (1.0 if i % 2 else -1.0), "avale": false})
	for k in chemin.size() - 1: _long += Vector2(chemin[k].x, chemin[k].z).distance_to(Vector2(chemin[k + 1].x, chemin[k + 1].z))
	_pose(0.0)
func fini() -> bool: return s >= _long
func ou(d: float) -> Vector3:
	if d < 0.0: return chemin[0] + (chemin[0] - chemin[1]).normalized() * -d
	for k in chemin.size() - 1:
		var a: Vector3 = chemin[k]; var b: Vector3 = chemin[k + 1]; var l := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)); if d <= l or k == chemin.size() - 2: return a.lerp(b, d / l)
		d -= l
	return chemin[-1]
func tete() -> Vector3: return oies[0].n.global_position if not oies[0].avale else (oies.filter(func(o): return not o.avale)[0].n.global_position if vivantes() > 0 else global_position)
func vivantes() -> int: return oies.filter(func(o): return not o.avale).size()
func proche(p: Vector3, r: float) -> Dictionary:
	var m := {}; for o in oies: if not o.avale and o.n.global_position.distance_to(p) < r: r = o.n.global_position.distance_to(p); m = o
	return m
func _pose(k: float) -> void:
	for o in oies:
		if o.avale: continue
		var d: float = s - o.r * 2.3; var p := ou(d); var q := ou(d + 4.0); var f := Vector3(q.x - p.x, 0, q.z - p.z).normalized(); var c := Vector3(-f.z, 0, f.x)
		var y: float = maxf(jeu.haut(p.x, p.z), jeu.haut(q.x, q.z)) + haut + .5 * sin(s * .06 + o.r); var but: Vector3 = Vector3(p.x, y, p.z) + c * o.c * o.r * 1.7
		if fuit: but += c * o.c * 14.0 + Vector3.UP * 10.0
		o.n.global_position = but if k <= 0.0 else o.n.global_position.lerp(but, 1.0 - exp(-k)); o.n.global_basis = Basis.looking_at(f, Vector3.UP).scaled(Vector3.ONE * 1.5)
func _process(dt: float) -> void:
	s += allure * dt; _pose(dt * (1.2 if fuit else 3.0)); _cri -= dt
	if _cri < 0.0: _cri = randf_range(1.2, 3.4); Son.joue("oies", tete(), 2.0, randf_range(.95, 1.06))
