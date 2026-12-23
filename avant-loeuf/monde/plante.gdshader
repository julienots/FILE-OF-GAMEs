shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// Herbe, fleurs, blé, menus objets : géométrie à couleurs de sommet, semée par semis.gdshaderinc, éclairée au sommet.
#include "res://monde/semis.gdshaderinc"
#include "res://monde/lumiere.gdshaderinc"
uniform float lisse = 0.65;       // part de la normale du sol (douceur)
uniform float vert = 1.0;         // 1 : suit la sécheresse du sol
uniform float ombre = 0.6;        // assombrissement du pied
uniform float trans = 0.5;        // lumière à travers
varying vec3 coul;
void vertex() {
	vec3 v = VERTEX, n = NORMAL, p, ti; float br;
	coul = vec3(0.0);
	if (seme(v, n, INSTANCE_CUSTOM, COLOR.a, CAMERA_POSITION_WORLD, INSTANCE_ID, MODEL_MATRIX, TIME, p, ti, br)) {
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), lisse));
		vec3 c = COLOR.rgb * mix(vec3(0.84, 0.92, 0.92), vec3(1.18, 1.08, 0.92), ti.x);
		float s = clamp(ti.y * 0.85 + max(ti.x - 0.8, 0.0) * 0.6, 0.0, 1.0) * vert;
		c = mix(c, dot(c, vec3(0.5, 0.45, 0.05)) * vec3(1.75, 1.38, 0.74), s) * br;
		float ao = mix(1.0 - ombre, 1.0, smoothstep(0.0, 0.8, COLOR.a));
		coul = eclaire(c * (1.0 - 0.25 * wet) * mix(1.0, ao, 0.6), n, v, CAMERA_POSITION_WORLD, ao, trans * ao);
		VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
	} else VERTEX = vec3(0.0, 0.0, 9e4);
}
void fragment() { ALBEDO = coul; }
