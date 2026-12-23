shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Arbres au loin : un panneau tourné vers l'oeil, image peinte par outils/monde/imposteurs.gd. CUSTOM : tirage, espèce, largeur, hauteur.
#include "res://monde/lumiere.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 seuils = vec4(11.0, 14.0, 44.0, 52.0);
varying vec3 lum;
varying float fondu;
varying vec2 uv;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, e = CAMERA_POSITION_WORLD - o; float d = length(e.xz);
	fondu = smoothstep(seuils.z, seuils.w, d);
	if (fondu <= 0.0) VERTEX = vec3(0.0, 0.0, 9e4);
	else {
		vec3 f = vec3(e.x, 0.0, e.z) / d, r = vec3(f.z, 0.0, -f.x);
		float s = INSTANCE_CUSTOM.x < 0.5 ? -1.0 : 1.0;
		vec3 v = o + r * VERTEX.x * INSTANCE_CUSTOM.z + vec3(0.0, VERTEX.y * INSTANCE_CUSTOM.w, 0.0);
		vec3 n = normalize(r * VERTEX.x * 1.7 + f * 0.75 + vec3(0.0, VERTEX.y * 1.3 - 0.25, 0.0));
		float k = INSTANCE_CUSTOM.y;
		uv = vec2((mod(k, 3.0) + 0.5 + VERTEX.x * s * 0.985) / 3.0, (floor(k / 3.0) + 1.0 - VERTEX.y * 0.985 - 0.007) / 2.0);
		lum = eclaire(vec3(1.0), n, o + vec3(0.0, 40.0, 0.0), CAMERA_POSITION_WORLD, 0.75 + 0.25 * VERTEX.y, 0.45) * vec3(0.72, 0.68, 0.62) * mix(vec3(0.84, 0.94, 0.92), vec3(1.18, 1.05, 0.88), fract(INSTANCE_CUSTOM.x * 7.0));
		VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
	}
}
void fragment() {
	float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (fondu < 0.999 && 1.0 - g >= fondu) discard;
	vec2 dx = dFdx(uv) * vec2(1020.0, 768.0), dy = dFdy(uv) * vec2(1020.0, 768.0);
	vec4 c = texture(image, uv);
	if (c.a * (1.0 + max(0.5 * log2(max(dot(dx, dx), dot(dy, dy))), 0.0) * 0.12) < 0.46) discard;
	ALBEDO = c.rgb * lum * vec3(0.87, 1.02, 1.0);
}
