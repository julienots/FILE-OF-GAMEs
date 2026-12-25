shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Sol peint. La verdure s'étend en cercle irrégulier autour de chaque arbre.
#include "lumiere.gdshaderinc"
uniform sampler2D peinture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masque : filter_linear_mipmap, repeat_disable;
uniform sampler2D gazon : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 dehors : source_color = vec3(0.3, 0.4, 0.25);
uniform vec2 etendue = vec2(43.0, 26.0); // m couverts par la peinture
uniform vec4 rougeoie : source_color = vec4(1.0, 0.36, 0.08, 0.0); // lueur de la lave sur la rive
uniform vec4 verdure[2]; // x, z, rayon, force
uniform vec3 lisere[2] : source_color;
uniform vec3 teinte_gazon : source_color = vec3(1.0);
varying vec2 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 uv = p / vec2(48.0, 30.0) + 0.5;
	vec3 g = texture(grain, p * 0.22).rgb;
	vec3 c = texture(peinture, p / etendue + 0.5).rgb;
	vec2 b = abs(p / etendue);
	c = mix(c, dehors * (0.86 + 0.28 * g.g), smoothstep(0.465, 0.498, max(b.x, b.y)));
	c *= 0.95 + 0.1 * texture(grain, p * 0.9).b;
	vec3 m = texture(masque, uv).rgb;
	float terre_ferme = smoothstep(0.51, 0.62, m.g);
	vec3 riche = texture(gazon, p * 0.2).rgb * teinte_gazon;
	float l = dot(c, vec3(0.33));
	vec3 lueur = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float r = verdure[i].z;
		float d = distance(p, verdure[i].xy) + (g.g - 0.5) * 2.6 + (g.r - 0.5) * 0.9;
		float k = smoothstep(r, r - 0.22, d) * terre_ferme * step(0.01, verdure[i].w);
		float chemin = mix(1.0, smoothstep(r - 0.6, r - 2.6, d), m.b);
		c = mix(c, riche * (0.55 + 1.05 * l), k * chemin * 0.94);
		float bord = smoothstep(0.34, 0.0, abs(d - r + 0.1)) * terre_ferme;
		c = mix(c, c * 0.72, bord * 0.55);
		lueur += lisere[i] * bord * verdure[i].w * 0.5;
	}
	float pres = smoothstep(0.80, 0.5, m.g) * rougeoie.a;
	lueur += rougeoie.rgb * pres * pres * pres * (0.8 + 0.2 * sin(TIME * 1.3 + p.x * 0.7 + p.y));
	ALBEDO = c;
	EMISSION = lueur;
	ROUGHNESS = 1.0;
}
