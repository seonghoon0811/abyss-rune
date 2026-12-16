// 칼 궤적(g1.3.53): 칼밑~칼끝이 지난 자리를 이은 띠(ImmediateMesh). UV.x = 나이(0 지금 → 1 꼬리), UV.y = 칼밑 0 → 칼끝 1,
// COLOR.a = 그 순간 칼끝 속도에서 나온 세기(느리게 움직이면 안 보임). 칼끝 쪽 가장자리 한 줄이 가장 밝고, 꼬리로 갈수록 호박빛 → 잿불.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.52, 0.18, 1.0);
uniform float power = 1.0;

#include "res://src/view/shaders/hash.gdshaderinc"

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	float life = (1.0 - age) * (1.0 - age);
	float tip = smoothstep(0.78, 0.97, v) * smoothstep(1.0, 0.975, v);     // 칼끝 쪽 밝은 선
	float body = smoothstep(0.05, 0.95, v) * 0.32;                         // 칼날이 쓸고 간 면
	float streak = 0.55 + 0.45 * hash11(floor(v * 40.0));                    // 결(잔상 줄)
	float a = (body * streak + tip * 1.15) * life * COLOR.a;
	vec3 c = mix(edge.rgb, core.rgb, clamp(tip * (1.0 - age * 1.6) + 0.15, 0.0, 1.0));
	ALBEDO = c * a * power;
}
