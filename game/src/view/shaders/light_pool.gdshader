shader_type spatial;
// 빛 웅덩이(g1.3.5): 촛불·화로 밑 바닥에 깔리는 따뜻한 빛 번짐 — 진짜 불빛(OmniLight)을 늘리지 않고
// 어두운 던전 바닥에 "불이 닿은 자리"를 그린다. 더하기 섞기, 가운데 밝고 가장자리로 부드럽게 꺼짐, 살짝 일렁임.
// INSTANCE_CUSTOM.r = 위상(일렁임이 서로 다르게), .g = 세기 배율
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.3);
uniform vec3 tint_twisted : source_color = vec3(0.62, 0.36, 0.55);   // INSTANCE_CUSTOM.b = 1 → 뒤틀린 룬 빛(심연 제단)
uniform vec3 tint_teal : source_color = vec3(0.3, 0.9, 0.82);   // INSTANCE_CUSTOM.b = 2 → 자연 발광(룬 광맥·결정, g1.3.61)
uniform float strength = 0.32;

#include "res://src/view/shaders/add_space.gdshaderinc"

varying float v_phase;
varying float v_gain;
varying float v_kind;

void vertex() {
	v_phase = INSTANCE_CUSTOM.r * 6.2831;
	v_gain = INSTANCE_CUSTOM.g;
	v_kind = INSTANCE_CUSTOM.b;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float fall = 1.0 - smoothstep(0.0, 1.0, d);
	fall *= fall;
	float flick = 0.9 + 0.06 * sin(TIME * 7.0 + v_phase) + 0.04 * sin(TIME * 17.0 + v_phase * 1.7);
	vec3 col = v_kind < 0.5 ? tint : (v_kind < 1.5 ? tint_twisted : tint_teal);
	ALBEDO = add_space_lit(col * fall * strength * v_gain * flick);
}
