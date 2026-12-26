// 기단의 바닥 여섯 칸(g1.3.661): 가운데를 축으로 60도씩 나뉜 홈과, 칸마다 한 왕국의 룬.
// g1.3.764: 빛나는 선이 아니라 돌에 깊이 판 골이다. 벽은 등불을 받아 한쪽이 밝고 한쪽이 그늘지며, 바닥에 남은 룬 숯이
// 속에서 탄다(깊은 데는 희게, 가장자리로 갈수록 그 왕국의 색으로 식는다). 구역 홈과 살깃은 먼지 앉은 골에 숯이 드문드문 남았다.
// 판정이 아니라 자리를 알려 주는 그림이다(판정 예고는 telegraph). 다음에 터질 칸의 룬이 먼저 밝아지고, 터진 칸은 식는다.
// 테두리의 살깃은 고리가 도는 쪽으로 흐른다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float reach = 15.0;
uniform float turn = 1.0;          // 도는 쪽(+ = 위에서 보아 시계 반대쪽)
uniform float flow = 0.0;          // 흐른 각(라디안)
uniform float wake = 0.0;          // 0 꺼짐 ~ 1 싸움
uniform vec3 six[6] : source_color;
uniform float lit[6];              // 0 식음 · 0.3 쉼 · 1 다음 칸

varying vec2 lp;

void vertex() {
	lp = VERTEX.xz * reach;
	VERTEX = vec3(lp.x, 0.0, lp.y);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - 0.10 / max(length(v.xyz), 0.5)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;
}

// 정으로 친 획 하나: 친 쪽(a)이 넓고 뽑은 쪽(b)이 뾰족하다. 돌려주는 값 = 골의 깊이(가운데 1, 벽 끝 0)
float stroke(vec2 p, vec2 a, vec2 b) {
	vec2 e = b - a;
	float l = length(e);
	vec2 t = e / l;
	float u = dot(p - a, t);
	float v = abs(dot(p - a, vec2(-t.y, t.x)));
	float w = mix(0.21, 0.06, clamp(u / l, 0.0, 1.0)) + 0.08 * (1.0 - smoothstep(0.0, 0.30, u));   // 머리에 삐침
	float ends = min(u + 0.10, (l + 0.12 - u) * 0.75);
	return clamp(min(1.0 - v / w, ends / 0.20), 0.0, 1.0);
}

// 여섯 룬: 세로 획 하나에 가지가 다르게 붙는다(칸 가운데가 원점, 바깥이 위). 돌려주는 값 = 깊이
float rune(vec2 p, int k) {
	float d = stroke(p, vec2(0.0, -1.1), vec2(0.0, 1.1));
	if (k == 0) {
		d = max(d, stroke(p, vec2(0.0, 1.1), vec2(0.62, 0.45)));
		d = max(d, stroke(p, vec2(0.0, 0.35), vec2(0.62, -0.30)));
	} else if (k == 1) {
		d = max(d, stroke(p, vec2(-0.6, 0.55), vec2(0.0, 0.0)));
		d = max(d, stroke(p, vec2(0.6, 0.55), vec2(0.0, 0.0)));
	} else if (k == 2) {
		d = max(d, stroke(p, vec2(0.0, 1.1), vec2(-0.55, 0.4)));
		d = max(d, stroke(p, vec2(-0.55, 0.4), vec2(0.0, -0.2)));
	} else if (k == 3) {
		d = max(d, stroke(p, vec2(-0.6, -0.5), vec2(0.6, 0.5)));
	} else if (k == 4) {
		d = max(d, stroke(p, vec2(0.0, 0.2), vec2(0.6, -0.5)));
		d = max(d, stroke(p, vec2(0.0, 0.2), vec2(-0.6, -0.5)));
	} else {
		d = max(d, stroke(p, vec2(-0.55, 1.0), vec2(0.55, 0.4)));
		d = max(d, stroke(p, vec2(-0.55, -0.4), vec2(0.55, -1.0)));
	}
	return d;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 정으로 판 골: 가운데에서 1, 벽 끝에서 0. 너비가 고르지 않고 가장자리가 이가 빠졌다.
float cut(float d, float w, vec2 p) {
	w *= 0.80 + 0.42 * noise(p * 1.7 + 7.0);
	d += (noise(p * 7.0) - 0.5) * w * 0.34;
	return clamp(1.0 - d / w, 0.0, 1.0);
}

float gap(vec2 p) {   // 가장 가까운 두 낟알까지 거리의 차이(0 = 금)
	vec2 i = floor(p);
	vec2 f = p - i;
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vec2(hash(i + g), hash(i + g + 19.0)) - f);
			b = d < a ? a : min(b, d);
			a = min(a, d);
		}
	}
	return b - a;
}

// 골 바닥을 덮은 숯덩이와 그 틈으로 비치는 속불(g1.3.967: 얼룩무늬 형광 칠로 보였다). open = 껍질이 벌어진 만큼.
float coal(vec2 p, float deep, float open) {
	float slow = noise(p * 1.1 + vec2(TIME * 0.10, -TIME * 0.07));
	float near = noise(p * 0.9 + 31.0);      // 덜 식은 자리와 다 식은 자리
	float seam = 1.0 - smoothstep(0.0, 0.05 + 0.20 * noise(p * 3.3 + 5.0) + 0.42 * open * near * near, gap(p * 5.5 + noise(p * 4.0) * 0.6));
	return smoothstep(0.30, 0.95, deep) * seam * (0.35 + 1.1 * slow) * mix(smoothstep(0.30, 0.62, near), 1.0, open);
}

void fragment() {
	float r = length(lp);
	float a = atan(lp.y, lp.x);
	float s = fract(a / TAU + 1.0) * 6.0;      // 0번 칸은 +x부터 시계쪽(게임의 각)
	int k = min(int(floor(s)), 5);
	float mid = (float(k) + 0.5) * TAU / 6.0;
	vec3 col = six[k];
	float on = lit[k];
	vec2 dir = vec2(cos(mid), sin(mid));
	vec2 q = vec2(dot(lp, vec2(-dir.y, dir.x)), dot(lp, dir) - 7.4) / 1.75;
	float chip = noise(lp * 5.0) * 0.6 + noise(lp * 13.0) * 0.4;
	float raw = rune(q + (vec2(noise(lp * 3.1), noise(lp * 3.1 + 9.0)) - 0.5) * 0.07, k);
	float mark = clamp(raw - (chip - 0.35) * 0.22 * (1.0 - raw), 0.0, 1.0) * step(0.02, raw);
	float to_line = abs(s - round(s)) / 6.0 * TAU * r;                // 칸 사이 홈까지(m)
	float span = smoothstep(2.0, 2.2, r) * (1.0 - smoothstep(reach - 0.8, reach - 0.7, r));
	float other = cut(to_line, 0.105, lp) * span;
	other = max(other, max(cut(abs(r - (reach - 0.55)), 0.13, lp), cut(abs(r - 2.0), 0.11, lp)));
	float ph = fract((a * turn + flow) / TAU * 48.0);                 // 살깃: 도는 쪽으로 흐른다
	float w = (r - (reach - 1.15)) / 0.32;
	other = max(other, cut(abs(ph - 0.35 - abs(w) * 0.22) * TAU / 48.0 * r, 0.10, lp) * step(abs(w), 1.0));
	float deep = max(mark, other);

	// 골의 벽이 기운 쪽: 화면에서 잰 깊이의 변화를 바닥 좌표로 옮긴다
	vec2 px = dFdx(lp);
	vec2 py = dFdy(lp);
	float det = px.x * py.y - px.y * py.x;
	float hx = dFdx(deep);
	float hy = dFdy(deep);
	vec2 slope = vec2(hx * py.y - hy * px.y, hy * px.x - hx * py.x) / (abs(det) > 1e-9 ? det : 1e-9);
	slope = clamp(slope * 0.42, vec2(-1.6), vec2(1.6)) * (1.0 - smoothstep(0.75, 1.0, deep));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x, 1.0, slope.y)), 0.0)).xyz);

	float grit = noise(lp * 21.0);
	vec3 dust = mix(vec3(0.082, 0.076, 0.070), vec3(0.008, 0.007, 0.007), smoothstep(0.08, 0.50, deep)) * (0.7 + 0.6 * grit);
	float open = smoothstep(0.3, 1.1, on);
	float heat = (coal(lp, mark, open) + 0.16 * open * smoothstep(0.35, 1.0, mark)) * mix(0.62, 1.15, open) * smoothstep(0.0, 0.25, on) * wake;
	vec3 hue = mix(col, vec3(dot(col, vec3(0.33))), 0.30);
	vec3 fire = mix(hue * hue * 0.55, hue, smoothstep(0.10, 0.50, heat));             // 식은 데: 그 색이 짙고 어둡게
	fire = mix(fire, mix(hue, vec3(1.0, 0.91, 0.76), 0.70), smoothstep(0.55, 1.05, heat));   // 깊고 뜨거운 데는 불의 흰빛
	float rest = coal(lp + 17.0, other, 0.5) * smoothstep(0.45, 0.85, other) * smoothstep(0.66, 0.84, noise(lp * 0.55 + 5.0)) * wake;   // 구역 홈: 자리 몇 군데에만 숯이 남았다
	ALBEDO = dust * mix(1.0, 0.7 + 0.5 * noise(lp * 5.5), step(other, mark));
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	EMISSION = step(other, mark) * fire * heat * 1.7 + step(mark, other) * vec3(1.0, 0.50, 0.17) * rest * 0.30;
	float edge = 1.0 - smoothstep(reach - 0.4, reach - 0.3, r);
	ALPHA = smoothstep(0.0, 0.30, deep) * edge * 0.96;
}
