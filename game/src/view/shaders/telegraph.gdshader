// 적 공격 예고와 남는 장판(g1.3.215 v3) — 「땅이 먼저 반응한다」.
// 성훈 님 12-22 「빨간 원형 표기 너무 짜치고 이상해」: v2(g1.3.60)는 기술 31종이 모두 같은 붉은 도형(흰 테 + 빗금 + 차오르는 면)이었다.
// 이제 기술의 재질마다 땅이 다르게 변한다: 0 갈라지는 땅 · 1 긁힌 결(휘두름) · 2 쓸린 골(돌진·사슬·광차) · 3 넋 · 4 공허 ·
//   5 타들어 가는 땅(폭약) · 6 떨어지는 것의 그림자(낙석) · 7 새겨지는 룬 · 8 돋는 결정 · 9 고인 물(밟으면 발이 무겁다)
//   그 적이 지닌 것(g1.3.786): 10 벌집 · 11 흘러내린 촛농 · 12 번진 먹과 적힌 줄 · 13 맷돌 홈 · 14 쌓인 재 · 15 들리는 돌판 · 16 그물
//   17 눌린 사슬 고리 · 18 못 박힌 고철판 · 19 부은 기름 · 20 깨진 유리 · 21 흩어진 깃 · 22 뻗는 그림자 손 · 23 부러진 널(g1.3.788)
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
	if (mode <= 2 || mode == 5 || mode == 6 || mode >= 10) {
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
	} else if (mode == 10) {
		// 벌집: 육각 방의 밀랍 벽이 솟고, 가운데부터 방마다 꿀이 차오른다. 찬 방이 끝에 닿으면 터진다
		vec2 q = lp / 0.62;
		vec2 hr = vec2(1.0, 1.7320508);
		vec2 a1 = mod(q, hr) - hr * 0.5;
		vec2 a2 = mod(q - hr * 0.5, hr) - hr * 0.5;
		vec2 gv = dot(a1, a1) < dot(a2, a2) ? a1 : a2;
		vec2 id = q - gv;
		float hs = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		vec2 ap = abs(gv);
		float hex = 0.5 - max(dot(ap, vec2(0.5, 0.8660254)), ap.x);      // 벽까지(0 = 벽)
		float wall = smoothstep(0.115, 0.055, hex);
		float cell_g = length(id * 0.62) / max(reach, 0.01);
		float wet = smoothstep(0.0, 0.16, full * 1.18 - cell_g - hs * 0.12);
		slope = normalize(gv + 0.0001) * smoothstep(0.17, 0.05, hex) * smoothstep(0.0, 0.06, hex) * 1.7 + (fl.gb - 0.5) * 0.3;
		dark = 0.88;
		vec3 honey = mix(vec3(0.030, 0.012, 0.004), vec3(0.26, 0.11, 0.016), wet * (0.45 + 0.55 * smoothstep(0.0, 0.42, hex)));
		base = mix(honey, vec3(0.42, 0.31, 0.16) * (0.65 + 0.7 * fl.g), wall);
		rough = mix(mix(0.8, 0.10, wet), 0.62, wall);
		glow = smoothstep(0.09, 0.13, hex) * smoothstep(0.21, 0.13, hex) * wet * (0.42 + 0.5 * surge);   // 벽 밑으로 새는 빛
		heart = wet * (1.0 - wall) * surge * 0.35 * hs;
	} else if (mode == 11) {
		// 흘러내린 촛농: 뽀얀 덩어리가 겹겹이 밀려 나와 굳고, 아직 뜨거운 겹의 턱 밑이 비친다
		float r = shape == 3 ? lp.x : length(lp);
		float nw = textureLod(flow_tex, uv * 0.55, 2.0).g;
		float lay = r * 1.7 - nw * 2.6;
		float fr = fract(lay);
		float lip = smoothstep(0.70, 0.94, fr) * smoothstep(1.0, 0.965, fr);
		vec2 out_d = shape == 3 ? vec2(1.0, 0.0) : lp / max(r, 0.05);
		slope = out_d * (smoothstep(0.55, 0.95, fr) * smoothstep(1.0, 0.95, fr) * 1.1 - 0.12) + (textureLod(flow_tex, uv * 0.9, 1.5).gb - 0.5) * 0.7;
		rough = 0.30;
		dark = 0.90 * smoothstep(0.0, 0.12, de + 0.05);
		base = mix(vec3(0.17, 0.125, 0.080), vec3(0.50, 0.42, 0.30), 0.35 + 0.65 * nw) * (1.0 - 0.38 * smoothstep(0.86, 1.0, fr) - 0.38 * smoothstep(0.10, 0.0, fr));
		glow = lip * (0.26 + 0.6 * surge);
		heart = lip * surge * 0.25;
	} else if (mode == 12) {
		// 번진 먹: 검은 물이 종이처럼 번지고, 그 위에 줄 맞춰 획이 적혀 나간다(칸마다 다른 네 획)
		float ink = textureLod(flow_tex, uv * 0.7, 1.0).g;
		vec2 q = vec2(lp.x / 0.30, lp.y / 0.52);
		vec2 id = floor(q);
		vec2 f = fract(q);
		float h1 = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		float h2 = fract(h1 * 57.31);
		float h3 = fract(h1 * 91.17);
		float st = smoothstep(0.075, 0.035, abs(f.x - 0.5)) * step(0.16, f.y) * step(f.y, 0.84);
		float b1 = smoothstep(0.07, 0.03, abs(f.y - (0.25 + 0.3 * h2) - (f.x - 0.5) * (h3 - 0.5))) * step(0.16, f.x) * step(f.x, 0.84);
		float b2 = smoothstep(0.07, 0.03, abs(f.y - 0.74 + (f.x - 0.5) * (h2 - 0.3))) * step(h3 * 0.5, f.x) * step(f.x, 0.84);
		float word = max(st * step(0.2, h2), max(b1, b2 * step(0.45, h3))) * step(0.07, h1);
		float wrote = smoothstep(0.0, 0.06, full * 1.15 - along((id + 0.5) * vec2(0.30, 0.52)));
		word *= wrote * smoothstep(0.10, 0.22, de);
		slope = (fl.gb - 0.5) * 0.35;
		dark = 0.70 + 0.24 * smoothstep(0.35, 0.65, ink);
		base = mix(vec3(0.030, 0.026, 0.030), vec3(0.006, 0.006, 0.010), ink);
		rough = mix(0.55, 0.16, smoothstep(0.4, 0.7, ink));
		glow = word * (0.72 + 0.5 * surge);
		heart = word * (0.10 + 0.55 * surge);
	} else if (mode == 13) {
		// 맷돌 홈: 여덟 조각으로 나뉜 비스듬한 홈이 새겨지며 천천히 돈다. 갈린 가루가 홈에 허옇게 낀다
		float r = length(lp);
		float a = (shape == 3 ? lp.x * 0.5 : ang) + TIME * 0.35 * (1.0 - after);
		float sec = floor(a / 0.7853982);
		float la = (sec + 0.5) * 0.7853982;
		vec2 loc = shape == 3 ? vec2(fract(lp.x * 0.5) * 2.0, lp.y) : vec2(r * cos(a - la), r * sin(a - la));
		float gr = abs(fract((loc.y + loc.x * 0.42) / 0.40) - 0.5) * 0.40;
		float cut = smoothstep(0.065, 0.030, gr) * smoothstep(0.12, 0.32, r);
		float seam = shape == 3 ? 0.0 : smoothstep(0.045, 0.015, abs(r * sin(a - la + (a > la ? -0.3926991 : 0.3926991))));
		cut = max(cut, seam);
		slope = vec2(cos(la + 1.57), sin(la + 1.57)) * (fract((loc.y + loc.x * 0.42) / 0.40) - 0.5) * 0.9;
		dark = 0.86;
		base = mix(vec3(0.20, 0.185, 0.165) * (0.6 + 0.8 * fl.b), vec3(0.012), cut * 0.9);
		base += vec3(0.13, 0.12, 0.10) * smoothstep(0.62, 0.85, fl.g) * (1.0 - cut) * grown;
		rough = 0.88;
		glow = cut * (0.42 + 0.6 * surge);
		heart = cut * surge * 0.3;
	} else if (mode == 14) {
		// 쌓인 재: 부드러운 잿더미가 밀려와 덮이고, 밑에 남은 불씨가 숨 쉰다
		float soft = textureLod(flow_tex, uv * 0.45 + vec2(TIME * 0.006, 0.0), 2.5).g;
		float fine = textureLod(flow_tex, uv * 2.6, 0.0).b;
		vec2 q = w * 2.3;
		vec2 id = floor(q);
		float hs = fract(sin(dot(id, vec2(127.1, 311.7)) + seed) * 437.5);
		vec2 c = fract(q) - 0.5 - (vec2(hs, fract(hs * 31.0)) - 0.5) * 0.6;
		float coal = smoothstep(0.13, 0.02, length(c)) * step(0.62, hs) * (0.55 + 0.45 * sin(TIME * 2.6 + hs * 40.0));
		slope = vec2(soft - 0.5, textureLod(flow_tex, uv * 0.45 + 0.31, 2.5).g - 0.5) * 1.1 + (fine - 0.5) * 0.35;
		dark = 0.88 * smoothstep(-0.02, 0.16, de);
		base = mix(vec3(0.085, 0.080, 0.078), vec3(0.27, 0.26, 0.25), smoothstep(0.30, 0.72, soft * 0.8 + fine * 0.2));
		rough = 1.0;
		glow = coal * 0.85 + smoothstep(0.44, 0.34, soft) * (0.08 + 0.42 * surge) * smoothstep(0.30, 0.72, fine);
		heart = coal * 0.35 + smoothstep(0.38, 0.30, soft) * smoothstep(0.45, 0.8, fine) * surge * 0.25;
	} else if (mode == 15) {
		// 들리는 돌판: 반듯하게 다듬은 돌이 줄눈을 따라 하나씩 기울어 들린다
		vec2 q = vec2(lp.x / 0.92, lp.y / 0.58);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 id = floor(q);
		vec2 f = fract(q);
		float hs = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		float up_k = smoothstep(0.0, 0.2, full * 1.15 - along((id + 0.5) * vec2(0.92, 0.58)));
		vec2 ed = min(f, 1.0 - f) * vec2(0.92, 0.58);
		float gap = smoothstep(0.022 + 0.045 * up_k * (0.4 + 0.6 * hs), 0.004, min(ed.x, ed.y));
		slope = (vec2(hs, fract(hs * 57.0)) - 0.5) * 1.5 * up_k + (vec2(fl.g, fl.b) - 0.5) * 0.4;
		dark = 0.84;
		base = mix(vec3(0.115, 0.108, 0.100) * (0.45 + 0.6 * hs + 0.9 * fl.b * fl.g * 2.0), vec3(0.008), gap);
		rough = 0.82;
		glow = gap * (0.55 + 0.6 * surge) * (0.4 + 0.6 * up_k);
		heart = gap * surge * 0.35;
	} else if (mode == 16) {
		// 그물: 젖은 밧줄이 마름모로 엮여 퍼지고, 매듭마다 물이 맺힌다
		vec2 q = vec2(lp.x + lp.y, lp.x - lp.y) / 0.78 + (textureLod(flow_tex, uv * 0.6, 3.0).gb - 0.5) * 0.7;
		vec2 f = abs(fract(q) - 0.5);
		vec2 dl = (0.5 - f) * 0.55;
		float rope = max(smoothstep(0.050, 0.026, dl.x), smoothstep(0.050, 0.026, dl.y));
		float knot = smoothstep(0.115, 0.07, length(dl));
		float twist = 0.5 + 0.5 * sin((lp.x * (dl.x < dl.y ? -1.0 : 1.0) + lp.y) * 60.0);
		rope = max(rope, knot) * smoothstep(0.0, 0.08, front);
		slope = vec2(dl.x - dl.y, dl.x + dl.y) * rope * 2.2;
		dark = 0.46 + 0.46 * rope;
		base = mix(soil * 0.35, vec3(0.30, 0.235, 0.15) * (0.55 + 0.6 * twist), rope);
		rough = mix(0.35, 0.8, rope);
		glow = (1.0 - rope) * smoothstep(0.115, 0.05, min(dl.x, dl.y)) * (0.30 + 0.75 * surge);
		heart = knot * surge * 0.5;
	} else if (mode == 17) {
		// 눌린 사슬: 굵은 고리가 겹겹이 둘러 감기며 땅에 박힌다. 누운 고리와 선 고리가 번갈아 온다
		float r = length(lp);
		float row = floor((shape == 3 ? lp.y : r) / 0.70);
		float mid = (row + 0.5) * 0.70;
		float b = (shape == 3 ? lp.y : r) - mid + (fl.g - 0.5) * 0.10;
		float cnt = max(floor(3.1416 * abs(mid) / 0.46 + 0.5), 1.0) * 2.0;
		float s = shape == 3 ? lp.x / 0.46 : (ang / 6.2831853 + 0.5) * cnt;
		s += row * 0.37 * (shape == 3 ? 1.0 : 0.0) + (shape == 3 ? 0.0 : full * 1.2 * (mod(row, 2.0) * 2.0 - 1.0));
		float odd = step(1.0, mod(floor(s), 2.0));
		float x = (fract(s) - 0.5) * 0.46;
		float ring = abs(length(vec2(x / 0.33, b / 0.19)) - 0.78) * 0.21;
		float flat_l = smoothstep(0.056, 0.040, ring);
		float side_l = smoothstep(0.056, 0.042, abs(b)) * smoothstep(0.29, 0.27, abs(x));
		float link = mix(flat_l, side_l, odd);
		float bed = smoothstep(0.26, 0.12, abs(b)) * (1.0 - link) * smoothstep(0.30, 0.62, fl.b + 0.12 * surge);
		slope = (shape == 3 ? vec2(0.0, 1.0) : lp / max(r, 0.05)) * (link * b * 6.0 - bed * sign(b) * 0.5) + (fl.gb - 0.5) * 0.3;
		dark = 0.62 + 0.32 * link + 0.2 * bed;
		base = mix(soil * (0.35 + 0.4 * fl.b), mix(vec3(0.24, 0.23, 0.23), vec3(0.24, 0.115, 0.055), smoothstep(0.45, 0.75, fl.b)), link);
		rough = mix(0.95, 0.38, link);
		glow = bed * smoothstep(0.17, 0.06, abs(b)) * (0.30 + 0.55 * surge);
		heart = bed * smoothstep(0.08, 0.02, abs(b)) * surge * 0.12;
	} else if (mode == 18) {
		// 고철판: 크기가 다른 쇠판이 못머리째 우그러져 깔린다. 모서리마다 녹이 번진다
		vec2 q = lp + vec2(seed * 0.31, 0.0);
		float line_y = floor(q.y / 0.98);
		float ws = 0.95 + 1.0 * fract(sin(line_y * 91.7 + seed) * 43.7);
		vec2 sz = vec2(ws, 0.98);
		q.x += line_y * 0.47;
		vec2 id = floor(q / sz);
		vec2 f = fract(q / sz);
		float hs = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		vec2 ed = min(f, 1.0 - f) * sz;
		float near = min(ed.x, ed.y);
		float gap = smoothstep(0.028 + 0.02 * hs, 0.006, near);
		vec2 rv = ed.x < ed.y ? vec2(ed.x - 0.11, mod(f.y * sz.y, 0.245) - 0.1225) : vec2(ed.y - 0.11, mod(f.x * sz.x, 0.245) - 0.1225);
		float nail = smoothstep(0.050, 0.040, length(rv));
		vec2 dent = textureLod(flow_tex, uv * 0.7 + hs, 1.5).gb - 0.5;
		slope = dent * 1.6 + (vec2(hs, fract(hs * 57.0)) - 0.5) * 0.5 * grown + rv * nail * 22.0;
		float rust = smoothstep(0.36, 0.62, fl.b + 0.30 * smoothstep(0.16, 0.0, near));
		dark = 0.90;
		base = mix(vec3(0.125, 0.125, 0.130) * (0.6 + 0.7 * hs), vec3(0.155, 0.066, 0.026) * (0.6 + 0.8 * fl.g), rust * 0.85);
		base = mix(base * (1.0 - 0.6 * smoothstep(0.075, 0.050, length(rv)) * (1.0 - nail)), vec3(0.25, 0.23, 0.21), nail * 0.7);
		base = mix(base, vec3(0.006), gap);
		rough = mix(0.34, 0.9, rust);
		glow = gap * (0.42 + 0.55 * surge);
		heart = gap * surge * 0.35;
	} else if (mode == 19) {
		// 부은 기름: 검고 번들거리는 웅덩이. 얇은 막이 무지개로 비치고, 번지는 앞에서 불이 먼저 닿는다
		vec2 fw = textureLod(flow_tex, uv * 0.6 + vec2(TIME * 0.010, -TIME * 0.007), 1.5).gb;
		float film = textureLod(flow_tex, uv * 0.35 - vec2(TIME * 0.008, 0.0), 1.0).b;
		vec3 bow = 0.5 + 0.5 * cos(6.2831853 * (film * 3.2 + vec3(0.0, 0.33, 0.62)));
		slope = (fw - 0.5) * 0.45;
		dark = 0.94 * smoothstep(0.0, 0.10, de + 0.03);
		base = vec3(0.010, 0.008, 0.006) + bow * 0.045 * smoothstep(0.42, 0.62, film);
		rough = 0.06;
		float fire = textureLod(flow_tex, uv * 1.3 + vec2(0.0, -TIME * 0.30), 0.5).g;
		float lick = smoothstep(0.055 + 0.03 * surge, 0.0, abs(fire - 0.5)) * smoothstep(0.35, 0.65, fl.b);
		glow = lick * (0.10 + 0.55 * surge + 0.25 * hold);
		heart = lick * surge * 0.25;
	} else if (mode == 20) {
		// 깨진 유리: 얇고 뾰족한 조각이 따로따로 누워 등불을 되비춘다
		float pane = 0.0;
		float rim_l = 0.0;
		float tone = 0.0;
		vec2 lean_k = vec2(0.0);
		for (int i = 0; i < 3; i++) {
			float cell = 0.52 - 0.13 * float(i);
			vec2 o = vec2(float(i) * 0.21, float(i) * 0.33 + seed * 0.1);
			vec2 q = (lp + o) / cell;
			vec2 id = floor(q);
			float h1 = fract(sin(dot(id, vec2(127.1, 311.7)) + seed + float(i) * 7.0) * 437.5);
			float h2 = fract(h1 * 57.31);
			float h3 = fract(h1 * 91.17);
			float t = h1 * 6.2831853;
			vec2 c = (fract(q) - 0.5 - (vec2(h2, h3) - 0.5) * 0.3) * cell;
			vec2 u = vec2(c.x * cos(t) + c.y * sin(t), -c.x * sin(t) + c.y * cos(t));
			float big = cell * (0.16 + 0.12 * h3);
			// 세 변이 저마다 다르게 기운 세모
			float sd = max(max(dot(u, vec2(0.0, -1.0)) - big * 0.55, dot(u, normalize(vec2(1.0, 0.30 + 0.5 * h2))) - big * 0.7), dot(u, normalize(vec2(-1.0, 0.45 + 0.6 * h3))) - big * 0.8);
			float lie = step(0.18, h2) * smoothstep(0.0, 0.05, full * 1.2 - along((id + 0.5) * cell - o));
			float v = smoothstep(0.004, -0.004, sd) * lie;
			pane = max(pane, v);
			tone = mix(tone, h3, v);
			lean_k = mix(lean_k, vec2(cos(t * 3.0), sin(t * 3.0)), v);
			rim_l = mix(rim_l, smoothstep(0.016, 0.004, abs(sd + 0.006)), max(v, 0.0));
		}
		slope = lean_k * 0.75 * pane + (fl.gb - 0.5) * 0.3 * (1.0 - pane);
		rough = mix(0.9, 0.05, pane);
		float glint = pow(max(0.0, sin(tone * 47.0 + TIME * 1.3)), 10.0) * pane;
		dark = 0.55 + 0.33 * pane;
		base = mix(soil * 0.5, mix(vec3(0.030, 0.045, 0.040), vec3(0.17, 0.215, 0.20), tone), pane) + vec3(0.30, 0.36, 0.33) * rim_l * 0.6;
		glow = rim_l * (0.16 + 0.45 * surge);
		heart = glint * (0.16 + 0.30 * surge) + rim_l * surge * 0.12;
	} else if (mode == 21) {
		// 흩어진 깃: 검은 깃이 제멋대로 겹쳐 떨어진다. 깃대만 가늘게 비친다
		float vane = 0.0;
		float quill = 0.0;
		float barb = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 o = vec2(float(i) * 0.33, float(i) * 0.25 + seed * 0.1);
			vec2 q = (lp + o) / 0.64;
			vec2 id = floor(q);
			float h1 = fract(sin(dot(id, vec2(127.1, 311.7)) + seed + float(i) * 7.0) * 437.5);
			float h2 = fract(h1 * 57.31);
			float t = h1 * 6.2831853;
			vec2 c = (fract(q) - 0.5 - (vec2(h2, fract(h2 * 31.0)) - 0.5) * 0.24) * 0.64;
			vec2 u = vec2(c.x * cos(t) + c.y * sin(t), -c.x * sin(t) + c.y * cos(t));
			u.y += u.x * u.x * 1.4 * (h2 - 0.5);
			float k = clamp(u.x / 0.29, -1.0, 1.0);
			float half_v = 0.095 * sqrt(max(1.0 - k * k, 0.0)) * (1.0 - 0.35 * k);
			float down = smoothstep(0.0, 0.08, full * 1.2 - along((id + 0.5) * 0.64 - o));
			float v = smoothstep(0.004, -0.004, abs(u.y) - half_v) * down;
			vane = max(vane, v);
			barb = mix(barb, 0.5 + 0.5 * sin((u.x * 1.0 - abs(u.y) * 1.6) * 170.0), v);
			quill = mix(quill, smoothstep(0.007, 0.003, abs(u.y)) * step(abs(u.x), 0.32) * down, max(v, smoothstep(0.007, 0.003, abs(u.y)) * step(abs(u.x), 0.32)));
		}
		slope = (fl.gb - 0.5) * 0.3 + vane * (barb - 0.5) * vec2(0.5, 0.35);
		dark = 0.52 + 0.42 * vane;
		base = mix(soil * 0.6, mix(vec3(0.022, 0.024, 0.034), vec3(0.105, 0.115, 0.155), barb), vane) + vec3(0.16, 0.14, 0.12) * quill * 0.6;
		rough = mix(0.95, 0.42, vane);
		glow = quill * (0.30 + 0.5 * surge);
		heart = quill * surge * 0.3;
	} else if (mode == 22) {
		// 뻗는 그림자: 새까만 손가락이 나온 자리에서 바깥으로 자라 나온다. 빛나는 것은 손끝을 두른 가장자리뿐
		float r = shape == 3 ? abs(lp.y) : length(lp);
		float n = shape == 3 ? 0.0 : 11.0;
		float bend_k = (textureLod(flow_tex, uv * 0.5, 2.0).g - 0.5) * 0.9;
		float s = shape == 3 ? lp.y / 0.42 + bend_k * 1.4 : ang / 6.2831853 * n + bend_k * (0.5 + r * 0.25) + seed;
		float id = floor(s);
		float hs = fract(sin(id * 91.7 + seed) * 43.7);
		float wide = (shape == 3 ? 0.42 : 6.2831853 * max(r, 0.2) / n);
		float off_c = abs(fract(s) - 0.5) * wide;
		float u = along(lp);
		float tip = full * (0.80 + 0.32 * hs) * 1.05;
		float knuckle = 0.018 * sin(u * reach * 9.0 + hs * 9.0);
		float fat = mix(0.19, 0.055, clamp(u / max(tip, 0.05), 0.0, 1.0)) * smoothstep(tip, tip - 0.10, u) + knuckle * step(u, tip - 0.08);
		float fing = smoothstep(0.012, -0.012, off_c - fat);
		float rim_l = smoothstep(0.050, 0.0, abs(off_c - fat - 0.012)) * step(u, tip) * (1.0 - fing);
		slope = vec2(0.0);
		dark = 0.66 + 0.30 * fing;
		base = mix(vec3(0.030, 0.026, 0.036) * (0.5 + fl.b), vec3(0.0015), fing);
		rough = 1.0;
		glow = rim_l * (0.24 + 0.5 * surge) * (0.4 + 0.6 * fl.g);
		heart = rim_l * surge * 0.15;
	} else if (mode == 23) {
		// 부러진 널: 젖은 나무판이 결을 따라 쪼개져 어긋난다
		float row = floor(lp.y / 0.30);
		float hs = fract(sin(row * 91.7 + seed) * 43.7);
		float len = 1.15 + 0.8 * hs;
		float x = lp.x + hs * 5.0;
		float id = floor(x / len);
		float h2 = fract(sin(id * 37.1 + row * 11.3 + seed) * 91.3);
		float fy = fract(lp.y / 0.30);
		float jag = (textureLod(flow_tex, vec2(lp.y * 1.7, h2), 0.0).g - 0.5) * 0.30;
		float fx = (fract(x / len) - 0.5) * len;
		float endd = len * 0.5 - abs(fx + jag);
		float sided = min(fy, 1.0 - fy) * 0.30;
		float gap = max(smoothstep(0.020 + 0.018 * h2, 0.004, sided), smoothstep(0.045, 0.0, endd));
		float grain = textureLod(flow_tex, vec2(x * 0.10 + h2, lp.y * 2.3 + h2 * 3.0), 0.0).g;
		float knot = textureLod(flow_tex, vec2(x * 0.35, lp.y * 0.9 + h2), 1.0).b;
		slope = vec2((h2 - 0.5) * 0.9, (fy - 0.5) * 0.7 + (hs - 0.5) * 0.7) * grown + vec2(0.0, grain - 0.5) * 0.9;
		dark = 0.90;
		base = mix(vec3(0.060, 0.036, 0.020), vec3(0.250, 0.165, 0.095), clamp(grain * 1.25 - 0.18 + 0.25 * h2, 0.0, 1.0)) * (0.75 + 0.5 * knot);
		base = mix(base, vec3(0.40, 0.29, 0.18), smoothstep(0.12, 0.05, endd) * 0.5);
		base = mix(base, vec3(0.007, 0.005, 0.004), gap);
		rough = 0.62;
		glow = gap * (0.44 + 0.55 * surge);
		heart = gap * surge * 0.35;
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
	if (mode == 9 || mode == 19) {      // 물·기름: 붉은빛이 안으로 스미면 용암처럼 보인다 → 판정선만 남긴다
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
