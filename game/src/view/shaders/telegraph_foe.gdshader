// 이름 있는 적이 지닌 것으로 변하는 땅(무늬 10~23). 읽는 법과 번호는 telegraph.gdshader 첫머리.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, specular_schlick_ggx;

#include "res://src/view/shaders/telegraph_top.gdshaderinc"

	if (mode == 10) {
		// 벌집: 육각 방의 밀랍 벽이 솟고, 가운데부터 방마다 꿀이 차오른다. 찬 방이 끝에 닿으면 터진다
		// 자로 그은 육각이 자리를 가득 채우던 때는 벌집 그림의 타일이었다(g1.3.937) → 벽이 휘고 두께가 다르며, 뜯겨 나간 데는 꿀 묻은 땅이 드러난다
		vec2 warp = textureLod(flow_tex, uv * 0.35, 4.0).gb - 0.5;
		vec2 q = (lp + warp * 0.9) / 0.56;
		vec2 hr = vec2(1.0, 1.7320508);
		vec2 a1 = mod(q, hr) - hr * 0.5;
		vec2 a2 = mod(q - hr * 0.5, hr) - hr * 0.5;
		vec2 gv = dot(a1, a1) < dot(a2, a2) ? a1 : a2;
		vec2 id = q - gv;
		float hs = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		vec2 ap = abs(gv);
		float hex = 0.5 - max(dot(ap, vec2(0.5, 0.8660254)), ap.x);      // 벽까지(0 = 벽)
		float thick = 0.045 + 0.10 * textureLod(flow_tex, uv * 0.9 + 0.4, 1.5).g;
		float torn = smoothstep(0.47, 0.55, textureLod(flow_tex, uv * 0.34 + seed * 0.21, 1.5).g + (hs - 0.5) * 0.16);   // 0 = 뜯겨 나간 데
		float wall = smoothstep(thick + 0.04, thick - 0.02, hex) * torn;
		float cell_g = length(id * 0.62) / max(reach, 0.01);
		float wet = smoothstep(0.0, 0.16, full * 1.18 - cell_g - hs * 0.12);
		slope = normalize(gv + 0.0001) * smoothstep(0.17, 0.05, hex) * smoothstep(0.0, 0.06, hex) * 1.7 * torn + (fl.gb - 0.5) * 0.3;
		dark = 0.88;
		vec3 honey = mix(vec3(0.030, 0.012, 0.004), vec3(0.26, 0.11, 0.016), wet * (0.45 + 0.55 * smoothstep(0.0, 0.42, hex)));
		honey = mix(mix(soil * (0.5 + 0.8 * fl.g), vec3(0.085, 0.034, 0.006), wet * smoothstep(0.35, 0.62, fl.b)), honey, torn);
		base = mix(honey, vec3(0.30, 0.215, 0.115) * (0.45 + 1.0 * fl.g) * (0.7 + 0.5 * hs), wall);
		rough = mix(mix(0.8, 0.10, wet), 0.62, wall);
		glow = smoothstep(0.09, 0.13, hex) * smoothstep(0.21, 0.13, hex) * wet * (0.42 + 0.5 * surge);   // 벽 밑으로 새는 빛
		glow *= torn;
		heart = torn * wet * (1.0 - wall) * surge * 0.35 * hs;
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
		// 고른 칸에 박은 획은 모눈에 찍은 도장이었다(g1.3.937) → 줄이 휘고 줄마다 글씨 크기와 시작이 다르며, 낱말 사이가 비고 먹이 번져 지워진다
		vec2 lq = lp + (textureLod(flow_tex, uv * 0.22, 3.0).gb - 0.5) * vec2(0.5, 1.3);
		float row = floor(lq.y / 0.60);
		float rh = fract(sin(row * 71.3 + seed) * 43.7);
		vec2 q = vec2(lq.x / mix(0.27, 0.42, rh) + rh * 9.0, lq.y / 0.60);
		vec2 id = floor(q);
		vec2 f = fract(q);
		float h1 = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
		float h2 = fract(h1 * 57.31);
		float h3 = fract(h1 * 91.17);
		float st = smoothstep(0.075, 0.035, abs(f.x - 0.5)) * step(0.16, f.y) * step(f.y, 0.84);
		float b1 = smoothstep(0.07, 0.03, abs(f.y - (0.25 + 0.3 * h2) - (f.x - 0.5) * (h3 - 0.5))) * step(0.16, f.x) * step(f.x, 0.84);
		float b2 = smoothstep(0.07, 0.03, abs(f.y - 0.74 + (f.x - 0.5) * (h2 - 0.3))) * step(h3 * 0.5, f.x) * step(f.x, 0.84);
		float word = max(st * step(0.2, h2), max(b1, b2 * step(0.45, h3))) * step(0.30, h1) * step(0.22, rh);
		word *= smoothstep(0.30, 0.48, fl.b + 0.12) * (0.45 + 0.55 * h3);
		float wrote = smoothstep(0.0, 0.06, full * 1.15 - along(lp));
		word *= wrote * smoothstep(0.10, 0.22, de);
		slope = (fl.gb - 0.5) * 0.35;
		dark = 0.70 + 0.24 * smoothstep(0.35, 0.65, ink);
		base = mix(vec3(0.030, 0.026, 0.030), vec3(0.006, 0.006, 0.010), ink);
		rough = mix(0.55, 0.16, smoothstep(0.4, 0.7, ink));
		glow = word * (0.72 + 0.5 * surge);
		heart = word * (0.10 + 0.55 * surge);
	} else if (mode == 13) {
		// 맷돌에 갈린 자리: 무거운 돌이 돌며 휘어 긁은 홈. 닳아 끊기고 깨져 나간 데는 땅이 드러나며, 갈린 가루가 홈 곁에 허옇게 쌓인다
		// 여덟 조각의 곧은 홈을 그대로 새기던 때는 줄무늬 문양으로 읽혔다(g1.3.940)
		vec2 warp = 0.5 * vec2(sin(lp.y * 1.15 + seed) + 0.5 * sin(lp.x * 2.1 + seed * 1.9), sin(lp.x * 1.05 + seed * 2.7) + 0.5 * sin(lp.y * 2.3 + seed * 0.6));
		vec2 q = lp + warp * 0.55;
		float r = length(q);
		float worn = textureLod(flow_tex, uv * 0.42 + seed * 0.17, 2.0).b;
		float turn = TIME * 0.35 * (1.0 - after);
		float a = shape == 3 ? q.x * 0.5 : atan(q.y, q.x) + turn + r * 0.55;      // 바깥으로 갈수록 뒤로 휜다
		float n = shape == 3 ? 3.0 : 17.0 / 6.2831853;
		float s = a * n + (shape == 3 ? q.y * 0.6 : 0.0);
		float hs = fract(sin(mod(floor(s), 17.0) * 47.3 + seed) * 43.7);
		float pitch = shape == 3 ? 0.66 : max(r, 0.1) / n;
		float y = (fract(s) - 0.5) * pitch;
		float w = (0.035 + 0.085 * hs) * smoothstep(0.7 + 0.8 * hs, 1.3 + 0.8 * hs, r + 0.6 * step(2.5, float(shape))) * smoothstep(0.34, 0.50, worn + hs * 0.16);
		float cut = smoothstep(w, w * 0.4, abs(y)) * step(0.008, w);
		float lip = smoothstep(w + 0.13, w, abs(y)) * (1.0 - cut) * step(0.008, w);
		float broke = smoothstep(0.56, 0.62, textureLod(flow_tex, uv * 0.30 + 0.31, 1.5).g);
		cut *= 1.0 - broke;
		lip *= 1.0 - broke;
		vec2 across = shape == 3 ? vec2(0.0, 1.0) : vec2(-q.y, q.x) / max(r, 0.05);
		slope = across * sign(y) * (lip * 1.1 - cut * 1.6) + (fl.gb - 0.5) * (0.5 + 0.6 * broke);
		dark = 0.84;
		base = mix(vec3(0.095, 0.087, 0.077) * (0.45 + 1.0 * fl.b), soil * (0.35 + 0.5 * fl.g), broke);
		base = mix(base, vec3(0.012), cut * 0.9);
		base += vec3(0.20, 0.185, 0.155) * (lip * 0.35 + 0.35 * smoothstep(0.55, 0.80, worn)) * smoothstep(0.35, 0.7, fl.g) * grown * (1.0 - cut);
		rough = 0.92;
		glow = cut * (0.30 + 0.6 * surge) * smoothstep(0.30, 0.65, fl.g + 0.25 * surge);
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
		base = mix(vec3(0.050, 0.047, 0.045), vec3(0.135, 0.130, 0.125), smoothstep(0.30, 0.72, soft * 0.8 + fine * 0.2)) * soil * 3.0 / max(soil.r + soil.g + soil.b, 0.001);   // 바탕 빛깔만 물들인다: 재는 잿빛, 포자는 누런 풀빛(g1.3.844)
		rough = 1.0;
		glow = coal * 0.85 + smoothstep(0.44, 0.34, soft) * (0.08 + 0.42 * surge) * smoothstep(0.30, 0.72, fine);
		heart = coal * 0.35 + smoothstep(0.38, 0.30, soft) * smoothstep(0.45, 0.8, fine) * surge * 0.25;
	} else if (mode == 15) {
		// 들리는 돌판: 제멋대로 깨진 넓적한 돌이 하나씩 기울어 들린다. 반듯한 줄눈을 빛으로 채우니 굴 바닥에 벽돌담을 그려 놓은 것 같았다(g1.3.804)
		vec2 q = uv * 1.05 + (textureLod(flow_tex, uv * 0.35, 2.0).gb - 0.5) * 0.05;
		vec4 a = texture(ground_tex, q);
		float big = a.r * 0.24;                     // 돌 가장자리까지(m)
		float bx = texture(ground_tex, q + vec2(e * TILE * 1.05, 0.0)).r * 0.24;
		float bz = texture(ground_tex, q + vec2(0.0, e * TILE * 1.05)).r * 0.24;
		float hs = a.b;                             // 돌마다 다른 값
		float up_k = smoothstep(0.0, 0.22, full * 1.2 - g - 0.12 * hs);
		float wd = 0.020 + 0.075 * up_k * (0.35 + 0.65 * hs);
		float gap = smoothstep(wd, wd * 0.45, big);
		float lip = smoothstep(wd + 0.075, wd, big) * (1.0 - gap);   // 닳아 둥근 모서리
		float grit = texture(ground_tex, uv * 2.3).a;
		slope = (vec2(hs, fract(hs * 57.0)) - 0.5) * 1.7 * up_k + vec2(bx - big, bz - big) / e * lip * 1.1 + (vec2(grit, fl.b) - 0.5) * 0.55;
		dark = 0.62 + 0.30 * up_k;
		base = mix(vec3(0.118, 0.110, 0.101) * (0.40 + 0.55 * hs + 0.75 * grit) * (1.0 + 0.6 * lip), vec3(0.006), gap);
		rough = 0.88;
		float deep = smoothstep(wd * 0.9, 0.0, texture(ground_tex, q - vd * 0.05 * TILE).r * 0.24) * gap;
		glow = deep * (0.16 + 0.85 * surge) * smoothstep(0.35, 0.70, fl.g + 0.35 * surge) * up_k;   // 깊은 틈 몇 군데만 비친다
		heart = deep * deep * surge * 0.30;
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
		// 널린 사슬: 굵은 사슬 여러 가닥이 땅에 늘어져 서로 가로지르며 끌린다. 누운 고리와 선 고리가 번갈아 온다
		// 동심원으로 감아 놓던 때는 과녁 그림이었다(g1.3.940)
		float link = 0.0;
		float bed = 0.0;
		vec2 tilt = vec2(0.0);
		for (int i = 0; i < 3; i++) {
			float t = seed * 1.7 + 0.35 + 0.92 * float(i);
			vec2 ax = vec2(cos(t), sin(t));
			vec2 up = vec2(-ax.y, ax.x);
			vec2 q = vec2(dot(lp, ax), dot(lp, up));
			float step_m = 1.05 + 0.40 * float(i);
			// 늘어진 정도: 줄마다 다르게 굽는다. 고리 길이가 기울기에 따라 늘어나지 않을 만큼만
			float lean = 0.42 * sin(q.x * 0.80 + seed + float(i) * 2.0) + 0.14 * sin(q.x * 1.9 + seed * 2.3 + float(i));
			float row = floor((q.y + lean) / step_m);
			float hs = fract(sin((row + float(i) * 17.0) * 41.3 + seed) * 43.7);
			float b = q.y + lean - (row + 0.32 + 0.36 * hs) * step_m;
			float s = q.x / 0.42 + hs * 9.0 + full * (hs - 0.5) * 3.0;
			float odd = step(1.0, mod(floor(s), 2.0));
			float x = (fract(s) - 0.5) * 0.42;
			float ring = abs(length(vec2(x / 0.195, b / 0.155)) - 0.80) * 0.155;
			float one = mix(smoothstep(0.050, 0.036, ring), smoothstep(0.058, 0.044, abs(b)) * smoothstep(0.215, 0.200, abs(x)), odd);
			float trail = smoothstep(0.30, 0.10, abs(b)) * (1.0 - one);
			tilt = mix(tilt, up * (one * b * 7.0 - trail * sign(b) * 0.7), max(one, trail * (1.0 - link)));
			bed = mix(max(bed, trail), 0.0, one);
			link = max(link, one);
		}
		link *= smoothstep(0.0, 0.10, front);
		float leak = bed * smoothstep(0.34, 0.62, fl.b + 0.12 * surge);
		float rust = smoothstep(0.42, 0.72, texture(flow_tex, uv * 1.9).g);
		slope = tilt + (fl.gb - 0.5) * 0.35;
		dark = 0.60 + 0.34 * link + 0.2 * bed;
		base = mix(soil * (0.35 + 0.4 * fl.b) * (1.0 - 0.5 * bed), mix(vec3(0.20, 0.195, 0.19), vec3(0.20, 0.095, 0.045), rust), link);
		rough = mix(0.95, 0.42 + 0.3 * rust, link);
		glow = leak * (0.26 + 0.55 * surge);
		heart = leak * bed * surge * 0.12;
	} else if (mode == 18) {
		// 고철판: 크기와 각이 다른 쇠판이 되는 대로 포개져 깔린다. 못머리째 우그러지고 모서리마다 녹이 번진다
		// 줄을 맞춰 깔던 때는 벽돌담 도안이었다(g1.3.969)
		vec2 id0 = floor(lp / 0.92 + seed);
		float hs = -1.0;
		vec2 ed = vec2(0.0);
		vec2 at = vec2(0.0);
		for (int k = 0; k < 9; k++) {
			vec2 id = id0 + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
			float h1 = fract(sin(dot(id, vec2(12.99, 78.23)) + seed) * 43.7);
			float h2 = fract(h1 * 57.31);
			float h3 = fract(h1 * 231.7);
			vec2 c = lp - (id + 0.5 - seed + (vec2(h2, h3) - 0.5) * 0.6) * 0.92;
			float yaw = (h3 - 0.5) * 1.5 + 0.9 * step(0.5, h2);
			c = mat2(vec2(cos(yaw), sin(yaw)), vec2(-sin(yaw), cos(yaw))) * c;
			vec2 e = vec2(0.50 + 0.30 * h2, 0.38 + 0.20 * h3) - abs(c);
			if (min(e.x, e.y) > 0.0 && h1 > hs) {
				hs = h1;
				ed = e;
				at = c;
			}
		}
		float lies = step(0.0, hs);
		float near = min(ed.x, ed.y);
		float gap = max(1.0 - lies, smoothstep(0.018, 0.004, near));
		vec2 rv = ed.x < ed.y ? vec2(ed.x - 0.09, mod(at.y, 0.25) - 0.125) : vec2(ed.y - 0.09, mod(at.x, 0.25) - 0.125);
		float nail = smoothstep(0.045, 0.034, length(rv)) * step(0.22, fract(sin(dot(floor(at / 0.25), vec2(31.7, 91.3)) + hs * 9.0) * 43.7)) * lies;
		vec2 dent = textureLod(flow_tex, uv * 0.7 + hs, 1.5).gb - 0.5;
		slope = dent * 1.6 + (vec2(hs, fract(hs * 57.0)) - 0.5) * 0.5 * grown + rv * nail * 22.0;
		float rust = smoothstep(0.36, 0.62, fl.b + 0.20 * (hs - 0.5) + 0.30 * smoothstep(0.16, 0.0, near));
		dark = 0.90;
		base = mix(vec3(0.125, 0.125, 0.130) * (0.6 + 0.7 * hs), vec3(0.155, 0.066, 0.026) * (0.6 + 0.8 * fl.g), rust * 0.85);
		base = mix(base * (1.0 - 0.6 * smoothstep(0.075, 0.050, length(rv)) * (1.0 - nail)), vec3(0.25, 0.23, 0.21), nail * 0.7);
		base = mix(base, vec3(0.006), gap);
		rough = mix(0.34, 0.9, rust);
		glow = (1.0 - lies) * (0.20 + 0.55 * surge) + gap * 0.16;
		heart = (1.0 - lies) * surge * 0.30;
	} else if (mode == 19) {
		// 부은 기름(g1.3.980): 걸쭉하게 고여 밀리는 검은 웅덩이. 얇게 퍼진 가와 결에서만 갈색으로 비치고, 등불은 길게 번진 자국으로 앉는다.
		// 전에는 잡음의 등고선마다 무지개를 돌려 오색 무늬 천으로 보였다.
		vec2 creep = (textureLod(flow_tex, uv * 0.16 + seed * 0.13, 4.0).gb - 0.5) * 0.7;
		vec2 at_o = uv + creep + vec2(TIME * 0.006, -TIME * 0.004);
		float big = textureLod(flow_tex, at_o * 0.26, 3.5).g;
		float fold = textureLod(flow_tex, vec2(at_o.x * 0.30, at_o.y * 0.70) + big * 0.10, 3.5).b;
		float thin = smoothstep(0.54, 0.70, fold) * 0.55 + smoothstep(0.30, 0.02, de + (big - 0.5) * 0.5);      // 얇은 자리
		slope = (textureLod(flow_tex, at_o * 0.42 + 0.3, 3.0).gb - 0.5) * 0.55 + vec2(fold - 0.5) * 0.35 + (fl.gb - 0.5) * 0.06;
		dark = (0.95 - 0.30 * clamp(thin, 0.0, 1.0)) * smoothstep(0.0, 0.10, de + 0.03);
		vec3 stain = mix(vec3(0.010, 0.008, 0.007), vec3(0.062, 0.036, 0.016), clamp(thin, 0.0, 1.0));
		base = stain + vec3(0.030, 0.032, 0.034) * smoothstep(0.58, 0.78, big * 0.55 + fold * 0.45);
		rough = mix(0.10, 0.30, clamp(thin, 0.0, 1.0));
		float fire = textureLod(flow_tex, uv * 0.8 + vec2(0.0, -TIME * 0.22), 1.5).g;
		float lick = smoothstep(0.48, 0.68, fire) * smoothstep(0.55, 0.0, de);      // 불은 가에서 옮겨 붙는다
		glow = lick * (0.04 + 0.60 * surge + 0.10 * hold);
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
			vec2 c = (fract(q) - 0.5 - (vec2(fract(h1 * 313.7), fract(h1 * 171.9)) - 0.5) * mix(0.86, 0.3, h3 * h3)) * cell;
			vec2 u = vec2(c.x * cos(t) + c.y * sin(t), -c.x * sin(t) + c.y * cos(t));
			float big = cell * mix(0.07, 0.34, h3 * h3 * h3);          // 큰 조각은 드물고 부스러기가 많다(g1.3.909: 고른 세모는 색종이로 보였다)
			u.x *= mix(0.55, 1.9, fract(h1 * 23.7));
			// 세 변이 저마다 다르게 기운 세모
			float sd = max(max(dot(u, vec2(0.0, -1.0)) - big * 0.55, dot(u, normalize(vec2(1.0, 0.30 + 0.5 * h2))) - big * 0.7), dot(u, normalize(vec2(-1.0, 0.45 + 0.6 * h3))) - big * 0.8);
			float lie = step(0.16 + 0.75 * smoothstep(0.62, 0.34, fract(sin(dot(floor((id + 0.5) * cell * 1.1), vec2(41.3, 17.9)) + seed) * 91.7) * 0.5 + 0.25 + 0.25 * h2), h3 * 0.5 + h2 * 0.5) * smoothstep(0.0, 0.05, full * 1.2 - along((id + 0.5) * cell - o));
			float v = smoothstep(0.004, -0.004, sd) * lie;
			pane = max(pane, v);
			tone = mix(tone, h3, v);
			lean_k = mix(lean_k, vec2(cos(t * 3.0), sin(t * 3.0)), v);
			rim_l = mix(rim_l, smoothstep(0.012, 0.002, abs(sd + 0.004)) * smoothstep(0.1, 0.8, dot(normalize(c + 0.0001), normalize(vec2(cos(h2 * 9.0), sin(h2 * 9.0))))), max(v, 0.0));
		}
		slope = lean_k * 0.75 * pane + (fl.gb - 0.5) * 0.3 * (1.0 - pane);
		rough = mix(0.9, 0.05, pane);
		float glint = pow(max(0.0, sin(tone * 47.0 + TIME * 1.3)), 10.0) * pane;
		dark = 0.55 + 0.33 * pane;
		base = mix(soil * 0.5, mix(vec3(0.030, 0.045, 0.040), vec3(0.105, 0.135, 0.125), tone * tone), pane) + vec3(0.30, 0.36, 0.33) * rim_l * 0.45;
		glow = rim_l * (0.03 + 0.40 * surge);
		heart = glint * (0.16 + 0.30 * surge) + rim_l * surge * 0.12;
	} else if (mode == 21) {
		// 뜯긴 깃: 젖은 검은 깃이 몇 장 구겨져 눌어붙고, 그 사이로 솜털과 그을음이 소용돌이로 쓸린다
		// 똑같은 깃을 고르게 흩던 때는 벽지 무늬였다(g1.3.953)
		float vane = 0.0;
		float quill = 0.0;
		float sheen = 0.0;
		for (int i = 0; i < 3; i++) {
			float big = i == 0 ? 1.55 : i == 1 ? 1.05 : 0.72;
			vec2 o = vec2(float(i) * 0.43, float(i) * 0.61 + seed * 0.1);
			vec2 q = (lp + o) / big;
			vec2 id = floor(q);
			float h1 = fract(sin(dot(id, vec2(127.1, 311.7)) + seed + float(i) * 7.0) * 437.5);
			float h2 = fract(h1 * 57.31);
			float h3 = fract(h1 * 231.7);
			vec2 mid = (id + 0.5) * big - o;
			float t = atan(mid.y, mid.x) + 1.9 + (h1 - 0.5) * 2.2;                    // 쓸린 쪽으로 대강 눕는다
			vec2 c = (fract(q) - 0.5 - (vec2(h2, h3) - 0.5) * 0.30) * big;
			vec2 u = vec2(c.x * cos(t) + c.y * sin(t), -c.x * sin(t) + c.y * cos(t));
			u.y += u.x * u.x * (h2 - 0.5) * 1.5 / big;
			float len = big * (0.30 + 0.13 * h3);
			float k = clamp(u.x / len, -1.0, 1.0);
			float slant = u.x * 1.0 - abs(u.y) * 1.7;
			float split = textureLod(flow_tex, vec2(slant * 1.6 + h1 * 3.0, h2 + sign(u.y) * 0.2), 0.0).g;      // 깃가지가 뭉쳐 갈라진 틈
			float half_v = len * (0.26 + 0.10 * h2) * pow(max(1.0 - abs(k), 0.0), 0.45) * (1.0 - 0.30 * k) * mix(0.45, 1.25, smoothstep(0.36, 0.60, split));
			float down = smoothstep(0.0, 0.08, full * 1.2 - along(mid)) * step(0.34, fract(h1 * 91.3));
			float v = smoothstep(0.012, -0.012, abs(u.y) - half_v) * down;
			vane = max(vane, v);
			sheen = mix(sheen, (0.35 + 0.65 * smoothstep(0.35, 0.65, split)) * (0.5 + 0.9 * h3), v);
			quill = mix(quill, smoothstep(0.012, 0.003, abs(u.y)) * smoothstep(1.0, 0.7, k) * down, v);
		}
		float r = max(length(lp), 0.05);
		float spin = shape == 3 ? lp.y * 0.6 : atan(lp.y, lp.x) / 6.2831853 * 4.0;
		float fluff = textureLod(flow_tex, vec2(spin + r * 0.55, r * 0.16 + seed), 1.0).b * 0.6 + textureLod(flow_tex, uv * 1.3 + spin * 0.1, 0.0).g * 0.4;
		float soot = smoothstep(0.40, 0.66, fluff);
		slope = (fl.gb - 0.5) * 0.35 + vane * (sheen - 0.5) * vec2(0.6, 0.45);
		dark = 0.46 + 0.36 * soot + 0.20 * vane * (1.0 - soot);
		base = mix(mix(soil * 0.45, vec3(0.014, 0.014, 0.019), soot), mix(vec3(0.010, 0.010, 0.015), vec3(0.062, 0.070, 0.096), sheen), vane * 0.92);
		base += vec3(0.085, 0.075, 0.065) * quill;
		rough = mix(0.95, 0.34, vane);
		float under = (1.0 - vane) * smoothstep(0.52, 0.34, fluff);
		glow = under * (0.08 + 0.13 * surge) * (0.3 + fl.b);
		heart = 0.0;
	} else if (mode == 22) {
		// 뻗는 그림자: 새까만 손가락이 나온 자리에서 바깥으로 자라 나온다. 빛나는 것은 손끝을 두른 가장자리뿐
		// 굵기와 길이가 고른 열한 줄이 곧게 뻗던 때는 해를 새긴 도장이었다(g1.3.937) → 굵은 가닥과 실 같은 가닥이 제멋대로 굽고, 가운데 웅덩이는 번진 먹처럼 고르지 않다
		float r = shape == 3 ? abs(lp.y) : length(lp);
		vec2 sway = textureLod(flow_tex, uv * 0.42 + seed * 0.13, 2.0).rg - 0.5;
		float u = along(lp);
		float fing = 0.0;
		float rim_l = 0.0;
		for (int k = 0; k < 2; k++) {
			float n = k == 0 ? 7.0 : 16.0;
			float lane = k == 0 ? 0.62 : 0.30;
			float bend = (k == 0 ? sway.r : sway.g) * (1.2 + r * 1.1) + (fl.g - 0.5) * 0.13;
			float s = shape == 3 ? (lp.y + bend * 0.8) / lane : ang / 6.2831853 * n + bend * (k == 0 ? 0.75 : 1.5) + seed * 3.1;
			float id = shape == 3 ? floor(s) : mod(floor(s), n);
			float hs = fract(sin((id + float(k) * 31.0) * 91.7 + seed) * 43.7);
			float hw = fract(sin((id + float(k) * 17.0) * 37.3 + seed * 2.0) * 91.3);
			float wide = shape == 3 ? lane : 6.2831853 * max(r, 0.05) / n;
			float off_c = abs(fract(s) - 0.5 + (hw - 0.5) * 0.4) * wide;
			float tip = full * mix(k == 0 ? 0.82 : 0.50, 1.12, hs);
			float fat = (k == 0 ? mix(0.16, 0.36, hw) : mix(0.04, 0.10, hw)) * pow(clamp(1.0 - u / max(tip, 0.05), 0.0, 1.0), 0.7);
			fat *= 0.72 + 0.56 * fl.b;
			fing = max(fing, smoothstep(0.03, -0.03, off_c - fat) * step(u, tip));
			rim_l = max(rim_l, smoothstep(0.055, 0.0, abs(off_c - fat - 0.012)) * step(u, tip) * (1.0 - 0.5 * float(k)));
		}
		if (shape != 3) {   // 배어 나온 웅덩이
			float pool = full * reach * (0.30 + 0.5 * sway.r + 0.35 * (fl.b - 0.5));
			fing = max(fing, smoothstep(0.08, -0.12, r - pool));
		}
		rim_l *= 1.0 - fing;
		slope = vec2(0.0);
		dark = 0.66 + 0.30 * fing;
		base = mix(vec3(0.030, 0.026, 0.036) * (0.5 + fl.b), vec3(0.0015), fing);
		rough = 1.0;
		glow = rim_l * (0.24 + 0.5 * surge) * (0.4 + 0.6 * fl.g);
		heart = rim_l * surge * 0.15;
	} else {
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
	}

#include "res://src/view/shaders/telegraph_end.gdshaderinc"
