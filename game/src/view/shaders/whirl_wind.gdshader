// 회오리 바람(g1.3.53): 몸 둘레 납작한 고리에 도는 흙먼지·잿불 결. UV = 원판(가운데 0.5,0.5). spin = 도는 속도(바퀴/초).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float fade = 1.0;
uniform float spin = 2.0;
uniform float inner = 0.45;
uniform vec4 color : source_color = vec4(1.0, 0.6, 0.28, 1.0);

#include "res://src/view/shaders/hash.gdshaderinc"

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	float ang = atan(c.y, c.x) / 6.2831853;
	float band = smoothstep(inner, inner + 0.18, r) * smoothstep(1.0, 0.82, r);
	float a1 = fract(ang * 3.0 + TIME * spin + r * 0.6);
	float a2 = fract(ang * 5.0 + TIME * spin * 1.3 - r * 0.4 + 0.37);
	float s1 = smoothstep(0.0, 0.08, a1) * pow(1.0 - a1, 3.0);
	float s2 = smoothstep(0.0, 0.05, a2) * pow(1.0 - a2, 4.0);
	float grain = 0.6 + 0.4 * hash11(floor(r * 30.0) + floor(ang * 90.0));
	float edge_line = exp(-pow((r - 0.93) / 0.03, 2.0)) * 0.6;
	ALBEDO = color.rgb * (band * (s1 * 0.75 + s2 * 0.45) * grain + edge_line * (0.6 + 0.4 * s1)) * fade;
}
