shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Colonne de foudre : cœur blanc, gaine qui tourne et se déchire
uniform vec3 couleur = vec3(1.0, 0.85, 0.5); uniform float force = 1.0; uniform float t = 0.0; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
void vertex() { VERTEX.xz *= 1.0 + 0.10 * sin(VERTEX.y * 9.0 + t * 31.0) + 0.6 * pow(1.0 - UV.y, 6.0) * 0.0 + 1.4 * pow(UV.y, 14.0); }
void fragment() {
	float f = abs(dot(normalize(NORMAL), VIEW)); float n = texture(bruit, vec2(UV.x * 2.0 + t * 0.7, UV.y * 5.0 + t * 3.1)).r; float n2 = texture(bruit, vec2(UV.x * 5.0 - t * 1.3, UV.y * 11.0 + t * 5.0)).b;
	float c = pow(f, 3.5); float g = pow(f, 1.2) * smoothstep(0.30, 0.75, n * 0.6 + n2 * 0.5); ALBEDO = (vec3(1.0) * c * 1.6 + couleur * (g * 1.3 + f * f * 0.35)) * force; ALPHA = 1.0;
}
