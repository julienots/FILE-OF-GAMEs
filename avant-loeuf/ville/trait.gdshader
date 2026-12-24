shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Traçantes, traînées d'obus et faisceaux : ruban tendu entre deux points. Colonne 0 = départ, colonne 1 = arrivée, colonne 2 = couleur ; INSTANCE_CUSTOM = (largeur départ, largeur arrivée, force, queue). 
varying vec2 uv; varying vec4 co;
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz, b = MODEL_MATRIX[1].xyz, p = mix(a, b, UV.y), d = normalize(b - a + vec3(1e-4)), e = normalize(CAMERA_POSITION_WORLD - p), r = normalize(cross(d, e)); float l = mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, UV.y); uv = UV; co = vec4(MODEL_MATRIX[2].xyz, INSTANCE_CUSTOM.z); uv.y = INSTANCE_CUSTOM.w > 0.5 ? UV.y : 1.0 - UV.y;
	VERTEX = (VIEW_MATRIX * vec4(p + r * (UV.x - 0.5) * 2.0 * l, 1.0)).xyz;
}
void fragment() { float x = abs(uv.x - 0.5) * 2.0; ALBEDO = co.rgb * co.a * (1.0 - x * x) * (1.0 - x) * uv.y; }
