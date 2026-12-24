// 검기 파동(g1.3.53, g1.3.64 다시): 납작한 초승달 띠(UV.x = 호 따라 0→1, UV.y = 안 0 → 바깥 1).
// g1.3.64 — 이펙트 기준서 v1 §1 「그림을 붙인 듯한 매끈한 띠」 대신 '달궈진 칼 바람':
//   · 바깥 날 = 흰 금빛 가는 선(가장 뜨거움) → 안쪽으로 호박 → 짙은 잿불 주황으로 식는 열 기울기(흑체 식음과 같은 순서)
//   · 뒤로 끌리는 결 = 흐르는 잡음(trail_noise)을 호 방향으로 늘여 칼바람이 찢어진 듯 — 칸마다 튀는 해시 줄무늬는 뺐다
//   · 양 끝은 가늘고 흩어지며, 시간이 지나며(fade) 안쪽부터 갈라져 사라진다
// 적 공격 색 #d8344c는 쓰지 않는다(아트 규칙 — 플레이어 이펙트는 호박·주황·금).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"   // g1.3.57: Forward+ 선형 더하기 보정

uniform vec4 core : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.56, 0.2, 1.0);
uniform vec4 ember : source_color = vec4(0.62, 0.2, 0.05, 1.0);
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float ends = pow(abs(sin(3.14159 * u)), 0.7);
	// 결: 호 방향으로 늘인 잡음이 안쪽(뒤)으로 흐른다 — 두 겹(굵은 결 + 가는 결)
	vec2 q = vec2(u * 1.6 + seed, v * 0.35 + TIME * 1.9);
	float n1 = texture(noise_tex, q).r;
	float n2 = texture(noise_tex, vec2(u * 4.3 - seed * 0.7, v * 0.9 + TIME * 3.1)).r;
	// trail_noise는 대비가 낮다(0.36~0.62에 80%) → 0~1로 넓혀 쓴다
	float grain = clamp((n1 * 0.65 + n2 * 0.35 - 0.49) * 3.6 + 0.5, 0.0, 1.0);
	// 바깥 날(가장 뜨거움): 끝으로 갈수록 가늘다
	float line = smoothstep(0.9, 0.965, v) * smoothstep(1.0, 0.975, v) * ends;
	// 뒤로 끌리는 열 띠: 날 바로 뒤는 빽빽하게(결로 밝기만 출렁), 더 안쪽은 결이 끊겨 갈래로 흩어진다.
	// fade가 줄면 문턱이 올라 안쪽부터 갈라져 사라진다(g1.3.64 캡처: 끊긴 결만 두면 고급 그래픽에서 날 선만 남았다)
	float near = smoothstep(0.58, 0.95, v) * smoothstep(1.0, 0.94, v) * ends;
	float w = 0.25 + 0.6 * ends;
	float tail = smoothstep(1.0 - w, 0.9, v) * smoothstep(1.0, 0.93, v) * ends;
	float thresh = mix(0.62, 0.25, smoothstep(0.4, 0.95, v)) + (1.0 - fade) * 0.35;
	float wisp = smoothstep(thresh, thresh + 0.18, grain) * tail;
	// 열 기울기: 1 = 흰 금, 0.5 = 호박, 0 = 잿불
	float heat = clamp(line * 1.2 + near * (0.35 + 0.45 * grain) + wisp * 0.15, 0.0, 1.0);
	vec3 col = heat > 0.5 ? mix(edge.rgb, core.rgb, (heat - 0.5) * 2.0) : mix(ember.rgb, edge.rgb, heat * 2.0);
	float a = (near * (0.55 + 0.8 * grain) + wisp * 0.6 + line * 1.4) * fade;
	ALBEDO = add_space(col * a);
}
