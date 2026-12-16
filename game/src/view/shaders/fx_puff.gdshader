// 먼지·흙먼지 뭉치(g1.3.53): 여러 개 묶음(MultiMesh) 판을 카메라 쪽으로 세운다(빌보드). 묶음 색 = 색·투명도,
// 묶음 덧값(INSTANCE_CUSTOM) r = 그림 칸(0~3), g = 돌림(라디안). 빛을 받지 않는 대신 색에 둘레 밝기를 미리 곱해 넘긴다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D tex : hint_default_white, filter_linear_mipmap, repeat_disable;
varying float v_cell;
varying float v_rot;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_cell = INSTANCE_CUSTOM.r;
	v_rot = INSTANCE_CUSTOM.g;
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float cs = cos(v_rot);
	float sn = sin(v_rot);
	vec2 r = vec2(c.x * cs - c.y * sn, c.x * sn + c.y * cs) + vec2(0.5);
	float cell = floor(v_cell + 0.5);
	vec2 uv = (clamp(r, 0.0, 1.0) + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5;
	float d = texture(tex, uv).r;
	ALBEDO = COLOR.rgb;
	ALPHA = clamp(d * COLOR.a * 1.6, 0.0, 1.0);
}
