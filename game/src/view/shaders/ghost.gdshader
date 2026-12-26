// 룬빛 잔상(g1.3.53): 잔영 베기의 칼 잔상·룬 칼날. 몸 가장자리(프레넬)가 밝고 가운데는 옅은 금빛 — 덧그리기라 뒤가 비친다.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.72, 0.3, 1.0);
uniform float fade = 1.0;
uniform float core = 0.12;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(abs(f), 2.2);
	ALBEDO = add_space(color.rgb * (core + rim * 1.3) * fade);
}
