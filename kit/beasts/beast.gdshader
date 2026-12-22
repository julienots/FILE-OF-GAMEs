shader_type spatial;
render_mode cull_disabled;
// Bêtes et monstres : même matière que kit/skin.gdshader (gore, dissolve, wet, glow), plus :
// - cartes alpha (poils, plumes, algues) dans la même surface, donc un seul appel de dessin ;
// - COLOR.rgb = position au repos (0..1), pour que sang et dissolution ne glissent pas sur la peau animée ;
// - COLOR.a = 1 sur les cartes.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
// R = occlusion, G = rugosité, B = lueur (yeux).
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 glow_color : source_color = vec3(1.0, 0.75, 0.35);
uniform float glow = 0.0;
uniform float wet = 0.0;
uniform float gore = 0.0;
uniform float flesh = 0.35;          // lumière qui traverse la chair, les plumes, les lambeaux
uniform float fuzz = 0.0;            // liseré clair du pelage à contre-jour
uniform float dissolve = 0.0;        // 0 entier, 1 disparu (métamorphose)
uniform vec4 edge_color : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform vec3 rest_size = vec3(2.0);  // étendue du corps au repos (m), pour garder l'échelle du bruit
uniform vec3 gore_dir = vec3(0.0, -0.35, -0.8); // le sang se concentre vers la gueule et le bas
uniform vec3 drift = vec3(0.0);     // traîne des algues, plumes et mèches (repère du corps)
varying vec3 op;
varying float card;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){
	op = COLOR.rgb;
	card = COLOR.a;
	if (card > 0.5) {
		// UV2.x : distance à la racine (m) ; UV2.y : phase propre à la mèche.
		float d = UV2.x;
		float t = TIME * 1.7 + UV2.y * 6.2832;
		VERTEX += vec3(sin(t) * 0.09, 0.02 * sin(t * 1.7), cos(t * 0.83) * 0.07) * d + drift * d * (0.35 + d);
	}
}
void fragment(){
	vec4 a = texture(albedo_tex, UV);
	if (card > 0.5 && a.a < 0.42) discard;
	vec3 q = op * rest_size;
	if (dissolve > 0.001) {
		float d = n3(q * 9.0) * 0.65 + n3(q * 31.0) * 0.35;
		if (d < dissolve) discard;
		EMISSION += edge_color.rgb * smoothstep(0.09, 0.0, d - dissolve) * 3.0;
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 c = a.rgb * tint.rgb;
	float rough = mix(orm.g, orm.g * 0.35, wet);
	if (gore > 0.001) {
		float zone = clamp(0.72 + dot(op - vec3(0.5), gore_dir), 0.0, 1.0);
		float k = gore * zone;
		float g = smoothstep(1.0 - k * 0.8, 1.12 - k * 0.8, n3(q * 5.0) * 0.6 + n3(q * 17.0) * 0.4 + 0.12);
		c = mix(c, vec3(0.085, 0.003, 0.004), g * 0.92);
		rough = mix(rough, 0.16, g);
	}
	if (card > 0.5 && !FRONT_FACING) NORMAL = -NORMAL;
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	if (fuzz > 0.0) c *= 1.0 + fuzz * pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = c * mix(1.0, 0.72, wet);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	// mèches, plumes et pelage : reflet doux, sinon ils blanchissent en plein soleil
	float hairy = max(card, step(0.001, fuzz));
	ROUGHNESS = mix(rough, max(rough, 0.6), hairy);
	SPECULAR = mix(0.45, 0.14, hairy);
	BACKLIGHT = c * vec3(1.0, 0.45, 0.3) * flesh;
	EMISSION += glow_color * orm.b * glow;
}
