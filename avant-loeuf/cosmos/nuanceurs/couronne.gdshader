shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// La couronne : une carte derrière le Soleil, face à la caméra ; aigrettes lues en polaire dans la tuile de bruit.
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform float rayon = 230.0; uniform float etendue = 3.0; uniform float force = 1.0; uniform vec3 teinte = vec3(1.0, .48, .16);
varying vec2 v_u;
void vertex() { v_u = VERTEX.xy * 2.0 * etendue; vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); float D = length(c.xyz); float g = 1.0 / sqrt(max(1.0 - rayon * rayon / (D * D), .05)); vec3 z = normalize(-c.xyz); vec3 x = normalize(cross(vec3(0, 1, 0), z)); vec3 y = cross(z, x); vec3 p = c.xyz + (x * v_u.x + y * v_u.y) * rayon * g; POSITION = PROJECTION_MATRIX * vec4(p, 1.0); }
void fragment() {
	float r = length(v_u); float an = atan(v_u.y, v_u.x) / 6.28318; float h = max(r - .97, 0.0); float n = texture(bruit, vec2(an * 2.0, r * .10 - TIME * .012)).r * .6 + texture(bruit, vec2(an * 5.0 + .3, r * .16 - TIME * .021)).g * .5; float j = texture(bruit, vec2(an * 9.0, r * .5 - TIME * .05)).g;
	float a = exp(-h * 2.6) * .42 + exp(-h * 11.0) * .85 + pow(n, 3.0) * exp(-h * 1.5) * .75 + smoothstep(.55, .95, j) * exp(-h * 16.0) * .8; a *= smoothstep(etendue, etendue * .45, r) * smoothstep(.90, .99, r); vec3 c = mix(teinte, vec3(1.0, .82, .58), clamp(exp(-h * 7.0), 0.0, 1.0)); ALBEDO = c * a * force; ALPHA = 1.0;
}
