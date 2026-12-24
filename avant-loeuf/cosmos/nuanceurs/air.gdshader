shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, fog_disabled;
// Le liseré d'air autour de l'astre : épaisseur optique analytique le long du regard, colorée par le Soleil rasant.
uniform float rayon = 100.0; uniform float haut = 4.6; uniform vec3 soleil = vec3(.5, .4, .7); uniform vec3 bleu = vec3(.22, .46, 1.0); uniform vec3 couchant = vec3(1.0, .34, .10); uniform float force = 1.0;
varying vec3 v_w; varying vec3 v_c;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_c = MODEL_MATRIX[3].xyz; }
void fragment() {
	vec3 o = CAMERA_POSITION_WORLD - v_c; vec3 d = normalize(v_w - CAMERA_POSITION_WORLD); float b = dot(o, d); vec3 p = o - d * min(b, 0.0); float h = (length(p) - rayon) / haut;      // point du rayon le plus proche du sol
	float bord = clamp(1.0 - h, 0.0, 1.0); float den = exp(-max(h, 0.0) * 5.2) * bord * bord * (3.0 - 2.0 * bord); vec3 n = normalize(p); float s = dot(n, soleil); float jo = smoothstep(-.22, .30, s); float av = max(dot(d, soleil), 0.0);
	vec3 c = mix(couchant * 1.2, bleu, smoothstep(-.10, .26, s)); c = mix(c, vec3(.75, .88, 1.0), exp(-max(h, 0.0) * 14.0) * .55 * smoothstep(.0, .4, s)); float mie = pow(av, 24.0) * 1.8 + pow(av, 4.0) * .35;
	ALBEDO = (c * jo * (1.15 + mie) + couchant * pow(av, 12.0) * .9 * smoothstep(-.45, .0, s)) * den * force; ALPHA = 1.0;
}
