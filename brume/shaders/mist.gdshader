shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/common.gdshaderinc"
// Camera-facing banks of brume lying on the sea.
global uniform float ocean_time;
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.5;
varying vec4 inst;
varying vec3 wp;
void vertex() {
	inst = INSTANCE_CUSTOM;
	vec3 c = MODEL_MATRIX[3].xyz;
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 to = CAMERA_POSITION_WORLD - c;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x) + 1e-4);
	wp = c + right * VERTEX.x * sc.x + vec3(0.0, VERTEX.y * sc.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}
void fragment() {
	vec2 e = UV * 2.0 - 1.0;
	float n = texture(cloud_tex, vec2(UV.x * 0.55, UV.y * 0.22) + inst.xy + vec2(ocean_time * (4.0 / 600.0), 0.0)).b;
	float shape = (1.0 - smoothstep(0.35, 1.0, abs(e.x))) * smoothstep(0.0, 0.75, UV.y - (n - 0.5) * 0.5) * (1.0 - smoothstep(0.8, 1.0, UV.y));
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD);
	float sd = max(dot(V, normalize(sun_dir)), 0.0);
	ALBEDO = fog_color_g.rgb * 1.08 + sun_color.rgb * pow(sd, 5.0) * 0.16 * gloom;
	ALPHA = shape * smoothstep(0.3, 0.75, n) * amount * inst.z * 0.62;
}
