// 적 공격 예고와 남는 장판(g1.3.215 v3) — 「땅이 먼저 반응한다」.
// 성훈 님 12-22 「빨간 원형 표기 너무 짜치고 이상해」: v2(g1.3.60)는 기술 31종이 모두 같은 붉은 도형(흰 테 + 빗금 + 차오르는 면)이었다.
// 이제 기술의 재질마다 땅이 다르게 변한다: 0 갈라지는 땅 · 1 긁힌 결(휘두름) · 2 쓸린 골(돌진·사슬·광차) · 3 넋 · 4 공허 ·
//   5 타들어 가는 땅(폭약) · 6 떨어지는 것의 그림자(낙석) · 7 새겨지는 룬 · 8 돋는 결정 · 9 고인 물(밟으면 발이 무겁다)
// 읽는 법은 하나로 지킨다(재질이 달라도 배울 것은 한 번):
//   ① 가장자리 = 판정 모양 그대로, 0.12초 안에 다 드러나고 끝까지 밝다
//   ② 안쪽은 어두워진다(밝은 돌길에서도 어두운 흙에서도 자리가 읽힘)
//   ③ 무늬가 나온 자리에서 바깥으로 번지고, 가장자리에 닿는 순간이 타격. 마지막 순간 틈 속 빛이 확 달아오른다
//   ④ 때린 뒤 빛은 바로 꺼지고 자국만 식는다(이제 안전). 남는 장판(hold)은 무늬가 가득 찬 채 숨 쉬다가 끝날 때 오그라든다
// 메시는 네모 판 하나를 같이 쓰고 모양(원·고리·부채꼴·띠)은 여기서 거리로 셈한다 → 크기마다 메시를 새로 짓지 않는다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, specular_schlick_ggx;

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
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - 0.16 / max(length(v.xyz), 0.5)), 1.0);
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
	float g = along(lp);
	float ang = atan(lp.y, lp.x);

	// 가장자리 흔들림: 재질마다. 판정보다 안쪽으로만 6cm까지(보이는 것보다 넓게 맞지 않게)
	float wob = 0.0;
	if (mode <= 2 || mode == 5 || mode == 6) {
		wob = (fl.g - 0.5) * 0.16 + (fl.b - 0.5) * 0.05;
	} else if (mode == 3 || mode == 4) {
		wob = (texture(flow_tex, uv * 1.4 + vec2(TIME * 0.05, -TIME * 0.03)).g - 0.5) * 0.26;
	} else if (mode == 8) {
		wob = (texture(crystal_tex, uv).a - 0.5) * 0.2;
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
	vec3 base = soil;
	vec2 slope = vec2(0.0); // 땅 기울기(빛 받음)
	float rough = 0.95;
	vec2 vd = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xz;            // 보는 쪽(틈 깊이)
	float e = 0.02;

	if (mode == 0) {
		float wd = mix(0.012, 0.075, open) * (1.0 + 0.35 * surge);
		vec4 a = texture(ground_tex, uv);
		float big = a.r * 0.25;
		float bx = texture(ground_tex, uv + vec2(e * TILE, 0.0)).r * 0.25;
		float bz = texture(ground_tex, uv + vec2(0.0, e * TILE)).r * 0.25;
		slope = vec2(bx - big, bz - big) / e * smoothstep(0.17, 0.02, big) * 0.9 * open;
		slope += (a.b - 0.5) * vec2(0.5, -0.35) * open;                      // 판마다 다르게 들림
		float pit = smoothstep(wd, wd * 0.35, big);
		float small = smoothstep(0.022 * open + 0.004, 0.0, a.g * 0.10);
		float deep = smoothstep(wd * 0.95, 0.0, texture(ground_tex, uv - vd * 0.05 * TILE).r * 0.25);
		dark = 0.52 + 0.25 * smoothstep(0.12, 0.0, big) + pit * 0.3;
		base = mix(soil * (0.8 + 0.9 * a.a), vec3(0.006), max(pit, small * 0.7));
		glow = deep * pit * 1.25 + small * 0.32 + smoothstep(0.13, 0.0, big) * 0.10;
		heart = deep * deep * pit * (0.25 + 0.75 * surge);
	} else if (mode == 1) {
		// 휘두름: 돌아가는 결(반지름 줄)이 칼 가는 쪽으로 긁힌다
		float r = length(lp);
		float lane = r * 3.4 + (texture(flow_tex, vec2(ang * 0.16 + seed, r * 0.10)).g - 0.5) * 1.6;
		float id = floor(lane);
		float hs = fract(sin(id * 12.99 + seed) * 43.7);
		float u = abs(fract(lane) - 0.5);
		float broke = smoothstep(0.36, 0.62, texture(flow_tex, vec2(ang * 0.22 + hs, hs * 3.0)).g + 0.06);
		float cut = smoothstep(0.05 + 0.13 * hs, 0.02, u) * broke * step(0.38, hs);
		slope = lp / max(r, 0.01) * (fract(lane) - 0.5) * 1.6 * broke * grown;
		dark = 0.40 + 0.35 * cut + 0.12 * fl.b;
		base = mix(soil * (0.8 + 0.8 * fl.b), vec3(0.01), cut);
		glow = cut * (0.42 + 0.5 * surge) * (0.55 + 0.45 * hs);
		heart = cut * surge * 0.35;
	} else if (mode == 2) {
		// 쓸린 골: 앞으로 달리는 긴 골 + 앞으로 흐르는 결(어느 쪽으로 오는지)
		float x = lp.x;
		float y = lp.y / half_w;
		float lane = y * 3.1 + (texture(flow_tex, vec2(x * 0.07 + seed, y * 0.10)).g - 0.5) * 2.4;
		float hs = fract(sin(floor(lane) * 7.77 + seed) * 91.3);
		float u = abs(fract(lane) - 0.5);
		float run = texture(flow_tex, vec2(x * 0.16 - TIME * 0.55 - hs, hs * 5.0)).b;
		float cut = smoothstep(0.06 + 0.16 * hs, 0.02, u) * smoothstep(0.36, 0.60, run + 0.05) * step(0.25, hs);
		vec4 gr = texture(ground_tex, uv);
		float split = smoothstep(0.035 * open + 0.003, 0.0, gr.r * 0.25);
		slope = vec2(0.0, (fract(lane) - 0.5) * 1.5) + (gr.b - 0.5) * vec2(0.6, -0.4);
		// 앞으로 밀려 가는 흙 턱: 끊기고 휘어진 물결(어느 쪽으로 오는지)
		float bend = (texture(flow_tex, vec2(x * 0.12 + seed, lp.y * 0.22)).g - 0.5) * 1.5;
		float ch = fract((x + lp.y * lp.y * 0.55 / max(half_w, 0.3) + bend) / 1.9 - TIME * 0.55);
		float chev = smoothstep(0.55, 0.98, ch) * smoothstep(1.0, 0.985, ch) * smoothstep(0.30, 0.62, fl.b + 0.1);
		slope.x += chev * 1.6;
		dark = 0.46 + 0.3 * cut + chev * 0.12;
		base = mix(soil * (0.7 + 1.0 * gr.a), vec3(0.008), max(cut, split * 0.8));
		glow = cut * 0.62 + split * 0.34 + chev * chev * 0.14;
		heart = cut * surge * 0.35;
		if (iron > 0.5) {      // 쇠: 달궈진 두 줄 궤 + 튀는 쇳물
			float rail = smoothstep(0.075, 0.02, abs(abs(lp.y) - half_w * 0.52));
			float sp = smoothstep(0.62, 0.85, texture(flow_tex, vec2(x * 0.5 - TIME * 1.6, y * 0.4)).b);
			glow = cut * 0.16 + rail * (0.7 + 0.6 * sp);
			heart = rail * (0.18 + 0.5 * sp + 0.6 * surge);
			dark += rail * 0.3;
			rough = 0.5;
		}
	} else if (mode == 3 || mode == 4) {
		// 넋·공허: 스며 나온 것이 바닥을 따라 흐른다. 넋은 바깥으로, 공허는 안으로 빨려 든다
		float r = length(lp);
		vec2 dir = shape == 3 ? vec2(1.0, 0.0) : lp / max(r, 0.05);
		float way = mode == 3 ? -1.0 : 1.0;
		vec2 q = shape == 3 ? lp * 0.28 : vec2(ang * (mode == 4 ? 0.6366 : 0.4775) + r * (mode == 4 ? 0.22 : 0.05), r * 0.30);
		vec2 mv = shape == 3 ? vec2(way * TIME * 0.12, 0.0) : vec2(TIME * 0.02 * way, way * TIME * 0.13);
		vec4 s1 = texture(flow_tex, q + mv + seed * 0.11);
		vec4 s2 = texture(flow_tex, uv * 1.3 - vec2(TIME * 0.03, TIME * 0.05));
		float strand = s1.r * (0.45 + 0.55 * s2.g);
		slope = (vec2(s1.g, s2.g) - 0.5) * 0.7;
		rough = mode == 4 ? 0.42 : 0.7;
		if (mode == 3) {
			dark = 0.62 + 0.18 * s2.a;
			glow = pow(abs(strand), 2.4) * 1.5 + 0.04 * s2.g;
			heart = pow(abs(strand), 5.0) * 0.45 + surge * pow(abs(strand), 2.0) * 0.4;
		} else {
			float hole = smoothstep(0.0, 0.7, d);
			dark = 0.80 + 0.16 * hole;
			base = mix(soil, vec3(0.004, 0.002, 0.008), hole);
			glow = pow(abs(strand), 2.0) * mix(1.1, 0.55, hole);
			heart = pow(abs(strand), 5.0) * 0.30 + surge * pow(abs(strand), 2.0) * 0.35;
		}
	} else if (mode == 5) {
		// 타들어 가는 땅: 숯이 된 바닥 + 살아 있는 잔금 불씨. 둘레 심지가 타들어 간 만큼이 남은 시간
		vec4 a = texture(ground_tex, uv);
		float big = a.r * 0.25;
		float flick = 0.55 + 0.45 * sin(TIME * 5.0 + a.b * 40.0 + fl.g * 9.0);
		float vein = smoothstep(0.045 * open + 0.004, 0.0, big);
		float small = smoothstep(0.024 * open + 0.003, 0.0, a.g * 0.10);
		slope = (vec2(a.a, fl.b) - 0.5) * 0.9;
		dark = 0.62 + 0.25 * a.a;
		base = mix(vec3(0.012, 0.010, 0.010), vec3(0.055, 0.048, 0.044), a.a * a.a);
		glow = vein * (0.55 + 0.45 * flick) + small * 0.45 * flick + smoothstep(0.55, 0.9, fl.a * flick + 0.1) * 0.12;
		heart = vein * flick * 0.35 + surge * (vein + small) * 0.5;
	} else if (mode == 6) {
		// 떨어지는 것의 그림자: 넓고 흐리던 것이 내려올수록 또렷하고 짙어진다. 빛은 거의 없음
		float soft = mix(1.0, 0.12, fill);
		float r = length(lp) / reach;
		float sh = smoothstep(1.0, 1.0 - soft, r / mix(0.8, 0.95, fill));
		vec4 a = texture(ground_tex, uv);
		float crack = smoothstep(0.05 * fill, 0.0, a.r * 0.25) * smoothstep(0.35, 1.0, fill);
		slope = (a.b - 0.5) * vec2(0.4, -0.3) * fill;
		dark = sh * mix(0.45, 0.93, fill) + 0.12;
		base = vec3(0.004);
		grown = 1.0;
		lead = 0.0;
		glow = crack * 0.55 * surge;
	} else if (mode == 7) {
		// 새겨지는 룬: 자리 전체가 룬 하나다(g1.3.639). 나온 곳을 두고 한쪽으로 치우쳐 겹친 홈이 끊기며 이어지고, 안쪽부터 차례로 켜진다.
		// 전에는 4m 그림을 되풀이해 깔아 넓은 자리가 물고기 비늘처럼 보였고, 정작 보스와 주인공이 묻혔다
		float wide = shape == 3 ? half_w * 1.6 : reach;
		float lane_w = clamp(wide * 0.10, 0.40, 1.3);
		float s_at;      // 홈이 겹쳐 나가는 쪽(m)
		float turn;      // 홈을 따라 도는 쪽(바퀴 또는 m)
		if (shape == 3) {
			s_at = lp.x + lp.y * lp.y * 0.45 / max(half_w, 0.3) + lp.y * 0.25 * sin(seed);
			turn = lp.y / max(half_w * 2.0, 0.6) + 0.5;
		} else {
			float r = length(lp);
			s_at = r * (1.0 + 0.10 * cos(ang * 2.0 + seed) + 0.05 * cos(ang * 3.0 - seed * 2.0)) - inner;
			turn = ang / 6.2831853 + 0.5;
		}
		float lane = floor(s_at / lane_w);
		float hs = fract(sin(lane * 12.99 + seed * 3.1) * 43.7);
		float parts = shape == 3 ? 1.0 : max(1.0, floor((lane + 0.5) * lane_w * 6.2831853 / (lane_w * 3.6)));
		float seg = fract(turn * parts + hs);
		float cut_id = fract(sin((floor(turn * parts + hs) + lane * 7.0) * 78.2 + seed) * 91.7);
		float thick = mix(0.35, 1.0, step(0.5, fract(lane * 0.5))) * clamp(lane_w * 0.085, 0.034, 0.10);
		float taper = pow(clamp(seg / 0.10, 0.0, 1.0), 0.5) * pow(clamp((0.80 - seg) / 0.80, 0.0, 1.0), 0.55);
		thick *= taper * step(0.14, cut_id);
		float ln = abs(s_at - (lane + 0.5) * lane_w) - thick;       // 홈 가장자리까지(안쪽이 -)
		float aa = max(length(vec2(dFdx(lp.x), dFdy(lp.y))), 0.004);
		float has = step(0.004, thick);
		float groove = smoothstep(aa, -aa, ln) * has;
		float lip = smoothstep(0.07, 0.0, abs(ln)) * has;
		slope = (shape == 3 ? vec2(1.0, 0.0) : lp / max(length(lp), 0.05)) * sign(s_at - (lane + 0.5) * lane_w) * lip * 0.7;
		float on = smoothstep(0.0, 0.08, front - hs * 0.10);
		float pulse = 0.6 + 0.4 * sin(g * 9.0 - TIME * 5.0 + hs * 6.0);
		dark = 0.50 + groove * 0.42;
		base = mix(soil * (0.75 + 0.7 * fl.b), vec3(0.008), groove);
		rough = 0.5;
		glow = on * (groove * (0.8 + 0.5 * pulse) + lip * 0.16);
		heart = on * groove * (0.25 + 0.75 * surge);
	} else if (mode == 9) {
		// 고인 물(g1.3.655): 갈라진 땅을 쓰면 물웅덩이가 용암처럼 보였다. 땅이 짙게 젖어 번지고, 얕은 물에 잔물결이 퍼지며 하늘빛이 어린다.
		// 붉은빛은 판정선에만 남긴다
		vec2 wq = w * 0.9 + vec2(seed);
		float n1 = textureLod(flow_tex, wq * 0.30 + vec2(TIME * 0.05, TIME * 0.03), 3.5).g;   // 잔결을 뭉갠 그림 = 느린 물결
		float n2 = textureLod(flow_tex, wq * 0.46 - vec2(TIME * 0.04, TIME * 0.06), 3.0).g;
		float r = length(lp);
		float ph = r * 9.0 - TIME * 5.0;
		float ring_k = smoothstep(reach, reach * 0.2, r) * (0.35 + 0.65 * beat);
		slope = vec2(n1 - 0.5, n2 - 0.5) * 0.55 + (r > 0.05 ? lp / r : vec2(0.0)) * sin(ph) * 0.16 * ring_k;
		float film = smoothstep(0.02, 0.22, de + (n1 - 0.5) * 0.12) * grown;   // 물낯은 가장자리에서 얕아진다
		rough = mix(0.62, 0.06, film);
		dark = 0.46 + 0.40 * film;
		// 물낯: 어두운 물에 하늘빛이 넓게 번져 흔들린다. 가는 줄만 그으면 갈라진 땅으로 읽혔다
		float sky = smoothstep(0.32, 0.80, n1 * 0.6 + n2 * 0.4 + sin(ph) * 0.05 * ring_k);
		float crest = pow(clamp(1.0 - abs(sin(ph * 0.5)) * 2.2, 0.0, 1.0), 2.0) * ring_k;
		base = mix(soil * 0.55, mix(vec3(0.016, 0.026, 0.032), vec3(0.095, 0.130, 0.146), sky), film);
		base += vec3(0.16, 0.20, 0.22) * crest * film;
		glow = 0.0;
		heart = 0.0;
		lead = 0.0;
	} else {
		// 돋는 결정: 서리처럼 각진 면이 번지고 모서리가 빛난다
		vec4 a = texture(crystal_tex, uv);
		float on = smoothstep(0.0, 0.04, front - (a.a - 0.5) * 0.22);
		grown = on;
		slope = (a.gb - 0.5) * 2.2;
		rough = 0.14;
		float ed = a.r * 0.20;
		float rim_l = smoothstep(0.022, 0.0, ed);
		float glint = pow(max(0.0, sin(a.a * 31.0 + TIME * 1.7)), 8.0);
		dark = 0.55 + 0.25 * a.a;
		base = mix(soil, hot * 0.16, a.a * 0.7);
		glow = rim_l * 0.75 + smoothstep(0.12, 0.0, ed) * 0.13 + glint * 0.12;
		heart = rim_l * (0.18 + 0.6 * surge) + glint * 0.12;
	}

	glow *= calm;
	heart *= calm;

	// ── 가장자리: 판정선. 밝은 심 + 안쪽으로 스미는 빛 ──
	float ew = (mode == 7 ? 0.030 : mix(0.016, 0.042, smoothstep(0.3, 0.7, fl.g))) * edge_w;
	float line = smoothstep(ew, ew * 0.35, abs(de - 0.03));
	float nick = mode == 7 ? 1.0 : mix(0.6, 1.0, smoothstep(0.28, 0.5, fl.b));
	if (mode == 7) {      // 룬: 안쪽에 얇은 둘째 줄 + 눈금
		float along_e = shape == 3 ? lp.x + lp.y : ang * reach;
		float tick = step(0.86, fract(along_e * 2.0)) * smoothstep(0.17, 0.16, de) * smoothstep(0.03, 0.05, de);
		line = max(line, max(smoothstep(0.014, 0.006, abs(de - 0.17)) * 0.7, tick * 0.8));
	}
	float seep = exp(-max(de, 0.0) * 5.5) * in_k + exp(min(de, 0.0) * 16.0) * (1.0 - in_k) * 0.5;
	float fuse = 1.0;
	if (mode == 5 && hold < 0.5) {     // 심지: 둘레를 따라 타들어 감
		float a01 = fract(ang / 6.2831853 + 0.25);
		fuse = mix(0.45, 1.0, smoothstep(0.0, 0.02, fill - a01));
		heart += smoothstep(0.035, 0.0, abs(a01 - fill)) * smoothstep(0.22, 0.0, abs(de)) * 2.0;
	}
	if (mode == 9) {      // 물: 붉은빛이 안으로 스미면 용암처럼 보인다 → 판정선만 남긴다
		seep *= mix(0.45, 0.12, hold);
	}
	float edge = line * nick * fuse;
	float breathe = 1.0 + hold * (0.12 * sin(TIME * 3.0 + seed) + 0.55 * beat);
	float cool = exp(-after * 9.0);           // 빛은 바로 꺼짐

	// 세상은 잿빛, 빛은 틈에만(그래픽 컨셉 대조표): 평소엔 낮게 타다가 때리기 직전에만 확 오른다
	// 넓은 자리일수록 안쪽 무늬를 더 가라앉힌다: 우두머리의 큰 자리가 화면을 붉게 덮어 정작 몸이 안 보였다(g1.3.473). 판정선 밝기는 그대로
	float low = mix(mix(0.52, 0.2, smoothstep(2.4, 4.5, shape == 3 ? half_w * 1.6 : reach)), 1.0, surge * surge);
	float g_all = (glow * grown + lead * (0.03 + glow * 0.9)) * in_k * low * (mode == 3 || mode == 4 ? 0.85 : 1.0 + 0.7 * surge) * breathe
		+ edge * (0.62 + 0.75 * surge) * mix(1.0, 0.85, hold) + seep * (0.085 + 0.26 * surge + 0.05 * hold) * breathe;
	float h_all = (heart * grown * in_k * low + edge * (0.34 + 0.42 * surge)) * breathe;
	vec3 lit = hot * g_all * 1.2 + core * h_all;
	lit *= cool * shown;

	float body = dark * in_k * mix(0.86, 1.0, grown);
	body = max(body, edge * 0.85) + seep * 0.10 * (1.0 - in_k);
	float gone = 1.0 - smoothstep(0.25, 1.0, after);
	ALBEDO = base;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	// 섞기가 '덮기'라 투명도가 낮은 곳의 빛은 그만큼 옅어진다 → 빛난 만큼 투명도를 올려 되돌림
	float lum = max(max(lit.r, lit.g), lit.b);
	float a_out = clamp(max(body * gone * shown, min(lum, 1.0) * 0.92), 0.0, 0.96);
	EMISSION = fx_space(lit) / max(a_out, 0.08) * smoothstep(0.0, 0.08, a_out);
	ALPHA = a_out;
}
