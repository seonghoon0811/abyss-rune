// 속이 찬 불·연기(룬과 엮은 기술 이펙트). 카메라를 보는 그림판이 아니라 상자 안을 눈길 따라 걸으며 쌓는다
// → 적과 돌에 파묻히고, 돌면 옆모습이 달라지고, 제 연기가 제 불을 가린다(성훈 님 12-23 「그냥 그림인 느낌이 너무 강해」).
// 고급 그리기(Forward+)에서만 쓴다. 웹·그래픽 「하」는 옛 그림 묶음(fx_blast·fire)을 그대로 쓴다.
// 개체 변환: 원점 = 땅에 닿는 가운데, x축 = 뻗는 쪽 반길이, y축 = 높이, z축 = 반너비(m). 상자 메시 = x·z ±1, y 0~1.
// INSTANCE_CUSTOM: x = 종류(0 솟는 폭발 · 1 앞으로 뿜는 폭발 · 2 갈라진 땅에서 솟음 · 3 타는 땅 · 4 칼이 그은 불 ·
//                  5 불회오리 · 6 뿜는 불줄기(원점에서 +x로) · 7 떠 있는 불덩이 · 8 먹구름 · 9 달리는 불의 벽(+x로) · 10 몸을 도는 불 셋(b = 도는 빠르기, a = 반지름)),
//                  y = 나이(초), z = 진행 0~1(타는 땅·5~8은 사그라짐 0~1), w = 씨
// COLOR: r = 불 밝기(0보다 작으면 불이 아니라 번개: 푸른빛, 부피 속에 실핏줄처럼 뻗는 전기 · 2보다 크면 불이 아니라 흙먼지: 2를 뺀 만큼 속에 빛이 돈다), g = 연기 짙기(3을 더하면 심연의 보랏빛 불, 6을 더하면 눈보라), b = 종류마다 다른 값(칼: 호 각 rad, 타는 땅: 띠 1), a = 칼: 바깥 반지름 m
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/hero_gap.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform int steps = 28;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#endif

varying vec3 v_cam;      // 카메라(상자 안 자리)
varying vec3 v_pos;
varying flat vec3 v_half;   // 상자 크기 m
varying flat vec4 v_k;
varying flat vec4 v_c;
varying flat mat4 v_inv;
varying flat float v_deep;   // 1 = 심연의 보랏빛 불 · 2 = 눈보라

void vertex() {
	v_half = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_inv = inverse(MODEL_MATRIX);
	v_cam = (v_inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_pos = VERTEX;
	v_k = INSTANCE_CUSTOM;
	v_c = COLOR;
	v_deep = step(2.9, v_c.g) + step(5.9, v_c.g);
	v_c.g -= 3.0 * v_deep;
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

// 황혼: 겉은 어둑한 보라, 속은 잿불. 형광 보라 한 빛깔로 칠하지 않는다
vec3 gloam(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.022, 0.008, 0.052), smoothstep(0.04, 0.24, t));
	c = mix(c, vec3(0.10, 0.02, 0.07), smoothstep(0.2, 0.46, t));
	c = mix(c, vec3(1.3, 0.27, 0.03), smoothstep(0.42, 0.78, t));
	return mix(c, vec3(2.7, 0.95, 0.14), smoothstep(0.82, 1.15, t));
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
		// 넓은 불밭: 고르게 덮으면 사람도 땅도 안 보이는 융단이 된다 → 군데군데만 타고 가장자리가 더 탄다
		float gap = nz(vec3(m.x * 0.085, 0.3 + age * 0.03, m.z * 0.085) + seed.zxy).g + 0.16 * edge;
		mask *= mix(1.0, smoothstep(0.5, 0.64, gap), smoothstep(3.6, 5.6, min(v_half.x, v_half.z)));
		vec2 tall = nz(vec3(m.x * 0.21, age * 0.16, m.z * 0.21) + seed.yzx).rg;
		float sink = mix(1.0, 0.52, smoothstep(0.7, 2.4, age));   // 확 치솟았다가 태울 것이 줄며 무릎 높이로 낮아진다(사람을 오래 가리지 않게)
		float h = mask * (0.24 + 1.1 * smoothstep(0.35, 0.85, tall.g)) * (1.2 - 0.5 * edge) * sink;
		vec2 n = nz(vec3(m.x * 0.56 + warp.x * 0.35, m.y * 0.15 - age * 0.8, m.z * 0.56 + warp.y * 0.35) + seed);
		vec2 n2 = nz(vec3(m.x * 1.25, m.y * 0.38 - age * 1.5, m.z * 1.25) + seed.zxy);
		float n3 = nz(vec3(m.x * 2.7, m.y * 0.9 - age * 2.6, m.z * 2.7) + seed.yxz).r;
		float f = n.g * 0.6 + n2.g * 0.3 + n3 * 0.16 - 0.03;   // 셋째 결: 혀 끝이 가늘게 찢어진다
		float d = f - 0.37 - 0.4 * p.y / max(h, 0.02);
		d = smoothstep(0.0, 0.085, d) * smoothstep(0.06, 0.2, h);
		float vein = pow(abs(1.0 - abs(n2.r * 2.0 - 1.0)), 3.0);   // 불 속의 밝은 결: 한 덩이로 노랗게 뭉치지 않고 가닥이 보인다
		float t = d * (0.17 + 0.3 * smoothstep(0.42, 0.8, f) + 0.42 * vein) * (1.12 - 0.74 * clamp(p.y / max(h, 0.05), 0.0, 1.0));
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
	if (kind == 5) {   // 불회오리: 비틀리며 오르는 두 겹의 불띠. 밑은 좁고 위로 벌어지며 축이 휘청인다
		float h = p.y;
		vec2 ax = vec2(sin(age * 2.3 + h * 2.6 + v_k.w * 6.0), cos(age * 1.9 + h * 2.1)) * 0.16 * h * v_half.x;
		vec2 q = m.xz - ax;
		float rad = length(q);
		float a = atan(q.y, q.x);
		float wide = v_half.x * (0.24 + 0.46 * h * h + 0.2 * h) * smoothstep(0.0, 0.25, age) * (1.0 + x * 0.5);
		float turn = a + age * 11.0 - h * 6.5;                       // 밑이 앞서 감긴다
		vec2 n = nz(vec3(cos(turn) * 0.24, h * 0.75 - age * 0.55, sin(turn) * 0.24) + seed + vec3(rad * 0.18, 0.0, 0.0));
		vec2 n2 = nz(vec3(cos(turn) * 0.55, h * 1.9 - age * 1.2, sin(turn) * 0.55) + seed.yzx + vec3(rad * 0.4, 0.0, 0.0));
		float f = n.g * 0.62 + n2.g * 0.38;
		float strand = 0.5 + 0.5 * sin(turn * 2.0 + n.r * 3.0);
		float shell = 1.0 - abs(rad - wide * 0.68) / (wide * 0.42 + 0.05);
		float d = shell * 0.62 + strand * 0.3 + f - 0.93 - x * 1.1;
		d = smoothstep(0.0, 0.24, d) * (1.0 - smoothstep(0.75, 1.0, h + (f - 0.5) * 0.4)) * smoothstep(0.0, 0.03, h);
		float smoke = smoothstep(0.5, 0.75, n.r) * smoothstep(0.55, 0.9, h) * (1.0 - smoothstep(0.9, 1.0, h)) * smoothstep(-0.2, 0.3, shell) * (1.0 - x);
		return vec2(d * 0.9 + smoke * 0.3 * v_c.g, d * (1.0 - 0.6 * h) * (0.2 + 1.1 * smoothstep(0.35, 0.8, f)));
	}
	if (kind == 6) {   // 불줄기: 등불 끝(상자 뒤 끝)에서 뿜겨 나가며 벌어지고, 끝에서 말려 올라 찢어진다
		float u = p.x * 0.5 + 0.5;                                   // 0 = 끝에서 나옴 → 1 = 닿는 끝
		float dist = u * v_half.x * 2.0;
		float front = min(age * 14.0, v_half.x * 2.0);
		bool lane = v_c.b > 0.5;   // 바람길: 벌어지지 않고 땅을 훑으며 곧게 흐르는 먼지
		vec2 c2 = vec2(m.y - v_half.y * (lane ? 0.22 : 0.42 + 0.22 * u * u), m.z);
		vec2 w = nz(vec3(dist * 0.13 - age * 1.7, 0.2, 0.4) + seed) - 0.5;
		c2 += w * u * v_half.z * 0.9;
		float wide = v_half.z * (lane ? 0.78 * smoothstep(0.0, 0.07, u) : 0.07 + 0.62 * u);
		if (lane) c2.x *= 1.7;
		vec2 n = nz(vec3(dist * 0.2 - age * 2.3, m.y * 0.42 - age * 0.25, m.z * 0.42) + seed);
		vec2 n2 = nz(vec3(dist * 0.52 - age * 5.0, m.y * 1.0 - age * 0.5, m.z * 1.0) + seed.zxy);
		float f = n.g * 0.58 + n2.g * 0.42;
		float d = 1.0 - length(c2) / wide + (f - (lane ? 0.8 : 0.62)) * (lane ? 3.0 : 0.7 + 1.5 * u) - smoothstep(0.62, 1.0, u) * 0.75;
		d = smoothstep(0.0, 0.2, d) * smoothstep(0.0, 1.2, front - dist) * smoothstep(0.0, 0.25, u * 3.0 - x * 4.0 + 0.24);
		if (lane) d *= smoothstep(0.0, 0.24, u);   // 상자 뒷면에서 반듯하게 잘려 보이지 않게
		float t = d * (1.0 - (lane ? 0.1 : 0.62) * u) * (0.1 + 1.25 * smoothstep(0.38, 0.78, f)) + (lane ? 0.0 : 0.35 * exp(-u * 9.0) * d);
		float smoke = smoothstep(0.55, 0.95, u) * smoothstep(0.45, 0.75, n.r) * smoothstep(-0.7, 0.2, 1.0 - length(c2) / wide) * (1.0 - smoothstep(0.93, 1.0, u)) * smoothstep(0.0, 1.0, front - dist);
		return vec2(d * (0.8 - 0.4 * u) + smoke * 0.3 * v_c.g, t);
	}
	if (kind == 7) {   // 떨어지는 해: 검게 굳는 껍질 사이로 속불이 비치는 덩어리 + 위로 끌리는 불꼬리
		vec3 c = m - vec3(0.0, v_half.x * 0.78, 0.0);
		float rad = v_half.x * 0.56;
		float len = length(c);
		vec3 dir = c / max(len, 0.001);
		float sn = sin(age * 1.4);
		float cs = cos(age * 1.4);
		vec3 roll = vec3(c.x, c.y * cs - c.z * sn, c.y * sn + c.z * cs) / rad * mix(1.0, rad / max(len, 0.01), 0.6);   // 겉에 붙은 결(속으로 갈수록 덜 뻗게)
		vec2 crust = nz(roll * 0.42 + seed);
		float ball = smoothstep(0.0, 0.12, 1.0 - len / (rad * (0.9 + 0.2 * crust.g)));
		float crack = 1.0 - smoothstep(0.0, 0.085, abs(crust.g - 0.52));
		float up = max(c.y, 0.0) / max(v_half.y - v_half.x * 0.78, 0.1);
		vec2 n = nz(vec3(m.x * 0.34, m.y * 0.2 + age * 1.5, m.z * 0.34) + seed);
		vec2 n2 = nz(vec3(m.x * 0.85, m.y * 0.5 + age * 3.0, m.z * 0.85) + seed.yzx);
		float f = n.g * 0.6 + n2.g * 0.4;
		float tail = 1.12 - length(c.xz) / (rad * (1.35 - 0.8 * up)) + (f - 0.55) * 1.6 - up * 0.7;
		tail = smoothstep(0.0, 0.3, tail) * smoothstep(-rad * 0.1, rad * 0.9, c.y) * step(0.0, 1.0 - up);
		float t = max(ball * (0.06 + 0.8 * crack + 0.2 * nz(roll * 1.1 + seed).g), (1.0 - ball) * tail * (0.92 - 0.5 * up) * (0.5 + 0.7 * f));
		return vec2(max(ball * 22.0, tail * 0.45) * (1.0 - x), t * (1.0 - x));
	}
	if (kind == 8) {   // 먹구름: 납작하게 깔려 천천히 구르고, 아래로 비꼬리가 처진다. 속에서 번개가 비친다(뜨거움 = 번쩍)
		vec2 n = nz(vec3(m.x * 0.11 + age * 0.05, m.y * 0.2, m.z * 0.11 - age * 0.03) + seed);
		vec2 n2 = nz(vec3(m.x * 0.32 - age * 0.06, m.y * 0.5 - age * 0.04, m.z * 0.32) + seed.zxy);
		float f = n.r * 0.62 + n2.r * 0.38;
		float edge = length(p.xz);
		float lid = 1.0 - abs(p.y - 0.62) / (0.36 * (1.1 - edge * 0.7));
		float d = min(lid, (1.0 - edge) * 1.8) * 0.8 + (f - 0.6) * 1.5;
		d = smoothstep(0.0, 0.35, d) * smoothstep(0.0, 0.5, age) * (1.0 - x);
		float tick = floor(age * 16.0);
		float on = step(0.72, fract(sin(tick * 12.98 + v_k.w * 40.0) * 437.5));
		vec2 fl = vec2(sin(tick * 3.1 + v_k.w * 9.0), cos(tick * 5.3)) * 0.5;
		float t = on * exp(-dot(p.xz - fl, p.xz - fl) * 13.0) * (0.12 + 0.5 * f);
		return vec2(d, t * d);
	}
	if (kind == 9) {   // 불의 벽: 가운데가 앞선 활꼴로 달리고, 혀는 뒤로 눕는다
		float z = p.z;
		float front = v_half.x * (0.62 - 0.75 * z * z);
		float lag = front - m.x;                                     // 앞머리에서 뒤로 m
		vec2 tall = nz(vec3(m.z * 0.17, age * 0.35, 0.3) + seed.yzx);
		float h = (0.5 + 0.62 * smoothstep(0.3, 0.8, tall.g)) * (1.0 - 0.75 * z * z) * smoothstep(0.0, 0.2, age);
		float lean = lag - p.y * p.y * v_half.x * 0.85;               // 위로 갈수록 뒤로 눕는다
		vec2 n = nz(vec3(lag * 0.4 - age * 1.1, m.y * 0.2 - age * 1.0, m.z * 0.42) + seed);
		vec2 n2 = nz(vec3(lag * 0.9 - age * 2.0, m.y * 0.5 - age * 2.1, m.z * 1.05) + seed.zxy);
		float f = n.g * 0.6 + n2.g * 0.4;
		float body = smoothstep(-0.25, 0.1, lean) * (1.0 - smoothstep(0.35, 1.5 + 1.2 * (1.0 - p.y), lean));
		float d = body * 0.85 + f - 0.72 - 0.42 * p.y / max(h, 0.05) - x * 0.9;
		d = smoothstep(0.0, 0.26, d) * (1.0 - smoothstep(0.86, 1.0, abs(z)));
		float smoke = smoothstep(0.5, 0.78, n.r) * smoothstep(0.35, 0.8, p.y) * (1.0 - smoothstep(0.85, 1.0, p.y)) * smoothstep(0.2, 1.4, lean) * (1.0 - smoothstep(0.8, 1.0, abs(z))) * (1.0 - x);
		return vec2(d * 0.85 + smoke * 0.3 * v_c.g, d * (1.12 - 0.6 * p.y / max(h, 0.05)) * (0.2 + 1.05 * smoothstep(0.35, 0.8, f)));
	}
	if (kind == 11) {   // 퍼지는 불의 벽: 앞머리가 들쭉날쭉한 파도로 달려 나가고, 혀가 뒤로 눕고, 지나간 자리엔 낮은 불이 남는다
		float rr = length(m.xz);
		vec2 o = m.xz / max(rr, 0.01);
		vec2 wob = nz(vec3(o.x * 0.55, age * 0.3, o.y * 0.55) + seed).rg;       // 방향마다 앞서고 뒤처진다
		float lim = v_half.x * (0.5 + 0.55 * smoothstep(0.2, 0.8, wob.r) - 0.1 * wob.g);   // 상자 끝에서 반듯한 원으로 잘리지 않게 방향마다 다른 데서 멎는다
		float front = lim * (1.0 - exp(-age * v_c.b * (0.72 + 0.56 * wob.r) / lim));
		float lag = front - rr + p.y * p.y * 0.4;
		float h = (0.25 + 1.0 * smoothstep(0.3, 0.75, nz(vec3(o.x * 1.6, 0.4 + age * 0.5, o.y * 1.6) + seed.yzx).g)) * smoothstep(0.0, 0.12, age) * mix(1.0, 0.45, smoothstep(0.5, 2.6, lag));
		vec2 n = nz(vec3(m.x * 0.4 - o.x * age * 2.0, m.y * 0.2 - age * 1.0, m.z * 0.4 - o.y * age * 2.0) + seed);
		vec2 n2 = nz(vec3(m.x * 1.0 - o.x * age * 3.4, m.y * 0.5 - age * 2.1, m.z * 1.0 - o.y * age * 3.4) + seed.zxy);
		float n3 = nz(vec3(m.x * 2.4, m.y * 1.0 - age * 2.6, m.z * 2.4) + seed.yxz).r;
		float f = n.g * 0.5 + n2.g * 0.34 + n3 * 0.16;
		float body = smoothstep(-0.1, 0.35, lag) * (1.0 - smoothstep(0.7, 3.4, lag));
		float d = body * 0.8 + f - 0.74 - 0.5 * p.y / max(h, 0.05) - x * 0.7;
		d = smoothstep(0.0, 0.2, d) * smoothstep(0.0, 0.25, body) * (1.0 - smoothstep(0.9, 1.0, rr / v_half.x));
		float smoke = smoothstep(0.5, 0.78, n.r) * smoothstep(0.3, 0.7, p.y) * (1.0 - smoothstep(0.8, 1.0, p.y)) * body * (1.0 - x);
		return vec2(d * 0.85 + smoke * 0.25 * v_c.g, d * (1.05 - 0.5 * p.y / max(h, 0.05) - 0.2 * smoothstep(0.0, 2.5, lag)) * (0.18 + 1.05 * smoothstep(0.38, 0.8, f)));
	}
	if (kind == 10) {   // 칼 셋이 도는 자리: 날마다 뒤로 끌리는 불꼬리
		float rr = length(m.xz);
		float back = mod(age * v_c.b - atan(m.z, m.x), 2.0943951);   // 날에서 뒤로 rad
		float lag = back / v_c.b;
		vec2 n = nz(vec3(rr * 0.5 - lag * 1.6, m.y * 0.55 - lag * 1.2, back * 0.75 + age * 0.4) + seed);
		vec2 n2 = nz(vec3(rr * 1.2 - lag * 3.0, m.y * 1.3 - lag * 2.6, back * 2.0 + age * 0.9) + seed.yzx);
		float f = n.g * 0.58 + n2.g * 0.42;
		float band = 1.0 - abs(rr - v_c.a * (0.86 + 0.06 * back)) / (v_c.a * (0.13 + 0.11 * back));
		float lay = 1.0 - abs(m.y - 1.05 - back * 0.16) / (0.09 + back * 0.32);
		float d = min(band, lay) * 0.75 + f - 0.55 - back * 0.27 - x * 0.8;
		d = smoothstep(0.0, 0.22, d) * smoothstep(0.0, 0.05, back) * smoothstep(0.0, 0.25, age);
		return vec2(d * 1.2, d * (1.1 - 0.42 * back) * (0.3 + 0.95 * smoothstep(0.35, 0.8, f)));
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
	d *= 1.0 - smoothstep(0.72, 1.0, max(max(abs(p.x), abs(p.z)), p.y) + (puff - 0.5) * 0.4);   // 상자 벽에서 반듯하게 잘리지 않게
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
	float jit = 0.25 + 0.5 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 col = vec3(0.0);
	float tr = 1.0;
	for (int i = 0; i < steps; i++) {
		// 땅에 가까울수록 촘촘히(낮은 불이 점으로 부서지지 않게)
		float u = (float(i) + jit) / n;
		float dm = len_m * 1.45 * pow(abs(1.0 - u), 0.45) / n;
		vec3 p = v_cam + rd * mix(t0, t1, 1.0 - pow(abs(1.0 - u), 1.45));
		vec2 f = field(p);
		if (f.x > 0.004) {
			bool flame = v_k.x > 2.5 && (v_k.x < 7.5 || v_k.x > 8.5);
			bool sky = v_k.x > 7.5 && v_k.x < 8.5;
			float sig = f.x * (flame ? 1.7 : (v_deep > 1.5 ? 1.7 : 5.5) * v_c.g);   // 터진 눈가루는 솜뭉치가 아니라 뒤가 비치는 가루
			float al = 1.0 - exp(-sig * dm);
			if (v_c.r < 0.0 && !sky) {
				f = spark(p * v_half, f, v_k.y, v_k.w);
				col += tr * volt(f.y) * -v_c.r * (1.0 - exp(-(0.3 + 4.0 * f.x) * dm));
				tr *= exp(-f.x * 0.5 * dm);
				continue;
			}
			bool earth = v_c.r >= 2.0;
			if (sky) {   // 먹구름: 위는 달빛을 받고 밑은 검다. 번쩍이면 결이 속에서 비친다
				float lit = 1.0 - field(p + vec3(0.06, 0.16, -0.06)).x;
				float ac = 1.0 - exp(-f.x * 2.4 * v_c.g * dm);
				col += tr * ac * (vec3(0.016, 0.019, 0.028) * (0.12 + 1.5 * lit * lit) + vec3(0.5, 0.85, 2.4) * f.y * abs(v_c.r));
				tr *= 1.0 - ac;
				if (tr < 0.02) break;
				continue;
			}
			vec3 e = earth ? dusk(f.y) * (v_c.r - 2.0) : heat(f.y) * v_c.r;
			if (v_deep > 0.5) {
				e = v_deep > 1.5 ? vec3(0.10, 0.2, 0.34) * smoothstep(0.1, 0.9, f.y) * v_c.r : gloam(f.y) * v_c.r;
			}
			// 연기 그늘: 위쪽이 비었으면 밝고 막혔으면 어둡다 + 속불이 안에서 비침
			float up = flame && !earth ? 0.6 : 1.0 - field(p + vec3(0.0, 0.5 / v_half.y, 0.0)).x * 0.8;
			bool snow = v_deep > 1.5;
			vec3 smoke = (snow ? vec3(0.16, 0.21, 0.27) : earth ? vec3(0.05, 0.038, 0.026) : v_deep > 0.5 ? vec3(0.009, 0.007, 0.013) : vec3(0.021, 0.017, 0.016)) * (0.25 + 1.5 * up);
			if (snow) e = e * (flame ? 1.0 : 0.3) + smoke * (flame ? 1.4 : 0.25) * (0.4 + 0.9 * f.y);   // 눈발은 스스로 타지 않고 둘레 빛을 되비친다
			vec3 glow = flame && earth ? e * (1.0 - exp(-f.x * 1.25 * dm)) + smoke * vec3(1.0, 0.82, 0.62) * (0.12 + 0.55 * f.y) * al :   // 흙은 스스로 타지 않아도 결이 보인다
				flame ? e * (1.0 - exp(-f.x * 1.25 * dm)) : (e + smoke) * al;
			col += tr * glow;
			tr *= flame && f.x < 5.0 ? 1.0 - al * (0.35 + 0.5 * (1.0 - clamp(f.y * 3.0, 0.0, 1.0))) : 1.0 - al;   // 굳은 껍질(5 넘음)은 뒤를 다 가린다
			if (tr < 0.02) break;
		}
	}
	float gap = v_c.r < 0.0 ? 1.0 : hero_gap(VERTEX, VIEW_MATRIX, 0.15);
	ALBEDO = col * gap;
	ALPHA = (1.0 - tr) * gap;
}
