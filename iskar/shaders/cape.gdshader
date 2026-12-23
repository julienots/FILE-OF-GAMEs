shader_type spatial;
render_mode cull_disabled;
// Laine sombre tissée de fils d'acier ; ourlet usé, déchiré, garni de lamelles.
uniform vec4 dehors : source_color = vec4(0.05, 0.052, 0.06, 1.0);
uniform vec4 dedans : source_color = vec4(0.22, 0.045, 0.03, 1.0);
uniform vec4 ourlet : source_color = vec4(0.45, 0.26, 0.14, 1.0);
uniform float dechire = 1.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment(){
	vec2 u = UV; float bas = 0.955 - 0.10 * dechire * n(vec2(u.x * 9.0, 2.0)) - 0.05 * dechire * n(vec2(u.x * 34.0, 7.0)); if (u.y > bas) discard;
	float bd = min(min(u.x, 1.0 - u.x) * 0.8, bas - u.y); vec2 w = u * vec2(150.0, 190.0); float d = clamp(1.0 - length(fwidth(w)) * 0.7, 0.0, 1.0);
	float fil = 0.5 + 0.5 * sin(w.x * 6.283) * sin(w.y * 6.283); float ac = step(0.86, h(vec2(floor(w.x * 0.5), 3.0))) ; float pli = n(u * vec2(5.0, 2.0)); float us = n(u * vec2(22.0, 30.0));
	vec3 c = (FRONT_FACING ? dehors.rgb : dedans.rgb) * (0.65 + 0.35 * mix(0.5, fil, d) + 0.35 * us); float m = 0.0; float r = 0.88 - 0.12 * us;
	if (FRONT_FACING) { c = mix(c, vec3(0.32, 0.33, 0.36), ac * 0.35 * d); m = ac * 0.6 * d; r -= ac * 0.3 * d; }
	float g = smoothstep(0.034, 0.030, bd) * smoothstep(0.016, 0.019, bd); c = mix(c, ourlet.rgb * (0.7 + 0.5 * us), g); m = mix(m, 0.9, g); r = mix(r, 0.35 + 0.3 * us, g);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.16, u.y)); ALBEDO = c; METALLIC = m; ROUGHNESS = r; SPECULAR = 0.35; if (!FRONT_FACING) NORMAL = -NORMAL; BACKLIGHT = dedans.rgb * 0.18;
}
