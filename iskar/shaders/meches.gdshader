shader_type spatial;
render_mode cull_disabled;
// Cheveux, barbe, sourcils et cils : cartes découpées, reflet étiré le long de la mèche.
uniform sampler2D meches_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 teinte : source_color = vec4(1.0);
uniform float touche = 0.0;
uniform float vent = 0.0;
varying float occ;
void vertex(){ occ = COLOR.b; }
void fragment(){
	vec4 a = texture(meches_tex, UV); ALBEDO = a.rgb * teinte.rgb * mix(0.45, 1.0, occ); ALPHA = a.a; ALPHA_SCISSOR_THRESHOLD = 0.36;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.62; SPECULAR = 0.18; AO = occ; AO_LIGHT_AFFECT = 0.5; EMISSION = vec3(1.0, 0.25, 0.1) * touche * 0.03;
}
void light(){
	float nl = dot(NORMAL, LIGHT); vec3 l = LIGHT_COLOR * ATTENUATION / PI; DIFFUSE_LIGHT += l * clamp((nl + 0.35) / 1.82, 0.0, 1.0);
	vec3 H = normalize(LIGHT + VIEW); vec3 T = normalize(cross(NORMAL, cross(vec3(0.0, 1.0, 0.0), NORMAL) + vec3(0.0001))); float th = dot(T, H); float s = sqrt(max(0.0, 1.0 - th * th));
	SPECULAR_LIGHT += l * smoothstep(-0.2, 0.4, nl) * (pow(s, 120.0) * 0.10 * vec3(1.0) + pow(s, 26.0) * 0.7 * ALBEDO);
}
