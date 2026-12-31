// Water surface shader body, shared by water.gdshader (full) and water_lite.gdshader (no screen copy).

#include "res://shaders/common.gdshaderinc"

global uniform float ocean_time;
global uniform mat4 boat_inv_xform;
global uniform float boat_speed;
global uniform float boat_throttle;

uniform vec4 wave_a[6]; // dir.x, dir.y, amplitude, k
uniform vec4 wave_b[6]; // omega, Q, phase, unused

uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
// R: fine bubble network, G: coarse cells, B: low-frequency patch mask
uniform sampler2D foam_cells : hint_default_black, filter_linear_mipmap, repeat_enable;
#ifndef WATER_LITE
// no mipmaps: the refraction only reads LOD 0, and mip generation of the screen copy is costly on phones
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
#endif
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D cloud_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.45;
uniform vec3 hull_tone : source_color = vec3(0.09, 0.1, 0.11);

uniform vec3 deep_color : source_color = vec3(0.022, 0.075, 0.095);
uniform vec3 body_color : source_color = vec3(0.045, 0.165, 0.19);
uniform vec3 scatter_color : source_color = vec3(0.12, 0.44, 0.42);
uniform vec3 shallow_tint : source_color = vec3(0.55, 0.78, 0.72);
uniform float detail_strength = 0.55;
uniform float use_refraction = 1.0;
uniform float boat_mask = 1.0;
uniform float chop_base_angle = 0.2;
uniform int quality = 1;
uniform int dbg_mode = 0; // debug views: 1 no foam, 2 reflection only, 3 foam only, 4 whitecap trigger/energy/steepness

varying vec3 wpos;
varying vec3 gnorm;
varying float crest;
varying float crest_s; // breaking of the short wind waves only (the 3 shortest Gerstner trains)
varying float wheight;
varying float pool_v; // light pools and gusts are hundreds of metres wide: sampled per vertex
varying float gust_v;
varying float grp_v; // wave-group energy (group_mod), per vertex

// Must match Ocean.group_mod() (scripts/ocean.gd)
float group_mod(vec2 p, float t) {
	float a = sin((p.x * 0.8 + p.y * 0.6) * (6.2831853 / 310.0) - t * (6.2831853 * 3.0 / 600.0));
	float b = sin((p.x * -0.5 + p.y * 0.87) * (6.2831853 / 470.0) - t * (6.2831853 * 5.0 / 600.0) + 1.3);
	return 1.0 + 0.32 * a * b + 0.12 * a;
}

// GPU-only short chop (visual only, a few cm): harmonic numbers keep the 600 s loop exact.
const float CHOP_N[4] = float[](520.0, 610.0, 735.0, 880.0);
const float CHOP_DIR[4] = float[](0.35, -0.9, 1.4, -1.95);
const float CHOP_A[4] = float[](0.035, 0.026, 0.018, 0.012);

void gerstner(vec2 p, float dist, out vec3 disp, out vec3 nrm, out float jac, out float jac_s) {
	disp = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float j = 1.0;
	float js = 0.0;
	float g = group_mod(p, ocean_time);
	for (int i = 0; i < 6; i++) {
		vec4 a = wave_a[i];
		vec4 b = wave_b[i];
		float lambda = 6.2831853 / a.w;
		float fade = 1.0 - smoothstep(lambda * 9.0, lambda * 22.0, dist);
		float amp = a.z * fade * (i < 3 ? g : 1.0);
		float amp_h = a.z * fade; // horizontal shift is not scaled by groups (matches CPU)
		float th = a.w * dot(a.xy, p) - b.x * ocean_time + b.z;
		float s = sin(th);
		float c = cos(th);
		float qa = b.y * amp_h;
		disp.x += qa * a.x * c;
		disp.z += qa * a.y * c;
		disp.y += amp * s;
		float wa = a.w * amp;
		n.x -= a.x * wa * c;
		n.z -= a.y * wa * c;
		n.y -= b.y * a.w * amp_h * s;
		j -= b.y * a.w * amp_h * s;
		if (i >= 3) js += b.y * a.w * amp_h * s;
	}
	float chop_fade = (1.0 - smoothstep(18.0, 45.0, dist)) * (1.0 + storm_amount * 1.5);
	if (chop_fade > 0.0) {
		float base_ang = chop_base_angle;
		for (int i = 0; i < 4; i++) {
			float w = 6.2831853 * CHOP_N[i] / 600.0;
			float k = w * w / 9.81;
			float ang = base_ang + CHOP_DIR[i];
			vec2 dir = vec2(cos(ang), sin(ang));
			float amp = CHOP_A[i] * chop_fade;
			float th = k * dot(dir, p) - w * ocean_time + float(i) * 1.7;
			float s = sin(th);
			float c = cos(th);
			float q = 0.4 / (k * max(amp, 0.0001) * 10.0);
			disp.x += q * amp * dir.x * c;
			disp.z += q * amp * dir.y * c;
			disp.y += amp * s;
			n.x -= dir.x * k * amp * c;
			n.z -= dir.y * k * amp * c;
		}
	}
	nrm = n;
	jac = j;
	jac_s = js;
}

// cheap hash for rain ripples
vec2 hash22(vec2 p) {
	p = mod(p, 256.0);
	vec3 a = fract(p.xyx * vec3(123.34, 234.34, 345.65));
	a += dot(a, a + 34.45);
	return fract(vec2(a.x * a.y, a.y * a.z));
}

vec2 rain_ripples(vec2 p, float t) {
	vec2 acc = vec2(0.0);
	for (int layer = 0; layer < 1; layer++) {
		vec2 q = p * (layer == 0 ? 1.6 : 2.3) + float(layer) * 17.0;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		for (int oy = -1; oy <= 1; oy++) {
			for (int ox = -1; ox <= 1; ox++) {
				vec2 o = vec2(float(ox), float(oy));
				vec2 h = hash22(cell + o);
				vec2 center = o + h;
				float life = fract(t * 1.3 + h.x * 7.0);
				vec2 d = f - center;
				float r = length(d);
				float ring = r - life * 0.9;
				float wave = sin(ring * 40.0) * exp(-ring * ring * 300.0) * (1.0 - life) * (1.0 - life);
				acc += (r > 0.0001 ? d / r : vec2(0.0)) * wave;
			}
		}
	}
	return acc;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(world.xz - CAMERA_POSITION_WORLD.xz);
	vec3 d; vec3 n; float j; float js;
	if (dot(UV2, UV2) > 0.0) {
		// LOD seam vertex: average neighbours so it lies exactly on the coarse edge.
		vec3 d1; vec3 n1; float j1; float js1; vec3 d2; vec3 n2; float j2; float js2;
		gerstner(world.xz + UV2, dist, d1, n1, j1, js1);
		gerstner(world.xz - UV2, dist, d2, n2, j2, js2);
		d = 0.5 * (d1 + d2); n = 0.5 * (n1 + n2); j = 0.5 * (j1 + j2); js = 0.5 * (js1 + js2);
	} else {
		gerstner(world.xz, dist, d, n, j, js);
	}
	VERTEX += d;
	wpos = world + d;
	gnorm = normalize(n);
	crest = clamp(1.0 - j, 0.0, 1.0);
	crest_s = clamp(js, 0.0, 1.0);
	grp_v = group_mod(world.xz, ocean_time);
	wheight = d.y;
	pool_v = light_pool(cloud_tex, wpos.xz, ocean_time);
	vec2 wdv = normalize(wave_a[0].xy);
	vec2 pwv = vec2(dot(wpos.xz, wdv), dot(wpos.xz, vec2(-wdv.y, wdv.x)));
	gust_v = textureLod(foam_tex, pwv * vec2(0.0031, 0.0047) + vec2(-ocean_time * (3.0 / 600.0), 0.0), 2.0).b;
}

// Organic foam: b is an equalised density map (uniform 0..1), so the covered fraction equals c.
// Soft edges and a grey body: thin foam is translucent, only the thick heart is white.
float lace(float c, float b) {
	float e = b - (1.0 - c);
	return smoothstep(-0.05, 0.3, e) * smoothstep(0.0, 0.1, c);
}

vec2 slope_of(vec4 t) {
	vec3 n = t.xyz * 2.0 - 1.0;
	return n.xy / max(n.z, 0.35);
}

float hull_half_width(float z) {
	if (z > 0.2) {
		float t = clamp((z - 0.2) / 2.5, 0.0, 1.0);
		return 0.95 * pow(max(1.0 - t * t, 0.0), 0.6);
	}
	float t = clamp((0.2 - z) / 2.7, 0.0, 1.0);
	return 0.95 - 0.2 * t * t;
}

// matches boat.gd keel_y / sheer_y / _section_point
float hull_bottom_y(float x, float z, float w) {
	float k = -0.55 + 0.62 * smoothstep(1.3, 2.65, z) + 0.1 * smoothstep(1.5, 2.45, -z);
	float b = smoothstep(0.4, 2.65, z);
	float sh = 0.5 + 0.2 * b * b + 0.04 * smoothstep(1.6, 2.45, -z);
	float t = asin(clamp(abs(x) / max(w, 0.01), 0.0, 1.0)) * (2.0 / PI);
	return k + (sh - k) * pow(1.0 - cos(t * PI * 0.5), 1.15);
}

// 1 when a ray from the water point p (hull space) meets the boat: a tapering box, soft at the rim.
float hull_hit(vec3 p, vec3 d, float top) {
	float dl = max(length(d.xz), 1e-4);
	d /= dl;
	// closest approach to the hull axis segment (z -2.3 .. 2.2) in plan
	float t = clamp(-(p.x * d.x + (p.z - clamp(p.z + d.z * 1.5, -2.3, 2.2)) * d.z), 0.0, 9.0);
	vec3 q = p + d * t;
	float side = abs(q.x) - 0.92 * (1.0 - 0.55 * smoothstep(0.6, 2.6, q.z));
	float ends = abs(q.z + 0.05) - 2.35;
	float up = q.y - top;
	return (1.0 - smoothstep(-0.12, 0.3, side)) * (1.0 - smoothstep(-0.7, 0.5, ends)) * (1.0 - smoothstep(-0.5, 0.35, up));
}

void fragment() {
	vec3 bl = (boat_inv_xform * vec4(wpos, 1.0)).xyz;
	if (boat_mask > 0.5) {
		float hw = hull_half_width(bl.z) - 0.06;
		if (bl.z > -2.45 && bl.z < 2.65 && abs(bl.x) < hw && bl.y < 0.5) {
			// only cut the water that is actually inside the hull (above its bottom planking):
			// when the bow lifts clear of the sea, the water beneath it must stay visible
			if (bl.y > hull_bottom_y(bl.x, bl.z, hw + 0.06) - 0.03) {
				discard;
			}
		}
	}
	// distance outside the hull outline (for the bow wave and hull foam)
	float hull_d = 99.0;
	if (bl.z > -5.2 && bl.z < 5.4 && abs(bl.x) < 3.7) {
		float zc = clamp(bl.z, -2.45, 2.65);
		hull_d = max(abs(bl.x) - hull_half_width(zc), 0.0) + max(abs(bl.z - zc), 0.0);
	}
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);

	// Wind sea in the WIND frame: every layer runs down the wind at the speed of its waves, a whole
	// number of tiles per 600 s so the ocean loop stays exact. Two crossed copies of the 40 m map
	// interfere, so the pattern keeps evolving instead of sliding.
	vec2 wd = normalize(wave_a[0].xy);
	mat2 to_wind = mat2(vec2(wd.x, -wd.y), vec2(wd.y, wd.x)); // p -> (along, across)
	vec2 pw = to_wind * wpos.xz;
	mat2 rot25 = mat2(vec2(0.906, 0.423), vec2(-0.423, 0.906));
	vec2 pw2 = rot25 * pw;
	vec4 ta = texture(normal_a, pw * 0.025 + vec2(-ocean_time * (41.0 / 600.0), 0.0), -0.5);
	vec4 tb = texture(normal_a, pw2 * 0.041 + vec2(-ocean_time * (52.0 / 600.0), 0.37), -0.5);
	vec2 sa = slope_of(ta);
	vec2 sb = transpose(rot25) * slope_of(tb);
	// the same waves four times larger carry the far sea, where the 40 m map drops below a pixel
	float far_w = smoothstep(60.0, 420.0, cam_dist);
	vec2 sc = vec2(0.0);
	if (far_w > 0.0) {
		sc = slope_of(texture(normal_a, pw2 * 0.0071 + vec2(-ocean_time * (6.0 / 600.0), 0.61)));
	}
	// Micro facets at constant SCREEN scale: the 6 m map is enlarged by octaves with distance, so
	// there is always sub-pixel sparkle to catch the light, from the bow to the horizon.
	float oct = log2(max(cam_dist, 5.0) / 5.0);
	float o0 = floor(oct);
	float of = oct - o0;
	float s0 = exp2(-o0) / 4.0;
	vec2 pw3 = mat2(vec2(0.966, -0.259), vec2(0.259, 0.966)) * pw;
	vec2 g0 = slope_of(texture(normal_b, pw3 * s0 + vec2(-ocean_time * (90.0 / 600.0), 0.13), -0.6));
	vec2 g1 = slope_of(texture(normal_b, pw3 * s0 * 0.5 + vec2(-ocean_time * (47.0 / 600.0), 0.57), -0.6));
	vec2 sg = mat2(vec2(0.966, 0.259), vec2(-0.259, 0.966)) * mix(g0, g1, of);
	float wind = 0.62 + 0.25 * gloom + storm_amount * 0.45;
	// gusts: darker cat's-paws and smoother slicks drifting over the sea
	float gust = gust_v;
	wind *= 0.72 + 0.56 * gust;
	vec2 dn = (sa * 0.95 + sb * 0.75) * wind * mix(1.0, 0.7, far_w) + sc * wind * far_w * 0.9 + sg * wind * 0.8;
	dn = transpose(to_wind) * dn;
	if (quality > 0 && storm_amount > 0.3 && cam_dist < 45.0) {
		float rain = smoothstep(0.3, 0.8, storm_amount) * (1.0 - smoothstep(20.0, 45.0, cam_dist));
		dn += rain_ripples(wpos.xz, ocean_time) * 0.4 * rain;
	}
	vec3 N = normalize(gnorm / max(gnorm.y, 0.3) + vec3(dn.x, 0.0, dn.y));
	if (dot(N, V) < 0.02) {
		N = normalize(N + V * (0.02 - dot(N, V)));
	}

	vec3 L = normalize(sun_dir);
	float sun_up = clamp(L.y * 4.0, 0.0, 1.0);
	float day_light = mix(1.0, 0.24, night_amount) * (1.0 - gloom * 0.42 - storm_amount * 0.12);
	float pool = pool_v;

	// Fresnel of a rough sea: slopes hidden inside the pixel keep the far water darker than the sky
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float sig = 0.07 + 0.13 * wind * smoothstep(10.0, 500.0, cam_dist);
	float F = 0.02 + 0.98 * pow(1.0 - ndv, 5.0 * exp(-2.69 * sig)) / (1.0 + 22.7 * pow(sig, 1.5));

	vec3 R = reflect(-V, N);
	R.y = abs(R.y) * 0.92 + 0.03 + sig * 0.35;
	R = normalize(R);
	vec3 refl = atmo_sky(R);
	vec4 cr = cloud_layer(cloud_tex, R, ocean_time, cloud_cover, true);
	refl = mix(refl, cr.rgb, cr.a * 0.95);
	refl = mix(refl, fog_color_g.rgb, 1.0 - smoothstep(0.0, 0.16, R.y));

	// The boat in the water: the mirrored ray is tested against the hull, and the sun ray for its shadow
	float boat_sh = 1.0;
	if (abs(bl.x) < 7.0 && abs(bl.z) < 8.0) {
		float hull_d_far = max(abs(bl.x) - 0.9, 0.0) + max(abs(bl.z) - 2.4, 0.0);
		mat3 bi = mat3(boat_inv_xform);
		refl = mix(refl, hull_tone * (sky_horizon.rgb * 0.8 + 0.02), 0.9 * hull_hit(bl, bi * R, 1.35) * (1.0 - smoothstep(0.6, 4.2, hull_d_far)));
		boat_sh = 1.0 - hull_hit(bl, bi * L, 1.0);
	}

	// Sun or moon glitter: GGX lobe on the resolved facets, widened by the hidden ones
	vec3 H = normalize(L + V);
	float ndh = max(dot(N, H), 0.0);
	float rough = 0.115 + sig * 0.85;
	float a2 = rough * rough;
	a2 *= a2;
	a2 = max(a2, 0.00012);
	float dd = ndh * ndh * (a2 - 1.0) + 1.0;
	float D = a2 / (3.14159 * dd * dd);
	float ndl = max(dot(N, L), 0.0);
	float vis = 0.25 / max(ndl * 0.6 + 0.4, 0.2) / max(ndv * 0.6 + 0.4, 0.2);
	float spec = D * vis * ndl * (0.02 + 0.98 * pow(1.0 - max(dot(V, H), 0.0), 5.0));
	spec *= smoothstep(0.0, 0.12, L.y) * pool * boat_sh * (1.0 - storm_amount * 0.35) * 10.0;
	vec3 spec_col = sun_color.rgb * min(spec, 9.0);

	// Water body + light scattered through the crests
	float lambert = clamp(dot(N, L) * 0.5 + 0.5, 0.0, 1.0);
	float lit = mix(0.55, 1.0, pool) * mix(0.75, 1.0, boat_sh);
	vec3 body = mix(deep_color, body_color, 0.3 + 0.4 * lambert) * day_light * lit;
	float sss = pow(clamp(dot(V, -L + N * 0.3), 0.0, 1.0), 3.0);
	sss *= clamp(wheight * 0.6 + 0.35, 0.0, 1.4) * (0.4 + 0.6 * crest);
	body += scatter_color * sss * sun_color.rgb * 0.75 * sun_up * pool * (1.0 - gloom * 0.4);
	body += scatter_color * clamp(wheight, 0.0, 2.0) * 0.06 * day_light;
	body = mix(body, vec3(dot(body, vec3(0.3, 0.55, 0.15))) * vec3(0.82, 1.0, 1.1), gloom * 0.4);

	// Depth-aware refraction (shallow water shows the seabed)
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth_raw = depth_raw * 2.0 - 1.0;
#endif
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	float scene_z = -up.z / up.w;
	float water_z = -VERTEX.z;
	float thick = max(scene_z - water_z, 0.0);
	vec3 under = body;
	float shore = 0.0;
#ifndef WATER_LITE
	if (use_refraction > 0.5 && thick < 60.0) {
		vec2 ruv = SCREEN_UV + N.xz * 0.025 * clamp(thick * 0.5, 0.0, 1.0);
		float d2 = texture(depth_tex, ruv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		d2 = d2 * 2.0 - 1.0;
#endif
		vec4 up2 = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, d2, 1.0);
		if (-up2.z / up2.w < water_z) {
			ruv = SCREEN_UV;
		}
		vec3 seabed = textureLod(screen_tex, ruv, 0.0).rgb;
		float vdepth = thick * max(V.y, 0.15);
		// caustics on the seabed (world position reconstructed from depth)
		if (quality > 0 && vdepth < 8.0) {
			vec3 vpos = up.xyz / up.w;
			vec3 bed = (INV_VIEW_MATRIX * vec4(vpos, 1.0)).xyz;
			vec2 cu = bed.xz * 0.35;
			float c1 = texture(foam_tex, cu + vec2(ocean_time * (7.0 / 600.0), ocean_time * (4.0 / 600.0))).r;
			float c2 = texture(foam_tex, cu * 1.3 - vec2(ocean_time * (5.0 / 600.0), -ocean_time * (6.0 / 600.0))).r;
			float caust = pow(1.0 - abs(c1 - c2), 7.0);
			seabed *= 1.0 + caust * 1.6 * exp(-vdepth * 0.35) * sun_up * day_light;
		}
		vec3 ext = exp(-vec3(0.45, 0.11, 0.09) * thick * 1.2);
		under = mix(body, seabed * ext * shallow_tint + body * 0.25, exp(-vdepth * 0.28));
		shore = 1.0 - smoothstep(0.0, 0.55, vdepth);
	}
#else
	float lite_alpha = 1.0;
	if (thick < 60.0) {
		// Lite: no screen copy. Shallow water is made see-through with alpha blending instead.
		float vdepth = thick * max(V.y, 0.15);
		under = mix(body, mix(body, shallow_tint * day_light * 0.35, 0.5), exp(-vdepth * 0.28));
		lite_alpha = 1.0 - exp(-vdepth * 0.55) * 0.85;
		shore = 1.0 - smoothstep(0.0, 0.55, vdepth);
	}
#endif
	vec3 col = mix(under, refl, F) + spec_col;

	// Foam: crests, storms, shoreline
	float fn = 0.5;
	float fn2 = 0.5;
	// Whitecaps: the steepest crests of the energetic wave groups break. A dense white heart that
	// tears into lace down the back of the wave; scattered on a fresh day, everywhere in a storm.
	float wc_c = 0.0;
	float wc_b = 0.5;
	vec3 wc_dbg = vec3(0.0);
	float wc_fade = 1.0 - smoothstep(260.0, 700.0, cam_dist);
	// height relative to the current sea state: 1 = top of a big crest
	float hrel = clamp(wheight / max(wave_a[0].z * 2.2, 0.1), 0.0, 1.2);
	float steep = crest * 1.2 + hrel * 0.6;
	float gale = smoothstep(0.35, 1.0, storm_amount);
	bool may_break = steep > 0.25 - storm_amount * 0.35 || crest_s > 0.08 - storm_amount * 0.05 || gale > 0.0;
	may_break = may_break && wc_fade > 0.0;
	if (may_break || shore > 0.0) {
		fn = texture(foam_tex, vec2(pw.x * 0.022, pw.y * 0.045) + vec2(-ocean_time * (4.0 / 600.0), 0.0)).g;
		fn2 = texture(foam_tex, wpos.xz * 0.037 - vec2(0.0, ocean_time * (2.0 / 600.0))).b;
	}
	if (may_break) {
		wc_b = texture(foam_cells, pw * vec2(0.075, 0.1) + vec2(-ocean_time * (9.0 / 600.0), 0.0)).r * 0.62
			+ texture(foam_cells, pw2 * 0.23 + vec2(0.5, 0.5 - ocean_time * (6.0 / 600.0))).r * 0.38;
		float energy = mix(0.3 + 0.7 * smoothstep(0.8, 1.2, grp_v), 1.0, storm_amount);
		float trig = smoothstep(0.56 - storm_amount * 0.3, 1.05 - storm_amount * 0.35, steep + (fn2 - 0.5) * 0.55);
		float trig_s = smoothstep(0.15 - storm_amount * 0.05, 0.3 - storm_amount * 0.06, crest_s + (fn2 - 0.5) * 0.16) * 0.6;
		trig = max(trig, trig_s);
		wc_dbg = vec3(trig, energy, steep * 0.5);
		// the hull rides the crest it sits on: no natural whitecap under it (its own foam is below)
		wc_c = trig * energy * (0.45 + 0.55 * fn) * smoothstep(0.4, 2.5, hull_d);
		// aerated, paler water under and around a breaking crest
		col = mix(col, scatter_color * (sun_color.rgb * 0.4 + sky_top.rgb * 0.6) * day_light, clamp(wc_c, 0.0, 1.0) * 0.4);
		// gale: long foam streaks laid down the wind over the whole sea (Beaufort 7+)
		wc_c = max(wc_c, smoothstep(0.62, 1.0, fn) * smoothstep(0.35, 0.8, fn2) * gale * 0.5);
		// far away the lace is below a pixel: use its mean cover
		wc_c = min(wc_c, 0.92);
		wc_c = mix(lace(wc_c, wc_b), wc_c * 0.5, smoothstep(60.0, 260.0, cam_dist)) * wc_fade;
	}
	float shore_foam = shore * smoothstep(0.25, 0.7, fn * 0.7 + fn2 * 0.5 + sin(thick * 6.0 - ocean_time * 1.7) * 0.15);
	float spd = clamp(boat_speed / 8.0, 0.0, 1.0);
	float thr = abs(boat_throttle);
	float hull_foam = 0.0;
	float wash = 0.0;
	float aft = -2.75 - bl.z; // metres behind the propeller
	bool near_boat = hull_d < 3.0 || (aft > -0.4 && aft < 18.0 && abs(bl.x) < 5.0);
	if (near_boat) {
		// Boat-made foam is sampled in WORLD space: it stays where it was churned while the boat moves on.
		vec2 fw = wpos.xz;
		float cell_a = texture(foam_cells, fw * 0.17 + vec2(ocean_time * (2.0 / 600.0), 0.0)).r;
		float cell_b = texture(foam_cells, fw * 0.41 + vec2(0.31, 0.31 - ocean_time * (4.0 / 600.0))).r;
		float patch_n = texture(foam_cells, fw * 0.11).b;
		float bubbles = cell_a * 0.6 + cell_b * 0.4;
		// bow wave and hull lapping: a thin lacy rim at rest, a wide broken bow wave at speed
		float bow = smoothstep(-1.0, 2.6, bl.z);
		float hd = hull_d + (patch_n - 0.5) * 0.3 * spd;
		float hull_band = 1.0 - smoothstep(0.0, 0.14 + 0.85 * spd * bow + 0.25 * spd, hd);
		hull_foam = lace(pow(hull_band, 1.5) * (0.12 + 0.8 * spd * (0.35 + 0.65 * bow)), bubbles);
		// propeller wash: a white aerated boil right behind the outboard that breaks into streaks
		if (aft > -0.4 && aft < 18.0) {
			float boil_len = 1.2 + 2.6 * spd;
			float trail_len = 4.0 + 12.0 * spd;
			float width = 0.28 + max(aft, 0.0) * 0.16;
			float xd = abs(bl.x) + (cell_b - 0.5) * 0.35 + (patch_n - 0.5) * 0.4 * smoothstep(0.0, 4.0, aft);
			float lateral = 1.0 - smoothstep(width * 0.45, width, xd);
			float start = smoothstep(-0.4, 0.15, aft);
			float boil_w = (1.0 - smoothstep(0.0, boil_len, aft)) * start;
			float trail_w = (1.0 - smoothstep(0.0, trail_len, aft)) * start;
			// the boil churns fast; sample a second, quickly moving network there
			float churn = texture(foam_cells, fw * 0.36 + vec2(ocean_time * (60.0 / 600.0), ocean_time * (-40.0 / 600.0))).r;
			float b_mix = mix(bubbles, clamp(churn * 0.7 + cell_b * 0.45, 0.0, 1.0), boil_w);
			float power = smoothstep(0.0, 0.08, thr) * (0.25 + 0.75 * thr);
			float cover = min(lateral * power * (boil_w * 0.5 + trail_w * (0.12 + 0.34 * patch_n)), 0.7);
			wash = lace(cover, b_mix);
			// aerated water: milky turquoise where bubbles are mixed in, even between the white streaks
			float aer = lateral * power * trail_w * (0.55 + 0.45 * boil_w) * clamp(thr * 1.5, 0.0, 1.0);
			vec3 aer_light = sun_color.rgb * (0.25 + 0.45 * sun_up) + sky_top.rgb * 0.55;
			col = mix(col, vec3(0.30, 0.58, 0.56) * aer_light * day_light, aer * 0.5);
		}
	}
	float foam = clamp(wc_c + shore_foam + hull_foam + wash, 0.0, 1.0);
	vec3 foam_col = vec3(0.7, 0.75, 0.77) * (sun_color.rgb * clamp(dot(N, L), 0.15, 1.0) * 0.75 * pool * boat_sh
		+ sky_horizon.rgb * 0.5 + sky_top.rgb * 0.35) * mix(1.0, 0.85, gloom)
		* (0.72 + 0.5 * smoothstep(0.35, 1.0, wc_b * 0.6 + fn * 0.4)); // thin and thick foam are not the same white
	if (dbg_mode == 1) foam = 0.0;
	col = mix(col, foam_col, foam * 0.93);
	if (dbg_mode == 2) col = refl * F;
	if (dbg_mode == 3) col = vec3(foam);
	if (dbg_mode == 4) col = wc_dbg;

	ALBEDO = col;
#ifdef WATER_LITE
	ALPHA = clamp(max(lite_alpha, max(F * 0.8, foam)), 0.0, 1.0);
#else
	ALPHA = 1.0;
#endif
}
