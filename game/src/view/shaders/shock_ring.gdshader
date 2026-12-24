// 땅 충격 고리(3타 휩쓸기·큰 적의 내려찍기): 납작한 원판(UV 가운데 0.5,0.5)에 빠르게 퍼지는 흙먼지·불빛의 물결.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"   // g1.3.57: Forward+ 선형 더하기 보정

uniform float t = 0.0;      // 0 → 1
uniform vec4 color : source_color = vec4(1.0, 0.62, 0.3, 1.0);
uniform float rad = 2.0;    // 반지름 m(g1.3.203): 큰 고리(빛 테·봉화 6m+)에서 고리 두께가 반지름 비율로 굵어져 '넓은 흰 띠'로 읽히던 것 → 두께 0.4m까지

#include "res://src/view/shaders/hash.gdshaderinc"

float ring_noise(float a, float n, float s) {   // 둘레를 따라 이어지는(끊긴 자리 없는) 잡음
	float x = (a / 6.2831853 + 0.5) * n;
	float i = floor(x);
	float f = smoothstep(0.0, 1.0, fract(x));
	return mix(hash11(mod(i, n) + s), hash11(mod(i + 1.0, n) + s), f);
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	float ang = atan(c.y, c.x);
	// 고른 원으로 그으면 선 긋기로 읽힌다 → 둘레마다 밀려난 거리가 다르고, 바깥으로 튄 줄기가 군데군데만 빛난다
	float s = floor(rad * 37.0);
	float big = ring_noise(ang, 7.0, s);
	float mid = ring_noise(ang, 19.0, s + 40.0);
	float fine = ring_noise(ang, 90.0, s + 90.0);
	// 선이 아니라 땅을 훑고 지나가는 빛·먼지의 물결: 앞머리는 들쭉날쭉하고 안쪽으로 길게 끌리며 결이 부서진다
	float front = mix(0.25, 1.0, 1.0 - (1.0 - t) * (1.0 - t)) * (0.66 + 0.24 * big + 0.1 * mid);
	float lag = front - r;
	float width = min(mix(0.3, 0.6, t), 2.4 / max(rad, 0.5));
	float wave = smoothstep(width, 0.0, lag) * smoothstep(-0.07, 0.06, lag);
	float grain = ring_noise(ang + r * 2.0, 60.0, s + floor(r * rad * 6.0) * 3.0);
	float clump = smoothstep(0.2, 0.85, mid * 0.6 + fine * 0.4);
	float life = (1.0 - t) * (1.0 - t);
	ALBEDO = add_space(color.rgb * wave * (0.1 + 0.55 * clump * grain) * life * 0.42);
}
