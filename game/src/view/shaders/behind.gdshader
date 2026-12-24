// 큰 보스 몸 뒤로 들어간 주인공(g1.3.311): 가려진 자리에만 옅은 잿불빛 실루엣. rim.gdshader가 보이는 화소에 스텐실 1을 남기고,
// 여기서는 1이 아닌 화소 가운데 무언가의 뒤에 있는 곳만 한 번씩 그린다. 보스 곁에서만 켠다(CharacterModel.see_through).
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

uniform vec4 tone : source_color = vec4(0.46, 0.33, 0.20, 1.0);
uniform float strength = 0.0;

void fragment() {
	float f = pow(abs(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0)), 1.6);
	ALBEDO = tone.rgb;
	ALPHA = strength * (0.30 + 0.30 * f);   // 0.52 + 0.36은 PC판 그리기에서 누런 얼룩 한 덩이였다(g1.3.562)
}
