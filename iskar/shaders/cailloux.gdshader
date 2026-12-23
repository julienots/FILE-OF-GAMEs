shader_type spatial;
// Gravats soulevés autour d'Iskar : collés au sol au repos (invisibles), ils montent avec l'effort. Position repliée autour de lui, donc ancrée au monde.
uniform float k = 0.0;
uniform vec3 centre;
uniform float cote = 15.0;
varying vec3 te;
void vertex(){
	vec2 b = MODEL_MATRIX[3].xz; vec2 x = b + floor((centre.xz - b) / cote + 0.5) * cote; vec4 r = INSTANCE_CUSTOM; float d = distance(x, centre.xz); float p = clamp(k * 1.7 - r.x * 0.7, 0.0, 1.0) * smoothstep(cote * 0.5, cote * 0.34, d); p = p * p * (3.0 - 2.0 * p);
	float a = TIME * (0.6 + r.y * 1.8) + r.z * 6.28; vec3 ax = normalize(vec3(r.x - 0.5, r.y - 0.5, r.z - 0.5) + 0.01); mat3 K = mat3(vec3(0.0, ax.z, -ax.y), vec3(-ax.z, 0.0, ax.x), vec3(ax.y, -ax.x, 0.0)); mat3 M = mat3(1.0) + sin(a) * K + (1.0 - cos(a)) * K * K;
	vec3 v = M * mat3(MODEL_MATRIX) * VERTEX * step(0.02, p) * min(1.0, p * 4.0); vec3 w = vec3(x.x, centre.y + p * (0.25 + 2.3 * r.y * r.y + 0.10 * sin(TIME * 1.7 + r.z * 9.0)), x.y) + v; NORMAL = M * mat3(MODEL_MATRIX) * NORMAL; te = mix(vec3(0.12, 0.115, 0.11), vec3(0.24, 0.21, 0.18), r.x); MODELVIEW_MATRIX = VIEW_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX); VERTEX = w;
}
void fragment(){ ALBEDO = te; ROUGHNESS = 0.9; }
