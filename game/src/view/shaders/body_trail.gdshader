// 보스 팔·무기가 지나간 자국(g1.3.373): 끝날 쪽이 짙고 안쪽은 비며, 꼬리로 갈수록 흩어지는 바람결(g1.3.563: 날 전체를 채우면 매끈한 초승달 판으로 보였다).
// UV.x = 나이(0 지금 → 1 꼬리), UV.y = 0 안쪽 → 1 끝. COLOR = 색(a = 그때의 빠르기).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float cool = 1.0 - age;
	// 결이 지나간 쪽으로 이어지면 붓으로 그은 흰 줄로 보였다(g1.3.954·967) → 줄마다 따로 끊기고 뒤로 갈수록 가늘게 스러지는 짧은 바람결
	float haze = smoothstep(0.30, 0.85, v) * smoothstep(1.0, 0.86, v);
	float warp = texture(noise_tex, vec2(age * 1.1 - TIME * 0.5, v * 0.6)).g - 0.5;
	float gust = 0.0;
	for (int i = 0; i < 2; i++) {
		float row = v * (13.0 + 8.0 * float(i)) + warp * 1.6 + float(i) * 3.7;
		float id = floor(row);
		float x = age * (2.2 + 1.6 * fract(sin(id * 12.99) * 43758.5)) - TIME * 1.5 + fract(sin(id * 78.2) * 24634.6) * 9.0;
		float pick = fract(sin(dot(vec2(floor(x), id), vec2(127.1, 311.7))) * 43758.5);
		float u = 1.0 - fract(x);
		float dart = smoothstep(0.0, 0.7, u) * (1.0 - smoothstep(0.86, 1.0, u));
		gust += smoothstep(0.55, 1.0, pick) * dart * (1.0 - smoothstep(0.0, 0.16 + 0.3 * dart, abs(fract(row) - 0.5)));
	}
	ALBEDO = COLOR.rgb * (gust * 0.5 + 0.04) * haze * cool * COLOR.a * smoothstep(0.0, 0.12, age);
}
