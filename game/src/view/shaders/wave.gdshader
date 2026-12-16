// 검기 파동(g1.3.53): 납작한 초승달 띠(UV.x = 호 따라 0→1, UV.y = 안 0 → 바깥 1). 바깥 날이 가장 밝고 안쪽으로 옅게 끌린다.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"   // g1.3.57: Forward+ 선형 더하기 보정

uniform vec4 core : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.56, 0.2, 1.0);
uniform float fade = 1.0;

#include "res://src/view/shaders/hash.gdshaderinc"

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float ends = pow(sin(3.14159 * u), 0.7);
	float w = 0.18 + 0.7 * ends;
	float band = smoothstep(1.0 - w, 1.0, v) * smoothstep(1.0, 0.94, v);
	float line = smoothstep(0.9, 0.965, v) * smoothstep(1.0, 0.975, v) * ends;
	float streak = 0.5 + 0.5 * hash11(floor(u * 46.0) + floor(TIME * 30.0));
	float a = (band * 0.7 * streak * ends + line * 1.3) * fade;   // g1.3.53 캡처: 너무 옅어 날아가는 게 잘 안 보였다
	ALBEDO = add_space(mix(edge.rgb, core.rgb, clamp(line, 0.0, 1.0)) * a);
}
