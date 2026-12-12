shader_type spatial;
// Stylised "toon" look for props: soft two-step lighting, a warm rim light and a greyscale
// detail texture (bark, planks, tiles...) projected in world space so any primitive mesh works.
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 1.0;
uniform float detail_strength = 0.0;
uniform float rim_strength = 0.25;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	n = pow(n, vec3(4.0));
	n /= (n.x + n.y + n.z);
	float dx = texture(detail, wpos.zy * detail_scale).r;
	float dy = texture(detail, wpos.xz * detail_scale).r;
	float dz = texture(detail, wpos.xy * detail_scale).r;
	float d = dx * n.x + dy * n.y + dz * n.z;
	ALBEDO = albedo.rgb * mix(1.0, d * 1.15, detail_strength);
	ROUGHNESS = 0.9;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.05, 0.1, ndl) * 0.7 + smoothstep(0.45, 0.6, ndl) * 0.3;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += rim * rim_strength * smoothstep(0.0, 0.3, ndl + 0.3) * LIGHT_COLOR / PI;
}
