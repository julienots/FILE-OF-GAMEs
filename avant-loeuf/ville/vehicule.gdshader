shader_type spatial;
render_mode unshaded, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Véhicules : peinture vernie, chromes, vitres, phares. CUSTOM0 = pièce, pivot (y, z, x). INSTANCE_CUSTOM = tours de roue, angle (tourelle, braquage), écrasement, feux.
#include "res://ville/lumiere_ville.gdshaderinc"
uniform sampler2DArray veh_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray veh_mat : filter_linear_mipmap, repeat_disable;      // R peinture, V brillance, B lampes (haut : phares, milieu : feux)
uniform sampler2D ciel_img : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float couche = 0.0;
varying vec2 uv; varying vec3 wp; varying vec3 wn; varying vec3 te; varying flat vec2 st; varying float om;
void vertex() {
	vec3 v = VERTEX, n = NORMAL; int k = int(CUSTOM0.x + 0.5); float a = 0.0, l = INSTANCE_CUSTOM.z; vec3 pv = vec3(CUSTOM0.w, CUSTOM0.y, CUSTOM0.z); uv = UV; om = smoothstep(-0.1, 0.55, v.y);
	if (k == 1 || k == 5) { a = (k == 1 ? -INSTANCE_CUSTOM.x : TIME * 5.3 * (1.0 - l)) * 6.2832; float c = cos(a), s = sin(a); v -= pv; v.yz = vec2(c * v.y - s * v.z, s * v.y + c * v.z); n.yz = vec2(c * n.y - s * n.z, s * n.y + c * n.z);
		if (k == 1 && pv.z < 0.0) { float b = INSTANCE_CUSTOM.y; c = cos(b); s = sin(b); v.xz = vec2(c * v.x + s * v.z, c * v.z - s * v.x); n.xz = vec2(c * n.x + s * n.z, c * n.z - s * n.x); } v += pv; }
	else if (k == 2) uv.x += fract(INSTANCE_CUSTOM.x) * 0.0245;
	else if (k == 3 || k == 4) { a = k == 3 ? INSTANCE_CUSTOM.y : TIME * 17.0 * (1.0 - l); float c = cos(a), s = sin(a); v -= pv; v.xz = vec2(c * v.x + s * v.z, c * v.z - s * v.x); n.xz = vec2(c * n.x + s * n.z, c * n.z - s * n.x); v += pv; }
	else if (k == 6) { a = TIME * 47.0; float c = cos(a), s = sin(a); v -= pv; v.xy = vec2(c * v.x - s * v.y, s * v.x + c * v.y); v += pv; }
	if (l > 0.0) { vec3 q = sin(VERTEX * vec3(5.1, 7.3, 4.3) + VERTEX.zxy * 3.1); v.y *= 1.0 - 0.62 * l * (0.75 + 0.25 * q.x); v += q * 0.10 * l; v.x *= 1.0 + 0.16 * l; n = normalize(n + q * 0.5 * l); }
	wp = (MODEL_MATRIX * vec4(v, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * n); te = COLOR.rgb; st = vec2(l, INSTANCE_CUSTOM.w); VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; NORMAL = n;
}
void fragment() {
	vec3 c = texture(veh_col, vec3(uv, couche)).rgb, m = texture(veh_mat, vec3(uv, couche)).rgb, N = normalize(wn), o = normalize(CAMERA_POSITION_WORLD - wp), r = reflect(-o, N); if (!FRONT_FACING) N = -N;
	vec3 a = c * mix(vec3(1.0), te, m.r) * 0.85; float br = max(m.g * 1.25 - 0.2, 0.0), chrome = m.g * (1.0 - m.r) * smoothstep(0.75, 0.9, m.g) * smoothstep(0.25, 0.5, c.r), fr = mix(0.05, 0.75, pow(1.0 - max(dot(N, o), 0.0), 4.0));
	vec4 b = texture(bruit, uv * 1.3 + te.rg); a = mix(a, vec3(0.22, 0.19, 0.15), 0.28 * (1.0 - om) + 0.10 * b.g);
	a *= mix(1.0, 0.58, smoothstep(0.30, 0.75, dot(a, vec3(0.33))));       // une tôle claire reste sous le blanc : le soleil fait le reste
	if (st.x > 0.0) { a = mix(a, vec3(0.03, 0.027, 0.025), st.x * smoothstep(0.35, 0.65, b.r * 0.6 + b.g * 0.5)); br *= 1.0 - 0.7 * st.x; }
	vec3 l = eclaire(a * (1.0 - 0.7 * chrome), N, normalize(wn), wp, o, mix(0.55, 1.0, om) * (0.75 + 0.25 * N.y), br * 0.8);
	vec2 u = vec2(atan(r.x, -r.z) / 6.2832 + 0.5, acos(clamp(r.y, -1.0, 1.0)) / 3.1416); vec3 ci = mix(l_cote, l_haut, smoothstep(0.0, 0.7, r.y)) * (0.45 + 1.0 * dot(textureLod(ciel_img, u, 2.5).rgb, vec3(0.33))); ci = mix(l_cote * vec3(0.30, 0.28, 0.25), ci, smoothstep(-0.04, 0.10, r.y));
	ci += reverbere(wp, N) * 0.25; l += ci * mix(fr * br, 0.55, chrome) * (br > 0.0 ? 1.0 : 0.0);
	float ph = m.b * step(0.4, m.b) * st.y * (1.0 - st.x); ALBEDO = l + (c.g > 0.35 ? vec3(1.0, 0.86, 0.55) * 1.8 : c * 1.6) * ph;
}
