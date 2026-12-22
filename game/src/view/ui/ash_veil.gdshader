shader_type canvas_item;
// 창 뒤 장막 「잿빛 판화」(UI·UX 기준서 v2, 시안 C — p05·o01·b03): 창을 열면 세상이 잿빛 판화로 가라앉는다.
// 색을 빼고(흑백·대비) 흐리게 · 빗금 두 겹(새김 판화) · 가장자리 먹 · 빛 웅덩이(작업 자리) 하나만 등불 빛.
// 창 틀은 없다 — 색은 빛에만(아트 규칙 0).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec2 pool = vec2(640.0, 450.0);       // 빛 웅덩이 가운데(화면 픽셀)
uniform vec2 pool_r = vec2(380.0, 300.0);     // 웅덩이 반지름(가로·세로)
uniform vec4 pool_col : source_color = vec4(1.0, 0.63, 0.27, 1.0);
uniform float pool_k = 0.42;                  // 웅덩이 빛 세기
uniform float ink = 0.8;                       // 가장자리 먹 세기
uniform float side_ink = 0.0;                  // 왼쪽 먹(메뉴처럼 글이 왼쪽에 모일 때)
uniform float hatch_k = 0.55;
uniform float fade = 1.0;                      // 여닫을 때 0 → 1

float lines(vec2 p, float ang, float step, float w) {
	vec2 d = vec2(cos(ang), sin(ang));
	float v = dot(p, d) / step;
	float f = abs(fract(v) - 0.5) * 2.0;     // 0 = 선 가운데
	return 1.0 - smoothstep(w, w + 0.18, 1.0 - f);
}

void fragment() {
	vec2 px = FRAGCOORD.xy;
	vec3 src = textureLod(screen_texture, SCREEN_UV, 1.6).rgb;
	float g = dot(src, vec3(0.299, 0.587, 0.114));
	g = clamp((g - 0.5) * 1.3 + 0.5, 0.0, 1.0) * 0.55;
	// 판화 빗금: 어두운 곳일수록 진하게(두 번째 겹은 더 어두운 곳에만)
	float h1 = lines(px, -0.61, 7.0, 0.62);
	float h2 = lines(px, 0.70, 9.0, 0.7);
	float dark = 1.0 - g;
	float hatch = 1.0 - hatch_k * (h1 * 0.9 * smoothstep(0.2, 0.7, dark) + h2 * 0.7 * smoothstep(0.45, 0.9, dark));
	vec3 col = vec3(g * hatch) * vec3(1.0, 0.985, 0.96);
	// 먹: 웅덩이에서 멀수록 어둡게
	vec2 q = (px - pool) / pool_r;
	float r = length(q);
	float m = smoothstep(0.55, 1.6, r);
	col *= 1.0 - ink * (0.45 + 0.5 * m);
	col *= 1.0 - side_ink * clamp(1.0 - px.x / (SCREEN_PIXEL_SIZE.x > 0.0 ? 0.45 / SCREEN_PIXEL_SIZE.x : 720.0), 0.0, 1.0);
	// 빛 웅덩이(screen 섞기)
	float lp = exp(-r * r * 2.2) * pool_k;
	col = 1.0 - (1.0 - col) * (1.0 - pool_col.rgb * lp);
	COLOR = vec4(mix(src, col, fade), 1.0);
}
