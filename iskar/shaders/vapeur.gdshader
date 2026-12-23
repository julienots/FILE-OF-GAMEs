shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Vapeur des bouches d'égout : bouffées tournées vers l'œil. INSTANCE_CUSTOM.x = âge décalé.
uniform sampler2D fumee : source_color, filter_linear_mipmap;
uniform vec4 teinte : source_color = vec4(0.8, 0.82, 0.86, 1.0);
varying float al;
varying float g;
void vertex(){
	vec4 r = INSTANCE_CUSTOM; float a = fract(TIME * 0.16 + r.x); g = r.z * 6.28 + TIME * 0.25 * (r.y - 0.5); vec3 o = MODEL_MATRIX[3].xyz + vec3(0.9 * a * a + 0.25 * sin(TIME * 0.7 + r.y * 9.0) * a, 0.15 + a * 4.6, 0.35 * a * a); float t = 0.7 + 2.6 * a; vec3 dr = INV_VIEW_MATRIX[0].xyz; vec3 ha = INV_VIEW_MATRIX[1].xyz; vec3 w = o + (dr * VERTEX.x + ha * VERTEX.y) * t; float d = distance(o, CAMERA_POSITION_WORLD); al = smoothstep(0.0, 0.12, a) * pow(1.0 - a, 1.6) * smoothstep(1.2, 4.0, d) * smoothstep(120.0, 80.0, d); VERTEX = w; MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment(){ vec2 u = UV - 0.5; float c = cos(g), s = sin(g); vec4 f = texture(fumee, mat2(vec2(c, s), vec2(-s, c)) * u * 0.9 + 0.5); ALBEDO = teinte.rgb; ALPHA = f.a * al * 0.62 * smoothstep(0.5, 0.35, length(u)); }
