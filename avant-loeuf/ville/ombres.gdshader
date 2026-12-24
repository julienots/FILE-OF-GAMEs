shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Hauteur d'ombre : on remonte vers le soleil sur la carte des toits ; chaque obstacle à la distance d porte son ombre à y - d * pente.
uniform sampler2D toits : filter_linear, repeat_disable;
uniform vec3 dir = vec3(0.3, 0.8, 0.3);
uniform vec2 bande = vec2(0.0, 1.0);
void fragment() {
	vec2 u = vec2(UV.x, bande.x + UV.y * bande.y), d = dir.xz / max(length(dir.xz), 1e-3); float p = max(dir.y, 0.03) / max(length(dir.xz), 1e-3), r = texture(toits, u).r, m = r * r * 230.0 - 12.0, t = 1.0;
	for (int i = 0; i < 44; i++) { float a = texture(toits, u + d * t / 1200.0).r; m = max(m, a * a * 230.0 - 12.0 - t * p); t += 1.0 + t * 0.055; }
	COLOR = vec4(sqrt(clamp((m + 12.0) / 230.0, 0.0, 1.0)), 0.0, 0.0, 1.0);
}
