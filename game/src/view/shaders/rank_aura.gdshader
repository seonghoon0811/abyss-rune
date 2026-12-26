shader_type spatial;
// 정예 발밑의 룬 기운. 바닥 판 하나, 더하기 섞기. 붉은색은 쓰지 않는다(적 공격 자리의 색).
// g1.3.864: 가는 선 고리와 도는 눈금을 뗐다. 선으로 그린 빛 고리는 네온 간판처럼 보였고 낮은 화질에서는 공격 자리와 헷갈렸다.
//   이제 몸에서 새어 나온 기운이 땅을 따라 연기처럼 기어 나갔다 스러진다. 이름 있는 적과 보스는 이 판을 쓰지 않는다.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float strength = 0.45;
uniform float seed = 0.0;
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
	ALBEDO = add_space(tint.rgb * smoke * 1.4 * breathe * strength);
}
