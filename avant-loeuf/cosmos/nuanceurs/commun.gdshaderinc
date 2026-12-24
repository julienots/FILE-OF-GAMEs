// Partagé par tous les nuanceurs du cosmos : couleurs, quaternions, repères d'astre, plan lointain.
vec3 lin(vec3 c) { return c * (c * (c * .305306011 + .682171111) + .012522878); }              // sRGB vers linéaire, sans pow
vec3 tourne(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
vec3 est(vec3 n) { return normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-5, 0.0, 0.0)); }              // vers l'est d'un astre, en son repère
vec3 releve(vec3 n, vec2 pente) { vec3 e = est(n); return normalize(n - e * pente.x - cross(n, e) * pente.y); }
vec3 autour_y(vec3 p, float a) { float c = cos(a), s = sin(a); return vec3(c * p.x + s * p.z, p.y, c * p.z - s * p.x); }
vec3 autour(vec3 p, vec3 a, float t) { float c = cos(t); return p * c + cross(a, p) * sin(t) + a * dot(a, p) * (1.0 - c); }
float hasard(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
// Braise : du rouge sombre au jaune d'oeuf puis au blanc, x de 0 à 1
vec3 braise(float x) { return vec3(2.6, .62, .06) * x * x + vec3(.55, .012, .0) * x + vec3(1.2, 1.35, .62) * x * x * x * x; }
// Lecture d'un cube avec un niveau calculé ici : les dérivées automatiques sautent aux arêtes du cube sur certains pilotes et y tracent un pointillé.
float niveau(vec3 d) { vec3 x = dFdx(d), y = dFdy(d); return .5 * log2(max(dot(x, x), 1e-12)) * .5 + .5 * log2(max(dot(y, y), 1e-12)) * .5; }
vec3 lis(samplerCube c, vec3 d, float n) { return textureLod(c, d, max(n + log2(float(textureSize(c, 0).x)) - 1.0, 0.0)).rgb; }
