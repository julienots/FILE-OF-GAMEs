shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
// Vols d'oiseaux : tout se joue ici. COLOR.r = distance à l'épaule (battement), INSTANCE_CUSTOM = (phase, place, rang, taille), COLOR d'instance.b = vol.
uniform vec3 centre;
uniform float peur = 0.0;
varying float cl;
vec3 route(float t, float v){ float a = t * (0.11 + 0.025 * v) * (v > 0.5 && v < 1.5 ? -1.0 : 1.0) + v * 2.1; return vec3(cos(a) * (62.0 + 26.0 * v) + 14.0 * sin(a * 2.7), 34.0 + 13.0 * v + 7.0 * sin(a * 1.9 + v), sin(a) * (54.0 + 30.0 * v) + 12.0 * cos(a * 2.3)); }
void vertex(){
	vec4 r = INSTANCE_CUSTOM; float v = floor(COLOR.b * 2.99); float t = TIME - r.z * 1.1; vec3 p = route(t, v), q = route(t + 0.25, v); vec3 f = normalize(q - p); vec3 d = normalize(cross(f, vec3(0.0, 1.0, 0.0))); vec3 h = cross(d, f); float ec = 1.0 + peur * 2.2;
	p += d * (r.y - 0.5) * 16.0 * ec + vec3(0.0, 1.0, 0.0) * ((r.x - 0.5) * 6.0 * ec + peur * 12.0) + 0.8 * vec3(sin(t * 1.3 + r.x * 20.0), sin(t * 1.7 + r.y * 20.0), cos(t * 1.1 + r.x * 30.0));
	float bat = sin(TIME * (9.0 + 3.0 * r.x + 5.0 * peur) + r.x * 40.0) * smoothstep(-0.5, 0.3, sin(TIME * 0.6 + r.y * 9.0) + peur); float pl = COLOR.r * 0.9; vec3 l = VERTEX; l.y += pl * (bat * 0.55 + 0.12); l.x *= 1.0 - 0.18 * COLOR.r * abs(bat); l *= 0.55 + 0.35 * r.w;
	vec3 w = centre + p + d * l.x + h * l.y - f * l.z; VERTEX = w; NORMAL = h; MODELVIEW_MATRIX = VIEW_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX); cl = r.w;
}
void fragment(){ ALBEDO = mix(vec3(0.035, 0.036, 0.042), vec3(0.34, 0.34, 0.35), step(0.72, cl)); ROUGHNESS = 0.9; }
