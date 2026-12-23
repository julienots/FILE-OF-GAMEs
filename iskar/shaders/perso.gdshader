shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_tex : filter_linear_mipmap; // R occlusion, G rugosité, B lueur, A métal
uniform vec4 lueur : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float force = 2.2;
uniform vec4 teinte : source_color = vec4(1.0);
uniform float touche = 0.0;
uniform float dissout = 0.0;
varying vec3 op;
float h(vec3 q){ return fract(sin(dot(q, vec3(12.98, 78.23, 37.71))) * 43758.5453); }
void vertex(){ op = VERTEX; }
void fragment(){
	if (dissout > 0.001) { float d = h(floor(op * 42.0)) * 0.6 + h(floor(op * 15.0)) * 0.4; if (d < dissout) discard; EMISSION += lueur.rgb * smoothstep(0.1, 0.0, d - dissout) * 3.0; }
	vec4 a = texture(albedo_tex, UV); vec4 o = texture(orm_tex, UV);
	ALBEDO = a.rgb * teinte.rgb;
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	AO = o.r; AO_LIGHT_AFFECT = 0.4; ROUGHNESS = clamp(o.g, 0.08, 1.0); METALLIC = o.a * 0.85; SPECULAR = 0.45;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += lueur.rgb * o.b * force + vec3(1.0, 0.25, 0.1) * touche * (0.05 + 0.75 * f) + lueur.rgb * f * 0.10 * force * 0.4;
}
