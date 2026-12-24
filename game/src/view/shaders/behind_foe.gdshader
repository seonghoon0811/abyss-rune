// 나무·지붕·병사 뒤로 들어간 이름 있는 적(g1.3.556): 가려진 자리에만 옅은 잿빛 실루엣. behind.gdshader의 적 판.
// 보이는 적 화소는 enemy_overlay가 스텐실 2를, 주인공은 rim이 1을 남긴다. 여기서는 아무도 없는(0) 화소에만 그려 주인공 위로는 비치지 않는다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_greater, 1;

uniform vec4 tone : source_color = vec4(0.66, 0.64, 0.58, 1.0);
uniform float strength = 0.42;

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	ALBEDO = tone.rgb;
	ALPHA = strength * (0.5 + 0.4 * f);
}
