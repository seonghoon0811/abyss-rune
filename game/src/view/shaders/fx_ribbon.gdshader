// 빛 띠(g1.3.130 이펙트 다시 짓기 — 성훈 님 12-21 「이펙트 그림 갖다 붙인 것」「잔상·투사체·광원」):
// 화살·룬 탄·칼끝 뒤에 남는 띠. 참고작(POE2 초승달 베기·로아 화살 잔상)처럼 '얇고 아주 밝은 흰 핵 + 색 가장자리 + 끝으로 갈수록 가늘고 흐려짐'.
// 띠 메시(VfxKit 리본): UV.x = 나이(0 머리 → 1 꼬리), UV.y = 가로(0 → 1, 가운데 0.5). COLOR = 색(a = 세기).
// 흰 핵은 1을 훨씬 넘겨(HDR) 빛 번짐(glow)이 걸리게 — 평평한 더하기 띠 한 장(옛 판)과 가장 큰 차이.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float core_k = 5.0;     // 흰 핵 밝기
uniform float edge_k = 1.6;     // 색 가장자리 밝기
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = clamp(UV.x, 0.0, 1.0);
	float v = abs(UV.y - 0.5) * 2.0;           // 가운데 0 → 가장자리 1
	float w = mix(1.0, 0.25, age);             // 꼬리로 갈수록 가늘게
	float core = exp(-pow(abs(v / (0.16 * w)), 2.0));
	float edge = exp(-pow(abs(v / (0.62 * w)), 2.0));
	float n = texture(noise_tex, vec2(UV.x * 3.0 - TIME * 2.2, UV.y * 0.7)).g;
	float life = pow(abs(1.0 - age), 1.6);
	float breakup = mix(1.0, smoothstep(0.25, 0.75, n), age);   // 꼬리는 결 따라 부서짐
	vec3 tint = COLOR.rgb;
	vec3 col = vec3(1.0, 0.97, 0.9) * core * core_k * pow(abs(1.0 - age), 3.0) + tint * edge * edge_k * life * breakup;
	ALBEDO = col * COLOR.a;
}
