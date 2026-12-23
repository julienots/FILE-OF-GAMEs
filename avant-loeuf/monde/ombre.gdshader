shader_type spatial;
render_mode unshaded, cull_disabled;
// Volumes simples qui ne servent qu'à porter l'ombre des constructions.
void fragment() { ALBEDO = vec3(0.0); }
