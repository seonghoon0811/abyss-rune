shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 땅에 누운 깃대 그림자: UV.x = 발밑에서 끝까지, UV.y = 폭. 끝 쪽에 찢긴 깃발이 너울거린다.
uniform float hot = 0.0;
uniform float shift = 0.0;

float edge(float d, float soft) {
	return 1.0 - smoothstep(-soft, soft, d);
}

float shape(vec2 uv, float t, float grow) {
	float y = uv.y - 0.30;
	float soft = mix(0.012, 0.045, uv.x);
	float pole = edge(abs(y) - 0.016 - grow, soft) * step(0.05, uv.x);
	float along = (uv.x - 0.56) / 0.38;
	float wave = 0.05 * sin(y * 9.0 - t * 2.6 + shift) * smoothstep(0.0, 0.3, y);
	float torn = 0.06 * sin(along * 21.0 + shift) + 0.04 * sin(along * 47.0);
	float cloth = edge(abs(along - 0.5 + wave * 1.6) - 0.5 - grow, soft * 2.0) * edge(y - 0.52 - torn - wave - grow, soft) * edge(-y - grow, soft);
	return max(pole, cloth);
}

void fragment() {
	float s = shape(UV, TIME, 0.0);
	float rim = max(shape(UV, TIME, 0.03) - s, 0.0);
	float ends = smoothstep(0.02, 0.12, UV.x) * (1.0 - smoothstep(0.93, 1.0, UV.x));
	ALBEDO = mix(vec3(0.012, 0.012, 0.018), vec3(0.82, 0.88, 0.96), clamp(rim * hot * 1.6, 0.0, 1.0));
	ALPHA = (s * mix(0.62, 0.82, hot) + rim * hot * 0.75) * ends;
}
