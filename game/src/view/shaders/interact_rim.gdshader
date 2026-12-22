shader_type spatial;
// 탐험 상호작용 집기 테두리(g1.3.126): 커서가 올라간 그릇·비석·잔해 겉면 가장자리만 룬 금빛으로 밝힌다(덧그리기).
// 설계안 v2 7-2 「표시 = 빛나는 테두리」. 더하기 섞기라 바탕 그림을 가리지 않는다.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform float strength = 0.55;
uniform float power = 3.5;

#include "res://src/view/shaders/seep.gdshaderinc"
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = rim_color.rgb * f * strength * seep(at, TIME);
}
