shader_type spatial;
// Peau, étoffes, cuirs et aciers dans une seule planche. COLOR : r peau, g flottement, b occlusion.
global uniform float nuit;
global uniform vec4 teinte_ciel : source_color;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap; // R occlusion, G rugosité, B lueur, A métal
uniform vec4 lueur : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float force = 2.2;
uniform vec4 teinte : source_color = vec4(1.0);
uniform float touche = 0.0;
uniform float dissout = 0.0;
uniform float emprise = 0.0;
uniform float sale = 0.0;
varying vec3 op;
varying float peau;
float h(vec3 q){ return fract(sin(dot(q, vec3(12.98, 78.23, 37.71))) * 43758.5453); }
void vertex(){ op = VERTEX; peau = COLOR.r; }
void fragment(){
	if (dissout > 0.001) { float d = h(floor(op * 42.0)) * 0.6 + h(floor(op * 15.0)) * 0.4; if (d < dissout) discard; EMISSION += lueur.rgb * smoothstep(0.1, 0.0, d - dissout) * 3.0; }
	vec4 a = texture(albedo_tex, UV); vec4 o = texture(orm_tex, UV); float occ = o.r * COLOR.b;
	ALBEDO = a.rgb * teinte.rgb * mix(1.0, 0.45, sale * smoothstep(0.35, 0.7, h(floor(op * 90.0)) * 0.3 + 0.7 * fract(sin(op.y * 9.0 + op.x * 13.0) * 0.5 + 0.5)));
	// Repère tangent tiré des dérivées : les maillages n'ont pas de tangentes.
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX); vec2 ua = dFdx(UV), ub = dFdy(UV); float de = ua.x * ub.y - ua.y * ub.x; vec3 T = (px * ub.y - py * ua.y) * sign(de), B = (px * ub.x - py * ua.x) * sign(de);
	float ec = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20)); vec3 nm = texture(normal_tex, UV).xyz * 2.0 - 1.0; nm.z = sqrt(max(0.05, 1.0 - dot(nm.xy, nm.xy))); nm.xy *= 1.15; NORMAL = normalize(NORMAL * nm.z + (T * nm.x + B * nm.y) * ec);
	AO = occ; AO_LIGHT_AFFECT = 0.35; ROUGHNESS = clamp(o.g, 0.07, 1.0); METALLIC = o.a * 0.92; SPECULAR = 0.5;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += teinte_ciel.rgb * occ * (ALBEDO * 0.22 + pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) * 0.075); // clarté du ciel : lisible jusque dans l'ombre
	EMISSION += vec3(0.10, 0.15, 0.26) * nuit * f * 0.55; // liseré de lune
	EMISSION += lueur.rgb * max(0.0, o.b - 0.14) * 1.16 * force + vec3(1.0, 0.25, 0.1) * touche * (0.03 + 0.55 * f) + vec3(1.0, 0.42, 0.12) * emprise * (0.05 + 0.9 * f);
}
void light(){
	float nl = dot(NORMAL, LIGHT); vec3 l = LIGHT_COLOR * ATTENUATION / PI; float c = max(nl, 0.0);
	// Peau : la lumière déborde dans l'ombre, rouge d'abord.
	vec3 w = vec3(0.20, 0.13, 0.11); vec3 sss = clamp((vec3(nl) + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);
	DIFFUSE_LIGHT += l * mix(vec3(c), sss, peau) * (1.0 - METALLIC);
	vec3 H = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, H), 0.0); float lh = max(dot(LIGHT, H), 0.0); float al = ROUGHNESS * ROUGHNESS; float a2 = al * al; float d = nh * nh * (a2 - 1.0) + 1.0;
	float g = 0.25 / (max(lh * lh, 0.1) * (al + 0.5)); vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	SPECULAR_LIGHT += l * c * min(a2 / (d * d) * g, 40.0) * (f0 + (1.0 - f0) * pow(1.0 - lh, 5.0) * 0.6);
}
