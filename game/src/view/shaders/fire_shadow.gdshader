// 불빛 그림자 판(g1.3.86, 성훈 님 12-20 05:46 「모닥불 쐬는 인간을 보면 그림자도 없음」): 불 곁 사람 발밑에서
// 불 반대쪽으로 길게 눕는 부드러운 그림자. 진짜 불 그림자는 고급 그리기에서 가까운 큰 불 몇 개만 켜지므로
// (웹 0 · 중 1 · 상 3), 그 불이 그림자를 안 드리울 때만 MapView.tick_npcs가 이 판을 보인다.
// 검은색을 투명도로 섞어 바닥을 어둡게(곱하기 blend_mul은 웹 그리기에서 판 전체가 네모로 어두워져 보통 섞기로).
// 판 UV: x = 가로(몸 폭), y = 0 발밑 → 1 먼 끝.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float strength = 0.5;

void fragment() {
	float t = UV.y;
	float x = (UV.x * 2.0 - 1.0) / mix(0.75, 1.0, t);   // 발밑은 좁게, 멀수록 살짝 넓게(점광원 그림자)
	float y = t * 2.0 - 1.0;
	float r = length(vec2(x, y));
	float a = (1.0 - smoothstep(0.5, 1.0, r)) * mix(1.0, 0.3, t) * strength;
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
