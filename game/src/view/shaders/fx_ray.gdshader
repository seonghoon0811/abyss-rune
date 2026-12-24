// 굵은 빛 줄기(태양의 창·꺾이는 빛·빛칼·벼려 낸 볕): 원통 겉이 아니라 속이 찬 빛으로 읽히게, 눈길과 나란한 테두리를 지우고
// 결을 따라 불길이 뜯기며 흐른다. 가는 실·테두리 선은 그리지 않는다. 메시 = 아래가 원점인 길이 1 원통.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform vec3 tint = vec3(1.0, 0.6, 0.25);
uniform float heat = 1.0;
uniform float rag = 0.5;      // 가장자리가 뜯기는 몫
uniform float flow = 5.0;     // 흐르는 빠르기 m/초
uniform float seed = 0.0;
uniform float clock = 0.0;
uniform float gain = 1.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
varying vec3 v_p;
varying flat float v_len;
varying flat float v_wide;

void vertex() {
	v_len = length(MODEL_MATRIX[1].xyz);
	v_wide = length(MODEL_MATRIX[0].xyz);
	v_p = VERTEX;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float l = v_p.y * v_len;
	float side = dot(v_p.xz, vec2(0.8, 0.6)) * v_wide;
	vec2 n = textureLod(noise3, vec3(l * 0.16 - clock * flow * 0.16, side * 0.5, seed), 0.0).rg;
	vec2 n2 = textureLod(noise3, vec3(l * 0.42 - clock * flow * 0.6, side * 1.1 + n.r * 0.3, seed + 0.4), 0.0).rg;
	float f = n.g * 0.6 + n2.g * 0.4;
	// 뿌리는 가늘게 모이고 끝은 불길로 풀어진다
	float ends = smoothstep(0.0, 0.05, v_p.y) * (1.0 - smoothstep(0.68, 1.0, v_p.y + (f - 0.5) * 0.5));
	float body = smoothstep(0.0, 0.85, face * face - rag * (0.95 - 1.3 * f) - (0.15 + 0.75 * rag) * smoothstep(0.3, 1.0, v_p.y));   // 끝으로 갈수록 좁아져 날처럼 모인다
	float cut = smoothstep(0.0, 0.05, grow * 1.05 - v_p.y);
	float k = body * ends * cut * (0.12 + 1.5 * smoothstep(0.36, 0.72, f));
	vec3 c = tint * mix(vec3(1.0, 0.55, 0.35), vec3(1.0), smoothstep(0.1, 0.7, k));   // 옅은 데가 먼저 식어 붉다
	ALBEDO = fx_space(c * heat * k * gain);
}
