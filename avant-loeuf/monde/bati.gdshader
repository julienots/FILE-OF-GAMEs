shader_type spatial;
render_mode cull_disabled;
// Toutes les constructions : une seule matière. UV2.x couche, UV2.y crasse, COLOR.rgb teinte / 2.5, COLOR.a part de ciel vue.
uniform sampler2DArray col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float echelle = 2.5;
uniform float mousse = 1.0;
uniform vec3 rebond = vec3(0.0); // lumière qui rebondit dans le poulailler et dessous
uniform float vent = 0.0;       // linge
global uniform float wet;
global uniform float wind;
varying vec3 wp;
varying flat float couche;
varying float crasse;
varying vec3 wn;
void vertex() {
	couche = floor(UV2.x + 0.5);
	crasse = UV2.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (vent > 0.0) {
		float g = crasse * (0.4 + wind) * (0.55 + 0.45 * sin(TIME * 0.6 + wp.z * 0.3));
		VERTEX.x += g * (0.20 + 0.10 * sin(TIME * 2.1 + wp.z * 2.7) + 0.05 * sin(TIME * 5.3 + wp.z * 6.0 - wp.y * 4.0));
		crasse = 0.0;
	}
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 a = texture(col, vec3(UV, couche)).rgb;
	vec3 n = texture(rel, vec3(UV, couche)).rgb;
	float ru = n.b, me = 0.0, sp = 0.30;
	vec3 aw = abs(wn);
	vec2 q = aw.y > 0.7 ? wp.xz : (aw.x > aw.z ? wp.zy : wp.xy);
	vec4 b = texture(bruit, q * 0.23), g = texture(bruit, q * vec2(0.9, aw.y > 0.7 ? 0.9 : 0.13));
	a *= COLOR.rgb * echelle;
	if (couche == 6.0) a = mix(a, vec3(dot(a, vec3(0.4, 0.45, 0.15))), 0.35) * vec3(1.10, 1.08, 1.05);   // moellons : plus crème que rouille
	if (couche == 7.0) {            // tôle : la rouille part des bords et des vis
		float r = smoothstep(0.50, 0.78, b.g * 0.55 + g.r * 0.45 + crasse * 0.35);
		vec3 ro = texture(col, vec3(q * 0.9, 9.0)).rgb * vec3(1.35, 1.30, 1.25);
		a = mix(a * 0.92, ro, r * 0.88); ru = mix(0.46, 0.92, r); sp = mix(0.55, 0.2, r); me = 0.25 * (1.0 - r);
	} else if (couche == 8.0) { ru = mix(0.42, ru, 0.6); me = 0.35; sp = 0.5; }
	else if (couche == 9.0) { ru = 0.6; me = 0.4; }
	// Grandes variations, coulures verticales, éclaboussures de terre au pied
	a *= 0.80 + 0.22 * b.a + 0.16 * g.g;
	if (couche < 4.0) { float gris = dot(a, vec3(0.35, 0.5, 0.15)); a = mix(a, vec3(gris) * vec3(1.06, 1.0, 0.93), 0.30 * b.r); }
	float t = clamp(crasse * (0.55 + 0.9 * b.g), 0.0, 1.0);
	a = mix(a, vec3(0.062, 0.043, 0.026) * (0.65 + 0.7 * b.b), t * 0.72);
	ru = mix(ru, 0.95, t);
	// Lichen et mousse sur ce qui regarde le ciel
	float mo = mousse * smoothstep(0.35, 0.85, wn.y * (FRONT_FACING ? 1.0 : -1.0)) * smoothstep(0.60, 0.80, b.r * 0.6 + b.b * 0.15 + g.a * 0.3) * smoothstep(0.45, 0.8, COLOR.a) * step(couche, 8.5) * (couche == 7.0 ? 0.25 : 1.0);
	a = mix(a, mix(vec3(0.052, 0.060, 0.018), vec3(0.20, 0.20, 0.13), smoothstep(0.55, 0.75, b.b)) * (0.7 + 0.5 * b.g), mo * (couche == 4.0 ? 0.42 : 0.7));
	float m = wet * smoothstep(0.2, 0.8, COLOR.a);
	ALBEDO = a * (1.0 - 0.35 * m);
	ROUGHNESS = mix(ru, 0.35, m * 0.7);
	METALLIC = me; SPECULAR = sp;
	NORMAL_MAP = vec3(n.rg, 1.0); NORMAL_MAP_DEPTH = 1.15;
	if (!FRONT_FACING) NORMAL = NORMAL;
	float jour = COLOR.a * COLOR.a * 0.35 + COLOR.a * 0.65;
	// Poulailler et dessous : la lumière rebondit sur la paille et le bois, jamais de noir.
	float ded = step(abs(wp.x), 3.12) * step(abs(wp.z), 2.12) * step(wp.y, 2.95) * (1.0 - smoothstep(0.35, 0.75, COLOR.a));
	AO = mix(jour, 0.36 + 0.75 * jour, ded);
	EMISSION = a * rebond * ded * (0.55 + 0.9 * jour) * (0.8 + 0.2 * wn.y);
	AO_LIGHT_AFFECT = 0.0;
	if (vent > 0.0) BACKLIGHT = a * 0.5;
}
