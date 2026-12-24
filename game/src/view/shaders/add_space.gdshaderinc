// 더하기 섞기(blend_add) 결과를 그리기 방식에 맞춤(g1.3.57).
// 웹(Compatibility)은 화면 색 공간(sRGB)에서 더하고, 고급 그리기(Forward+)는 빛 공간(선형)에서 더한 뒤 sRGB로 바꾼다.
// 그래서 웹 기준으로 맞춘 작은 값(0.05~0.3)이 Forward+에서는 몇 배 밝게 보였다(주인공 외곽 빛이 몸 전체를 하얗게 덮음 — g1.3.57 첫 캡처).
// Forward+에서는 밝기(가장 큰 채널)만 sRGB → 선형으로 바꿔 더한다. 채널마다 바꾸면 금빛이 주황으로 쏠려서(룬 칼날) 색 비율은 그대로 둔다.
// 1을 넘는 값은 곧게 이어 늘린다.
vec3 add_space(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	float m = max(max(c.r, c.g), c.b);
	if (m <= 0.0) {
		return vec3(0.0);
	}
	float lin = m <= 1.0 ? pow(abs(m), 2.2) : 1.0 + (m - 1.0) * 2.2;
	return c * (lin / m);
#endif
}

// 거꾸로: 고급 그리기(Forward+) 기준으로 맞춘 새 이펙트(g1.3.58~, 이펙트 기준서 v1)를 웹(Compatibility)에서도 비슷한 밝기로.
vec3 fx_space(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float m = max(max(c.r, c.g), c.b);
	if (m <= 0.0) {
		return vec3(0.0);
	}
	float s = m <= 1.0 ? pow(abs(m), 1.0 / 2.2) : 1.0 + (m - 1.0) / 2.2;
	return c * (s / m);
#else
	return c;
#endif
}

// 밝은 바닥 위에 얹는 빛(빛 웅덩이처럼 이미 불빛을 받는 자리): 검은 바탕 기준인 add_space(2.2제곱)는 너무 어둡게 깎는다.
// 바탕이 sRGB 0.2~0.3일 때 웹과 같은 밝기가 되는 지수 ≈ 1.3(g1.3.57 등불 밑 밝기 비교: 웹 p90 75 → Forward+ 56).
vec3 add_space_lit(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	float m = max(max(c.r, c.g), c.b);
	if (m <= 0.0) {
		return vec3(0.0);
	}
	float lin = m <= 1.0 ? pow(abs(m), 1.3) : 1.0 + (m - 1.0) * 1.3;
	return c * (lin / m);
#endif
}
