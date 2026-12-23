// Lecture du relief et des masques : partagé par le sol, l'herbe, le blé et l'eau. Mêmes grilles que monde/sol.gd.
uniform highp sampler2D h_fin : filter_nearest, repeat_disable;
uniform highp sampler2D h_moy : filter_nearest, repeat_disable;
uniform highp sampler2D h_loin : filter_nearest, repeat_disable;
uniform sampler2D m_fin_a : filter_linear, repeat_disable;   // terre, boue, paille, chemin
uniform sampler2D m_fin_b : filter_linear, repeat_disable;   // hauteur d'herbe, densité, humidité, fleurs
uniform sampler2D m_moy : filter_linear, repeat_disable;     // forêt, blé, hauteur d'herbe, chemin
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable; // doux, moyen, fin, large
const vec4 FIN = vec4(-54.0, -74.0, 128.0, 512.0);
const vec4 MOY = vec4(-384.0, -384.0, 768.0, 768.0);
const vec4 LOIN = vec4(-2048.0, -2048.0, 4096.0, 256.0);
float lit4(highp sampler2D t, highp vec2 p, vec4 g) {
	highp vec2 u = clamp((p - g.xy) / g.z, 0.0, 0.99999) * g.w;
	ivec2 i = ivec2(floor(u));
	highp vec2 f = u - vec2(i);
	float a = texelFetch(t, i, 0).r, b = texelFetch(t, i + ivec2(1, 0), 0).r, c = texelFetch(t, i + ivec2(0, 1), 0).r, d = texelFetch(t, i + ivec2(1, 1), 0).r;
	// Même diagonale que la forme de collision : le sol dessiné et le sol touché sont le même.
	return f.x + f.y < 1.0 ? a + (b - a) * f.x + (c - a) * f.y : d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y);
}
bool dans(highp vec2 p, vec4 g) { vec2 q = p - g.xy; return q.x >= 0.0 && q.y >= 0.0 && q.x < g.z && q.y < g.z; }
float hauteur(highp vec2 p) {
	if (dans(p, FIN)) return lit4(h_fin, p, FIN);
	if (dans(p, MOY)) return lit4(h_moy, p, MOY);
	return lit4(h_loin, p, LOIN);
}
vec3 pente(highp vec2 p, float e) { return normalize(vec3(hauteur(p - vec2(e, 0.0)) - hauteur(p + vec2(e, 0.0)), 2.0 * e, hauteur(p - vec2(0.0, e)) - hauteur(p + vec2(0.0, e)))); }
