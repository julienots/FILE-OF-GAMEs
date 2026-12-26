class_name Sillage extends Node3D
## Ce que le vol laisse derrière lui : foudre du marteau, vapeur aux pointes de la cape, air qui file, cône de choc.
const N := 26
var th: Thor; var _r: MeshInstance3D; var _mr: ShaderMaterial; var _v: MeshInstance3D; var _mv: ShaderMaterial; var _c: MeshInstance3D; var _mc: ShaderMaterial
var _p := PackedVector3Array(); var _f := 0.0; var _choc := 9.0; var _dir := Vector3.FORWARD; var _pose := Vector3.ZERO; var _ok := false; var _pas := 0.0
func preparer(h: Thor) -> void:
	th = h; top_level = true; _p.resize(N * 3)
	_mr = _mat("sillage"); _mr.set_shader_parameter("bruit", h.mo.bruit); _r = _noeud(_ruban(), _mr); _mv = _mat("filant"); _v = _noeud(Monde.nuee(90, 21), _mv)
	var k := CylinderMesh.new(); k.top_radius = 0.10; k.bottom_radius = 1.0; k.height = 1.0; k.cap_top = false; k.cap_bottom = false; k.radial_segments = 28; k.rings = 4; _mc = _mat("choc"); _mc.set_shader_parameter("bruit", h.mo.bruit); _c = _noeud(k, _mc)
func _mat(n: String) -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = load("res://shaders/%s.gdshader" % n); return s
func _noeud(m: Mesh, s: ShaderMaterial) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = m; n.material_override = s; n.extra_cull_margin = 400.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false; add_child(n); return n
static func _ruban() -> ArrayMesh: # trois rubans ; UV.x = rang du point, UV.y = côté, UV2.x = numéro du ruban
	var v := PackedVector3Array(); var u := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array()
	for k in 3: for i in N:
		var a := v.size(); for c: float in [-1.0, 1.0]: v.append(Vector3(i, c, k)); u.append(Vector2(i, c)); w.append(Vector2(k, 0))
		if i < N - 1: ix.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = v; r[Mesh.ARRAY_TEX_UV] = u; r[Mesh.ARRAY_TEX_UV2] = w; r[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return m
func choc(d: Vector3) -> void: _choc = 0.0; _dir = d.normalized(); _pose = th.centre()
func suivre(dt: float) -> void:
	var s := th.velocity.length(); var vole: bool = th.etat == Thor.VOL or th.act.has("plonge"); var but := smoothstep(13.0, 34.0, s) if vole and th.corps.visible else 0.0; _f = lerpf(_f, but, 1.0 - exp(-dt * (5.0 if but > _f else 3.5))); var on := _f > 0.02
	_r.visible = on; _v.visible = on and vole; _choc += dt; _c.visible = _choc < 0.55
	if _c.visible: var y := -_dir; var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized(); var k := 1.0 - pow(1.0 - _choc / 0.55, 2.4); var e := lerpf(1.4, 9.0, k); _c.global_transform = Transform3D(Basis(x * e, -y * e * 0.55, x.cross(-y) * e), _pose + _dir * 1.5); _mc.set_shader_parameter("k", _choc / 0.55); _mc.set_shader_parameter("couleur", Fx.v3(th.couleur()))
	if not on: _ok = false; return
	var c := th.cape; var L := [th.mj.global_position + th.mj.global_basis.y * 0.30 if th.mj.en_main() else th.main_d(), c._x[(Cape.R - 1) * Cape.C], c._x[Cape.R * Cape.C - 1]]
	if not _ok: _ok = true; for k in 3: for i in N: _p[k * N + i] = L[k]
	_pas += dt; var av_ := _pas > 0.0105
	if av_: _pas = 0.0
	for k in 3:
		if av_: for i in range(N - 1, 0, -1): _p[k * N + i] = _p[k * N + i - 1]
		_p[k * N] = L[k]
	_mr.set_shader_parameter("pts", _p); _mr.set_shader_parameter("force", _f); _mr.set_shader_parameter("couleur", Fx.v3(th.couleur())); _mv.set_shader_parameter("vit", th.velocity); _mv.set_shader_parameter("force", _f)
