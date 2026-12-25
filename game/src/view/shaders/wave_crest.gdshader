shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, diffuse_burley, specular_schlick_ggx;
// 녹물 물마루와 지나간 젖은 자리. flat_len > 0 = 바닥에 깔린 젖은 자리.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.30, 0.19, 0.095);
uniform float flat_len = 0.0;
uniform float reach = 1.0;
uniform float fade = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, at.xz * 0.55 + vec2(TIME * 0.4, 0.0)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 1.3 + at.x * 0.2, UV.y * 0.7 - TIME * 1.6)).g;
	if (flat_len > 0.0) {
		float along = UV.y;
		float side = 1.0 - abs(UV.x - 0.5) * 2.0;
		float edge = smoothstep(0.02, 0.24, side + (n - 0.5) * 0.35);
		float front = 1.0 - smoothstep(reach - 0.05, reach, along);
		float foam = smoothstep(0.62, 0.78, n2 * 0.6 + n * 0.5) * smoothstep(0.4, 1.0, fade);
		ALBEDO = mix(tint * 0.30, tint * 1.0 + 0.05, foam * 0.45);
		ROUGHNESS = 0.12;
		SPECULAR = 0.6;
		ALPHA = edge * front * smoothstep(0.0, 0.7, fade) * mix(0.62, 0.85, foam);
	} else {
		float up = UV.y;
		float lip = smoothstep(0.40, 0.54, up) * (1.0 - smoothstep(0.70, 0.86, up));
		float back = smoothstep(0.0, 0.28, up);
		// 등에는 물살 줄기, 마루에만 거품
		float streak = texture(noise_tex, vec2(UV.x * 2.6 + at.x * 0.13, UV.y * 0.45 - TIME * 0.7)).r;
		float fine = texture(noise_tex, vec2(UV.x * 3.4 + at.x * 0.37, UV.y * 2.2 + TIME * 1.1)).g;
		float foam = clamp(lip * smoothstep(0.40, 0.66, fine) + smoothstep(0.52, 0.74, streak) * 0.45 * back * (1.0 - smoothstep(0.7, 0.9, up)), 0.0, 1.0);
		float side = 1.0 - abs(UV.x - 0.5) * 2.0;
		vec3 deep = tint * (0.45 + 0.35 * streak);
		ALBEDO = mix(deep, vec3(0.50, 0.42, 0.31), foam * 0.85);
		ROUGHNESS = mix(0.08, 0.7, foam);
		SPECULAR = 0.7;
		EMISSION = tint * 0.10 * lip;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n - 0.5) * 0.9, 0.0, (streak - 0.5) * 0.9, 0.0)).xyz);
		ALPHA = fade * back * smoothstep(0.0, 0.22, side + (n - 0.5) * 0.25) * mix(0.80, 0.95, foam) * (1.0 - lip * (1.0 - smoothstep(0.24, 0.40, fine)) * 0.85);
	}
}
