shader_type sky;
// Painted sky: warm gradient, soft sun with glow, drifting fbm clouds.
// smog (0..1) chokes it to a flat yellow-grey when the oxygen is low.
uniform vec3 top_color : source_color = vec3(0.3, 0.55, 0.92);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.83, 0.66);
uniform vec3 ground_color : source_color = vec3(0.42, 0.45, 0.35);
uniform vec3 smog_color : source_color = vec3(0.62, 0.6, 0.45);
uniform float cloud_cover = 0.42;
uniform float smog = 0.0;

vec2 grad(vec2 p) {
	float a = fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453) * 6.2831853;
	return vec2(cos(a), sin(a));
}
// gradient noise in [0,1], smoother than value noise (no blocky cells)
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f);
	float b = dot(grad(i + vec2(1, 0)), f - vec2(1, 0));
	float c = dot(grad(i + vec2(0, 1)), f - vec2(0, 1));
	float d = dot(grad(i + vec2(1, 1)), f - vec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.75 + 0.5;
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	mat2 rot = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	for (int i = 0; i < 6; i++) { v += a * noise(p); p = rot * p * 2.02 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.45));
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-h * 5.0, 0.0, 1.0));
	}
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sun = LIGHT0_COLOR * (smoothstep(0.9993, 0.9996, sd) * 12.0 + pow(sd, 10.0) * 0.35 + pow(sd, 120.0) * 0.6);
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		vec2 uv = d.xz / (h + 0.22) * 0.9 + vec2(TIME * 0.006, TIME * 0.002);
		vec2 warp = vec2(fbm(uv * 0.6 + 3.0), fbm(uv * 0.6 + 8.0)) - 0.5;
		float n = fbm(uv + warp * 0.8);
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.18, n);
		vec3 lit = vec3(1.0, 0.97, 0.93) + LIGHT0_COLOR * pow(sd, 6.0) * 0.6;
		vec3 shade = mix(vec3(0.72, 0.76, 0.86), horizon_color, 0.25);
		vec3 cc = mix(shade, lit, smoothstep(0.35, 0.8, n));
		float fade = smoothstep(0.0, 0.18, h);
		col = mix(col, cc, c * fade);
		sun *= 1.0 - c * fade * 0.9;
	}
	col += sun * (1.0 - smog);
	col = mix(col, smog_color * (0.75 + 0.25 * clamp(h + 0.3, 0.0, 1.0)), smog);
	COLOR = col;
}
