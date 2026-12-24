// 녹은 땅·불덩이 겉(기술 변화 「녹은 강」「떨어지는 해」): 검게 굳은 껍질이 떠다니고 그 틈으로 달아오른 속이 보인다.
// band 1 = 띠(UV.x 너비, UV.y 길이 — grow만큼 앞으로 흘러 나감, 가장자리는 들쭉날쭉), 0 = 공(온 겉).
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;   // (옛 자리 — 안 씀)
uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float band = 1.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.0;
uniform float flow = 0.22;
uniform vec2 span = vec2(2.6, 12.0);   // 너비·길이(m) — 결 크기를 맞춤

varying vec3 v_o;

void vertex() {
	v_o = VERTEX;
}

vec2 n3(vec3 p) {
	return textureLod(noise3, p, 0.0).rg;
}

void fragment() {
	// 좌표는 m. 껍질판은 천천히 떠내려가고 그 밑의 속은 더 빨리 흐른다
	vec3 p = band > 0.5 ? vec3((UV.x - 0.5) * span.x, 0.0, UV.y * span.y) * 0.13 : v_o * 0.34;
	vec3 drift = band > 0.5 ? vec3(0.0, 0.0, -clock * flow * 0.05) : vec3(0.0);
	vec2 w = n3(p * 0.8 + 0.3) - 0.5;
	vec3 q = p + drift + vec3(w.x, 0.0, w.y) * 0.2;
	vec2 big = n3(q);
	vec2 med = n3(q * 2.7 + 0.21);
	vec2 sml = n3(q * 7.3 + 0.57);
	float f = big.r * 0.58 + med.r * 0.29 + sml.r * 0.13;
	float gap = 1.0 - smoothstep(0.0, (band > 0.5 ? 0.045 : 0.085) + 0.03 * med.g, abs(f - 0.5));            // 껍질판 사이 틈
	float thin = 1.0 - smoothstep(0.0, 0.03, abs(med.r * 0.7 + sml.g * 0.3 - 0.52));   // 판 위의 잔금
	float pool = smoothstep(0.66, 0.8, big.g) * (0.6 + 0.4 * med.g);                 // 군데군데 드러난 쇳물
	float edge_in = 0.0;
	float a = 1.0;
	float front_hot = 0.0;
	if (band > 0.5) {
		float side = abs(UV.x - 0.5) * 2.0;
		float m = UV.y * span.y;
		float rag = n3(vec3(m * 0.055, UV.x > 0.5 ? 0.2 : 0.7, 0.4)).r * 0.5 + n3(vec3(m * 0.21, UV.x > 0.5 ? 0.6 : 0.1, 0.9)).g * 0.3 + sml.r * 0.2;
		float brim = 0.42 + 0.62 * (rag - 0.12);
		float e = brim - side;
		a = smoothstep(0.0, 0.035, e);
		edge_in = exp(-max(e, 0.0) * 9.0);                                              // 가장자리는 두껍게 식은 둑
		float front = grow * 1.12 - (0.05 + 0.16 * rag + 0.09 * side * side) ;
		float ahead = (front - UV.y) * span.y;                                          // 앞머리까지 m
		a *= smoothstep(0.0, 0.12, ahead) * smoothstep(0.0, 0.5, m + sml.r * 0.6 - side * 0.5);
		front_hot = exp(-max(ahead, 0.0) * 0.9) * (1.0 - smoothstep(0.92, 1.0, grow));
	}
	float beat = 0.8 + 0.2 * sin(clock * 1.7 + f * 20.0);
	float t = (gap * 0.75 + pool * 0.8 + thin * 0.3) * beat * (1.0 - 0.75 * edge_in) + front_hot * (0.4 + 0.6 * med.r);
	if (band < 0.5) {   // 공(운석): 겉이 벌겋게 달고 테두리가 가장 뜨겁다
		float rim = pow(abs(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0)), 2.0);
		t = gap * 0.7 + thin * 0.3 + rim * 0.9;
	}
	if (band > 0.5) t = t * 0.72 - 0.06 * (1.0 - front_hot);
	t *= mix(0.12, 1.0, clamp(gain, 0.0, 1.0));   // 식으면 검게
	vec3 rock = vec3(0.022, 0.017, 0.015) * (0.5 + 1.3 * sml.r);
	vec3 c = mix(rock, vec3(0.42, 0.045, 0.006), smoothstep(0.03, 0.28, t));
	c = mix(c, vec3(1.35, 0.32, 0.03), smoothstep(0.26, 0.6, t));
	c = mix(c, vec3(2.4, 1.15, 0.28), smoothstep(0.68, 1.15, t));
	float on = a * smoothstep(0.0, 0.35, gain);
	ALBEDO = fx_space(c) * on;
	ALPHA = on;
}
