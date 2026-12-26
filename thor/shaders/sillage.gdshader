shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rubans du vol. 0 : foudre du marteau ; 1 et 2 : vapeur arrachée aux pointes de la cape.
#include "res://shaders/commun.gdshaderinc"
uniform vec3 pts[78]; uniform float force = 0.0; uniform vec3 couleur = vec3(0.4, 0.7, 1.0); uniform sampler2D bruit : repeat_enable; varying float iu; varying float iv; varying float ik; varying float pr;
void vertex() {
	int i = int(UV.x + 0.5); int k = int(UV2.x + 0.5) * 26; vec3 p = pts[k + i]; vec3 a = pts[k + max(i - 1, 0)]; vec3 b = pts[k + min(i + 1, 25)]; vec3 d = a - b; float l = length(d); d = l > 0.001 ? d / l : vec3(0.0, 1.0, 0.0); float u = UV.x / 25.0; ik = UV2.x; iu = u; iv = UV.y;
	if (ik < 0.5) { vec3 X = normalize(cross(d, vec3(0.31, 0.9, 0.2))); vec3 Y = cross(d, X); float g = floor(temps * 26.0); p += (X * (h11(UV.x * 1.7 + g) - 0.5) + Y * (h11(UV.x * 2.3 + g + 9.0) - 0.5)) * 0.42 * smoothstep(0.0, 0.25, u); }
	vec3 c = normalize(cross(d, CAMERA_POSITION_WORLD - p) + 0.0001); float w = ik < 0.5 ? mix(0.10, 0.02, u) : mix(0.03, 0.20, u); pr = distance(CAMERA_POSITION_WORLD, p); w = max(w, pr * 0.0022); pr = smoothstep(1.2, 5.5, pr); VERTEX = (inverse(MODEL_MATRIX) * vec4(p + c * UV.y * w, 1.0)).xyz;
}
void fragment() {
	float r = abs(iv); float q = 1.0 - iu; if (ik < 0.5) { ALBEDO = (vec3(1.0) * smoothstep(0.20, 0.04, r) * 0.8 + couleur * pow(1.0 - r, 2.4) * 0.9) * q * q * q * (0.45 + 0.55 * h11(floor(temps * 24.0))) * force * pr; } 
	else { float n = texture(bruit, vec2(iu * 1.6 - temps * 1.1, iv * 0.12 + ik * 0.3)).r; ALBEDO = vec3(0.50, 0.58, 0.68) * lum * (1.0 - r * r) * q * smoothstep(0.0, 0.08, iu) * (0.25 + n * 0.75) * 0.55 * force * pr; }
	ALPHA = 1.0;
}
