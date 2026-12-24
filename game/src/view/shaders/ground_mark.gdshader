shader_type spatial;
// 땅에 남은 흔적 한 장(핏자국·끌린 자국·쏟아진 곡식). 빛을 받아 어두운 데서는 어둡게 보인다.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.12, 0.01, 0.008);
uniform int kind = 0;      // 0 고인 피와 튄 방울 · 1 길게 끌린 자국 · 2 흩어진 낟알 · 3 바퀴 자국 두 줄과 노새 발굽(왼쪽이 더 깊다)
uniform float seed = 0.0;
uniform vec2 size = vec2(2.0);

float h(vec2 p) {
	return fract(sin(dot(p + seed, vec2(127.1, 311.7))) * 43758.5453);
}

float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 m = (UV - 0.5) * size;
	vec2 e = abs(UV - 0.5) * 2.0;
	float a = 0.0, dig = 0.0, ridge = 0.0;
	if (kind == 0) {
		float r = length(UV - 0.5) * 2.0 + (n(m * 3.0) - 0.5) * 0.7 + (n(m * 9.0) - 0.5) * 0.25;
		a = smoothstep(0.62, 0.5, r) * 0.9;
		float drop = smoothstep(0.8, 0.86, n(m * 7.0 + 31.0)) * smoothstep(1.0, 0.7, length(UV - 0.5) * 2.0);
		a = max(a, drop * 0.8);
	} else if (kind == 1) {
		float wob = (n(vec2(m.y * 0.6, 3.0)) - 0.5) * 0.35;
		float line = 0.0;
		for (int i = 0; i < 4; i++) {
			float c = (float(i) - 1.5) * size.x * 0.2 + wob + (h(vec2(float(i), 7.0)) - 0.5) * 0.15;
			line = max(line, smoothstep(0.13, 0.04, abs(m.x - c)) * smoothstep(0.25, 0.5, n(vec2(float(i) * 5.0, m.y * 1.3))));
		}
		a = line * 0.75 * (0.6 + 0.4 * n(m * 8.0));
	} else if (kind == 3) {   // 가는 쪽 = +y. 왼쪽 바퀴(+x)가 더 깊고 넓다. 앞으로 갈수록 발굽 사이가 벌어진다
		float wob = (n(vec2(m.y * 0.35, 3.0)) - 0.5) * 0.16;
		float dl = abs(m.x - 0.62 - wob), dr = abs(m.x + 0.62 - wob);
		float left = smoothstep(0.17, 0.12, dl);
		float right = smoothstep(0.09, 0.05, dr) * smoothstep(0.15, 0.4, n(vec2(9.0, m.y * 1.1)));
		ridge = max(smoothstep(0.30, 0.22, dl) * (1.0 - left), smoothstep(0.17, 0.12, dr) * (1.0 - right) * 0.7) * (0.55 + 0.45 * n(m * 7.0));   // 밀려 올라온 흙
		float hs = m.x < 0.0 ? 0.5 : 0.0;
		float pace = 16.0 * UV.y - 6.0 * UV.y * UV.y + hs;   // 세상 1.0m → 2.6m로 벌어지는 걸음
		float along = (fract(pace) - 0.5) * size.y / (16.0 - 12.0 * UV.y);
		float hoofs = smoothstep(1.0, 0.75, length(vec2((abs(m.x) - 0.17) / 0.10, along / 0.14)));
		dig = max(max(left, right), hoofs);
		a = max(dig * 0.95, ridge * 0.85);
	} else {
		float d = length(UV - 0.5) * 2.0 + (n(m * 2.5) - 0.5) * 0.6;
		a = smoothstep(0.75, 0.25, d) * step(0.42, h(floor(m * 26.0))) ;
	}
	a *= smoothstep(1.0, 0.8, e.x) * smoothstep(1.0, 0.8, e.y);
	ALBEDO = (kind == 3 ? mix(color * 7.0, color, dig) : color) * (0.75 + 0.5 * n(m * 14.0));
	ROUGHNESS = kind == 0 ? 0.45 : 0.95;
	SPECULAR = kind == 0 ? 0.4 : 0.1;
	ALPHA = a;
}
