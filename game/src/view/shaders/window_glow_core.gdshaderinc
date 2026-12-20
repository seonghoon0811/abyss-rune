// 불 켜진 창·등불 유리(g1.3.90, 그래픽 컨셉 대조표 3줄 「보이는 빛원」 · 시안 b02 광장의 불 켜진 창, o01 룬 등불).
// 예전 window_glow = 한 가지 주황 발광(세기 0.75) → 가까이서는 주황 판지, 게임 카메라에서는 어두운 점으로만 읽혔다.
// 여기서는 방 안 불빛처럼: 아래(화로·촛불 높이)가 밝고 노랗고 위로 갈수록 붉고 어둡게, 창마다 밝기·깜박임이 조금씩 다르고,
// 안쪽 얼룩(보는 방향으로 조금 밀린 잡음)이 깊이를 주며, 비스듬히 보면 유리가 어두운 하늘을 비춰 조금 죽는다.
// 빛(OmniLight)은 내지 않는다 — 땅에 번지는 창빛은 MapView 웅덩이(_pools)가 맡는다(불빛 수 예산을 쓰지 않게).
// 본문(window_glow.gdshader · 가림 처리 사본 window_glow_occ.gdshader가 같이 씀)

uniform vec4 glow : source_color = vec4(1.0, 0.5, 0.2, 1.0);    // 위쪽·가장자리(붉은 주황)
uniform vec4 core : source_color = vec4(1.0, 0.74, 0.42, 1.0);  // 아래 불가(노란 호박)
uniform float energy = 1.0;
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

uniform float lattice = 1.0;   // 납 띠 격자(작은 유리 칸) 세기 — 0이면 통유리

varying vec3 wpos;
varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#ifdef WINDOW_OCC
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
#endif
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// 창마다 다른 씨앗(2m 칸) — 밝기·깜박임 빠르기
	vec2 cell = floor(wpos.xz * 0.5);
	float seed = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	// 방 높이: 바닥 화로·촛불 쪽(1.2m 아래)이 밝고 지붕 쪽(2.6m)이 어둡다
	float h = clamp((lpos.y - 1.1) / 1.6, 0.0, 1.0);
	float room = mix(1.35, 0.5, h * h * (3.0 - 2.0 * h));
	// 안쪽 얼룩: 보는 방향으로 밀린 잡음(유리 너머 방 안이 있는 듯)
	vec2 uv = (wpos.xz + vec2(wpos.y * 0.6, -wpos.y * 0.4)) * 0.45 - VIEW.xy * 0.12;
	float n = texture(noise_tex, uv + vec2(seed * 7.0, seed * 3.0)).g;
	float inner = mix(0.62, 1.22, smoothstep(0.3, 0.75, n));
	// 작은 유리 칸(납 띠, 시안 b02·a01r의 격자 창): 창이 보는 축에 맞춘 모델 좌표로 0.19 × 0.24m 칸 — 통유리는 주황 판지처럼 보였다
	float u = abs(lnrm.z) > abs(lnrm.x) ? lpos.x : lpos.z;
	vec2 cuv = vec2(u / 0.19, lpos.y / 0.24);
	vec2 cf = abs(fract(cuv) - 0.5) * vec2(0.19, 0.24);   // 칸 가운데에서 m
	float lead = 1.0 - smoothstep(0.006, 0.012, min(0.095 - cf.x, 0.12 - cf.y));
	lead *= 1.0 - smoothstep(0.02, 0.05, fwidth(u) + fwidth(lpos.y));   // 멀면 띠가 화소보다 가늘어 반짝이므로 지움
	inner *= 1.0 - lattice * lead * 0.8;
	// 불빛 깜박임(창마다 다른 박자, 진폭은 작게 — 번쩍이면 눈에 거슬린다)
	float fl = 0.9 + 0.06 * sin(TIME * (4.7 + seed * 2.3) + seed * 31.0) + 0.04 * sin(TIME * (10.3 + seed * 3.1) + seed * 13.0);
	float k = room * inner;
	vec3 col = mix(glow.rgb, core.rgb, smoothstep(0.75, 1.25, k));
	float graze = mix(0.6, 1.0, smoothstep(0.05, 0.45, ndv));
	ALBEDO = vec3(0.035, 0.028, 0.022);
	ROUGHNESS = 0.3;
	SPECULAR = 0.5;
	EMISSION = col * energy * k * fl * graze * (0.72 + 0.28 * seed);
}
