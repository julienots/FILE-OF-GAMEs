shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Arbres lointains : un seul rectangle tourné vers la caméra, même éclairage que le vrai. INSTANCE_CUSTOM = (teinte rgb, espèce / 8).
uniform sampler2D planche : source_color, filter_linear_mipmap, repeat_disable;
uniform float limite = 120.0;
varying vec3 cu;
varying vec2 lo;
varying float om;   // ombre propre du feuillage, absente du rectangle
void vertex(){
	float e = floor(INSTANCE_CUSTOM.a * 8.0 + 0.5); cu = INSTANCE_CUSTOM.rgb; vec3 c0 = MODEL_MATRIX[3].xyz; vec3 o = CAMERA_POSITION_WORLD - c0; float s = length(MODEL_MATRIX[1].xyz), sx = length(MODEL_MATRIX[0].xyz); om = (e < 2.5 ? 0.46 : 0.70) * mix(0.70, 1.0, VERTEX.y);
	vec2 t = e < 2.5 ? vec2(7.0, 16.0) : vec2(12.0, 12.0); vec4 r = e < 2.5 ? vec4(e * 0.21875, 0.0, 0.21875, 1.0) : vec4(0.65625, (e - 3.0) * 0.5, 0.25, 0.5);
	vec3 f = normalize(vec3(o.x, 0.0, o.z)), d = vec3(f.z, 0.0, -f.x); float mi = step(0.5, fract(c0.x * 0.37)) * 2.0 - 1.0; lo = vec2(VERTEX.x * 2.0, VERTEX.y);
	vec3 w = c0 + d * VERTEX.x * t.x * sx + vec3(0.0, VERTEX.y * t.y * s, 0.0); UV = r.xy + vec2(0.5 + VERTEX.x * mi, 1.0 - VERTEX.y) * r.zw;
	NORMAL = normalize(d * lo.x * 0.9 + f * 0.75 + vec3(0.0, 0.25 + VERTEX.y * 0.6, 0.0));
	if (dot(o, o) < limite * limite) w = vec3(c0.x, -90.0, c0.z);
	MODELVIEW_MATRIX = VIEW_MATRIX; VERTEX = w; MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}
void fragment(){ vec4 t = texture(planche, UV); if (t.a < 0.38) discard; ALBEDO = t.rgb * cu * vec3(1.55, 1.62, 1.58) * om; ROUGHNESS = 0.9; SPECULAR = 0.1; if (!FRONT_FACING) NORMAL = -NORMAL; }
