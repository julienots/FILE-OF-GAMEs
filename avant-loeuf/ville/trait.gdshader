shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Traçantes, traînées d'obus et faisceaux : ruban tendu entre deux points. Colonne 0 = départ, colonne 1 = arrivée, colonne 2 = couleur ; INSTANCE_CUSTOM = (largeur départ, largeur arrivée, force, sorte : 1 projectile, 0 faisceau).
uniform float fin = 1.0;                              // 0 : sans grain (qualité 0)
varying vec2 uv; varying vec4 co; varying float so; varying float face; varying vec3 wp; varying flat vec3 pa; varying flat vec3 pb; varying flat vec2 la;
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz, b = MODEL_MATRIX[1].xyz, p = mix(a, b, UV.y), d = normalize(b - a + vec3(1e-4)), o = CAMERA_POSITION_WORLD - p, e = normalize(o), r = normalize(cross(d, e)); float l = mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, UV.y);
	pa = a; pb = b; la = INSTANCE_CUSTOM.xy;
	uv = vec2(UV.x * 2.0 - 1.0, UV.y); co = vec4(MODEL_MATRIX[2].xyz, INSTANCE_CUSTOM.z); so = INSTANCE_CUSTOM.w; wp = p + r * uv.x * l;
	face = (1.0 - smoothstep(0.75, 0.98, abs(dot(d, e)))) * smoothstep(1.0, 9.0, length(o));       // vu dans l'axe ou l'œil dedans, un ruban ne ressemble plus à un cône : il s'efface
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}
float h3(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float bruit3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void fragment() {
	// Un trapèze coupé en deux triangles plie les UV sur sa diagonale : la distance à l'axe se mesure au pixel.
	vec3 ax = pb - pa; float L2 = max(dot(ax, ax), 1e-4), y = clamp(dot(wp - pa, ax) / L2, 0.0, 1.0), rr = length(wp - pa - ax * y) / max(mix(la.x, la.y, y), 1e-3), x = rr * rr;
	if (so > 0.5) {       // projectile : queue effilée, tête ronde et blanche
		float t = smoothstep(0.86, 1.0, y), k = max(1.0 - x / max(mix(y, 1.0 - t * t, step(0.86, y)), 0.01), 0.0); ALBEDO = mix(co.rgb, vec3(1.0, 0.93, 0.78), smoothstep(0.70, 0.90, y)) * co.a * k * k * (0.7 * y * y * y * y + 1.2 * smoothstep(0.74, 0.90, y));
	} else {              // faisceau : la lumière traverse d'autant moins d'air qu'on s'écarte de l'axe, et se perd avec la distance
		float c = max(1.0 - x, 0.0), z = 1.0 - y, i = c * c * (0.35 + 0.65 * c * c) * z * z * smoothstep(0.0, 0.03, y);
		if (fin > 0.5) i *= 0.55 + 0.9 * bruit3(wp * 0.45 + vec3(TIME * 0.35, -TIME * 0.12, 0.0)) * (0.7 + 0.3 * bruit3(wp * 2.3));
		ALBEDO = pow(co.rgb * co.a * i * face * 1.9, vec3(2.2));       // l'addition se fait après la conversion sRGB : sans ce redressement les bords ressortent, durs et plats
	}
}
