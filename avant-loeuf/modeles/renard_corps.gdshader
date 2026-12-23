shader_type spatial;
// Peau et poil ras du renard : robe cuite, relief dans le sens du poil, éclairage « duvet » (lumière qui déborde, liseré rasant).
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D robe : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float mouille : hint_range(0, 1) = 0.0;
uniform vec3 teinte : source_color = vec3(1.0);

varying float lustre;

void fragment() {
	vec4 r = texture(relief, UV);
	vec2 n = r.rg * 2.0 - 1.0;
	vec3 N0 = normalize(NORMAL);
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + N0 * sqrt(max(0.05, 1.0 - dot(n, n))));
	vec3 c = texture(robe, UV).rgb * teinte;
	float ao = COLOR.a;
	float ras = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = c * COLOR.r * mix(0.45, 1.0, ao) * mix(1.0, 0.62, mouille) * (1.0 + 0.35 * ras * ras * (1.0 - r.b));
	float nez = smoothstep(0.35, 0.95, r.b);
	lustre = max(nez, 0.18 * mouille);
	ROUGHNESS = mix(mix(0.80, 0.42, mouille), 0.26, nez);
	SPECULAR = mix(0.07 + 0.25 * mouille, 0.6, nez);
	AO = ao; AO_LIGHT_AFFECT = 0.35;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float d = clamp((nl + 0.28) / 1.28, 0.0, 1.0);
	DIFFUSE_LIGHT += d * d * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float e = mix(120.0, 9.0, ROUGHNESS);
	SPECULAR_LIGHT += pow(nh, e) * (e + 2.0) * 0.012 / PI * lustre * step(0.0, nl) * nl * ATTENUATION * LIGHT_COLOR;
}
