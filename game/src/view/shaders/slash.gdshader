// 칼 궤적(대검 베기): 부채꼴 띠 메시(UV.x = 휘두른 순서 0→1, UV.y = 안쪽 0 → 칼끝 1)에 덧그리기.
// head(0→1.6)가 지금 칼끝: 칼끝 바로 뒤는 두껍고 밝으며, 꼬리로 갈수록 바깥 가장자리로 얇아지는 초승달.
// 바깥 가장자리 한 줄이 가장 밝다(칼날이 지나간 선). 색은 잿불 흰빛 → 호박색(아트 규칙: 붉은 #d8344c는 적 공격 전용).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float head = 0.0;
uniform float fade = 1.0;
uniform float tail = 0.6;
uniform vec4 core : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.55, 0.22, 1.0);
uniform float power = 1.5;
uniform float body = 0.34;   // 칼날이 쓸고 간 면(띠)의 세기 — 처형 베기처럼 묵직한 휩쓸기는 크게

#include "res://src/view/shaders/hash.gdshaderinc"

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float behind = head - u;
	if (behind < -0.015) {
		discard;
	}
	float k = clamp(1.0 - behind / tail, 0.0, 1.0);          // 칼끝 1 → 꼬리 끝 0
	k *= smoothstep(-0.015, 0.01, behind);
	// g1.3.21: 두껍고 고른 주황 띠('바나나')로 보이던 것 → 얇은 칼날 선 + 결이 보이는 잔상(칼끝 쪽만 두껍게).
	float w = mix(0.04, 0.46, k * k);                           // 띠 두께(칼끝 쪽 두껍게)
	float inner = 1.0 - w;
	float band = smoothstep(inner, inner + w * 0.85, v) * smoothstep(1.0, 0.95, v);
	float line = smoothstep(0.915, 0.968, v) * smoothstep(1.0, 0.976, v);
	float streak = 0.4 + 0.6 * hash11(floor(v * 58.0));           // 휘두른 결(잔상 줄무늬)
	float heat = smoothstep(inner + w * 0.45, 0.97, v);         // 안쪽 호박색 → 칼날 쪽 흰빛
	float a = (band * body * streak + line * 1.1) * k * fade;
	vec3 c = mix(edge.rgb, core.rgb, clamp(heat * k * 1.1 + line * 0.6, 0.0, 1.0));
	ALBEDO = c * a * power;
}
