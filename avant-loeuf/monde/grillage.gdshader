shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Grillage à poules en transparence vraie : au loin les mipmaps le fondent en voile, il ne scintille pas.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying float d;
void vertex() { d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; }
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * 0.62; ROUGHNESS = 0.55; METALLIC = 0.2; SPECULAR = 0.5;
	ALPHA = clamp(t.a * mix(1.0, 1.35, smoothstep(2.0, 8.0, d)), 0.0, 1.0) * mix(1.0, 0.55, smoothstep(10.0, 60.0, d));
}
