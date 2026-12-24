shader_type spatial;
// 흐르는 강(큰 들판 왕의 다리): 거의 검은 물 위로 결이 물길을 따라 길게 눕고, 달빛 하늘이 물결에 끊겨 비친다.
// 물가 2m는 얕아 바닥 자갈과 옅은 물거품이 보인다. UV.x = 물길 폭(0~1), UV.y = 물길을 따라 간 거리(m), UV2.x = 폭(m).

uniform float energy = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky = vec3(0.2, 0.235, 0.29);
uniform float speed = 0.9;                    // m/s — 반쯤 마른 강이라 느리다

varying float wide;

void vertex() {
	wide = UV2.x;
}

// 물길을 따라 길게 늘인 물결 높이
float hgt(vec2 m, float t) {
	float a = texture(noise_tex, vec2(m.x * 0.21, (m.y - t * speed) * 0.052)).r;
	float b = texture(noise_tex, vec2(m.x * 0.52 + 0.37, (m.y - t * speed * 1.35) * 0.16)).r;
	float c = texture(noise_tex, vec2(m.x * 1.3, (m.y - t * speed * 1.7) * 0.55)).r;
	return a * 0.5 + b * 0.33 + c * 0.17;
}

void fragment() {
	float t = TIME;
	vec2 m = vec2((UV.x - 0.5) * wide, UV.y);
	float h = hgt(m, t);
	float e = 0.12;
	vec2 g = vec2(hgt(m + vec2(e, 0.0), t) - h, hgt(m + vec2(0.0, e), t) - h) / e;
	NORMAL = normalize(NORMAL + (TANGENT * g.x + BINORMAL * g.y) * 0.55);
	float edge = (0.5 - abs(UV.x - 0.5)) * wide;                 // 물가에서 거리(m)
	float bank = 1.0 - smoothstep(0.4, 3.4, edge + (h - 0.5) * 2.4);
	float foam = smoothstep(0.6, 0.72, h + bank * 0.17) * smoothstep(0.15, 0.7, bank);
	// 달빛 하늘이 비치는 결: 물결의 등성이만 밝다
	float crest = smoothstep(0.5, 0.68, h);
	vec3 deep = vec3(0.010, 0.017, 0.021);
	ALBEDO = mix(deep, vec3(0.075, 0.07, 0.06) * (0.6 + 0.8 * h), bank * 0.8);
	ALBEDO = mix(ALBEDO, vec3(0.34, 0.36, 0.38), foam * 0.5);
	ROUGHNESS = mix(0.12, 0.5, bank);
	SPECULAR = 0.6;
	float fr = pow(abs(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.0);
	EMISSION = sky * (0.03 + 0.17 * crest + 0.35 * fr) * (1.0 - bank * 0.7) * energy;
}
