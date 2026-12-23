shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Arbres et haies de près : rameaux découpés, écorce scannée, lumière au sommet. INSTANCE_CUSTOM : tirage, étage (0 près, 1 milieu, 2 ombre).
#include "res://monde/lumiere.gdshaderinc"
uniform sampler2D feuillage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray col : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray rel : filter_linear_mipmap, repeat_enable;
uniform vec4 seuils = vec4(11.0, 14.0, 44.0, 52.0);   // passage près / milieu, milieu / loin
uniform float plat = 0.0;                             // 1 : sans lumière, pour peindre les images lointaines
global uniform float wind;
varying vec3 lum;
varying float sorte;
varying float fondu;
varying float sens;
varying float pied;                                   // hauteur au-dessus du sol : mousse du tronc
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz), t = INSTANCE_CUSTOM.x * 6.28, e = INSTANCE_CUSTOM.y;
	sorte = UV2.y; sens = 1.0; fondu = 1.0; pied = v.y - o.y;
	if (plat < 0.5) {
		float h = max(v.y - o.y, 0.0), f = UV2.x;
		v.xz += wind * vec2(0.86, 0.51) * (0.010 * h * (0.6 + 0.4 * sin(TIME * 0.9 + t)) + f * 0.07 * sin(TIME * 1.9 + v.x * 0.9 + t)) + wind * f * 0.035 * vec2(sin(TIME * 5.1 + v.y * 5.0 + v.z * 4.0), cos(TIME * 4.3 + v.x * 5.0));
		if (e < 0.5) fondu = 1.0 - smoothstep(seuils.x, seuils.y, d);
		else if (e < 1.5) { fondu = d < seuils.y + 2.0 ? smoothstep(seuils.x, seuils.y, d) : 1.0 - smoothstep(seuils.z, seuils.w, d); sens = d < seuils.y + 2.0 ? -1.0 : 1.0; }
		vec3 te = mix(vec3(0.86, 0.95, 0.92), vec3(1.16, 1.05, 0.88), fract(INSTANCE_CUSTOM.x * 7.0));
		lum = eclaire(vec3(1.0), n, v, CAMERA_POSITION_WORLD, COLOR.a, sorte < 0.5 ? 0.75 : 0.0) * COLOR.rgb * 1.6 * (sorte < 0.5 ? te * vec3(0.52, 0.57, 0.50) : vec3(sorte > 1.5 ? 0.55 : 0.74));
	} else lum = COLOR.rgb * 1.6 * COLOR.a;
	VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
}
void fragment() {
	float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (fondu < 0.999 && (sens > 0.0 ? g : 1.0 - g) >= fondu) discard;
	vec3 a = vec3(1.0);
	if (sorte < 0.5) {
		vec2 dx = dFdx(UV) * 1024.0, dy = dFdy(UV) * 1024.0;
		float l = max(0.5 * log2(max(dot(dx, dx), dot(dy, dy))), 0.0);
		vec4 c = texture(feuillage, UV);
		if (c.a * (1.0 + l * 0.28) < 0.48) discard;
		a = c.rgb;
	} else if (sorte < 1.5) {
		// Écorce : crevasses creusées, flancs des côtes éclairés, gris-brun ; mousse et ombre au pied.
		vec3 c = texture(col, vec3(UV, 11.0)).rgb, r = texture(rel, vec3(UV, 11.0)).rgb; float g = dot(c, vec3(0.35, 0.5, 0.15));
		a = mix(c, vec3(g) * vec3(1.04, 1.0, 0.92), 0.62) * (0.35 + 3.4 * g) * clamp(1.0 + (r.r - 0.5) * 2.6 + (r.g - 0.5) * 1.2, 0.35, 1.9);
		float m = smoothstep(0.30, 0.75, (1.0 - smoothstep(0.05, 1.5, pied)) * 0.95 + (0.18 - g) * 1.6 + (r.b - 0.5) * 0.5);
		a = mix(a, vec3(0.115, 0.150, 0.040) * (0.55 + 3.0 * g), m * 0.82) * mix(0.62, 1.0, smoothstep(-0.05, 0.35, pied));
	}
	ALBEDO = a * lum;
}
