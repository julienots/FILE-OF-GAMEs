class_name Levitation extends Node3D
## Toute la rue s'arrache et flotte autour d'Iskar : voitures, soldats, lampadaires, plaques de bitume. Puis tout retombe.
const R := 44.0
var t := 0.0
var fin := false
var _l := []           # {n, p, h, g}
var _dal: MultiMesh
var _d := []
var _lam := []         # lampadaires {i, xf, h, g}
var _c := Vector3.ZERO
var _tf := 0.0
func _ready() -> void:
	top_level = true; var j := Jeu.moi; var jo := j.joueur; _c = jo.global_position; _prendre()
	for k in j.monde.lampes.size(): var x: Transform3D = j.monde.lampes[k]; if x.origin.distance_to(_c) < R and not j.monde.lampes_mortes.has(k): _lam.append({"i": k, "xf": x, "h": randf_range(4, 11), "g": randf() * TAU, "r": Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()}); j.monde.lampes_mortes[k] = true
	var g := RandomNumberGenerator.new(); g.randomize(); var o := Objets.foule("", [], [], 0, true); _dal = o.multimesh; _dal.mesh = dalle(); _dal.instance_count = 46; o.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(o)
	for i in 46: var a := i * 2.39996; var r := 6.0 + sqrt((i + 0.5) / 46.0) * (R - 12); var p := j.monde.sol(_c + Vector3(cos(a) * r, 0, sin(a) * r)); _dal.set_instance_custom_data(i, Color.WHITE); _dal.set_instance_color(i, Color.WHITE); _d.append({"p": p, "s": g.randf_range(0.7, 2.4), "h": g.randf_range(2.5, 13.0) * (0.6 + 0.4 * r / R), "g": g.randf() * TAU, "t": r * 0.022, "v": Vector3(g.randf_range(-1, 1), g.randf_range(-1, 1), g.randf_range(-1, 1)).normalized()})
## Plaque de chaussée arrachée, avec ses fers à béton.
static var _dm: ArrayMesh
static func dalle() -> ArrayMesh:
	if _dm: return _dm
	var g := RandomNumberGenerator.new(); g.seed = 5; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 11; var h := []; var b := []
	for i in N: var a := TAU * i / N; var r := g.randf_range(0.62, 1.05); h.append(Vector3(cos(a) * r, 0.0, sin(a) * r)); b.append(Vector3(cos(a) * r * g.randf_range(0.55, 0.85), -g.randf_range(0.22, 0.5), sin(a) * r * g.randf_range(0.55, 0.85)))
	var tri := func(p: Array, c: Color, ru: float, me := 0.0): var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized(); for v in p: st.set_color(c * g.randf_range(0.85, 1.1)); st.set_uv(Vector2(me, ru)); st.set_uv2(Vector2.ZERO); st.set_normal(n); st.add_vertex(v)
	var bi := Color(0.085, 0.085, 0.09); var te := Color(0.20, 0.155, 0.11)
	for i in N: var k := (i + 1) % N; tri.call([Vector3.ZERO, h[i], h[k]], bi, 0.92); var mi: Array = [h[i] * 0.98 + Vector3(0, -0.10, 0), h[k] * 0.98 + Vector3(0, -0.10, 0)]; tri.call([h[i], mi[0], mi[1]], bi * 1.3, 0.95); tri.call([h[i], mi[1], h[k]], bi * 1.3, 0.95); tri.call([mi[0], b[i], b[k]], te, 1.0); tri.call([mi[0], b[k], mi[1]], te, 1.0); tri.call([b[i], Vector3(0, -0.55, 0), b[k]], te * 0.7, 1.0)
	for i in 6: var a := g.randf() * TAU; var p := Vector3(cos(a) * 0.7, -0.09, sin(a) * 0.7); var q := p * g.randf_range(1.5, 1.9) + Vector3(0, g.randf_range(-0.35, 0.3), 0); var l := (q - p).cross(Vector3.UP).normalized() * 0.018; var u := Vector3(0, 0.03, 0); tri.call([p - l, q, p + l], Color(0.25, 0.13, 0.08), 0.6, 0.8); tri.call([p + l, q, p + u], Color(0.25, 0.13, 0.08), 0.6, 0.8); tri.call([p + u, q, p - l], Color(0.25, 0.13, 0.08), 0.6, 0.8)
	_dm = st.commit(); return _dm
func _prendre() -> void:
	var j := Jeu.moi; var pris := _l.map(func(x): return x["n"])
	for e in j.engins: if is_instance_valid(e) and not e.tenu and not e.epave and not e in pris and e.global_position.distance_to(_c) < R and e.masse <= Etat.masse() and e.genre != "eclat" and _l.size() < 34: e.saisir(); _l.append({"n": e, "p": e.global_position, "h": randf_range(5, 13), "g": randf() * TAU, "t": t})
	for s in j.cibles.duplicate(): if is_instance_valid(s) and s is Soldat and s.vivant and not s.tenu and not s in pris and s.global_position.distance_to(_c) < R and _l.size() < 40: s.saisir(); _l.append({"n": s, "p": s.global_position, "h": randf_range(3, 9), "g": randf() * TAU, "t": t})
func _physics_process(dt: float) -> void:
	t += dt; var j := Jeu.moi; if fin: _tf += dt
	elif int(t * 2) != int((t - dt) * 2): _prendre()
	for x in _l:
		var n = x["n"]; if not is_instance_valid(n) or not n.tenu: continue
		var k := smoothstep(0, 2.2, t - x["t"]); var p: Vector3 = x["p"]; var v := p - _c; v.y = 0; if v.length() < 7: p = Vector3(_c.x, p.y, _c.z) + (v.normalized() if v.length() > 0.2 else Vector3.FORWARD) * 7.0
		n.but = p + Vector3.UP * (x["h"] * k + sin(t * 0.9 + x["g"]) * 0.5)
	var lm: MultiMesh = j.monde.mm_lampes
	for q in _lam:
		var x: Transform3D = q["xf"]; var k := smoothstep(0.2, 2.6, t) if not fin else 0.0; var a: float = q["g"]; var b := Basis(q["r"], (0.5 * k + 0.12 * sin(t * 0.7 + a)) if not fin else 1.45) * x.basis; var y: float = q["h"] * k; if fin: y = maxf(0.15, q["h"] - 22.0 * _tf * _tf)
		if fin and y > 0.2: b = Basis(q["r"], 0.6 + _tf * 1.3) * x.basis
		lm.set_instance_transform(q["i"], Transform3D(b, x.origin + Vector3.UP * y))
	for i in _d.size():
		var q: Dictionary = _d[i]; var k := smoothstep(0, 1.6, t - q["t"]); var y: float = q["h"] * k + sin(t * 0.8 + q["g"]) * 0.3 * k; var s: float = q["s"]; if fin: y = q["h"] - 26.0 * _tf * _tf; s *= 1.0 - smoothstep(0.9, 1.9, _tf)
		if k <= 0 or s < 0.01: _dal.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -90, 0))); continue
		_dal.set_instance_transform(i, Transform3D(Basis(q["v"], (0.35 + 0.25 * sin(t * 0.5 + q["g"])) * k + (_tf * 2 if fin else 0.0)).scaled(Vector3.ONE * s), q["p"] + Vector3.UP * maxf(y, -0.2)))
		if not fin and k < 0.3 and i % 5 == 0 and not q.has("f"): q["f"] = 1; FX.gerbe("poussiere", q["p"], 1.4); FX.gerbe("debris", q["p"], 0.8); Son.la("lourd", q["p"], -6, randf_range(0.7, 1.1))
	if fin and _tf > 2.0: queue_free()
func abattre() -> void:
	if fin: return
	fin = true; var j := Jeu.moi; var jo := j.joueur; var cb = jo.cible if jo.cible and is_instance_valid(jo.cible) and not jo.cible is Soldat else null; var i := 0
	for x in _l:
		var n = x["n"]; if not is_instance_valid(n) or not n.tenu: continue
		i += 1; if cb and n is Engin and i % 2 == 0: n.lancer((cb.centre() - n.global_position).normalized(), 52.0)
		else: n.lancer((Vector3.DOWN + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))).normalized(), 40.0)
	j.zone(jo.global_position, R * 0.7, 150.0 * Etat.degats(), 0); FX.anneau(j.monde.sol(_c) + Vector3.UP * 0.4, R, Color(1, 0.6, 0.3), 0.9); FX.distord(jo.centre(), R * 0.8, 0.9); FX.secouer(1.0); Son.joue("lourd", 8, 0.5); Son.joue("explosion", 2, 0.6); Etat.vibrer(350)
	for k in 8: var a := TAU * k / 8; FX.gerbe("poussiere", j.monde.sol(_c + Vector3(cos(a), 0, sin(a)) * 16), 4.0)
