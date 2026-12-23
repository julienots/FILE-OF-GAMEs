shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Arbres lointains : une seule image face à la caméra, choisie parmi huit vues selon l'angle.
// Donnée d'instance : x ligne de l'espèce, y demi-largeur (pour une hauteur de 1), z teinte propre, w orientation.
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform float rows = 10.0;
uniform vec2 range = vec2(46.0, 52.0);
global uniform float wind;
global uniform float wet;
varying flat float seen;
varying flat float tint;
varying flat vec3 right;
varying flat vec3 front;
varying float up;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 to = CAMERA_POSITION_WORLD.xz - o.xz;
	float d = length(CAMERA_POSITION_WORLD - o);
	seen = clamp((d - range.x) / (range.y - range.x), 0.0, 1.0);
	tint = INSTANCE_CUSTOM.z;
	to /= max(length(to), 0.001);
	front = vec3(to.x, 0.0, to.y);
	right = vec3(to.y, 0.0, -to.x);
	float h = length(MODEL_MATRIX[1].xyz);
	float a = atan(to.x, to.y) - INSTANCE_CUSTOM.w;
	float view = mod(floor(a / 0.78539816 + 0.5), 8.0);
	up = 1.0 - UV.y;
	float sway = wind * up * up * 0.012 * h * sin(TIME * 0.9 + o.x * 0.09 + o.z * 0.05);
	up *= 1.06;
	vec3 v = o + right * ((UV.x - 0.5) * 2.0 * INSTANCE_CUSTOM.y * h + sway) + vec3(0.0, up * h, 0.0);
	UV = vec2((view + clamp(UV.x, 0.01, 0.99)) / 8.0, (INSTANCE_CUSTOM.x + clamp(UV.y, 0.005, 0.995)) / rows);
	if (seen <= 0.0) v = o;
	VERTEX = v;
}
void fragment() {
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (grain >= seen + 0.001) discard;
	vec4 t = texture(atlas, UV);
	vec2 q = fwidth(UV) * vec2(1024.0, 256.0 * rows);
	if (t.a * (1.0 + 0.3 * max(0.0, log2(max(max(q.x, q.y), 1.0)))) < 0.36) discard;
	vec3 n = vec3(texture(relief, UV).rg * 2.0 - 1.0, 0.0);
	n.z = sqrt(max(0.05, 1.0 - dot(n.xy, n.xy)));
	NORMAL = normalize((VIEW_MATRIX * vec4(right * n.x + vec3(0.0, n.y, 0.0) + front * n.z, 0.0)).xyz);
	vec3 c = t.rgb * mix(vec3(0.82, 0.90, 0.92), vec3(1.18, 1.10, 0.86), tint);
	c *= vec3(0.54, 0.52, 0.56);
	BACKLIGHT = c * vec3(0.4, 0.45, 0.26);
	ALBEDO = c * (1.0 - 0.2 * wet);
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
