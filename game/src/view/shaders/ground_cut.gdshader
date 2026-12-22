// 땅에 새긴 룬 획(이동 표시·고른 적 발밑). 끌로 그은 듯 끝이 뾰족한 홈 속에 흰빛이 찼다가, 재가 되어 바람에 흩어진다.
// 홈 = 어두운 바닥 + 한쪽 턱만 밝음(달빛 방향) + 속빛. 붉은색은 적 공격 예고에만 쓴다.
//   mode 0 = 이동(가운데 룬 글자, 씨앗마다 다름) · 1 = 못 가는 곳(빛 없이 금 가 어긋난 획) · 2 = 고른 적(발밑을 물어 드는 네 획)
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int mode = 0;
uniform float cut = 1.0;       // 0 → 1 획이 그어지는 양
uniform float ash = 0.0;       // 0 → 1 재로 흩어지는 양
uniform float light = 1.0;     // 속빛 세기
uniform float seed = 0.0;
uniform float grip = 0.0;      // mode 2: 0 살짝 떨어짐 → 1 바짝 물음(공격하러 가는 적)
uniform vec4 glow : source_color = vec4(0.86, 0.95, 1.0, 1.0);

#include "res://src/view/shaders/hash.gdshaderinc"

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}

// 끌 자국 하나: a → b, 가운데가 두껍고 양 끝이 뾰족. 돌려주는 값 = 홈 가장자리까지(음수면 홈 안), 아직 안 그어진 곳은 멀다.
float chisel(vec2 p, vec2 a, vec2 b, float w, float t0, float t1) {
	vec2 ba = b - a;
	float t = dot(p - a, ba) / dot(ba, ba);
	float front = clamp((cut - t0) / (t1 - t0), 0.0, 1.0);
	float d = abs(dot(p - a, vec2(-ba.y, ba.x))) / length(ba);
	float body = smoothstep(-0.02, 0.38, t) * (1.0 - smoothstep(0.45, 1.02, t));
	return d - w * body + step(front, t) * 0.5 + step(t, 0.0) * 0.5;
}

float marks(vec2 p) {
	if (mode == 2) {
		// 네 귀퉁이에서 안으로 파고든 획. 길이·자리가 조금씩 달라 도형처럼 보이지 않게
		float q = floor((atan(p.y, p.x) / 6.2831853 + 0.5) * 4.0);
		float a = (q + 0.5) / 4.0 * 6.2831853 - 3.1415927 + (hash11(q + 3.0) - 0.5) * 0.35;
		vec2 dir = vec2(cos(a), sin(a));
		vec2 side = vec2(-dir.y, dir.x);
		float r = mix(0.72, 0.56, grip) + (hash11(q + 9.0) - 0.5) * 0.06;
		float d = chisel(p, dir * (r + 0.24) - side * 0.05, dir * r, 0.05, 0.0, 0.6);
		return min(d, chisel(p, dir * (r + 0.1) + side * 0.2, dir * (r + 0.02) - side * 0.12, 0.04, 0.3, 1.0));
	}
	float k1 = hash11(seed + 1.0);
	float k2 = hash11(seed + 17.0);
	float s = k1 < 0.5 ? 1.0 : -1.0;
	vec2 slip = vec2(0.0);
	if (mode == 1) {
		slip = vec2(0.09 * s, 0.03) * step(0.02, p.y + p.x * 0.35);    // 금 간 데서 어긋남
	}
	p += slip;
	// 글자의 뼈대: 내려긋는 줄기 + 갈래 둘 + 받침 점. 커서에 새긴 획과 같은 꼴
	float d = chisel(p, vec2(-0.1 * s, -0.78), vec2(0.06 * s, 0.74), 0.085, 0.0, 0.5);
	d = min(d, chisel(p, vec2(-0.02 * s, -0.2), vec2((0.5 + 0.12 * k2) * s, -0.36 + 0.25 * k2), 0.065, 0.3, 0.75));
	d = min(d, chisel(p, vec2(0.0, 0.14), vec2(-(0.46 + 0.1 * k1) * s, 0.42 - 0.2 * k2), 0.065, 0.5, 1.0));
	if (k2 > 0.4) {
		d = min(d, chisel(p, vec2(0.34 * s, 0.22), vec2(0.42 * s, 0.5), 0.05, 0.7, 1.0));
	}
	return d;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = vn(p * 9.0 + seed * 7.0);
	float fine = vn(p * 26.0 + seed * 3.0);
	// 흩어질 때: 알갱이마다 다른 때 떨어져 나가 바람(오른쪽 위)으로 쓸린다
	float gone = smoothstep(0.0, 1.0, ash);
	vec2 q = p - vec2(0.5, -0.32) * gone * gone * (0.15 + n * 0.85);
	float edge = (n - 0.5) * 0.035 + (fine - 0.5) * 0.02;              // 깨진 돌 가장자리
	float d = marks(q) + edge;
	float lip = marks(q + vec2(0.03, 0.035)) + edge;                    // 빛 반대쪽 턱
	float in_cut = 1.0 - smoothstep(-0.012, 0.012, d);
	float shade = 1.0 - smoothstep(0.0, 0.075, d);
	float ridge = clamp((1.0 - smoothstep(0.0, 0.03, lip)) - in_cut, 0.0, 1.0);
	float core = (1.0 - smoothstep(-0.055, -0.004, d)) * (0.7 + 0.3 * fine);
	float spill = exp(-max(d, 0.0) * 11.0) * 0.2;
	// 빛은 재가 되기 전에 먼저 식는다
	float lit = light * (1.0 - smoothstep(0.0, 0.7, ash));
	vec3 grey = vec3(0.34, 0.335, 0.33) * (0.7 + 0.6 * fine);           // 재
	vec3 col = mix(vec3(0.02, 0.02, 0.024), grey, max(ridge * 0.9, in_cut * smoothstep(0.1, 0.6, ash)));
	col = mix(col, glow.rgb, clamp(core * lit, 0.0, 1.0));
	col += glow.rgb * spill * lit * 0.6;
	float a = max(max(in_cut * 0.92, ridge * 0.6), max(shade * 0.42, spill * lit));
	float keep = smoothstep(gone * 1.25 - 0.18, gone * 1.25, fine * 0.6 + n * 0.4 + 0.02);
	float fall = 1.0 - smoothstep(0.75, 1.0, ash);
	float rim = 1.0 - smoothstep(0.86, 1.0, max(abs(p.x), abs(p.y)));
	ALBEDO = col;
	ALPHA = clamp(a * mix(1.0, keep, step(0.001, gone)) * fall * rim, 0.0, 1.0);
}
