shader_type spatial;
// 정예·네임드·보스 발밑 오라(g1.3.25, 아트 규칙 3-4-1 「몸 주위 오라」). 바닥 판 하나, 더하기 섞기.
// #d8344c(적 공격 예고)와 헷갈리지 않게 잿불·금빛만 쓴다. 숨쉬듯 밝기가 오르내리고, 네임드는 룬 눈금 고리가 천천히 돈다.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float strength = 0.45;
uniform float glyphs = 0.0;
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME + seed * 1.7;
	float breathe = 0.78 + 0.22 * sin(t * 2.1);
	// 몸 둘레 옅은 빛(가운데 = 발밑은 몸에 가려지므로 바깥쪽으로 퍼지게)
	float glow = smoothstep(1.0, 0.3, r) * smoothstep(0.0, 0.35, r);
	// 바깥 고리(얇게, 마디마다 끊김 — 돌에 새긴 듯)
	float ring = smoothstep(0.05, 0.0, abs(r - 0.84)) * (0.55 + 0.45 * step(0.18, fract(a / 6.2831853 * 18.0 - t * 0.05)));
	// 룬 눈금(네임드·보스): 안쪽 고리에 짧은 획 10개가 바깥 고리와 반대로 돈다
	float seg = fract(a / 6.2831853 * 10.0 + t * 0.06);
	float tick = glyphs * step(abs(seg - 0.5), 0.1) * smoothstep(0.07, 0.0, abs(r - 0.66));
	float inner = glyphs * smoothstep(0.022, 0.0, abs(r - 0.74)) * 0.6;
	float v = glow * 0.32 * breathe + ring * 0.75 * breathe + tick * 0.9 + inner;
	ALBEDO = tint.rgb * v * strength;
}
