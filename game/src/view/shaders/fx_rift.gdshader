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
	float rough = min(1.0, 0.55 / max(UV2.y, 0.01));   // 넓은 틈일수록 들쭉날쭉함은 m로 묶는다(안 묶으면 판이 톱니로 접혀 구겨진 종이처럼 보인다)
	VERTEX += NORMAL * UV2.y * (UV.x * wide * (0.75 + (1.3 * jag + 0.7 * jag2) * rough) + sway * rough * 1.5 * smoothstep(0.0, 0.1, UV2.x) * smoothstep(1.0, 0.9, UV2.x));
}

vec2 cell(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// 굳은 껍질 판: x = 판 사이 금까지(0 = 금), y = 판마다 다른 값
vec2 crust(vec2 p) {
	vec2 g = floor(p);
	vec2 f = p - g;
	float d1 = 9.0;
	float d2 = 9.0;
	float who = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 h = cell(g + o);
			vec2 r = o + h - f;
			float d = length(r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				who = h.x;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(d2 - d1, who);
}

void fragment() {
	float m = UV.y;
	float front = grow * 1.04 - UV2.x;
	if (front < 0.0) {
		discard;
	}
	// 깊이: 눈길이 비스듬하니 먼 쪽 벽은 넓게 보이고 가까운 쪽 벽은 입술에 가린다
	vec3 side = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float lean = dot(side, eye) / max(eye.y, 0.3) * (FRONT_FACING ? 1.0 : -1.0);
	float x = UV.x;
	float a = abs(x);
	float bed = abs(x + clamp(lean, -1.2, 1.2) * 0.3);   // 바닥은 눈 쪽으로 밀려 보인다
	float n = textureLod(noise3, vec3(m * 0.3, x * UV2.y * 0.3, seed), 0.0).r;
	float r = textureLod(noise3, vec3(m * 1.1, x * UV2.y * 1.1, seed + 0.4), 0.0).g;
	float fine = textureLod(noise3, vec3(m * 2.9, x * UV2.y * 2.9, seed + 0.9), 0.0).r;
	float lip = 0.66 + (r - 0.5) * 0.55 + (fine - 0.5) * 0.16;
	float hole = smoothstep(lip + 0.025, lip - 0.025, a);
	// 바닥: 깨져 떠 있는 검은 껍질 판 사이로만 녹은 불이 보인다(잡음 등고선은 물감 무늬로 보여서 쓰지 않는다)
	vec2 at = vec2(m, x * UV2.y) / 0.3 + (vec2(n, r) - 0.5) * 1.5 + vec2(seed * 13.0, seed * 5.0);
	vec2 cr = crust(at);
	float seam = smoothstep(0.24 + 0.16 * (n - 0.4), 0.02, cr.x + (fine - 0.5) * 0.16);
	seam = max(seam, step(0.86, cr.y) * 0.65);   // 드문드문 껍질이 가라앉은 자리
	float slim = smoothstep(1.7, 1.15, UV2.y);   // 좁은 금에 껍질 판을 깔면 마디진 벌레처럼 보인다 → 검은 틈 밑바닥에 군데군데 숯불만
	seam = mix(seam, smoothstep(0.42, 0.7, r * 0.6 + n * 0.4), slim);
	float pool = smoothstep(0.5, 0.05, bed + (n - 0.5) * 0.7);
	float hot = pool * (0.05 + 1.05 * seam) * (0.5 + 0.8 * smoothstep(0.3, 0.7, n));
	float grit = textureLod(noise3, vec3(m * 8.0, x * UV2.y * 8.0, seed + 0.6), 0.0).r * 0.6 + textureLod(noise3, vec3(m * 19.0, x * UV2.y * 19.0, seed), 0.0).g * 0.4;
	hot = mix(hot, sqrt(pool) * smoothstep(0.47, 0.66, grit + (seam - 0.5) * 0.16) * smoothstep(0.3, 0.6, n) * 0.9, slim);   // 가운데가 고르게 밝으면 볼록한 관으로 보인다: 거의 검고, 드문드문 이글거린다
	vec3 deep = tint * tint * vec3(0.75, 0.4, 0.35);
	vec3 c = deep * hot * 1.5 + tint * pow(abs(hot), 2.0) * 1.5 + vec3(1.0, 0.8, 0.5) * pow(abs(hot), 5.0) * max(heat - 0.75, 0.0) * 1.6;
	c *= heat;
	c += vec3(0.024, 0.02, 0.018) * (0.4 + 1.2 * cr.y) * (0.6 + 0.8 * fine) * pool * (1.0 - seam) * (1.0 - 0.9 * slim);   // 껍질 판의 돌빛
	float wall = hole * (1.0 - pool * 0.8);
	float steps = 0.35 + 0.65 * smoothstep(0.3, 0.7, textureLod(noise3, vec3(m * 0.9, bed * 0.9, seed + 0.2), 0.0).r);   // 층진 돌벽
	c += (vec3(0.05, 0.042, 0.037) * r * mix(1.0, 0.2, slim) + deep * heat * mix(0.26, 0.02, slim) * smoothstep(0.95, 0.2, bed)) * steps * wall;
	// 좁은 금은 땅보다 꺼져 보여야 한다: 먼 입술 밑이 가장 캄캄하고, 숯불은 아래쪽(눈에 가까운 입술 바로 뒤)에서만 보이다 입술에 뚝 잘린다.
	// 위쪽 벽이 밝거나 가운데가 밝으면 볼록한 나무뿌리로 읽힌다.
	float turn = clamp(lean * 2.2, -1.0, 1.0);
	float q = x * turn / max(lip, 0.2);                                        // -1 = 먼 입술, +1 = 가까운 입술
	float coal = smoothstep(0.5, 0.68, n * 0.55 + r * 0.45);                      // 숯불이 남은 데만
	float bed_line = exp(-pow(abs(q - 0.55) / 0.3, 2.0)) * (0.35 + 0.9 * grit);
	vec3 narrow = vec3(0.004, 0.0035, 0.003) + deep * heat * coal * smoothstep(-0.5, 0.6, q) * 0.18;
	narrow += (deep * 1.2 + tint * bed_line * 1.3) * bed_line * coal * heat;
	c = mix(c, narrow * hole, slim);
	c += tint * exp(-front * 30.0) * step(grow, 0.99) * hole * 1.6;
	float rim = (1.0 - hole) * smoothstep(1.0, 0.66, a + (n - 0.5) * 0.6);   // 들뜬 입술: 그을리고, 안쪽 모서리에 불빛이 걸린다
	c += vec3(0.05, 0.04, 0.033) * rim * r * mix(1.0, 0.35, slim) + deep * heat * mix(0.4, 0.12, slim) * rim * smoothstep(lip + 0.14, lip, a) * smoothstep(0.35, 0.7, r);
	c += vec3(0.06, 0.048, 0.037) * (0.3 + 1.2 * fine) * slim * abs(turn) * smoothstep(0.98, 1.06, q) * smoothstep(1.4, 1.12, q);   // 가까운 입술의 깨진 모서리만 빛을 받는다
	float ends = smoothstep(0.0, 0.03, UV2.x) * smoothstep(1.0, 0.97, UV2.x);
	float al = max(hole * 0.98, rim * mix(0.6, 0.3, slim) * smoothstep(0.3, 0.62, r + fine * 0.35)) * ends * gain;
	ALBEDO = fx_space(c * ends * gain);
	ALPHA = clamp(al, 0.0, 0.98);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
