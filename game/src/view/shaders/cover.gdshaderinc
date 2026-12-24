// 땅 덮개(g1.3.98, 시안 a01 「잿빛 들판」의 누렇게 시든 풀 · a02 룬 이끼 숲의 어두운 이끼 바닥 · a08 광산 길 자갈).
// 바닥(ground_core)·지형(terrain)이 함께 쓴다 — 이 파일을 부르기 전에 noise_rg를 선언해 둘 것.
// 어떤 덮개인가 = 꼭짓점 색(MapView가 구역 cover로 굽고 흐린 무게: r 풀 · g 이끼 · b 자갈 — 구역 경계에서 부드럽게 바뀜),
// 얼마나 덮나 = cover(바닥 look마다 — 풀밭은 거의 다, 흙길은 가장자리·틈만). 덮인 곳과 맨땅은 큰 덩이(약 4m)와
// 잔 결(약 1m) 잡음으로 나눠 '칠한 판'이 아니라 풀숲 사이로 흙이 보이게 한다.
// 채도는 잿빛 세계 규칙(SAT_K)을 거치지 않고 덮개마다 따로(시안 a01 풀은 누런빛 C 9~14가 남아 있다).
uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_tint : source_color = vec3(1.0);
uniform vec3 moss_tint : source_color = vec3(1.0);
uniform vec3 gravel_tint : source_color = vec3(1.0);
uniform float grass_s = 2.2;     // 질감 한 장 길이(m)
uniform float moss_s = 1.5;
uniform float gravel_s = 1.1;
uniform float grass_sat = 0.75;
uniform float moss_sat = 0.45;
uniform float gravel_sat = 0.4;
uniform float moss_floor = 0.0;   // 바닥 look이 적게 덮어도 이만큼은 덮음(숲길도 이끼가 군데군데 · 광산 길은 자갈길)
uniform float gravel_floor = 0.0;
uniform float cover = 0.0;       // 덮는 양(0 = 덮개 없음)
uniform float cover_rim = 0.0;   // 바닥 모양 가장자리에 더 덮는 양(흙길 = 가운데는 맨흙, 가장자리로 갈수록 풀 — 시안 a01 길섶)

vec3 cover_sat(vec3 c, float s) {
	return mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, s);
}

// w = 덮개 무게(꼭짓점 색), amt = 덮는 양 → 덮인 정도(0~1). col·nrm = 덮개 색(선형)과 법선(0~1, 접선 공간 xy = 세계 x·z).
float cover_layer(vec2 xz, vec3 w, float amt, out vec3 col, out vec3 nrm) {
	col = vec3(0.0);
	nrm = vec3(0.5, 0.5, 1.0);
	float wt = w.r + w.g + w.b;
	if (amt <= 0.0 || wt < 0.02) {
		return 0.0;
	}
	vec3 c = vec3(0.0);
	vec3 n = vec3(0.0);
	if (w.r > 0.01) {
		vec2 u = xz / grass_s;
		c += cover_sat(texture(grass_alb, u).rgb * grass_tint, grass_sat) * w.r;
		n += texture(grass_nor, u).rgb * w.r;
	}
	if (w.g > 0.01) {
		vec2 u = xz / moss_s;
		c += cover_sat(texture(moss_alb, u).rgb * moss_tint, moss_sat) * w.g;
		n += texture(moss_nor, u).rgb * w.g;
	}
	if (w.b > 0.01) {
		vec2 u = xz / gravel_s;
		c += cover_sat(texture(gravel_alb, u).rgb * gravel_tint, gravel_sat) * w.b;
		n += texture(gravel_nor, u).rgb * w.b;
	}
	col = c / wt;
	nrm = n / wt;
	// g1.3.264 덮개 얼룩: 시든 풀(누름) · 밟혀 눕고 젖은 풀(어둡고 잿빛) · 마른 짚(밝음)을 약 3~8m 덩이로 —
	// 한 가지 색 융단(12-22 「주황 카펫」)이 안 되게. 어두운 덩이는 채도도 뺀다.
	float pv = texture(noise_rg, xz / 5.3 + vec2(0.19, 0.83)).g * 0.65 + texture(noise_rg, xz / 1.9 + vec2(0.57, 0.41)).r * 0.35;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(mix(vec3(lum), col, 0.55) * 0.84, col * 1.12, smoothstep(0.3, 0.72, pv));
	float v = texture(noise_rg, xz / 30.0 + vec2(0.37, 0.11)).r * 0.6 + texture(noise_rg, xz / 6.5 + vec2(0.71, 0.29)).g * 0.25
		+ texture(noise_rg, xz / 2.1 + vec2(0.33, 0.67)).r * 0.15;   // 작은 맨땅 구멍(약 1~2m)도
	float t = clamp((v - 0.3) / 0.4, 0.0, 1.0);
	// 자갈은 풀밭처럼 다 덮지 않는다: 고른 자갈판(12-23) 대신 드러난 바위와 흙 사이에 모인다
	float a = max(amt * (1.0 - 0.62 * w.b / wt), (w.g * moss_floor + w.b * gravel_floor) / wt) * min(wt, 1.0);
	// 덮인 곳·맨땅 경계를 덮개 무늬 자체로 들쭉날쭉하게(풀잎·자갈 알이 경계 밖으로 삐져나옴 — 둥근 얼룩 판이 안 되게)
	float detail = clamp(dot(col, vec3(0.2126, 0.7152, 0.0722)) / 0.2, 0.0, 1.0);
	a += (detail - 0.5) * 0.45 * smoothstep(0.0, 0.2, a);
	return smoothstep(t - 0.06, t + 0.06, a);
}
