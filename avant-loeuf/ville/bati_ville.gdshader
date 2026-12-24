shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled;
#include "res://ville/bati_ville.gdshaderinc"
#include "res://ville/facade.gdshaderinc"
void fragment() { ALBEDO = facade(UV, UV2, normalize(CAMERA_POSITION_WORLD - wp), length(CAMERA_POSITION_WORLD - wp), dFdx(UV), dFdy(UV)); }
