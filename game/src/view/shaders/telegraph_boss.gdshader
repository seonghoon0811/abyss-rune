// 보스마다 제 것으로 변하는 땅(무늬 24~36). 읽는 법과 번호는 telegraph.gdshader 첫머리.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, specular_schlick_ggx;

#include "res://src/view/shaders/telegraph_top.gdshaderinc"

	if (mode == 24) {
		// 돌문: 쓰러져 깨진 무덤 문짝. 조각마다 비켜 앉아 네모 테가 어긋나고, 새김은 군데군데 닳아 없어졌다. 가운데 틈이 때리는 순간에 맞춰 벌어진다
		// 성한 네모 테가 겹겹이 고르던 때는 찍어 놓은 도안이었다(g1.3.969)
		vec4 a = texture(crystal_tex, uv * 0.24 + seed * 0.11);
		float crack = smoothstep(0.050 + 0.04 * full, 0.010, a.r * 0.34);
		float yaw = 0.30 * sin(seed * 5.0) + (a.a - 0.5) * 0.30;
		vec2 q = (mat2(vec2(cos(yaw), sin(yaw)), vec2(-sin(yaw), cos(yaw))) * lp + (a.gb - 0.5) * 0.55) / max(reach, 0.5);
		if (shape == 3) {
			q = (vec2(lp.x / reach * 2.0 - 1.0, lp.y / half_w) + (a.gb - 0.5) * 0.22) * vec2(1.0, 0.8);
		}
		vec2 leaf = vec2(q.x, abs(q.y) - 0.42);
		float box = max(abs(leaf.x) * 0.62, abs(leaf.y) * 1.25);
		float st = box * 7.0 + (fl.g - 0.5) * 0.35;
		float worn = smoothstep(0.62, 0.44, textureLod(flow_tex, uv * 0.35 + seed, 1.0).g);
		float groove = smoothstep(0.17, 0.05, abs(fract(st) - 0.5)) * step(0.6, st) * step(st, 4.2) * worn;
		float mouth = smoothstep(0.012 + 0.055 * full, 0.0, abs(q.y) - 0.004 - 0.03 * (fl.b - 0.5));
		float pit = smoothstep(0.62, 0.78, textureLod(flow_tex, uv * 2.3, 0.0).b);
		slope = vec2(sign(leaf.x), sign(q.y)) * groove * 0.7 + (a.gb - 0.5) * 1.5 * grown + (fl.gb - 0.5) * 0.9;
		dark = 0.90;
		base = vec3(0.112, 0.106, 0.096) * (0.45 + 0.7 * fl.g + 0.45 * a.a) * (1.0 - 0.72 * groove) * (1.0 - 0.5 * pit);
		base = mix(base, vec3(0.004), max(mouth, crack));
		rough = 0.9;
		glow = groove * (0.04 + 0.10 * surge) * (0.4 + 0.9 * fl.g) + mouth * (0.50 + 0.45 * surge) + crack * (0.16 + 0.45 * surge);
		heart = mouth * (0.08 + 0.30 * surge) + crack * surge * 0.2;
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
		// 묻힌 톱니: 크기가 저마다 다른 쇠 바퀴 여럿이 흙에 반쯤 묻혀 맞물려 돈다. 깨진 이와 녹, 틈으로 밑의 열이 샌다
		// 한가운데를 도는 동심 바퀴이던 때는 과녁이었다(g1.3.953)
		float pile = textureLod(flow_tex, uv * 0.36 + seed * 0.11, 2.0).g * 0.7 + textureLod(flow_tex, uv * 1.4, 0.0).b * 0.3;     // 덮은 흙
		float metal = 0.0;
		float top = -1.0;
		float edge = 0.0;
		float tint = 0.0;
		vec2 tilt = vec2(0.0);
		vec2 home = floor(lp / 1.35 + seed * 0.37);
		for (int k = 0; k < 9; k++) {
			vec2 id = home + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
			float h1 = fract(sin(dot(id, vec2(127.1, 311.7)) + seed) * 437.5);
			float h2 = fract(h1 * 57.31);
			float h3 = fract(h1 * 231.7);
			vec2 c = lp - (id + 0.5 - seed * 0.37 + (vec2(h2, h3) - 0.5) * 0.55) * 1.35;
			float big = 0.42 + 0.62 * h1;
			float d = length(c);
			if (h3 > 0.80 || d > big || h2 < top) {
				continue;
			}
			float teeth = floor(6.2831853 * big / 0.30);
			float a = atan(c.y, c.x) / 6.2831853 * teeth + (h2 > 0.5 ? 1.0 : -1.0) * (TIME * 0.35 * (1.0 - after) + full * 1.2) * (0.7 / big);
			float lost = step(0.84, fract(sin(floor(a) * 47.3 + h1 * 99.0) * 43.7));                 // 부러진 이
			float tooth = smoothstep(0.15, 0.22, abs(fract(a) - 0.5));
			float rim_r = big * mix(1.0, 0.82, max(tooth, lost));
			float spoke = smoothstep(0.10, 0.07, abs(fract(a / teeth * 5.0) - 0.5) * d * 1.25);
			float solid = max(max(step(big * 0.62, d), step(d, big * 0.27)), spoke) * step(0.07 * big + 0.02, d);
			float on = smoothstep(rim_r, rim_r - 0.025, d) * solid;
			if (on < 0.5) {
				continue;
			}
			top = h2;
			metal = 1.0;
			tint = h1;
			edge = smoothstep(rim_r - 0.08, rim_r, d) + smoothstep(big * 0.62 + 0.06, big * 0.62, d) * step(big * 0.6, d) * 0.8;
			tilt = c / max(d, 0.05) * edge * 1.3;
		}
		float buried = smoothstep(0.50, 0.58, pile);
		metal *= 1.0 - buried;
		slope = tilt * metal + (fl.gb - 0.5) * (0.5 + 0.5 * buried);
		dark = 0.90;
		vec3 rust = mix(vec3(0.085, 0.074, 0.062), vec3(0.120, 0.055, 0.024), smoothstep(0.42, 0.66, fl.b)) * (0.34 + 0.50 * fl.g + 0.25 * tint);
		base = mix(mix(vec3(0.006), soil * (0.35 + 0.6 * fl.g), buried), rust * (1.0 + 1.1 * min(edge, 1.0)), metal);
		rough = mix(0.95, 0.44, metal);
		float under = (1.0 - metal) * (1.0 - buried);
		glow = under * (0.10 + 0.18 * surge) * smoothstep(0.35, 0.70, fl.g + 0.15);
		heart = under * surge * 0.14;
	} else if (mode == 27) {
		// 엉긴 거미줄: 여러 쪽에서 제멋대로 걸친 줄이 서로 넘나들고, 겹친 데는 막으로 엉겨 붙는다. 알집이 더러 부푼다
		// 한가운데에서 뻗은 살과 처진 가로줄은 아무리 비틀어도 거미줄 그림을 찍어 놓은 것이었다(g1.3.940·968)
		vec2 mat_uv = lp * 0.16 + seed * 0.13;
		float clot = textureLod(flow_tex, mat_uv, 2.0).g;
		float film = 0.0;
		float thread = 0.0;
		for (int k = 0; k < 6; k++) {
			float yaw = seed * 1.7 + float(k) * 1.13;
			vec2 ax = vec2(cos(yaw), sin(yaw));
			vec2 q = vec2(dot(lp, ax), dot(lp, vec2(-ax.y, ax.x)));
			float lane = 0.62 + 0.17 * float(k % 3);
			float id = floor(q.y / lane);
			float h = fract(sin(id * 91.7 + float(k) * 17.3 + seed) * 43.7);
			float h2 = fract(h * 57.31);
			float bow = (h - 0.5) * 0.5 * sin(q.x * (0.5 + 0.6 * h2) + h * 6.28);                   // 걸친 줄이 처진다
			float away = abs(fract(q.y / lane) - 0.5 - (h2 - 0.5) * 0.4 + bow) * lane;
			float girth = mix(0.006, 0.026, h * h) * (0.55 + 0.9 * textureLod(flow_tex, q * vec2(0.09, 0.4) + h, 0.0).b);
			float kept = step(0.30, h2) * smoothstep(0.30, 0.42, textureLod(flow_tex, vec2(q.x * 0.07 + h, h2), 1.0).g);   // 더러 끊겨 있다
			thread = max(thread, smoothstep(girth + 0.010, girth * 0.5, away) * kept * (0.45 + 0.55 * h));
			film += smoothstep(0.30, 0.0, away) * kept * 0.34;                                       // 줄에 매달린 솜
		}
		film *= smoothstep(0.40, 0.62, clot) * (0.35 + 0.65 * textureLod(flow_tex, lp * 0.9, 0.0).b);
		vec2 plot = floor(lp / 1.1 + seed);
		vec2 ep = lp - (plot - seed + 0.5) * 1.1 - (vec2(fract(sin(dot(plot, vec2(12.99, 78.23))) * 43.7), fract(sin(dot(plot, vec2(39.35, 11.13))) * 27.1)) - 0.5) * 0.5;
		float egg_r = 0.17 * step(0.86, fract(sin(dot(plot, vec2(71.7, 23.1)) + seed) * 91.3)) * smoothstep(0.0, 0.12, front);
		float egg = smoothstep(egg_r, egg_r - 0.03, length(ep)) * step(0.01, egg_r);
		float silk = clamp(thread + film, 0.0, 1.0);
		slope = ep * egg * 9.0 + (fl.gb - 0.5) * (0.4 + 0.8 * film);
		dark = 0.80 + 0.12 * max(silk, egg);
		base = mix(vec3(0.020, 0.016, 0.018), vec3(0.23, 0.215, 0.185) * (0.4 + 0.9 * fl.g), silk * 0.8);
		base = mix(base, vec3(0.20, 0.17, 0.13) * (0.55 + 0.7 * fl.b), egg);
		rough = mix(0.95, 0.5, egg);
		glow = egg * (0.05 + 0.4 * surge) * smoothstep(egg_r, 0.0, length(ep)) + thread * 0.35 * surge + (0.03 + 0.10 * surge) * (1.0 - film) * fl.g;
		heart = egg * surge * 0.25;
	} else if (mode == 28) {
		// 어긋난 눈금 돌: 깨진 바닥돌에 새긴 놋쇠 눈금이 비켜난 축을 따라 돌아가 맞춰진다. 닳아 지워진 데가 더 많다
		// 자리 한가운데를 도는 고른 고리이던 때는 과녁이었다(g1.3.953)
		vec2 axis = shape == 3 ? vec2(-2.4, 1.6) : vec2(cos(seed * 5.0), sin(seed * 5.0)) * reach * 0.62;
		vec2 q = lp - axis;
		float r = length(q);
		float rr = r + 0.16 * sin(r * 2.1 + seed * 3.0);                                         // 고리 너비가 고르지 않다
		float bw = 0.74;
		float row = floor(rr / bw);
		float br = fract(rr / bw) * bw;
		float hs = fract(sin(row * 91.7 + seed) * 43.7);
		float turned = (1.0 - full) * (hs - 0.5) * 1.6;                                          // 다 돌아 멈추는 순간이 타격
		float per = max(floor(6.2831853 * (row + 0.6) * bw / 0.24), 8.0);
		float a = (atan(q.y, q.x) / 6.2831853 + turned * 0.35) * per;
		float major = step(mod(floor(a), 5.0), 0.5);
		float worn = textureLod(flow_tex, uv * 0.45 + seed * 0.21, 1.0).b * 0.65 + fl.g * 0.35;
		float left = smoothstep(0.50, 0.40, worn);                                               // 남은 새김
		float tall = mix(0.10, 0.27, major);
		float tick = smoothstep(0.16, 0.08, abs(fract(a) - 0.5)) * smoothstep(0.09, 0.105, br) * smoothstep(0.105 + tall, 0.09 + tall, br) * left;
		float line = smoothstep(0.013, 0.005, abs(br - 0.55)) * left;
		float seam = smoothstep(0.034, 0.012, min(br, bw - br)) * smoothstep(0.62, 0.46, worn);
		// 돌이 깨진 금: 결마다 다른 쪽으로 어긋난다
		vec2 cp = lp + 0.16 * (textureLod(flow_tex, uv * 0.5, 1.5).gb - 0.5) + 0.05 * (fl.gb - 0.5);
		vec2 ci = floor(cp / 1.15);
		float d1 = 9.0;
		float d2 = 9.0;
		float slab = 0.0;
		for (int k = 0; k < 9; k++) {
			vec2 g = ci + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
			float h = fract(sin(dot(g, vec2(127.1, 311.7)) + seed) * 437.5);
			float far = length((g + 0.1 + 0.8 * vec2(h, fract(h * 57.31))) * 1.15 - cp);
			if (far < d1) {
				d2 = d1;
				d1 = far;
				slab = fract(h * 91.3);
			} else {
				d2 = min(d2, far);
			}
		}
		float crack = smoothstep(0.050, 0.012, d2 - d1);
		vec2 out_d = q / max(r, 0.05);
		slope = out_d * (hs - 0.5) * 0.4 + vec2(slab - 0.4, 0.3 - slab) * 0.5 + (fl.gb - 0.5) * 0.5;
		dark = 0.88;
		base = vec3(0.074, 0.071, 0.067) * (0.40 + 0.45 * hs + 0.55 * fl.g + 0.45 * slab);
		base = mix(base, soil * 0.5, smoothstep(0.56, 0.72, worn) * 0.8);
		base = mix(base, vec3(0.205, 0.140, 0.062) * (0.6 + 0.7 * fl.b), max(tick, line * 0.7) * 0.85);
		base = mix(base, vec3(0.004), max(seam, crack));
		rough = mix(0.72, 0.36, tick);
		glow = max(seam * 0.55, crack) * (0.16 + 0.70 * surge) * (0.35 + fl.g) + tick * 0.20 * surge;
		heart = crack * surge * 0.22;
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
		// 한 밑동에서 사방으로 뻗던 때는 해 그림이거나 문어였다(g1.3.937·969) → 땅 밑을 지나던 뿌리들이 여러 쪽에서 가로지르며 들린다
		float best = 99.0;
		float side_s = 0.0;
		vec2 across = vec2(0.0, 1.0);
		for (int i = 0; i < 5; i++) {
			float yaw = seed * 1.7 + float(i) * 1.27;
			vec2 ax = vec2(cos(yaw), sin(yaw));
			vec2 q = vec2(dot(lp, ax), dot(lp, vec2(-ax.y, ax.x)));
			float pitch = 1.15 + 0.35 * float(i % 3);
			float bend = 0.34 * sin(q.x * 0.9 + seed + float(i) * 2.1) + 0.13 * sin(q.x * 2.7 + float(i) * 4.3) + (textureLod(flow_tex, q * 0.11 + float(i) * 0.3, 2.0).g - 0.5) * 0.7;
			float a = (q.y + bend) / pitch;
			float rh = fract(sin((floor(a) + float(i) * 23.0) * 91.7 + seed) * 43.7);
			float s = (fract(a) - 0.5 + (rh - 0.5) * 0.35) * pitch;
			float thick = mix(0.045, 0.19, rh * rh) * (0.55 + 0.9 * textureLod(flow_tex, vec2(q.x * 0.16 + rh, rh), 1.0).b);
			thick *= smoothstep(0.34, 0.50, textureLod(flow_tex, vec2(q.x * 0.06 + rh * 3.0, rh * 0.7), 1.0).g + 0.12 * grown);   // 땅속으로 들어갔다 나온다
			float k = abs(s) / max(thick, 0.004) + (1.0 - rh) * 0.25;
			if (k < best) {
				best = k;
				side_s = s / max(thick, 0.01);
				across = vec2(-ax.y, ax.x);
			}
		}
		float root = smoothstep(1.0, 0.86, best) * smoothstep(0.0, 0.10, front);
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
		// 뒤틀린 덧문: 청동 살이 휘고 부러진 채 누워 있다가 비스듬히 들린다. 이가 빠진 틈은 캄캄하고, 안쪽 열은 드문드문 샌다
		// 곧은 살에 글자를 고르게 박던 때는 줄무늬 위의 덧셈표로 보였다(g1.3.953)
		float pitch = 0.46;
		float bend = 0.13 * sin(lp.y * 1.3 + seed * 3.0) + 0.05 * sin(lp.y * 3.1 + seed);
		float s = lp.x / pitch + bend;
		float id = floor(s);
		float f = fract(s);
		float hs = fract(sin(id * 91.7 + seed) * 43.7);
		float hb = fract(hs * 57.31);
		float open_k = (smoothstep(0.0, 1.0, full) * 0.30 + 0.05) * (0.5 + 1.0 * hs);
		float chew = (textureLod(flow_tex, vec2(lp.y * 0.55 + hb, hs), 0.0).g - 0.5) * 0.22;             // 우그러진 모서리
		float wide = 1.0 - open_k + min(chew, 0.0);
		float slat = smoothstep(0.02 + max(chew, 0.0), 0.05 + max(chew, 0.0), f) * smoothstep(wide, wide - 0.04, f);
		float snap = abs(lp.y - (hb - 0.5) * reach * 1.5 + (f - 0.5) * 0.35 * (hs - 0.5));                // 부러져 벌어진 데
		float gap_at = smoothstep(0.10 + 0.16 * hs, 0.05 + 0.10 * hs, snap + (fl.g - 0.5) * 0.18) * step(0.35, hb);
		slat *= 1.0 - gap_at;
		float u = f / max(wide, 0.1);
		float rivet = smoothstep(0.050, 0.036, length(vec2((u - 0.5) * pitch, (fract(lp.y / 1.10 + hb) - 0.5) * 1.10)));
		float eaten = smoothstep(0.50, 0.70, textureLod(flow_tex, vec2(lp.x * 0.9, lp.y * 0.28) + seed, 1.0).b);    // 살을 따라 흘러내린 녹
		float metal = slat;
		slope = vec2((u - 0.35) * 1.4 + open_k * 1.2 + (hs - 0.5) * 0.5, rivet * 0.6) * slat + (fl.gb - 0.5) * 0.6;
		dark = 0.90;
		vec3 bronze = mix(vec3(0.120, 0.086, 0.048), vec3(0.046, 0.066, 0.056), eaten) * (0.45 + 0.75 * hs + 0.5 * (fl.g - 0.5));
		bronze = mix(bronze, vec3(0.17, 0.135, 0.085), smoothstep(0.86, 0.98, u) * 0.6 + rivet * 0.5);
		base = mix(vec3(0.004), bronze, metal);
		rough = mix(0.95, 0.46 + 0.25 * eaten, metal);
		float leak = (1.0 - metal) * smoothstep(0.42, 0.68, textureLod(flow_tex, uv * 0.5 + 0.4, 1.5).g);
		glow = leak * (0.14 + 0.52 * surge);
		heart = leak * surge * 0.14;
	} else if (mode == 34) {
		// 부려 놓은 밧줄: 팔뚝 굵기 밧줄이 고리 고리 포개져 땅에 흩어졌다가 죄어 든다
		// 한가운데를 도는 고른 똬리이던 때는 둥근 깔개였다(g1.3.969)
		vec2 id0 = floor(lp / 1.05 + seed);
		float rope = 0.0;
		float top = -1.0;
		float f = 0.0;
		float along = 0.0;
		vec2 out_d = vec2(1.0, 0.0);
		for (int k = 0; k < 9; k++) {
			vec2 id = id0 + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
			float h1 = fract(sin(dot(id, vec2(127.1, 311.7)) + seed) * 437.5);
			float h2 = fract(h1 * 57.31);
			float h3 = fract(h1 * 231.7);
			vec2 c = lp - (id + 0.5 - seed + (vec2(h2, h3) - 0.5) * 0.7) * 1.05;
			c = vec2(c.x, c.y * mix(1.0, 1.35, h3));                                          // 찌그러진 고리
			float d = length(c);
			float loop_r = (0.46 + 0.52 * h2) * (1.0 - 0.14 * full) + 0.05 * sin(atan(c.y, c.x) * 3.0 + h1 * 6.28);
			float g = (d - loop_r) / 0.155;
			if (abs(g) < 0.5 && h1 > top) {
				top = h1;
				f = g;
				along = atan(c.y, c.x) * loop_r + h1 * 3.0;
				out_d = c / max(d, 0.05);
				rope = 1.0;
			}
		}
		float edge_d = 1.0 - smoothstep(0.36, 0.5, abs(f));
		float round_k = sqrt(max(1.0 - f * f * 3.9, 0.0));
		float twist = fract((along + f * 0.16) / 0.13);
		float strand = smoothstep(0.0, 0.22, twist) * smoothstep(1.0, 0.78, twist);
		float fibre = textureLod(flow_tex, vec2(along * 0.6 + f, f * 0.6 + top * 5.0), 0.0).b;
		slope = (out_d * f * 3.0 + vec2(-out_d.y, out_d.x) * (twist - 0.5) * 0.8) * rope;
		dark = 0.90;
		base = mix(soil * 0.22, mix(vec3(0.095, 0.070, 0.044), vec3(0.270, 0.210, 0.132), fibre) * (0.35 + 0.65 * strand) * (0.35 + 0.65 * round_k) * (0.55 + 0.45 * edge_d) * (0.6 + 0.6 * top), rope);
		rough = 0.88;
		glow = (1.0 - rope) * (0.14 + 0.40 * surge) * (0.4 + 0.9 * fl.g);
		heart = (1.0 - rope) * surge * 0.20;
	} else if (mode == 35) {
		// 광맥: 갱 바닥의 모난 바위가 뜯겨 들리고, 갈라진 면에 광석 줄이 번득인다
		// 곧은 모서리에 고른 굵기의 틈을 두르던 때는 기린 무늬였다(g1.3.974) → 모서리가 뜯겨 휘고, 틈은 벌어진 데와 붙은 데가 있으며 큰 판 안에 잔금이 간다
		vec2 torn = (textureLod(flow_tex, uv * 0.55, 3.0).gb - 0.5) * 0.12 + (textureLod(flow_tex, uv * 1.9, 1.5).gb - 0.5) * 0.022;
		vec4 a = texture(crystal_tex, uv * 0.55 + torn);
		vec4 a2 = texture(crystal_tex, uv * 1.35 + torn * 1.8 + 0.37);
		float ed = a.r * 0.36;
		float gape = smoothstep(0.38, 0.62, textureLod(flow_tex, uv * 0.42 + 1.7, 2.0).g + 0.25 * (a.a - 0.5));
		float gap = smoothstep(0.012 + 0.085 * gape, 0.004, ed);
		gap = max(gap, smoothstep(0.030, 0.006, a2.r * 0.15) * step(0.55, a.a) * smoothstep(0.35, 0.6, fl.g) * 0.75);
		float vein = smoothstep(0.045, 0.012, abs(textureLod(flow_tex, uv * 0.8 + a.a * 3.0, 0.0).g - 0.5)) * smoothstep(0.42, 0.60, fl.b) * step(0.42, a.a);
		float fine = textureLod(flow_tex, uv * 3.1, 0.0).b;
		slope = (a.gb - 0.5) * 2.1 * grown + (vec2(fine, fl.b) - 0.5) * 0.7;
		dark = 0.88;
		base = vec3(0.105, 0.098, 0.094) * (0.45 + 0.75 * a.a + 0.4 * fine);
		base = mix(base, vec3(0.30, 0.27, 0.235), vein * 0.8);
		base = mix(base, vec3(0.005), gap);
		rough = mix(0.92, 0.25, vein);
		float glint = pow(max(0.0, sin(a.a * 57.0 + fine * 9.0 + TIME * 0.9)), 14.0) * vein;
		glow = gap * gape * (0.40 + 0.6 * surge) + glint * 0.2;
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
	} else if (mode == 38) {
		// 새로 언 바닥: 군데군데 언 씨에서 서리 바늘이 부챗살로 자라 서로를 덮는다. 각진 판을 맞춰 깔던 때는 색유리 모자이크였다(g1.3.971)
		float rime = 0.0;
		float body = 0.0;
		vec2 lean = vec2(0.0);
		vec2 q = w / 1.05 + (textureLod(flow_tex, w * 0.09 + seed, 4.0).gb - 0.5) * 1.6;
		for (int jy = -1; jy <= 1; jy++) {
			for (int jx = -1; jx <= 1; jx++) {
				vec2 id = floor(q) + vec2(float(jx), float(jy));
				float ha = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
				float hb = fract(ha * 57.3 + 0.17);
				vec2 v = q - id - vec2(0.15) - 0.7 * vec2(ha, hb);
				float far = length(v);
				float size = 0.35 + 0.75 * fract(hb * 31.7);
				float an = atan(v.y, v.x);
				float fan = smoothstep(-0.55, 0.35, cos(an - ha * 6.283));                       // 한쪽으로만 핀다
				float needle = textureLod(flow_tex, vec2(an * 0.55 + hb * 5.0, far * 0.05 + ha), 2.0).b;
				float barb = textureLod(flow_tex, vec2(an * 1.7 + ha * 3.0, far * 0.55 - abs(fract(an * 2.2) - 0.5) * 0.10), 1.6).g;
				float reach_k = size * fan * (0.45 + 1.0 * needle);
				float on = smoothstep(reach_k, reach_k * 0.35, far) * (0.30 + 0.95 * smoothstep(0.40, 0.66, needle * 0.62 + barb * 0.38));
				if (on > rime) {
					rime = on;
					lean = vec2(-v.y, v.x) / max(far, 0.05) * (needle - 0.5) * 1.6;
				}
				body = max(body, smoothstep(size * 1.25, 0.0, far) * fan);
			}
		}
		rime = smoothstep(0.30, 1.20, rime) * grown;
		float deep = textureLod(flow_tex, w * 0.16 + seed, 3.0).g;
		slope = lean * grown + (fl.gb - 0.5) * 0.25;
		dark = 0.50 + 0.22 * body + 0.26 * rime;
		base = mix(soil * vec3(0.16, 0.20, 0.24) * (0.6 + deep), mix(soil, vec3(0.16, 0.18, 0.19), 0.65) * (0.8 + 0.7 * fl.b), clamp(rime * 0.92 + body * 0.10, 0.0, 1.0));
		rough = mix(0.16, 0.82, rime);
		glow = lead * 0.25 + rime * surge * 0.10;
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
