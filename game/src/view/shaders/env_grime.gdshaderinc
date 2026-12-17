// 아랫단 때(g1.3.79, 성훈 님 「건물이 찰흙 같다」): 땅에 닿는 세운 면의 아래 ~0.7m를 흙이 튄 것처럼 어둡게.
// 세계 높이(땅 y = 0)로 화소마다 — 꼭짓점이 적은 상자 모델은 꼭짓점 색으로 그릴 수 없다.
// 질감 밝기로 경계를 흔들어 곧은 띠가 안 보이게. grime = 0이면 꺼짐(사진 모델·바닥).
uniform float grime = 0.0;
varying vec3 g_wpos;
varying vec3 g_wnrm;
// vertex()에서: g_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; g_wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
// (varying은 사용자 함수 안에서 쓸 수 없다)

float grime_factor(float tex_lum) {
	if (grime <= 0.0) {
		return 1.0;
	}
	float side = 1.0 - abs(normalize(g_wnrm).y);
	float h = g_wpos.y + (tex_lum - 0.35) * 0.5;
	float g = mix(0.55, 1.0, smoothstep(0.0, 0.75, h));
	return mix(1.0, g, side * grime);
}
