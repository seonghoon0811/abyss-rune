// 끓는 쇳물 못(CannonFx 용광로 포탄): 땅에 번진 쇳물. 검은 딱지가 떠다니고 틈으로 속이 보이며, 방울이 부풀다 터진다. cool이 1이면 검게 굳는다.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float seed = 0.0;
uniform float size = 6.0;           // 반지름(m)
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float cool : hint_range(0.0, 1.0) = 0.0;
uniform float gain = 1.0;

varying vec2 v_m;

void vertex() {
	v_m = VERTEX.xz * size;
}

vec2 n3(vec3 p) {
	return textureLod(noise3, p, 0.0).rg;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 m = v_m;
	float r = length(m) / size;
	vec2 big = n3(vec3(m * 0.055, seed));
	vec2 mid = n3(vec3(m * 0.17 + 0.3, seed + 0.4));
	vec2 fin = n3(vec3(m * 0.6, seed + 0.7));
	float e = (0.62 + 0.42 * big.r + 0.16 * (mid.g - 0.5) + 0.06 * (fin.r - 0.5)) * grow - r;   // 가장자리까지 남은 몫
	float a = smoothstep(0.0, 0.02, e);
	if (a < 0.004) {
		discard;
	}
	vec2 w = n3(vec3(m * 0.09, seed + clock * 0.035)) - 0.5;
	vec2 q = m * 0.13 + w * 0.24;
	vec2 p1 = n3(vec3(q, seed + clock * 0.02));
	vec2 p2 = n3(vec3(q * 2.9 + 0.2, seed + clock * 0.03));
	vec2 p3 = n3(vec3(q * 7.5, seed));
	float f = p1.r * 0.56 + p2.r * 0.3 + p3.r * 0.14;
	float gap = 1.0 - smoothstep(0.0, 0.05 + 0.04 * p2.g, abs(f - 0.5));      // 딱지 사이 틈
	float open = smoothstep(0.54, 0.72, p1.g + 0.12 * (p3.g - 0.5));          // 넓게 드러난 쇳물
	float bub = 0.0;
	for (int i = 0; i < 2; i++) {                                             // 부풀다 터지는 방울
		vec2 g = m * (0.75 + 0.5 * float(i)) + float(i) * 3.7;
		vec2 id = floor(g);
		float h = hash(id + seed);
		float ph = fract(clock * (0.55 + 0.5 * h) + h * 7.0);
		float d = length(fract(g) - 0.5 - (vec2(hash(id + 3.1), hash(id + 9.7)) - 0.5) * 0.4);
		float rr = 0.30 * sqrt(ph);
		bub += (1.0 - smoothstep(rr * 0.5, rr, d)) * step(0.45, h) * smoothstep(0.0, 0.2, ph) * (1.0 - smoothstep(0.8, 1.0, ph));
	}
	float t = max(gap * 0.62, open * 0.85) + bub * 0.55 * (0.4 + open);
	t *= 1.0 - 0.8 * exp(-e * size * 1.6);                                     // 가장자리는 두꺼운 검은 둑
	t = t * (1.0 - cool) - cool * 0.05 + gap * 0.24 * cool * (1.0 - cool) * 4.0;
	vec3 rock = vec3(0.024, 0.018, 0.016) * (0.5 + 1.4 * p3.r);
	vec3 c = mix(rock, vec3(0.42, 0.045, 0.006), smoothstep(0.04, 0.26, t));
	c = mix(c, vec3(1.25, 0.30, 0.03), smoothstep(0.26, 0.6, t));
	c = mix(c, vec3(2.0, 0.98, 0.24), smoothstep(0.72, 1.2, t));
	float th = mix(1.0, -0.2, gain);                                          // 사라질 때: 원판째 흐려지지 않고 굳은 딱지가 조각조각 부서져 없어진다
	a *= smoothstep(th, th + 0.14, p3.r * 0.55 + fin.g * 0.3 + mid.r * 0.15 - (1.0 - smoothstep(0.0, 0.35, e)) * 0.25 * (1.0 - gain));
	ALBEDO = fx_space(c) * a;
	ALPHA = a;
}
