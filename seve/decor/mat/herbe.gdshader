shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;
// Hautes herbes : vent en vagues, brins couchés par les passants. Mode bouquet : sort de terre quand la verdure arrive.
#include "lumiere.gdshaderinc"
uniform vec3 acteurs[8];
uniform int nb = 0;
uniform bool bouquet = false;
uniform vec4 verdure;
uniform vec3 fleur : source_color = vec3(1.0);
varying float brille;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	if (bouquet) {
		float k = clamp((verdure.z - distance(o.xz, verdure.xy)) * 1.4, 0.0, 1.0);
		k = k * (1.0 + 0.55 * sin(k * 3.14159));
		VERTEX *= k;
		if (COLOR.g > 0.95 && COLOR.b > 0.8) COLOR.rgb *= fleur;
	}
	vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(TIME * 1.7 + o.x * 0.55 + o.z * 0.4) * 0.6 + sin(TIME * 3.9 + m.x * 2.0 + COLOR.a * 6.0) * 0.22;
	vec3 dep = vec3(w * 0.11, 0.0, w * 0.045) * h * h;
	brille = clamp(w * 0.5 + 0.25, 0.0, 1.0) * h;
	for (int i = 0; i < nb; i++) {
		vec2 e = m.xz - acteurs[i].xz;
		float d = length(e);
		float k = smoothstep(1.05, 0.15, d) * h;
		dep += vec3(e.x, 0.0, e.y) / max(d, 0.08) * k * 0.42;
		dep.y -= k * 0.36;
	}
	mat3 mm = mat3(MODEL_MATRIX);
	VERTEX += (transpose(mm) * dep) / dot(mm[0], mm[0]);
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = COLOR.rgb * (0.94 + 0.16 * brille);
	EMISSION = COLOR.rgb * COLOR.rgb * 0.1;
	ROUGHNESS = 1.0;
}
