// 돌에 판 룬 자국(g1.3.547). 예전엔 홈 바닥이 끝에서 끝까지 같은 밝기로 빛나 돌 위에 네온 선을 그은 것처럼 보였다
// (성훈 님 12-23 「대충 선 찍 긋고 네온사인 효과」). 이제 홈은 먼지가 앉은 거친 바닥이고, 박혀 있던 룬 알갱이가 군데군데만 남아
// 그 알갱이 속에서만 빛이 난다. 자리마다 산 정도가 달라 글자 셋에 둘은 식어 있다. 자리는 세계 좌표로 정해 늘 같다.
#include "res://src/view/shaders/hash.gdshaderinc"

uniform vec4 body : source_color = vec4(0.13, 0.12, 0.115, 1.0);   // 홈에 앉은 먼지
uniform vec4 glow : source_color = vec4(1.0, 0.48, 0.15, 1.0);
uniform float energy = 1.0;
uniform float alive = 0.36;      // 아직 타는 자리의 몫(0~1)

varying vec3 carve_at;

float carve_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 돌려주는 값 = 색(xyz)과 빛의 세기(w)
vec4 carve(vec3 at) {
	vec2 p = at.xz + at.y * vec2(0.71, 1.13);
	float spot = smoothstep(1.0 - alive, 1.0 - alive * 0.55, carve_noise(p * 0.8 + 31.0) * 0.75 + carve_noise(p * 1.9 + 7.0) * 0.25 + 0.12);
	float left = smoothstep(0.34, 0.72, carve_noise(p * 9.0));                 // 알갱이가 남은 데와 빠진 데
	vec2 q = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * p * 34.0;
	float grain = hash21(q + vec2(carve_noise(q * 1.7), carve_noise(q * 1.7 + 19.0)) * 1.9);   // 3cm쯤 되는 모난 알갱이(칸이 반듯하면 화소처럼 보인다)
	vec3 dust = body.rgb * (0.75 + 0.5 * grain);
	vec3 dead = mix(dust, glow.rgb * 0.16 + body.rgb * 0.5, left * step(0.35, grain));
	float hot = spot * left * grain * grain * (0.82 + 0.18 * sin(TIME * 0.9 + p.x * 1.7 + p.y));
	return vec4(dead, hot);
}
