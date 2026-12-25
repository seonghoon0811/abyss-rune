// 어미가 빠는 봉인(g1.3.706): 바닥에 박힌 둥근 돌판. 금은 가운데에서 자라고(lv 0~5), 금 속 깊은 곳에만 빛이 있다.
shader_type spatial;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float lv = 0.0;
uniform float sip = 0.0;         // 빨리는 동안 빛이 가운데로 흐른다

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p), a = atan(p.y, p.x);
	float n = texture(noise_tex, UV * 1.3).r, n2 = texture(noise_tex, UV * 4.0).g;
	float edge = 1.0 - smoothstep(0.84, 0.95, r + (n - 0.5) * 0.34 + (n2 - 0.5) * 0.08);
	float ring = min(abs(r - 0.80), min(abs(r - 0.56), abs(r - 0.30)));
	float cut = 1.0 - smoothstep(0.008, 0.022, ring);
	float spoke = abs(fract(a / 6.2832 * 12.0) - 0.5) / 12.0 * 6.2832 * r;
	cut = max(cut, (1.0 - smoothstep(0.008, 0.02, spoke)) * step(0.56, r) * step(r, 0.80));
	float reach = 0.16 + lv * 0.155 + 0.03 * sin(TIME * 3.0) * sip;     // 금이 닿은 곳
	float way = a / 6.2832 * 7.0 + (texture(noise_tex, vec2(r * 0.9, floor(a / 6.2832 * 7.0) * 0.37)).r - 0.5) * 2.2 * r;
	float gap = abs(fract(way) - 0.5) / 7.0 * 6.2832 * r;
	float wide = (0.012 + 0.016 * lv * 0.3) * (1.0 - smoothstep(reach * 0.35, reach, r)) + 0.0;
	float crack = (1.0 - smoothstep(wide * 0.45, wide + 0.004, gap)) * (1.0 - smoothstep(reach - 0.05, reach, r));
	crack = max(crack, 1.0 - smoothstep(0.045 + 0.012 * lv, 0.065 + 0.014 * lv, r + (n2 - 0.5) * 0.04));
	float band = step(0.30, r) + step(0.56, r) + step(0.80, r);           // 돌 하나하나 빛깔이 다르다
	float slab = fract(sin(floor(a / 6.2832 * 12.0 + (band == 2.0 ? 0.0 : 0.5)) * 12.9 + band * 78.2) * 43758.5);
	vec3 stone = mix(vec3(0.040, 0.036, 0.036), vec3(0.105, 0.092, 0.080), n) * (0.6 + 0.5 * n2) * mix(0.62, 1.20, slab);
	stone = mix(stone, vec3(0.030, 0.026, 0.024), smoothstep(0.52, 0.66, texture(noise_tex, UV * 2.1 + 0.4).r));   // 흙이 덮은 자리
	ALBEDO = mix(stone, vec3(0.012, 0.010, 0.010), max(cut * 0.75, crack));
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
	float flow = 0.6 + 0.4 * sin(r * 26.0 + TIME * 11.0);
	float deep = crack * (1.0 - smoothstep(0.0, wide * 0.7 + 0.03, gap * step(0.07, r)));
	EMISSION = vec3(0.95, 0.74, 0.36) * deep * mix(0.75, 0.5 + 2.2 * flow, sip) * (0.7 + 0.3 * n2);
	ALPHA = edge;
}
