shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Plumes : la planche ne contient que des masques (R barbes, G liseré, B barres), la robe vient des couleurs ci-dessous.
// Sommet : R ombre, G hasard de la plume, B région (0 corps, .25 poitrail, .5 camail, .75 aile, 1 queue), A souplesse.
uniform sampler2D planche : filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec3 corps : source_color = vec3(.36, .13, .05);
uniform vec3 poitrail : source_color = vec3(.42, .17, .07);
uniform vec3 camail : source_color = vec3(.55, .25, .08);
uniform vec3 aile : source_color = vec3(.32, .11, .045);
uniform vec3 queue : source_color = vec3(.05, .04, .04);
uniform vec3 lisere : source_color = vec3(.14, .05, .03);
uniform float lisere_force = .55;
uniform float barres = 0.;
uniform vec3 barre_c : source_color = vec3(.08);
uniform float irise = .5;
uniform float gonfle = 0.;       // plumes hérissées
uniform float braise = 0.;       // monstre : le rachis rougeoie
uniform vec3 braise_c : source_color = vec3(1., .12, .03);
uniform float boue = 0.;
uniform float duvet = 0.;
uniform float efface = 0.;
global uniform float wind;
varying float reg; varying float has; varying float ombre;
void vertex(){
	reg = COLOR.b; has = COLOR.g; ombre = COLOR.r;
	float t = COLOR.a;
	VERTEX += NORMAL * t * (gonfle * .02 + wind * .0022 * sin(TIME * 5. + has * 40. + VERTEX.z * 30.));
}
vec3 robe(){
	vec3 c = corps;
	c = mix(c, poitrail, smoothstep(.12, .2, reg)); c = mix(c, camail, smoothstep(.37, .45, reg));
	c = mix(c, aile, smoothstep(.62, .7, reg)); return mix(c, queue, smoothstep(.8, .95, reg));
}
void fragment(){
	vec2 q = fwidth(UV) * 1024.; float loin = max(0., log2(max(max(q.x, q.y), 1.)));
	vec4 m = texture(planche, UV, mix(-.5, .6, clamp(loin * .5, 0., 1.)));      // net de près, sans grain de loin
	if (m.a * (1. + .22 * loin) < .42) discard;
	if (efface > 0. && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(.0671, .00584)))) < efface) discard;
	vec3 c = robe() * (.80 + .42 * has);
	c = mix(c, lisere, m.g * lisere_force * (reg > .45 && reg < .55 ? .85 : 1.));
	c = mix(c, barre_c, barres * smoothstep(.35, .65, m.b));
	c *= mix(.42 + 1.12 * m.r, .52 + .55 * m.r, duvet);
	c *= mix(.45, 1., ombre);
	float bas = smoothstep(.16, .07, (INV_VIEW_MATRIX * vec4(VERTEX, 1.)).y - MODEL_MATRIX[3].y);
	c = mix(c, vec3(.16, .115, .07), boue * bas * .8);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL; float f = pow(1. - clamp(dot(n, VIEW), 0., 1.), 3.);
	// Reflet vert bronze des plumes sombres.
	float noir = 1. - smoothstep(.02, .16, dot(c, vec3(.333)));
	c += irise * noir * mix(vec3(.0, .05, .025), vec3(.03, .0, .05), f) * (.4 + m.r) * ombre;
	ALBEDO = c; NORMAL = n;
	NORMAL_MAP = mix(vec3(.5, .5, 1.), texture(relief, UV).rgb, .9); NORMAL_MAP_DEPTH = .8 / (1. + loin * .7);
	ROUGHNESS = mix(.62, .5, noir); SPECULAR = .28 + .25 * noir * irise;
	BACKLIGHT = c * .55 * (.3 + .7 * COLOR.a);
	RIM = .22; RIM_TINT = .6;
	float veine = braise > .01 ? .35 + .65 * pow(.5 + .5 * sin(TIME * 1.7 - reg * 9. + has * 2.5), 3.) : 0.;     // la chaleur court sous les plumes
	EMISSION = braise_c * braise * veine * (pow(m.r, 5.) * 2.6 + .30 * m.g + .10 * f) * ombre;
}
