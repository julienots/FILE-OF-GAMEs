shader_type sky;
// Version légère pour la lumière ambiante et les reflets : photo, brume, rebond du sol.
#include "ciel.gdshaderinc"
uniform vec4 sol : source_color = vec4(0.30, 0.29, 0.27, 1.0);
void sky(){
	vec3 c = ciel_photo(EYEDIR); float n = 1.0 - clamp(ciel_mix.x + ciel_mix.y + ciel_mix.z, 0.0, 1.0); c += n * mix(vec3(0.075, 0.095, 0.15), vec3(0.040, 0.055, 0.10), max(EYEDIR.y, 0.0));
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.52, 0.56, 0.62), ciel_mix.w);
	COLOR = mix(sol.rgb * (0.16 + 0.84 * dot(ciel_ho.rgb, vec3(0.33))), c, smoothstep(-0.12, 0.04, EYEDIR.y));
}
