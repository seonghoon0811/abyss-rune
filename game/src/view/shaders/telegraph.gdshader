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

uniform int mark = 0;    // 무엇이 긋고 갔나(boss.moves.*.mark, g1.3.794): 0 그냥 쓸림 · 1 날 · 2 무거운 것 · 3 발톱 · 4 사슬 · 5 밧줄 · 6 날아가는 것
uniform sampler2D track_tex : hint_default_black, filter_linear_mipmap, repeat_enable;   // = flow_tex

// 자국: at = (나아간 길이, 가로 자리) m, wide = 가로 전체, go = 흐름. → (파인 골, 옆으로 기운 정도, 밀려 올라온 흙 턱, 빛)
vec4 track(vec2 at, float wide, float go) {
	float wob = textureLod(track_tex, vec2(at.x * 0.09, at.y * 0.16), 1.0).g - 0.5;
	float fine = textureLod(track_tex, at * vec2(0.35, 0.9), 0.0).b;
	float head = 0.45 + 0.55 * smoothstep(0.35, 0.75, textureLod(track_tex, vec2(at.x * 0.13 - go * 0.35, floor(at.y / 1.1) * 0.37), 1.5).b);   // 앞으로 흐르는 결
	float pitch = mark == 1 ? 1.05 : (mark == 2 ? 1.50 : (mark == 3 ? 1.25 : 0.95));
	pitch = wide / max(floor(wide / pitch + 0.5), 1.0);     // 가장자리에서 잘린 자국이 없게 고르게 나눈다
	float s = at.y / pitch + wob * (mark == 2 ? 0.25 : 0.12);
	float id = floor(s);
	float hs = fract(sin(id * 12.99 + 3.1) * 43.7);
	float y = (fract(s) - 0.5) * pitch;
	if (mark == 1) {            // 날: 가늘고 깊은 한 줄, 곁에 스친 잔줄 하나. 양 끝이 뾰족하게 끊긴다
		// 줄마다 빠짐없이 동심으로 새기면 과녁이다(g1.3.970) → 절반은 비우고, 남은 것은 저마다 기울어 스친다
		float seg = fract(at.x / 3.4 + hs);
		float pick = fract(sin(floor(at.x / 3.4 + hs) * 7.13 + id * 31.7) * 437.5);
		y += (seg - 0.5) * (pick - 0.70) * 2.2 * pitch + (textureLod(track_tex, vec2(at.x * 0.07, id * 0.31), 4.0).g - 0.5) * 0.6;
		float w = step(0.42, pick) * (0.030 + 0.050 * pick) * smoothstep(0.0, 0.30, seg) * smoothstep(1.0, 0.72, seg);
		float cut = smoothstep(w, w * 0.35, abs(y)) * step(0.004, w);
		float side = smoothstep(0.018, 0.006, abs(y - 0.13 - 0.05 * wob)) * step(0.35, fine);
		float lip = smoothstep(0.17, w, abs(y)) * (1.0 - cut) * step(0.004, w);
		return vec4(max(cut, side * 0.6), sign(y) * (lip * 1.2 - cut * 2.0), lip * 0.8, (cut + side * 0.25) * head);
	}
	if (mark == 2) {            // 무거운 것: 넓고 얕은 골이 패고 흙이 양옆으로 밀려 쌓인다. 골 바닥에 끌린 줄
		float w = pitch * (0.27 + 0.05 * hs) + wob * 0.10;
		float bite = smoothstep(0.36, 0.60, textureLod(track_tex, vec2(at.x * 0.075 + hs * 3.0, id * 0.43), 3.0).g + 0.55 * (textureLod(track_tex, vec2(at.x * 0.05, at.y * 1.7), 1.0).g - 0.5) - 0.22 * abs(y) / pitch + 0.05);   // 무게가 실린 데만 패인다. 끝까지 이어진 골은 나이테였다(g1.3.970)
		w *= 0.55 + 0.45 * bite;
		float cut = smoothstep(w, w - 0.07, abs(y)) * bite;
		float lip = smoothstep(w - 0.02, w + 0.05, abs(y)) * smoothstep(w + 0.24, w + 0.06, abs(y)) * bite;
		float drag = smoothstep(0.42, 0.62, textureLod(track_tex, vec2(at.x * 0.07, at.y * 2.4), 0.0).g) * cut;
		return vec4(cut * (0.45 + 0.4 * drag), sign(y) * (lip * 2.0 - smoothstep(w - 0.12, w, abs(y)) * cut * 1.6) + (drag - 0.5) * cut * 0.5,
			lip * (0.7 + 0.6 * fine), (smoothstep(w - 0.10, w - 0.01, abs(y)) * cut * 0.85 + drag * 0.16) * head);
	}
	if (mark == 3) {            // 발톱: 네 줄이 한 벌. 가운데 둘이 길고 깊다
		// 네 줄이 자로 그은 듯 나란하고 온 자리에 되풀이되던 때는 무지개나 전파 그림이었다(g1.3.970) → 벌은 드문드문, 줄마다 굵기와 길이가 다르고 발끝이 떨린다
		float run = at.x / 2.9 + hs;
		float rake = fract(sin(floor(run) * 7.13 + id * 31.7) * 437.5);
		y += (textureLod(track_tex, vec2(at.x * 0.10 + hs, id * 0.31), 4.0).g - 0.5) * 0.9 + (fract(run) - 0.5) * (rake - 0.5) * 0.7;
		float q = y / 0.21 + 2.0;
		float n = floor(q);
		float hn = fract(sin(n * 91.7 + rake * 57.0) * 43.7);
		float seg = fract(run) + (hn - 0.5) * 0.30;
		float in4 = step(0.0, n) * step(n, 3.0) * step(0.30, rake);
		float w = mix(0.030, 0.095, hn) * (0.45 + 0.95 * fine) * smoothstep(0.10, 0.34, seg) * smoothstep(0.92, 0.60, seg) * in4;
		float yy = (fract(q) - 0.5 + (hn - 0.5) * 0.35) * 0.21;
		float cut = smoothstep(w, w * 0.4, abs(yy)) * step(0.004, w);
		float lip = smoothstep(0.10, w, abs(yy)) * (1.0 - cut) * step(0.004, w);
		return vec4(cut, sign(yy) * (lip * 1.2 - cut * 1.8), lip * (0.6 + 0.8 * fine), cut * head * 0.72);
	}
	if (mark == 4) {            // 사슬: 끌린 고리가 누운 것과 선 것이 번갈아 찍힌다
		float l = at.x / 0.30;
		float flat_k = step(mod(floor(l), 2.0), 0.5);
		vec2 e = vec2((fract(l) - 0.5) * 0.30, y);
		float o_d = abs(length(vec2(max(abs(e.x) - 0.07, 0.0), e.y)) - 0.085) - 0.028;
		float bar = max(abs(e.x) - 0.16, abs(e.y) - 0.032);
		float dd = flat_k > 0.5 ? o_d : bar;
		float cut = smoothstep(0.010, -0.010, dd);
		float trough = smoothstep(0.24, 0.12, abs(y + wob * 0.1));
		return vec4(max(cut, trough * 0.35), sign(y) * trough * 0.6 - cut * e.y * 6.0, smoothstep(0.34, 0.24, abs(y)) * (1.0 - trough), cut * 0.60 * head);
	}
	// 밧줄: 꼬인 가닥이 비스듬히 눌린 띠
	float tw = fract(at.x / 0.17 + y * 4.0);
	float band = smoothstep(0.13, 0.11, abs(y));
	float strand = smoothstep(0.0, 0.25, tw) * smoothstep(1.0, 0.75, tw);
	return vec4(band * (1.0 - 0.6 * strand), y * 5.0 * band + (tw - 0.5) * band * 0.8, smoothstep(0.24, 0.13, abs(y)) * (1.0 - band), band * (1.0 - strand) * head);
}

// 돌려친 사슬·밧줄(g1.3.985): 고리 모양으로 끝까지 이으면 사슬로 두른 과녁이었다 → 땅에 닿은 토막들이 저마다 다른 자리와 각으로 누워 스친다.
vec4 dragged(vec2 p, float reach_m, float own, float go) {
	vec4 best = vec4(0.0);
	for (int i = 0; i < 9; i++) {
		float k = float(i);
		float h1 = fract(sin(k * 12.99 + own * 7.7) * 437.5);
		float h2 = fract(h1 * 57.31 + k * 0.37);
		float h3 = fract(h2 * 91.17 + k * 0.61);
		float a = (k + 0.8 * h1) * 6.2831853 / 9.0;
		vec2 out_k = vec2(cos(a), sin(a));
		float t = a + 1.5707963 + (h1 - 0.35) * 1.3;                       // 휘두른 쪽을 따라가되 안팎으로 비낀다
		vec2 d = p - out_k * reach_m * mix(0.16, 0.92, sqrt(h2));
		vec2 q = vec2(d.x * cos(t) + d.y * sin(t), -d.x * sin(t) + d.y * cos(t));
		float half_l = reach_m * mix(0.22, 0.52, h3);
		float end = half_l - abs(q.x);
		if (end < 0.0) {
			continue;
		}
		q.y -= (q.x * q.x) * mix(0.10, 0.34, h1) / max(reach_m * 0.35, 0.8) + 0.10 * sin(q.x * 2.3 + h1 * 9.0) * h2;   // 저마다 다르게 휜다
		if (abs(q.y) > 0.40) {
			continue;
		}
		vec4 one = track(vec2(q.x + k * 1.7, q.y + 0.475), 0.95, go);      // 줄 하나 너비로 불러 한가운데 놓는다
		one *= smoothstep(0.0, 0.35, end) * mix(0.55, 1.0, h2) * smoothstep(0.40, 0.30, abs(q.y));
		if (one.x + one.z > best.x + best.z) {
			best = one;
		}
	}
	return best;
}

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
	} else if (mode == 1 && mark > 0) {
		// 휘두름: 그 무기의 자국이 치는 쪽으로 새겨져 간다
		// 도는 축이 몸 한가운데면 홈이 모두 동심원이라 돌리는 판이나 물결로 읽혔다(g1.3.974) → 축을 옆으로 빼고 큰 결로 휘어, 스치듯 비껴 간 자국이 된다
		vec2 hub = vec2(-0.12, seed - floor(seed) > 0.5 ? 0.34 : -0.34) * reach;
		vec2 arm = lp - hub + vec2(sin(lp.y * 0.9 + seed * 6.3), sin(lp.x * 0.75 + seed * 4.1)) * reach * 0.07;
		float r = length(arm);
		vec4 tr = mark == 4 || mark == 5 ? dragged(lp, reach, floor(seed * 13.0), TIME * 0.9 + full) : track(vec2(atan(arm.y, arm.x) * r, r), reach, TIME * 0.9 + full);
		vec2 out_d = arm / max(r, 0.01);
		slope = out_d * tr.y * grown + (fl.gb - 0.5) * 0.5;
		dark = 0.42 + 0.46 * tr.x + 0.16 * tr.z + 0.10 * fl.b;
		base = mix(soil * (0.7 + 0.8 * fl.b) * (1.0 + 0.9 * tr.z), vec3(0.008), tr.x);
		glow = tr.w * (0.40 + 0.45 * surge);
		heart = tr.w * tr.x * surge * 0.25;
	} else if (mode == 1) {
		// 휘두름: 돌아가는 결(반지름 줄)이 칼 가는 쪽으로 긁힌다
		float r = length(lp);
		float lane = r * 3.4 + (textureLod(flow_tex, vec2(ang * 0.16 + seed, r * 0.10), 4.0).g - 0.5) * 5.0;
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
	} else if (mode == 2 && mark == 6) {
		// 날아가는 것(화살·깃·종이, g1.3.864): 땅은 갈라지지 않는다. 풀과 먼지가 눕고, 지나갈 길을 따라 가는 바람 줄이 앞으로 달린다
		float lane = lp.y / 0.19 + (texture(flow_tex, vec2(lp.x * 0.05 + seed, lp.y * 0.12)).g - 0.5) * 1.6;
		float hs = fract(sin(floor(lane) * 7.77 + seed) * 91.3);
		float run = textureLod(flow_tex, vec2(lp.x * 0.05 - TIME * (0.5 + 0.3 * hs) - hs, hs * 5.0), 3.0).g;
		float wind = smoothstep(0.34, 0.0, abs(fract(lane) - 0.5)) * smoothstep(0.40, 0.72, run) * step(0.35, hs);
		float mid = 1.0 - smoothstep(0.0, half_w, abs(lp.y));
		slope = vec2(0.0, (fract(lane) - 0.5) * 0.5) + (fl.gb - 0.5) * 0.5;
		dark = 0.30 + 0.22 * mid + 0.12 * fl.b;
		base = soil * (0.55 + 0.7 * fl.b);
		glow = wind * (0.30 + 0.5 * surge) + mid * mid * 0.05;
		heart = wind * mid * surge * 0.35;
		seep_k = 0.30;
	} else if (mode == 2 && mark > 0) {
		// 내달림·찌름: 같은 자국이 앞으로 곧게 난다
		vec4 tr = track(vec2(lp.x, lp.y + half_w), half_w * 2.0, TIME * 1.3 + full);
		slope = vec2(0.0, tr.y) * grown + (fl.gb - 0.5) * 0.5;
		dark = 0.44 + 0.44 * tr.x + 0.16 * tr.z + 0.10 * fl.b;
		base = mix(soil * (0.7 + 0.8 * fl.b) * (1.0 + 0.9 * tr.z), vec3(0.008), tr.x);
		glow = tr.w * (0.40 + 0.45 * surge);
		heart = tr.w * tr.x * surge * 0.25;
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
			// 가닥이 성기게만 비치고 한가운데는 비어 있다. 고르게 채우면 얼룩말 무늬가 된다(g1.3.926)
			strand *= smoothstep(0.38, 0.72, texture(flow_tex, uv * 0.55 + vec2(TIME * 0.02, 0.0)).b) * (shape == 3 ? 1.0 : smoothstep(0.2, 1.5, r));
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
		float thick = mix(0.35, 1.0, step(0.5, fract(lane * 0.5))) * clamp(lane_w * 0.17, 0.075, 0.20);
		float taper = pow(clamp(seg / 0.10, 0.0, 1.0), 0.5) * pow(clamp((0.80 - seg) / 0.80, 0.0, 1.0), 0.55);
		thick *= taper * step(0.14, cut_id);
		// 돌에 끌로 판 홈(g1.3.864): 넓고 이가 빠졌고 깊은 데만 달아 있다. 고른 가는 줄이 통째로 빛나면 네온 간판으로 보였다
		float ln = abs(s_at - (lane + 0.5) * lane_w) - thick + (fl.g - 0.5) * 0.09 + (fl.b - 0.5) * 0.04;       // 홈 가장자리까지(안쪽이 -)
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
		float bed = smoothstep(0.0, -max(thick, 0.02) * 0.9, ln) * has;       // 홈 바닥
		float ember = smoothstep(0.36, 0.66, textureLod(flow_tex, w * 0.16 + seed, 1.0).g + 0.10 * surge);
		glow = on * (bed * mix(0.16, 0.95, ember) * (0.7 + 0.4 * pulse) + lip * 0.05);
		heart = on * bed * bed * ember * (0.10 + 0.70 * surge);
	} else if (mode == 9) {
		// 고인 물(g1.3.655): 땅이 짙게 젖어 번지고, 바닥이 비치는 얕은 물에 빗겨 드는 빛이 잔물결을 따라 끊겨 어린다.
		// 구름 무늬 원판에 동심원을 그으면 동전으로 읽혔다(g1.3.885) → 물가는 들쭉날쭉하고, 속은 어둡고, 물결은 치는 순간에만 퍼진다
		vec2 wq = w * 0.9 + vec2(seed);
		float n1 = textureLod(flow_tex, wq * 0.30 + vec2(TIME * 0.05, TIME * 0.03), 3.5).g;
		float n2 = textureLod(flow_tex, wq * 0.46 - vec2(TIME * 0.04, TIME * 0.06), 3.0).g;
		float shore = textureLod(flow_tex, wq * 0.17, 1.5).g;
		float r = length(lp);
		float ph = r * 9.0 - TIME * 5.0;
		float ring_k = smoothstep(reach, reach * 0.2, r) * beat;
		slope = vec2(n1 - 0.5, n2 - 0.5) * 0.7 + (r > 0.05 ? lp / r : vec2(0.0)) * sin(ph) * 0.22 * ring_k;
		float wet = smoothstep(-0.06, 0.16, de + (shore - 0.5) * 0.9) * grown;                  // 젖은 땅
		float film = smoothstep(0.10, 0.30, de + (shore - 0.5) * 1.3 + (n1 - 0.5) * 0.10) * grown;   // 고인 물
		rough = mix(0.62, 0.20, film);
		dark = 0.30 * wet + 0.46 * film;
		float lip = film * (1.0 - film) * 4.0;                                                  // 물가의 얇은 테
		// 빗긴 물결 등성이: 긴 결이 끊기며 흐른다
		vec2 gq = vec2(dot(wq, vec2(0.94, 0.34)), dot(wq, vec2(-0.34, 0.94)));
		float glint = textureLod(flow_tex, vec2(gq.x * 0.16 + TIME * 0.03, gq.y * 0.95 + n1 * 0.5 - TIME * 0.02), 1.2).g;
		glint = smoothstep(0.60, 0.76, glint) * smoothstep(0.35, 0.62, n2);
		base = mix(soil * 0.42, mix(vec3(0.020, 0.030, 0.034), vec3(0.072, 0.092, 0.098), smoothstep(0.38, 0.66, n1 * 0.6 + n2 * 0.4)), film);
		base += vec3(0.090, 0.112, 0.116) * (glint * 1.3 + ring_k * pow(clamp(sin(ph), 0.0, 1.0), 4.0) * 0.7) * film;
		base += vec3(0.055, 0.060, 0.058) * lip;
		glow = 0.0;
		heart = 0.0;
		lead = 0.0;
	} else {
		// 돋는 결정: 서리처럼 각진 면이 번지고 모서리가 빛난다
		// 모든 모서리가 고르게 빛나면 네온 그물이었다(g1.3.887) → 얼음장마다 두께가 다르고, 빛은 몇 군데 깊은 금에서만 샌다
		vec4 a = texture(crystal_tex, uv);
		float on = smoothstep(0.0, 0.04, front - (a.a - 0.5) * 0.22);
		grown = on;
		float cloud = textureLod(flow_tex, w * 0.21 + seed, 1.5).g;
		float hair = textureLod(flow_tex, w * 0.9 + a.a * 7.0, 1.6).b;                    // 판마다 다른 방향의 잔금
		slope = (a.gb - 0.5) * 1.3 + (hair - 0.5) * 0.35;
		rough = 0.34 + 0.25 * cloud;
		float ed = a.r * 0.20;
		float rim_l = smoothstep(0.020, 0.0, ed);
		float leak = smoothstep(0.50, 0.66, cloud + 0.10 * surge);
		dark = 0.60 + 0.28 * a.a;
		base = mix(soil * 0.7, soil * 1.5 + vec3(0.02, 0.03, 0.04), a.a * 0.75 + (cloud - 0.5) * 0.5);
		base += vec3(0.16, 0.19, 0.21) * smoothstep(0.70, 0.86, hair) * (0.3 + a.a) * 0.5;   // 흰 서리결
		base = mix(base, vec3(0.012, 0.016, 0.020), rim_l * (1.0 - leak) * 0.8);             // 빛이 없는 금은 검게 갈라진 틈
		glow = (rim_l * 0.85 + smoothstep(0.10, 0.0, ed) * 0.16) * mix(0.05, 1.0, leak);
		heart = rim_l * leak * (0.12 + 0.6 * surge);
	}

#include "res://src/view/shaders/telegraph_end.gdshaderinc"
