// 땅에 새겨지는 룬 원(g1.3.64) — 룬 해방 모으기·폭발 자리, 룬 파열. 옛 판의 그림 한 장(assets/fx/rune_circle.png)을 대신한다.
// 그림이 아니라 셰이더가 선을 그린다: 바깥 고리 두 줄 사이에 룬 글자 띠(칸마다 획 2~4개를 씨앗으로 고름) + 안쪽 고리
// + 바큇살(군데군데 끊김) + 가운데 삼각 매듭. 선은 '땅에 파인 홈' — 둘레가 그을려 어둡고, 홈 속만 빛난다.
// reveal = 둘레를 따라 그려지는 양(0 → 1), heat 1 = 막 새겨져 흰빛에 가까운 금빛 → 0 = 식은 잿불, fade로 사라짐.
// 색은 잿불·호박·금빛만(붉은 #d8344c는 적 공격 전용). ground_glyph.gdshader와 같은 이름의 값(heat·fade·reveal·scorch·rune·hot)을 받는다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float reveal = 1.0;
uniform float scorch = 0.75;
uniform float rune = 1.0;
uniform float seed = 0.0;
uniform vec4 hot : source_color = vec4(1.0, 0.55, 0.18, 1.0);
uniform vec4 white : source_color = vec4(1.0, 0.92, 0.72, 1.0);

// 정수 해시 — 내장 그래픽(Intel·ANGLE)에서도 같은 값(g1.3.37 교훈)
#include "res://src/view/shaders/hash.gdshaderinc"

float h11(float x) {
	return hash11(x + floor(seed * 97.0) * 41.0);
}

float h21(vec2 p) {
	return hash21(p + vec2(floor(seed * 97.0), 0.0));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), u.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), u.x), u.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * t);
}

// 홈 하나: d = 선까지 거리(UV 단위), w = 반폭 → (빛나는 심, 그을린 둘레)
vec2 groove(float d, float w) {
	return vec2(1.0 - smoothstep(w * 0.55, w, d), 1.0 - smoothstep(w, w * 3.2, d));
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;                     // 0 가운데 → 1 가장자리
	if (r > 1.0) {
		discard;
	}
	float ang01 = fract(atan(c.y, c.x) / 6.2831853 + 0.25);
	float w = 0.0065;                               // 선 반폭(UV) — 지름 4.6m면 약 3cm
	vec2 g = vec2(0.0);
	// 고리: 바깥 두 줄 · 안쪽 한 줄 · 가운데 작은 고리
	g = max(g, groove(abs(r - 0.93), w * 1.3));
	g = max(g, groove(abs(r - 0.79), w));
	g = max(g, groove(abs(r - 0.4), w));
	g = max(g, groove(abs(r - 0.16), w * 0.8));
	// 룬 글자 띠(0.79~0.93): 36칸, 칸마다 획 2~4개
	float N = 36.0;
	float cell = floor(ang01 * N);
	float u = fract(ang01 * N);
	float v = (r - 0.805) / 0.11;
	if (v > -0.1 && v < 1.1) {
		vec2 cw = vec2(6.2831853 * 0.43 / N, 0.055);   // 칸 크기(UV): 둘레 길이 × 띠 높이
		vec2 p = vec2(u, v) * cw;
		float k1 = h11(cell);
		float k2 = h11(cell + 700.0);
		float k3 = h11(cell + 1300.0);
		float d = seg(p, vec2(0.5, 0.12) * cw, vec2(0.5, 0.88) * cw);                       // 줄기
		vec2 e1 = vec2(k1 < 0.5 ? 0.18 : 0.82, 0.5);
		d = min(d, seg(p, vec2(0.5, k2 < 0.5 ? 0.88 : 0.5) * cw, e1 * cw));                  // 갈래
		if (k3 > 0.45) {
			d = min(d, seg(p, vec2(0.5, 0.35) * cw, vec2(k1 < 0.5 ? 0.82 : 0.18, k2 < 0.5 ? 0.12 : 0.62) * cw));
		}
		if (k2 > 0.7) {
			d = min(d, seg(p, vec2(0.3, 0.72) * cw, vec2(0.7, 0.72) * cw));                  // 가로 획
		}
		// 글자마다 달궈진 정도가 다르다(g1.3.64 캡처: 다 같은 밝기면 '그림 한 장'처럼 읽힘)
		g = max(g, groove(d, w * 0.85) * (0.6 + 0.4 * h11(cell + 2100.0)));
	}
	// 바큇살(0.4~0.79): 12개, 짝수만 끝까지 · 홀수는 끊김
	float sp = ang01 * 12.0;
	float sd = abs(fract(sp + 0.5) - 0.5) / 12.0 * 6.2831853 * 0.5 * r;   // 바큇살까지 둘레 거리(UV)
	float odd = mod(floor(sp + 0.5), 2.0);
	float span = odd > 0.5 ? step(0.48, r) * step(r, 0.62) : step(0.4, r) * step(r, 0.79);
	g = max(g, groove(sd, w) * span * 0.62);   // 바큇살은 글자·고리보다 얕게 판 홈
	// 가운데 삼각 매듭(0.16~0.4): 세 꼭짓점을 잇는 선
	vec2 q = c * 2.0;
	vec2 t0 = vec2(0.0, -0.36);
	vec2 t1 = vec2(0.312, 0.18);
	vec2 t2 = vec2(-0.312, 0.18);
	float td = min(seg(q, t0, t1), min(seg(q, t1, t2), seg(q, t2, t0)));
	g = max(g, groove(td * 0.5, w));
	// 그려지는 순서: 둘레를 따라(바깥 → 안쪽은 같이)
	float rv = smoothstep(ang01 - 0.015, ang01, reveal);
	// 땅에 판 홈처럼 군데군데 덜 빛남
	float wear = 0.65 + 0.35 * vnoise(c * 60.0 + seed * 9.0);
	float h = clamp(heat, 0.0, 1.0);
	float core = g.x * rv * rune * wear;
	float halo = g.y * rv;
	vec3 deep = hot.rgb * vec3(0.5, 0.26, 0.14);
	vec3 col = mix(vec3(0.02, 0.017, 0.015), deep, clamp(halo * 0.45 * h, 0.0, 1.0));
	vec3 lit = mix(hot.rgb * vec3(0.62, 0.42, 0.3), hot.rgb, smoothstep(0.0, 0.6, h));
	lit = mix(lit, white.rgb, smoothstep(0.85, 1.0, h) * 0.3);
	col = mix(col, lit, clamp(core * (0.55 + 0.45 * h), 0.0, 1.0));
	// 바닥 전체를 살짝 그을림(새겨지는 자리 표시) — 가장자리로 갈수록 옅게
	float under = (1.0 - smoothstep(0.75, 1.0, r)) * 0.26 * rv;
	ALBEDO = col;
	ALPHA = clamp(max(max(halo * scorch, under), core * 0.95), 0.0, 1.0) * fade;
}
