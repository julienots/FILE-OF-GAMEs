shader_type spatial;
render_mode cull_disabled;
// Étoffes, cheveux, soie, algues : même contrat que skin.gdshader, avec découpe par l'alpha et balancement.
// COLOR.rgb = teinte, COLOR.a = souplesse (0 cousu au corps, 1 bout libre).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 glow_color : source_color = vec3(1.0, 0.75, 0.35);
uniform float glow = 0.0;
uniform float wet = 0.0;
uniform float gore = 0.0;
uniform float flesh = 0.35;
uniform float dissolve = 0.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform vec3 drag = vec3(0.0);       // traîne (repère de l'être), écrite par limb.gd
uniform float sway = 0.03;
varying vec3 op;
varying float soft;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){
	op = VERTEX;
	soft = COLOR.a;
	float k = COLOR.a * COLOR.a;
	float w = TIME * 1.7 + VERTEX.x * 3.1 + VERTEX.z * 2.3 + VERTEX.y * 1.4;
	VERTEX += (drag + vec3(sin(w), 0.35 * sin(w * 1.3 + 1.0), cos(w * 0.83)) * sway * (1.0 + 2.5 * length(drag))) * k;
	VERTEX.y = max(VERTEX.y, 0.012);
}
void fragment() {
	vec4 a = texture(albedo_tex, UV);
	if (a.a < 0.42) discard;
	if (dissolve > 0.001) {
		float d = n3(op * 9.0) * 0.65 + n3(op * 31.0) * 0.35;
		if (d < dissolve) discard;
		EMISSION += edge_color.rgb * smoothstep(0.09, 0.0, d - dissolve) * 3.0;
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 c = a.rgb * tint.rgb * COLOR.rgb;
	float rough = mix(orm.g, orm.g * 0.35, wet);
	if (gore > 0.001) {
		float g = smoothstep(1.0 - gore * 0.75, 1.12 - gore * 0.75, n3(op * 5.0) * 0.6 + n3(op * 17.0) * 0.4 + 0.12);
		c = mix(c, vec3(0.085, 0.003, 0.004), g * 0.92);
		rough = mix(rough, 0.16, g);
	}
	ALBEDO = c;
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	BACKLIGHT = c * vec3(1.0, 0.8, 0.65) * flesh;
	EMISSION += glow_color * orm.b * glow;
}
