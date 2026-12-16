// 내려찍은 자리 틈 속 열(g1.3.56 이펙트 기준 — 재료 '식는 균열'): 땅 위 얇은 판에 덧그린다(빛만 더함).
// 그림(tools/fx/build_crater.py crater_heat.png) R = 열(가운데 1, 바깥 틈 0.25 — 클수록 늦게 식음), G = 용암 얼룩, A = 덮임.
// 온도 = 열 × 처음 세기 − 지난 시간 / 식는 시간 → 흑체 색 단계(백열 → 금 → 호박 → 잿불 빨강 → 꺼짐).
// 그래서 바깥 가는 틈이 먼저 꺼지고, 가운데가 가장 오래 빨갛게 남는다(한 장 그림이 통째로 흐려지는 게 아니라).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D heat_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float age = 0.0;          // 내려찍은 뒤 지난 초
uniform float cool = 2.6;         // 가운데(열 1)가 꺼지기까지 초
uniform float start = 1.25;       // 처음 온도 배수(1 넘으면 한순간 하얗게)
uniform float energy = 4.0;
uniform float fade = 1.0;         // 전체 꺼짐(사라질 때)
uniform float prop = 0.0;         // 앞으로 번지며 열리는 시간(초, 그림 V 0 → 1) — 찢어진 땅(g1.3.58). 0이면 한꺼번에

vec3 blackbody(float t) {
	// 0 꺼짐 · 0.25 잿불 빨강 · 0.5 호박 · 0.75 금 · 1 백열
	// g1.3.58 이펙트 기준서 v1 §2-1: 식은 숯은 주황 쪽으로(심연 적색 #d8344c와 겹치지 않게)
	vec3 c = mix(vec3(0.0), vec3(0.5, 0.11, 0.02), smoothstep(0.0, 0.25, t));
	c = mix(c, vec3(1.0, 0.34, 0.05), smoothstep(0.2, 0.5, t));
	c = mix(c, vec3(1.0, 0.66, 0.24), smoothstep(0.45, 0.78, t));
	c = mix(c, vec3(1.0, 0.93, 0.75), smoothstep(0.75, 1.05, t));
	return c;
}

void fragment() {
	vec4 h = texture(heat_tex, UV);
	float heat = h.r;
	float la = age - UV.y * prop;                       // 이 자리가 열린 뒤 지난 초
	if (la < 0.0) {
		discard;
	}
	float t = heat * start - la / cool * (0.55 + 0.45 * heat);
	t += (h.g - 0.5) * 0.12 * heat;                    // 용암 얼룩: 같은 틈 안에서도 고르지 않게
	t = clamp(t, 0.0, 1.2);
	float flash = exp(-la * 18.0) * heat * 1.5;       // 내려찍는 순간 한 번 번쩍
	vec3 col = blackbody(t) * (0.35 + 1.4 * t * t) + vec3(1.0, 0.8, 0.5) * flash;
	ALBEDO = col * energy * fade * h.a * step(0.002, heat);
}
