shader_type spatial;
// Spruce needles (scripts/conifer.gd): alpha-scissored frond cards.
render_mode diffuse_burley, cull_disabled, specular_schlick_ggx;
global uniform float ocean_time;
global uniform float storm_amount;
uniform sampler2D frond_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.25;
uniform float alpha_cut = 0.5;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = ocean_time;
	float h = max(VERTEX.y, 0.0);
	float w = sin(t * 1.3 + wpos.x * 0.15 + wpos.z * 0.11) * 0.6 + sin(t * 2.7 + wpos.x * 0.4) * 0.25;
	float gust = 0.35 + storm_amount * 1.6;
	float amt = sway * gust * h * h * 0.012;
	VERTEX.x += w * amt;
	VERTEX.z += w * amt * 0.5;
	// branch tips flutter up and down (UV2.x = 0 at the trunk .. 1 at the tip)
	float tip = UV2.x * UV2.x;
	VERTEX.y += sin(t * (3.1 + UV2.y * 1.7) + UV2.y * 40.0 + wpos.x * 0.3) * 0.05 * tip * gust;
}

void fragment() {
	vec4 tx = texture(frond_tex, UV);
	// keep the needle coverage when the texture is minified: mipmaps average alpha down and a fixed
	// threshold would make distant trees thin out and vanish (scale alpha by the mip level)
	vec2 dd = max(abs(dFdx(UV)), abs(dFdy(UV))) * vec2(512.0, 256.0);
	float mip = max(log2(max(dd.x, dd.y)), 0.0);
	float a = tx.a * (1.0 + mip * 0.3);
	// COLOR = vertex AO (grey) x instance tint
	vec3 c = tx.rgb * (0.25 + 0.85 * COLOR.rgb);
	ALBEDO = c;
	ROUGHNESS = 0.82;
	SPECULAR = 0.05;
	BACKLIGHT = c * 0.45;
	// plain discard: ALPHA_SCISSOR_THRESHOLD gave NaN-black trees in some light set-ups (mobile renderer)
	if (a < alpha_cut) {
		discard;
	}
}
