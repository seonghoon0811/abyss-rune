shader_type spatial;
// 점등사 보호막(g1.3.282): 몸을 덮던 고른 주황 원판 대신, 가운데는 비고 가장자리만 옅게 밝은 등불막.
// 맞은 순간(hit)은 가장자리가 밝아진다.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://src/view/shaders/add_space.gdshaderinc"

uniform float power = 0.0;   // 0 꺼짐 ~ 1 다 켜짐
uniform float full = 1.0;    // 막이 남은 비율
uniform float hit = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.38);
varying vec3 op;

void vertex() {
	op = VERTEX;
}

// 고른 테와 고른 띠는 선 긋기로 읽힌다 → 막을 타고 기는 불티 줄기만 군데군데 남긴다(막이 얇을수록 성기다).
float wisp(vec3 p, float t) {
	vec3 q = p * vec3(3.1, 4.3, 3.1) + vec3(t * 0.5, -t * 0.8, t * 0.3);
	q += 0.8 * sin(q.yzx * 1.7 + t * 0.4);
	float a = sin(q.x + 1.3 * sin(q.y * 1.3)) * sin(q.y * 1.1 + 1.7 * sin(q.z)) + 0.5 * sin(q.z * 2.3 + q.x * 1.9);
	return pow(clamp(1.0 - abs(a) * 1.9, 0.0, 1.0), 5.0);
}

void fragment() {
	float n = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float soft = pow(abs(1.0 - n), 1.6) * smoothstep(0.0, 0.5, n);   // 가장자리 쪽만, 바깥 끝은 넓게 풀림
	float mask = sin(op.x * 2.3 + TIME * 0.7) * sin(op.y * 2.9 - TIME * 0.5) * sin(op.z * 2.6 + TIME * 0.4 + 1.0);
	float w = wisp(op, TIME) * smoothstep(0.12 - 0.25 * hit, 0.55, mask + 0.35 * full);
	float v = w * soft * (0.9 + 2.4 * hit) + soft * (0.05 + 0.5 * hit);
	ALBEDO = add_space(tint * v * power);
}
