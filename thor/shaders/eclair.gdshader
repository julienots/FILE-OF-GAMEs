shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ruban : UV.x = avancée 0..1, UV.y = côté, UV2.x = numéro de branche, UV2.y = départ de la branche
uniform vec3 a; uniform vec3 b = vec3(0.0, 1.0, 0.0); uniform float large = 0.25; uniform float ampl = 1.0; uniform float graine = 0.0; uniform vec3 couleur = vec3(0.4, 0.7, 1.0); uniform float vie = 1.0; uniform float vitesse = 22.0; uniform float branches = 1.0; uniform float t = 0.0; uniform vec3 ame = vec3(1.0);
varying float iv; varying float br;
float h(float x) { return fract(sin(x * 127.1) * 43758.5453) * 2.0 - 1.0; }
float ln(float x, float s) { float i = floor(x); return mix(h(i + s), h(i + 1.0 + s), x - i); }
vec3 pt(float u, float s, float L, vec3 X, vec3 Y) { float e = min(u, 1.0 - u); e = smoothstep(0.0, 0.16, e); float k = L * 0.09 * ampl; return a + (b - a) * u + (X * (ln(u * 5.0, s) + ln(u * 13.0, s + 9.0) * 0.45 + ln(u * 37.0, s + 21.0) * 0.18) + Y * (ln(u * 5.0, s + 40.0) + ln(u * 13.0, s + 55.0) * 0.45 + ln(u * 37.0, s + 71.0) * 0.18)) * k * e; }
void vertex() {
	vec3 D = b - a; float L = max(length(D), 0.01); vec3 d = D / L; vec3 X = normalize(cross(d, abs(d.y) > 0.9 ? vec3(1, 0, 0) : vec3(0, 1, 0))); vec3 Y = cross(d, X); float s = floor(t * vitesse) * 3.17 + graine; float n = UV2.x; float u = UV.x; vec3 p; vec3 q; float w = large; br = 1.0;
	if (n < 0.5) { p = pt(u, s, L, X, Y); q = pt(min(u + 0.02, 1.0), s, L, X, Y); if (u > 0.97) q = p + d; w *= mix(0.12, 1.0, smoothstep(0.0, 0.07, u)) * mix(0.35, 1.0, smoothstep(1.0, 0.95, u)); } 
	else { float u0 = 0.12 + 0.7 * fract(sin((n + s) * 91.7) * 4375.5); vec3 o = pt(u0, s, L, X, Y); vec3 v = normalize(d * (0.5 + 0.4 * h(n + s)) + X * h(n * 3.0 + s) + Y * h(n * 7.0 + s)) * L * (0.12 + 0.16 * abs(h(n * 5.0 + s))); float k = L * 0.022 * ampl; p = o + v * u + (X * ln(u * 7.0, s + n * 11.0) + Y * ln(u * 7.0, s + n * 17.0)) * k * smoothstep(0.0, 0.2, u); q = p + v * 0.1; w *= 0.45 * (1.0 - u); br = (0.65 - u * 0.5) * step(n, branches + 0.5); }
	vec3 c = normalize(cross(q - p, CAMERA_POSITION_WORLD - p)); float di = distance(CAMERA_POSITION_WORLD, p); w = max(w, di * 0.0030) * (0.55 + 0.45 * vie); VERTEX = (inverse(MODEL_MATRIX) * vec4(p + c * UV.y * w * step(0.01, br), 1.0)).xyz; iv = UV.y;
}
void fragment() { float r = abs(iv); float n = smoothstep(0.16, 0.05, r); float g = pow(1.0 - r, 2.6); ALBEDO = (ame * n * 2.6 + couleur * g * 1.5) * vie * br; ALPHA = 1.0; }
