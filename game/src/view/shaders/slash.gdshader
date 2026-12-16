// 칼 궤적 부채꼴(평타 1~3타·처형 베기·룬 칼날) — 빛 겹(이펙트 기준서 v1 §2-2 L2). 연기 꼬리는 next_pass(trail_smoke.gdshader mode 1).
// 부채꼴 띠 메시: UV.x = 휘두른 순서 0→1, UV.y = 안쪽 0 → 바깥(칼끝·검압 끝) 1. head(0→1.6)가 지금 칼끝.
// 옛 판(g1.3.21~53): 결 줄무늬가 고르게 박힌 호박빛 초승달 → "코딩으로 그림 만들어 붙인 것 같다"(성훈 님 12-16 18:00).
// g1.3.59 첫 시도(꽉 찬 주황 초승달 + 호 전체 흰 테두리)도 Forward+ 캡처에서 '붙인 그림'으로 보였다 → 이번 판:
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
	float u = UV.x;
	float v = UV.y;
	float behind = head - u;
	if (behind < -0.012) {
		discard;
	}
	float k = clamp(1.0 - behind / tail, 0.0, 1.0);          // 앞 끝 1 → 꼬리 끝 0
	k *= smoothstep(-0.012, 0.012, behind);
	float ga = 1.0 - k;
	// 잡음 G = 가로로 길게 늘어난 결 → 호를 따라 도는 섬유. 두 겹을 다른 굵기로.
	float fib = texture(noise_tex, vec2(u * 0.8 - TIME * 0.45, v * 2.3)).g;
	float fib2 = texture(noise_tex, vec2(u * 1.6 + 0.37, v * 4.3 + 0.21)).g;
	float br = texture(noise_tex, vec2(u * 2.2 - TIME * 0.6, v * 0.7)).r;
	float tipv = 0.965 - (br - 0.5) * 0.1 * ga;
	float rad = pow(clamp(v / tipv, 0.0, 1.0), 2.6) * smoothstep(tipv + 0.012, tipv - 0.05, v);
	float strands = smoothstep(0.42, 0.8, fib) * 0.8 + smoothstep(0.55, 0.9, fib2) * 0.55;
	float thr = ga * 0.9;
	float erode = smoothstep(thr, thr + 0.25, br * 0.55 + fib * 0.45 + k * 0.2);
	float b = rad * (0.05 + strands) * erode * pow(k, 1.6) * body;
	// 앞 끝 백열: 지금 칼이 지나는 자리만(호 전체 흰 테두리 X)
	float front = exp(-behind * behind / 0.0014) * smoothstep(0.3, 0.95, v) * smoothstep(tipv + 0.012, tipv - 0.02, v);
	float rim = smoothstep(tipv - 0.05, tipv - 0.012, v) * smoothstep(tipv + 0.012, tipv - 0.004, v) * pow(k, 5.0) * (0.5 + 0.5 * fib);
	vec3 hot = mix(edge.rgb, core.rgb, 0.7);
	vec3 col = edge.rgb * b * 1.2 + hot * (rim * 0.7 + front * 0.45);
	ALBEDO = fx_space(col * fade * power * 0.42);
}
