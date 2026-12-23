shader_type spatial;
render_mode cull_disabled;
// Arbres proches : rameaux découpés, écorce photographiée, lumière traversante. COLOR = (écorce, souplesse, occlusion) ; UV2 = écorce en mètres.
uniform sampler2D feuilles : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray matieres : source_color, filter_linear_mipmap, repeat_enable;
uniform float cuisson = 0.0;
uniform float limite = 120.0;
global uniform vec4 teinte_ciel : source_color;
global uniform vec4 souffle;       // x, y, z, force du souffle d'Iskar
varying vec4 cu;
varying vec3 co;
void vertex(){
	cu = INSTANCE_CUSTOM; co = COLOR.rgb; vec3 c0 = MODEL_MATRIX[3].xyz;
	if (cuisson < 0.5) { vec3 o = CAMERA_POSITION_WORLD - c0; if (dot(o, o) > limite * limite) VERTEX = vec3(0.0, -60.0, 0.0);
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = TIME + c0.x * 0.13; float k = COLOR.g; vec3 b = vec3(sin(t * 0.9) * 0.09 + sin(t * 2.7 + w.y) * 0.04, sin(t * 3.3 + w.x * 2.0) * 0.03, cos(t * 0.8) * 0.07) * k * k * 2.0; float d = length(souffle.xyz - w); b += normalize(w - souffle.xyz) * souffle.w * smoothstep(26.0, 4.0, d) * k * 1.4; VERTEX += inverse(mat3(MODEL_MATRIX)) * b; }
}
void fragment(){
	vec3 c; if (co.r > 0.5) { c = texture(matieres, vec3(UV2, 10.0)).rgb * 0.78; ROUGHNESS = 0.95; }
	else { vec4 t = texture(feuilles, UV); vec2 dx = dFdx(UV) * 2048.0, dy = dFdy(UV) * 2048.0; float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy)))); if (t.a * (1.0 + lod * 0.28) < 0.42) discard; c = t.rgb * (cuisson > 0.5 ? vec3(1.0) : cu.rgb * vec3(1.42, 1.50, 1.46)); ROUGHNESS = 0.72; if (cuisson < 0.5) BACKLIGHT = c * vec3(0.30, 0.40, 0.12); }
	c *= mix(0.35, 1.0, co.b); ALBEDO = c; SPECULAR = 0.18; if (cuisson > 0.5) { ALBEDO = vec3(0.0); EMISSION = c; }
	else EMISSION = c * teinte_ciel.rgb * (co.r > 0.5 ? 0.10 : 0.20) * co.b;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
