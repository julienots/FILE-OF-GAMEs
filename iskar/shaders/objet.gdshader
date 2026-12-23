shader_type spatial;
// Véhicules et machines : couleur et occlusion par sommet, UV = (métal, rugosité), UV2 = (part peinte, lueur).
uniform vec4 peinture : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float lueur = 1.6;
uniform float emprise = 0.0;
uniform vec4 teinte_lueur : source_color = vec4(1.0, 0.0, 0.0, 0.0);
global uniform float nuit;
varying vec3 op;
varying vec3 on;
uniform int style = 0; // 1 tôle ondulée, 2 planches, 3 acier peint vieilli, 4 béton, 5 maison de campagne (enduit, moellons, tuiles)
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
// Le métal répond au champ : il frémit, puis se penche vers Iskar.
global uniform vec4 champ;
void vertex(){
	op = VERTEX; on = NORMAL;
	if (champ.w > 0.01) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 c0 = MODEL_MATRIX[3].xyz; vec3 v = champ.xyz - c0; float d = length(v); float f = champ.w * smoothstep(46.0, 6.0, d) * UV.x; float ha = max(VERTEX.y, 0.0); vec3 o = vec3(sin(TIME * 71.0 + c0.x * 3.0), 0.0, cos(TIME * 63.0 + c0.z * 3.0)) * 0.012 * f * min(ha, 2.0) + v / max(d, 1.0) * f * ha * ha * 0.012; o.y = -length(o.xz) * 0.25; VERTEX += inverse(mat3(MODEL_MATRIX)) * o; }
}
void fragment(){
	vec3 c = mix(COLOR.rgb, COLOR.rgb * peinture.rgb, UV2.x);
	float n = fract(sin(dot(floor(op * 6.0), vec3(12.98, 78.2, 37.7))) * 43758.5);
	ALBEDO = c * (0.94 + 0.06 * n);
	METALLIC = UV.x; ROUGHNESS = clamp(UV.y, 0.05, 1.0); SPECULAR = 0.5;
	if (style == 0 && UV2.x > 0.5) { // carrosserie : vernis, paillettes, poussière de route en bas de caisse
		float sale = smoothstep(0.75, 0.15, op.y) * (0.25 + 0.75 * texture(bruit, op.zy * 0.33).r); float pa = texture(bruit, op.xz * 9.0 + op.y * 5.0).r - 0.5; ALBEDO = mix(c * (1.0 + 0.10 * pa), vec3(0.105, 0.095, 0.082), sale * 0.42); ROUGHNESS = mix(0.20, 0.75, sale); METALLIC = 0.22 * (1.0 - sale); CLEARCOAT = 1.0 - sale; CLEARCOAT_ROUGHNESS = 0.05;
	}
	if (style > 0) { // matières des grandes structures : coulures, rouille, joints
		vec3 an = abs(on); vec2 q = an.y > 0.7 ? op.xz : (an.x > an.z ? op.zy : op.xy); float co = texture(bruit, vec2(q.x * 0.31, q.y * 0.022)).r, ta = texture(bruit, q * 0.055).r, fi = texture(bruit, q * 0.61).r; float px = clamp(1.0 - fwidth(q.x) * 5.0, 0.0, 1.0); vec3 T = an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0); float mur = step(an.y, 0.7); vec3 dn = vec3(0.0); vec3 k = ALBEDO;
		if (style == 1) { float w = q.x * 6.2832 / 0.24; k *= 2.4 + 0.45 * sin(w) * px * mur; dn = T * cos(w) * 0.55 * px * mur; k = mix(k, vec3(0.20, 0.085, 0.045) * (0.7 + 0.6 * fi), smoothstep(0.50, 0.68, co * 0.6 + ta * 0.5) * 0.85); k = mix(k, k * 0.45, smoothstep(0.035, 0.0, abs(fract(q.y / 2.6) - 0.5) - 0.487) * mur); }
		else if (style == 2) { float id = floor(q.y / 0.19); float jt = smoothstep(0.44, 0.49, abs(fract(q.y / 0.19) - 0.5)) * clamp(1.0 - fwidth(q.y) * 9.0, 0.0, 1.0); float ve = texture(bruit, vec2(q.x * 0.10 + id * 0.37, q.y * 2.1)).r; k = mix(vec3(0.150, 0.112, 0.080), vec3(0.37, 0.30, 0.23), ve) * (0.7 + 0.5 * fract(sin(id * 12.9) * 43.7)) * COLOR.a * (1.0 - 0.75 * jt) * step(max(COLOR.r, COLOR.g), 0.45) + k * step(0.45, max(COLOR.r, COLOR.g)); ROUGHNESS = 0.92; METALLIC = 0.0; }
		else if (style == 3) { k *= 0.78 + 0.40 * ta; float r = smoothstep(0.56, 0.70, co * 0.55 + fi * 0.28 + ta * 0.22); k = mix(k, vec3(0.17, 0.070, 0.036) * (0.7 + 0.7 * fi), r * 0.9); ROUGHNESS = mix(ROUGHNESS, 0.9, r); METALLIC *= 1.0 - r; vec2 pa = abs(fract(q / vec2(6.0, 2.4)) - 0.5); k *= 1.0 - 0.30 * smoothstep(0.004, 0.0, 0.5 - pa.y - 0.004) * mur; }
		else if (style == 5) { vec3 ba = COLOR.rgb / max(COLOR.a, 0.05); float bs = step(UV2.y, 0.02); float tu = step(4.0 * ba.b, ba.r) * bs, pi = step(ba.b * 0.9, ba.r) * step(0.10, ba.b) * step(ba.g, 0.27) * (1.0 - tu) * bs, en = step(0.27, ba.g) * step(ba.g, 0.36) * bs; float fo = 1.0 - smoothstep(35.0, 110.0, -VERTEX.z);
			if (tu > 0.5) { float v = (an.x > 0.2 ? op.x : op.z) * 1.28, u = an.x > 0.2 ? op.z : op.x; float rg = v / 0.24, id = floor(rg); float cu = u / 0.17 + 0.5 * mod(id, 2.0); float te = fract(sin(dot(vec2(id, floor(cu)), vec2(12.98, 78.2))) * 43758.5); float bo = fract(sign(on.x + 0.001) * rg); k = ba * COLOR.a * mix(0.85, 0.74 + 0.38 * te, fo) * mix(vec3(1.0), vec3(1.10, 1.02, 0.88), ta) * (1.0 - 0.45 * fo * smoothstep(0.86, 1.0, bo)) * (1.0 - 0.30 * fo * smoothstep(0.42, 0.5, abs(fract(cu) - 0.5))); k = mix(k, vec3(0.10, 0.105, 0.055), smoothstep(0.55, 0.75, fi * 0.45 + ta * 0.6) * 0.6); dn = vec3(0.0, 0.0, 1.0) * cos(fract(cu) * 6.2832) * 0.22 * fo; }
			else if (pi > 0.5) { vec2 g = q / vec2(0.46, 0.24); g.x += 0.5 * mod(floor(g.y), 2.0) + (texture(bruit, q * 0.35).r - 0.5) * 0.7; g.y += (texture(bruit, q * 0.27 + 0.4).r - 0.5) * 0.7; vec2 fr = abs(fract(g) - 0.5); float jo = smoothstep(0.36, 0.47, max(fr.x, fr.y)) * fo; float te = fract(sin(dot(floor(g), vec2(12.98, 78.2))) * 43758.5); k *= mix(1.0, 0.70 + 0.60 * te, fo) * (0.8 + 0.4 * fi); k = mix(k, vec3(0.30, 0.27, 0.21) * COLOR.a, jo * 0.7); }
			else if (en > 0.5) { k *= vec3(2.0, 1.92, 1.74) * (0.80 + 0.36 * ta) * (0.93 + 0.14 * fi); k *= 1.0 - 0.30 * smoothstep(0.50, 0.72, co); k = mix(k, vec3(0.20, 0.18, 0.13), (1.0 - smoothstep(0.4, 1.7, op.y + fi * 0.8)) * 0.55); float ec = smoothstep(0.66, 0.70, ta * 0.6 + fi * 0.45) * fo; vec2 g = q / vec2(0.42, 0.22); g.x += 0.5 * mod(floor(g.y), 2.0); k = mix(k, vec3(0.26, 0.225, 0.17) * (0.7 + 0.6 * fract(sin(dot(floor(g), vec2(12.98, 78.2))) * 43758.5)), ec); }
			if (en < 0.5) k *= 1.35; ROUGHNESS = 0.9; METALLIC = 0.0; }
		else { k *= 0.75 + 0.45 * ta; k *= 1.0 - 0.40 * smoothstep(0.50, 0.72, co); }
		float fen = step(0.02, UV2.y); ALBEDO = mix(k, vec3(0.05, 0.06, 0.07), fen * (1.0 - nuit)); ROUGHNESS = mix(ROUGHNESS, 0.12, fen); NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * normalize(on + dn), 0.0)).xyz);
	}
	if (style == 2 || style == 5) EMISSION = vec3(0.0);
	vec3 e = mix(COLOR.rgb, teinte_lueur.rgb, teinte_lueur.a);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = e * UV2.y * (style > 0 ? nuit * 1.7 : lueur * 0.35 + nuit * 1.6) + vec3(1.0, 0.45, 0.14) * f * emprise * 0.8;
}
