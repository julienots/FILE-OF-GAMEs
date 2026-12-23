class_name Pieux extends Node3D
## Le fer enfoui répond : une ligne de barres et de poutrelles tordues crève le sol jusqu'à la cible.
static var _mesh: ArrayMesh
var _mm: MultiMesh
var _b := []         # {p, t, h, b}
var _t := 0.0
var _i := 0
static func maille() -> ArrayMesh:
	if _mesh: return _mesh
	var g := RandomNumberGenerator.new(); g.seed = 11; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7: # faisceau de barres tordues, effilées, rouillées vers le bas
		var a := g.randf() * TAU; var r := 0.0 if k == 0 else g.randf_range(0.05, 0.20); var L := g.randf_range(0.62, 1.0) if k else 1.0; var ep := g.randf_range(0.035, 0.062) if k else 0.11; var tw := g.randf_range(-1.6, 1.6); var nb := 7; var cot := 5 if k else 4; var pr := []
		for i in nb + 1:
			var u := float(i) / nb; var aa := a + tw * u; var ce := Vector3(cos(aa), 0, sin(aa)) * r * (1.0 - 0.55 * u) + Vector3(g.randf_range(-1, 1), 0, g.randf_range(-1, 1)) * 0.012; ce.y = u * L; var e := ep * (1.0 - 0.92 * pow(u, 1.8)); var ro := []; for q in cot: var b := TAU * q / cot + aa * 1.5; ro.append(ce + Vector3(cos(b), 0, sin(b)) * e)
			pr.append(ro)
		for i in nb: for q in cot:
			var q2 := (q + 1) % cot; var P := [pr[i][q], pr[i + 1][q], pr[i + 1][q2], pr[i][q], pr[i + 1][q2], pr[i][q2]]; var n: Vector3 = (P[2] - P[0]).cross(P[1] - P[0]).normalized()
			for v in P: var u: float = v.y / L; var c := Color(0.17, 0.085, 0.045).lerp(Color(0.34, 0.34, 0.36), smoothstep(0.1, 0.6, u + g.randf_range(-0.12, 0.12))); st.set_color(c); st.set_uv(Vector2(lerpf(0.3, 0.95, smoothstep(0.1, 0.5, u)), lerpf(0.85, 0.32, u))); st.set_uv2(Vector2(0, 0)); st.set_normal(n); st.add_vertex(v)
	_mesh = st.commit(); return _mesh
static func jaillir(dep: Vector3, but: Vector3, n: int) -> void:
	var x := Pieux.new(); x.top_level = true; var m := Jeu.moi.monde; var v := but - dep; v.y = 0; var L := clampf(v.length() + 3.0, 10.0, 46.0); var d := v.normalized(); var lat := d.cross(Vector3.UP)
	for i in n:
		var u := float(i + 1) / n; var p := m.sol(dep + d * L * u + lat * sin(i * 1.9) * 0.8); var k := 1.6 + 2.2 * u + (1.4 if i == n - 1 else 0.0)
		for q in 4: var an := randf() * TAU; var ec := 0.0 if q == 0 else randf_range(0.45, 1.1); var pq := m.sol(p + Vector3(cos(an), 0, sin(an)) * ec); var inc := Basis(Vector3(sin(an), 0, -cos(an)), -randf_range(0.12, 0.5) if q else 0.0) * Basis(lat, -0.22); x._b.append({"p": pq - Vector3.UP * 0.25, "t": u * L / 62.0 + q * 0.018, "h": k * (1.0 if q == 0 else randf_range(0.45, 0.8)), "b": inc * Basis(Vector3.UP, randf() * TAU), "c": q == 0, "w": randf_range(0.8, 1.35)})
	Jeu.moi.scene.add_child(x)
func _ready() -> void:
	var o := Objets.foule("", [], [], 0, true); _mm = o.multimesh; _mm.mesh = maille(); _mm.instance_count = _b.size(); o.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(o); for i in _b.size(): _mm.set_instance_custom_data(i, Color(1, 1, 1)); _mm.set_instance_color(i, Color.WHITE); _mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -90, 0)))
func _physics_process(dt: float) -> void:
	_t += dt; var fini := true
	for i in _b.size():
		var b: Dictionary = _b[i]; var t: float = _t - b["t"]; if t < 0: fini = false; continue
		if not b.has("ok"):
			b["ok"] = true
			if b["c"]:
				var c: Vector3 = b["p"] + Vector3.UP * 1.2; _i += 1; Son.la("impact", c, 1, randf_range(0.55, 0.8)); if _i % 2 == 0: FX.gerbe("poussiere", b["p"], 1.0); FX.gerbe("debris", b["p"], 0.7); Son.la("lourd", c, -5, 1.2)
				FX.secouer(0.22, c); for x in Jeu.moi.proches(c, 2.6): x.blesser(62.0 * Etat.degats(), Vector3(randf_range(-0.2, 0.2), 1, randf_range(-0.2, 0.2)), "masse")
				for e in Jeu.moi.engins.duplicate(): if is_instance_valid(e) and not e.tenu and not e.hostile and e.global_position.distance_to(c) < 3.0 and e.masse < 30: e.ia = ""; e.freeze = false; e.linear_velocity = Vector3(randf_range(-3, 3), 9, randf_range(-3, 3)); e.angular_velocity = Vector3(randf_range(-3, 3), 1, randf_range(-3, 3)); e._fin = 14
		var k := (1.0 - pow(1.0 - clampf(t / 0.13, 0, 1), 3)) * (1.0 + 0.16 * sin(clampf(t / 0.3, 0, 1) * PI) * exp(-t * 5)); if t > 3.2: k = 1.0 - smoothstep(3.2, 4.1, t)
		if t < 4.1: fini = false
		var h: float = b["h"]; _mm.set_instance_transform(i, Transform3D(b["b"] * Basis.from_scale(Vector3(h * 0.62 * b["w"], h, h * 0.62 * b["w"])), b["p"] - b["b"].y * h * (1.0 - k)))
	if fini: queue_free()
