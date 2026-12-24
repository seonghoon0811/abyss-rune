// 땅에 새겨지는 룬 — 룬 해방 모으기·폭발 자리, 직업 장판, 귀환문. 원·고리·글자를 그리지 않는다:
// 게임의 룬 돌을 땅에 눌러 찍은 자국(assets/fx/rune_press.png)이 갈라진 땅에 파이고, 홈 바닥에만 불이 남는다.
// reveal = 홈이 이어 켜지는 양(0 → 1), heat 1 = 막 새겨져 흰빛에 가까운 금빛 → 0 = 식은 잿불, fade로 사라짐.
// 색은 잿불·호박·금빛만(붉은 #d8344c는 적 공격 전용). ground_glyph.gdshader와 같은 이름의 값(heat·fade·reveal·scorch·rune·hot)을 받는다.
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float reveal = 1.0;
uniform float scorch = 0.75;
uniform float rune = 1.0;
uniform float seed = 0.0;
uniform vec2 cell = vec2(0.0);          // rune_press 칸(4×3): 기본 = 폭발
uniform vec4 hot : source_color = vec4(1.0, 0.55, 0.18, 1.0);
uniform vec4 white : source_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform sampler2D press : filter_linear_mipmap, repeat_disable;

// 정수 해시 — 내장 그래픽(Intel·ANGLE)에서도 같은 값(g1.3.37 교훈)
#include "res://src/view/shaders/hash.gdshaderinc"

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 s = vec2(floor(seed * 97.0), 0.0);
	return mix(mix(hash21(i + s), hash21(i + s + vec2(1, 0)), u.x), mix(hash21(i + s + vec2(0, 1)), hash21(i + s + vec2(1, 1)), u.x), u.y);
}

vec4 at(vec2 uv) {
	return texture(press, (clamp(uv, 0.004, 0.996) + cell) / vec2(4.0, 3.0));
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	float n = vnoise(UV * 7.0) * 0.6 + vnoise(UV * 19.0) * 0.4;
	float fine = vnoise(UV * 52.0);
	// 땅이 터지며 새겨진 것이라 가장자리가 흔들린다
	vec2 uv = UV + (vec2(n, vnoise(UV * 7.0 + 31.0)) - 0.5) * 0.045;
	vec4 p = at(uv);
	float e = 1.6 / 256.0;
	vec4 px = at(uv + vec2(e, 0.0));
	vec4 py = at(uv + vec2(0.0, e));
	vec2 hill = vec2(px.a * px.b - p.a * p.b, py.a * py.b - p.a * p.b);
	float body = smoothstep(0.25, 0.7, p.b + (n - 0.5) * 0.5);
	float on = smoothstep(p.g - 0.2, p.g + 0.02, reveal * 1.05);
	float h = clamp(heat, 0.0, 1.0);
	// 홈 속 불: 자리마다 타는 정도가 다르고, 식으면 깊은 곳에만 남는다
	float pit = smoothstep(0.35, 0.75, textureLod(press, (clamp(uv, 0.06, 0.94) + cell) / vec2(4.0, 3.0), 4.0).r);   // 핵 자리: 딱지로 덮이고 틈에서만 샌다
	float split = smoothstep(0.09, 0.0, abs(vnoise(UV * 23.0 + n * 3.0) - 0.5));
	float fire = p.r * mix(1.0, split * 0.8, pit) * on * (0.5 + 0.85 * n) * (0.45 + 0.55 * h) * rune;
	vec3 deep = hot.rgb * vec3(0.42, 0.16, 0.07);
	vec3 lit = mix(deep, hot.rgb * 1.5, smoothstep(0.18, 0.6, fire));
	lit = mix(lit, white.rgb * 2.6, smoothstep(0.75, 1.15, fire) * h);
	ALBEDO = vec3(0.024, 0.020, 0.018) * (0.6 + fine);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(hill.x, 0.0, hill.y) * 3.0, 0.0)).xyz);
	EMISSION = lit * smoothstep(0.05, 0.32, fire) * fade;
	// 둘레로 번진 그을음은 결을 따라 끊기고, 원 테를 남기지 않는다
	float soot = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.7) * 0.35 * on;
	ALPHA = clamp(max(max(body * on * (0.35 + 0.6 * scorch), soot * scorch), smoothstep(0.1, 0.4, fire)), 0.0, 1.0) * fade;
}
