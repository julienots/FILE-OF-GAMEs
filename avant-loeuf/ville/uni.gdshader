shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled, cull_disabled;
// Petits objets d'une seule couleur (sommet x exemplaire).
#include "res://ville/lumiere_ville.gdshaderinc"
varying vec3 lum;
void vertex() { vec3 n = normalize(NORMAL), o = normalize(CAMERA_POSITION_WORLD - VERTEX); lum = eclaire(COLOR.rgb, n, n, VERTEX, o, 0.9, 0.0); }
void fragment() { ALBEDO = lum; }
