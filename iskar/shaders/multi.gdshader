shader_type spatial;
// Même matière que objet, peinture portée par chaque exemplaire (INSTANCE_CUSTOM).
varying vec3 p;
varying vec3 op;
varying vec3 on;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
global uniform float nuit;
// Le métal répond au champ : il frémit, puis se penche vers Iskar.
global uniform vec4 champ;
void vertex(){
	p = INSTANCE_CUSTOM.rgb; op = VERTEX + fract(MODEL_MATRIX[3].xyz * 0.37) * 9.0; on = NORMAL;
	if (champ.w > 0.01) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 c0 = MODEL_MATRIX[3].xyz; vec3 v = champ.xyz - c0; float d = length(v); float f = champ.w * smoothstep(46.0, 6.0, d) * UV.x; float ha = max(VERTEX.y, 0.0); vec3 o = vec3(sin(TIME * 71.0 + c0.x * 3.0), 0.0, cos(TIME * 63.0 + c0.z * 3.0)) * 0.012 * f * min(ha, 2.0) + v / max(d, 1.0) * f * ha * ha * 0.012; o.y = -length(o.xz) * 0.25; VERTEX += inverse(mat3(MODEL_MATRIX)) * o; }
}
void fragment(){
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * p, UV2.x);
	vec3 an = abs(on); vec2 q = an.y > 0.7 ? op.xz : (an.x > an.z ? op.zy : op.xy); float ta = texture(bruit, q * 0.13).r, fi = texture(bruit, q * vec2(0.9, 0.45)).r, us = smoothstep(0.60, 0.74, ta * 0.55 + fi * 0.5); // usure
	ALBEDO *= (0.76 + 0.34 * ta) * (0.86 + 0.28 * fi); ALBEDO = mix(ALBEDO, vec3(0.16, 0.085, 0.05), us * 0.55 * UV.x * step(UV.x, 0.99)); 
	METALLIC = UV.x * (1.0 - us * 0.5); ROUGHNESS = clamp(UV.y + (ta - 0.5) * 0.25 + us * 0.2 * UV.x, 0.05, 1.0);
	EMISSION = COLOR.rgb * UV2.y * (0.3 + nuit * 3.0);
}
