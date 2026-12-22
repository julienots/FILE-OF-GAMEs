shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, fog_disabled, cull_disabled;
// Lueur d'une fenêtre habitée, vue du dehors : fond de pièce chaud, rideaux plissés, une flamme qui vit.
// De près elle s'efface et laisse voir la vraie pièce derrière la vitre.
uniform float pres = 3.5;
uniform float loin = 11.0;
varying flat float h;
varying vec3 vp;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n2(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3. - 2. * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	h = h2(MODEL_MATRIX[3].xz + MODEL_MATRIX[3].yy * .37);
	vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
	vec2 u = UV - .5;
	float vie = .84 + .13 * n2(vec2(TIME * 2.7 + h * 40., h * 9.)) + .04 * sin(TIME * 15. + h * 30.);
	vec2 foyer = vec2((h - .5) * .5, .12);
	float g = exp(-length((u - foyer) * vec2(1.5, 1.25)) * 2.6);
	vec3 c = mix(vec3(.1, .028, .008), vec3(1., .47, .13), g) + vec3(.5, .3, .1) * pow(g, 6.);
	// Rideaux tirés plus ou moins selon la maison, avec leur ourlet et leurs plis.
	float ouvert = .16 + .22 * fract(h * 7.3);
	float bord = abs(u.x) + .07 * sin(u.y * 3.1 + h * 6.) * step(0., u.x) - .05 * u.y;
	float rideau = smoothstep(ouvert, ouvert + .02, bord);
	float pli = .62 + .38 * sin(u.x * 46. + sin(u.y * 6. + h * 9.) * 1.1);
	c = mix(c, c * vec3(.5, .3, .2) * pli, rideau);
	c *= .72 + .28 * n2(UV * vec2(7., 9.) + h * 30.);                 // verre soufflé, crasse
	vec2 b = smoothstep(vec2(.5), vec2(.38), abs(u));
	c *= .4 + .6 * b.x * b.y;
	ALBEDO = c * vie * 1.15;
	ALPHA = .88 * smoothstep(pres, loin, length(vp));
}
