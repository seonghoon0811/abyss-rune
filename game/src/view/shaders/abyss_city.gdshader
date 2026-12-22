// 발밑에 묻힌 수도(기획서 20 「발밑의 수도」): 집 수천 채를 한 재질로. 불빛을 받지 않고 셰이더가 직접 칠한다
// (수백 m 아래라 게임 불빛·안개가 닿지 않는다): 도시 가운데에서 올라오는 노을빛 + 위에서 내려앉는 어스름 + 거리 먼지.
// 창은 작은 해 원반. wave_r까지만 켜져 있어, 가까운 곳에서 먼 곳으로 차례로 켜진다. dark = 내가 끈 거리(켜지지 않는 줄).
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 core = vec3(-210.0, -240.0, -246.0);   // 도시 가운데(빛이 올라오는 곳)
uniform vec3 origin = vec3(2.0, 0.0, -34.0);        // 내가 선 자리(여기서부터 켜진다)
uniform float wave_r = 0.0;          // 켜진 거리(m)
uniform float lit_share = 0.55;      // 켜지는 창의 몫
uniform vec4 dark_line = vec4(0.0);  // 켜지지 않는 거리: 방향(xz) · 반폭(m) · 세기
uniform vec3 stone_col : source_color = vec3(0.34, 0.33, 0.34);
uniform vec3 sand_col : source_color = vec3(0.55, 0.47, 0.37);
uniform vec3 dusk_top : source_color = vec3(0.33, 0.39, 0.50);
uniform vec3 core_glow : source_color = vec3(1.0, 0.62, 0.30);
uniform vec3 haze_far : source_color = vec3(0.50, 0.36, 0.24);
uniform vec3 haze_low : source_color = vec3(0.085, 0.108, 0.150);
uniform float haze_k = 0.0034;
uniform float breath = 0.0;          // 이 나라의 긴 박자: 창빛 물결(0~1)
uniform float alone = 0.0;           // 1 = 창 하나만 켜짐(첫 장면의 뒷거리: 모두 꺼져 있다)

varying vec3 wpos;
varying vec3 wnrm;
varying flat float seed;

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	seed = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 n = normalize(wnrm);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 to_core = core - wpos;
	float dc = length(to_core);
	// 돌 · 모래
	float no = texture(noise_rg, wpos.xz * 0.013 + wpos.y * 0.009).r;
	float fine = texture(noise_rg, (wpos.xz + wpos.y * vec2(0.6, 0.8)) * 0.09).g;
	vec3 stone = stone_col * mix(0.7, 1.25, no) * mix(0.82, 1.12, fine) * mix(0.85, 1.12, seed);
	float up = smoothstep(0.5, 0.9, n.y);
	float cover = up * smoothstep(0.28, 0.62, no * 0.6 + fine * 0.4 + 0.12);
	vec3 col = mix(stone, sand_col * mix(0.8, 1.1, fine), cover);
	// 빛: 위 = 어스름, 가운데 쪽을 본 면 = 노을, 밑동 = 가려짐(COLOR.g)
	float face = max(dot(n, to_core / dc), 0.0);
	float reach = 1.0 / (1.0 + dc * dc * 0.000028);
	vec3 light = dusk_top * (0.55 + 0.75 * max(n.y, 0.0)) + core_glow * (face * 1.5 + 0.10) * reach;
	col *= light * mix(0.35, 1.0, COLOR.g);
	// 창
	if (COLOR.r > 0.5) {
		vec2 cell = vec2(6.0, 7.5);
		vec2 uv = UV / cell;
		vec2 id = floor(uv);
		vec2 q = (fract(uv) - 0.5) * cell;
		// 벽기둥: 창 사이마다 선 두 줄 홈과 층 띠 — 멀리서도 지은 것으로 읽힌다
		float px = abs(fract(UV.x / cell.x) - 0.5) * cell.x;       // 0 = 창 가운데, 3 = 칸 끝
		float pil = smoothstep(2.15, 2.25, px);
		float groove = smoothstep(0.0, 0.18 + fwidth(UV.x), abs(px - 2.2));
		float band = 1.0 - smoothstep(0.18, 0.30 + fwidth(UV.y), abs(q.y + 3.2));
		col *= mix(0.80, 1.16, pil) * mix(0.62, 1.0, groove) * (1.0 + 0.35 * band);
		float hh = h21(id + seed * 91.0);
		float rad = mix(1.15, 1.7, h21(id + 7.7 + seed * 13.0));
		float d = length(q) - rad;
		float aa = max(fwidth(UV.x), fwidth(UV.y));
		float disc = 1.0 - smoothstep(-aa * 0.5, aa * 0.5 + 0.02, d);
		float ring = 1.0 - smoothstep(0.10, 0.10 + aa, abs(d - 0.32));
		vec2 rel = wpos.xz - origin.xz;
		float dr = length(rel) + hh * 22.0 - abs(wpos.y) * 0.15;
		float on = step(hh, lit_share) * smoothstep(0.0, 9.0, wave_r - dr);
		// 내가 끈 거리 하나: 켜지지 않는 줄
		float side = abs(rel.x * dark_line.y - rel.y * dark_line.x);
		float ahead = step(0.0, dot(rel, dark_line.xy));
		on *= 1.0 - dark_line.w * ahead * (1.0 - smoothstep(dark_line.z * 0.75, dark_line.z, side));
		on *= 1.0 - alone;
		// 긴 박자: 물결이 지나는 자리의 창이 잠깐 가라앉는다
		float ripple = exp(-pow((dr - breath * 620.0) / 34.0, 2.0)) * step(0.001, breath) * step(breath, 0.999);
		on *= 1.0 - 0.8 * ripple;
		vec3 gold = mix(vec3(1.0, 0.56, 0.20), vec3(1.0, 0.80, 0.46), h21(id * 1.7 + seed));
		col = mix(col, vec3(0.018, 0.016, 0.018), disc * 0.85);
		col = mix(col, col * 1.7, ring * 0.6);
		col += gold * disc * on * mix(0.6, 1.3, h21(id + 3.1));
		// 창빛이 둘레 벽에 번짐
		col += gold * on * 0.10 * exp(-max(d, 0.0) * 1.1);
	}
	// 도관 줄(사슬·성문 홈): 옅은 흰 금빛
	col += vec3(1.0, 0.82, 0.55) * COLOR.b * mix(0.35, 0.75, smoothstep(0.0, 60.0, wave_r));
	// 먼지: 멀수록 짙고, 가운데 쪽은 노을빛 · 위쪽은 어스름
	vec3 vd = normalize(wpos - CAMERA_POSITION_WORLD);
	float to_c = max(dot(vd, normalize(core - CAMERA_POSITION_WORLD)), 0.0);
	vec3 haze = mix(haze_low, haze_far, pow(to_c, 34.0) * 0.8);
	float drift = texture(noise_rg, wpos.xz * 0.0035 + vec2(TIME * 0.0012, 0.0)).r;
	float t = 1.0 - exp(-max(dist - 24.0, 0.0) * haze_k * mix(0.75, 1.3, drift));
	ALBEDO = mix(col, haze, t);
}
