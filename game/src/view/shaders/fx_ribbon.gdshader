// 빛 띠(g1.3.130 이펙트 다시 짓기 — 성훈 님 12-21 「이펙트 그림 갖다 붙인 것」「잔상·투사체·광원」):
// 화살·룬 탄·칼끝 뒤에 남는 띠. 참고작(POE2 초승달 베기·로아 화살 잔상)처럼 '얇고 아주 밝은 흰 핵 + 색 가장자리 + 끝으로 갈수록 가늘고 흐려짐'.
// 띠 메시(VfxKit 리본): UV.x = 나이(0 머리 → 1 꼬리), UV.y = 가로(0 → 1, 가운데 0.5). UV2 = (머리에서 잰 길이 m, 그 몫 0~1). COLOR = 색(a = 세기).
// 흰 핵은 1을 훨씬 넘겨(HDR) 빛 번짐(glow)이 걸리게 — 평평한 더하기 띠 한 장(옛 판)과 가장 큰 차이.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float core_k = 5.0;     // 흰 핵 밝기
uniform float edge_k = 1.6;     // 색 가장자리 밝기
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float m = UV2.x;                           // 띠를 따라 잰 길이(m)
	float tip = smoothstep(0.0, 0.16, UV2.y) * smoothstep(1.0, 0.94, UV2.y);   // 양 끝은 뾰족하게
	float n1 = texture(noise_tex, vec2(m * 0.05 - TIME * 0.9, 0.31)).g;
	float n2 = texture(noise_tex, vec2(m * 0.13 - TIME * 1.7, UV.y * 0.25 + 0.6)).g;
	float n3 = texture(noise_tex, vec2(m * 0.31 - TIME * 2.6, UV.y * 0.8)).g;
	float v = (UV.y - 0.5) * 2.0 + (n1 - 0.5) * 0.35 * (0.4 + age);
	float px = fwidth(UV.y) * 2.0;             // 화면 한 점의 너비: 실이 이보다 가늘면 점선으로 끊긴다 → 굵기는 한 점까지, 밝기만 줄인다
	float w = mix(1.0, 0.35, age) * (0.25 + 0.75 * tip);
	float wc = max(0.1 * w, px * 0.7);
	float ws = max(0.05 * w, px * 0.6);
	// 곧은 막대가 아니라: 가늘고 군데군데 끊긴 심 하나와, 곁에서 어긋나 흐르는 실 두 가닥
	float core = exp(-pow(abs(v / wc), 2.0)) * smoothstep(0.16, 0.62, n2 + 0.3 * (1.0 - age)) * (0.1 * w / wc);
	float s1 = exp(-pow(abs((v - 0.32 * w - (n2 - 0.5) * 0.5) / ws), 2.0)) * smoothstep(0.42, 0.7, n3) * (0.05 * w / ws);
	float s2 = exp(-pow(abs((v + 0.36 * w + (n3 - 0.5) * 0.4) / ws), 2.0)) * smoothstep(0.45, 0.7, n2) * (0.05 * w / ws);
	float edge = exp(-pow(abs(v / (0.5 * w)), 2.0)) * smoothstep(0.2, 0.75, n3 * 0.6 + n2 * 0.4);
	float life = pow(abs(1.0 - age), 1.6);
	vec3 tint = COLOR.rgb;
	vec3 hot = mix(tint, vec3(1.0, 0.96, 0.88), 0.55);
	vec3 col = hot * core * core_k * 0.8 * pow(abs(1.0 - age), 2.4) + (hot * (s1 + s2) * 1.7 + tint * edge * edge_k * 0.45) * life;
	ALBEDO = col * COLOR.a * smoothstep(0.0, 0.05, tip + 0.02);
}
