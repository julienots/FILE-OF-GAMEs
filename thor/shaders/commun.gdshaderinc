global uniform vec3 flash_dir; global uniform vec3 flash_col; global uniform float mouille; global uniform float temps; global uniform vec4 vent; global uniform vec4 aura_pos; global uniform vec3 aura_col; global uniform float neige_alt; global uniform float lum;
// lumière des éclairs et halo du héros : vraie direction, sans coût de lumière supplémentaire
vec3 foudre(vec3 alb, vec3 n, vec3 wp) {
	vec3 e = flash_col * (0.16 + 0.84 * max(dot(n, flash_dir), 0.0)); vec3 v = aura_pos.xyz - wp; float d2 = dot(v, v); float r = aura_pos.w; float a = max(0.0, 1.0 - d2 / (r * r)); 
	e += aura_col * a * a * (0.25 + 0.75 * max(dot(n, v) * inversesqrt(max(d2, 0.01)), 0.0)); return alb * e;
}
float h11(float x) { return fract(sin(x * 127.1) * 43758.5453); }
vec2 h12(float x) { return fract(sin(vec2(x * 127.1, x * 311.7)) * 43758.5453); }
vec3 h13(float x) { return fract(sin(vec3(x * 127.1, x * 311.7, x * 74.7)) * 43758.5453); }
