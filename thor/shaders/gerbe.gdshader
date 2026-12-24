shader_type spatial;
render_mode fog_disabled, unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
// Gerbe sans simulation : tout est calculé à partir de l'âge. INSTANCE_CUSTOM absent : tirages dans UV2 et COLOR.
uniform float age = 0.0; uniform float duree = 1.0; uniform vec3 dir = vec3(0, 1, 0); uniform float cone = 1.0; uniform float vit = 6.0; uniform vec3 grav = vec3(0, -9.0, 0); uniform float frein = 1.0; uniform float t0 = 0.1; uniform float t1 = 0.3; uniform vec4 c0 : source_color = vec4(1.0); uniform vec4 c1 : source_color = vec4(1.0, 1.0, 1.0, 0.0); uniform float additif = 1.0; uniform float etire = 0.0; uniform float rayon = 0.2; uniform float genre = 0.0; uniform float boucle = 0.0; uniform float spire = 0.0; uniform sampler2D bruit : repeat_enable, filter_linear_mipmap; uniform float force = 1.0; uniform vec3 eclaire = vec3(0.0);
varying float vi; varying float al; varying vec2 uv; varying float rn;
void vertex() {
	vec4 r = COLOR; float dv = duree * (0.55 + 0.45 * r.a); float ag = boucle > 0.5 ? mod(age + UV2.x * dv, dv) : age - UV2.x * duree * 0.12; float k = clamp(ag / dv, 0.0, 1.0); vec3 s = normalize(r.rgb * 2.0 - 1.0 + 0.001); vec3 d = normalize(mix(normalize(dir), s, cone) + 0.0001); vec3 X = normalize(cross(d, vec3(0.31, 0.9, 0.2))); float f = frein > 0.0 ? (1.0 - exp(-frein * ag)) / frein : ag; vec3 p = s * rayon * UV2.y + d * vit * (0.35 + 0.65 * UV2.y) * f + grav * ag * ag * 0.5;
	if (spire != 0.0) { float a = ag * spire + UV2.x * 6.283; float q = length(p.xz) + 0.2; p.xz = vec2(cos(a), sin(a)) * q; }
	vec3 v = d * vit * (0.35 + 0.65 * UV2.y) * exp(-frein * ag) + grav * ag; vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz; float ta = mix(t0, t1, k) * (0.5 + r.a); vec3 cd = CAMERA_POSITION_WORLD - w; vec3 R; vec3 U; if (etire > 0.0) { U = normalize(v + 0.0001); R = normalize(cross(U, cd)); U *= 1.0 + length(v) * etire; } else { float a = r.r * 6.283 + ag * (r.g - 0.5) * 2.5; vec3 cr = INV_VIEW_MATRIX[0].xyz; vec3 cu = INV_VIEW_MATRIX[1].xyz; R = cr * cos(a) + cu * sin(a); U = cu * cos(a) - cr * sin(a); }
	vec2 q = UV * 2.0 - 1.0; w += (R * q.x + U * q.y) * ta * step(0.0, ag) * step(ag, dv); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; vi = k; al = (boucle > 0.5 ? smoothstep(0.0, 0.15, k) : 1.0) * smoothstep(0.0, mix(0.8, 6.5, step(0.9, t1)), length(cd) - ta * 0.35); uv = UV; rn = r.r;
}
void fragment() {
	vec2 q = uv * 2.0 - 1.0; float r = length(q); vec4 c = mix(c0, c1, vi); float m;
	if (genre < 0.5) m = pow(max(0.0, 1.0 - r), 1.6); 
	else if (genre < 1.5) { float n = texture(bruit, uv * 0.42 + rn * 7.0 + vi * 0.05).r; float n2 = texture(bruit, uv * 1.1 + rn * 3.0).r; m = smoothstep(0.0, 0.55, (1.0 - r) * (0.55 + n) - vi * 0.30 - n2 * 0.16); c.rgb *= 0.65 + n * 0.7; } 
	else if (genre < 2.5) { float a = rn * 6.28; vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q; m = step(abs(p.x) * (1.0 + rn) + abs(p.y), 0.62 + 0.25 * sin(atan(p.y, p.x) * 3.0 + rn * 20.0)); c.rgb *= 0.55 + 0.45 * uv.y; } 
	else m = smoothstep(1.0, 0.7, r) * smoothstep(0.55, 0.8, r);
	float a = m * c.a * al * force; a = max(0.0, a - 0.012) * 1.012; // sous ce seuil la couleur s'arrondit à zéro et des dizaines de voiles noircissent l'image
	 vec3 l = c.rgb * (1.0 + eclaire); ALBEDO = l * a; ALPHA = a * (1.0 - additif);
}
