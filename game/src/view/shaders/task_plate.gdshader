// 공방 거상이 머리 위에 띄우는 「다음 할 일」 판(g1.3.897): 등 고리에서 떨어져 나온 돌판에 할 일을 홈으로 팠다.
// 전에는 노란 테두리의 네모 그림이라 화면 단추로 보였다. 홈은 가장자리가 그을고 속이 식은 딱지 틈으로 단다.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int task = 0;          // 1 원판 · 2 고리 · 3 부채 · 4 십자 · 5 점 셋 · 6 막대 셋 · 0 빈 판
uniform float heat = 0.5;      // 홈의 단 정도: 0 식음 · 1 지금 하는 일
uniform float cut = 0.0;       // 1 = 등 뒤를 맞아 갈라진 판
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float bar(vec2 p, vec2 h) {
	vec2 d = abs(p) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float mark(vec2 p) {
	if (task == 1) {
		return length(p) - 0.42;
	}
	if (task == 2) {
		return abs(length(p) - 0.42) - 0.10;
	}
	if (task == 3) {
		vec2 q = p - vec2(0.0, -0.50);
		float ang = atan(q.x, q.y);
		float slot = clamp(round(ang / 0.46), -1.0, 1.0) * 0.46;
		vec2 r = vec2(q.x * cos(slot) - q.y * sin(slot), q.x * sin(slot) + q.y * cos(slot));
		return bar(r - vec2(0.0, 0.62), vec2(0.055 + 0.10 * clamp((r.y - 0.24) / 0.76, 0.0, 1.0), 0.38)) - 0.02;
	}
	if (task == 4) {
		return min(bar(p, vec2(0.10, 0.56)), bar(p, vec2(0.56, 0.10))) - 0.02;
	}
	if (task == 5) {
		return min(length(p - vec2(0.0, 0.34)), min(length(p - vec2(-0.36, -0.26)), length(p - vec2(0.36, -0.26)))) - 0.19;
	}
	if (task == 6) {
		float d = 9.0;
		for (int i = -1; i <= 1; i++) {
			float c = float(i) * 0.40;
			d = min(d, bar(p - vec2(c, c * 0.55), vec2(0.10, 0.25)) - 0.02);
		}
		return d;
	}
	return 9.0;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec4 n = texture(noise_tex, p * 0.21 + seed);
	vec4 fine = texture(noise_tex, p * 0.75 - seed);
	// 이가 빠진 돌판: 모서리마다 다르게 깨졌다
	float chip = (n.r - 0.5) * 0.30 + (fine.g - 0.5) * 0.10;
	float box = max(abs(p.x) - 0.82, abs(p.y) - 0.82);
	float corner = (abs(p.x) + abs(p.y) - 1.36) * 0.7071;
	float edge = max(box, corner) + max(chip, -0.02);
	float split = 9.0;
	if (cut > 0.0) {
		split = abs(p.y - p.x * 0.7 - (n.g - 0.5) * 0.55) - 0.045 * cut;
		edge = max(edge, -split);
	}
	float aa = fwidth(edge) + 1e-4;
	float solid = 1.0 - smoothstep(-aa, aa, edge);
	vec3 rock = texture(rock_tex, p * 0.30 + seed * 0.7).rgb;
	float grain = dot(rock, vec3(0.33));
	// 모서리를 친 면: 위와 왼쪽이 밝고 아래가 어둡다
	vec2 slope = vec2(dFdx(edge), -dFdy(edge)) / aa;
	float bevel = smoothstep(-0.13, -0.01, edge);
	float light = 0.62 + bevel * dot(slope, normalize(vec2(-0.5, 0.86))) * 0.55;
	vec3 stone = mix(vec3(grain), rock, 0.35) * vec3(0.80, 0.78, 0.76) * light * 0.46;
	float g = mark(p) + (fine.r - 0.5) * 0.045;
	float in_groove = 1.0 - smoothstep(-0.012, 0.012, g);
	float lip = smoothstep(0.10, 0.0, g) * (1.0 - in_groove);
	stone *= 1.0 - 0.60 * lip;                                                    // 그을린 입술
	float depth = clamp(-g / 0.09, 0.0, 1.0);
	float shade_in = smoothstep(0.0, 0.05, -mark(p + vec2(-0.030, 0.055)));      // 홈 벽의 그늘은 위쪽 입술에서 진다
	float crust = smoothstep(0.42, 0.62, texture(noise_tex, p * 1.9 + seed * 1.3 + TIME * 0.012).r);
	float pulse = 0.88 + 0.12 * sin(TIME * 5.0) * step(0.9, heat);
	vec3 deep = vec3(0.020, 0.016, 0.015);
	vec3 warm = mix(vec3(0.55, 0.13, 0.03), vec3(1.0, 0.50, 0.14), clamp(depth * (1.15 - 0.8 * crust), 0.0, 1.0));
	vec3 core = mix(deep, warm * mix(0.16, 1.2, heat * heat) * pulse, smoothstep(0.02, 0.35, heat) * mix(0.25, 1.0, shade_in) * (1.0 - 0.55 * crust));
	vec3 col = mix(stone, core, in_groove);
	col += vec3(0.85, 0.36, 0.10) * exp(-max(g, 0.0) * 13.0) * (1.0 - in_groove) * heat * heat * 0.26;   // 홈에서 새어 돌에 닿는 빛
	ALBEDO = col * mix(0.62, 1.0, smoothstep(0.0, 0.3, heat));
	ALPHA = solid * fade;
}
