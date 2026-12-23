shader_type spatial;
render_mode cull_disabled;
// Peau, crête, bec, écailles, oeil, gencives. Le genre est dans l'alpha du sommet : 0 peau, .25 corne, .5 écailles, .75 oeil, 1 gencive.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;   // R papilles, G écailles, B bruit
uniform vec3 teinte_peau : source_color = vec3(1.);
uniform vec3 teinte_patte : source_color = vec3(1.);
uniform vec3 iris : source_color = vec3(.80, .30, .04);
uniform vec3 lueur : source_color = vec3(0.);
uniform float lueur_force = 0.;
uniform float noirceur = 0.;
uniform float cligne = 0.;
uniform float sang = 0.;
uniform float efface = 0.;
varying float genre; varying vec3 mp;
void vertex(){ genre = COLOR.a; mp = VERTEX; }
vec3 bosse(vec3 n, vec3 v, float h, float k){
	vec3 dx = dFdx(v), dy = dFdy(v); vec3 a = cross(dy, n), b = cross(n, dx); float d = dot(dx, a);
	vec3 g = sign(d) * (dFdx(h) * a + dFdy(h) * b); return normalize(max(abs(d), 1e-12) * n - g * k);
}
void fragment(){
	if (efface > 0. && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(.0671, .00584)))) < efface) discard;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL; vec3 c = COLOR.rgb; vec3 g = texture(grain, UV).rgb;
	int k = int(genre * 4. + .5); ROUGHNESS = .5; SPECULAR = .5;
	if (k == 0) {
		c *= teinte_peau * (.80 + .4 * g.r); n = bosse(n, VERTEX, g.r, .0005); ROUGHNESS = .46; BACKLIGHT = vec3(.5, .07, .04) * c * 1.6; c = mix(c, vec3(.05, .015, .02), noirceur);
	} else if (k == 1) {
		c *= .82 + .3 * g.b; ROUGHNESS = .3; c = mix(c, vec3(.05, .042, .04), noirceur * step(.3, COLOR.g)); SPECULAR = .6;
	} else if (k == 2) {
		c *= teinte_patte * (.78 + .35 * g.g); n = bosse(n, VERTEX, g.g, .0006); ROUGHNESS = .5; c = mix(c, vec3(.045, .04, .04), noirceur);
	} else if (k == 3) {
		vec2 u = (UV - .5) * 2.; float r = length(u); float a = atan(u.x, u.y);
		float fil = .75 + .25 * sin(a * 34. + sin(r * 40.) * 1.5);
		vec3 ir = iris * fil * mix(1.15, .45, smoothstep(.2, .47, r)); float pup = smoothstep(.215, .185, r);
		c = mix(ir, vec3(.006), pup); c = mix(c, vec3(.03, .012, .008), smoothstep(.47, .53, r)); c += .5 * g.b * 0.;
		ROUGHNESS = .04; SPECULAR = .9;
		EMISSION = lueur * lueur_force * smoothstep(.62, .1, r) * (.65 + .35 * fil);
		float p = mix(-1.1, .75, cligne); if (-u.y * .8 < p - .25 && cligne > .02 || u.y > .62) { c = vec3(.42, .20, .15) * (.7 + .5 * g.r); ROUGHNESS = .55; EMISSION = vec3(0.); SPECULAR = .3; }
	} else {
		n = bosse(n, VERTEX, g.b * .7 + g.r * .5, .012); ROUGHNESS = .16 + .2 * g.b; SPECULAR = .7; c *= .7 + .6 * g.b; BACKLIGHT = c * vec3(.6, .1, .08);
	}
	c = mix(c, vec3(.16, .004, .004), sang * smoothstep(.45, .7, g.b + g.r * .3) * (k == 3 ? 0. : 1.));
	ALBEDO = c; NORMAL = n;
}
