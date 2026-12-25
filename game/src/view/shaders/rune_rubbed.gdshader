// 탁본해서 깨어난 비석의 새김(g1.3.767). 홈 깊은 곳은 흰빛 도는 금색으로 달아 있고 가장자리로 갈수록 주황으로 식으며,
// 큰 껍질 몇 조각이 녹은 돌 위에 굳어 떠 있다. 전에는 붉은 바탕에 검은 점이 고르게 박혀 무당벌레 등처럼 읽혔고, 빨강은 적의 공격 예고와 겹쳤다.
// 달아오르는 세기는 꼭짓점 색의 투명도 칸에 들어 있다(stele_kit: 깊은 골 0, 돌 1). 제곱으로 줄여 골만 밝고 얕은 끝은 돌로 남는다. 빛깔 단계 = 룬 그림과 같은 값(rune_kit.py FIRE)
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/hash.gdshaderinc"

uniform float energy = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float blot(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 fire(float t) {
	vec3 c = mix(vec3(0.36, 0.1, 0.02), vec3(0.8, 0.24, 0.03), smoothstep(0.0, 0.3, t));
	c = mix(c, vec3(1.0, 0.34, 0.045), smoothstep(0.25, 0.5, t));
	c = mix(c, vec3(1.0, 0.62, 0.2), smoothstep(0.45, 0.75, t));
	return mix(c, vec3(1.0, 0.88, 0.62), smoothstep(0.72, 1.0, t));
}

void fragment() {
	vec2 p = at.xz * vec2(1.0, 0.8) + at.y * vec2(0.71, 1.13);
	float deep = (1.0 - COLOR.a) * (1.0 - COLOR.a);
	float slow = blot(p * 3.1 + TIME * 0.05);
	float t = clamp(deep * (0.78 + 0.3 * slow), 0.0, 1.0);
	float lit = smoothstep(0.04, 0.3, deep);
	float skin = blot(p * 6.5 + 3.7) * 0.7 + blot(p * 17.0) * 0.3;            // 15cm쯤 되는 껍질 덩어리
	float crust = smoothstep(0.62, 0.7, skin);
	float seam = smoothstep(0.54, 0.64, skin) * (1.0 - crust);                 // 껍질 가장자리는 덜 달았다
	t *= 1.0 - 0.35 * seam;
	ALBEDO = mix(vec3(0.22, 0.2, 0.18) * COLOR.rgb, mix(vec3(0.05, 0.03, 0.02), vec3(0.075, 0.062, 0.055), crust), lit);
	ROUGHNESS = mix(0.6, 0.92, crust);
	SPECULAR = 0.3;
	EMISSION = fire(t) * mix(0.3 + 1.1 * t, 0.04, crust) * lit * energy;
}
