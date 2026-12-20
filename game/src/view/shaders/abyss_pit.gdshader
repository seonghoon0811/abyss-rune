shader_type spatial;
// 대심연 가장자리(g1.3.62): 땅이 끝나고 아래로 끝없이 꺼지는 구덩이를 납작한 원판 하나로 그린다.
// 가장자리 = 무너지는 흙빛 → 안쪽으로 갈수록 탁한 자줏빛(뒤틀린 룬 #9a5a86) 소용돌이 → 한가운데 칠흑.
// 깊이감: 고리(층)마다 시간에 따라 안쪽으로 빨려 드는 띠 + 비스듬히 도는 잡음 결 + 가운데로 갈수록 빛이 빠짐.
// 아트 규칙 0-4(뒤틀린 룬 = 탁한 자주), 0-5(해·하늘 없음). 적 공격색(#d8344c)은 쓰지 않는다.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;   // g1.3.94: 구덩이 속 소용돌이 — 잿빛 거리 안개에 묻히지 않게

uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform vec4 rim_color : source_color = vec4(0.16, 0.12, 0.11, 1.0);
uniform vec4 glow_color : source_color = vec4(0.6, 0.35, 0.56, 1.0);
uniform float glow = 1.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	float a = atan(q.y, q.x);
	// 안쪽으로 빨려 드는 나선 좌표(반지름 로그 + 각도)
	float lr = log(max(r, 0.02));
	vec2 sp = vec2(a / 6.2832 + lr * 0.35 + TIME * 0.012, lr * 0.9 + TIME * 0.05);
	float n1 = texture(noise_tex, sp * vec2(3.0, 1.2)).r;
	float n2 = texture(noise_tex, sp * vec2(7.0, 2.6) + vec2(0.37, 0.11)).g;
	float swirl = smoothstep(0.45, 0.85, n1 * 0.65 + n2 * 0.5);
	// 층(고리): 안쪽으로 내려가는 계단처럼 보이는 어두운 띠
	float rings = 0.5 + 0.5 * sin(lr * 14.0 + TIME * 0.6 + n1 * 2.0);
	float depth = smoothstep(0.98, 0.15, r);                 // 0 가장자리 → 1 가운데
	float lip = smoothstep(1.0, 0.86, r) * (1.0 - smoothstep(0.86, 0.62, r));   // 무너지는 가장자리 띠
	vec3 col = mix(rim_color.rgb, vec3(0.0), smoothstep(0.92, 0.55, r));
	// 자줏빛은 가장자리 안쪽 중간 깊이에서 가장 세고, 한가운데는 빛도 없는 칠흑
	float violet = (swirl * 0.8 + rings * 0.3) * smoothstep(0.99, 0.72, r) * smoothstep(0.05, 0.45, r);
	col += glow_color.rgb * violet * glow * 0.7;   // 고급 그래픽(빛 번짐·안개)에서 분홍빛으로 뜨지 않게 — 탁한 자주
	// 가장자리 바로 안쪽에서 올라오는 옅은 자줏빛 번짐(벼랑 아래에서 비치는 빛)
	col += glow_color.rgb * smoothstep(0.99, 0.9, r) * smoothstep(0.7, 0.9, r) * 0.18 * glow;
	col *= 1.0 - depth * 0.55;
	col = mix(col, vec3(0.0), smoothstep(0.32, 0.0, r));
	ALBEDO = col;
	ALPHA = smoothstep(1.0, 0.9, r) + lip * 0.0;
}
