// 보스 팔·무기가 지나간 자국(g1.3.373): 끝날 쪽이 밝고 안쪽·꼬리로 갈수록 결 따라 찢어진다.
// UV.x = 나이(0 지금 → 1 꼬리), UV.y = 0 안쪽 → 1 끝. COLOR = 색(a = 그때의 빠르기).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float n = texture(noise_tex, vec2(age * 0.9 - TIME * 0.6, UV.y * 1.6)).g;
	float rim = exp(-pow(abs((1.0 - UV.y) / 0.07), 2.0)) * pow(abs(1.0 - age), 2.2);
	float body = smoothstep(0.0, 0.95, UV.y) * pow(abs(1.0 - age), 1.3) * smoothstep(age * 0.75, age * 0.75 + 0.35, n);
	ALBEDO = (vec3(1.0, 0.96, 0.9) * rim * 2.6 + COLOR.rgb * (body * 1.25 + rim * 1.4)) * COLOR.a * smoothstep(0.0, 0.12, age);
}
