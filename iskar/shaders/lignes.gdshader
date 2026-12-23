shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lignes de champ d'un dipôle : arcs de limaille portés au rouge, qui courent d'un pôle à l'autre. NORMAL = tangente, UV = (travers, long), COLOR = tirages.
uniform float k = 0.0;
uniform float R = 3.0;
varying float s;
varying vec3 tir;
varying float net;
void vertex(){
	tir = COLOR.rgb; s = UV.y; float a = TIME * (0.25 + 0.5 * tir.x) * (tir.y > 0.5 ? 1.0 : -1.0); mat2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); vec3 v = VERTEX * R * (0.55 + 0.75 * tir.z) * (0.7 + 0.3 * k); v.y *= 1.25; vec3 t = NORMAL; v.xz = q * v.xz; t.xz = q * t.xz;
	v += 0.05 * R * vec3(sin(TIME * 5.0 + s * 9.0 + tir.x * 30.0), sin(TIME * 6.1 + s * 7.0), cos(TIME * 4.7 + s * 8.0 + tir.z * 20.0)) * sin(s * 3.1416);
	vec3 w = (MODEL_MATRIX * vec4(v, 1.0)).xyz; net = smoothstep(0.55, 1.5, length(v.xz)) * smoothstep(1.2, 3.2, distance(w, CAMERA_POSITION_WORLD)); vec3 l = normalize(cross(normalize(mat3(MODEL_MATRIX) * t), CAMERA_POSITION_WORLD - w)); w += l * (UV.x - 0.5) * (0.020 + 0.035 * k * k); VERTEX = w; MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment(){
	float x = 1.0 - abs(UV.x * 2.0 - 1.0); float c = fract(s * 1.6 - TIME * (0.9 + tir.x) + tir.y * 7.0); float tete = pow(c, 5.0) * smoothstep(1.0, 0.96, c); float grain = step(0.45, fract(sin(floor(s * 190.0) * 12.98 + tir.x * 91.0) * 437.5)); float bord = smoothstep(0.0, 0.10, s) * smoothstep(1.0, 0.90, s);
	ALBEDO = (vec3(1.0, 0.36, 0.10) * (0.10 * grain + tete * 1.5) + vec3(1.0, 0.8, 0.6) * pow(tete, 4.0)) * x * bord * k * net; ALPHA = 1.0; }
