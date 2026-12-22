shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Toute la végétation proche et moyenne : aiguilles, rameaux, herbes, écorces, rochers.
// Couleur de sommet : R occlusion, G souplesse (0 au tronc, 1 au bout), B phase de la branche, A feuille (1) ou bois (0).
// Donnée d'instance : x teinte propre (0..1), y sécheresse (0..1), z souplesse d'ensemble, w libre.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 range = vec4(-2.0, -1.0, 1e6, 2e6);   // apparition de x à y mètres, disparition de z à w
uniform vec2 size = vec2(2048.0, 2560.0);
uniform float cut = 0.46;
uniform float press = 0.0;                          // 1 : se couche sous les pas
uniform float moss = 0.0;                           // mousse sur les faces tournées vers le ciel (rochers, souches)
uniform float shine = 1.0;
uniform vec3 gain = vec3(0.54, 0.52, 0.56);         // teinte d'ensemble des feuillages (même valeur dans far.gdshader)
uniform vec3 walker = vec3(0.0, -99.0, 0.0);
global uniform float wind;
global uniform float wet;
varying flat vec2 seen;
varying flat vec4 own;
varying vec3 wp;
varying float rise;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	seen = vec2(clamp((d - range.x) / (range.y - range.x), 0.0, 1.0), clamp((d - range.z) / (range.w - range.z), 0.0, 1.0));
	own = INSTANCE_CUSTOM;
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 v = VERTEX;
	rise = v.y - o.y;
	float up = rise / max(tall, 0.01);
	// Rafales : une vague qui traverse la forêt, puis la branche, puis le rameau.
	vec2 dir = vec2(0.83, 0.55);
	float wave = sin(dot(o.xz, dir) * 0.09 - TIME * 0.9) * 0.5 + sin(dot(o.xz, dir.yx) * 0.21 - TIME * 1.7) * 0.3;
	float gust = wind * (0.65 + 0.6 * wave);
	float lean = gust * own.z * tall * up * up;
	float swing = sin(TIME * (1.3 + COLOR.b) + COLOR.b * 25.0 + o.x + v.y * 0.4);
	float flick = sin(TIME * 7.3 + dot(v, vec3(3.1, 2.3, 2.7)));
	vec3 push = vec3(dir.x, 0.0, dir.y) * (lean + COLOR.g * gust * (0.10 + 0.12 * swing));
	push.y += COLOR.g * gust * (0.09 * swing + 0.025 * flick);
	push.xz += COLOR.g * gust * 0.02 * vec2(flick, -flick);
	v += push * mix(1.0, min(tall, 1.0), press);
	if (press > 0.5) {
		vec2 away = o.xz - walker.xz;
		float near = (1.0 - smoothstep(0.25, 1.1, length(away))) * step(abs(walker.y - o.y), 2.0);
		v.xz += normalize(away + vec2(0.001)) * near * rise * 0.8;
		v.y -= near * rise * 0.72;
	}
	if (seen.x <= 0.0 || seen.y >= 1.0) v = o;
	VERTEX = v;
	wp = v;
}
float noise(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(noise(i), noise(i + vec2(1, 0)), f.x), mix(noise(i + vec2(0, 1)), noise(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	// Fondu tramé entre niveaux de détail : ce que l'un cède, l'autre le prend.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (grain >= seen.x + 0.001 || grain < seen.y) discard;
	vec4 t = texture(atlas, UV, -0.6);
	bool leaf = COLOR.a > 0.5;
	if (leaf) {
		vec2 q = fwidth(UV) * size;
		float far = max(0.0, log2(max(max(q.x, q.y), 1.0)));
		// Herbes : le pied se perd dans le sol au lieu de finir en ligne droite.
		float root = press > 0.5 ? smoothstep(-0.03, 0.13, rise - 0.10 * soft(wp.xz * 19.0)) : 1.0;
		if (t.a * root * (1.0 + 0.10 * far) < cut) discard;
	}
	vec3 c = t.rgb;
	float ao = leaf ? pow(COLOR.r, 1.35) : COLOR.r;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float rough = leaf ? 0.72 : 0.9;
	if (leaf) {
		c *= mix(vec3(0.82, 0.90, 0.92), vec3(1.18, 1.10, 0.86), own.x);
		c = mix(c, vec3(dot(c, vec3(0.45, 0.45, 0.1))) * vec3(1.55, 1.18, 0.62), own.y * (0.35 + 0.65 * COLOR.g));
		BACKLIGHT = c * vec3(0.55, 0.6, 0.35) * ao;
	} else {
		c *= mix(0.8, 1.15, own.x);
		float patch = soft(wp.xz * 2.3 + wp.y * 1.7) * 0.6 + soft(wp.xz * 7.0 - wp.y * 5.0) * 0.4;
		// Mousse au pied des troncs, plus haut du côté nord ; sur le dessus des rochers et des souches.
		float foot = (1.0 - smoothstep(0.1, 1.3 + 1.2 * max(-wn.z, 0.0), rise)) * (1.0 - moss);
		float top = smoothstep(0.1, 0.75, wn.y) * moss;
		float m = smoothstep(0.42, 0.62, patch * max(foot * 0.9, top * 1.25) + 0.12 * max(foot, top));
		c = mix(c, vec3(0.045, 0.062, 0.018) * (0.55 + 0.9 * patch), m * 0.85);
		rough = mix(rough, 1.0, m);
	}
	c *= leaf ? gain : vec3(0.72);
	c *= ao;
	float damp = wet * (leaf ? 0.6 : 0.9);
	ALBEDO = c * (1.0 - 0.34 * damp);
	ROUGHNESS = mix(rough, leaf ? 0.5 : 0.32, damp * 0.75);
	SPECULAR = (leaf ? 0.12 : 0.32) * shine;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = leaf ? 0.55 : 1.0;
}
