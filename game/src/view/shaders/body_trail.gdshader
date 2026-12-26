// 보스 팔·무기가 지나간 자국(g1.3.373): 끝날 쪽이 짙고 안쪽은 비며, 꼬리로 갈수록 흩어지는 바람결(g1.3.563: 날 전체를 채우면 매끈한 초승달 판으로 보였다).
// UV.x = 나이(0 지금 → 1 꼬리), UV.y = 0 안쪽 → 1 끝. COLOR = 색(a = 그때의 빠르기).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float cool = 1.0 - age;
	// 결이 지나간 쪽으로만 길면 붓으로 그은 흰 줄로 보였다(g1.3.954) → 짧게 끊기는 바람결 두 겹
	float n = texture(noise_tex, vec2(age * 1.1 - TIME * 0.5, v * 1.7)).g;
	float n2 = texture(noise_tex, vec2(age * 2.3 - TIME * 0.9 + 0.37, v * 3.6 + 0.21)).g;
	float out_part = smoothstep(0.30, 0.85, v) * smoothstep(1.0, 0.86, v);
	float open = 0.40 + age * 0.30;
	float strand = smoothstep(open, open + 0.34, n * 0.6 + n2 * 0.4) * out_part;
	float haze = out_part * 0.16;
	ALBEDO = COLOR.rgb * (strand * 0.85 + haze) * cool * COLOR.a * smoothstep(0.0, 0.12, age);
}
