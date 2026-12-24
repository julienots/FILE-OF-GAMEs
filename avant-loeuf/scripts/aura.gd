extends Node3D
## Ce qui trahit le monstre de loin : regard qui brûle dans la nuit, fumée qui monte des plumes, lueur sous le ventre.
var j: CharacterBody3D
var couleur := Color(1.0, .06, .02): set = _teinte
var force := 1.0
var _yeux: Array[MeshInstance3D] = []
var _l: OmniLight3D
var _f: CPUParticles3D
var _m: ShaderMaterial
const HALO := "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled; uniform vec3 c : source_color = vec3(1.,.06,.02); uniform float f = 1.; void vertex(){ vec4 o = MODELVIEW_MATRIX * vec4(0.,0.,0.,1.); float s = length(MODEL_MATRIX[0].xyz); o.xyz += normalize(-o.xyz) * s * .14; POSITION = PROJECTION_MATRIX * (o + vec4(VERTEX.xy * s, 0., 0.)); } void fragment(){ vec2 p = UV * 2. - 1.; float r = length(p); float g = exp(-r * r * 26.) * 1.6 + exp(-r * 5.) * .55 * (1. - smoothstep(.7, 1., r)) + exp(-abs(p.y) * 40.) * exp(-abs(p.x) * 4.) * .5 * (1. - smoothstep(.7, 1., abs(p.x))); ALBEDO = mix(c, vec3(1.), exp(-r * r * 60.) * .7) * g * f; }"
func _ready() -> void:
	top_level = true; process_priority = 60; _m = ShaderMaterial.new(); _m.shader = Shader.new(); _m.shader.code = HALO; var q := QuadMesh.new(); q.size = Vector2(2, 2)
	for i in 2: var n := MeshInstance3D.new(); n.mesh = q; n.material_override = _m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 4.0; add_child(n); _yeux.append(n)
	_l = OmniLight3D.new(); _l.shadow_enabled = false; _l.omni_attenuation = 1.4; add_child(_l)
	_f = CPUParticles3D.new(); _f.amount = 26; _f.lifetime = 2.6; _f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; _f.gravity = Vector3(0, .10, 0); _f.direction = Vector3.UP; _f.spread = 30; _f.initial_velocity_min = .04; _f.initial_velocity_max = .12; _f.angle_max = 360; _f.angular_velocity_max = 30; _f.scale_amount_min = .10; _f.scale_amount_max = .24; _f.emission_sphere_radius = .12; _f.local_coords = false
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(.5, .5); g.fill_to = Vector2(.5, 0); g.gradient = Gradient.new(); g.gradient.colors = [Color(1, 1, 1, .5), Color(1, 1, 1, 0)]; var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.vertex_color_use_as_albedo = true; s.albedo_texture = g; var qm := QuadMesh.new(); qm.material = s; _f.mesh = qm
	var c := Gradient.new(); c.offsets = [0.0, .2, .6, 1.0]; c.colors = [Color(.5, .06, .02, 0), Color(.16, .03, .02, .7), Color(.03, .02, .025, .5), Color(.02, .02, .03, 0)]; _f.color_ramp = c; add_child(_f); _teinte(couleur)
func _teinte(c: Color) -> void: couleur = c; if _m: _m.set_shader_parameter("c", c); _l.light_color = c.lerp(Color(1, .25, .1), .4)
func _process(_dt: float) -> void:
	if not is_instance_valid(j) or not j.visible: visible = false; return
	visible = true; var e: float = j.ech * j.ech_vue; var t: Transform3D = j.corps.oeil(); var bat := .85 + .15 * sin(Time.get_ticks_msec() * .004)
	for i in 2: _yeux[i].global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * .058 * e * lerpf(.8, 1.3, clampf(e / 60.0, 0, 1))), t * Vector3([-1, 1][i] * .024, .012, -.012))
	_m.set_shader_parameter("f", force * bat); var b: Basis = j.corps.global_basis.orthonormalized()
	_l.global_position = j.global_position + b * Vector3(0, .16, -.12) * e; _f.gravity = Vector3.UP * .10 * e; _l.omni_range = 1.5 * e; _l.light_energy = 1.1 * force * bat
	_f.global_transform = Transform3D(b.orthonormalized().scaled(Vector3.ONE * e), j.global_position + b * Vector3(0, .30, .04) * e)
