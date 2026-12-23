shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
// Feuilles mortes et papiers poussés par des rafales, ancrés au monde, repliés autour de la caméra.
uniform vec3 centre;
uniform float ville = 1.0;
uniform float vent = 1.0;
varying vec3 te;
varying float pa;
void vertex(){
	vec4 r = INSTANCE_CUSTOM; float ra = pow(0.5 + 0.5 * sin(TIME * 0.33 + r.z * 1.6), 3.0) * vent; float tt = TIME * (0.5 + 0.5 * r.x) - 1.2 * cos(TIME * 0.33 + r.z * 1.6); vec2 b = MODEL_MATRIX[3].xz + vec2(1.0, 0.35) * tt * 2.1 + vec2(sin(TIME * 0.9 + r.x * 30.0), cos(TIME * 0.8 + r.y * 30.0)) * 0.9 * ra; vec2 x = b + floor((centre.xz - b) / 26.0 + 0.5) * 26.0; float d = distance(x, centre.xz);
	float a = TIME * (1.5 + 5.0 * r.x) * (0.25 + ra) + r.z * 6.28; float c = cos(a), s = sin(a); float e = a * 0.7 + r.y * 6.28; float ce = cos(e), se = sin(e); vec3 v = VERTEX; pa = step(r.w, 0.14 * ville); v *= mix(0.6 + 0.5 * r.x, 1.7, pa); v.y += 0.02 * sin(UV.x * 3.14); v = vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); v = vec3(v.x * ce + v.z * se, v.y, -v.x * se + v.z * ce);
	v *= smoothstep(13.0, 10.0, d) * smoothstep(0.8, 2.0, distance(vec3(x.x, centre.y, x.y), CAMERA_POSITION_WORLD)); vec3 w = vec3(x.x, centre.y + 0.06 + ra * (0.15 + 2.3 * r.y * r.y) * (0.6 + 0.4 * sin(TIME * 1.9 + r.z * 9.0)), x.y) + v;
	te = mix(mix(vec3(0.30, 0.13, 0.03), vec3(0.34, 0.24, 0.05), r.x), mix(vec3(0.13, 0.17, 0.05), vec3(0.20, 0.09, 0.03), r.y), step(0.6, r.z)); te = mix(te, vec3(0.40, 0.385, 0.35), pa); VERTEX = w; NORMAL = vec3(0.0, 1.0, 0.0); MODELVIEW_MATRIX = VIEW_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}
void fragment(){ vec2 u = UV * 2.0 - 1.0; float f = pa > 0.5 ? 1.0 : 1.0 - abs(u.x) * 1.7 - u.y * u.y; if (f < 0.0) discard; ALBEDO = te * (pa > 0.5 ? (step(0.35, fract(UV.y * 7.0)) * 0.15 + 0.85) : (0.75 + 0.4 * smoothstep(0.0, 0.12, abs(u.x)))); ROUGHNESS = 0.95; BACKLIGHT = te * 0.35 * (1.0 - pa); }
