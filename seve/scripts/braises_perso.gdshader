shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Poussière vivante des mythiques (braises, plancton, givre) : un seul appel, tout se calcule ici, rien côté script.
// VERTEX = foyer, UV = coin, UV2 = hasard, COLOR = teinte et taille (m) dans l'alpha.
uniform float vitesse = 0.55;      // vies par seconde
uniform float montee = 1.0;        // m par vie
uniform float errance = 0.14;      // m de côté
uniform int forme = 0;             // 0 braise, 1 bulle, 2 éclat de givre
uniform vec3 trainee = vec3(0.0);  // vitesse du corps, repère du modèle : la poussière reste en arrière
uniform float voile = 1.0;
uniform float sursaut = 0.0;
uniform float rage = 0.0;
uniform float taille = 1.0;
varying float vie;
void vertex() {
	float age = fract(TIME * vitesse * (0.65 + 0.7 * UV2.x) + UV2.y);
	vie = sin(age * 3.14159);
	float h = UV2.x * 37.0;
	vec3 p = VERTEX;
	p += vec3(sin(age * 5.0 + h), 0.0, cos(age * 4.3 + h * 1.7)) * errance * (0.35 + age);
	p.y += montee * age * (0.7 + 0.6 * UV2.y);
	p -= trainee * age * 0.32;
	vec4 c = MODELVIEW_MATRIX * vec4(p, 1.0);
	float r = COLOR.a * (0.45 + 0.55 * vie) * (1.0 + 0.5 * sursaut) * taille;
	vec2 q = UV;
	if (forme == 2) { float a = age * 4.0 + h; q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q; }
	c.xy += q * r;
	VERTEX = (inverse(MODELVIEW_MATRIX) * c).xyz;
}
void fragment() {
	float d = length(UV);
	float a;
	vec3 c = COLOR.rgb;
	if (forme == 1) { a = smoothstep(1.0, 0.86, d) * (0.18 + 0.82 * smoothstep(0.55, 0.88, d)) + smoothstep(0.26, 0.10, length(UV - vec2(-0.36, 0.36))); }
	else if (forme == 2) { float k = abs(UV.x) + abs(UV.y); float l = min(abs(UV.x), abs(UV.y)); a = smoothstep(1.0, 0.6, k) * smoothstep(0.24, 0.05, l); c = mix(c, vec3(1.0), smoothstep(0.5, 0.0, k)); }
	else { a = smoothstep(1.0, 0.25, d); c = mix(c, vec3(1.0, 0.98, 0.85), smoothstep(0.55, 0.05, d) * 0.8); }
	ALBEDO = mix(c, vec3(1.0, 0.14, 0.08), rage * 0.85);
	ALPHA = clamp(a, 0.0, 1.0) * vie * voile * voile;
}
