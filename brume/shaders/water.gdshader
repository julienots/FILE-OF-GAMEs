shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

global uniform float ocean_time;
global uniform mat4 boat_inv_xform;

uniform vec4 wave_a[6]; // dir.x, dir.y, amplitude, k
uniform vec4 wave_b[6]; // omega, Q, phase, unused

uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

uniform vec3 deep_color : source_color = vec3(0.012, 0.055, 0.075);
uniform vec3 body_color : source_color = vec3(0.03, 0.16, 0.18);
uniform vec3 scatter_color : source_color = vec3(0.06, 0.42, 0.38);
uniform vec3 shallow_tint : source_color = vec3(0.55, 0.78, 0.72);
uniform float detail_strength = 0.55;
uniform float use_refraction = 1.0;
uniform float boat_mask = 1.0;

varying vec3 wpos;
varying vec3 gnorm;
varying float crest;
varying float wheight;

void gerstner(vec2 p, float dist, out vec3 disp, out vec3 nrm, out float jac) {
	disp = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float j = 1.0;
	for (int i = 0; i < 6; i++) {
		vec4 a = wave_a[i];
		vec4 b = wave_b[i];
		float lambda = 6.2831853 / a.w;
		float fade = 1.0 - smoothstep(lambda * 9.0, lambda * 22.0, dist);
		float amp = a.z * fade;
		float th = a.w * dot(a.xy, p) - b.x * ocean_time + b.z;
		float s = sin(th);
		float c = cos(th);
		float qa = b.y * amp;
		disp.x += qa * a.x * c;
		disp.z += qa * a.y * c;
		disp.y += amp * s;
		float wa = a.w * amp;
		n.x -= a.x * wa * c;
		n.z -= a.y * wa * c;
		n.y -= b.y * wa * s;
		j -= b.y * wa * s;
	}
	nrm = n;
	jac = j;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(world.xz - CAMERA_POSITION_WORLD.xz);
	vec3 d; vec3 n; float j;
	if (dot(UV2, UV2) > 0.0) {
		// LOD seam vertex: average neighbours so it lies exactly on the coarse edge.
		vec3 d1; vec3 n1; float j1; vec3 d2; vec3 n2; float j2;
		gerstner(world.xz + UV2, dist, d1, n1, j1);
		gerstner(world.xz - UV2, dist, d2, n2, j2);
		d = 0.5 * (d1 + d2); n = 0.5 * (n1 + n2); j = 0.5 * (j1 + j2);
	} else {
		gerstner(world.xz, dist, d, n, j);
	}
	VERTEX += d;
	wpos = world + d;
	gnorm = normalize(n);
	crest = clamp(1.0 - j, 0.0, 1.0);
	wheight = d.y;
}

float hull_half_width(float z) {
	if (z > 0.2) {
		float t = clamp((z - 0.2) / 2.5, 0.0, 1.0);
		return 0.95 * pow(max(1.0 - t * t, 0.0), 0.6);
	}
	float t = clamp((0.2 - z) / 2.7, 0.0, 1.0);
	return 0.95 - 0.2 * t * t;
}

void fragment() {
	if (boat_mask > 0.5) {
		vec3 bl = (boat_inv_xform * vec4(wpos, 1.0)).xyz;
		if (bl.z > -2.45 && bl.z < 2.65 && abs(bl.x) < hull_half_width(bl.z) - 0.06 && bl.y < 0.5) {
			discard;
		}
	}
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);

	// Detail normals: two layers, scroll speeds chosen to loop exactly every 600 s.
	vec2 uv1 = wpos.xz * 0.045 + vec2(ocean_time * (6.0 / 600.0), ocean_time * (2.0 / 600.0));
	vec2 uv2 = wpos.xz * 0.11 + vec2(-ocean_time * (5.0 / 600.0), ocean_time * (11.0 / 600.0));
	vec2 uv3 = wpos.xz * 0.013 + vec2(ocean_time * (1.0 / 600.0), -ocean_time * (2.0 / 600.0));
	vec3 na = texture(normal_a, uv1).xyz * 2.0 - 1.0;
	vec3 nb = texture(normal_b, uv2).xyz * 2.0 - 1.0;
	vec3 nc = texture(normal_a, uv3).xyz * 2.0 - 1.0;
	float dfade = 1.0 - smoothstep(30.0, 260.0, cam_dist);
	float ds = detail_strength * (0.7 + storm_amount * 0.9);
	vec2 dn = (na.xy * 0.6 + nb.xy * 0.4) * ds * (0.25 + 0.75 * dfade) + nc.xy * 0.35;
	vec3 N = normalize(gnorm + vec3(dn.x, 0.0, dn.y));
	if (dot(N, V) < 0.02) {
		N = normalize(N + V * (0.02 - dot(N, V)));
	}

	vec3 L = normalize(sun_dir);
	float sun_up = clamp(L.y * 4.0, 0.0, 1.0);
	float day_light = mix(1.0, 0.13, night_amount) * (1.0 - storm_amount * 0.45);

	// Fresnel (Schlick, water F0 = 0.02)
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float F = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	F = mix(F, min(F, 0.75), 0.5);

	vec3 R = reflect(-V, N);
	R.y = abs(R.y) * 0.9 + 0.02;
	vec3 refl = atmo_sky(normalize(R));

	// Specular sun glint: sharp + broad lobe
	float rl = max(dot(R, L), 0.0);
	float spec = pow(rl, 900.0) * 28.0 + pow(rl, 90.0) * 0.9;
	spec *= sun_up * (1.0 - storm_amount * 0.9);
	vec3 spec_col = sun_color.rgb * spec;

	// Water body + subsurface scattering through crests
	float lambert = clamp(dot(N, L) * 0.5 + 0.5, 0.0, 1.0);
	vec3 body = mix(deep_color, body_color, 0.35 + 0.35 * lambert) * day_light;
	float sss = pow(clamp(dot(V, -L + N * 0.3), 0.0, 1.0), 3.0);
	sss *= clamp(wheight * 0.6 + 0.35, 0.0, 1.4) * (0.4 + 0.6 * crest);
	body += scatter_color * sss * sun_color.rgb * 0.75 * sun_up;
	body += scatter_color * clamp(wheight, 0.0, 2.0) * 0.06 * day_light;

	// Depth-aware refraction (shallow water shows the seabed)
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	float scene_z = -up.z / up.w;
	float water_z = -VERTEX.z;
	float thick = max(scene_z - water_z, 0.0);
	vec3 under = body;
	float shore = 0.0;
	if (use_refraction > 0.5 && thick < 60.0) {
		vec2 ruv = SCREEN_UV + N.xz * 0.025 * clamp(thick * 0.5, 0.0, 1.0);
		float d2 = texture(depth_tex, ruv).r;
		vec4 up2 = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, d2, 1.0);
		if (-up2.z / up2.w < water_z) {
			ruv = SCREEN_UV;
		}
		vec3 seabed = textureLod(screen_tex, ruv, 0.0).rgb;
		float vdepth = thick * max(V.y, 0.15);
		vec3 ext = exp(-vec3(0.45, 0.11, 0.09) * thick * 1.2);
		under = mix(body, seabed * ext * shallow_tint + body * 0.25, exp(-vdepth * 0.28));
		shore = 1.0 - smoothstep(0.0, 1.4, vdepth);
	}
	vec3 col = mix(under, refl * mix(1.0, 0.35, night_amount), F) + spec_col;

	// Foam: crests, storms, shoreline
	float fn = texture(foam_tex, wpos.xz * 0.19 + vec2(ocean_time * (3.0 / 600.0), 0.0)).r;
	float fn2 = texture(foam_tex, wpos.xz * 0.052 - vec2(0.0, ocean_time * (2.0 / 600.0))).r;
	float crest_foam = smoothstep(0.42 - storm_amount * 0.2, 0.85, crest + fn2 * 0.25) * smoothstep(0.35, 0.75, fn);
	float shore_foam = shore * smoothstep(0.25, 0.7, fn * 0.7 + fn2 * 0.5 + sin(thick * 6.0 - ocean_time * 1.7) * 0.15);
	float foam = clamp(crest_foam * (0.55 + storm_amount * 0.8) + shore_foam, 0.0, 1.0);
	vec3 foam_col = vec3(0.92, 0.95, 0.96) * (sun_color.rgb * clamp(dot(N, L), 0.2, 1.0) * 0.6 + sky_top.rgb * 0.4 + 0.25) * day_light;
	col = mix(col, foam_col, foam * 0.92);

	ALBEDO = col;
	ALPHA = 1.0;
}
