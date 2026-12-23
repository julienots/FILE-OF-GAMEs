shader_type spatial;
// Fenêtres de la maison : pièce sombre et rideaux le jour, lampe chaude derrière les rideaux la nuit.
uniform float allume = 0.0;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying flat float id;
void vertex() { id = UV2.x; }
void fragment() {
	vec2 u = UV; float x = abs(u.x - 0.5) * 2.0;
	float ouv = 0.30 + 0.35 * fract(id * 0.37) + 0.12 * u.y;            // écartement des rideaux
	float pli = 0.72 + 0.28 * sin(u.x * 95.0 + 3.0 * sin(u.y * 4.0 + id)); float rideau = smoothstep(ouv - 0.02, ouv + 0.02, x);
	float bris = step(0.62, u.y) * 0.9 + 0.0;                           // brise-bise de dentelle
	float den = bris * (0.55 + 0.45 * texture(bruit, u * vec2(6.0, 8.0)).b);
	vec3 piece = mix(vec3(0.012, 0.011, 0.010), vec3(0.045, 0.036, 0.028), smoothstep(0.9, 0.2, u.y));
	vec3 tissu = vec3(0.34, 0.31, 0.26) * pli;
	vec3 c = mix(piece, tissu, max(rideau, den * 0.6));
	ALBEDO = c * (1.0 - 0.6 * allume);
	float lampe = exp(-dot((u - vec2(0.42 + 0.2 * fract(id * 0.61), 0.35)) * vec2(1.4, 1.8), (u - vec2(0.42 + 0.2 * fract(id * 0.61), 0.35)) * vec2(1.4, 1.8)) * 5.0);
	vec3 chaud = vec3(1.0, 0.50, 0.17);
	EMISSION = allume * chaud * mix(0.18 + 1.1 * lampe, (0.30 + 0.75 * lampe) * pli, max(rideau, den * 0.5)) * 0.95;
	ROUGHNESS = 0.06; SPECULAR = 0.55;
	NORMAL_MAP = vec3(0.5 + (texture(bruit, u * 0.4 + id).rg - 0.5) * 0.05, 1.0);
}
