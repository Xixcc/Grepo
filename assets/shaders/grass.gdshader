shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Grass blades from a MultiMesh: tip sways in the wind, darker at the root, each tuft a little
// different in colour. air_health (global) dries the lawn out when the oxygen drops.
global uniform float air_health;
uniform vec4 root_color : source_color = vec4(0.2, 0.38, 0.14, 1.0);
uniform vec4 tip_color : source_color = vec4(0.62, 0.82, 0.34, 1.0);
uniform vec4 alt_tip : source_color = vec4(0.66, 0.78, 0.32, 1.0);

varying float var_tone;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float tip = UV.y;
	float gust = sin(TIME * 0.7 + origin.x * 0.05 + origin.z * 0.03) * 0.5 + 0.5;
	float t = TIME * 1.8 + wp.x * 0.3 + wp.z * 0.25;
	VERTEX.x += (sin(t) * 0.1 + gust * 0.08) * tip * tip;
	VERTEX.z += cos(t * 0.7) * 0.07 * tip * tip;
	var_tone = hash(floor(origin.xz * 0.5));
	COLOR = vec4(tip, hash(origin.xz), 0.0, 1.0);
}

void fragment() {
	vec3 tipc = mix(tip_color.rgb, alt_tip.rgb, smoothstep(0.6, 1.0, var_tone) * 0.5);
	vec3 c = mix(root_color.rgb, tipc, COLOR.r) * (0.88 + 0.24 * COLOR.g);
	float lum = dot(c, vec3(0.33));
	vec3 dry = vec3(lum * 1.2, lum * 1.05, lum * 0.6);
	ALBEDO = mix(dry, c, air_health);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.35, 0.45, 0.15) * air_health;
	AO = mix(0.45, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.6;
}
