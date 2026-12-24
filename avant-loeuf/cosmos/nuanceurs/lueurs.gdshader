shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Poussière d'étoiles arrachée à la galaxie qu'on avale : elle file en spirale vers la gueule. Donnée : hasard, retard, taille, teinte.
#include "commun.gdshaderinc"
uniform vec3 gueule = vec3(0.0); uniform vec3 centre = vec3(0.0); uniform float rayon = 100.0; uniform float avale = 0.0; uniform vec3 axe = vec3(0, 1, 0);
varying vec2 v_u; varying vec3 v_c;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float t = clamp(avale * 1.45 - c.y * .45, 0.0, 1.0); vec3 o = MODEL_MATRIX[3].xyz; vec3 u = normalize(cross(axe, abs(axe.y) < .9 ? vec3(0, 1, 0) : vec3(1, 0, 0))), w = cross(axe, u); vec3 q = (u * o.x + w * o.z + axe * o.y * .12) * rayon; vec3 de = centre + autour(q, axe, t * 2.6 / (.25 + length(o))); float k = t * t * (1.5 - .5 * t); vec3 g = normalize(gueule - centre + vec3(1e-4)); vec3 p = mix(de, gueule, k); p += cross(g, normalize(q + vec3(1e-4))) * sin(k * 3.1416) * rayon * .22;
	float on = step(.001, avale) * step(avale, .9995) * smoothstep(0.0, .06, t) * smoothstep(1.0, .93, t); vec4 v = VIEW_MATRIX * vec4(p, 1.0); v.xy += VERTEX.xy * c.z * on * (1.0 + 1.5 * k); POSITION = PROJECTION_MATRIX * v; v_u = VERTEX.xy * 2.0; v_c = mix(vec3(.55, .72, 1.0), vec3(1.0, .70, .42), c.w) * on * (.7 + .5 * sin(TIME * 7.0 + c.x * 50.0));
}
void fragment() { float r = length(v_u); ALBEDO = v_c * (exp(-r * r * 40.0) * 2.2 + exp(-r * r * 6.0) * .22) * smoothstep(1.0, .6, r); ALPHA = 1.0; }
