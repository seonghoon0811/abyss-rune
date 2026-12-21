// 숯불(g1.3.99): 작은 화덕·솥·화로·횃불대 그릇 속 숯과 재.
// 예전 = 납작한 공 하나에 고른 주황 발광 → 위에서 보면 '납작한 주황 원판'(12-21 성훈 님 직접 플레이 지적).
// 실제 숯불: 검은 숯 조각 + 갈라진 틈(악어가죽 금)이 빛남 + 윗면은 흰 재가 덮음 + 가운데가 뜨겁고 가장자리는 식은 숯,
// 빛은 숨쉬듯 천천히 오르내림(조각마다 다른 박자). 색은 이펙트 기준서 2-1 잿불 그라데이션
// (백열 #fff1d6 · 잿불 주황 #e8843a · 식은 숯 #7a3a14 → #2a1a12) — 심연 적색 #d8344c 쪽으로 가지 않게 주황에 치우침.
// 뜨거운 정도는 모델 원점(숯불 한가운데)에서 거리로 잰다: 숯불 모델·_pit_bed 메시는 원점 = 숯불 가운데.
shader_type spatial;
render_mode cull_back;

#include "hash.gdshaderinc"

uniform vec4 body : source_color = vec4(0.034, 0.028, 0.025, 1.0);   // 숯 몸(#2a1a12보다 조금 어둡게 — 불빛을 받아 그 값이 됨)
uniform vec4 ash : source_color = vec4(0.3, 0.29, 0.28, 1.0);    // 흰 재 껍질
uniform vec4 cool : source_color = vec4(0.48, 0.23, 0.08, 1.0);    // 식은 숯 #7a3a14
uniform vec4 glow : source_color = vec4(0.91, 0.52, 0.23, 1.0);    // 잿불 주황 #e8843a
uniform vec4 hot : source_color = vec4(1.0, 0.86, 0.62, 1.0);      // 백열 쪽(#fff1d6보다 덜 흼 — 숯 틈은 노랑 주황)
uniform float energy = 1.0;
uniform float hot_r = 0.32;      // 이 반지름(모델 좌표 m) 안이 뜨거움
uniform vec2 hot_c = vec2(0.0);  // 뜨거운 가운데(모델 좌표 xz) — 대장간처럼 숯이 모델 한가운데가 아닐 때
uniform float heat_min = 0.0;    // 가장자리도 이만큼은 달아오름(대장간 모루 위 달군 쇠막대)
uniform float cell = 0.06;       // 금 사이 조각 크기(m)
uniform float crack_w = 0.16;    // 금 폭(조각 크기 비율)
uniform float ash_cover = 0.35;  // 윗면을 재가 덮는 몫
uniform float fill_glow = 0.45;  // 금 밖 면 자체가 빛나는 몫
uniform bool bed = false;        // 재 바닥(금 없이 흰 재 + 재 밑에서 얼룩지게 달아오름 — 숯 사이로 보이는 바닥)
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

varying vec3 lpos;
varying vec3 lnrm;
varying float wup;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	wup = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

// 면이 가장 많이 보는 축으로 펼친 2D 좌표(조각마다 면이 평평해 이음매는 조각 모서리에 숨음)
vec2 proj(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y >= a.x && a.y >= a.z) {
		return p.xz;
	}
	if (a.x >= a.z) {
		return p.zy + vec2(13.1, 0.0);
	}
	return p.xy + vec2(0.0, 7.7);
}

// 값 잡음(정수 해시 — 질감 잡음은 촘촘히 쓰면 같은 무늬가 바둑판처럼 되풀이됨)
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + vec2(5.3, 1.7)) * 0.3 + vnoise(p * 4.37 + vec2(2.1, 8.9)) * 0.15;
}

// 보로노이: x = 가장 가까운 점 거리, y = 둘째 거리, z = 칸 값(0~1)
vec3 vor(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 c = i + g;
			vec2 o = vec2(hash21(c), hash21(c + vec2(17.0, 31.0)));
			vec2 r = g + o * 0.85 + 0.075 - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash21(c + vec2(5.0, 9.0));
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2), id);
}

void fragment() {
	float n1 = fbm(lpos.xz * 9.0 + vec2(TIME * 0.18, TIME * 0.13));   // 천천히 떠도는 뜨거운 얼룩(숨쉬는 숯불)
	float n2 = fbm(lpos.xz * 23.0 + lpos.y * 7.0 + vec2(3.7, 1.1));
	float n3 = vnoise(lpos.xz * 70.0 + lpos.y * 31.0 + vec2(0.53, 0.77));   // 잔 결
	// 뜨거운 정도: 가운데에서 멀수록 식음
	float rr = length(lpos.xz - hot_c) / hot_r;
	float heat = clamp(max(1.15 - rr, heat_min) + (n1 - 0.5) * 0.9, 0.0, 1.0);
	heat = heat * heat * (3.0 - 2.0 * heat);
	float up = smoothstep(0.1, 0.6, wup);
	vec3 alb;
	vec3 emit;
	if (bed) {
		// 재 바닥: 금 없이 — 흰 재(잔 결 + 검은 숯 부스러기), 가운데는 숯 사이로 보이는 달아오른 바닥(얼룩지게, 가장자리 흐리게)
		float grain = n3 * 0.45 + n2 * 0.55;
		float soot = smoothstep(0.4, 0.75, fbm(lpos.xz * 31.0 + vec2(7.1, 3.3)) * 0.8 + (1.0 - rr) * 0.25) * (1.0 - heat * 0.7);   // 그을음 얼룩(부스러기 숯은 메시)
		alb = ash.rgb * (0.45 + 0.9 * grain);
		alb = mix(alb, body.rgb * 2.0, soot * 0.75);
		float patch = smoothstep(0.3, 0.75, n2 * 0.6 + n1 * 0.4);
		float g = heat * mix(0.45, 1.0, patch) * fill_glow;
		vec3 ramp = mix(cool.rgb, glow.rgb, smoothstep(0.15, 0.75, g));
		ramp = mix(ramp, hot.rgb, smoothstep(0.9, 1.0, g) * 0.35);
		emit = ramp * g * 2.3;
		alb *= 1.0 - g * 0.8;
	} else {
		// 숯 조각: 면 전체가 얼룩지게 달아오름(멀리서 읽히는 몫) + 흔든 보로노이 금(가까이서 악어가죽) + 윗면 재
		vec2 q = proj(lpos, lnrm) / cell;
		q += (vec2(n2, n3) - 0.5) * 0.7;
		vec3 v = vor(q);
		float edge = v.y - v.x;
		float aa = fwidth(edge) * 1.5;
		float cw = crack_w * (0.5 + n3);
		float crack = 1.0 - smoothstep(cw * 0.3, cw + aa, edge);
		float near = smoothstep(0.0, 0.6, 1.0 - aa * 3.0);
		crack *= near;                                               // 멀어 금이 화소보다 가늘면 금을 빼고(반짝이 가루 방지)
		float far_line = (1.0 - near) * crack_w * 2.2;               // 대신 금 빛의 평균을 면에 고르게(멀리서 숯불이 어두워지지 않게)
		float id = v.z;
		float side = 1.0 - clamp(wup, 0.0, 1.0);                     // 옆·아랫면 = 재가 안 앉고 더 달아오름
		float h2 = clamp(heat * (0.7 + side * 0.5), 0.0, 1.0);
		float ashm = smoothstep(0.5, 0.66, n2 * 0.7 + id * 0.3 + ash_cover - 0.5 + (1.0 - heat) * 0.35) * up * (1.0 - heat * 0.75);
		float breathe = 0.65 + 0.35 * sin(TIME * (0.5 + id * 1.1) + id * 37.0);
		float mott = smoothstep(0.25, 0.75, n2 * 0.7 + n3 * 0.3);
		float face = (fill_glow + mott * 0.3 + side * 0.45) * breathe * h2 * h2;   // 윗면은 검은 숯, 아래·옆이 달아오름
		float line = crack * h2 + far_line * h2;
		float t = clamp(face * 0.6 + line * 0.7, 0.0, 1.0);
		vec3 ramp = mix(cool.rgb, glow.rgb, smoothstep(0.15, 0.7, t));   // 면 빛은 식은 숯 쪽(깊은 주황), 금이 잿불 주황
		ramp = mix(ramp, hot.rgb, smoothstep(0.8, 1.0, h2) * line * 0.6);
		alb = body.rgb * (0.75 + 0.5 * id) * (0.8 + 0.4 * n3);
		alb = mix(alb, ash.rgb * (0.65 + 0.5 * n3), ashm);
		alb *= 1.0 - (face + line) * 0.5;
		emit = ramp * (face * 0.9 + line * 0.9) * (1.0 - ashm * 0.9);
	}
	ALBEDO = alb;
	ROUGHNESS = 0.93;
	SPECULAR = 0.2;
	EMISSION = emit * energy;
}
