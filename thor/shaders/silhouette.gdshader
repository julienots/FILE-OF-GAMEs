shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_mix;
// L'immense, derrière les montagnes : une découpe sur le ciel, rien de plus.
uniform float a = 0.0; uniform vec3 c = vec3(0.004, 0.005, 0.008); uniform float yeux = 0.0; uniform sampler2D mas : hint_default_black;
void fragment() { ALBEDO = c + texture(mas, UV).b * yeux * vec3(1.0, 0.75, 0.8); ALPHA = a; }
