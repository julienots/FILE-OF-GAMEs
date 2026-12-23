shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;
// Feuilles modelées : vent, teinte d'équipe, trouée autour des acteurs cachés derrière.
#include "lumiere.gdshaderinc"
uniform bool equipe = false;
uniform vec3 haut : source_color = vec3(0.5, 0.8, 0.6);
uniform vec3 bas : source_color = vec3(0.05, 0.25, 0.25);
uniform vec3 teinte : source_color = vec3(1.0);
uniform float vent = 1.0;
uniform float eclat : hint_range(0.0, 1.0) = 0.0;
uniform float secousse = 0.0;
uniform bool trouee = false;
uniform vec3 ecran[8];
uniform int nb = 0;
varying float alea;
void vertex() {
	vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y * 0.32, 0.0, 1.4);
	float r = sin(TIME * 1.3 + m.x * 0.35 + m.z * 0.28);
	float f = sin(TIME * 4.6 + COLOR.a * 40.0 + m.x * 1.9);
	VERTEX.x += (r * 0.055 + f * 0.018 + secousse * sin(TIME * 42.0 + m.y * 2.0) * 0.12) * h * vent;
	VERTEX.y += f * 0.014 * vent * h;
	VERTEX.z += (cos(TIME * 1.05 + m.x * 0.3) * 0.035 + f * 0.012) * h * vent;
	alea = COLOR.a;
}
void fragment() {
	if (trouee) {
		vec2 p = VERTEX.xy / -VERTEX.z;
		float t = 1.0;
		for (int i = 0; i < nb; i++) {
			if (-VERTEX.z < ecran[i].z - 0.3) t = min(t, smoothstep(0.035, 0.075, distance(p, ecran[i].xy)));
		}
		float b = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (t < 0.99 && b > t + 0.14) discard;
	}
	vec3 c = COLOR.rgb;
	if (equipe) {
		float k = clamp(sqrt(COLOR.r), 0.0, 1.0);
		c = mix(bas, haut, k * k);
		c *= 0.92 + 0.2 * alea;
		c.g *= 0.95 + 0.12 * fract(alea * 7.3);
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = mix(c * teinte, vec3(1.0), eclat * 0.7);
	// lumière qui traverse
	EMISSION = c * c * 0.16;
	ROUGHNESS = 1.0;
}
