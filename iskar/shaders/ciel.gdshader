shader_type sky;
uniform sampler2D nuages : filter_linear_mipmap, repeat_enable;
uniform vec3 dir = vec3(0.4, 0.7, 0.3);
uniform float jour = 1.0;
uniform float orage = 0.0;
uniform vec4 zen : source_color = vec4(0.16, 0.32, 0.62, 1.0);
uniform vec4 hor : source_color = vec4(0.62, 0.72, 0.82, 1.0);
float hs(vec3 p){ return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void sky(){
	vec3 d = EYEDIR; float y = max(d.y, 0.0); vec3 c = mix(hor.rgb, zen.rgb, pow(y, 0.5));
	float s = max(dot(d, dir), 0.0); vec3 so = mix(vec3(1.0, 0.42, 0.16), vec3(1.0, 0.93, 0.8), smoothstep(0.0, 0.35, dir.y));
	float haut = smoothstep(-0.12, 0.05, dir.y);
	c += so * (pow(s, 900.0) * 14.0 + pow(s, 40.0) * 0.35 + pow(s, 5.0) * 0.18 * (1.0 - y)) * haut * (1.0 - orage);
	float nu = 1.0 - jour; vec3 q = floor(d * 190.0); float e = step(0.9975, hs(q)) * nu * smoothstep(0.02, 0.3, d.y); c += vec3(0.8, 0.85, 1.0) * e * hs(q + 3.0);
	vec3 L = normalize(vec3(-0.45, 0.5, -0.55)); float l = smoothstep(0.9988, 0.9992, dot(d, L)); c += nu * (vec3(0.9, 0.92, 1.0) * l * 1.6 + vec3(0.3, 0.36, 0.5) * pow(max(dot(d, L), 0.0), 60.0) * 0.4);
	if (d.y > 0.01) { vec2 u = d.xz / (d.y + 0.12); float a = texture(nuages, u * 0.10 + TIME * 0.0007).r * 0.62 + texture(nuages, u * 0.27 - TIME * 0.0011).r * 0.38; float seuil = mix(0.50, 0.30, orage); float m = smoothstep(seuil, seuil + 0.24, a) * smoothstep(0.01, 0.16, d.y); vec3 k = mix(hor.rgb * 0.85, vec3(1.0) * (0.14 + 0.92 * jour), 0.55) * (1.0 - 0.45 * smoothstep(seuil + 0.1, seuil + 0.4, a)); k += so * pow(s, 6.0) * 0.5 * haut; c = mix(c, k * mix(1.0, 0.45, orage), m * 0.85); }
	COLOR = c;
}
