// 흐르는 불의 겉면(회오리·뿜는 불·달리는 벽·운석 꼬리): 메시 겉을 따라 가늘고 긴 불 가닥이 감겨 흐르고 끝으로 갈수록 갈가리 찢어진다.
// 뿌연 덩어리가 아니라 뜨거운 가닥과 빈 틈이 갈리게 한다(참고작 불줄기·회오리를 끊어 본 결과). 여러 겹을 크기·돌기·씨를 달리해 겹쳐 쓴다.
// UV.x = 둘레(이음매 없음), UV.y = 뿌리 0 → 끝 1.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;   // (옛 자리 — 안 씀)
uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float spin = 1.6;    // 둘레를 도는 빠르기(바퀴/초)
uniform float twist = 0.25;  // 뿌리에서 끝까지 감기는 바퀴
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.0;
uniform float flow = 0.75;   // 끝으로 흐르는 빠르기(길이/초)
uniform float sway = 0.22;   // 휘청임
uniform float lumps = 0.16;  // 겉이 울퉁불퉁한 정도
uniform float thin = 0.0;    // 클수록 성기다(바깥 겹)
uniform float fine = 1.0;    // 가닥 굵기(클수록 가늚)
uniform float seed = 0.0;
uniform float edge = 0.0;   // 1 = 벽의 양옆 끝이 찢겨 사라진다(둥글게 이어지지 않는 겉)
uniform float base = 0.0;   // 땅에 붙은 밑동을 빽빽하게(벽) — 발톱처럼 갈라져 뜨지 않게
uniform float heat = 1.0;    // 심의 뜨거움(겉 겹은 낮게)
uniform float ink = 0.0;     // 1 = 빛을 삼키는 검은 가닥(암흑 각인)
uniform float rag = 0.0;     // 보는 쪽 옆 가장자리가 찢긴다(곧은 관으로 읽히지 않게)
uniform float tear = 0.45;   // 이 몫부터 끝이 찢긴다
uniform vec3 tint = vec3(1.0, 0.5, 0.13);
varying float v_f;

void vertex() {
	float h = UV.y;
	float a = clock * 2.3;
	float l = textureLod(noise3, vec3(UV.x - clock * spin * 0.5, h * 0.7 - clock * flow * 0.5, seed + 0.2), 0.0).r - 0.5;
	VERTEX.xz *= 1.0 + l * lumps * 4.0 * h;
	VERTEX.xz += vec2(sin(a + h * 3.1), cos(a * 0.8 + h * 2.4)) * sway * h * h;   // 위로 갈수록 크게 휘청인다
	VERTEX.xz *= mix(0.2, 1.0, grow);
	VERTEX.y *= grow;
}

void fragment() {
	float h = UV.y;
	float u = UV.x + h * twist - clock * spin;
	float s = h - clock * flow;
	float bend = textureLod(noise3, vec3(u, s * 0.9, seed), 0.0).g - 0.5;
	float w = u + bend * 0.16;
	float k = floor(2.0 * fine + 0.5);
	float n1 = textureLod(noise3, vec3(w * max(k * 0.5, 1.0), s * 0.55, seed + 0.13), 0.0).r;
	float n2 = textureLod(noise3, vec3(w * k * 2.0, s * 1.0, seed + 0.41), 0.0).r;
	float n3 = textureLod(noise3, vec3(w * k * 5.0, s * 2.1, seed + 0.77), 0.0).g;
	float n = n1 * 0.42 + n2 * 0.34 + n3 * 0.24;
	float strand = pow(clamp(1.0 - abs(n2 * 0.55 + n3 * 0.45 - 0.5) * 2.2, 0.0, 1.0), 7.0);
	float tip = smoothstep(tear, 1.0, h);
	float eat = 0.4 + thin + 0.42 * tip * tip + (1.0 - smoothstep(0.0, 0.05, h)) * 0.4 * (1.0 - step(0.01, base)) - base * exp(-h * 3.2) + (1.0 - clamp(gain, 0.0, 1.0)) * 0.5;
	eat += edge * smoothstep(0.6, 1.0, abs(UV.x * 2.0 - 1.0)) * 0.55;
	// 벽: 어디나 같은 높이로 꽉 차면 노란 판으로 읽힌다 → 자리마다 높이가 다른 불길 사이로 어두운 틈이 벌어지게
	float gap = textureLod(noise3, vec3(UV.x * 1.9 + seed, clock * 0.4, seed + 0.6), 0.0).r;
	eat += edge * smoothstep(0.4, 0.68, gap) * (0.16 + 0.75 * h);
	float slant = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	eat += rag * slant * slant;
	float left = smoothstep(eat - 0.01, eat + 0.05, n);
	float deepin = smoothstep(eat + 0.02, eat + 0.26, n);
	float hot = heat * (1.0 - 0.75 * h);
	float t = deepin * (0.2 + 0.5 * hot) * (0.55 + 0.9 * n3) + strand * (0.1 + 0.34 * hot);
	vec3 deep = tint * tint * vec3(0.8, 0.42, 0.35);
	vec3 white = mix(tint, vec3(1.0, 0.93, 0.78), 0.55);
	vec3 c = deep * (0.35 + 0.9 * n2);
	c = mix(c, tint * vec3(1.25, 0.95, 0.8), smoothstep(0.12, 0.46, t));
	c = mix(c, tint * 1.2 + white * 0.7, smoothstep(0.48, 0.82, t));
	c = mix(c, white * 2.6, smoothstep(0.85, 1.35, t));
	c = mix(c, tint * tint * 0.03 + tint * pow(abs(strand), 3.0) * 0.3 * (1.0 - h * 0.6), ink);
	float web = strand * smoothstep(eat - 0.2, eat - 0.02, n) * 0.7;
	float on = max(left, web);
	ALBEDO = fx_space(c * on);
	ALPHA = clamp(left * mix(0.62, 0.95, ink) + web * 0.2, 0.0, mix(0.85, 0.97, ink));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;
#endif
}
