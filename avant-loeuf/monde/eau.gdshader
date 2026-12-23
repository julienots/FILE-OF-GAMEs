shader_type spatial;
render_mode cull_disabled;
// Eau : étang (bord fondu par la profondeur lue dans le relief) et bacs. Rides par deux nappes de bruit.
#include "res://monde/terrain.gdshaderinc"
uniform float etang = 0.0;
uniform vec3 fond : source_color = vec3(0.10, 0.11, 0.07);
global uniform float wind;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return texture(bruit, p * 0.11 + TIME * vec2(0.010, 0.006)).g + texture(bruit, p * 0.27 - TIME * vec2(0.013, -0.017)).r * 0.6; }
void fragment() {
	float d = -VERTEX.z, e = 0.06 + d * 0.004;
	vec2 p = etang > 0.5 ? wp.xz : wp.xz * 5.0;
	float a = h(p), f = (etang > 0.5 ? 0.35 : 0.10) * (0.35 + wind) / (1.0 + d * 0.03);
	vec3 n = normalize(vec3((a - h(p + vec2(e, 0.0))) * f / e * 0.35, 1.0, (a - h(p + vec2(0.0, e))) * f / e * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float pr = etang > 0.5 ? max(wp.y - hauteur(wp.xz), 0.0) : 0.25;
	ALBEDO = fond * (etang > 0.5 ? 1.0 : 0.35) * mix(1.0, 0.45, smoothstep(0.0, 1.0, pr));
	ROUGHNESS = 0.05; SPECULAR = 0.65; METALLIC = 0.0;
	ALPHA = etang < 0.5 ? 0.97 : clamp(smoothstep(0.0, 0.5, pr) * 0.86 + fr * 0.6 * smoothstep(0.0, 0.08, pr) , 0.0, 0.97);
}
