shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Petites bêtes en MultiMesh, articulées ici. UV = (partie, poids), UV2 = pivot.
// INSTANCE_CUSTOM : x cycle 0..1, y allure 0..1 (vol, course), z pose (brouter, picorer, se dresser), w regard (rad).
uniform int espece = 0;
uniform vec2 cou = vec2(0.25, 0.13);   // pivot de la tête (hauteur, avant)
uniform vec3 ombre : source_color = vec3(0.40, 0.42, 0.66);
uniform float lueur = 0.0;
varying float feu;
const float T = 6.2831853;
void rx(inout vec3 p, inout vec3 n, vec2 pv, float a) {
	float c = cos(a), s = sin(a);
	vec2 q = p.yz - pv;
	p.yz = pv + vec2(q.x * c - q.y * s, q.x * s + q.y * c);
	n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
}
void ry(inout vec3 p, inout vec3 n, vec2 pv, float a) {   // pv = (x, z)
	float c = cos(a), s = sin(a);
	vec2 q = p.xz - pv;
	p.xz = pv + vec2(q.x * c + q.y * s, -q.x * s + q.y * c);
	n.xz = vec2(n.x * c + n.z * s, -n.x * s + n.z * c);
}
void rz(inout vec3 p, inout vec3 n, vec2 pv, float a) {   // pv = (x, y)
	float c = cos(a), s = sin(a);
	vec2 q = p.xy - pv;
	p.xy = pv + vec2(q.x * c - q.y * s, q.x * s + q.y * c);
	n.xy = vec2(n.x * c - n.y * s, n.x * s + n.y * c);
}
void vertex() {
	int k = int(UV.x + 0.5);
	float w = UV.y;
	vec2 pv = UV2;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float ph = INSTANCE_CUSTOM.x;
	float m = INSTANCE_CUSTOM.y;
	float pose = INSTANCE_CUSTOM.z;
	float reg = INSTANCE_CUSTOM.w;
	float id = float(INSTANCE_ID) * 1.73;
	float cote = p.x < 0.0 ? -1.0 : 1.0;
	feu = 1.0 - COLOR.a;
	if (espece == 0) {          // lapin : bonds, oreilles, broute, se dresse
		float a = clamp(ph / 0.7, 0.0, 1.0);
		float elan = smoothstep(0.0, 0.22, a) * (1.0 - smoothstep(0.55, 0.98, a));
		if (k == 2) rx(p, n, pv, w * (-0.95 * m - 0.12 * pose * m + 0.10 * sin(TIME * 1.3 + id) + 0.35 * cote * pow(max(0.0, sin(TIME * 0.9 + id * 2.0)), 12.0)));
		if (k == 1 || k == 2) {
			ry(p, n, vec2(0.0, cou.y), reg * (1.0 - m));
			rx(p, n, cou, 0.95 * max(pose, 0.0) + 0.05 * max(pose, 0.0) * sin(TIME * 14.0 + id) + 0.35 * min(pose, 0.0) * -1.0 - 0.25 * m * cos(3.14 * a));
		}
		if (k == 3) rx(p, n, pv, m * (-1.05 * elan + 0.5 * (1.0 - a)));
		if (k == 4) rx(p, n, pv, m * 1.25 * elan);
		if (k == 5) p.y += 0.012 * sin(TIME * 9.0 + id) * step(0.8, sin(TIME * 0.7 + id));
		if (k != 4) rx(p, n, vec2(0.06, -0.12), 0.62 * min(pose, 0.0));
		rx(p, n, vec2(0.15, 0.0), -0.42 * m * cos(3.14159 * a) * step(ph, 0.7));
		p.y += 0.26 * m * 4.0 * a * (1.0 - a);
		p *= vec3(1.0, 1.0 + 0.012 * sin(TIME * 5.0 + id) * (1.0 - m), 1.0);
	} else if (espece == 1) {   // oiseau : ailes pliées au sol, battement en vol
		float plie = 1.0 - m;
		if (k == 6) {
			vec3 c0 = vec3(cote * pv.x, pv.y, 0.0);
			p.x = c0.x + (p.x - c0.x) * mix(1.0, 0.66, plie);
			rx(p, n, vec2(c0.y, 0.0), -1.25 * plie);
			ry(p, n, c0.xz, cote * 1.50 * plie);
			p.y -= 0.02 * plie;
			rz(p, n, c0.xy, cote * m * (sin(ph * T) * (0.75 + 0.35 * w) + 0.12));
		}
		if (k == 4) rx(p, n, pv, 1.5 * m);
		if (k == 5) rx(p, n, pv, (0.25 * pow(max(0.0, sin(TIME * 2.1 + id)), 10.0)) * plie - 0.12 * m);
		if (k != 4) {
			ry(p, n, vec2(0.0), reg * 0.6 * plie);
			rx(p, n, vec2(0.11, 0.0), pose * mix(1.05, 0.7, m));
			p.y += 0.004 * sin(TIME * 6.0 + id) * plie - 0.03 * m * sin(ph * T);
		}
	} else if (espece == 2) {   // papillon
		if (k >= 6) {
			float a = mix(1.22 + 0.24 * sin(TIME * 1.6 + id), 0.18 + 1.12 * sin(ph * T - (k == 7 ? 0.5 : 0.0)), m);
			rz(p, n, vec2(cote * pv.x, pv.y), cote * a);
		}
		rx(p, n, vec2(0.0), -0.35 * m);
		p.y -= 0.03 * m * sin(ph * T);
	} else if (espece == 3) {   // libellule
		if (k >= 6) rz(p, n, vec2(cote * pv.x, pv.y), cote * (0.10 + 0.42 * sin(TIME * 74.0 + id + (k == 7 ? 2.4 : 0.0))));
		if (k == 5) p.y += w * w * (0.05 * sin(TIME * 2.0 + id) - 0.06 * m);
		rx(p, n, vec2(0.0), 0.30 * m);
	} else if (espece == 4) {   // grenouille
		float a = clamp(ph / 0.55, 0.0, 1.0);
		float elan = smoothstep(0.0, 0.18, a) * (1.0 - smoothstep(0.6, 1.0, a));
		if (k == 4) rx(p, n, vec2(0.10, -0.02), m * 0.95 * elan);
		if (k == 3) rx(p, n, pv, -1.1 * m * elan);
		if (k == 8) p = vec3(0.0, pv.x, pv.y) + (p - vec3(0.0, pv.x, pv.y)) * (1.0 + 0.55 * max(pose, 0.0) * (0.5 + 0.5 * sin(TIME * 7.0 + id)));
		rx(p, n, vec2(0.08, -0.06), -0.6 * m * cos(3.14159 * a) * step(ph, 0.55));
		p.y += 0.34 * m * 4.0 * a * (1.0 - a);
	} else if (espece == 5) {   // poisson : le corps ondule vers la queue
		p.x += (0.12 + 0.88 * w) * (0.05 + 0.05 * m) * sin(ph * T + p.z * 9.0);
		if (k == 6) rz(p, n, vec2(cote * pv.x, 0.0), cote * 0.35 * sin(ph * T * 0.5 + id));
	} else if (espece == 6) {   // crabe : pas de côté, pinces levées
		if (k == 4) {
			float h = sin((ph + w) * T);
			p.y += 0.05 * m * max(0.0, h) * step(p.y, 0.09);
			p.x += 0.045 * m * cos((ph + w) * T) * step(p.y, 0.12);
		} else {
			p.y += 0.012 * m * sin(ph * T * 2.0) + 0.004 * sin(TIME * 2.2 + id);
			rz(p, n, vec2(0.0), 0.07 * m * sin(ph * T));
		}
		if (k == 1) rx(p, n, pv, 0.25 * sin(TIME * 1.1 + id) * step(0.0, cote) + 0.2 * sin(TIME * 0.8 + id) * step(cote, 0.0));
		if (k == 6) {
			rz(p, n, vec2(cote * pv.x, pv.y), cote * w * (1.15 * max(pose, 0.0) + 0.10 * sin(TIME * 1.7 + id + cote)));
			ry(p, n, vec2(cote * pv.x, 0.0), cote * w * (0.30 * max(pose, 0.0) * sin(TIME * 11.0 + id) - 0.12 * sin(TIME * 0.9 + id * cote)));
		}
	} else if (espece == 7) {   // lézard : le corps serpente, les pattes en diagonale
		p.x += m * 0.050 * sin(ph * T - p.z * 9.0) * (0.35 + abs(p.z) * 2.2);
		float q = max(0.0, -p.z - 0.12);
		p.x += (1.0 - m) * q * q * 0.9 * sin(TIME * 1.4 + id - p.z * 5.0);
		if (k == 4) {
			float h = (ph + w + (cote > 0.0 ? 0.5 : 0.0)) * T;
			p.z += 0.055 * m * cos(h) * smoothstep(0.03, 0.10, abs(p.x));
			p.y += 0.035 * m * max(0.0, sin(h)) * smoothstep(0.03, 0.10, abs(p.x));
		} else {
			ry(p, n, vec2(0.0, 0.10), reg * 0.7 * smoothstep(0.10, 0.20, p.z));
			p.y += max(pose, 0.0) * 0.045 * smoothstep(-0.05, 0.22, p.z) * (0.6 + 0.4 * sin(TIME * 7.0 + id));
		}
	}
	VERTEX = p;
	NORMAL = n;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 c = COLOR.rgb;
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 haut = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALBEDO = c;
	ROUGHNESS = 0.4;
	EMISSION = c * (0.06 + lueur) + bord * clamp(dot(NORMAL, haut) * 0.6 + 0.4, 0.0, 1.0) * (c * 0.5 + 0.10) * 0.55;
}
void light() {
	float d = smoothstep(-0.22, 0.52, dot(NORMAL, LIGHT));
	float l = d * (LIGHT_IS_DIRECTIONAL ? mix(0.15, 1.0, ATTENUATION) : ATTENUATION);
	DIFFUSE_LIGHT += mix(ombre * 0.55, vec3(1.0), l) * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : l);
}
