// Pierre, bois, terre : couleur de sommet, mousse ou neige sur le dessus, veines de sève.
#include "lumiere.gdshaderinc"
#ifdef PERCE
#include "perce.gdshaderinc"
#endif
uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 mousse : source_color = vec3(0.36, 0.52, 0.2);
uniform float seuil = 0.62;
uniform vec3 seve : source_color = vec3(1.0, 0.66, 0.16);
uniform float flux = 0.6;
uniform vec3 teinte : source_color = vec3(1.0);
uniform float eclat : hint_range(0.0, 1.0) = 0.0;
varying vec3 monde;
varying vec3 nm;
varying vec2 w;
void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w = UV2;
}
void fragment() {
#ifdef PERCE
	if (INV_VIEW_MATRIX[2].y < 0.4 && -VERTEX.z < pres) discard;
	if (perce(VERTEX, FRAGCOORD.xy)) discard;
#endif
	vec4 g = texture(grain, monde.xz * 0.45 + monde.y * vec2(0.21, 0.33));
	vec3 c = COLOR.rgb * (0.9 + 0.2 * g.g);
	// écorce : stries dans le sens de la longueur
	float strie = texture(grain, vec2(UV.x * 1.5, UV.y * 0.22)).r;
	c *= mix(1.0, 0.62 + 0.72 * strie, clamp(w.y, 0.0, 1.0));
	float m = smoothstep(seuil - 0.07, seuil + 0.07, nm.y + (g.r - 0.5) * 0.75) * COLOR.a;
	float ombre = clamp(dot(COLOR.rgb, vec3(0.9)) + 0.25, 0.35, 1.0);
	c = mix(c, mousse * (0.72 + 0.5 * g.g) * ombre, clamp(m * 1.5, 0.0, 0.92));
	// veines lumineuses qui montent
	float e = 0.0;
	if (w.x > 0.01) {
		float veine = w.x;
		if (w.y > 0.05) {
			float a = UV.x * 5.0 + 0.32 * sin(UV.y * 5.0) + 0.2 * sin(UV.y * 11.0 + 2.0);
			float d = abs(fract(a) - 0.5);
			veine *= smoothstep(0.13, 0.02, d) * (0.55 + 0.45 * sin(UV.y * 7.0 - TIME * 2.6));
			e = veine * flux;
		} else {
			e = veine * (0.8 + 0.12 * sin(TIME * 3.0 + monde.x));
		}
	}
	ALBEDO = mix(c * teinte, vec3(1.0), eclat * 0.7);
	EMISSION = (w.y > 0.05 ? seve : COLOR.rgb) * e * 0.9;
	ROUGHNESS = 1.0;
}
