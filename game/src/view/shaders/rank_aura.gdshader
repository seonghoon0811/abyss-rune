shader_type spatial;
// 정예·네임드·보스 발밑 오라(g1.3.25, 아트 규칙 3-4-1 「몸 주위 오라」). 바닥 판 하나, 더하기 섞기.
// #d8344c(적 공격 예고)와 헷갈리지 않게 적색은 쓰지 않는다. 숨쉬듯 밝기가 오르내린다.
// g1.3.60 — 아트 규칙 0-4·3-4-1: 몬스터 룬 빛은 금 일색을 피하고 3상태 색을 섞는다.
// · 정예(twist 0) = 계통색(잿불) 고리 그대로
// · 네임드(twist 1) = 빛 룬(안쪽 옅은 금빛) + 뒤틀린 룬(탁한 자주 #9a5a86) 고리 — 획이 꺾이고 흔들리며, 눈금이 깜박임
// · 보스(veins 1) = 위에 더해 발밑에서 땅으로 번지는 뒤틀린 룬 금(맥박이 바깥으로 흐름) — 「뒤틀린 룬이 몸 밖 지형까지 번짐」
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 tint2 : source_color = vec4(0.604, 0.353, 0.525, 1.0);
uniform float strength = 0.45;
uniform float glyphs = 0.0;
uniform float seed = 0.0;
uniform float twist = 0.0;
uniform float veins = 0.0;
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

#include "res://src/view/shaders/add_space.gdshaderinc"
#include "res://src/view/shaders/hash.gdshaderinc"

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float a01 = a / 6.2831853 + 0.5;
	float t = TIME + seed * 1.7;
	float breathe = 0.78 + 0.22 * sin(t * 2.1);
	// 뒤틀림: 고리 반지름이 각도·시간에 따라 흔들림(꺾인 획)
	float n1 = texture(noise_tex, vec2(a01 * 3.0, t * 0.05 + seed)).r;
	float wob = twist * ((n1 - 0.5) * 0.09 + 0.018 * sin(a * 7.0 + t * 1.3));
	// 몸 둘레 옅은 빛(가운데 = 발밑은 몸에 가려지므로 바깥쪽으로 퍼지게)
	float glow = smoothstep(1.0, 0.3, r) * smoothstep(0.0, 0.35, r);
	// 바깥 고리(얇게, 마디마다 끊김 — 돌에 새긴 듯)
	float ring = smoothstep(0.05, 0.0, abs(r - 0.84 - wob)) * (0.55 + 0.45 * step(0.18, fract(a / 6.2831853 * 18.0 - t * 0.05)));
	// 룬 눈금(네임드·보스): 안쪽 고리에 짧은 획 10개가 바깥 고리와 반대로 돈다. 뒤틀리면 하나씩 깜박
	float seg = fract(a / 6.2831853 * 10.0 + t * 0.06);
	float cell = floor(a01 * 10.0 + t * 0.06);
	float blink = mix(1.0, step(0.35, hash11(cell * 17.0 + floor(t * 3.0) * 131.0)), twist * 0.6);
	float tick = glyphs * step(abs(seg - 0.5), 0.1 + 0.04 * twist * sin(t * 5.0 + cell)) * smoothstep(0.07, 0.0, abs(r - 0.66 - wob * 0.6)) * blink;
	float inner = glyphs * smoothstep(0.022, 0.0, abs(r - 0.74 + wob * 0.5)) * 0.6;
	// 보스: 땅으로 번지는 뒤틀린 룬 금 — 극좌표로 늘인 잡음의 능선(바퀴살처럼 밖으로 뻗음)
	float vn = texture(noise_tex, vec2(a01 * 5.0 + seed, r * 0.55 - t * 0.02)).g;
	float ridge = 1.0 - abs(vn * 2.0 - 1.0);
	float vein = veins * smoothstep(0.86, 0.97, ridge) * smoothstep(1.0, 0.75, r) * smoothstep(0.25, 0.45, r);
	float pulse = 0.55 + 0.45 * sin(r * 14.0 - t * 3.2);
	// 색: 정예 = tint 하나. 네임드·보스 = 안쪽 빛은 tint(빛 룬), 고리·눈금·금은 tint2(뒤틀린 룬)
	vec3 c_glow = tint.rgb * glow * 0.32 * breathe;
	vec3 c_rune = mix(tint.rgb, tint2.rgb * 1.6, twist) * (ring * 0.75 * breathe + tick * 0.9 + inner);
	vec3 c_vein = tint2.rgb * 1.8 * vein * pulse;
	ALBEDO = add_space((c_glow + c_rune + c_vein) * strength);
}
