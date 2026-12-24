// 터져 나가는 불의 껍질(BoomFx): 얇은 반구가 순식간에 부풀며 실처럼 찢어진다. 뿌연 공이 아니라
// 뜨거운 실과 그 사이 빈 틈이 갈리는 것이 핵심(참고작 폭발을 0.13초씩 끊어 본 것: 첫 칸 흰 덩이 → 둘째 칸 그물 → 셋째 칸 붉은 실).
// 개체 변환: 원점 = 땅에 닿는 가운데, x축 = (반지름 m, 높이 몫, 돌림 rad), y축 = (태어난 때, 수명, 부푸는 초), z축 = (결 굵기, 씨, 앞으로 쏠림 0~1)
// INSTANCE_CUSTOM: xy = 쏠리는 쪽(세계 x·z), z = 테두리 세기(음수면 흙먼지), w = 연기
// COLOR.rgb = 빛깔(가장 큰 값 1), a = 밝기
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/add_space.gdshaderinc"
#include "res://src/view/shaders/hero_gap.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
varying vec3 v_d;
varying float v_f;
varying float v_t;
varying flat vec3 v_l;
varying flat vec3 v_k;
varying flat vec3 v_a;
varying flat vec4 v_c;
varying flat vec4 v_u;

float swell(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - pow(abs(1.0 - x), 3.2);
}

void vertex() {
	v_a = MODEL_MATRIX[0].xyz;
	v_l = MODEL_MATRIX[1].xyz;
	v_k = MODEL_MATRIX[2].xyz;
	v_c = COLOR;
	v_u = INSTANCE_CUSTOM;
	float age = clock - v_l.x;
	float on = age >= 0.0 && age < v_l.y ? 1.0 : 0.0;
	vec3 d = normalize(VERTEX);
	v_d = d;
	float r = v_a.x * (0.16 + 0.84 * swell(age / v_l.z) + 0.1 * age / v_l.y);
	// 고른 공이 아니라 군데군데 앞서 나가고, 그 위에 혀처럼 뾰족하게 솟는다
	vec2 lump = textureLod(noise3, d * 0.23 + v_k.y, 0.0).rg - 0.5;
	float tongue = pow(abs(max(textureLod(noise3, d * vec3(0.5, 0.22, 0.5) + v_k.y * 1.7 - vec3(0.0, age * 0.5, 0.0), 0.0).r - 0.42, 0.0) * 2.0), 1.4);
	v_t = tongue;
	r *= 1.0 + 0.4 * lump.x + tongue * 0.38 * smoothstep(0.0, 0.5, age / v_l.y);
	vec3 p = d * r;
	p.y *= v_a.y;
	vec2 to = v_u.xy;
	float ahead = max(dot(d.xz, to), 0.0);
	p.xz += to * r * v_k.z * (0.45 + 1.1 * ahead);
	p.xz *= mix(1.0, 0.82, v_k.z * (1.0 - ahead));
	vec3 n = normalize(vec3(d.x, d.y / max(v_a.y, 0.2), d.z));
	vec3 pv = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + p * on + vec3(0.0, 0.05, 0.0), 1.0)).xyz;
	v_f = 1.0 - abs(dot(normalize(pv), normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz)));
	VERTEX = pv - normalize(pv) * 0.15;
}

void fragment() {
	float age = clock - v_l.x;
	float x = clamp(age / v_l.y, 0.0, 1.0);
	vec3 d = normalize(v_d);
	float cs = cos(v_a.z), sn = sin(v_a.z);
	d.xz = mat2(vec2(cs, sn), vec2(-sn, cs)) * d.xz;
	vec3 p = d * vec3(1.0, 0.62, 1.0) * v_k.x * 0.55 * clamp(sqrt(v_a.x / 1.4), 1.0, 1.7) + v_k.y * vec3(1.0, 2.3, 0.7);   // 위아래로 늘여 불길이 타고 오르게
	vec2 w1 = textureLod(noise3, p * 0.8 + vec3(0.0, -age * 0.5, 0.0), 0.0).rg - 0.5;
	vec3 q = p + vec3(w1.x, w1.y * 0.5, -w1.x) * 0.2;   // 크게 휘면 불이 아니라 대리석·캐러멜 무늬로 말린다
	q.y -= age * 0.9;
	vec2 a1 = textureLod(noise3, q, 0.0).rg;
	vec2 a2 = textureLod(noise3, q * 2.7 + 0.37, 0.0).rg;
	vec2 a3 = textureLod(noise3, q * 6.1 + 0.71, 0.0).rg;
	float a4 = textureLod(noise3, q * vec3(15.0, 9.0, 15.0) + 0.13, 0.0).r;
	float body = a1.r * 0.38 + a2.r * 0.29 + a3.r * 0.2 + a4 * 0.13;                       // 덩이
	float th = 1.0 - abs(a1.g * 0.55 + a2.g * 0.3 + a3.g * 0.15 - 0.5) * 2.0;     // 실: 0.5를 지나는 자리
	th = pow(clamp(th, 0.0, 1.0), 9.0);
	float edge = smoothstep(0.62, 0.98, v_f);                                   // 옆에서 보이는 둘레는 먼저 찢어진다(비눗방울 테가 안 생기게)
	float eat = mix(0.2, 0.78, pow(abs(x), 0.4)) + edge * 0.3 * smoothstep(0.02, 0.2, x) - v_t * 0.12;
	float left = smoothstep(eat - 0.015, eat + 0.045, body);
	float deepin = smoothstep(eat + 0.03, eat + 0.26, body);                    // 덩이 속 깊이: 속일수록 뜨겁다
	float web = th * smoothstep(0.85, 0.3, x) * smoothstep(eat - 0.22, eat - 0.04, body);
	float foot = exp(-max(v_d.y, 0.0) * 16.0) * max(v_u.z, 0.0) * a2.r;                    // 땅을 훑는 둘레
	float hot = exp(-x * 5.0);
	vec3 deep = v_c.rgb * v_c.rgb * vec3(0.8, 0.42, 0.35);
	vec3 white = mix(v_c.rgb, vec3(1.0, 0.92, 0.75), 0.55);
	float t = deepin * (0.5 + 0.75 * hot) + web * (0.2 + 0.35 * hot) + (a4 - 0.5) * 0.55 * deepin + pow(abs(hot), 3.0) * 0.55;   // 온도 하나로 빛깔을 정한다
	vec3 c = deep * smoothstep(0.0, 0.3, t + 0.14) * 0.8;
	c = mix(c, v_c.rgb * vec3(1.25, 0.95, 0.8), smoothstep(0.22, 0.55, t));
	c = mix(c, v_c.rgb * 1.2 + white * 0.9, smoothstep(0.55, 0.95, t));
	c = mix(c, white * 3.4, smoothstep(0.95, 1.5, t));
	c *= max(left, web * 0.5);
	c += v_c.rgb * foot * smoothstep(0.35, 0.7, body) * 0.8 * (1.0 - smoothstep(0.35, 0.8, x));
	if (v_u.z < 0.0) {   // 불이 아니라 흙먼지: 빛나지 않고 위에서 받은 빛으로 덩이가 진다
		c = v_c.rgb * (0.06 + 0.55 * deepin * (0.5 + 0.5 * clamp(v_d.y, 0.0, 1.0)) + 0.18 * a3.r) * left;
	}
	float end = 1.0 - smoothstep(0.75, 1.0, x);
	float sm = v_u.w * smoothstep(eat - 0.2, eat, body) * smoothstep(0.12, 0.4, x) * (1.0 - edge);
	float below = smoothstep(-0.02, 0.03, v_d.y);
	end *= hero_gap(VERTEX, VIEW_MATRIX, 0.12);
	c *= v_c.a * end * below;
	ALBEDO = fx_space(c);
	ALPHA = clamp(left * 0.75 + sm, 0.0, 0.92) * end * below;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
