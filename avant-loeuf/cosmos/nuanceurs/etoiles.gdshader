shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Étoiles : des points nets, à l'infini, de taille constante à l'écran. eteint 0..1 : elles meurent par vagues.
uniform float force = 1.0;
uniform float ecran = 720.0;          // hauteur du rendu en pixels
uniform float eteint = 0.0;
const float loin = -.99999;           // profondeur inversée : le plan lointain
varying vec3 v_c; varying float v_r;
void vertex() {
	vec3 d = normalize(VERTEX); float e = COLOR.a; float h = fract(dot(d, vec3(37.1, 91.7, 53.3)) * 13.7);
	float px = ecran / 720.0; float t = (1.05 + 4.2 * e * e * e) * px; v_r = max(t, 1.6);
	float vague = dot(d, vec3(.36, .48, .8)) * .5 + .5; float mort = smoothstep(vague * .72 + h * .25, vague * .72 + h * .25 + .03, eteint * 1.03);
	float sursaut = exp(-pow((eteint * 1.03 - vague * .72 - h * .25) * 60.0, 2.0)) * step(.001, eteint) * step(eteint, .999);
	float vit = .90 + .10 * sin(TIME * (2.0 + 5.0 * h) + h * 60.0);
	v_c = COLOR.rgb * COLOR.rgb * (.10 + 2.6 * e * e) * min(1.0, t * t / (v_r * v_r)) * vit * force * (1.0 - mort) * (1.0 + 5.0 * sursaut);
	POINT_SIZE = v_r * 2.0 * (1.0 + sursaut);
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * d * 1000.0, 1.0); POSITION.z = POSITION.w * loin;
}
void fragment() { float r = length(POINT_COORD - .5) * 2.0; ALBEDO = v_c * (exp(-r * r * 5.5) * 1.5 + .0) * smoothstep(1.0, .7, r); ALPHA = 1.0; }
