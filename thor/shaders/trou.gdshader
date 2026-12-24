shader_type spatial;
render_mode fog_disabled, unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
// Trou noir ou faille, sur panneau face caméra. genre 0 trou, 1 déchirure
uniform float t = 0.0; uniform float genre = 0.0; uniform vec3 couleur = vec3(1.0, 0.25, 0.45); uniform float force = 1.0; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; vec3 c = vec3(0.0); float a = 0.0;
	if (genre < 0.5) { float r = length(p); float an = atan(p.y, p.x); float s = texture(bruit, vec2(an / 6.2832 * 2.0 + t * 0.25 + 0.5 / (r + 0.1), r * 0.8)).r; float s2 = texture(bruit, vec2(an / 6.2832 * 5.0 - t * 0.4, r * 1.6)).b; a = smoothstep(0.31, 0.29, r); float an2 = smoothstep(0.018, 0.0, abs(r - 0.315)); float di = exp(-(r - 0.31) * 8.5) * step(0.30, r); vec2 q = vec2(p.x, p.y * 4.2 + p.x * 0.7); float l = length(q); float dq = smoothstep(0.98, 0.4, l) * smoothstep(0.28, 0.42, l) * (0.4 + s); c = couleur * (di * (0.08 + s * s * 1.1) + dq * dq * 1.1) + vec3(1.0, 0.85, 0.75) * (an2 * 2.0 + smoothstep(0.88, 1.0, s2) * di * 1.2); c *= smoothstep(1.0, 0.6, r); if (r < 0.30 && abs(q.y) > 0.25) c = vec3(0.0); a = max(a, di * 0.75 * smoothstep(1.0, 0.7, r)); } 
	else { float n = texture(bruit, vec2(p.y * 0.35, t * 0.05)).r - 0.5; float w = (0.34 + 0.08 * sin(t * 2.0)) * (1.0 - p.y * p.y) * force; float d = abs(p.x + n * 0.35) - w * (0.7 + 0.6 * texture(bruit, vec2(p.y * 0.9, t * 0.1 + step(0.0, p.x) * 0.5)).g); a = smoothstep(0.02, -0.02, d); vec3 et = pow(texture(bruit, p * 1.3 + t * 0.02).ggg, vec3(10.0)) * 60.0; c = (mix(vec3(0.02, 0.0, 0.05), couleur * 0.5, texture(bruit, p * 0.4 - t * 0.03).r * 0.8) + et) * a + couleur * exp(-abs(d) * 16.0) * 1.8 * step(abs(p.y), 0.985) * (1.0 - pow(abs(p.y), 6.0)); }
	ALBEDO = c * min(force, 1.6); ALPHA = clamp(a, 0.0, 1.0) * min(force, 1.0);
}
