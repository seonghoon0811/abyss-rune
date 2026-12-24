// 칼 궤적 부채꼴(평타 1~3타·처형 베기·룬 칼날) — 빛 겹(이펙트 기준서 v1 §2-2 L2). 연기 꼬리는 next_pass(trail_smoke.gdshader mode 1).
// 부채꼴 띠 메시: UV.x = 휘두른 순서 0→1, UV.y = 안쪽 0 → 바깥(칼끝·검압 끝) 1. head(0→1.6)가 지금 칼끝.
// 옛 판(g1.3.21~53): 결 줄무늬가 고르게 박힌 호박빛 초승달 → "코딩으로 그림 만들어 붙인 것 같다"(성훈 님 12-16 18:00).
// g1.3.58 첫 시도(꽉 찬 주황 초승달 + 호 전체 흰 테두리)도 Forward+ 캡처에서 '붙인 그림'으로 보였다 → 이번 판:
//   몸 = 호를 따라 길게 늘어난 잡음 결(섬유) 몇 가닥 — 면이 아니라 '바람에 쓸린 결'. 바깥이 가장 진하고 안으로 빨리 옅어짐.
//   앞 끝 = 지금 칼이 있는 자리만 짧게 백열(라이엇 VFX 규칙: 앞 끝이 가장 밝아야 빨라 보임). 바깥 테두리 선도 앞쪽에서만.
//   나이 = 뒤로 갈수록 잡음 문턱이 올라가 가닥으로 부서지며 사라지고, 연기 겹이 이어받는다.
// 색: 백열 → 잿불 주황(심연 적색 #d8344c는 적 공격 전용).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float head = 0.0;
uniform float fade = 1.0;
uniform float tail = 0.6;
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.5, 0.16, 1.0);
uniform float power = 1.5;
uniform float body = 0.34;   // 쓸고 간 결의 세기 — 처형 베기처럼 묵직한 휩쓸기는 크게
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	// g1.3.130(성훈 님 12-21 「아직도 짜쳐」 — 참고작 POE2 초승달 베기·로아 베기 꽃잎과 나란히 놓고 찾은 차이):
	//   옛 판 = 두툼한 호박빛 부채꼴 한 장(밝기 1 아래 → 빛 번짐 없음, 밝은 땅 위에서 '종이 부채').
	//   새 판 = 초승달: 바깥 테두리에 아주 얇고 아주 밝은 흰 핵(HDR, 빛 번짐) + 안쪽으로 빨리 옅어지는 색 몸 +
	//           나란한 잔상 줄 둘(속도선) + 앞 끝 백열. 몸 두께는 칼끝 바로 뒤가 가장 두껍고 꼬리로 가며 가늘어진다.
	float u = UV.x;
	float v = UV.y;
	float behind = head - u;
	if (behind < -0.01) {
		discard;
	}
	float k = clamp(1.0 - behind / tail, 0.0, 1.0);
	k *= smoothstep(-0.01, 0.01, behind);
	float ga = 1.0 - k;
	float n1 = texture(noise_tex, vec2(u * 0.7 - TIME * 0.4, v * 8.0)).g;      // 호를 따라 길게 늘어난 결(속도선)
	float n2 = texture(noise_tex, vec2(u * 2.0 - TIME * 0.7, v * 1.3)).r;
	float outer = 0.975 - (n2 - 0.5) * 0.03 * ga;
	float d = outer - v;                                                          // 바깥 테두리에서 안쪽으로 거리(0~1)
	if (d < -0.03) {
		discard;
	}
	float th = 0.42 * pow(abs(k), 0.7) * smoothstep(0.0, 0.05, behind + 0.01) + 0.02; // 초승달 두께
	float ib = clamp(d / th, 0.0, 1.0);
	float rim = exp(-pow(abs(d / 0.011), 2.0)) * pow(abs(k), 0.6);                         // 얇은 흰 핵
	float bodyc = pow(abs(1.0 - ib), 2.4) * step(d, th) * smoothstep(-0.02, 0.0, d);
	float streak = 0.3 + 0.7 * smoothstep(0.35, 0.85, n1);
	float erode = smoothstep(ga * 0.85, ga * 0.85 + 0.2, n2 * 0.6 + n1 * 0.4 + k * 0.25);
	float body_m = bodyc * streak * erode * pow(abs(k), 1.3) * body * 2.4;
	float echo = (exp(-pow(abs((ib - 0.42) / 0.035), 2.0)) * 0.55 + exp(-pow(abs((ib - 0.75) / 0.03), 2.0)) * 0.3) * step(d, th) * pow(abs(k), 1.8) * smoothstep(0.3, 0.7, n1);
	float front = exp(-behind * behind / 0.0012) * smoothstep(0.35, 0.95, v) * smoothstep(outer + 0.02, outer - 0.02, v);
	vec3 white = vec3(1.0, 0.97, 0.9);
	vec3 col = white * (rim * 4.5 + front * 3.0) + edge.rgb * (body_m * 1.3 + echo * 1.2) + mix(edge.rgb, white, 0.5) * rim * 0.8;
	ALBEDO = fx_space(col * fade * power * 0.42);
}
