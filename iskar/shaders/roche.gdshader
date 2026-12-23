shader_type spatial;
// Rochers : pierre photographique projetée selon les trois axes, mousse, sable ou neige sur le dessus selon l'endroit (COLOR d'instance : r neige, g sable, b mousse).
uniform sampler2DArray matieres : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec3 nw;
varying vec4 li;
varying float oc;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nw = normalize(MODEL_NORMAL_MATRIX * NORMAL); li = INSTANCE_CUSTOM; oc = COLOR.a; }
void fragment(){
	vec3 b = pow(abs(nw), vec3(5.0)); b /= b.x + b.y + b.z; vec3 q = w / 3.1; vec3 g = w * 0.13;
	vec4 a = texture(matieres, vec3(q.zy, 2.0)) * b.x + texture(matieres, vec3(q.xz, 2.0)) * b.y + texture(matieres, vec3(q.xy, 2.0)) * b.z;
	vec3 r = texture(reliefs, vec3(q.zy, 2.0)).rgb * b.x + texture(reliefs, vec3(q.xz, 2.0)).rgb * b.y + texture(reliefs, vec3(q.xy, 2.0)).rgb * b.z; float n = texture(bruit, g.xz + g.y).r;
	vec3 c = a.rgb * mix(vec3(0.80, 0.90, 1.08), vec3(1.05, 0.95, 0.82), li.g) * (0.66 + 0.55 * n) * (0.85 + 0.3 * li.a); float ht = smoothstep(0.25, 0.75, nw.y + (n - 0.5) * 0.9 + (r.b - 0.5) * 0.3);
	c = mix(c, vec3(0.055, 0.075, 0.022) * (0.7 + 0.8 * n), ht * li.b * 0.85); c = mix(c, vec3(0.36, 0.29, 0.18), smoothstep(0.55, 0.9, nw.y + n * 0.3) * li.g * 0.7); c = mix(c, vec3(0.72, 0.76, 0.82), smoothstep(0.35, 0.6, nw.y + (n - 0.5) * 0.5) * li.r);
	vec3 d = vec3(r.xy - 0.5, 0.0); NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nw + vec3(d.x, d.y * 0.4, d.y) * 1.5), 0.0)).xyz); ALBEDO = c * mix(0.45, 1.0, oc); ROUGHNESS = mix(0.92, 0.7, li.r); SPECULAR = 0.3; AO = mix(0.6, 1.0, r.b);
}
