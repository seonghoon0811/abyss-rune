// 속이 찬 불·연기(룬과 엮은 기술 이펙트). 카메라를 보는 그림판이 아니라 상자 안을 눈길 따라 걸으며 쌓는다
// → 적과 돌에 파묻히고, 돌면 옆모습이 달라지고, 제 연기가 제 불을 가린다(성훈 님 12-23 「그냥 그림인 느낌이 너무 강해」).
// 고급 그리기(Forward+)에서만 쓴다. 웹·그래픽 「하」는 옛 그림 묶음(fx_blast·fire)을 그대로 쓴다.
// 개체 변환: 원점 = 땅에 닿는 가운데, x축 = 뻗는 쪽 반길이, y축 = 높이, z축 = 반너비(m). 상자 메시 = x·z ±1, y 0~1.
// INSTANCE_CUSTOM: x = 종류(0 솟는 폭발 · 1 앞으로 뿜는 폭발 · 2 갈라진 땅에서 솟음 · 3 타는 땅 · 4 칼이 그은 불),
//                  y = 나이(초), z = 진행 0~1(타는 땅은 사그라짐 0~1), w = 씨
// COLOR: r = 불 밝기(0보다 작으면 불이 아니라 번개: 푸른빛, 부피 속에 실핏줄처럼 뻗는 전기 · 2보다 크면 불이 아니라 흙먼지: 2를 뺀 만큼 속에 빛이 돈다), g = 연기 짙기, b = 종류마다 다른 값(칼: 호 각 rad, 타는 땅: 띠 1), a = 칼: 바깥 반지름 m
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform int steps = 26;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#endif

varying vec3 v_cam;      // 카메라(상자 안 자리)
varying vec3 v_pos;
varying flat vec3 v_half;   // 상자 크기 m
varying flat vec4 v_k;
varying flat vec4 v_c;
varying flat mat4 v_inv;

void vertex() {
	v_half = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_inv = inverse(MODEL_MATRIX);
	v_cam = (v_inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_pos = VERTEX;
	v_k = INSTANCE_CUSTOM;
	v_c = COLOR;
}

vec2 nz(vec3 m) {
	return textureLod(noise3, m, 0.0).rg;
}

// 흑체 띠: 식은 불은 검붉음, 뜨거운 속은 흰 노랑
vec3 heat(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.55, 0.045, 0.004), smoothstep(0.04, 0.24, t));
	c = mix(c, vec3(2.3, 0.5, 0.05), smoothstep(0.2, 0.48, t));
	c = mix(c, vec3(3.6, 1.35, 0.2), smoothstep(0.45, 0.78, t));
	return mix(c, vec3(6.5, 4.2, 1.8), smoothstep(0.8, 1.15, t));
}

// 빛을 머금은 흙먼지: 룬 없는 화살이 꽂힌 자리
vec3 dusk(float t) {
	return mix(vec3(0.0), vec3(2.6, 1.9, 1.05), smoothstep(0.45, 1.15, t));
}

vec3 volt(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.02, 0.07, 0.42), smoothstep(0.03, 0.3, t));
	c = mix(c, vec3(0.22, 0.72, 3.0), smoothstep(0.25, 0.6, t));
	return mix(c, vec3(5.5, 7.5, 11.0), smoothstep(0.6, 1.05, t));
}

// 잡음의 골을 날카롭게 세운 실: 1/20초마다 자리를 옮겨 튄다. 옅은 푸른 김이 실을 감싼다
vec2 spark(vec3 m, vec2 body, float age, float w) {
	float tick = floor(age * 20.0);
	vec3 hop = vec3(tick * 0.37, tick * 0.61, tick * 0.23) + w * 7.0;
	float a = 1.0 - abs(nz(m * 0.24 + hop).g * 2.0 - 1.0);
	float b = 1.0 - abs(nz(m * 0.52 - hop.yzx).g * 2.0 - 1.0);
	float line = pow(smoothstep(0.84, 1.0, a), 2.0) + 0.6 * pow(smoothstep(0.86, 1.0, b), 2.0);
	return vec2(body.x * (0.1 + 0.6 * line), clamp(body.x * (0.1 + 0.95 * line) * (0.35 + 0.8 * body.y), 0.0, 1.2));
}

// 상자 안 자리 p → (짙기, 뜨거움)
vec2 field(vec3 p) {
	int kind = int(v_k.x + 0.5);
	float age = v_k.y;
	float x = v_k.z;
	vec3 seed = vec3(v_k.w * 7.13, v_k.w * 3.71, v_k.w * 5.37);
	vec3 m = p * v_half;   // m
	if (kind == 3) {
		vec2 warp = nz(vec3(m.x * 0.16, m.y * 0.13 - age * 0.34, m.z * 0.16) + seed).rg - 0.5;
		vec2 q = p.xz + warp * vec2(0.9, 0.9) * p.y;
		float edge = v_c.b > 0.5 ? max(abs(q.x), abs(q.y)) : length(q);
		// 새긴 획(세 갈래 갈고리)을 따라 먼저 붙고, 거기서 옆으로 번진다
		float an = atan(p.z, p.x) + edge * 1.5;
		float stroke = v_c.b > 0.5 ? abs(p.z) : abs(sin(an * 1.5)) * edge;
		float spread = smoothstep(0.05, 0.75, age);
		float lit = smoothstep(0.0, 0.10, spread * 1.15 - stroke) * smoothstep(0.0, 0.2, age * 4.5 - edge);
		float mask = (1.0 - smoothstep(0.7, 1.0, edge)) * lit;
		mask *= 1.0 - smoothstep(0.0, 1.0, x * 1.7 - (1.0 - edge) * 0.7);
		vec2 tall = nz(vec3(m.x * 0.21, age * 0.16, m.z * 0.21) + seed.yzx).rg;
		float h = mask * (0.3 + 1.0 * smoothstep(0.35, 0.85, tall.g)) * (1.2 - 0.5 * edge);
		vec2 n = nz(vec3(m.x * 0.56 + warp.x * 0.35, m.y * 0.15 - age * 0.8, m.z * 0.56 + warp.y * 0.35) + seed);
		vec2 n2 = nz(vec3(m.x * 1.25, m.y * 0.38 - age * 1.5, m.z * 1.25) + seed.zxy);
		float f = n.g * 0.68 + n2.g * 0.32;
		float d = f - 0.37 - 0.4 * p.y / max(h, 0.02);
		d = smoothstep(0.0, 0.2, d) * smoothstep(0.06, 0.2, h);
		float t = d * (0.24 + 0.72 * smoothstep(0.38, 0.8, f)) * (1.05 - 0.68 * clamp(p.y / max(h, 0.05), 0.0, 1.0));
		float smoke = smoothstep(0.52, 0.8, n.r) * smoothstep(h * 0.7, h * 1.1 + 0.05, p.y) * (1.0 - smoothstep(0.6, 1.0, p.y)) * mask;
		return vec2(d * 0.8 + smoke * 0.28 * v_c.g, t);
	}
	if (kind == 4) {   // 칼이 그은 불: 고리 띠를 따라 머리가 달리고, 꼬리는 밖으로 찢겨 흩어진다
		float r = length(m.xz);
		float a = atan(m.z, m.x);                     // + = 오른쪽
		float arc = v_c.b;
		float s = a / arc + 0.5;                       // 0 = 휘두르기 시작
		float head = min(age / 0.13, 1.6) * 1.05;
		float back = (head - s) * 0.13;                // 칼이 지나간 뒤 흐른 때(초)
		if (back < 0.0 || s < 0.0) return vec2(0.0);
		float late = back + max(age - 0.13, 0.0) * 1.1;
		vec2 n = nz(vec3(r * 0.42 - late * 2.4, m.y * 0.5 - late * 0.8, a * 0.7) + seed);
		vec2 n2 = nz(vec3(r * 1.0 - late * 3.4, m.y * 1.1 - late * 1.5, a * 1.9) + seed.yzx);
		float mid = v_c.a * (0.78 + 0.25 * late);
		float wid = v_c.a * (0.13 + 0.8 * late);
		float band = 1.0 - abs(r - mid) / wid;
		float tilt = 0.46 + 0.1 * sin(a * 1.3);
		float lay = 1.0 - abs(p.y - tilt - late * 0.25) / (0.05 + late * 0.9);
		float f = n.g * 0.6 + n2.g * 0.4;
		float d = min(band, lay) * 0.75 + f - 0.52 - late * 1.9;
		d = smoothstep(0.0, 0.22, d) * smoothstep(0.0, 0.012, back) * smoothstep(0.0, 0.06, s);
		return vec2(d * 1.3, d * (1.2 - late * 3.4) * (0.4 + 0.75 * f));
	}
	// 터지는 것 셋: 가운데서 밀려난 겉을 잡음으로 세게 밀어, 둥근 공이 아니라 갈래로 뿜는다
	float grow = 1.0 - exp(-x * 7.5);
	vec3 c = m;
	float len;
	vec3 dir;
	float lim;
	if (kind == 2) {   // 갈라진 금(x축)을 따라 벽처럼 솟는다
		float along = clamp(m.x, -v_half.x * 0.72, v_half.x * 0.72);
		float j = nz(vec3(along * 0.23, 0.31, 0.7) + seed).g;
		c.x -= along;
		c.z -= 0.13 * (m.x * m.x - v_half.x * v_half.x * 0.3) * v_c.b;   // 벤 호를 따라 휜다
		c.z += (j - 0.5) * 0.9;
		c.y *= 0.62 / (0.45 + 1.1 * smoothstep(0.25, 0.8, j));
		c.z *= 1.25 - 0.45 * p.y;
		len = length(c);
		dir = c / max(len, 0.001);
		lim = v_half.z * 0.72 * (0.25 + 0.75 * smoothstep(1.0, 0.45, abs(p.x)));   // 양 끝으로 갈수록 잦아든다
	} else if (kind == 1) {   // 화살이 가던 쪽(+x)으로 뿜는다
		c.x += v_half.x * 0.55;
		c.y -= v_half.y * 0.36;
		len = length(c);
		dir = c / max(len, 0.001);
		lim = v_half.z * (0.62 + 1.35 * pow(max(dir.x, 0.0), 2.5));
	} else {
		c.y -= v_half.y * 0.18;
		c.y *= 0.8;
		len = length(c);
		dir = c / max(len, 0.001);
		lim = min(v_half.x, v_half.z) * 0.74;
	}
	float lobe = nz(dir * 0.27 + seed).g;
	float lobe2 = nz(dir * 0.62 + seed.zxy).g;
	lim *= grow * (0.42 + 0.72 * smoothstep(0.2, 0.85, lobe) + 0.32 * lobe2);
	c.y -= x * x * 0.5;
	vec3 nm = kind == 2 ? vec3(m.x, m.y * 0.7, m.z) : c;   // 벽은 금을 따라가며도 결이 달라야 한다
	vec2 n = nz(nm * 0.3 - dir * age * 0.35 + seed);
	vec2 n2 = nz(nm * 0.85 - dir * age * 0.55 + seed.yzx);
	float puff = n.r * 0.66 + n2.r * 0.34;
	float in_ = 1.0 - len / max(lim, 0.01);           // 겉 0 → 속 1
	float d = in_ + (puff - 0.55) * 1.05;
	float eat = smoothstep(0.35, 1.0, x);              // 뒤로 갈수록 잡음 골부터 뚫려 흩어짐
	d = smoothstep(0.0, 0.16, d - eat * (1.15 - puff * 0.7));
	float t = 0.98 - x * 2.0 + in_ * 0.35 - (puff - 0.45) * (1.3 + x * 2.0);   // 골 사이가 더 뜨겁다(터진 겉은 먼저 식는다)
	t = clamp(t, 0.0, 1.25);
	return vec2(d * (1.0 - smoothstep(0.75, 1.0, x)), t * d);
}

void fragment() {
	vec3 rd = v_pos - v_cam;
	vec3 inv = 1.0 / (abs(rd) + vec3(1e-6)) * sign(rd + vec3(1e-7));
	vec3 a = (vec3(-1.0, 0.0, -1.0) - v_cam) * inv;
	vec3 b = (vec3(1.0) - v_cam) * inv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t0 = max(max(lo.x, max(lo.y, lo.z)), 0.0);
	float t1 = min(hi.x, min(hi.y, hi.z));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 sp = (v_inv * INV_VIEW_MATRIX * vec4(vw.xyz / vw.w, 1.0)).xyz;
	t1 = min(t1, dot(sp - v_cam, rd) / dot(rd, rd));   // 적·돌·땅에서 멈춤
#endif
	if (t1 <= t0) discard;
	float n = float(steps);
	float len_m = (t1 - t0) * length(rd * v_half);
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 col = vec3(0.0);
	float tr = 1.0;
	for (int i = 0; i < steps; i++) {
		// 땅에 가까울수록 촘촘히(낮은 불이 점으로 부서지지 않게)
		float u = (float(i) + jit) / n;
		float dm = len_m * 2.0 * (1.0 - u) / n;
		vec3 p = v_cam + rd * mix(t0, t1, 1.0 - (1.0 - u) * (1.0 - u));
		vec2 f = field(p);
		if (f.x > 0.004) {
			bool flame = v_k.x > 2.5;
			float sig = f.x * (flame ? 1.7 : 5.5 * v_c.g);
			float al = 1.0 - exp(-sig * dm);
			if (v_c.r < 0.0) {
				f = spark(p * v_half, f, v_k.y, v_k.w);
				col += tr * volt(f.y) * -v_c.r * (1.0 - exp(-(0.3 + 4.0 * f.x) * dm));
				tr *= exp(-f.x * 0.5 * dm);
				continue;
			}
			bool earth = v_c.r >= 2.0;
			vec3 e = earth ? dusk(f.y) * (v_c.r - 2.0) : heat(f.y) * v_c.r;
			// 연기 그늘: 위쪽이 비었으면 밝고 막혔으면 어둡다 + 속불이 안에서 비침
			float up = flame ? 0.6 : 1.0 - field(p + vec3(0.0, 0.5 / v_half.y, 0.0)).x * 0.8;
			vec3 smoke = (earth ? vec3(0.05, 0.038, 0.026) : vec3(0.021, 0.017, 0.016)) * (0.25 + 1.5 * up);
			vec3 glow = flame ? e * (1.0 - exp(-f.x * 1.25 * dm)) : (e + smoke) * al;
			col += tr * glow;
			tr *= flame ? 1.0 - al * (0.35 + 0.5 * (1.0 - clamp(f.y * 3.0, 0.0, 1.0))) : 1.0 - al;
			if (tr < 0.02) break;
		}
	}
	ALBEDO = col;
	ALPHA = 1.0 - tr;
	PREMUL_ALPHA_FACTOR = 1.0;
}
