shader_type spatial;
// Props (houses, fences, machines...). Physically lit, with a greyscale detail texture
// (bark, planks, tiles...) projected in world space so any primitive mesh works, and the same
// texture used as a bump map so wood grain, tiles and stones catch the light.
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 1.0;
uniform float detail_strength = 0.0;
uniform float bump = 1.0;
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform float normal_strength = 1.0;
// Merged static props (StaticBatcher) carry their sRGB colour per vertex instead.
uniform bool vertex_albedo = false;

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
	vec3 base = albedo.rgb;
	if (vertex_albedo) {
		// same sRGB -> linear conversion Godot applies to source_color uniforms
		vec3 c = COLOR.rgb;
		base = mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	}
	ALBEDO = base * mix(1.0, d * 1.15, detail_strength);
	ROUGHNESS = mix(roughness, 1.0, (1.0 - d) * 0.3 * detail_strength);
	METALLIC = metallic;
	if (use_normal) {
		// triplanar normal mapping (whiteout blend) in world space
		vec3 wn = normalize(wnorm);
		vec3 tx = texture(normal_tex, wpos.zy * detail_scale).rgb * 2.0 - 1.0;
		vec3 ty = texture(normal_tex, wpos.xz * detail_scale).rgb * 2.0 - 1.0;
		vec3 tz = texture(normal_tex, wpos.xy * detail_scale).rgb * 2.0 - 1.0;
		tx = vec3(tx.xy + wn.zy, abs(tx.z) * wn.x);
		ty = vec3(ty.xy + wn.xz, abs(ty.z) * wn.y);
		tz = vec3(tz.xy + wn.xy, abs(tz.z) * wn.z);
		vec3 world_n = normalize(tx.zyx * n.x + ty.xzy * n.y + tz.xyz * n.z);
		world_n = normalize(mix(wn, world_n, normal_strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	} else {
		// screen-space bump mapping from the detail texture (surface gradient method)
		float h = d * detail_strength * bump * 0.04;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
}
