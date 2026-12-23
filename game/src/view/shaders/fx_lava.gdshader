// 녹은 땅·불덩이 겉(기술 변화 「녹은 강」「떨어지는 해」): 검게 굳은 껍질이 떠다니고 그 틈으로 달아오른 속이 보인다.
// band 1 = 띠(UV.x 너비, UV.y 길이 — grow만큼 앞으로 흘러 나감, 가장자리는 들쭉날쭉), 0 = 공(온 겉).
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;
uniform float band = 1.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.0;
uniform float flow = 0.22;
uniform vec2 span = vec2(2.6, 12.0);   // 너비·길이(m) — 결 크기를 맞춤

void fragment() {
	vec2 p = mix(vec2(UV.x * 2.0, UV.y * 1.2), (UV - vec2(0.5, 0.0)) * span * 0.34, band);
	p.y -= clock * flow * 0.4;
	float n = texture(noise, p).r;
	float m = texture(noise, p * 2.1 + vec2(0.37, clock * flow * 0.2)).r;
	float crust = smoothstep(0.3, 0.5, n * 0.65 + m * 0.35);
	float vein = 1.0 - smoothstep(0.0, 0.16, abs(n - m * 0.9 - 0.02));
	float heat = clamp((1.0 - crust) * 0.8 + vein * 0.45, 0.0, 1.0);
	vec3 c = mix(vec3(0.02, 0.008, 0.005), vec3(1.15, 0.17, 0.018), smoothstep(0.08, 0.55, heat));
	c = mix(c, vec3(2.6, 1.05, 0.2), smoothstep(0.7, 1.1, heat));
	float a = 1.0;
	if (band > 0.5) {
		float side = abs(UV.x - 0.5) * 2.0;
		float rag = texture(noise, vec2(UV.y * span.y * 0.13, 0.3)).r * 0.55 + texture(noise, vec2(UV.y * span.y * 0.4, 0.7)).r * 0.25;
		a = 1.0 - smoothstep(0.62 - 0.1, 0.62 + 0.03, side - 0.38 + rag * 0.75 - 0.05);
		float front = grow * 1.06 - rag * 0.06;
		a *= 1.0 - smoothstep(front - 0.02, front, UV.y);
		a *= smoothstep(0.0, 0.04, UV.y);
		c += vec3(2.6, 0.9, 0.15) * (1.0 - smoothstep(0.0, 0.1, front - UV.y)) * 0.6;   // 흘러 나가는 앞머리가 가장 밝음
	} else {
		float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
		c += vec3(1.8, 0.55, 0.08) * rim;
	}
	c = mix(c * vec3(0.12, 0.06, 0.05), c, clamp(gain, 0.0, 1.0));   // 식으면 검게
	ALBEDO = fx_space(c) * a * smoothstep(0.0, 0.35, gain);
	ALPHA = a * smoothstep(0.0, 0.35, gain);
}
