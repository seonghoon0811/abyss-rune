shader_type spatial;
// 정예·네임드·보스 발밑 오라. 바닥 판 하나, 더하기 섞기. 붉은색은 쓰지 않는다(적 공격 자리의 색).
// g1.3.864: 가는 선 고리와 도는 눈금을 뗐다. 선으로 그린 빛 고리는 네온 간판처럼 보였고(성훈 님 「단색 선·빛나는 선 룬」 금지),
//   낮은 화질에서는 공격 자리와 헷갈렸다. 이제 몸에서 새어 나온 룬의 기운이 땅을 따라 연기처럼 기어 나갔다 스러진다.
// · 정예(twist 0) = 잿불빛 한 색 · 네임드(twist 1) = 뒤틀린 룬(탁한 자주)이 섞임 · 보스(veins 1) = 땅으로 번지는 룬 금
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 tint2 : source_color = vec4(0.604, 0.353, 0.525, 1.0);
uniform float strength = 0.45;
uniform float seed = 0.0;
uniform float twist = 0.0;
uniform float veins = 0.0;
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a01 = atan(p.y, p.x) / 6.2831853 + 0.5;
	float t = TIME + seed * 1.7;
	float breathe = 0.78 + 0.22 * sin(t * 2.1);
	// 기어 나가는 연기: 바깥으로 흐르는 잡음 두 겹이 겹친 데만 짙다. 끝은 갈래로 찢긴다
	float n1 = textureLod(noise_tex, vec2(a01 * 2.0 + seed, r * 0.45 - t * 0.055), 1.0).r;
	float n2 = texture(noise_tex, p * 0.35 + vec2(seed, t * 0.03)).g;
	float reach = 0.62 + 0.75 * n1;
	float fall = smoothstep(reach, reach * 0.35, r) * smoothstep(1.0, 0.8, r);
	float smoke = fall * smoothstep(0.25, 0.62, n1 * 0.55 + n2 * 0.6);
	// 보스: 땅으로 번지는 뒤틀린 룬 금 — 극좌표로 늘인 잡음의 능선(바퀴살처럼 밖으로 뻗음)
	float vn = textureLod(noise_tex, vec2(a01 * 5.0 + seed, r * 0.55 - t * 0.02), 1.0).g;
	float ridge = 1.0 - abs(vn * 2.0 - 1.0);
	float vein = veins * smoothstep(0.86, 0.97, ridge) * smoothstep(1.0, 0.75, r) * smoothstep(0.25, 0.45, r);
	float pulse = 0.55 + 0.45 * sin(r * 14.0 - t * 3.2);
	vec3 col = mix(tint.rgb, mix(tint.rgb * 0.45, tint2.rgb, smoothstep(0.15, 0.6, r)), twist);
	ALBEDO = add_space((col * smoke * 1.4 * breathe + tint2.rgb * 1.8 * vein * pulse) * strength);
}
