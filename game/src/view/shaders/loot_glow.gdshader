shader_type spatial;
// 바닥 장비 빛(g1.3.178): mode 0 = 바닥에 고인 등급 색 빛(가로 판, 가운데서 둘레로 사라짐),
// mode 1 = 가는 빛줄기(세로 판, 카메라를 향해 Y축으로만 돎, 아래 밝고 위로 사라짐 · 가장자리 부드러움).
// 원뿔 메시·세모 판을 쓰지 않는다(12-21 「플래시 게임 같다」 지적 — 디아블로4 전설 빛줄기·POE2 바닥 빛 자리).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 col : source_color = vec4(1.0);
uniform float strength = 1.0;
uniform int mode = 0;

void vertex() {
	if (mode == 1) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 fwd = normalize(cross(INV_VIEW_MATRIX[0].xyz, up));
		vec3 right = normalize(cross(up, fwd));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	}
}

void fragment() {
	ALBEDO = col.rgb;
	float a;
	if (mode == 1) {
		float e = 1.0 - abs(UV.x * 2.0 - 1.0);
		a = pow(abs(e), 2.2) * pow(abs(UV.y), 1.6);
	} else {
		float d = length(UV * 2.0 - 1.0);
		a = pow(clamp(1.0 - d, 0.0, 1.0), 1.8);
	}
	ALPHA = clamp(a * strength * col.a, 0.0, 1.0);
}
