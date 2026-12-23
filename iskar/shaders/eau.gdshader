shader_type spatial;
render_mode cull_disabled;
uniform highp sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform vec4 teinte_ciel : source_color;
global uniform float nuit;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float a = smoothstep(500.0, 60.0, length(w - CAMERA_POSITION_WORLD)); VERTEX.y += a * 0.35 * (sin(w.x * 0.11 + TIME * 1.1) + sin(w.z * 0.14 - TIME * 0.9 + w.x * 0.05)); }
void fragment(){
	vec2 u = w.xz; float t = TIME;
	float a = texture(bruit, u * 0.021 + vec2(t * 0.010, t * 0.006)).r, b = texture(bruit, u * 0.047 - vec2(t * 0.013, -t * 0.009)).r;
	float a2 = texture(bruit, u * 0.021 + vec2(t * 0.010 + 0.012, t * 0.006)).r, b2 = texture(bruit, u * 0.047 - vec2(t * 0.013, -t * 0.009 - 0.012)).r;
	float d = length(w - CAMERA_POSITION_WORLD); float k = 2.2 * exp(-d * 0.004);
	vec3 n = normalize(vec3((a - a2) * k * 3.0, 1.0, (b - b2) * k * 3.0));
	vec3 V = normalize(CAMERA_POSITION_WORLD - w); float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 4.0);
	float h = texture(relief, (u + 1026.0) / 2052.0).r * 40.0 - 28.0;
	h = abs(u.x) > 1020.0 || abs(u.y) > 1020.0 ? -26.0 : h;
	float s = smoothstep(-7.0, 0.0, h); vec3 c = mix(vec3(0.006, 0.030, 0.048), vec3(0.05, 0.17, 0.18), s);
	float ec = smoothstep(-1.6 - 0.8 * sin(t * 0.8 + a * 9.0), 0.1, h) * smoothstep(0.42, 0.62, b + a * 0.3);
	ALBEDO = mix(c, vec3(0.8), ec) * mix(1.0, 0.6, nuit); EMISSION = teinte_ciel.rgb * f * (1.0 - ec) * 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = mix(0.10, 0.7, ec); SPECULAR = 0.6; METALLIC = 0.0;
}
