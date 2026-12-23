shader_type spatial;
// Dents, langue, griffes : couleur aux sommets, humides dans la gueule.
uniform float dedans : hint_range(0, 1) = 1.0;
void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = c; ROUGHNESS = 0.28; SPECULAR = 0.5;
}
