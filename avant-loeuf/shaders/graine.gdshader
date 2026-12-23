shader_type spatial;
// La graine noire : laque sombre, veines qui battent.
uniform float pouls = 0.0;
varying vec3 vp;
void vertex() { vp = VERTEX * 60.0; VERTEX *= 1.0 + .06 * pouls * (.6 + .4 * sin(vp.y * 2.0)); }
void fragment() {
	float a = atan(vp.z, vp.x); float v = abs(sin(a * 3.0 + sin(vp.y * 2.6) * .9)); float f = smoothstep(.16, .0, v) * smoothstep(1.4, .2, abs(vp.y));
	ALBEDO = vec3(.010, .007, .009); ROUGHNESS = .20; METALLIC = .1; SPECULAR = .8;
	EMISSION = vec3(1.0, .045, .02) * f * (.25 + 2.6 * pouls) + vec3(.35, .01, .02) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * (.3 + pouls);
}
