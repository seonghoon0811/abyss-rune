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

float grain(vec2 at) {
	return clamp((texture(noise_tex, at).g - 0.25) / 0.48, 0.0, 1.0);
}

// 전에는 무늬가 1m 단위라 한 뼘짜리 결정은 통째로 같은 밝기였다(분홍 플라스틱 조각). 결정 크기에 맞춰
// 속에 비스듬히 갈라진 면, 탁하고 맑은 곳, 빛을 받는 면과 등진 면을 나눈다(g1.3.929).
void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	vec2 at = dot(abs(UV), vec2(1.0)) > 0.0001 ? UV * 0.62 : vec2(lpos.x - lpos.z, lpos.y) * 2.2;   // 코드로 지은 결정은 펼친 자리가 없다
	vec2 deep = at + VIEW.xy * 0.10 + NORMAL.xy * 0.07;                      // 살갗보다 안쪽: 면이 꺾이면 결도 꺾인다
	float cloud = grain(deep * 0.42 + 0.13);
	float skin = grain(at * 1.35 + 0.51);
	float cut = (deep.x * 1.7 + deep.y * 1.1) * 1.4 + cloud * 2.2;
	float crack = smoothstep(0.86, 0.99, abs(fract(cut) * 2.0 - 1.0)) * smoothstep(0.30, 0.65, cloud);
	float facet = clamp(dot(NORMAL, normalize(vec3(-0.35, 0.80, 0.45))) * 0.6 + 0.4, 0.0, 1.0);
	float pulse = 0.88 + 0.12 * sin(TIME * 1.1 + lpos.y * 2.5 + lpos.x);
	ALBEDO = mix(body.rgb * 0.25, body.rgb * 1.5 + glow.rgb * 0.03, cloud * cloud * (0.35 + 0.65 * facet)) * (0.7 + 0.5 * skin);
	ROUGHNESS = 0.22 + 0.38 * skin;
	METALLIC = 0.0;
	SPECULAR = 0.55;
	EMISSION = glow.rgb * energy * (fres * 0.16 + crack * 0.34 + pow(cloud, 4.0) * facet * 0.20) * pulse;
}
