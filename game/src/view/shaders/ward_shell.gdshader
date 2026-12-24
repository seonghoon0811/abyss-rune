shader_type spatial;
// 점등사 보호막(g1.3.282): 몸을 덮던 고른 주황 원판 대신, 가운데는 비고 가장자리만 옅게 밝은 등불막.
// 끊어진 빛 띠 둘이 천천히 돌고, 막이 얇아질수록 띠가 짧아진다. 맞은 순간(hit)은 가장자리가 밝아진다.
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

float band(float y, float at, float a, float turn) {
	float line = exp(-pow(abs((y - at) * 34.0), 2.0));
	float seg = fract(a * 3.0 / TAU + turn);
	return line * smoothstep(0.0, 0.06, seg) * (1.0 - smoothstep(0.25 + 0.55 * full, 0.33 + 0.55 * full, seg));
}

void fragment() {
	float n = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(abs(1.0 - n), 3.0) * smoothstep(0.0, 0.22, n);   // 바깥 끝은 다시 풀려 가위로 오린 듯한 테가 없다
	float a = atan(op.z, op.x);
	float b = band(op.y, 0.28, a, TIME * 0.09) + band(op.y, -0.42, a, 0.4 - TIME * 0.07);
	float v = rim * (0.3 + 0.25 * full + 1.2 * hit) + b * (0.34 + 0.5 * hit) + 0.012;
	ALBEDO = add_space(tint * v * power);
}
