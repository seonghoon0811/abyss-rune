// 불씨·룬빛 알갱이(g1.3.53): fx_puff와 같은 빌보드 묶음을 덧그리기로. 가운데가 흰빛, 가장자리는 묶음 색.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = exp(-r * r * 9.0);
	float halo = exp(-r * r * 2.6) * 0.45;
	// 네모 끝 지우기(g1.3.276): 바깥 빛이 r = 1(네모 변)에서 0.033 남아 밝은 색(×1.6)에서 사각 테가 보였다 → 변에서 0으로.
	float edge = 1.0 - min(r * r, 1.0);
	vec3 c = mix(COLOR.rgb, vec3(1.0, 0.95, 0.85), core * 0.7);
	ALBEDO = c * (core + halo) * edge * edge * COLOR.a;
}
