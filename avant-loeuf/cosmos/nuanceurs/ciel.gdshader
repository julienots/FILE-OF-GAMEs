shader_type sky;
// Voie lactée (NASA/SVS), une seule lecture ; les étoiles nettes sont un nuage de points à part.
uniform samplerCube voie : filter_linear_mipmap;
uniform float force = .42;
uniform vec3 teinte = vec3(.86, .93, 1.12);
void sky() { vec3 c = texture(voie, EYEDIR).rgb; c = max(c - .055, 0.0); c = mix(vec3(dot(c, vec3(.3, .5, .2))), c, .78); COLOR = c * c * teinte * force; }
