// Parcelles cultivées (tools/make_champs.py). x : culture (1 blé, 2 labour, 3 maïs, 4 colza, 5 pré, 6 chaume, 7 chemin), y : distance au bord en m, z : sens des sillons.
uniform sampler2D champs_n : filter_nearest, repeat_disable;
uniform sampler2D champs_l : filter_linear, repeat_disable;
vec3 champ(vec2 x){ vec2 u = (x + 1025.0) / 2052.0; vec4 n = textureLod(champs_n, u, 0.0); if (n.r < 0.05) return vec3(0.0, -9.0, 0.0); return vec3(round(n.r * 255.0 / 32.0), textureLod(champs_l, u, 0.0).g * 12.0 - 4.0, n.b * 3.14159); }
// Abscisse en travers des sillons
float rang(vec2 x, float a){ return dot(x, vec2(-sin(a), cos(a))); }
