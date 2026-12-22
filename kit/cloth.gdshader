shader_type spatial;
// Drap ancien : plis verticaux qui s'ouvrent vers le bas, taches d'humidité, ourlet sale, trame. Bouge à peine.
render_mode cull_disabled;
uniform vec4 teinte : source_color = vec4(.6, .57, .5, 1.);
uniform float souffle = .012;
varying vec3 lp;
varying float seed;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float folds(vec2 u) {
	float open = .5 + .5 * smoothstep(1.4, 0., u.y);
	float w = noise(vec2(u.x * 3. + seed, u.y * .35)) * .6 + noise(vec2(u.x * 7.5 + seed * 2., u.y * .5 + 3.)) * .3;
	return (w + noise(vec2(u.x * 2.2 - u.y * 1.6 + seed, u.y * 2.4)) * .25) * open;
}
void vertex() {
	seed = fract(dot(MODEL_MATRIX[3].xyz, vec3(.713, 1.17, .39))) * 30.;
	lp = VERTEX;
	VERTEX += NORMAL * sin(TIME * .8 + VERTEX.y * 2.5 + seed + VERTEX.x * 3.) * souffle * smoothstep(1.2, 0., VERTEX.y);
	TANGENT = normalize(vec3(-NORMAL.z, 0., NORMAL.x + .0001));
	BINORMAL = vec3(0, 1, 0);
}
void fragment() {
	vec2 u = vec2(lp.x * 1.4 + lp.z * 1.1, lp.y);
	float f = folds(u), e = .02;
	float dx = (folds(u + vec2(e, 0.)) - f) / e, dy = (folds(u + vec2(0., e)) - f) / e;
	float dirt = noise(u * 2.6 + seed) * .6 + noise(u * 7. + seed) * .4;
	vec3 c = teinte.rgb * (.45 + .85 * smoothstep(.1, .8, f));
	c = mix(c, c * vec3(.52, .42, .3), smoothstep(.52, .8, dirt) * .8);
	c *= mix(.42, 1., smoothstep(0., .32, lp.y + dirt * .12));
	c *= .9 + .1 * sin(u.x * 420.) * sin(u.y * 420.);
	ALBEDO = c;
	ROUGHNESS = .96;
	SPECULAR = .1;
	NORMAL_MAP = vec3(clamp(vec2(-dx, -dy) * .16 + .5, 0., 1.), 1.);
	NORMAL_MAP_DEPTH = 1.3;
	BACKLIGHT = teinte.rgb * .12;
}
