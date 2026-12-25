shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Peau des personnages : lumière enveloppée à terminateur doux, reflet net selon COLOR.r,
// lueur selon COLOR.g, liseré d'équipe, éclair de coup, trame quand on se cache.
uniform sampler2D peinture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#ifdef DEUX
uniform sampler2D peinture_2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float fondu = 0.0;
#endif
uniform vec4 eclat : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 equipe : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 ombre : source_color = vec3(0.40, 0.42, 0.66);
uniform float lueur = 1.0;
#ifdef LUMIERE
// légendaires : l'alpha de la peinture porte le masque de lumière (1 = rien, 0,25 = pleine lumière)
uniform float force = 1.2;
uniform float rythme = 2.0;
uniform float dephasage = 0.0;
uniform float sursaut = 0.0;
#endif
#ifdef CACHE
uniform float voile = 1.0;
#endif
#ifdef MYTHIQUE
// mythiques : COLOR.a = 1 - vie (0 : peau, 1 : pointe de flamme) ; UV2 = (chemin le long de la pièce en m, tour 0..1)
uniform vec3 lisiere : source_color = vec3(1.0, 0.6, 0.2);   // liseré de feu ou de givre
uniform vec3 seconde : source_color = vec3(1.0, 0.9, 0.6);   // teinte des ondes qui courent dans les motifs
uniform vec4 allant = vec4(1.0, 0.018, 1.0, 1.0);            // vitesse des flammes, ondulation (m), force du liseré, vitesse des ondes
uniform float rage = 0.0;                                    // 0 : normal, 1 : lumières rouges
varying vec3 flux;
varying vec3 lieu;
#endif
varying vec3 matiere;
#ifdef MYTHIQUE
void vertex() {
	matiere = COLOR.rgb;
	float vie = clamp(1.0 - COLOR.a, 0.0, 1.0);
	flux = vec3(UV2, vie);
	float t = TIME * allant.x + dephasage;
	float o = vie * vie * allant.y;
	VERTEX += vec3(sin(t * 7.3 - UV2.x * 15.0 + VERTEX.z * 5.0), 0.5 * sin(t * 9.1 - UV2.x * 19.0 + VERTEX.x * 7.0), sin(t * 6.1 - UV2.x * 13.0 + VERTEX.x * 6.0)) * o;
	lieu = VERTEX;
}
#else
void vertex() { matiere = COLOR.rgb; }
#endif
void fragment() {
#ifdef CACHE
	float t = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (t > voile) discard;
#endif
	vec4 brut = texture(peinture, UV);
	vec3 c = brut.rgb;
#ifdef DEUX
	c = mix(c, texture(peinture_2, UV).rgb, fondu);
#endif
	// les blancs gardent leur modelé en plein soleil
	c *= 1.0 - 0.2 * smoothstep(0.62, 0.95, min(c.r, min(c.g, c.b)));
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float bord = pow(1.0 - nv, 3.0);
	vec3 haut = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float ciel = clamp(dot(NORMAL, haut) * 0.6 + 0.4, 0.0, 1.0);
	float feu = clamp(matiere.g, 0.0, 1.0);
	ALBEDO = mix(c * (1.0 - 0.8 * feu), eclat.rgb, eclat.a);
	ROUGHNESS = matiere.r;
	EMISSION = c * matiere.g * lueur * 1.05
		+ c * matiere.b * smoothstep(0.42, 0.72, c.r - c.b) * lueur * 1.6
		+ bord * ciel * (c * 0.5 + 0.10) * 0.55
		+ equipe.rgb * equipe.a * bord * 0.75
		+ eclat.rgb * eclat.a * 0.6;
#ifdef LUMIERE
	float lum = clamp((1.0 - brut.a) / 0.75, 0.0, 1.0);
	float souffle = 1.0 + 0.24 * sin(TIME * rythme + dephasage + UV.x * 5.0) + 0.7 * sursaut;
#ifdef MYTHIQUE
	float tm = TIME * allant.x + dephasage;
	vec3 cl = c;
	// ondes de lumière qui courent dans les motifs
	float onde = 0.5 + 0.5 * sin(flux.x * 11.0 - TIME * allant.w * 3.6 + 1.3 * sin(flux.y * 6.2832));
	onde *= onde * onde;
	float vif = 0.72 + 0.75 * onde;
	cl = mix(cl, seconde, 0.55 * onde * (1.0 - flux.z));
	if (flux.z > 0.02) {
		// langues de feu : deux ondes qui montent et se tordent, la pointe se déchire
		float a = flux.y * 6.2832;
		float f1 = sin(a * 2.0 + flux.x * 9.0 - tm * 6.5 + 1.7 * sin(flux.x * 17.0 - tm * 9.0));
		float f2 = sin(flux.x * 26.0 - tm * 13.0 + 2.1 * sin(a * 3.0 + tm * 2.3));
		float n = 0.5 + 0.25 * (f1 + f2);
		float seuil = (flux.z - 0.46) * 1.55;
		float bout = smoothstep(0.0, 0.30, seuil);
		if (n < seuil) discard;
		float braise = 1.0 - smoothstep(0.0, 0.22, n - seuil);
		vif = mix(vif, 0.62 + 0.62 * n, min(1.0, flux.z * 3.0)) + 0.5 * braise * bout;
		cl = mix(cl, seconde, (0.30 * n * n + 0.45 * braise * bout) * min(1.0, flux.z * 2.0));
	}
	float rouge = max(cl.r, max(cl.g, cl.b));
	cl = mix(cl, vec3(1.0, 0.10 + 0.25 * onde, 0.06) * rouge, rage);
	// liseré vivant : il monte le long du corps
	float leche = 0.5 + 0.5 * sin(lieu.y * 13.0 - tm * 4.2 + 1.9 * sin(lieu.x * 8.0 + tm * 1.3) + 1.4 * sin(lieu.z * 9.0 - tm * 1.7));
	float b2 = (1.0 - nv) * (1.0 - nv);
	EMISSION *= 1.0 - 0.85 * max(lum, flux.z);   // pas de contre-jour blanc sur ce qui éclaire déjà
	b2 *= 1.0 - flux.z;
	ALBEDO *= 1.0 - 0.80 * lum;
	EMISSION += cl * lum * force * vif * (souffle + 0.35 * rage) * lueur * (1.0 - eclat.a);
	EMISSION += mix(lisiere, vec3(1.0, 0.08, 0.05), rage) * b2 * (0.18 + 0.82 * leche * leche) * allant.z * (0.75 + 0.6 * sursaut + 0.5 * rage) * (1.0 - lum) * (1.0 - eclat.a);
#else
	ALBEDO *= 1.0 - 0.72 * lum;
	EMISSION += c * lum * force * souffle * lueur * (1.0 - eclat.a);
#endif
#endif
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float d = smoothstep(-0.22, 0.52, nl);
	float a = LIGHT_IS_DIRECTIONAL ? mix(0.15, 1.0, ATTENUATION) : ATTENUATION;
	float l = d * a;
	vec3 teinte = mix(ombre * 0.55, vec3(1.0), l);
	DIFFUSE_LIGHT += teinte * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : l);
	vec3 h = normalize(LIGHT + VIEW);
	float g = ROUGHNESS;
	float s = pow(max(dot(NORMAL, h), 0.0), mix(12.0, 90.0, g));
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.25, 0.75, s) * g * g * 0.55 * l / PI;
}
