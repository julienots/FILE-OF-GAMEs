shader_type canvas_item;
// L'intérieur de l'oeuf, vu par celui qui y est : membrane, vaisseaux, lumière du dehors, fissures qu'on ouvre.
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;   // r nuage, g crêtes (vaisseaux), b grains
uniform float aspect = 1.78;
uniform float coeur = 0.0;        // battement 0..1
uniform float eveil = 1.0;        // 0 noir, 1 éclairé
uniform float ombre = 0.0;        // passage de la mère devant la lumière, -1..1 hors champ aux bords
uniform float jour = 0.0;         // la coquille cède
uniform vec3 fissures[14];        // x, y, avancée
uniform int nb = 0;
uniform vec2 choc = vec2(0.0);

vec2 tourne(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }

void fragment() {
	vec2 p = (UV - .5) * vec2(aspect, 1.0) * 2.0 + choc;
	float r = length(p * vec2(.62, .80));
	float bombe = sqrt(max(0.0, 1.0 - min(r * r * .72, .985)));      // courbure de la coquille
	vec2 s = p / (.55 + bombe * .75);                                   // la matière fuit vers les bords
	vec2 lp = p - vec2(.35 + .05 * sin(TIME * .13), -.42);
	float lum = exp(-dot(lp, lp) * .62) * 1.15 + .16 * bombe;
	float om = exp(-pow((p.x - ombre * 3.4) * .85, 2.0) - pow((p.y + .1) * .45, 2.0)) ; lum *= 1.0 - .72 * om;
	float n = texture(bruit, s * .23).r; float n2 = texture(bruit, s * .9 + 3.1).r; float g = texture(bruit, s * 3.2).b;
	vec2 w = s + (vec2(n, texture(bruit, s * .23 + 7.3).r) - .5) * .55;
	float v1 = .55 * smoothstep(.90, .995, texture(bruit, w * .20).g); float v2 = smoothstep(.84, .99, texture(bruit, w * .52 + 1.7).g); float v3 = smoothstep(.86, 1.0, texture(bruit, w * 1.25 + 5.0).g);
	float veines = clamp(v1 * (.95 + .25 * coeur) + v2 * .55 + v3 * .25, 0.0, 1.0) * smoothstep(1.35, .25, r);
	vec3 peau = mix(vec3(.30, .012, .006), vec3(1.0, .30, .070), clamp(lum * (.70 + .55 * n), 0.0, 1.0));
	peau = mix(peau, vec3(1.0, .56, .22), smoothstep(.72, 1.25, lum) * .55);
	peau *= .84 + .32 * n2; peau += vec3(.55, .16, .05) * smoothstep(.62, .95, g) * lum * .28;
	peau = mix(peau, peau * vec3(.42, .06, .05), veines * .88);
	peau *= .92 + .16 * coeur;
	// Notre propre corps, replié, en bas du champ
	float corps = smoothstep(.10, -.30, length((p - vec2(-.15, 1.42)) * vec2(.52, .95)) - .72 - .05 * n + .012 * coeur); peau *= 1.0 - .86 * corps;
	float c2 = smoothstep(.06, -.10, length(tourne(p - vec2(-1.55, .80), -.5) * vec2(.9, 1.7)) - .42); peau *= 1.0 - .72 * c2;
	vec3 col = peau * (.06 + 1.12 * lum) * mix(.25, 1.0, bombe);
	// Fissures : rayons brisés autour de chaque coup, lumière blanche du dehors
	float f = 0.0; float bordn = 0.0; float halo = 0.0; float trou = 0.0;
	for (int i = 0; i < nb; i++) {
		vec2 d = p - fissures[i].xy; float a = fissures[i].z; float l = length(d); float R = .10 + .50 * a; float gi = float(i) * 1.9;
		if (l > R * 2.2) continue;
		float an0 = atan(d.y, d.x); float pas = l * 13.0 + gi; float k0 = floor(pas); float se = floor(an0 * 1.2 + gi); float c0 = fract(sin(k0 * 41.3 + se * 7.7 + gi) * 9341.7) - .5; float c1 = fract(sin((k0 + 1.0) * 41.3 + se * 7.7 + gi) * 9341.7) - .5; float casse = mix(c0, c1, fract(pas)); vec2 q = tourne(d, casse * .40 * smoothstep(.02, .10, l) + (texture(bruit, d * 3.0 + gi).r - .5) * .12);
		float nr = 5.0 + mod(float(i), 3.0); float an = atan(q.y, q.x) + gi; float k = floor(an / 6.2832 * nr + .5); float ec = abs(sin((an - k * 6.2832 / nr) * .5)) * 2.0 * l;
		float long_ = R * (.55 + .75 * fract(sin(k * 12.9898 + gi * 7.1) * 43758.5)); float larg = (.0025 + .0125 * a) * smoothstep(long_, 0.0, l);
		f = max(f, smoothstep(larg, larg * .25, ec) * smoothstep(long_, long_ * .78, l));
		bordn = max(bordn, smoothstep(larg * 3.4, larg * 1.1, ec) * smoothstep(long_, long_ * .70, l));
		halo += exp(-ec * 30.0) * smoothstep(long_ * 1.25, 0.0, l) * .20 * a + exp(-l * 7.0) * .30 * a;
		float bord = l + (texture(bruit, vec2(an * .4 + gi, float(i) * .13)).r - .5) * .10; trou = max(trou, smoothstep(.0, -.010, l + .10 * abs(casse) + (fract(sin(se * 3.7 + gi) * 77.7) - .5) * .09 - .12 * smoothstep(.55, 1.0, a)));
	}
	col *= 1.0 - .62 * bordn; col += vec3(1.0, .55, .24) * halo * (.7 + .3 * lum) * 1.25; col = mix(col, vec3(1.0, .93, .80) * 1.25, clamp(max(f * .95, trou), 0.0, 1.0));
	float grain = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5); col += (grain - .5) * .022;
	col *= eveil; col = mix(col, vec3(1.0, .95, .86), clamp(jour * 1.5 - .5 + jour * exp(-r * (1.6 - jour)), 0.0, 1.0) * step(.001, jour));
	COLOR = vec4(col, 1.0);
}
