shader_type spatial;
// Ground: soft world-space colour variation, worn dirt patches and a fine bumpy surface,
// so the lawn isn't a flat green sheet. Also used by the hills around the play area.
global uniform float air_health;
uniform vec4 base_color : source_color = vec4(0.4, 0.6, 0.26, 1.0);
uniform vec4 alt_color : source_color = vec4(0.32, 0.52, 0.22, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.5, 0.42, 0.3, 1.0);
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dirt_amount = 0.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = noise(p * 0.15) * 0.6 + noise(p * 0.6) * 0.3 + noise(p * 3.0) * 0.1;
	vec3 c = mix(base_color.rgb, alt_color.rgb, n);
	float dirt = smoothstep(0.55, 0.85, noise(p * 0.08 + 7.0)) * (1.2 - air_health) + dirt_amount;
	float d = texture(detail, p * 0.12).r * 0.6 + texture(detail, p * 0.45).r * 0.4;
	c = mix(c, dirt_color.rgb * (0.8 + 0.3 * d), clamp(dirt, 0.0, 1.0));
	c *= 0.75 + 0.35 * d;
	float lum = dot(c, vec3(0.33));
	vec3 dry = vec3(lum * 1.2, lum * 1.05, lum * 0.65);
	ALBEDO = mix(dry, c, air_health);
	ROUGHNESS = 0.95;
	float h = d * 0.03;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
