shader_type spatial;
render_mode cull_disabled;
// Grass blades from a MultiMesh: tip sways in the wind, darker at the root.
uniform vec4 root_color : source_color = vec4(0.24, 0.45, 0.18, 1.0);
uniform vec4 tip_color : source_color = vec4(0.58, 0.8, 0.36, 1.0);
uniform float health = 1.0; // 1 = lush, 0 = dry grey (follows oxygen)

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float tip = UV.y;
	float t = TIME * 1.8 + wp.x * 0.3 + wp.z * 0.25;
	VERTEX.x += sin(t) * 0.12 * tip;
	VERTEX.z += cos(t * 0.7) * 0.08 * tip;
	COLOR = vec4(tip, 0.0, 0.0, 1.0);
}

void fragment() {
	vec3 c = mix(root_color.rgb, tip_color.rgb, COLOR.r);
	vec3 dry = vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.85);
	ALBEDO = mix(dry, c, health);
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.3, 0.4, 0.15) * health;
}
