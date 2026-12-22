shader_type spatial;
// Sang : une carte à plat, contour irrégulier calculé (jamais deux taches pareilles : la graine vient de la position).
// forme 0 éclaboussure, 1 mare, 2 coulure (haut en -v), 3 patte (avant en -v), 4 traînée.
render_mode depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 teinte : source_color = vec4(.2, .01, .015, 1.);
uniform int forme = 0;
varying vec2 seed;
varying vec2 span;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * .55 + noise(p * 2.3 + 7.) * .3 + noise(p * 5.1 + 3.) * .15; }
void vertex() {
	seed = fract(MODEL_MATRIX[3].xz * .731 + MODEL_MATRIX[3].yy * .37) * 50.;
	span = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	TANGENT = vec3(1, 0, 0);
	BINORMAL = vec3(0, 0, 1);
}
float height(vec2 q) {
	float w = fbm(q * 1.7 + seed);
	float r = length(q);
	float ang = atan(q.y, q.x);
	if (forme == 1) return .80 - r + (w - .5) * .62;
	if (forme == 2) {
		float x = q.x + (noise(vec2(q.y * 2.2, seed.x)) - .5) * .5;
		float thick = mix(.62, .2, smoothstep(-1., .5, q.y)) + .22 * smoothstep(.55, .85, q.y) * (1. - smoothstep(.85, 1., q.y));
		return (thick - abs(x)) * step(-1., q.y) * (1. - smoothstep(.9, 1., q.y));
	}
	if (forme == 3) {
		float d = .40 - length((q - vec2(0., .32)) * vec2(1., 1.25));
		for (int i = 0; i < 4; i++) {
			float k = float(i) - 1.5;
			vec2 c = vec2(k * .36, -.34 + abs(k) * abs(k) * .13);
			d = max(d, .17 - length((q - c) * vec2(1.15, .75)));
			d = max(d, min(.05 - abs(q.x - c.x * 1.12), min(q.y - c.y + .5, c.y - q.y)));
		}
		return min(d + (w - .6) * .16, .92 - max(abs(q.x), abs(q.y)));
	}
	if (forme == 4) return (.55 - abs(q.y + (w - .5) * .5) - .5 * smoothstep(.45, 1., -q.x)) * (1. - smoothstep(.75, 1., q.x)) - noise(vec2(q.x * 2., q.y * 22.) + seed) * .42 * smoothstep(-.6, 1., q.x);
	// Éclaboussure : cœur, langues rayonnantes, gouttes détachées.
	float ray = noise(vec2(ang * 3.2, seed.x)) * .55 + noise(vec2(ang * 9., seed.y)) * .3;
	float core = .26 + ray * .62 - r + (w - .5) * .3;
	vec2 g = q * 5. + seed;
	vec2 id = floor(g);
	vec2 c = fract(g) - .5 - (vec2(hash(id), hash(id + 9.)) - .5) * .6;
	float drops = (hash(id + 4.) * .34 - length(c)) * step(.52, hash(id + 2.)) * (1. - smoothstep(.75, .95, r));
	return max(core, drops * .5);
}
void fragment() {
	vec2 q = UV * 2. - 1.;
	float h = height(q);
	float px = fwidth(h) + .004;
	float e = .02;
	vec2 grad = vec2(height(q + vec2(e, 0.)) - h, height(q + vec2(0., e)) - h) / e;
	float rim = 1. - smoothstep(.0, .13, h);
	float clot = fbm(q * 4. + seed * 1.7);
	vec3 c = teinte.rgb * mix(.42, 1.15, smoothstep(.3, .75, clot));
	c = mix(c, teinte.rgb * vec3(1.35, 1.1, 1.), rim * .7);
	ALBEDO = c;
	ALPHA = smoothstep(0., px, h) * mix(.82, 1., smoothstep(0., .12, h)) * teinte.a;
	ROUGHNESS = mix(.12, .5, max(rim, smoothstep(.55, .8, clot)));
	SPECULAR = .65;
	NORMAL_MAP = vec3(vec2(-grad.x, grad.y) * .5 * rim * .5 + .5 + (vec2(noise(q * 9. + seed), noise(q * 9. + seed + 5.)) - .5) * .12, 1.);
}
