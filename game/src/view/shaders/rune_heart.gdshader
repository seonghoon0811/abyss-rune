// 이름 있는 적의 몸에 박힌 룬 하나(g1.3.557). 룬 모델(assets/runes, 룬 특색 스레드의 rune_kit.py)의 정점 색은 색이 아니라 빛 정보다:
// R = 핵과 홈의 빛 세기, G = 켜지는 단 ÷ 3. step_now = 지금 단(0 꺼진 돌 · 1 핵 · 2 굵은 홈 · 3 가는 새김).
shader_type spatial;

uniform vec3 base : source_color = vec3(0.30, 0.285, 0.27);
uniform float metal = 0.0;
uniform float rough = 0.75;
uniform float step_now : hint_range(0.0, 3.0) = 3.0;
uniform float power = 1.0;

varying vec3 opos;

float hash1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// 핵을 뒤덮은 식은 딱지의 금: 가장 가까운 두 낟알까지 거리의 차이(0 = 금)
float crust(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 q = i + g;
				float d = length(g + vec3(hash1(q), hash1(q + 17.0), hash1(q + 41.0)) - f);
				b = d < a ? a : min(b, d);
				a = min(a, d);
			}
		}
	}
	return b - a;
}

void vertex() {
	opos = VERTEX;
}

void fragment() {
	float on = smoothstep(COLOR.g * 3.0 - 0.6, COLOR.g * 3.0, step_now + 0.001) * step(0.01, step_now);
	float h = COLOR.r * on;
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	vec3 glow = mix(vec3(0.42, 0.035, 0.004), vec3(0.95, 0.30, 0.04), smoothstep(0.1, 0.6, h));
	// 핵은 고른 노란 알전구가 아니라 식은 딱지가 갈라져 속이 비치는 돌(g1.3.558)
	float core = smoothstep(0.7, 0.95, h);
	if (core > 0.0) {
		float gap = 1.0 - smoothstep(0.03, 0.30, crust(opos * 9.0));
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		glow = mix(glow, mix(vec3(0.50, 0.07, 0.008), vec3(1.0, 0.52, 0.13), gap) * (0.45 + 0.55 * face), core);
	}
	EMISSION = glow * h * power * (0.9 + 0.1 * sin(TIME * 2.1));
}
