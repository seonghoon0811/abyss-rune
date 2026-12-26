// 큰길 포장(g1.2.5): 길 꺾은선을 따라 깐 띠 메시(MapView._build_paving).
// UV.x = 길 가운데에서 옆으로 거리(m, 한쪽은 -), UV.y = 길 따라 거리(m), UV2.y = 포장 반폭(m).
// 돌 줄이 길 방향에 맞춰 깔려 '줄 그은 띠'가 아니라 돌을 쌓아 만든 옛길로 보인다(디아블로4·라스트 에포크 길).
// 가장자리는 잡음으로 들쭉날쭉 잘라 내고(빠진 돌), 가운데도 군데군데 돌이 빠져 아래 흙(바닥 look "road")이 보인다.
// 수레바퀴 자국: 가운데에서 ±rut_off 두 줄을 살짝 어둡고 평평하게. 잿빛 세계 규칙대로 채도를 뺀다(이끼도 회녹색).
// g1.3.19: 야영지 문 앞은 사람들이 고쳐 쓴 길(빠진 돌 약 12%), 멀어질수록 버려진 옛길(약 30%, 가장자리도 더 부서짐).
//          빠진 자리 = 큰 무리(41m) + 몇 돌짜리 구멍(8.5m) + 돌 단위 들쭉날쭉 — '끝까지 똑같은 돌판'이던 것.
// g1.3.264(12-22 성훈 님 「풀과 돌길 경계가 가위로 오린 듯」): 잡음 선이 돌 한가운데를 잘라 풀 융단에 바로 붙던 것 →
//          ① 경계가 줄눈을 따라 간다(돌은 통째로 남거나 통째로 빠짐) ② 가장자리 띠(edge_band)는 돌이 성기게 빠지고
//          ③ 남은 돌 틈·가장자리 돌 위로 마른 풀이 자라고 흙이 덮인다(풀 질감·색 = 땅 덮개 풀과 같은 것).
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float tile = 3.6;            // 질감 한 장이 덮는 길이(m) — 돌 하나 약 30cm
uniform vec3 tint : source_color = vec3(0.45, 0.44, 0.43);
uniform float saturation = 0.35;
uniform float ragged = 0.9;          // 가장자리 들쭉날쭉 폭(m)
uniform float holes_near = 0.31;     // 야영지 쪽 빠진 돌 문턱(약 12%)
uniform float holes_far = 0.43;      // 먼 옛길 빠진 돌 문턱(약 30%)
uniform vec2 decay_range = vec2(25.0, 150.0);   // 길 따라 거리(m): 여기서부터 여기까지 점점 버려진 길
uniform float rut_off = 0.9;         // 바퀴 자국 자리(가운데에서 m)
// g1.3.84 줄눈의 모래·흙(POE2 모래 덮인 포장): 바탕색을 올리자(51 → 88) 돌 사이 어두운 줄눈이 타일 격자처럼 떴다 →
// 줄눈(가림 지도가 어두운 곳)과 군데군데 얼룩을 길 밑 바닥(look "road")의 흙으로 채운다. sand_fill = 0이면 꺼짐.
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 sand_tint : source_color = vec3(0.5);
uniform float sand_scale = 3.0;
uniform float sand_sat = 0.3;
uniform float sand_fill = 0.0;
uniform float edge_follow = 0.5;    // 경계가 줄눈을 따라가는 세기(m) — 돌 몸 +, 줄눈 -
uniform float edge_band = 1.1;      // 가장자리 띠 폭(m): 여기서 돌이 성기고 틈에 풀
uniform float edge_holes = 0.16;    // 가장자리 띠 끝에서 빠진 돌 문턱을 이만큼 올림
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 grass_tint : source_color = vec3(0.5);
uniform float grass_s = 2.2;
uniform float grass_sat = 0.6;
uniform float grass_k = 0.0;        // 0 = 틈 풀 없음

varying vec2 wxz;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float across = abs(UV.x);
	float wob = texture(noise_rg, wxz / 13.0).g - 0.5;
	float grain = texture(noise_rg, wxz / 1.7).r - 0.5;
	float decay = smoothstep(decay_range.x, decay_range.y, UV.y);
	float rag = ragged * (1.0 + 0.6 * decay);
	vec2 uv = UV / tile;
	vec3 arm = texture(arm_tex, uv).rgb;
	float stone = smoothstep(0.8, 0.93, arm.r);   // 1 = 돌 몸, 0 = 줄눈
	float edge = UV2.y - across + wob * rag * 1.7 + grain * rag * 0.9 + (stone - 0.5) * edge_follow;
	if (edge < 0.0) {
		discard;
	}
	float band = 1.0 - smoothstep(0.0, edge_band, edge);
	// 빠진 돌: 큰 무리 + 몇 돌짜리 구멍 + 돌 단위 들쭉날쭉(구멍 둘레도 줄눈을 따라)
	float hole = texture(noise_rg, wxz / 41.0 + vec2(0.37, 0.11)).r * 0.65
		+ texture(noise_rg, wxz / 8.5 + vec2(0.71, 0.29)).g * 0.35 + grain * 0.4 + (stone - 0.5) * 0.14;
	float thr = mix(holes_near, holes_far, decay) + band * band * edge_holes;
	if (hole < thr) {
		discard;
	}
	vec3 col = texture(albedo_tex, uv).rgb * tint;
	vec3 nrm = texture(normal_tex, uv).rgb;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	float sm = 0.0;
	if (sand_fill > 0.0) {
		float joint = smoothstep(0.91, 0.8, arm.r);
		float drift = smoothstep(0.55, 0.78, texture(noise_rg, wxz / 2.3 + vec2(0.13, 0.57)).r * 0.75 + grain * 0.5) * 0.7;
		sm = clamp(max(joint, drift) * sand_fill, 0.0, 1.0);
		vec3 sc = texture(sand_tex, wxz / sand_scale).rgb * sand_tint;
		sc = mix(vec3(dot(sc, vec3(0.299, 0.587, 0.114))), sc, sand_sat);
		col = mix(col, sc, sm);
		nrm = mix(nrm, vec3(0.5, 0.5, 1.0), sm * 0.8);
	}
	// 바퀴 자국: 닳아 매끈하고 조금 어두운 두 줄
	float rut = exp(-pow(abs((across - rut_off) / 0.24), 2.0));
	col *= 1.0 - rut * 0.16;
	nrm = mix(nrm, vec3(0.5, 0.5, 1.0), rut * 0.45);
	// 가장자리·구멍 둘레: 흙이 덮여 어둡고 평평해진다
	float soil = 1.0 - smoothstep(0.0, 0.45, edge) * smoothstep(thr, thr + 0.07, hole);
	col = mix(col, col * 0.62, soil);
	// 돌 틈·가장자리 풀(g1.3.264): 가장자리 띠의 줄눈은 거의 다, 길 안쪽은 드문 무리만 · 띠 끝 돌 위로도 풀이 덮어 넘어온다
	float gk = 0.0;
	if (grass_k > 0.0) {
		float gn = texture(noise_rg, wxz / 3.1 + vec2(0.41, 0.93)).r + grain * 0.35;
		float joint = 1.0 - stone;
		gk = joint * clamp(band * 1.3 + smoothstep(0.62, 0.8, gn) * 0.5, 0.0, 1.0)
			+ band * band * smoothstep(0.5, 0.72, gn) * 0.85;
		gk = clamp(gk * grass_k, 0.0, 1.0);
		vec3 gc = texture(grass_tex, wxz / grass_s).rgb * grass_tint;
		gc = mix(vec3(dot(gc, vec3(0.299, 0.587, 0.114))), gc, grass_sat);
		col = mix(col, gc, gk);
	}
	float big = texture(noise_rg, wxz / 260.0).g;
	ALBEDO = col * mix(0.82, 1.06, big) * mix(1.0, arm.r, 0.75 * (1.0 - max(sm, gk)));
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), max(soil * 0.6, gk * 0.7));
	NORMAL_MAP_DEPTH = 1.4;
	ROUGHNESS = clamp(arm.g * 0.9 + rut * 0.1, 0.4, 1.0);
}
