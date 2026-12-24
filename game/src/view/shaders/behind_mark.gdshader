// 가려진 이름 있는 적의 테두리 앞 단계(g1.3.557): 가려진 몸 자리를 스텐실에 적고 아주 옅게만 채운다. 테는 behind_foe가 이 자리 바깥에 그린다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_greater, 1;

uniform vec4 tone : source_color = vec4(0.62, 0.60, 0.55, 1.0);

void vertex() {   // behind_foe와 같은 깊이로
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 nearer = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, max(1.6, length(MODEL_MATRIX[1].xyz) * 1.3), 0.0));
	clip.z = nearer.z / nearer.w * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = tone.rgb;
	ALPHA = 0.09;
}
