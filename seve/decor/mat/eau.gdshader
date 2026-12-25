shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Eau peinte et opaque : profondeur, écume qui lèche la rive, reflets qui glissent.
#include "lumiere.gdshaderinc"
uniform sampler2D masque : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 creux : source_color = vec3(0.1, 0.36, 0.5);
uniform vec3 bord : source_color = vec3(0.36, 0.76, 0.76);
uniform vec3 ecume : source_color = vec3(0.93, 1.0, 0.98);
uniform float gel = 0.0;
uniform float lueur = 0.0;
uniform float lave = 0.0; // 1 : coulée de lave, croûte sombre qui dérive sur du feu
varying vec2 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float d = -(texture(masque, p / vec2(48.0, 30.0) + 0.5).g - 0.5) * 4.0;
	float t = TIME * (1.0 - gel);
	float n = texture(grain, p * 0.16 + vec2(t * 0.012, t * 0.009)).g;
	float n2 = texture(grain, p * 0.21 - vec2(t * 0.016, -t * 0.007) + 0.4).g;
	vec3 c = mix(bord, creux, smoothstep(0.0, 1.15, d + (n - 0.5) * 0.9));
	// mailles de lumière
	float r = abs(n - n2);
	float maille = smoothstep(0.045, 0.012, r) * smoothstep(0.1, 0.5, d);
	c = mix(c, ecume, maille * mix(0.3, 0.55, gel));
	// deux liserés d'écume qui vont et viennent
	float o = d + (n2 - 0.5) * 0.34;
	float e1 = smoothstep(0.075, 0.03, o);
	float v = fract(t * 0.16 + n * 0.5);
	float e2 = smoothstep(0.045, 0.012, abs(o - 0.12 - v * 0.42)) * (1.0 - v) * (1.0 - gel);
	c = mix(c, ecume, clamp(e1 * 0.85 + e2 * 0.7, 0.0, 1.0));
	if (lave > 0.5) {
		float g1 = texture(grain, p * 0.05 + vec2(TIME * 0.0045, TIME * 0.006)).r;
		float g2 = texture(grain, p * 0.085 - vec2(TIME * 0.006, TIME * 0.003) + 0.3).g;
		float fente = abs(g1 - 0.5) + abs(g2 - 0.5) * 0.35;
		float chaud = 1.0 - smoothstep(0.02, 0.19, fente - smoothstep(0.3, 0.0, d) * 0.16);
		chaud *= 0.88 + 0.12 * sin(TIME * 1.7 + p.x * 0.8 + n * 6.0);
		c = mix(vec3(0.13, 0.032, 0.035), vec3(0.9, 0.16, 0.012), smoothstep(0.0, 0.55, chaud));
		c = mix(c, vec3(1.0, 0.62, 0.10), smoothstep(0.55, 1.0, chaud));
		ALBEDO = c * 0.5;
		EMISSION = c * (0.25 + 0.75 * chaud);
	} else {
		ALBEDO = c;
		EMISSION = c * lueur * (0.5 + 1.6 * maille + e2);
	}
	ROUGHNESS = 1.0;
}
