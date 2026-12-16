// 정수 해시(g1.3.37): 셰이더 잡음의 격자 점마다 0~1 값.
// 예전 fract(sin(dot(p, k)) * 43758.5453)은 sin 결과를 4만 배로 키워 끝자리만 쓰는데, 내장 그래픽(Intel·ANGLE D3D11)
// 번역기는 i + vec2(1, 0) 같은 식을 다시 묶어 계산해 같은 격자 점이 이웃 칸에서 다른 값이 나왔다 →
// 칸 경계가 끊겨 체력·룬빛 구슬이 네모 도트로 깨지고, 위로 흐르는 불꽃이 칸마다 튀어 '프레임이 깨진' 듯 보였다
// (성훈 님 회사 PC 12-16). 정수 곱·비트 섞기는 어느 GPU에서나 똑같이 계산된다.
uint hash_u(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

// 격자 점(소수부는 버림) → 0~1
float hash21(vec2 p) {
	ivec2 i = ivec2(floor(p));
	uint h = hash_u(uint(i.x) * 1597334677u ^ hash_u(uint(i.y) + 0x9e3779b9u));
	return float(h >> 8u) * (1.0 / 16777216.0);
}

float hash11(float n) {
	return float(hash_u(uint(int(floor(n))) + 0x68bc21ebu) >> 8u) * (1.0 / 16777216.0);
}
