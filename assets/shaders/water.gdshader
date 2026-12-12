shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Fountain / pond water: animated ripples, sky reflections, a little see-through.
global uniform float air_health;
uniform vec4 shallow : source_color = vec4(0.35, 0.65, 0.7, 1.0);
uniform vec4 murky : source_color = vec4(0.42, 0.4, 0.25, 1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float wave(vec2 p, float t) {
	return sin(p.x * 3.1 + t * 1.7) * 0.5 + sin(p.y * 2.7 - t * 1.3) * 0.5 + sin((p.x + p.y) * 4.3 + t * 2.1) * 0.25;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float e = 0.05;
	float h = wave(p, t);
	vec3 n = normalize(vec3(-(wave(p + vec2(e, 0.0), t) - h) / e * 0.04, 1.0, -(wave(p + vec2(0.0, e), t) - h) / e * 0.04));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(murky.rgb, shallow.rgb, air_health);
	ROUGHNESS = 0.05;
	METALLIC = 0.1;
	SPECULAR = 0.8;
	ALPHA = 0.82;
}
