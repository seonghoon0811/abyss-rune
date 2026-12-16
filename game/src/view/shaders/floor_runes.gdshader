// 지하 바닥 룬 무늬(g1.3.62) — 걷는 곳에만 깔리는 얇은 덧판(MapView._build_floor_runes).
// kind 0 = 가라앉은 룬 공방: 이음매 없는 검은 석재 바닥에 새긴 회로 홈(아트 규칙 0-7).
//          대부분 죽은 홈(어두운 선), 군데군데 아직 살아 있는 회로가 금빛으로 흐른다 — "회로는 아직 살아 있고".
// kind 1 = 작은 심연(균열): 뒤틀린 룬이 땅을 타고 번진 자줏빛 실금(#9a5a86 계열, 아트 규칙 0-4).
//          갈라진 금 둘레는 검게 그을리고, 금 속은 느리게 숨 쉬듯 밝아졌다 어두워진다.
// 빛 섞기는 보통 섞기(blend_mix) + 그림자 없음(unshaded) — 웹(sRGB)·고급(선형) 어디서나 같은 색(더하기 아님).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D walk_mask : filter_linear, repeat_disable;   // 걷는 곳 = 1(1m 한 칸)
uniform vec2 b_pos;
uniform vec2 b_size;
uniform int kind = 0;
uniform vec3 live_col : source_color = vec3(1.0, 0.62, 0.22);
uniform vec3 rift_col : source_color = vec3(0.72, 0.36, 0.64);
uniform float energy = 1.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 정수 해시 — 내장 그래픽(Intel·ANGLE)에서 칸 경계가 끊기지 않게(g1.3.37 교훈)
#include "res://src/view/shaders/hash.gdshaderinc"

float h21(vec2 p) {
	return hash21(p);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), u.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), u.x), u.y);
}

// 회로 홈: 1.5m 격자의 변을 무작위로 켜고(약 4할), 꼭짓점 일부에 작은 고리(마디)
vec2 circuit(vec2 x) {
	vec2 g = x / 2.1;
	vec2 f2 = fract(g + 0.5) - 0.5;      // 가장 가까운 격자선까지
	float w = 0.014;
	float hs = step(h21(vec2(floor(g.x), round(g.y))), 0.3);
	float vs = step(h21(vec2(round(g.x), floor(g.y)) + vec2(101.0, 7.0)), 0.3);
	float lh = hs * (1.0 - smoothstep(w, w * 1.9, abs(f2.y)));
	float lv = vs * (1.0 - smoothstep(w, w * 1.9, abs(f2.x)));
	float r = length(f2);
	float node = step(h21(round(g) + vec2(13.0, 3.0)), 0.2) * (1.0 - smoothstep(0.01, 0.025, abs(r - 0.06)));
	float pad = step(h21(round(g) + vec2(29.0, 9.0)), 0.08) * (1.0 - smoothstep(0.02, 0.035, r));
	float line = max(max(lh, lv), max(node, pad));
	// 흐름: 선을 따라 지나가는 밝은 맥(격자 대각 방향으로 천천히)
	float flow = 0.55 + 0.45 * sin(TIME * 1.4 - (g.x + g.y) * 0.9 + h21(floor(g) + vec2(53.0, 17.0)) * 6.0);
	return vec2(line, flow);
}

// 실금: 2.2m 보로노이 경계(F2 - F1)를 잡음으로 끊어 그린다
vec2 cracks(vec2 x) {
	vec2 g = x / 3.4 + (vec2(vnoise(x * 0.35), vnoise(x * 0.35 + 5.2)) - 0.5) * 0.7;   // 비틀어 격자 티를 없앰
	vec2 i = floor(g);
	vec2 f = fract(g);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int yy = -1; yy <= 1; yy++) {
		for (int xx = -1; xx <= 1; xx++) {
			vec2 o = vec2(float(xx), float(yy));
			vec2 pt = o + vec2(h21(i + o), h21(i + o + vec2(19.0, 71.0))) * 0.85 + 0.075 - f;
			float d = dot(pt, pt);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float e = sqrt(d2) - sqrt(d1);
	float wob = vnoise(x * 1.7) * 0.05;
	float core = 1.0 - smoothstep(0.006, 0.018 + wob * 0.5, e);
	float halo = 1.0 - smoothstep(0.02, 0.1 + wob, e);
	return vec2(core, halo);
}

void fragment() {
	vec2 uv = (wp.xz - b_pos) / b_size;
	float walk = texture(walk_mask, uv).r;
	walk = smoothstep(0.55, 0.95, walk);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {
		vec2 c = circuit(wp.xz);
		// 살아 있는 회로는 드물게(약 1할) · 대부분은 죽은 홈 — 바닥 전체가 빛나는 판(SF)이 되지 않게(아트 규칙 0-7)
		float alive = smoothstep(0.66, 0.74, vnoise(wp.xz * 0.07 + 3.1));
		float broken = step(0.38, vnoise(wp.xz * 0.7));             // 군데군데 끊긴 홈
		float line = c.x * broken;
		vec3 dead = vec3(0.012, 0.011, 0.01);
		vec3 live = live_col * energy * (0.3 + 0.5 * c.y);
		col = mix(dead, live, alive);
		a = line * mix(0.42, 0.9, alive);
	} else {
		vec2 k = cracks(wp.xz);
		float spread = smoothstep(0.5, 0.7, vnoise(wp.xz * 0.06 + 7.7));    // 균열이 번진 자리만(약 3할)
		float breath = 0.55 + 0.45 * sin(TIME * 0.9 + vnoise(wp.xz * 0.3) * 6.28);
		vec3 glow = rift_col * energy * (0.3 + 0.4 * breath);   // 고급 그래픽(선형·빛 번짐)에서 거미줄처럼 밝게 뜨지 않게
		col = mix(vec3(0.01, 0.004, 0.01), glow, k.x);
		a = max(k.x * 0.9, k.y * 0.45) * spread;
	}
	ALBEDO = col;
	ALPHA = clamp(a * walk, 0.0, 1.0);
}
