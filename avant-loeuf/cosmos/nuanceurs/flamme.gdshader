shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Protubérances : des arches de plasma le long d'une courbe de Bézier portée par l'instance (comme les traînées). Donnée : largeur, hasard, force.
#include "commun.gdshaderinc"
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform float temps = 0.0; uniform float force = 1.0;
varying vec2 v_u; varying vec3 v_k;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float s = UV.x, i = 1.0 - s; vec3 a = MODEL_MATRIX[0].xyz, b = MODEL_MATRIX[1].xyz, e = MODEL_MATRIX[2].xyz, o = MODEL_MATRIX[3].xyz; vec3 p = o + a * 3.0 * i * i * s + b * 3.0 * i * s * s + e * s * s * s; vec3 t = a * 3.0 * i * i + (b - a) * 6.0 * i * s + (e - b) * 3.0 * s * s + vec3(1e-5);
	vec3 co = normalize(cross(t, normalize(CAMERA_POSITION_WORLD - p))); float la = c.x * (.55 + .7 * sin(s * 3.1416) + .25 * sin(s * 11.0 + c.y * 9.0 + temps * .4)); VERTEX = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + co * UV2.x * la, 1.0); v_u = vec2(s, UV2.x); v_k = c.xyz;
}
void fragment() { float w = 1.0 - v_u.y * v_u.y; float s = v_u.x; vec2 u = vec2(s * 1.6 + v_k.y * 3.0 - temps * .035, v_u.y * .22 + v_k.y); float n = texture(bruit, u).g, m = texture(bruit, u * vec2(2.6, 1.7) + vec2(-temps * .06, .3)).g; float fi = pow(clamp(n * .75 + m * .55 - .25, 0.0, 1.0), 2.2); float a = w * fi * smoothstep(0.0, .05, s) * smoothstep(1.0, .95, s) * v_k.z * force; ALBEDO = (vec3(1.0, .20, .03) * a * 2.4 + vec3(1.0, .62, .25) * a * a * 2.2); ALPHA = 1.0; }
