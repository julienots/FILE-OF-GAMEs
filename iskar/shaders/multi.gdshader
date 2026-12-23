shader_type spatial;
// Même matière que objet, peinture portée par chaque exemplaire (INSTANCE_CUSTOM).
varying vec3 p;
global uniform float nuit;
void vertex(){ p = INSTANCE_CUSTOM.rgb; }
void fragment(){
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * p, UV2.x);
	METALLIC = UV.x; ROUGHNESS = clamp(UV.y, 0.05, 1.0);
	EMISSION = COLOR.rgb * UV2.y * (0.3 + nuit * 3.0);
}
