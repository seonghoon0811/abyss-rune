// 적 공격 예고(네임드·보스만 — 게임 규칙): 땅에 붙은 부채꼴. 가장자리 선 + 안쪽이 바깥으로 차오르다(fill)
// 가득 차는 순간이 타격. 색은 아트 규칙의 적 공격 전용 #d8344c.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float fill = 0.0;
uniform float fade = 1.0;
uniform vec4 color : source_color = vec4(0.847, 0.204, 0.298, 1.0);

void fragment() {
	float v = UV.y;     // 0 = 몸 쪽, 1 = 끝
	float u = UV.x;     // 0~1 각도
	float rim = smoothstep(0.94, 0.985, v) + smoothstep(0.03, 0.0, u) + smoothstep(0.97, 1.0, u);
	float inner = step(v, fill) * (0.22 + 0.35 * smoothstep(fill - 0.08, fill, v));
	float base = 0.07;
	ALBEDO = color.rgb * (clamp(rim, 0.0, 1.0) * 0.9 + inner + base) * fade;
}
