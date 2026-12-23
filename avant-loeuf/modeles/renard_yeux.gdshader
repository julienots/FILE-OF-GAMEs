shader_type spatial;
// Oeil de renard : iris ambre, pupille en fente verticale, limbe sombre, reflet humide, tapis clair (luisance) la nuit.
uniform float luisance : hint_range(0, 1) = 0.0;
uniform float pupille : hint_range(0, 1) = 0.35;
uniform float mort : hint_range(0, 1) = 0.0;
uniform vec3 ciel : source_color = vec3(0.75, 0.82, 0.9);
uniform float eclat = 0.35;
uniform float clos : hint_range(0, 1) = 0.0;
uniform vec3 paupiere : source_color = vec3(0.60, 0.36, 0.19);
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float br(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p) / 0.93, g = atan(p.y, p.x);
	float ou = max(pupille, luisance * 0.75);
	vec2 q = p / 0.86; q.x /= mix(0.13, 0.52, ou); q.y /= mix(0.62, 0.66, ou);
	float pu = 1.0 - smoothstep(0.88, 1.08, pow(pow(abs(q.x), 1.6) + pow(abs(q.y), 1.6), 1.0 / 1.6));
	float fi = br(vec2(g * 14.0, r * 3.0)) * 0.6 + br(vec2(g * 34.0, r * 5.0)) * 0.4;
	vec3 iris = mix(vec3(0.62, 0.36, 0.07), vec3(0.34, 0.15, 0.025), smoothstep(0.35, 0.95, r));
	iris *= 0.65 + 0.75 * fi;
	vec3 c = mix(iris, vec3(0.004), pu);
	c = mix(c, vec3(0.012, 0.008, 0.006), smoothstep(0.88, 1.03, r));
	c = mix(c, vec3(dot(c, vec3(0.33))) * 0.5 + 0.03, mort * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(0.24, 0.45, mort); SPECULAR = 0.6;
	vec3 R = reflect(-VIEW, NORMAL);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float rf = smoothstep(0.1, 1.0, dot(R, up)) * 0.12 + 1.6 * smoothstep(0.935, 0.965, dot(R, normalize(vec3(-0.30, 0.62, 0.72))));
	float face = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 tapis = mix(vec3(0.55, 0.95, 0.35), vec3(1.0, 0.92, 0.62), 0.35 + 0.4 * r);
	EMISSION = ciel * rf * eclat * (1.0 - mort * 0.6) + tapis * luisance * face * (pu * 1.9 + (1.0 - smoothstep(0.4, 0.95, r)) * 0.22);
	// paupière peinte sur le globe : descend du haut, bord noir
	float b = mix(-1.1, 0.42, clos) + 0.10 * p.x * p.x - p.y;
	float pa = smoothstep(-0.02, 0.02, b) * step(0.02, clos);
	float li = (1.0 - smoothstep(0.05, 0.16, b)) * pa;
	ALBEDO = mix(ALBEDO, mix(paupiere * (0.75 + 0.4 * br(p * vec2(40.0, 9.0))), vec3(0.015), li), pa);
	EMISSION *= 1.0 - pa; ROUGHNESS = mix(ROUGHNESS, 0.85, pa); SPECULAR = mix(SPECULAR, 0.2, pa);
}
