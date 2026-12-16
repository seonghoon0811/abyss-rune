// 충격파 일렁임(g1.3.56 이펙트 기준 — 재료 '공기 일그러짐'): 땅과 나란한 고리 판이 커지며 뒤 화면을 바깥으로 밀어 비튼다.
// 빛·색을 더하지 않는다 — 공기가 휘는 것만. UV.x = 고리 따라, UV.y = 안 0 → 바깥 1.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.02;    // 화면 비율
uniform float width = 0.5;        // 고리 두께(0~1, UV.y 기준)
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.6, 0.0);

void fragment() {
	float y = UV.y;
	float prof = smoothstep(1.0 - width, 1.0 - width * 0.45, y) * smoothstep(1.0, 0.86, y);
	// 화면에서 바깥 방향: 판의 법선 보정 대신 고리 둘레 각도를 화면 축에 그대로 씀(쿼터뷰라 납작한 타원 — 충분)
	float a = UV.x * 6.2831853;
	vec2 dir = vec2(cos(a), sin(a) * 0.6);
	vec2 uv = SCREEN_UV - dir * prof * strength;
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;
	ALBEDO = col + tint.rgb * tint.a * prof;
	ALPHA = step(0.001, prof);
}
