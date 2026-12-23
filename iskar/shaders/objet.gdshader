shader_type spatial;
// Véhicules et machines : couleur et occlusion par sommet, UV = (métal, rugosité), UV2 = (part peinte, lueur).
uniform vec4 peinture : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float lueur = 1.6;
uniform float emprise = 0.0;
uniform vec4 teinte_lueur : source_color = vec4(1.0, 0.0, 0.0, 0.0);
global uniform float nuit;
varying vec3 op;
// Le métal répond au champ : il frémit, puis se penche vers Iskar.
global uniform vec4 champ;
void vertex(){
	op = VERTEX;
	if (champ.w > 0.01) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 c0 = MODEL_MATRIX[3].xyz; vec3 v = champ.xyz - c0; float d = length(v); float f = champ.w * smoothstep(46.0, 6.0, d) * UV.x; float ha = max(VERTEX.y, 0.0); vec3 o = vec3(sin(TIME * 71.0 + c0.x * 3.0), 0.0, cos(TIME * 63.0 + c0.z * 3.0)) * 0.012 * f * min(ha, 2.0) + v / max(d, 1.0) * f * ha * ha * 0.012; o.y = -length(o.xz) * 0.25; VERTEX += inverse(mat3(MODEL_MATRIX)) * o; }
}
void fragment(){
	vec3 c = mix(COLOR.rgb, COLOR.rgb * peinture.rgb, UV2.x);
	float n = fract(sin(dot(floor(op * 6.0), vec3(12.98, 78.2, 37.7))) * 43758.5);
	ALBEDO = c * (0.94 + 0.06 * n);
	METALLIC = UV.x; ROUGHNESS = clamp(UV.y, 0.05, 1.0); SPECULAR = 0.5;
	vec3 e = mix(COLOR.rgb, teinte_lueur.rgb, teinte_lueur.a);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = e * UV2.y * (lueur * 0.35 + nuit * 1.6) + vec3(1.0, 0.45, 0.14) * f * emprise * 1.6;
}
