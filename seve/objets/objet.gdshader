shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Objets vedettes : même lumière que les personnages. COLOR.r reflet, COLOR.g lueur propre,
// COLOR.b lumière venue du dedans (cosses). UV2 : phase et force de la vague du bord (pied de l'escargot).
uniform sampler2D peinture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 eclat : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 equipe : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 ombre : source_color = vec3(0.40, 0.42, 0.66);
uniform float lueur = 1.0;
uniform float battement = 0.0;
uniform float dedans = 0.0;
uniform vec3 lumiere : source_color = vec3(1.0, 0.72, 0.28);
uniform float nervures = 0.0;   // cosse royale : l'or des nervures bat du bas vers le haut
uniform float vague = 0.0;
uniform float temps = 0.0;
varying vec3 matiere;
varying float long;
void vertex() {
	matiere = COLOR.rgb;
	long = UV2.x;
	float w = sin(UV2.x + temps * 7.5);
	float f = UV2.y * vague;
	VERTEX.y += (0.5 + 0.5 * w) * 0.075 * f;
	VERTEX.xz += normalize(NORMAL.xz + vec2(1e-4)) * (0.022 + 0.035 * sin(UV2.x + temps * 7.5 - 1.3)) * f;
}
void fragment() {
	vec3 c = texture(peinture, UV).rgb;
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float bord = pow(1.0 - nv, 3.0);
	vec3 haut = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float ciel = clamp(dot(NORMAL, haut) * 0.6 + 0.4, 0.0, 1.0);
	float feu = clamp(matiere.g, 0.0, 1.0);
	float bat = lueur * (1.0 + battement * sin(TIME * 3.4));
	float d = matiere.b * dedans;
	ALBEDO = mix(c * (1.0 - 0.8 * feu), eclat.rgb, eclat.a);
	ROUGHNESS = matiere.r;
	float seve = nervures * smoothstep(0.38, 0.66, c.r - c.b) * step(0.001, long) * (0.35 + 0.65 * pow(0.5 + 0.5 * sin(long * 1.6 - TIME * 2.6), 3.0)) * (1.0 + 1.2 * dedans);
	EMISSION = c * matiere.g * bat * 1.05
		+ (c * 0.75 + 0.25 * lumiere) * lumiere * d
		+ c * seve * 0.9
		+ bord * ciel * (c * 0.5 + 0.10) * 0.55
		+ equipe.rgb * equipe.a * bord * 0.75
		+ eclat.rgb * eclat.a * 0.6;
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
