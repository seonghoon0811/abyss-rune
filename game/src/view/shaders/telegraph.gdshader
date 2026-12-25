// 적 공격 예고와 남는 장판(g1.3.215 v3) — 「땅이 먼저 반응한다」.
// 성훈 님 12-22 「빨간 원형 표기 너무 짜치고 이상해」: v2(g1.3.60)는 기술 31종이 모두 같은 붉은 도형(흰 테 + 빗금 + 차오르는 면)이었다.
// 이제 기술의 재질마다 땅이 다르게 변한다: 0 갈라지는 땅 · 1 긁힌 결(휘두름) · 2 쓸린 골(돌진·사슬·광차) · 3 넋 · 4 공허 ·
//   5 타들어 가는 땅(폭약) · 6 떨어지는 것의 그림자(낙석) · 7 새겨지는 룬 · 8 돋는 결정 · 9 고인 물(밟으면 발이 무겁다)
//   10부터는 telegraph_foe·telegraph_boss.gdshader: 한 셰이더가 서른일곱 무늬를 다 지면 느린 그림 카드에서 모든 예고가 무거워진다(g1.3.793)
//   그 적이 지닌 것(g1.3.786): 10 벌집 · 11 흘러내린 촛농 · 12 번진 먹과 적힌 줄 · 13 맷돌 홈 · 14 쌓인 재 · 15 들리는 돌판 · 16 그물
//   17 눌린 사슬 고리 · 18 못 박힌 고철판 · 19 부은 기름 · 20 깨진 유리 · 21 흩어진 깃 · 22 뻗는 그림자 손 · 23 부러진 널(g1.3.792)
//   보스의 것(g1.3.793): 24 돌문 · 25 성문 · 26 톱니 · 27 거미줄 · 28 눈금 고리 · 29 터진 물길 · 30 관뚜껑 · 31 뿌리 · 32 기와 · 33 덧문 · 34 감긴 밧줄 · 35 광맥 · 36 발자국
// 읽는 법은 하나로 지킨다(재질이 달라도 배울 것은 한 번):
//   ① 가장자리 = 판정 모양 그대로, 0.12초 안에 다 드러나고 끝까지 밝다
//   ② 안쪽은 어두워진다(밝은 돌길에서도 어두운 흙에서도 자리가 읽힘)
//   ③ 무늬가 나온 자리에서 바깥으로 번지고, 가장자리에 닿는 순간이 타격. 마지막 순간 틈 속 빛이 확 달아오른다
//   ④ 때린 뒤 빛은 바로 꺼지고 자국만 식는다(이제 안전). 남는 장판(hold)은 무늬가 가득 찬 채 숨 쉬다가 끝날 때 오그라든다
// 메시는 네모 판 하나를 같이 쓰고 모양(원·고리·부채꼴·띠)은 여기서 거리로 셈한다 → 크기마다 메시를 새로 짓지 않는다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, specular_schlick_ggx;

#include "res://src/view/shaders/telegraph_top.gdshaderinc"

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

#include "res://src/view/shaders/telegraph_end.gdshaderinc"
