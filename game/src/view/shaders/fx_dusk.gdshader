// 빛이 스며들어 꺼지는 땅(암흑 각인): 검은 물이 번지듯 바닥을 덮고, 둘레의 빛이 가는 가닥으로 가운데로 빨려 든다.
// 메시 = 2×2 평판. UV 가운데가 원점.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;   // 가운데에서 끝까지 번진 몫
uniform float pull = 1.0;                          // 빨려 드는 가닥의 세기
uniform float gain = 1.0;
uniform float size = 4.0;                          // 반지름 m
uniform vec3 tint = vec3(0.4, 0.33, 0.5);

void vertex() {
	vec3 pv = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = pv - normalize(pv) * 0.2;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 d = p / max(r, 0.001);
	vec2 m = p * size * 0.11;
	float slow = textureLod(noise3, vec3(m, clock * 0.05), 0.0).r;
	float det = textureLod(noise3, vec3(m * 3.1, clock * 0.09 + 0.4), 0.0).g;
	// 가장자리: 물에 먹이 번지듯 혀를 내민다
	float tongue = textureLod(noise3, vec3(d * 0.42, r * 0.25 - clock * 0.08), 0.0).r * 0.62 + det * 0.38;
	float edge = grow * (0.74 + 0.5 * (tongue - 0.3));
	float in_k = smoothstep(edge + 0.02, edge - 0.1, r);
	// 안쪽으로 흐르는 가닥(소용돌이로 휘어 든다)
	float sw = log(max(r, 0.02)) * 0.55;
	vec2 ds = mat2(vec2(cos(sw), sin(sw)), vec2(-sin(sw), cos(sw))) * d;
	float s1 = textureLod(noise3, vec3(ds * 1.05, r * 0.32 + clock * 0.42), 0.0).g;
	float s2 = textureLod(noise3, vec3(ds * 2.4, r * 0.7 + clock * 0.8 + 0.3), 0.0).r;
	float th = pow(clamp(1.0 - abs(s1 * 0.8 + s2 * 0.2 - 0.5) * 2.3, 0.0, 1.0), 6.0);   // 가시 다발이 아니라 굵고 옅은 김
	float reach = smoothstep(1.0, 0.5, r) * smoothstep(0.03, 0.3, r);
	float thread = th * reach * pull * (0.35 + 1.1 * slow);
	float lip = exp(-pow(abs(r - edge + 0.05) / 0.05, 2.0)) * smoothstep(0.35, 0.7, det) * grow;
	// 빨려 드는 것은 보랏빛 네온이 아니라 둘레에서 뜯겨 온 빛이다: 바깥에선 등불빛, 안으로 들수록 식고 어두워져 사라진다
	float far = smoothstep(0.3, 0.95, r);
	vec3 stolen = mix(tint * tint * 0.35, vec3(1.0, 0.66, 0.36) * 0.75, far * far);
	vec3 c = stolen * pow(max(thread, 0.0), 1.6) * (0.25 + 0.75 * far) * 0.5 + tint * tint * lip * 0.05;
	c += tint * tint * 0.02 * det * in_k;
	float a = in_k * (0.9 + 0.1 * slow) + thread * 0.05;
	ALBEDO = fx_space(c * gain);
	ALPHA = clamp(a, 0.0, 0.96) * gain;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
