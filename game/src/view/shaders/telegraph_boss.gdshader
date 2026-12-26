// 보스마다 제 것으로 변하는 땅(무늬 24~36). 읽는 법과 번호는 telegraph.gdshader 첫머리.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, specular_schlick_ggx;

#include "res://src/view/shaders/telegraph_top.gdshaderinc"

	if (mode == 24) {
		// 돌문: 무덤 문짝이 땅에 새겨진다. 네모 테가 겹겹이 들어가고 가운데 틈이 때리는 순간에 맞춰 벌어진다
		vec2 q = lp / max(reach, 0.5);
		if (shape == 3) {
			q = vec2(lp.x / reach * 2.0 - 1.0, lp.y / half_w) * vec2(1.0, 0.8);
		}
		vec2 leaf = vec2(q.x, abs(q.y) - 0.42);
		float box = max(abs(leaf.x) * 0.62, abs(leaf.y) * 1.25);
		float st = box * 9.0;
		float groove = smoothstep(0.16, 0.06, abs(fract(st) - 0.5)) * step(0.6, st) * step(st, 5.2);
		float mouth = smoothstep(0.012 + 0.055 * full, 0.0, abs(q.y) - 0.004) ;
		float stud = smoothstep(0.050, 0.038, length(vec2(abs(q.x) - 0.52, abs(q.y) - 0.76)));
		slope = vec2(sign(leaf.x), sign(q.y)) * groove * 0.7 + (fl.gb - 0.5) * 0.7;
		dark = 0.90;
		base = vec3(0.165, 0.158, 0.146) * (0.55 + 0.6 * fl.g + 0.3 * fract(st * 0.5)) * (1.0 - 0.75 * groove) + vec3(0.09) * stud;
		base = mix(base, vec3(0.004), mouth);
		rough = 0.85;
		glow = groove * (0.10 + 0.16 * surge) * (0.4 + 0.9 * fl.g) + mouth * (0.62 + 0.45 * surge);
		heart = mouth * (0.08 + 0.30 * surge);
	} else if (mode == 25) {
		// 성문: 두꺼운 널을 쇠띠로 묶은 문짝. 쇠띠의 못이 줄지어 박히고 널 사이가 벌어진다
		vec2 q = lp + vec2(0.0, seed * 0.03);
		float bw = 0.42;
		float by = abs(fract(q.y / bw) - 0.5) * bw;
		float hs = fract(sin(floor(q.y / bw) * 91.7 + seed) * 43.7);
		float gap = smoothstep(bw * 0.5 - 0.030 - 0.02 * hs, bw * 0.5 - 0.004, by);
		float bx = abs(fract(lp.x / 1.25 + 0.5) - 0.5) * 1.25;
		float band = smoothstep(0.170, 0.155, bx);
		float lip = smoothstep(0.170, 0.150, bx) * smoothstep(0.125, 0.150, bx);
		float nail = band * smoothstep(0.058, 0.044, length(vec2(bx, (fract(q.y / bw) - 0.5) * bw)));
		float grain = textureLod(flow_tex, vec2(lp.x * 0.12 + hs, q.y * 1.9 + hs * 3.0), 0.0).g;
		slope = vec2(0.0, (fract(q.y / bw) - 0.5) * 1.1 + (grain - 0.5) * 0.7) * (1.0 - band) + vec2(sign(fract(lp.x / 1.25 + 0.5) - 0.5) * lip * 1.4, 0.0) + (fl.gb - 0.5) * 0.4 * band;
		dark = 0.92;
		base = mix(vec3(0.040, 0.026, 0.018), vec3(0.150, 0.098, 0.060), clamp(grain * 1.3 - 0.2, 0.0, 1.0)) * (0.7 + 0.6 * hs);
		base = mix(base, vec3(0.006, 0.004, 0.003), gap);
		base = mix(base, mix(vec3(0.105, 0.102, 0.105), vec3(0.150, 0.075, 0.035), smoothstep(0.45, 0.70, fl.b)), band);
		base = mix(base, vec3(0.23, 0.215, 0.20), nail);
		rough = mix(0.75, 0.42, band);
		gap *= 1.0 - band;
		glow = gap * (0.45 + 0.55 * surge) + smoothstep(0.215, 0.165, bx) * (1.0 - band) * 0.18;
		heart = gap * surge * 0.35;
	} else if (mode == 26) {
		// 톱니: 맞물린 쇠 바퀴가 겹마다 거꾸로 돈다. 이 사이로 밑의 열이 비친다
		float r = shape == 3 ? abs(lp.y) + 0.3 : length(lp);
		float bandw = 0.78;
		float row = floor(r / bandw);
		float br = fract(r / bandw);
		float dirn = mod(row, 2.0) * 2.0 - 1.0;
		float n = max(floor(6.2831853 * (row + 0.75) * bandw / 0.46), 5.0);
		float turn_a = shape == 3 ? lp.x / 0.46 + dirn * TIME * 0.5 : ang / 6.2831853 * n + dirn * (TIME * 0.45 * (1.0 - after) + full * 1.5);
		float tooth = smoothstep(0.17, 0.23, abs(fract(turn_a) - 0.5));
		float rim_r = mix(0.93, 0.74, tooth);
		float body_k = smoothstep(rim_r, rim_r - 0.03, br) * smoothstep(0.03, 0.06, br);
		float hole = smoothstep(0.105, 0.085, length(vec2((fract(turn_a * 0.5) - 0.5) * 2.0 * 0.46, (br - 0.36) * bandw)));
		float metal = body_k * (1.0 - hole);
		float groove = smoothstep(0.03, 0.01, abs(br - 0.62)) * metal;
		vec2 out_d = shape == 3 ? vec2(0.0, sign(lp.y)) : lp / max(r, 0.05);
		slope = out_d * (smoothstep(rim_r - 0.09, rim_r, br) * 1.3 - smoothstep(0.14, 0.05, br) * 1.0 + groove) * metal + (fl.gb - 0.5) * 0.35;
		dark = 0.90;
		base = mix(vec3(0.008, 0.007, 0.006), mix(vec3(0.150, 0.128, 0.098), vec3(0.075, 0.105, 0.090), smoothstep(0.48, 0.72, fl.b)) * (0.7 + 0.5 * fl.g), metal);
		rough = mix(0.95, 0.38, metal);
		float under = (1.0 - metal) * (1.0 - hole) * smoothstep(rim_r + 0.10, rim_r, br);
		glow = under * (0.30 + 0.40 * surge) * (0.5 + 0.5 * fl.g);
		heart = under * surge * 0.10;
	} else if (mode == 27) {
		// 거미줄: 굵은 줄이 나온 자리에서 제멋대로 뻗고, 가로줄은 늘어지고 더러 끊겨 있다. 엉긴 실이 막처럼 남고 알집이 부푼다
		// 고른 방사줄과 동심 줄이던 때는 거미줄 그림을 찍어 놓은 것 같았다(g1.3.940)
		vec2 warp = 0.5 * vec2(sin(lp.y * 1.15 + seed) + 0.5 * sin(lp.x * 2.1 + seed * 1.9), sin(lp.x * 1.05 + seed * 2.7) + 0.5 * sin(lp.y * 2.3 + seed * 0.6));
		vec2 q = lp + warp * 0.7;
		float r = shape == 3 ? q.x : length(q);
		float n = shape == 3 ? 1.0 : 15.0;
		float a = shape == 3 ? q.y / 0.52 : (atan(q.y, q.x) / 6.2831853 + 0.5) * n;
		float ai = floor(a);
		float h0 = fract(sin(mod(ai, n + 60.0 * step(n, 1.5)) * 91.7 + seed) * 43.7);
		float h1 = fract(sin(mod(ai + 1.0, n + 60.0 * step(n, 1.5)) * 91.7 + seed) * 43.7);
		// 줄마다 자리가 어긋난다: 왼쪽 줄은 h0, 오른쪽 줄은 h1만큼
		float lo = (h0 - 0.5) * 0.62;
		float hi = 1.0 + (h1 - 0.5) * 0.62;
		float fr = fract(a);
		float gap_w = shape == 3 ? 0.52 : 6.2831853 * r / n;
		float to_line = min(abs(fr - lo), abs(fr - hi)) * gap_w;
		float inner_k = smoothstep(lo - 0.02, lo + 0.02, fr) * smoothstep(hi + 0.02, hi - 0.02, fr);
		float spoke = smoothstep(0.012 + 0.018 * h0, 0.004, to_line);
		float fa = clamp((fr - lo) / max(hi - lo, 0.1), 0.0, 1.0);
		float sag = (fa - 0.5) * (fa - 0.5) * 4.0;
		float rr = r / (0.30 + 0.24 * h0) + (0.30 + 0.35 * h1) * (1.0 - sag) + h0 * 3.0;
		float cell_h = fract(sin(dot(vec2(mod(ai, 75.0), floor(rr)), vec2(12.99, 78.23)) + seed) * 43.7);
		float web = smoothstep(0.022, 0.006, abs(fract(rr) - 0.5) * (0.30 + 0.24 * h0)) * step(0.36, cell_h) * inner_k;
		vec2 ep = vec2((fa - 0.5) * gap_w, (fract(rr) - 0.5) * 0.42);
		float egg_r = 0.15 * step(0.86, cell_h) * (0.6 + 0.6 * fract(cell_h * 31.0)) * smoothstep(0.0, 0.12, front) * smoothstep(0.42, 0.60, gap_w);
		float egg = smoothstep(egg_r, egg_r - 0.03, length(ep)) * step(0.01, egg_r);
		float film = smoothstep(0.48, 0.72, textureLod(flow_tex, uv * 0.55 + seed * 0.13, 1.0).g) * (0.35 + 0.65 * texture(flow_tex, vec2(a * 0.35, r * 0.05)).b);
		float silk = max(max(spoke, web), film * 0.45);
		slope = ep * egg * 9.0 + (fl.gb - 0.5) * 0.4;
		dark = 0.58 + 0.34 * max(silk, egg);
		base = mix(vec3(0.028, 0.022, 0.030), vec3(0.34, 0.325, 0.29) * (0.5 + 0.8 * fl.g), silk * 0.75);
		base = mix(base, vec3(0.31, 0.26, 0.21) * (0.65 + 0.7 * fl.b), egg);
		rough = mix(0.95, 0.5, egg);
		glow = egg * (0.16 + 0.5 * surge) * smoothstep(egg_r, 0.0, length(ep)) * 1.4 + silk * 0.20 * surge;
		heart = egg * surge * 0.25;
	} else if (mode == 28) {
		// 눈금 고리: 다듬은 돌 고리에 놋쇠 눈금이 새겨지고, 고리마다 다른 빠르기로 돌아가 맞춰진다
		float r = shape == 3 ? lp.x : length(lp);
		float bw = 0.66;
		float row = floor(r / bw);
		float br = fract(r / bw) * bw;
		float hs = fract(sin(row * 91.7 + seed) * 43.7);
		float per = max(floor(6.2831853 * (row + 0.6) * bw / 0.21), 8.0);
		float turned = (1.0 - full) * (hs - 0.5) * 2.4;          // 다 돌아 멈추는 순간이 타격
		float a = shape == 3 ? lp.y / 0.21 + turned * 5.0 : (ang / 6.2831853 + turned * 0.35) * per;
		float major = step(mod(floor(a), 5.0), 0.5);
		float tall = mix(0.13, 0.30, major);
		float tick = smoothstep(0.17, 0.09, abs(fract(a) - 0.5)) * smoothstep(0.07, 0.085, br) * smoothstep(0.085 + tall, 0.07 + tall, br);
		float seam = smoothstep(0.030, 0.012, min(br, bw - br));
		float line = smoothstep(0.012, 0.005, abs(br - 0.52));
		vec2 out_d = shape == 3 ? vec2(1.0, 0.0) : lp / max(r, 0.05);
		slope = out_d * (hs - 0.5) * 0.5 + (fl.gb - 0.5) * 0.25;
		dark = 0.90;
		base = vec3(0.130, 0.128, 0.122) * (0.5 + 0.7 * hs + 0.35 * fl.g);
		base = mix(base, vec3(0.30, 0.225, 0.115), max(tick, line * 0.7) * 0.85);
		base = mix(base, vec3(0.005), seam);
		rough = mix(0.55, 0.30, tick);
		glow = seam * (0.40 + 0.40 * surge) + tick * (0.06 + 0.22 * surge) * mix(0.5, 1.0, major);
		heart = seam * surge * 0.12;
	} else if (mode == 29) {
		// 터진 물길: 바닥 틈으로 솟은 물이 바깥으로 밀려 나가며 거품 줄을 남긴다
		float r = shape == 3 ? lp.x : length(lp);
		vec2 out_d = shape == 3 ? vec2(1.0, 0.0) : lp / max(r, 0.05);
		float n1 = textureLod(flow_tex, uv * 0.5 - vec2(TIME * 0.02), 3.0).g;
		// 거품이 무늬 그림의 네모 점으로 깨져 보였다(g1.3.937) → 흐린 층 둘을 겹쳐 실처럼 이어지는 거품 가장자리만 남긴다
		float fa = textureLod(flow_tex, uv * 0.95 + vec2(TIME * 0.03, 0.0), 2.0).b;
		float fb = textureLod(flow_tex, uv * 1.5 - vec2(0.0, TIME * 0.025) + fa * 0.10, 2.0).g;
		float n2 = clamp(0.5 + (fa * 0.5 + fb * 0.5 - 0.5) * 1.8, 0.0, 1.0);
		float lace = max(smoothstep(0.045, 0.0, abs(fa - 0.5)), smoothstep(0.045, 0.0, abs(fb - 0.5)) * 0.8);
		float wave = r * 5.2 - (TIME * 1.2 + full * 6.0) * (1.0 - after) + n1 * 7.0;
		float crest = pow(0.5 + 0.5 * sin(wave), 6.0);
		float foam = clamp(lace * 0.85 + smoothstep(0.55, 0.95, n2 * 0.5 + crest * 0.6) * 0.7, 0.0, 1.0) * smoothstep(0.02, 0.45, crest);
		slope = out_d * cos(wave) * 0.35 + (vec2(n1, n2) - 0.5) * 0.4;
		dark = 0.86 * smoothstep(0.0, 0.10, de + 0.03);
		base = mix(vec3(0.010, 0.022, 0.026), vec3(0.036, 0.070, 0.074), n1);
		base = mix(base, vec3(0.42, 0.47, 0.46), foam * 0.8);
		rough = mix(0.07, 0.85, foam);
		glow = crest * (1.0 - foam) * (0.10 + 0.42 * surge);
		heart = crest * n2 * surge * 0.22;
	} else if (mode == 30) {
		// 관뚜껑: 급히 묻은 관들이 드러나고, 뚜껑이 저마다 비스듬히 밀려 열린다. 크기·방향·자리를 흩뜨리고 빈 자리를 둔다(같은 크기로 줄 세우면 타일로 보인다, g1.3.810)
		vec2 cell = vec2(1.72, 1.02);
		vec2 q = lp / cell + vec2(seed * 0.1, 0.0);
		q.x += fract(sin(floor(q.y) * 45.3 + seed) * 17.7);
		vec2 id = floor(q);
		float hs = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		float h2 = fract(hs * 57.3);
		float h3 = fract(hs * 311.7);
		float lay = (h2 - 0.5) * 0.62;            // 관째 틀어진 각
		float grow = mix(1.25, 1.0, h3);         // 어린 관부터 큰 관까지
		vec2 f = (fract(q) - 0.5) * cell + vec2(h3 - 0.5, h2 - 0.5) * vec2(0.20, 0.14);
		f = vec2(f.x * cos(lay) + f.y * sin(lay), -f.x * sin(lay) + f.y * cos(lay)) * grow;
		f.x *= h3 > 0.5 ? 1.0 : -1.0;             // 머리 둔 쪽도 제각각
		f += step(0.80, fract(hs * 91.1)) * 9.0;  // 다섯에 하나는 빈 자리
		float opened = smoothstep(0.1, 1.0, full * 1.3 - hs * 0.3);
		float t = (hs - 0.5) * 0.45 * opened;
		vec2 u = vec2(f.x * cos(t) + f.y * sin(t), -f.x * sin(t) + f.y * cos(t)) + vec2(0.0, (hs - 0.5) * 0.18 * opened);
		// 어깨가 넓고 발치가 좁은 여섯 모
		float wide = u.x > 0.28 ? mix(0.27, 0.17, clamp((u.x - 0.28) / 0.36, 0.0, 1.0)) : mix(0.13, 0.27, clamp((u.x + 0.64) / 0.92, 0.0, 1.0));
		float lid_d = min(wide - abs(u.y), 0.64 - abs(u.x));
		float wide0 = f.x > 0.28 ? mix(0.30, 0.20, clamp((f.x - 0.28) / 0.38, 0.0, 1.0)) : mix(0.16, 0.30, clamp((f.x + 0.66) / 0.94, 0.0, 1.0));
		float pit_d = min(wide0 - abs(f.y), 0.67 - abs(f.x));
		// 흙에 반쯤 묻힌 것만 남긴다: 또렷한 윤곽이 줄지어 있으면 관 그림표로 읽힌다(g1.3.937)
		float bury = smoothstep(0.40, 0.52, textureLod(flow_tex, uv * 0.55 + seed * 0.17, 1.0).b + 0.10 * opened - 0.02);
		float chip = (textureLod(flow_tex, uv * 2.2, 1.0).g - 0.5) * 0.09;
		lid_d += chip;
		pit_d += chip * 0.7;
		float lid = smoothstep(-0.006, 0.006, lid_d) * bury;
		float pit = smoothstep(-0.006, 0.010, pit_d) * (1.0 - lid) * bury;
		float rim_l = smoothstep(0.012, 0.022, lid_d) * smoothstep(0.058, 0.046, lid_d);
		float cross_l = max(smoothstep(0.022, 0.014, abs(u.y)) * step(abs(u.x), 0.46), 0.0);
		slope = vec2(t * 1.6, (hs - 0.5) * 0.8 * opened) * lid + (fl.gb - 0.5) * 0.6 + vec2(0.0, sign(u.y)) * rim_l * 0.8;
		dark = 0.80 + 0.14 * max(lid, pit);
		base = mix(soil * (0.45 + 0.6 * fl.g), vec3(0.105, 0.098, 0.090) * (0.35 + 0.5 * hs + 0.9 * fl.g * fl.b * 2.0) * (1.0 - 0.45 * rim_l - 0.35 * cross_l), lid);
		base = mix(base, vec3(0.004, 0.003, 0.004), pit);
		rough = 0.88;
		glow = pit * (0.50 + 0.6 * surge);
		heart = pit * surge * 0.16;
	} else if (mode == 31) {
		// 뿌리: 굵은 뿌리가 흙을 들추며 갈라져 뻗는다. 껍질에 이끼가 끼었고 들린 흙 밑이 비친다
		// 한가운데에서 고르게 뻗던 때는 해 그림이었다(g1.3.937) → 가운데를 비켜난 밑동에서, 뿌리마다 굵기와 길이가 다르고 몇은 없다
		vec2 stem = shape == 3 ? vec2(0.0) : vec2(cos(seed * 2.3), sin(seed * 2.3)) * reach * 0.30;
		vec2 rp = lp - stem;
		float ra = atan(rp.y, rp.x);
		float r = shape == 3 ? lp.x : length(rp);
		float w1 = (textureLod(flow_tex, uv * 0.30, 4.0).g - 0.5);
		float w2 = (textureLod(flow_tex, uv * 0.75 + 0.3, 3.5).b - 0.5);
		float best = 99.0;
		float side_s = 0.0;
		for (int i = 0; i < 2; i++) {
			float n = i == 0 ? 6.0 : 13.0;
			float a = shape == 3 ? lp.y / (i == 0 ? 0.95 : 0.50) + w1 * 1.6 + w2 * 0.5 : ra / 6.2831853 * n + w1 * (1.6 + r * 0.9) + w2 * 0.8 + seed * float(i + 1);
			float rid = shape == 3 ? floor(a) : mod(floor(a), n);
			float rh = fract(sin((rid + float(i) * 23.0) * 91.7 + seed) * 43.7);
			float seg = shape == 3 ? (i == 0 ? 0.95 : 0.50) : 6.2831853 * max(r, 0.15) / n;
			float s = (fract(a) - 0.5 + (rh - 0.5) * 0.35) * seg;
			float thick = (i == 0 ? 0.17 : 0.085) * mix(1.15, 0.35, clamp(along(lp), 0.0, 1.0)) * (1.0 + 0.5 * w2) * mix(0.45, 1.45, rh) * smoothstep(0.0, 0.25, mix(0.45, 1.5, fract(rh * 7.3)) - along(lp));
			float k = abs(s) / max(thick, 0.01);
			k += float(i) * 0.12;                                 // 가는 뿌리는 굵은 뿌리 밑으로
			if (k < best) {
				best = k;
				side_s = s / max(thick, 0.01);
			}
		}
		if (shape != 3) {   // 밑동: 가닥들이 한 점에 바늘처럼 모이지 않게 옹이로 덮는다
			float knot = r / (0.20 + 0.05 * reach + 0.5 * w2);
			if (knot < best) {
				best = knot;
				side_s = (fl.g - 0.5) * 1.6;
			}
		}
		float root = smoothstep(1.0, 0.86, best) * smoothstep(0.0, 0.10, front);
		vec2 across = shape == 3 ? vec2(0.0, 1.0) : vec2(-lp.y, lp.x) / max(length(lp), 0.05);
		float bark = textureLod(flow_tex, uv * 3.0, 0.0).g;
		slope = across * side_s * root * 1.7 + (vec2(bark, fl.b) - 0.5) * 0.9;
		dark = 0.66 + 0.30 * root;
		base = mix(soil * (0.35 + 0.6 * fl.g), mix(vec3(0.050, 0.034, 0.022), vec3(0.185, 0.130, 0.080), bark), root);
		base = mix(base, vec3(0.060, 0.082, 0.026), root * smoothstep(0.55, 0.72, fl.b) * 0.8);
		rough = 0.92;
		float gapd = (best - 1.0) * 0.12;                         // 뿌리 살에서 떨어진 거리쯤
		float under = smoothstep(0.075, 0.0, gapd) * (1.0 - root) * smoothstep(0.0, 0.1, front);
		glow = under * under * (0.34 + 0.55 * surge);
		heart = smoothstep(0.022, 0.0, gapd) * (1.0 - root) * surge * 0.30 * smoothstep(0.0, 0.1, front);
	} else if (mode == 32) {
		// 지붕 기와: 삼킨 마을의 지붕이 밀려와 덮인다. 둥근 기와가 골을 지어 겹치고, 겹친 턱마다 불빛이 샌다
		float col = lp.y / 0.36 + (fl.g - 0.5) * 0.10;
		float cid = floor(col);
		float fy = fract(col) - 0.5;
		float cap = step(abs(fy), 0.27);                          // 둥근 등(수키와)과 그 사이 골(암키와)
		float chs = fract(sin(cid * 91.7 + seed) * 43.7);
		float rowx = lp.x / 0.52 + cap * 0.5 + chs * 0.22 + fy * fy * mix(-1.4, 1.6, cap);
		float rid = floor(rowx);
		float fx = fract(rowx);
		float hs = fract(sin(dot(vec2(rid, cid * 2.0 + cap), vec2(12.99, 78.23)) + seed) * 43.7);
		float lost = step(0.94, hs);                              // 빠져나간 자리
		float lip = smoothstep(0.90, 0.985, fx);                  // 겹친 턱의 그늘
		float valley = smoothstep(0.045, 0.0, abs(abs(fy) - 0.27));
		slope = vec2(0.45 - lip * 1.6, fy * mix(-1.6, 6.5, cap)) * (1.0 - lost) + (fl.gb - 0.5) * 0.5;
		dark = 0.93;
		base = mix(vec3(0.125, 0.108, 0.100), vec3(0.255, 0.132, 0.080), fract(hs * 7.0)) * (0.55 + 0.7 * fl.g) * mix(0.62, 1.0, cap) * (0.70 + 0.45 * fx);
		base = mix(base, vec3(0.020, 0.018, 0.018), smoothstep(0.52, 0.74, fl.b) * 0.75);   // 그을음
		base = mix(base, vec3(0.004), max(max(lip, valley * 0.8), lost));
		rough = 0.82;
		float lamp = step(0.55, fract(hs * 57.0));
		glow = lip * (0.18 + 0.42 * lamp + 0.40 * surge) + lost * (0.20 + 0.25 * surge) * (0.4 + 0.6 * fl.g) + valley * 0.10;
		heart = (lip * lamp) * (0.05 + 0.20 * surge);
	} else if (mode == 33) {
		// 덧문: 청동 살이 나란히 누워 있다가 한꺼번에 비스듬히 열린다. 살마다 이름이 새겨져 있다
		float pitch = 0.40;
		float s = lp.x / pitch;
		float id = floor(s);
		float f = fract(s);
		float hs = fract(sin(id * 91.7 + seed) * 43.7);
		float open_k = smoothstep(0.0, 1.0, full) * 0.42 + 0.06;
		float slat = smoothstep(0.0, 0.03, f) * smoothstep(1.0 - open_k, 1.0 - open_k - 0.03, f);
		float post = smoothstep(0.075, 0.060, abs(abs(fract(lp.y / 2.2 + 0.5) - 0.5) * 2.2 - 0.0));
		float u = f / max(1.0 - open_k, 0.1);
		vec2 gq = vec2(lp.y / 0.15, u);
		float gh = fract(sin(dot(vec2(floor(gq.x), id), vec2(12.99, 78.23)) + seed) * 43.7);
		float carve = smoothstep(0.12, 0.05, abs(fract(gq.x) - 0.5)) * smoothstep(0.26, 0.32, u) * smoothstep(0.72, 0.66, u) * step(0.25, gh);
		carve = max(carve, smoothstep(0.05, 0.02, abs(u - (0.36 + 0.30 * gh))) * step(0.5, fract(gh * 31.0)) * step(0.1, fract(gq.x)));
		float metal = max(slat, post);
		carve *= slat * (1.0 - post);
		slope = vec2((u - 0.35) * 1.3 + open_k * 1.4, 0.0) * slat * (1.0 - post) + vec2(0.0, post * 0.4) + (fl.gb - 0.5) * 0.4;
		dark = 0.92;
		vec3 bronze = mix(vec3(0.175, 0.125, 0.070), vec3(0.060, 0.120, 0.100), smoothstep(0.46, 0.68, fl.b));
		base = mix(vec3(0.004), bronze * (0.6 + 0.6 * hs) * (1.0 - 0.7 * carve), metal);
		rough = mix(0.95, 0.42, metal);
		float leak = (1.0 - metal) * smoothstep(1.0 - open_k * 0.75, 1.0, f);
		glow = (1.0 - metal) * 0.10 + leak * (0.22 + 0.40 * surge) + carve * (0.05 + 0.25 * surge);
		heart = leak * surge * 0.12;
	} else if (mode == 34) {
		// 감긴 밧줄: 팔뚝 굵기 밧줄이 똬리를 틀며 땅을 죄어 들어온다
		float r = shape == 3 ? 0.0 : length(lp);
		float pitch = 0.36;
		float s = shape == 3 ? lp.y / pitch : r / pitch - ang / 6.2831853 + full * 1.6;
		s += (fl.g - 0.5) * 0.18;
		float f = fract(s) - 0.5;
		float len = shape == 3 ? lp.x : ang * r;
		float round_k = sqrt(max(1.0 - f * f * 4.6, 0.0));
		float rope = smoothstep(0.468, 0.43, abs(f));
		float twist = fract((len + f * pitch * 1.6) / 0.17 + (shape == 3 ? floor(s) * 0.37 : 0.0));
		float strand = smoothstep(0.0, 0.22, twist) * smoothstep(1.0, 0.78, twist);
		float fibre = textureLod(flow_tex, vec2(len * 0.6 + f, s * 2.0), 0.0).b;
		vec2 out_d = shape == 3 ? vec2(0.0, 1.0) : lp / max(r, 0.05);
		slope = out_d * f * 3.0 * rope + (shape == 3 ? vec2(1.0, 0.0) : vec2(-out_d.y, out_d.x)) * (twist - 0.5) * 0.8 * rope;
		dark = 0.92;
		base = mix(vec3(0.006, 0.005, 0.004), mix(vec3(0.115, 0.082, 0.048), vec3(0.330, 0.255, 0.155), fibre) * (0.35 + 0.65 * strand) * (0.45 + 0.55 * round_k), rope);
		rough = 0.88;
		glow = (1.0 - rope) * (0.40 + 0.55 * surge);
		heart = (1.0 - rope) * surge * 0.30;
	} else if (mode == 35) {
		// 광맥: 갱 바닥의 모난 바위가 뜯겨 들리고, 갈라진 면에 광석 줄이 번득인다
		vec4 a = texture(crystal_tex, uv * 0.62);
		float ed = a.r * 0.34;
		float gap = smoothstep(0.045 + 0.03 * a.a, 0.008, ed);
		float vein = smoothstep(0.045, 0.012, abs(textureLod(flow_tex, uv * 0.8 + a.a * 3.0, 0.0).g - 0.5)) * step(0.42, a.a);
		float fine = textureLod(flow_tex, uv * 3.1, 0.0).b;
		slope = (a.gb - 0.5) * 2.1 * grown + (vec2(fine, fl.b) - 0.5) * 0.7;
		dark = 0.88;
		base = vec3(0.105, 0.098, 0.094) * (0.45 + 0.75 * a.a + 0.4 * fine);
		base = mix(base, vec3(0.30, 0.27, 0.235), vein * 0.8);
		base = mix(base, vec3(0.005), gap);
		rough = mix(0.92, 0.25, vein);
		float glint = pow(max(0.0, sin(a.a * 57.0 + fine * 9.0 + TIME * 0.9)), 14.0) * vein;
		glow = gap * (0.48 + 0.6 * surge) + glint * 0.2;
		heart = gap * surge * 0.16 + glint * 0.25;
	} else if (mode == 37) {
		// 소리(외침·나팔·휘파람·가락, g1.3.840): 땅은 갈라지지 않는다. 마른 흙과 재가 울림에 밀려 잔물결로 번져 나간다
		float r = shape == 3 ? lp.x : length(lp);
		float bend = (fl.g - 0.5) * 0.26 + (textureLod(flow_tex, uv * 0.31, 1.0).b - 0.5) * 0.5;
		float wave = (r + bend * 0.8) / 0.62 - TIME * 1.5;
		float ridge = 0.5 + 0.5 * cos(6.2831853 * wave);
		ridge = pow(ridge, 2.2);
		float worn = mix(0.35, 1.0, smoothstep(0.34, 0.54, textureLod(flow_tex, uv * 0.55 + 3.1, 0.0).g));     // 군데군데 물결이 끊긴다
		vec2 out_d = shape == 3 ? vec2(1.0, 0.0) : lp / max(r, 0.05);
		float grit = textureLod(flow_tex, uv * 3.4, 0.0).b;
		slope = out_d * sin(6.2831853 * wave) * 1.9 * worn * grown + (vec2(grit, fl.b) - 0.5) * 0.9;
		dark = mix(0.62, 0.92, ridge * worn);
		base = mix(soil * 0.22, soil * (1.7 + 1.3 * grit), ridge * worn);
		rough = 0.96;
		glow = smoothstep(0.42, 0.0, ridge) * worn * (0.10 + 0.40 * surge);
		heart = 0.0;
	} else {
		// 발맞춘 발자국: 보이지 않는 한 줄 병사가 발을 구르며 지나간다. 구둣발 자국이 줄 맞춰 박힌다
		// 모두 똑같은 자국이 모눈처럼 박히면 신발 그림표였다(g1.3.937) → 줄은 맞추되 걸음마다 어긋나고, 덜 찍힌 자국과 빈 걸음이 섞인다
		vec2 cell = vec2(0.86, 0.46);
		vec2 q = (lp + (textureLod(flow_tex, uv * 0.2, 5.0).gb - 0.5) * 0.9) / cell;
		vec2 id = floor(q);
		float foot = mod(id.y, 2.0) * 2.0 - 1.0;
		float hs = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		float h2 = fract(hs * 57.3);
		vec2 f = (fract(q) - 0.5) * cell + vec2(hs - 0.5, h2 - 0.5) * vec2(0.26, 0.10);
		f.x += foot * 0.14;
		float yaw = (h2 - 0.5) * 0.5;
		f = vec2(f.x * cos(yaw) + f.y * sin(yaw), -f.x * sin(yaw) + f.y * cos(yaw)) * 0.80;
		float down = smoothstep(0.0, 0.05, full * 1.15 - along((id + 0.5) * cell) - 0.03 * foot);
		f.y -= f.x * foot * 0.10;
		float sole = length(max(abs(f - vec2(0.055, 0.0)) - vec2(0.075, 0.018), 0.0)) - 0.062;
		float heel = length(max(abs(f - vec2(-0.125, 0.0)) - vec2(0.022, 0.014), 0.0)) - 0.046;
		float sd = min(sole, heel);
		float press = step(0.22, fract(hs * 91.1)) * smoothstep(0.30, 0.55, fl.b + 0.25 * h2);
		float print_k = smoothstep(0.012, -0.012, sd + (fl.g - 0.5) * 0.03) * down * press;
		float tread = step(0.5, fract(f.x / 0.044)) * print_k;
		float lip = smoothstep(0.050, 0.010, sd) * (1.0 - smoothstep(0.008, -0.008, sd)) * down * press;
		slope = f * (lip * 7.0 - print_k * 3.0) + (fl.gb - 0.5) * 0.5;
		dark = 0.55 + 0.42 * print_k;
		base = mix(soil * (0.55 + 0.6 * fl.g) * (1.0 + 1.3 * lip), vec3(0.012, 0.010, 0.009) * (1.0 + 1.6 * tread), print_k);
		rough = 0.95;
		glow = print_k * (1.0 - tread) * (0.30 + 0.38 * surge) * (0.4 + 0.6 * hs);
		heart = 0.0;
	}

#include "res://src/view/shaders/telegraph_end.gdshaderinc"
