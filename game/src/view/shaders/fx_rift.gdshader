// 갈라진 땅(전직 기술·룬 원 대신): 선으로 그은 빛이 아니라 들쭉날쭉 벌어진 틈 — 깨진 돌벽이 어둡게 내려가고 그 바닥에서 불이 탄다.
// UV.x = 가로(-1 ~ 1, 틈의 입술은 0.62), UV.y = 따라간 길이(m), UV2.x = 전체 몫 0~1, UV2.y = 옆으로 벌리는 너비(m), NORMAL = 옆 쪽.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;   // 길이를 따라 갈라진 몫
uniform float wide = 1.0;                          // 벌어진 몫(닫히면 0)
uniform float heat = 1.0;                          // 바닥 불의 세기
uniform float gain = 1.0;
uniform float seed = 0.0;
uniform vec3 tint = vec3(1.0, 0.42, 0.1);

void vertex() {
	float jag = textureLod(noise3, vec3(UV.y * 0.23, sign(UV.x) * 0.31 + seed, 0.2), 0.0).r - 0.5;
	float jag2 = textureLod(noise3, vec3(UV.y * 0.9, sign(UV.x) * 0.17 + seed, 0.7), 0.0).g - 0.5;
	float sway = textureLod(noise3, vec3(UV.y * 0.11, seed, 0.5), 0.0).g - 0.5;
	VERTEX += NORMAL * UV2.y * (UV.x * wide * (0.75 + 1.3 * jag + 0.7 * jag2) + sway * 1.5 * smoothstep(0.0, 0.1, UV2.x) * smoothstep(1.0, 0.9, UV2.x));
}

void fragment() {
	float a = abs(UV.x);
	float m = UV.y;
	float front = grow * 1.04 - UV2.x;
	if (front < 0.0) {
		discard;
	}
	float n = textureLod(noise3, vec3(m * 0.35, UV.x * 0.4, seed), 0.0).r;
	float r = textureLod(noise3, vec3(m * 1.3, UV.x * 1.2, seed + 0.4), 0.0).g;
	float lick = textureLod(noise3, vec3(m * 0.5 + clock * 0.12, UV.x * 0.7 - clock * 0.35, seed + clock * 0.2), 0.0).g;
	float lip = 0.62 + (r - 0.5) * 0.3;
	float hole = smoothstep(lip + 0.03, lip - 0.03, a);
	float floor_k = smoothstep(0.42, 0.02, a + (n - 0.5) * 0.5);          // 바닥: 가운데 깊은 곳만 탄다
	float wall = hole * (1.0 - floor_k) * smoothstep(0.15, 0.62, a);       // 돌벽: 불빛을 받아 결이 드러난다
	float hot = floor_k * (0.35 + 1.1 * smoothstep(0.35, 0.75, lick));
	vec3 deep = tint * tint * vec3(0.8, 0.45, 0.4);
	vec3 c = deep * hot * 1.4 + mix(tint, vec3(1.0, 0.9, 0.7), 0.35) * pow(hot, 3.0) * 1.5;
	c *= heat;
	c += (vec3(0.055, 0.046, 0.04) * (0.4 + r) + deep * heat * 0.22 * smoothstep(0.62, 0.2, a) * r) * wall;
	c += tint * exp(-max(front, 0.0) * 26.0) * step(grow, 0.99) * hole * 2.0;   // 갈라져 나가는 앞머리가 가장 뜨겁다
	float char_k = (1.0 - hole) * smoothstep(1.0, 0.64, a + (n - 0.5) * 0.5) * 0.75;   // 입술 바깥은 그을리고 들뜬 흙
	c += vec3(0.03, 0.024, 0.02) * char_k + deep * heat * 0.35 * char_k * smoothstep(0.55, 0.8, r);
	float ends = smoothstep(0.0, 0.03, UV2.x) * smoothstep(1.0, 0.97, UV2.x);
	float al = max(hole * 0.97, char_k) * ends * gain;
	ALBEDO = fx_space(c * ends * gain);
	ALPHA = clamp(al, 0.0, 0.97);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
