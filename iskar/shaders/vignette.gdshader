shader_type canvas_item;
uniform float rouge = 0.0; uniform float fer = 0.0;
void fragment(){
	vec2 p = UV * 2.0 - 1.0; float d = dot(p * vec2(0.82, 0.95), p * vec2(0.82, 0.95));
	float v = smoothstep(0.55, 1.75, d); float r = smoothstep(0.35, 1.5, d) * rouge; float f = smoothstep(0.6, 1.6, d) * fer * (0.8 + 0.2 * sin(TIME * 9.0 + UV.y * 20.0));
	vec3 c = mix(mix(vec3(0.0), vec3(1.0, 0.42, 0.12), clamp(f * 2.0, 0.0, 0.8)), vec3(0.62, 0.03, 0.02), clamp(r * 1.6, 0.0, 1.0)); float a = max(max(v * 0.42, r * 0.8), f * 0.5); float g = fract(sin(dot(floor(FRAGCOORD.xy / 1.5), vec2(12.9898, 78.233)) + fract(TIME * 7.0) * 61.0) * 43758.5) - 0.5; float ga = abs(g) * 0.045; COLOR = vec4(mix(c, vec3(step(0.0, g)), ga * (1.0 - a)), max(a, ga)); // grain de pellicule
}
