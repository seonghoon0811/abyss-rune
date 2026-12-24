shader_type spatial;
// 대심연의 검은 불(g1.3.78, 세계관 v0.7 「태양이 떨어져 무너진 대심연」): 빛을 내는 불이 아니라 빛을 먹는 불.
// 몸통(뜨거운 곳)은 뒤를 가리는 검자줏빛, 가장자리(식어 가는 곳)만 뒤틀린 룬 자줏빛(#9a5a86 계열)으로 빛난다.
// 앞곱 알파 섞기: 결과 = 빛 + 뒤 × (1 − 가림). 묶음은 큰 화톳불(fire_bonfire)을 느리게 — 혀 모양이 또렷해야 '검은 불'로 읽힌다(말려 오르는 실 묶음은 분홍 얼룩으로 읽혔다).
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/fire_common.gdshaderinc"

void fragment() {
	float t = fire_temp(UV);
	float fade = soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX);
	// 몸통은 금방 짙어지는 검은 그림자, 가장자리에서 안으로 스러지는 자줏빛, 속 깊은 곳에 가끔 실금
	float body = smoothstep(0.015, 0.16, t) * 0.94;
	float rim = smoothstep(0.004, 0.03, t) * pow(abs(1.0 - smoothstep(0.02, 0.18, t)), 2.5);   // 가장자리에서 안으로 스러지는 빛
	float vein = smoothstep(0.7, 1.0, t) * 0.55;
	vec3 glow = c_mid * rim * 1.8 + c_hi * vein;
	vec3 dark = c_lo * 0.05 * body;
	ALBEDO = (fx_space(glow * gain) + dark) * fade;
	ALPHA = body * fade;
}
