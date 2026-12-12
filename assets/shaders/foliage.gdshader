shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Tree crowns. Two uses: alpha-tested leaf cards (use_tex) and the solid inner volume.
// Wind sway grows with height, cards flutter a little, light shines through (BACKLIGHT).
// air_health (global, 1 = clean air, 0 = toxic) turns the leaves dry and brown.
global uniform float air_health;
uniform vec4 albedo : source_color = vec4(0.3, 0.65, 0.3, 1.0);
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool use_tex = false;
uniform float sway = 0.06;
uniform float height_ref = 4.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(wp.y / height_ref, 0.0, 1.5);
	float t = TIME * 1.3 + wp.x * 0.15 + wp.z * 0.12;
	VERTEX.x += sin(t) * sway * h;
	VERTEX.z += cos(t * 0.8) * sway * 0.7 * h;
	if (use_tex) {
		float f = sin(TIME * 4.0 + wp.x * 3.1 + wp.y * 2.3) * 0.025 * h;
		VERTEX += NORMAL * f;
	}
}

void fragment() {
	vec3 c = albedo.rgb * COLOR.rgb;
	if (use_tex) {
		vec4 t = texture(leaf_tex, UV);
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		ALPHA_ANTIALIASING_EDGE = 0.3;
		c *= mix(0.55, 1.2, t.r);
	} else {
		c *= 0.8;
	}
	float lum = dot(c, vec3(0.33));
	vec3 dry = vec3(lum * 1.25, lum * 1.0, lum * 0.55);
	c = mix(dry, c, clamp(air_health * 1.2, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.55;
}
