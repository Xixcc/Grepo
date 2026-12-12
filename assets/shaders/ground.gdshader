shader_type spatial;
// Lawn: soft world-space colour variation so the ground isn't a flat green sheet.
uniform vec4 base_color : source_color = vec4(0.45, 0.66, 0.3, 1.0);
uniform vec4 alt_color : source_color = vec4(0.36, 0.58, 0.26, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.55, 0.48, 0.34, 1.0);
uniform float health = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = noise(wp.xz * 0.15) * 0.6 + noise(wp.xz * 0.6) * 0.3 + noise(wp.xz * 3.0) * 0.1;
	vec3 c = mix(base_color.rgb, alt_color.rgb, n);
	float dirt = smoothstep(0.55, 0.85, noise(wp.xz * 0.08 + 7.0)) * (1.2 - health);
	c = mix(c, dirt_color.rgb, clamp(dirt, 0.0, 1.0));
	vec3 dry = vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.85);
	ALBEDO = mix(dry, c, health);
	ROUGHNESS = 0.95;
}
