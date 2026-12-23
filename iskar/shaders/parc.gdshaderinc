// Squares : mêmes îlots que Monde._ville. 1 sur la pelouse, 0 sur les allées et ailleurs.
float parc(vec2 x){
	float r0 = length(x); if (r0 < 80.0) return step(24.5, r0) * step(r0, 37.5) * step(4.0, min(abs(x.x), abs(x.y))) * step(1.6, abs(abs(x.x) - abs(x.y)) * 0.707); // pelouses de la place
	vec2 k = floor(x / 80.0); vec2 c = (k + 0.5) * 80.0; float d = length(c); if (d > 325.0 || d < 100.0) return 0.0; float r = k.x * 7.0 + k.y * 13.0; if (abs(r - 11.0 * floor(r / 11.0 + 0.5)) > 0.1) return 0.0;
	vec2 e = x - c; float m = max(abs(e.x), abs(e.y)); float a = min(abs(e.x - e.y), abs(e.x + e.y)) * 0.707; float l = length(e); return step(m, 27.0) * step(1.5, a) * step(5.5, l) * step(1.4, abs(l - 17.0)); }
