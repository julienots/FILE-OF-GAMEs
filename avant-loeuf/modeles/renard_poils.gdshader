shader_type spatial;
// Nappes de poils : couleur de la robe portée par les sommets (racine, pointe), mèches en alpha franc, normale de la peau, reflet le long du brin.
render_mode cull_disabled, alpha_to_coverage, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D meches : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float mouille : hint_range(0, 1) = 0.0;
uniform float seuil : hint_range(0, 1) = 0.42;
uniform vec3 teinte : source_color = vec3(1.0);
varying vec3 racine;

void vertex() {
	racine = COLOR.rgb;
}

void fragment() {
	vec4 m = texture(meches, UV);
	float a = m.a;
	// vu de loin la mèche devient une moyenne : seuil tramé, la couverture reste juste et le grain fait poil
	float mi = clamp(log2(max(length(dFdx(UV) * vec2(1024.0, 512.0)), length(dFdy(UV) * vec2(1024.0, 512.0)))) * 0.55, 0.0, 1.0);
	float tr = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float s = mix(seuil, 0.26 + 0.26 * tr, mi);
	if (UV.x > 0.75 && UV.y > 0.5) s = mix(0.38, 1.2, mi * 1.4);   // moustaches : elles s'effacent avant de scintiller
	ALPHA = clamp((a - s) / max(fwidth(a), 0.0001) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5; ALPHA_ANTIALIASING_EDGE = 0.3; ALPHA_TEXTURE_COORDINATE = UV * vec2(1024.0, 512.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float v = m.g;
	float t = (m.r - 0.5) * 1.5 * (1.0 - 0.65 * mi);
	vec3 c = racine * teinte;
	c *= (0.84 + 0.24 * v) * (1.0 + t);
	c = mix(c, c * 1.12 + 0.015, smoothstep(0.55, 1.0, v));
	float ao = COLOR.a;
	float ras = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = c * mix(0.45, 1.0, ao) * mix(1.0, 0.6, mouille) * (1.0 + 0.15 * ras * ras);
	ROUGHNESS = mix(0.72, 0.38, mouille);
	SPECULAR = 0.2;
	AO = ao; AO_LIGHT_AFFECT = 0.35;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float d = clamp((nl + 0.38) / 1.38, 0.0, 1.0);
	float contre = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0) * 0.35;
	DIFFUSE_LIGHT += (d * d + contre) * ATTENUATION * LIGHT_COLOR / PI;
}
