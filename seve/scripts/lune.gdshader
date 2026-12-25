shader_type spatial;
render_mode unshaded, shadows_disabled;
// La lune rouge de Fenrir : cratères, mers sombres, bord qui rougeoie.
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
float cratere(vec3 q, vec3 c, float r, inout float ombre) {
	float d = distance(q, normalize(c)) / r;
	ombre += smoothstep(1.0, 0.7, d) * 0.34 - smoothstep(0.12, 0.0, abs(d - 1.0)) * 0.3;
	return d;
}
void fragment() {
	float t = TIME * 0.22;
	vec3 q = vec3(p.x * cos(t) - p.z * sin(t), p.y, p.x * sin(t) + p.z * cos(t));
	float o = 0.0;
	cratere(q, vec3(0.5, 0.6, 0.6), 0.42, o);
	cratere(q, vec3(-0.6, 0.5, 0.5), 0.27, o);
	cratere(q, vec3(0.1, 0.9, -0.3), 0.33, o);
	cratere(q, vec3(-0.5, 0.4, -0.8), 0.45, o);
	cratere(q, vec3(0.8, 0.2, -0.5), 0.36, o);
	cratere(q, vec3(0.0, 0.3, 0.95), 0.21, o);
	cratere(q, vec3(-0.95, 0.15, -0.05), 0.3, o);
	cratere(q, vec3(0.95, 0.45, 0.2), 0.16, o);
	o += 0.22 * smoothstep(-0.2, 0.5, sin(q.x * 3.1 + 1.0) * sin(q.y * 2.7) * sin(q.z * 3.3 + 0.6));
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = mix(vec3(1.0, 0.34, 0.24), vec3(0.42, 0.02, 0.07), clamp(o + (1.0 - f) * 0.35, 0.0, 1.0));
	ALBEDO = mix(col, vec3(1.0, 0.45, 0.3), pow(1.0 - f, 4.0) * 0.8);
}
