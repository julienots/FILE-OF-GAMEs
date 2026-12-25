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
varying vec3 matiere;
void vertex() { matiere = COLOR.rgb; }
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
	ALBEDO *= 1.0 - 0.72 * lum;
	EMISSION += c * lum * force * souffle * lueur * (1.0 - eclat.a);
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
