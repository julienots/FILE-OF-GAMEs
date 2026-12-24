shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Là où ça va tomber : un cercle de lumière qui se resserre. INSTANCE_CUSTOM = (avancée 0..1, force, ., .)
varying vec2 q; varying vec2 a;
void vertex() { q = UV * 2.0 - 1.0; a = INSTANCE_CUSTOM.xy; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; w.y += 0.12 + distance(w, CAMERA_POSITION_WORLD) * 0.004; VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; }
void fragment() {
	float r = length(q), an = atan(q.y, q.x), e = 0.05 + 0.02 * a.x, bord = (1.0 - smoothstep(0.0, e, abs(r - 0.93))), pris = (1.0 - smoothstep(0.0, e * 1.4, abs(r - mix(0.90, 0.10, a.x)))) * step(0.35, fract(an * 0.9549 + TIME * 0.7)), coeur = (1.0 - smoothstep(0.0, 0.9, r)) * 0.25 * a.x;
	ALBEDO = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.10, 0.04), a.x) * pow((bord * 0.8 + pris + coeur) * a.y, 2.2);
}
