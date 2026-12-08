extends MeshInstance3D
## Ce qu'on voit à travers un seuil relié : une caméra virtuelle placée de l'autre côté,
## rendue en basse résolution et seulement quand le lien existe, la porte est ouverte
## et le joueur est devant, à moins de 14 m. Coût nul le reste du temps.
const Tuning = preload("res://ciel/core/tuning.gd")

var passage: Node3D
var which := "a"
var door: Node3D
var player: Node3D
var scale_factor := Tuning.PORTAL_SCALE_NORMAL
var vp := SubViewport.new()
var cam := Camera3D.new()
var _mat := ShaderMaterial.new()

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D view : source_color, filter_linear;
uniform float fade = 1.0;
void fragment() {
	ALBEDO = texture(view, SCREEN_UV).rgb;
	ALPHA = fade;
}
"""

func setup(p: Node3D, w: String, d: Node3D, pl: Node3D) -> void:
	passage = p
	which = w
	door = d
	player = pl
	var e: Node3D = p.end_a if w == "a" else p.end_b
	var q := QuadMesh.new()
	q.size = Vector2(p.width + 0.02, p.height + 0.02)
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.add_child(self)
	position = Vector3(0, p.height * 0.5, -0.02)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.add_child(cam)
	cam.cull_mask = 1                # pas les vantaux (couche visuelle 2) ni les vues de passage
	add_child(vp)
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("view", vp.get_texture())
	material_override = _mat
	layers = 4                        # une vue de passage n'apparaît pas dans une autre vue
	visible = false

func _process(_delta: float) -> void:
	var active := _should_show()
	visible = active
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		return
	var main := get_viewport()
	var size := Vector2i(main.get_visible_rect().size * scale_factor)
	if vp.size != size:
		vp.size = size
	var pc: Camera3D = player.camera
	var m: Transform3D = passage.map_a_to_b() if which == "a" else passage.map_b_to_a()
	cam.global_transform = m * pc.global_transform
	cam.fov = pc.fov
	cam.far = pc.far
	var other: Node3D = passage.end_b if which == "a" else passage.end_a
	var local: Vector3 = other.global_transform.affine_inverse() * cam.global_position
	# plan proche juste avant le seuil d'arrivée : rien de ce qui est derrière lui n'apparaît
	cam.near = maxf(0.05, absf(local.z) * 0.92)
	cam.environment = pc.get_world_3d().environment if pc.get_world_3d() else null

func _should_show() -> bool:
	if passage == null or not passage.is_linked() or door == null:
		return false
	if door.openness() < 0.05:
		return false
	var e: Node3D = passage.end_a if which == "a" else passage.end_b
	var l: Vector3 = e.global_transform.affine_inverse() * player.camera.global_position
	return l.z > 0.0 and l.z < 14.0 and absf(l.x) < 10.0
