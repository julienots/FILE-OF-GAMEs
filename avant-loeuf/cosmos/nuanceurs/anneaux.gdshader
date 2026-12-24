shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
// Les anneaux : couleur et transparence lues le long du rayon, ombre de la planète, plus sombres à contre-jour.
#include "commun.gdshaderinc"
#include "aspire.gdshaderinc"
uniform sampler2D anneaux : filter_linear_mipmap_anisotropic, repeat_disable; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform vec3 astre = vec3(0.0); uniform vec3 lumiere = vec3(3.0); uniform vec4 anneau = vec4(0, 1, 0, 1); uniform float planete = 1.0;
varying vec3 v_o; varying vec3 v_w; varying vec2 v_u;
void vertex() { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float k; vec3 p = aspire(w, k); v_o = w; v_w = p; v_u = VERTEX.xz; VERTEX = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0); }
void fragment() {
	float r = length(v_u); vec4 t = texture(anneaux, vec2((r - 1.11) / 1.24, .5)); vec3 s = normalize(astre - v_o), v = normalize(CAMERA_POSITION_WORLD - v_w); vec3 q = centre - v_o; float l = dot(q, s); float om = l > 0.0 ? smoothstep(planete * .985, planete * 1.02, length(q - s * l)) : 1.0;
	float cs = dot(s, anneau.xyz), cv = dot(v, anneau.xyz); float meme = step(0.0, cs * cv); float ph = pow(max(dot(-v, s), 0.0), 6.0); float e = mix(.30 * (1.0 - t.a * .7) + ph * .9 * (1.0 - t.a), .95, meme); float g = .88 + .24 * texture(bruit, vec2(atan(v_u.y, v_u.x) * 1.5, r * 9.0)).r;
	float a = 1.0 - pow(max(1.0 - t.a, 0.0), 1.0 / max(abs(cv), .22)); ALBEDO = lin(t.rgb) * lumiere * (.55 + .45 * abs(cs)) * e * om * g * .75 + vec3(.004); ALPHA = clamp(a * (.93), 0.0, 1.0);
}
