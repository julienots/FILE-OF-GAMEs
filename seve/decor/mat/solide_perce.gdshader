shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Voûtes et troncs hauts : troués devant les acteurs cachés derrière.
#define PERCE
uniform float pres = 0.0; // caméra basse des menus : ce qui passe plus près que ça ne cache pas le héros
#include "solide.gdshaderinc"
