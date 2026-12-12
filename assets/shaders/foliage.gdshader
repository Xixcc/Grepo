shader_type spatial;
// Leaves: gentle wind sway (stronger higher up) + soft light wrap so canopies look fuller.
uniform vec4 albedo : source_color = vec4(0.3, 0.65, 0.3, 1.0);
uniform float sway = 0.06;
uniform float height_ref = 4.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(wp.y / height_ref, 0.0, 1.5);
	float t = TIME * 1.3 + wp.x * 0.15 + wp.z * 0.12;
	VERTEX.x += sin(t) * sway * h;
	VERTEX.z += cos(t * 0.8) * sway * 0.7 * h;
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = fract(sin(dot(floor(wp * 1.7), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	ALBEDO = albedo.rgb * (0.9 + 0.18 * n);
	ROUGHNESS = 0.85;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// soft wrap lighting so canopies stay bright and readable, two gentle bands
	float band = smoothstep(-0.35, 0.0, ndl) * 0.65 + smoothstep(0.35, 0.55, ndl) * 0.35;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	DIFFUSE_LIGHT += rim * 0.25 * LIGHT_COLOR * vec3(1.0, 1.0, 0.7) / PI;
}
