// 공격 예고 셰이더 셋(telegraph·telegraph_foe·telegraph_boss)이 함께 쓰는 앞머리: 값·모양·가장자리·재질 셈의 준비.
// fragment()를 열어 두고 끝난다. 재질을 정한 뒤 telegraph_end.gdshaderinc가 닫는다.
#include "res://src/view/shaders/add_space.gdshaderinc"

uniform int mode = 0;
uniform int shape = 0;            // 0 원 · 1 고리 · 2 부채꼴 · 3 띠
uniform vec2 ext = vec2(3.0);      // 판 반너비(m) — 메시는 -1~1 네모 하나
uniform vec2 off = vec2(0.0);      // 판 가운데(기술 자리에서, m)
uniform float reach = 3.0;        // 반지름·길이(m)
uniform float inner = 0.0;        // 고리 안쪽(m)
uniform float half_a = 3.1416;    // 부채꼴 반각(라디안)
uniform float half_w = 1.0;       // 띠 반너비(m)
uniform float fill = 0.0;         // 0 → 1 타격
uniform float shown = 0.0;        // 가장자리가 드러난 정도(0.12초)
uniform float after = 0.0;        // 타격 뒤 식는 정도 0 → 1
uniform float hold = 0.0;         // 1 = 남는 장판
uniform float beat = 0.0;         // 남는 장판이 다시 때리는 순간의 박동
uniform float seed = 0.0;
uniform float iron = 0.0;         // 쓸린 골이 쇠(광차·사슬)인가
uniform float swept = -1000.0;       // 띠: 여기(m)까지는 벽이 이미 지나감 → 자국을 지운다(지나간 땅 = 안전)
uniform float calm = 1.0;         // 안쪽 무늬 밝기(넓은 띠가 화면을 덮지 않게)
uniform float edge_w = 1.0;       // 설정 「적 공격 테두리 강조」
uniform vec3 hot : source_color = vec3(1.0, 0.3, 0.14);     // 틈 속 빛
uniform vec3 core : source_color = vec3(1.0, 0.86, 0.66);   // 가장 밝은 심
uniform vec3 soil : source_color = vec3(0.05, 0.04, 0.035); // 안쪽 어두운 바탕
uniform sampler2D ground_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flow_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D crystal_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 safe[8];             // 이 자리들(기술 자리 기준 x, y, 반지름)은 비워 둔다 = 안전
uniform int safe_n = 0;

uniform vec4 kin[6];              // 겹쳐 남은 같은 장판들(기술 자리 기준 x, y, 반지름): 서로 더 깊은 쪽만 그려 한 웅덩이가 된다(g1.3.811)
uniform int kin_n = 0;

const float TILE = 0.25;          // 그림 한 칸 = 4m

varying vec3 wpos;
varying vec2 lp;                  // 기술 자리 기준(m): x = 앞

void vertex() {
	lp = VERTEX.xz * ext + off;
	VERTEX = vec3(lp.x, 0.0, lp.y);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 깊이만 카메라 쪽으로 조금 당김: 돋은 포장돌에 파묻히지 않으면서 자리는 어긋나지 않게
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - 0.24 / max(length(v.xyz), 0.5)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;
}

// 가장자리까지 거리(m, 안쪽이 +)
float inside(vec2 p) {
	float r = length(p);
	if (shape == 1) {
		return min(reach - r, r - inner);
	}
	if (shape == 2) {
		float a = abs(atan(p.y, p.x));
		float side = a < half_a + 1.5 ? r * sin(clamp(half_a - a, -1.5, 1.5)) : -r;
		return min(reach - r, side);
	}
	if (shape == 3) {
		return min(min(p.x, reach - p.x), half_w - abs(p.y));
	}
	return reach - r;
}

// 나온 자리(0) → 가장자리(1)
float along(vec2 p) {
	if (shape == 3) {
		return p.x / reach;
	}
	return (length(p) - inner) / max(reach - inner, 0.01);
}

void fragment() {
	vec2 w = wpos.xz;
	vec2 uv = (w + vec2(seed * 1.37, seed * 0.73)) * TILE;
	vec4 fl = texture(flow_tex, uv * 0.8 + vec2(0.0, TIME * 0.015));
	float d = inside(lp);
	for (int i = 0; i < safe_n; i++) {
		d = min(d, length(lp - safe[i].xy) - safe[i].z);
	}
	for (int i = 0; i < kin_n; i++) {
		if (kin[i].z - length(lp - kin[i].xy) > d) {
			discard;
		}
	}
	float g = along(lp);
	float ang = atan(lp.y, lp.x);

	// 가장자리 흔들림: 재질마다. 판정보다 안쪽으로만 6cm까지(보이는 것보다 넓게 맞지 않게)
	float wob = 0.0;
	if (mode <= 2 || (mode >= 5 && mode <= 7) || mode >= 10) {
		wob = (fl.g - 0.5) * 0.16 + (fl.b - 0.5) * 0.05;
	} else if (mode == 3 || mode == 4) {
		wob = (texture(flow_tex, uv * 1.4 + vec2(TIME * 0.05, -TIME * 0.03)).g - 0.5) * 0.26;
	} else if (mode == 8) {
		wob = (texture(crystal_tex, uv).a - 0.5) * 0.2;
	} else if (mode == 9) {     // 물가: 고요히 굽는다. 흔들림이 없으니 자로 그린 고리였다(g1.3.941)
		wob = (textureLod(flow_tex, uv * 0.75, 2.5).g - 0.5) * 0.55 + (fl.g - 0.5) * 0.08;
	}
	float de = d + wob;
	if (de < -0.5 || lp.x < swept) {
		discard;
	}
	float in_k = smoothstep(-0.03, 0.05, de);

	// 번지는 앞: 휘두름은 칼이 도는 쪽으로, 나머지는 나온 자리에서 바깥으로
	float gf = g;
	if (mode == 1) {
		float span = shape == 2 ? half_a : 3.1416;
		gf = clamp(0.5 - ang / (2.0 * span), 0.0, 1.0);
	}
	float full = max(fill, hold);
	float front = (full * 1.12 - gf) + (fl.g - 0.5) * 0.12;      // + 면 이미 번진 자리
	float grown = smoothstep(0.0, 0.10, front);
	float lead = smoothstep(0.16, 0.0, abs(front - 0.03)) * (1.0 - hold) * step(fill, 0.999);
	float surge = smoothstep(0.80, 1.0, fill) * (1.0 - after) * (1.0 - hold);   // 마지막 순간 달아오름
	float open = clamp(front * 1.6 + 0.15, 0.0, 1.0);            // 틈이 벌어진 정도

	// ── 재질 ──
	float dark = 0.0;       // 바탕을 덮는 정도
	float glow = 0.0;       // 틈 속 빛
	float heart = 0.0;      // 밝은 심
	float seep_k = 1.0;     // 판정선에서 안으로 스미는 빛
	vec3 base = soil;
	vec2 slope = vec2(0.0); // 땅 기울기(빛 받음)
	float rough = 0.95;
	vec2 vd = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xz;            // 보는 쪽(틈 깊이)
	float e = 0.02;

