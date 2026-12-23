shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Fumée de cheminée : bouffées tournées vers l'oeil, tout dans le sommet. INSTANCE_CUSTOM.x phase.
uniform vec3 teinte = vec3(0.6);
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float wind;
varying float vie; varying float ph;
void vertex() {
	ph = INSTANCE_CUSTOM.x; vie = fract(TIME * 0.075 + ph);
	vec3 o = MODEL_MATRIX[3].xyz + vec3(vie * vie * 5.5 * (0.3 + wind) + 0.25 * sin(ph * 40.0 + vie * 5.0), vie * 4.2, vie * vie * 2.6 * (0.3 + wind));
	float s = 0.28 + vie * 1.7, a = ph * 30.0 + vie * 1.4; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	MODELVIEW_MATRIX = VIEW_MATRIX; VERTEX = o + (INV_VIEW_MATRIX * vec4(q, 0.0, 0.0)).xyz;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float n = texture(bruit, UV * 0.35 + ph * 3.0).g * 0.7 + texture(bruit, UV * 0.9 + ph).r * 0.3;
	ALBEDO = teinte; ALPHA = smoothstep(1.0, 0.15, length(p) + (n - 0.5) * 0.9) * 0.34 * smoothstep(0.0, 0.08, vie) * (1.0 - smoothstep(0.35, 1.0, vie));
}
