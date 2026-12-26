// 보스 팔·무기가 지나간 자국(g1.3.373): 끝날 쪽이 밝고 안쪽은 비고, 지나간 쪽으로 늘어난 가는 실 여럿이 꼬리에서 끊긴다(g1.3.563: 날 전체를 채우면 매끈한 초승달 판으로 보였다).
// UV.x = 나이(0 지금 → 1 꼬리), UV.y = 0 안쪽 → 1 끝. COLOR = 색(a = 그때의 빠르기).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float cool = 1.0 - age;
	float n = texture(noise_tex, vec2(age * 0.35 - TIME * 0.5, v * 2.9)).g;
	float n2 = texture(noise_tex, vec2(age * 0.8 - TIME * 0.9 + 0.37, v * 7.0 + 0.21)).g;
	float out_part = smoothstep(0.42, 0.96, v);
	float open = mix(0.72, 0.42, out_part) + age * 0.3;
	float strand = smoothstep(open, open + 0.14, n * 0.6 + n2 * 0.4) * out_part;
	float rim = exp(-pow(abs((1.0 - v) / 0.035), 2.0)) * smoothstep(0.25 + age * 0.5, 0.55 + age * 0.5, n2 * 0.6 + n * 0.5) * cool * cool;
	ALBEDO = (vec3(1.0, 0.96, 0.9) * rim * 1.4 + COLOR.rgb * (strand * cool * 1.2 + rim * 1.4)) * COLOR.a * smoothstep(0.0, 0.1, age);
}
