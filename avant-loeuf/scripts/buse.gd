extends Node3D
## La buse : silhouette qui tourne dans le ciel, et son ombre au sol qui se resserre.
var jeu: Node3D
var _s: MeshInstance3D
var _o: MeshInstance3D
var _t := 0.0
var serre := 0.0                      # 0 large, 1 sur sa proie
static func dessin() -> ArrayMesh:
	# Vue de dessus, bec vers -Z : corps, ailes digitées, queue en éventail.
	var c := [Vector2(0, -.30), Vector2(.05, -.26), Vector2(.07, -.18), Vector2(.22, -.24), Vector2(.42, -.27), Vector2(.60, -.20), Vector2(.72, -.10), Vector2(.64, -.10), Vector2(.71, -.01), Vector2(.61, -.04), Vector2(.65, .05), Vector2(.55, -.01), Vector2(.54, .07), Vector2(.40, .03), Vector2(.24, .05), Vector2(.08, .08), Vector2(.05, .16), Vector2(.13, .33), Vector2(.05, .36), Vector2(0, .37)]
	var p := PackedVector2Array(c); for i in range(c.size() - 2, 0, -1): p.append(Vector2(-c[i].x, c[i].y))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for i in Geometry2D.triangulate_polygon(p): st.add_vertex(Vector3(p[i].x, absf(p[i].x) * .18, p[i].y))
	return st.commit()
func _ready() -> void:
	var m := dessin(); _s = MeshInstance3D.new(); _s.mesh = m; var a := StandardMaterial3D.new(); a.albedo_color = Color(.07, .05, .04); a.cull_mode = BaseMaterial3D.CULL_DISABLED; a.roughness = 1.0; _s.material_override = a; _s.scale = Vector3.ONE * 1.5; add_child(_s)
	_o = MeshInstance3D.new(); _o.mesh = m; var b := StandardMaterial3D.new(); b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; b.albedo_color = Color(0, 0, 0, .42); b.cull_mode = BaseMaterial3D.CULL_DISABLED; b.no_depth_test = false; _o.material_override = b; _o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_o)
func _process(dt: float) -> void:
	_t += dt * lerpf(.75, 1.7, serre); var c: Vector3 = jeu.joueuse.global_position; var r := lerpf(6.0, .5, serre); var p := c + Vector3(cos(_t) * r, 0, sin(_t) * r); var h := lerpf(9.0, 3.0, serre)
	_s.global_position = p + Vector3.UP * h; _s.rotation = Vector3(0, -_t + PI, -.35)
	var g := p; g.y = jeu.hauteur_sol(p + Vector3.UP * .4, 1.5) + .03; _o.global_position = g; _o.global_basis = Basis(Vector3.UP, -_t + PI).scaled(Vector3(1, .02, 1) * lerpf(.8, 1.3, serre)); _o.material_override.albedo_color.a = lerpf(.28, .55, serre)
