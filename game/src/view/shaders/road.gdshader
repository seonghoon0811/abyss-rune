// 큰길 포장(g1.2.5): 길 꺾은선을 따라 깐 띠 메시(MapView._build_paving).
// UV.x = 길 가운데에서 옆으로 거리(m, 한쪽은 -), UV.y = 길 따라 거리(m), UV2.y = 포장 반폭(m).
// 돌 줄이 길 방향에 맞춰 깔려 '줄 그은 띠'가 아니라 돌을 쌓아 만든 옛길로 보인다(디아블로4·라스트 에포크 길).
// 가장자리는 잡음으로 들쭉날쭉 잘라 내고(빠진 돌), 가운데도 군데군데 돌이 빠져 아래 흙(바닥 look "road")이 보인다.
// 수레바퀴 자국: 가운데에서 ±rut_off 두 줄을 살짝 어둡고 평평하게. 잿빛 세계 규칙대로 채도를 뺀다(이끼도 회녹색).
// g1.3.19: 야영지 문 앞은 사람들이 고쳐 쓴 길(빠진 돌 약 12%), 멀어질수록 버려진 옛길(약 30%, 가장자리도 더 부서짐).
//          빠진 자리 = 큰 무리(41m) + 몇 돌짜리 구멍(8.5m) + 돌 단위 들쭉날쭉 — '끝까지 똑같은 돌판'이던 것.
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
	float edge = UV2.y - across + wob * rag * 1.7 + grain * rag * 0.9;
	if (edge < 0.0) {
		discard;
	}
	// 빠진 돌: 큰 무리 + 몇 돌짜리 구멍 + 돌 단위 들쭉날쭉
	float hole = texture(noise_rg, wxz / 41.0 + vec2(0.37, 0.11)).r * 0.65
		+ texture(noise_rg, wxz / 8.5 + vec2(0.71, 0.29)).g * 0.35 + grain * 0.4;
	float thr = mix(holes_near, holes_far, decay);
	if (hole < thr) {
		discard;
	}
	vec2 uv = UV / tile;
	vec3 col = texture(albedo_tex, uv).rgb * tint;
	vec3 arm = texture(arm_tex, uv).rgb;
	vec3 nrm = texture(normal_tex, uv).rgb;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	// 바퀴 자국: 닳아 매끈하고 조금 어두운 두 줄
	float rut = exp(-pow((across - rut_off) / 0.24, 2.0));
	col *= 1.0 - rut * 0.16;
	nrm = mix(nrm, vec3(0.5, 0.5, 1.0), rut * 0.45);
	// 가장자리·구멍 둘레: 흙이 덮여 어둡고 평평해진다
	float soil = 1.0 - smoothstep(0.0, 0.45, edge) * smoothstep(thr, thr + 0.07, hole);
	col = mix(col, col * 0.62, soil);
	float big = texture(noise_rg, wxz / 260.0).g;
	ALBEDO = col * mix(0.82, 1.06, big) * mix(1.0, arm.r, 0.75);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), soil * 0.6);
	NORMAL_MAP_DEPTH = 1.4;
	ROUGHNESS = clamp(arm.g * 0.9 + rut * 0.1, 0.4, 1.0);
}
