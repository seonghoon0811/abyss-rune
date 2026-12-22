// 지도 선 그림(g1.3.53, 작은 지도·Tab 지도 공용): 디아블로4·POE식 '윤곽선 지도'.
// TEXTURE = 가 본 곳 그림(알파 = 본 곳, 경계는 부드럽게 번짐), base_tex = 지도 전체 구조(R 갈 수 있는 곳, G 길, B 건물·막힌 곳).
// 같은 크기·같은 UV. 갈 수 있는 곳의 가장자리 = R 값 0.5 등고선(겹선형 보간이라 계단 없이 매끄럽다) → 화면 px 굵기로 그린다.
// 안개 경계에는 선을 긋지 않는다(구조는 늘 base_tex에서 읽고, 가 본 곳은 알파로만 가린다).
shader_type canvas_item;

uniform sampler2D base_tex : filter_linear, repeat_disable;
uniform vec4 fill_col : source_color = vec4(0.15, 0.135, 0.12, 1.0);
uniform float fill_a = 0.55;
uniform vec4 road_col : source_color = vec4(0.42, 0.37, 0.3, 1.0);
uniform vec4 water_col : source_color = vec4(0.16, 0.27, 0.33, 1.0);   // 강: 갈 수 없는데 길 칸이 켜진 곳
uniform float road_a = 0.55;
uniform vec4 line_col : source_color = vec4(0.92, 0.85, 0.68, 1.0);
uniform float line_a = 0.95;
uniform float line_w = 1.4;      // 가장자리 선 굵기(화면 px)
uniform float shade_a = 0.6;     // 선 밑 검은 그늘
uniform float glow_a = 0.3;      // 가장자리 안쪽 빛 띠
uniform float block_a = 0.5;     // 건물·막힌 곳 안쪽 칠(테두리는 갈 수 있는 곳 선이 이미 긋는다)
uniform vec4 block_col : source_color = vec4(0.36, 0.31, 0.24, 1.0);

// 등고선: v가 0.5인 곳에서 화면 px 거리 d를 재서 굵기 w의 선. 기울기(gpx = 화면 1px당 v 변화)는 이웃 칸으로 직접 구한다
// (fwidth는 2×2 묶음 단위라 대각선에서 선이 한 칸씩 굵었다 가늘었다 해 점선처럼 보였다).
float contour(float v, float gpx, float w) {
	float d = abs(v - 0.5) / max(gpx, 1e-4);
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 1.0, d);
}

void fragment() {
	float seen = smoothstep(0.1, 0.9, texture(TEXTURE, UV).a);
	vec4 s = texture(base_tex, UV);
	// 3×3 천막 필터로 한 번 고른 값에서 등고선을 뽑는다 — 0.5m 칸 계단이 대각선에서 점선처럼 끊겨 보이지 않게
	vec2 t1 = TEXTURE_PIXEL_SIZE;
	float r_e = texture(base_tex, UV + vec2(t1.x, 0)).r;
	float r_w = texture(base_tex, UV - vec2(t1.x, 0)).r;
	float r_s = texture(base_tex, UV + vec2(0, t1.y)).r;
	float r_n = texture(base_tex, UV - vec2(0, t1.y)).r;
	float r_se = texture(base_tex, UV + t1).r;
	float r_nw = texture(base_tex, UV - t1).r;
	float r_ne = texture(base_tex, UV + vec2(t1.x, -t1.y)).r;
	float r_sw = texture(base_tex, UV + vec2(-t1.x, t1.y)).r;
	float walk = (s.r * 4.0 + (r_e + r_w + r_s + r_n) * 2.0 + r_se + r_nw + r_ne + r_sw) / 16.0;
	// 소벨 기울기(칸당) × 화면 1px이 몇 칸인지 = 화면 px당 변화
	vec2 g = vec2((r_ne + 2.0 * r_e + r_se) - (r_nw + 2.0 * r_w + r_sw),
		(r_sw + 2.0 * r_s + r_se) - (r_nw + 2.0 * r_n + r_ne)) / 8.0;
	float tpp = max(length(dFdx(UV) / t1), length(dFdy(UV) / t1));
	float gpx = length(g) * tpp;
	vec2 px = TEXTURE_PIXEL_SIZE * 2.2;
	float blur = (texture(base_tex, UV + vec2(px.x, 0)).r + texture(base_tex, UV - vec2(px.x, 0)).r
		+ texture(base_tex, UV + vec2(0, px.y)).r + texture(base_tex, UV - vec2(0, px.y)).r) * 0.25;
	float inside = smoothstep(0.4, 0.6, walk);
	float glow = clamp((walk - blur) * 3.0, 0.0, 1.0) * inside;
	float line = contour(walk, gpx, line_w);
	float shade = contour(walk, gpx, line_w + 3.0);
	float bl = smoothstep(0.4, 0.6, s.b) * block_a;
	vec3 col = fill_col.rgb;
	float a = inside * fill_a;
	col = mix(col, road_col.rgb, s.g * inside * road_a);
	float water = smoothstep(0.4, 0.6, s.g) * (1.0 - smoothstep(0.05, 0.3, max(s.r, s.b)));
	col = mix(col, water_col.rgb, water);
	a = max(a, water * 0.62);
	col = mix(col, line_col.rgb, glow * glow_a);
	a = max(a, glow * glow_a);
	col = mix(col, vec3(0.0), shade * shade_a);
	a = max(a, shade * shade_a);
	col = mix(col, block_col.rgb, bl);
	a = max(a, bl * 0.8);
	// g1.3.100 벽은 실선으로(성훈 님 12-21 「미니맵엔 갈 수 있는 길처럼 보이는데 못 가」): 얇은 돌담·목책이 둘레 윤곽선
	// 두 줄 + 빈 속으로 그려져 '좁은 길'처럼 읽혔다. 막힌 곳 가장자리 2칸 안은 선 색으로 꽉 채운다 → 얇은 벽은 굵은 한 줄,
	// 큰 건물은 굵은 테 + 어두운 속(건물 칸).
	float b_blur = (texture(base_tex, UV + vec2(px.x, 0)).b + texture(base_tex, UV - vec2(px.x, 0)).b
		+ texture(base_tex, UV + vec2(0, px.y)).b + texture(base_tex, UV - vec2(0, px.y)).b) * 0.25;
	float wall_rim = smoothstep(0.3, 0.6, s.b) * (1.0 - smoothstep(0.7, 1.0, b_blur));
	col = mix(col, line_col.rgb * 0.92, wall_rim * line_a);
	a = max(a, wall_rim * line_a);
	col = mix(col, line_col.rgb, line * line_a);
	a = max(a, line * line_a);
	COLOR = vec4(col, a * seen * COLOR.a);
}
