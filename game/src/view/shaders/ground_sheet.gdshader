shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// 땅을 덮은 얇은 켜(12-23). 꼭짓점 색 r = 두께(0 가장자리 ~ 1 가운데).
// kind 0 소금 껍질: 말라붙어 거북 등처럼 갈라지고 가장자리가 들린 잿빛 소금
//      1 쌓인 재: 바람에 밀린 결이 난 고운 재
//      2 묵은 밭고랑: 무너져 가는 두둑과 젖은 골
//      3 줄지어 밟고 간 흙길: 수레바퀴 골 둘과 넉 줄로 찍힌 장화 자국
//      4 언 바닥: 물이 스며 나와 언 판. 가장자리는 서리로 하얗고 안쪽은 비쳐 푸르며, 속에 흰 금과 공기 방울이 갇혔다

uniform int kind = 0;
uniform float deg = 0.0;
uniform vec2 line = vec2(0.0);
uniform float energy = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// 갈라진 틈까지의 거리와 조각 번호(높이가 조각마다 조금씩 다르다)
vec2 plates(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) * 0.86 - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	float edge = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) * 0.86 - f;
			if (dot(mr - r, mr - r) > 0.0001) {
				edge = min(edge, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return vec2(edge, hash2(n + mg + 7.0).x);
}

// 되풀이되지 않는 고른 잡음
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1.0, 0.0)).x, f.x), mix(hash2(i + vec2(0.0, 1.0)).x, hash2(i + 1.0).x, f.x), f.y);
}

vec2 turn(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

// 쌓인 재의 두께. vn은 칸 모양이 있어 축을 맞춰 그대로 쓰면 흐린 얼룩이 그물코처럼 늘어선다 → 겹마다 돌리고 자리를 일그러뜨린다
float drift(vec2 p) {
	vec2 q = p + (vec2(vn(turn(p, 0.9) * 0.17), vn(turn(p, 2.2) * 0.17 + 7.0)) - 0.5) * 2.0;
	return vn(turn(q, 0.47) * 0.23) * 0.34 + vn(turn(q, 1.93) * 0.47 + 4.0) * 0.3 + vn(turn(q, 2.71) * 1.07 + 9.0) * 0.2 + vn(turn(q, 0.8) * 2.3 + 2.0) * 0.16;
}

float tex(vec2 p) {
	return texture(noise_tex, p).r;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = tex(p * 0.06) * 0.6 + tex(p * 0.27) * 0.4;
	float fine = vn(p * 2.7) * 0.5 + vn(p * 8.3) * 0.5;
	float thick = COLOR.r + (big - 0.5) * 0.7;
	float a = smoothstep(0.08, 0.34, thick);
	vec2 g = vec2(0.0);
	vec3 col;
	if (kind == 0) {
		vec2 q = p * 0.62 + (vec2(tex(p * 0.19), tex(p * 0.19 + 0.5)) - 0.5) * 1.1;
		vec2 c = plates(q);
		float gap = 1.0 - smoothstep(0.02, 0.07, c.x);
		float lip = smoothstep(0.03, 0.09, c.x) * (1.0 - smoothstep(0.1, 0.24, c.x));    // 들린 가장자리에 소금꽃이 핀다
		col = mix(vec3(0.17, 0.165, 0.155), vec3(0.33, 0.325, 0.31), c.y * 0.5 + fine * 0.5);
		col = mix(col, vec3(0.5, 0.49, 0.47), lip * smoothstep(0.4, 0.62, fine));
		col = mix(col, vec3(0.035, 0.03, 0.026), gap);
		g = (hash2(floor(q) + c.y) - 0.5) * 0.16 + vec2(dFdx(c.x), dFdy(c.x)) * (1.0 - smoothstep(0.0, 0.2, c.x)) * 4.0;
		a *= mix(0.9, 1.0, lip);
		ROUGHNESS = 0.82;
	} else if (kind == 1) {
		// 고운 재: 무늬 그림은 0.8m마다 되풀이돼 누비이불처럼 보였다 — 되풀이 없는 잡음으로 완만한 더미와 드문드문 삐죽한 숯 조각만
		float swell = drift(p);
		float grain = vn(p * 9.0) * 0.5 + vn(p * 23.0) * 0.5;
		float bit = smoothstep(0.8, 0.88, vn(p * 6.5 + 9.0)) * smoothstep(0.45, 0.7, vn(p * 0.5 + 2.0));
		vec2 px = dFdx(p);
		vec2 py = dFdy(p);
		float sx = dFdx(swell);
		float sy = dFdy(swell);
		float det = px.x * py.y - py.x * px.y;
		vec2 slope = abs(det) > 1e-9 ? vec2(sx * py.y - sy * px.y, sy * px.x - sx * py.x) / det : vec2(0.0);
		g = clamp(slope, vec2(-1.0), vec2(1.0)) * 0.35 + (vec2(grain, vn(p * 23.0 + 5.0)) - 0.5) * 0.22;
		col = mix(vec3(0.115, 0.112, 0.11), vec3(0.205, 0.2, 0.196), swell) * (0.86 + grain * 0.28);
		col = mix(col, vec3(0.03, 0.028, 0.027), bit * 0.85);
		ROUGHNESS = 1.0;
		a = smoothstep(0.1, 0.55, COLOR.r + (swell - 0.5) * 0.8) * 0.94;
	} else if (kind == 3) {
		vec2 u = vec2(cos(deg), sin(deg));
		vec2 side = vec2(-u.y, u.x);
		float along = dot(p - line, u);
		float v = dot(p - line, side) + (tex(p * 0.05) - 0.5) * 0.7;
		float rut = 1.0 - smoothstep(0.09, 0.19, abs(abs(v) - 0.78) + (fine - 0.5) * 0.12);
		// 장화 자국: 줄마다 왼발 오른발이 번갈아 73cm 걸음으로
		vec2 q = vec2(v / 0.52, along / 0.73);
		float odd = mod(floor(q.x), 2.0);
		q.y += odd * 0.5;
		vec2 id = floor(q);
		vec2 f = (fract(q) - 0.5) * vec2(0.52, 0.73) + (hash2(id) - 0.5) * vec2(0.2, 0.26);
		float sole = length(f * vec2(1.0 / 0.062, 1.0 / 0.13));
		float heel = length((f + vec2(0.0, 0.17)) * vec2(1.0 / 0.05, 1.0 / 0.06));
		float step_ = (1.0 - smoothstep(0.75, 1.1, min(sole, heel))) * step(0.45, hash2(id + 3.0).x) * smoothstep(0.35, 0.6, tex(p * 0.11 + 0.2));
		float low = max(rut * (0.55 + 0.45 * fine), step_ * 0.55);
		g = vec2(dFdx(low), dFdy(low)) * 2.2 + (vec2(fine, vn(p * 5.1 + 0.4)) - 0.5) * 0.6;
		col = mix(vec3(0.105, 0.085, 0.066), vec3(0.15, 0.125, 0.1), fine) * mix(1.0, 0.36, low);
		ROUGHNESS = mix(0.95, 0.5, rut);
		a = smoothstep(0.02, 0.5, COLOR.r + (fine - 0.5) * 0.5) * 0.97;
	} else if (kind == 4) {
		vec2 q = p * 0.34 + (vec2(tex(p * 0.13), tex(p * 0.13 + 0.5)) - 0.5) * 0.9;
		float crack = 1.0 - smoothstep(0.0, 0.022, plates(q).x);
		float hair = (1.0 - smoothstep(0.0, 0.03, plates(q * 2.9 + 3.0).x)) * smoothstep(0.5, 0.68, tex(p * 0.08 + 0.3));
		float cloud = smoothstep(0.42, 0.72, vn(p * 0.55) * 0.6 + vn(p * 1.7 + 6.0) * 0.4);
		float bubble = smoothstep(0.82, 0.9, vn(p * 7.0 + 2.0)) * smoothstep(0.5, 0.75, vn(p * 0.8 + 11.0));
		float rime = 1.0 - smoothstep(0.2, 0.62, COLOR.r + (big - 0.5) * 0.5 + (fine - 0.5) * 0.25);
		col = mix(vec3(0.05, 0.085, 0.1), vec3(0.17, 0.225, 0.245), cloud);
		col = mix(col, vec3(0.36, 0.41, 0.43), max(crack * 0.75, max(hair * 0.4, bubble * 0.6)));
		col = mix(col, vec3(0.4, 0.44, 0.455) * (0.7 + 0.5 * fine), rime * 0.85);
		g = (vec2(vn(p * 1.3), vn(p.yx * 1.3 + 7.0)) - 0.5) * 0.16 + (vec2(fine, vn(p * 5.1 + 0.4)) - 0.5) * 0.5 * rime;
		ROUGHNESS = mix(mix(0.14, 0.34, cloud), 0.9, max(rime, crack * 0.6));
		a = smoothstep(0.03, 0.24, thick) * mix(0.93, 0.8, rime);
	} else {
		vec2 u = vec2(cos(deg), sin(deg));
		float v = dot(p, vec2(-u.y, u.x)) + (tex(p * 0.09) - 0.5) * 0.9;
		float ph = v * 6.2832 / 1.05;                                  // 두둑 사이 105cm
		float worn = smoothstep(0.3, 0.6, tex(p * 0.13 + 0.2));          // 무너진 데
		float s = sin(ph);
		g = vec2(-u.y, u.x) * cos(ph) * mix(0.55, 0.2, worn) + (vec2(fine, vn(p * 5.1 + 0.4)) - 0.5) * 0.7;
		col = mix(vec3(0.034, 0.027, 0.021), vec3(0.115, 0.092, 0.07), smoothstep(-0.7, 0.8, s) * (0.65 + 0.6 * fine));
		a *= mix(0.95, 0.6, worn * (1.0 - smoothstep(0.35, 0.5, fine)));
		ROUGHNESS = mix(0.62, 0.95, smoothstep(-0.8, 0.2, s));
	}
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz);
	ALBEDO = col * energy;
	SPECULAR = kind == 4 ? 0.6 : 0.3;
	ALPHA = a;
}
