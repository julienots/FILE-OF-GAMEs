shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;
// Traînées des missiles. L'instance porte la courbe de Bézier : colonne 3 = départ, colonnes 0 à 2 = écarts des trois autres points.
// Donnée : avancée de la tête, durée du vol, hasard, temps depuis la fin.
#include "commun.gdshaderinc"
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform vec3 soleil = vec3(.5, .4, .7);
varying vec2 v_u; varying vec3 v_k; varying float v_jo;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float s = UV.x * clamp(c.x, 0.0, 1.0), i = 1.0 - s; vec3 a = MODEL_MATRIX[0].xyz, b = MODEL_MATRIX[1].xyz, e = MODEL_MATRIX[2].xyz, o = MODEL_MATRIX[3].xyz;
	vec3 p = o + a * 3.0 * i * i * s + b * 3.0 * i * s * s + e * s * s * s; vec3 t = a * 3.0 * i * i + (b - a) * 6.0 * i * s + (e - b) * 3.0 * s * s + vec3(1e-5); float age = (c.x - s) * c.y + c.w; vec3 v = normalize(CAMERA_POSITION_WORLD - p); vec3 co = normalize(cross(t, v));
	float L = length(a) + 1.0; vec3 vent = (vec3(hasard(floor(s * 40.0) + c.z), hasard(floor(s * 40.0) + c.z + 3.0), .5) - .5) * 0.0; p += vec3(sin(s * 23.0 + c.z * 9.0), cos(s * 19.0 + c.z * 5.0), sin(s * 17.0)) * min(age * .16, .9) + vent; float la = c.x <= 0.0 ? 0.0 : .16 + min(age * .55, 2.2);
	VERTEX = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + co * UV2.x * la, 1.0); v_u = vec2(s * 14.0 + c.z, UV2.x); v_k = vec3(age, c.w, UV.x); v_jo = smoothstep(-.18, .15, dot(normalize(p), soleil));
}
void fragment() { float w = 1.0 - v_u.y * v_u.y; float n = texture(bruit, vec2(v_u.x * .35, v_u.y * .22 + .5)).r; float a = w * w * exp(-v_k.x * .62) * smoothstep(.15, .6, n + .35 * exp(-v_k.x)) * .75 * exp(-v_k.y * .8); float f = exp(-v_k.x * 9.0) * (1.0 - step(.001, v_k.y)); vec3 c = mix(vec3(.10, .11, .16), mix(vec3(1.0, .55, .30), vec3(1.0, .97, .94), v_jo), v_jo) * (.8 + .5 * n); ALBEDO = c * a + vec3(1.0, .55, .18) * f * w * 2.6; ALPHA = a; }
