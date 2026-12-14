shader_type spatial;
render_mode diffuse_burley, cull_disabled;
global uniform float ocean_time;
global uniform float storm_amount;
uniform float sway = 0.25;
void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = ocean_time;
	float h = max(VERTEX.y, 0.0);
	float w = sin(t * 1.3 + wpos.x * 0.15 + wpos.z * 0.11) * 0.6 + sin(t * 2.7 + wpos.x * 0.4) * 0.25;
	float amt = sway * (0.35 + storm_amount * 1.6) * h * h * 0.012;
	VERTEX.x += w * amt;
	VERTEX.z += w * amt * 0.5;
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.35;
}
