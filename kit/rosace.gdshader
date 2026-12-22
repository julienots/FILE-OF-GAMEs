shader_type spatial;
// Rosace gothique : remplage de pierre à douze pétales, verres sombres le jour, à peine éclairés de l'intérieur la nuit.
uniform float feu = .9;
uniform int forme = 0;   // 0 rosace, 1 lancette
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
void fragment() {
	vec2 q = UV * 2. - 1.;
	float r = length(q), a = atan(q.y, q.x);
	if (forme == 1) {
		// Lancette : losanges de verre dans leurs plombs, un médaillon par étage.
		vec2 g = vec2(UV.x * 4., UV.y * 12.);
		vec2 d = vec2(g.x + g.y, g.x - g.y);
		vec2 f1 = abs(fract(d) - .5);
		float plomb = smoothstep(.42, .47, max(f1.x, f1.y));
		vec2 m = vec2(q.x, (fract(UV.y * 3.) - .5) * 2.6);
		float ring = abs(length(m) - .62);
		plomb = max(plomb * step(.0, length(m) - .62), 1. - smoothstep(.05, .09, ring));
		float h = hash(floor(d) + 3. + floor(MODEL_MATRIX[3].xz));
		if (length(m) < .62) { h = hash(vec2(floor((atan(m.y, m.x) + 3.1416) * 1.27), floor(UV.y * 3.) + floor(MODEL_MATRIX[3].x))); plomb = max(plomb, 1. - smoothstep(.02, .06, abs(fract((atan(m.y, m.x) + 3.1416) * 1.27) - .5) * -1. + .5)); }
		vec3 v = h < .35 ? vec3(.2, .015, .02) : (h < .7 ? vec3(.02, .05, .2) : (h < .88 ? vec3(.26, .13, .02) : vec3(.02, .12, .06)));
		ALBEDO = mix(v * .5, vec3(.012), plomb);
		EMISSION = v * (1. - plomb) * feu;
		ROUGHNESS = mix(.2, .8, plomb);
		SPECULAR = .6;
	} else {
	if (r > 1.) discard;
	float k = 6.2831853 / 12.;
	float id = floor(a / k + .5);
	float da = a - id * k;
	vec2 p = r * vec2(cos(da), sin(da));
	float stone = 1.;
	// Verres : œil central, douze lancettes, douze trèfles.
	float eye = length(q) - .15;
	float lance = max(abs(p.y) - (.035 + p.x * .19 - .02), max(.24 - p.x, length(p - vec2(.5, 0.)) - .27));
	float trefle = min(length(p - vec2(.79, 0.)) - .075, min(length(p - vec2(.73, .06)) - .055, length(p - vec2(.73, -.06)) - .055));
	float da2 = a - (floor(a / k) + .5) * k;
	vec2 s = r * vec2(cos(da2), sin(da2));
	float ronde = length(s - vec2(.86, 0.)) - .06;
	float g = min(min(eye, lance), min(trefle, ronde));
	float px = fwidth(g) + .002;
	float glass = 1. - smoothstep(-px, px, g);
	float lead = smoothstep(.0, .012, abs(fract(r * 9.) - .5) * .11 - .004) * smoothstep(0., .012, abs(p.y) + (r < .2 ? 1. : 0.) - .003);
	float cell = hash(vec2(id + 20., floor(r * 9.)));
	vec3 tint = cell < .38 ? vec3(.16, .015, .02) : (cell < .72 ? vec3(.02, .045, .17) : (cell < .88 ? vec3(.22, .11, .02) : vec3(.02, .1, .05)));
	float relief = smoothstep(0., .05, g);
	vec3 rock = vec3(.3, .275, .235) * (.55 + .45 * relief) * (.8 + .2 * hash(floor(q * 60.)));
	ALBEDO = mix(rock, tint * .5 * lead, glass);
	EMISSION = tint * glass * lead * feu * (1.3 - r * .6);
	ROUGHNESS = mix(.9, .18, glass);
	SPECULAR = mix(.3, .7, glass);
	}
}
