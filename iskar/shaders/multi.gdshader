shader_type spatial;
// Même matière que objet, peinture portée par chaque exemplaire (INSTANCE_CUSTOM).
varying vec3 p;
global uniform float nuit;
// Le métal répond au champ : il frémit, puis se penche vers Iskar.
global uniform vec4 champ;
void vertex(){
	p = INSTANCE_CUSTOM.rgb;
	if (champ.w > 0.01) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 c0 = MODEL_MATRIX[3].xyz; vec3 v = champ.xyz - c0; float d = length(v); float f = champ.w * smoothstep(46.0, 6.0, d) * UV.x; float ha = max(VERTEX.y, 0.0); vec3 o = vec3(sin(TIME * 71.0 + c0.x * 3.0), 0.0, cos(TIME * 63.0 + c0.z * 3.0)) * 0.012 * f * min(ha, 2.0) + v / max(d, 1.0) * f * ha * ha * 0.012; o.y = -length(o.xz) * 0.25; VERTEX += inverse(mat3(MODEL_MATRIX)) * o; }
}
void fragment(){
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * p, UV2.x);
	METALLIC = UV.x; ROUGHNESS = clamp(UV.y, 0.05, 1.0);
	EMISSION = COLOR.rgb * UV2.y * (0.3 + nuit * 3.0);
}
