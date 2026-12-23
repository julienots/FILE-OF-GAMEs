shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Sol éclaté sous l'impact : failles rayonnantes, dalles soulevées, joints en fusion qui refroidissent.
uniform float t = 0.0;
uniform float graine = 0.0;
uniform float chaud = 1.0;
float h(vec2 p){ return fract(sin(dot(p + graine, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment(){
	vec2 p = UV * 2.0 - 1.0; float d = length(p); float on = smoothstep(0.0, 0.05, t); p += (vec2(n(p * 7.0), n(p * 7.0 + 9.0)) - 0.5) * 0.16; float r = length(p) + 1e-4; float a = atan(p.y, p.x);
	// Failles : quelques rayons brisés et des arcs entre eux
	float nb = 11.0; float s = a / 6.2832 * nb; float ci = floor(s); float x = fract(s) - 0.5 + (h(vec2(ci, 1.0)) - 0.5) * 0.5; float lon = 0.45 + 0.5 * h(vec2(ci, 2.0)); float ray = abs(x) * r * 6.2832 / nb; float fa = smoothstep(0.022, 0.004, ray + 0.02 * smoothstep(lon * 0.4, lon, r)) * step(r, lon);
	float ar = 1.0; for (int k = 1; k < 4; k++) { float q = float(k) * 0.17 + 0.07 * h(vec2(ci, float(k) + 4.0)); ar = min(ar, abs(r - q) + step(0.62, h(vec2(ci, float(k) + 11.0)))); } fa = max(fa, smoothstep(0.014, 0.003, ar) * step(r, lon * 0.9));
	float cr = smoothstep(0.20, 0.0, r + 0.08 * n(p * 14.0)); float ta = smoothstep(1.0, 0.25, d + 0.35 * n(p * 5.0)) * 0.55;
	float vie = 1.0 - smoothstep(0.75, 1.0, t); float fe = exp(-t * 7.0) * chaud; float dedans = clamp(max(fa, cr * 0.9), 0.0, 1.0);
	ALBEDO = mix(vec3(0.045, 0.042, 0.040), vec3(0.012), dedans); EMISSION = vec3(1.0, 0.30, 0.06) * dedans * fe * (1.6 - r) * 3.0; ROUGHNESS = 0.95; ALPHA = clamp(max(dedans, ta), 0.0, 1.0) * vie * on * smoothstep(1.0, 0.9, d);
}
