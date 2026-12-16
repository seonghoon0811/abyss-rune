shader_type spatial;
// 밤짐승 눈(야영지 담 밖·숲 가장자리 어둠 속): 두 점이 몇 초 보였다 사라지고, 가끔 깜빡인다.
// 색은 옅은 황록 — 심연 적색(#d8344c)은 적 공격 전용이라 쓰지 않는다(아트 규칙 2장).
// 판마다 세계 위치로 박자를 달리한다(스크립트 없이 셰이더만).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"   // g1.3.57: Forward+ 선형 더하기 보정

uniform vec3 color : source_color = vec3(0.78, 0.86, 0.48);
uniform float energy = 1.8;
varying float phase;

void vertex() {
	phase = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5453);
	// 카메라를 보는 판(Y축만 세움)
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 world = MODEL_MATRIX[3].xyz + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 uv = UV * vec2(2.6, 1.0);
	float d1 = length(uv - vec2(0.8, 0.5));
	float d2 = length(uv - vec2(1.8, 0.5));
	float e = max(smoothstep(0.34, 0.06, d1), smoothstep(0.34, 0.06, d2));
	float t = fract(TIME * (0.045 + phase * 0.035) + phase);
	float on = smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.42, 0.48, t));
	float blink = step(0.03, abs(fract(TIME * 0.27 + phase * 5.0) - 0.5));
	float a = e * on * blink;
	ALBEDO = add_space(color * energy * a);
	ALPHA = a;
}
