// 몸에 박힌 룬 결정(g1.3.65) — 배경 빛 결정(rune_crystal.gdshader, g1.3.59)과 같은 셰이더, 양면만 다름.
// 룬이 스며든 결정(g1.3.59, 아트 규칙 0-6 「자연 발광 — 청록·보라·청백·금」).
// 통째로 빛나는 단색 덩어리(첫 시범 캡처: 평평한 청록 판처럼 보임)가 아니라
// 어두운 유리 몸 + 빛을 받는 매끈한 반사 + 모서리(프레넬)·안쪽 결(잡음)·밑동(땅에서 올라오는 빛)만 은은하게 빛난다.
shader_type spatial;
render_mode cull_disabled;   // 몸에 박힌 결정(코드로 지은 것)은 감는 방향을 따지지 않게

uniform vec4 body : source_color = vec4(0.025, 0.075, 0.085, 1.0);
uniform vec4 glow : source_color = vec4(0.3, 0.95, 0.88, 1.0);
uniform float energy = 1.0;
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(abs(1.0 - ndv), 3.0);
	// 안쪽 결: 보는 방향으로 조금 밀린 잡음(깊이가 있어 보이게) — 천천히 흐름
	vec2 uv = lpos.xz * 0.7 + vec2(lpos.y * 0.45, lpos.y * 0.2) + VIEW.xy * 0.06;
	float n = texture(noise_tex, uv + vec2(TIME * 0.006, 0.0)).g;
	float veins = smoothstep(0.58, 0.82, n);
	float base = smoothstep(1.1, 0.0, lpos.y);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.1 + lpos.y * 2.5 + lpos.x);
	ALBEDO = body.rgb;
	// 매끈한 거울 면(거칠기 0.1)이면 각진 조각의 한 면이 통째로 하얀 판이 된다 → 결대로 거칠게(g1.3.604)
	ROUGHNESS = 0.36 + 0.24 * n;
	METALLIC = 0.0;
	SPECULAR = 0.45;
	EMISSION = glow.rgb * energy * (fres * 0.7 + veins * 0.3 + base * 0.18) * pulse;
}
