shader_type sky;
// Champ ultra-profond de Hubble et nébuleuses. eteint 0..1 : le noir gagne par vagues, d'un bord du ciel à l'autre.
uniform samplerCube champ : filter_linear_mipmap; uniform float eteint = 0.0; uniform float force = 1.0;
void sky() { vec3 d = EYEDIR; vec3 c = texture(champ, d).rgb; float l = max(c.r, max(c.g, c.b)); float v = dot(d, vec3(.36, .48, .8)) * .5 + .5; float m = smoothstep(v * .55 + .02, v * .55 + .40, eteint * 1.02 + .10 * l * step(.001, eteint) * (1.0 - eteint)); COLOR = c * c * (1.0 + 2.2 * l) * force * (1.0 - m) * vec3(.95, .97, 1.08); }
