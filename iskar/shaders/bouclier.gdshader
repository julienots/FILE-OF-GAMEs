shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 1.0; uniform float choc = 0.0; uniform vec3 impact = vec3(0.0, 0.0, -2.0);
varying vec3 op;
void vertex(){ op = VERTEX; }
void fragment(){
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.6); vec3 n = normalize(op); float l = abs(sin(n.y * 13.0 + sin(atan(n.z, n.x) * 4.0 + TIME) * 0.8 - TIME * 2.4)); float li = smoothstep(0.93, 1.0, l) * 0.30;
	float d = distance(n, normalize(impact)); float r = choc * smoothstep(0.12, 0.0, abs(d - (1.0 - choc) * 0.9)) * 2.0;
	float a = (pow(f, 1.6) * 0.30 + li * (0.10 + f) * 0.45 + r * 0.45) * k; ALBEDO = mix(vec3(0.80, 0.72, 0.66), vec3(1.0, 0.72, 0.45), clamp(r + f * 0.4, 0.0, 1.0)) * a; ALPHA = clamp(a, 0.0, 1.0);
}
