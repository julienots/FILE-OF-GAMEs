shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;
// Vapeur, suie, boules de feu et éclairs : un essaim de cartes face à la caméra. Donnée d'instance : naissance, durée, taille, genre + hasard.
#include "commun.gdshaderinc"
uniform sampler2D fumee : filter_linear_mipmap, repeat_disable; uniform float temps = 0.0; uniform float reste = 1.0; uniform vec3 soleil = vec3(.5, .4, .7);
varying vec2 v_u; varying vec4 v_k; varying vec3 v_l; varying float v_jo;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float g = floor(c.w), h = fract(c.w); float x = (temps - c.x) / max(c.y, .01); bool vif = x >= 0.0 && x < 1.0; float t = (temps - c.x);
	vec3 o = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - exp(-t * .9)) / .9; float ta = c.z * (g < 1.5 ? .30 + 1.25 * sqrt(max(x, 0.0)) : (g < 2.5 ? .25 + 1.05 * pow(max(x, 0.0), .33) : .5 + .9 * x)); float an = h * 6.2832 + t * (h - .5) * .35; if (g > 2.5) an = 0.0; vec2 q = VERTEX.xy; q = vec2(q.x * cos(an) - q.y * sin(an), q.x * sin(an) + q.y * cos(an));
	vec4 vp = VIEW_MATRIX * vec4(o, 1.0); vp.xy += q * (vif ? ta : 0.0); VERTEX = o; POSITION = PROJECTION_MATRIX * vp; v_u = UV; v_k = vec4(clamp(x, 0.0, 1.0), g, h, 0.0);
	vec3 s = (VIEW_MATRIX * vec4(soleil, 0.0)).xyz; s.xy = vec2(s.x * cos(an) + s.y * sin(an), -s.x * sin(an) + s.y * cos(an)); v_l = s; vec3 up = normalize(o); v_jo = length(o) < 160.0 ? smoothstep(-.12, .25, dot(up, soleil)) : 1.0;
}
void fragment() {
	float x = v_k.x, g = v_k.y, h = v_k.z; vec2 p = v_u - .5; float r = length(p) * 2.0;
	if (g > 2.5) { float f = exp(-r * r * 7.0) + .8 * exp(-r * r * 60.0) + .25 * exp(-abs(p.y) * 60.0) * exp(-abs(p.x) * 7.0); f *= smoothstep(1.0, .6, r) * (1.0 - x) * (1.0 - x) * smoothstep(0.0, .06, x); ALBEDO = mix(vec3(1.0, .50, .16), vec3(1.0, .92, .78), f) * f * 1.7; ALPHA = 0.0; }
	else {
		float n = floor(h * 3.999); vec2 u = (v_u * .98 + .01 + vec2(mod(n, 2.0), floor(n * .5))) * .5; vec4 f = texture(fumee, u); float er = smoothstep(x * .7, x * .7 + .6, f.a); float a = f.a * er;
		float dx = v_l.x > 0.0 ? f.r : max(f.a * 1.05 - f.r, 0.0); float dy = v_l.y > 0.0 ? f.g : max(f.a * 1.05 - f.g, 0.0); float dz = v_l.z > 0.0 ? f.b : pow(1.0 - f.b, 2.0) * .8; vec3 w = v_l * v_l; float l = dx * w.x + dy * w.y + dz * w.z; vec3 c;
		if (g < .5) { c = mix(vec3(1.0, .5, .25), vec3(1.0, .98, .95), v_jo) * (l * 1.5 * v_jo + .06) + vec3(1.0, .36, .10) * .12 * (1.0 - x) * (1.0 - l); a *= .46 * smoothstep(0.0, .12, x) * (1.0 - x); }
		else if (g < 1.5) { c = vec3(.21, .17, .15) * (l * 1.6 * v_jo + .05) + vec3(1.0, .30, .06) * pow(max(1.0 - x * 2.2, 0.0), 2.0) * (1.1 - l) * .7; a *= .60 * smoothstep(0.0, .05, x) * (1.0 - x); }
		else { float T = clamp((1.0 - x * 1.25) * (.55 + .6 * f.b), 0.0, 1.0); c = braise(T) * 1.1 * smoothstep(.22, .55, T) + vec3(.20, .17, .15) * (l * v_jo + .10); a *= (1.0 - x * x) * .95; }
		a *= reste; ALBEDO = c * a; ALPHA = a;
	}
}
