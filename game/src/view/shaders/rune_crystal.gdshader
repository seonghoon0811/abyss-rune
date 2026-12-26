// 룬이 스며든 결정(g1.3.59, 아트 규칙 0-6 「자연 발광 — 청록·보라·청백·금」).
// 통째로 빛나는 단색 덩어리(첫 시범 캡처: 평평한 청록 판처럼 보임)가 아니라
// 어두운 유리 몸 + 빛을 받는 매끈한 반사 + 모서리(프레넬)·안쪽 결(잡음)·밑동(땅에서 올라오는 빛)만 은은하게 빛난다.
shader_type spatial;
render_mode cull_back;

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
	// (12-23) 낮은 결정은 면마다 같은 청록으로 빛나 오려 붙인 색종이로 보였다 → 면의 방향마다 밝기가 다르고, 빛은 몸 안쪽 깊은 데와
	// 모서리에만 남는다. 몸은 불빛을 받아 비친다.
	vec3 fn = floor(normalize(cross(dFdx(lpos), dFdy(lpos))) * 3.5 + 0.5);
	float face = fract(sin(dot(fn, vec3(12.99, 78.23, 37.72))) * 437.58);
	float deep = pow(ndv, 2.5) * smoothstep(0.35, 0.9, texture(noise_tex, uv * 2.3).g + base * 0.25);
	ALBEDO = mix(body.rgb, vec3(dot(body.rgb, vec3(0.333))), 0.35) * (1.4 + face * 3.4);
	ROUGHNESS = 0.08 + 0.3 * smoothstep(0.4, 0.8, n);
	METALLIC = 0.0;
	SPECULAR = 0.8;
	EMISSION = glow.rgb * energy * (fres * 0.2 + veins * 0.05 + deep * 0.12 + base * 0.03) * (0.12 + 0.88 * face * face) * (0.3 + 0.7 * smoothstep(0.15, 1.1, lpos.y)) * pulse;
}
