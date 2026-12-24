shader_type spatial;
render_mode unshaded, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Passants, policiers, soldats. Les os de chaque image d'animation sont dans une texture : deux os par sommet, deux images mêlées.
// UV2 = (os A + 32 os B + 1024 corps, poids de A). INSTANCE_CUSTOM = (animation, avancée 0..1, vitesse des lointains ou 0, heure d'écriture). COLOR = teinte de l'étoffe.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2D os : filter_nearest, repeat_disable;
uniform sampler2DArray peaux : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 bornes[14];                    // début, nombre d'images, cadence (négative : sans boucle), 1 si l'on avance
uniform int total = 376;
uniform int nos = 30;
uniform float horloge = 0.0;
varying vec2 uv; varying flat float corps; varying vec3 lum; varying vec4 te;
vec4 ligne(int o, int y, int k) { return texelFetch(os, ivec2(o * 3 + k, y), 0); }
void vertex() {
	int c = int(UV2.x + 0.5), a = c & 31, b = (c >> 5) & 31, z = c >> 10; corps = float(z);
	vec4 bo = bornes[int(INSTANCE_CUSTOM.x + 0.5)]; float ph = INSTANCE_CUSTOM.y, recul = 0.0; if (INSTANCE_CUSTOM.z > 0.0) { float t = clamp(mod(horloge - INSTANCE_CUSTOM.w + 1000.0, 1000.0), 0.0, 0.4); ph += t * abs(bo.z) * INSTANCE_CUSTOM.z; ph = bo.z > 0.0 ? fract(ph) : min(ph, 1.0); recul = t * bo.w * INSTANCE_CUSTOM.z; } float f = ph * (bo.y - 1.0); int f0 = int(f), y0 = (z >> 1) * total + int(bo.x) + f0, y1 = y0 + (f0 < int(bo.y) - 1 ? 1 : 0), dx = (z & 1) * nos; f -= float(f0);
	vec4 v = vec4(VERTEX, 1.0); vec4 m[3]; for (int k = 0; k < 3; k++) m[k] = mix(mix(ligne(b + dx, y0, k), ligne(a + dx, y0, k), UV2.y), mix(ligne(b + dx, y1, k), ligne(a + dx, y1, k), UV2.y), f);
	vec3 p = vec3(dot(m[0], v), dot(m[1], v), dot(m[2], v)), n = normalize(vec3(dot(m[0].xyz, NORMAL), dot(m[1].xyz, NORMAL), dot(m[2].xyz, NORMAL)));
	vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz - MODEL_MATRIX[2].xyz * recul; n = normalize(mat3(MODEL_MATRIX) * n);
	uv = UV; te = COLOR; vec3 o = normalize(CAMERA_POSITION_WORLD - w);
	float ao = mix(0.62, 1.0, smoothstep(0.0, 1.3, p.y)); lum = eclaire(vec3(1.0), n, n, w, o, ao, 0.0) + (l_haut * 0.12 + vec3(0.30, 0.27, 0.27) * nuit) * pow(1.0 - max(dot(n, o), 0.0), 2.5) + vec3(0.085, 0.085, 0.10) * nuit;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; NORMAL = n;
}
void fragment() {
	vec3 a; if (uv.x < 0.0) a = te.rgb; else { vec4 c = texture(peaux, vec3(uv, corps)); a = mix(c.rgb, c.rgb * te.rgb + te.rgb * 0.02, c.a) * mix(0.58, 0.74, c.a); }
	ALBEDO = a * lum;
}
