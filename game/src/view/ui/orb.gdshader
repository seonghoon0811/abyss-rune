// g1.3.130 두 그릇(7단계 UI·UX 기준서 3-1): 피·물약 액체가 아니라 검은 유리 속에 담긴 '빛'.
//   mode 0 = 생명의 빛: 따뜻한 흰빛 기둥(아래 호박 → 위 흰빛), 안에서 불티가 천천히 오름. 붉은 기 없음(아트 2장 — 붉은 = 적 공격).
//   mode 1 = 룬빛: 같은 빛에 가운데 R02 룬 문양(아트 0-4)이 떠서 빛남. 색 = 공명 계열(성장 v2 3-5) — ActionBar가 tint로 준다.
// fill = 찬 양(0~1). 윗면은 물결이 아니라 흐릿한 빛 안개 띠. low = 낮을 때(0~1) 빛이 가늘어지며 깜빡임.
// 쇠 받침·유리 반사는 틀 그림(hud_frame.png)이 위에 덮는다.
shader_type canvas_item;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform int mode = 0;
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.84, 1.0);   // 빛 심(위쪽)
uniform vec4 deep : source_color = vec4(0.82, 0.5, 0.2, 1.0);    // 아래쪽 바탕 빛
uniform float flash = 0.0;   // 맞거나 차오를 때 잠깐 밝게
uniform float low = 0.0;
uniform float time_k = 1.0;

#include "res://src/view/shaders/hash.gdshaderinc"
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * t);
}

// R02 문양(마름모 핵 + 대각선 네 살 + 위아래 줄기 + 잿불 꺾임) 선까지 거리
float r02(vec2 p) {
	vec2 q = abs(p);
	float d = abs(q.x / 0.13 + q.y / 0.19 - 1.0) * 0.1;
	for (int i = 0; i < 4; i++) {
		float a = 0.7853982 + float(i) * 1.5707963;
		vec2 dir = vec2(cos(a), sin(a));
		d = min(d, seg(p, dir * 0.2, dir * 0.5));
	}
	d = min(d, seg(p, vec2(0.0, -0.27), vec2(0.0, -0.62)));
	d = min(d, seg(p, vec2(0.0, 0.27), vec2(0.0, 0.62)));
	d = min(d, seg(p, vec2(0.0, -0.62), vec2(0.15, -0.48)));
	return d;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float t = TIME * time_k;
	// 낮을 때 깜빡임: 느린 맥박 + 가끔 흔들림
	float flick = 1.0 - low * (0.28 + 0.22 * sin(t * 5.3) + 0.12 * sin(t * 13.1 + 1.7));
	float level = 1.0 - fill * 2.0;   // 화면 y(아래 +1)에서 빛 윗면
	float haze = 0.09 + 0.03 * sin(c.x * 4.0 + t * 0.9);
	float in_light = smoothstep(level - haze, level + haze, c.y) * step(0.0005, fill);
	// 빛 안쪽(g1.3.130 2판): 흐린 베이지 원판이 되지 않게 — 가운데 좁은 빛 기둥(흰 심)이 가장 밝고, 둘레로 갈수록
	// 바탕 빛(호박/계열 색)이 어둠 속으로 사그라짐. 안개 결은 기둥 둘레에서만 일렁임. 높이(얼마나 찼나)와 상관없이 같은 밝기.
	float column = exp(-c.x * c.x * 3.2) * (mode == 1 ? 0.55 : 1.0);
	float halo = exp(-c.x * c.x * 1.2) * (1.0 - smoothstep(0.6, 1.0, r));
	vec2 q = c * vec2(2.4, 1.4) + vec2(0.0, t * 0.3);
	float mist = noise(q) * 0.6 + noise(q * 2.7 - vec2(t * 0.12, 0.0)) * 0.4;
	vec3 col = deep.rgb * (0.12 + 1.0 * halo * (0.5 + 0.7 * mist));
	col += core.rgb * column * (0.45 + 0.4 * mist);
	col += core.rgb * pow(abs(column), 8.0) * 0.35;
	// 불티: 위로 오르는 작은 점들
	vec2 g = vec2(c.x * 7.0, c.y * 7.0 + t * 1.6);
	vec2 gi = floor(g);
	vec2 gf = fract(g) - 0.5;
	float h = hash21(gi);
	vec2 off = vec2(hash21(gi + 7.1) - 0.5, hash21(gi + 3.3) - 0.5) * 0.6;
	float spark = smoothstep(0.12, 0.0, length(gf - off)) * step(0.72, h) * (0.5 + 0.5 * sin(t * 3.0 + h * 40.0));
	col += core.rgb * spark * 0.9;
	// 윗면 빛 안개 띠
	float surface = exp(-pow(abs((c.y - level) / 0.07), 2.0)) * step(0.001, fill) * step(fill, 0.999);
	col += core.rgb * surface * 0.55;
	col *= flick;
	// 룬빛: 가운데 R02 — 찬 만큼 밝고, 비어도 꺼진 룬(잿빛 돌)으로 보임
	if (mode == 1) {
		float d = r02(c * 1.25);
		float line = smoothstep(0.05, 0.012, d);
		float halo = exp(-d * 22.0);
		float lit = 0.25 + 0.75 * smoothstep(0.0, 0.6, fill);
		vec3 rune = mix(vec3(0.24, 0.235, 0.23), core.rgb * 1.25, lit);
		col = mix(col, rune, line * (0.8 + 0.2 * lit));
		col += core.rgb * halo * 0.5 * lit;
		in_light = max(in_light, line * 0.9);
	}
	vec3 glass = vec3(0.022, 0.022, 0.026) + vec3(0.025) * noise(c * 6.0);
	vec3 o = mix(glass, col, in_light);
	o *= 1.0 - smoothstep(0.62, 1.0, r) * 0.45;
	o += core.rgb * flash * 0.45;
	COLOR = vec4(o, 1.0);
}
