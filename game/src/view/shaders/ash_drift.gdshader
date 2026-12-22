// 쓸려 쌓인 재(g1.3.200): 모델의 높이로 두께를 읽어 얇은 가장자리는 바닥에 스민다(또렷한 테두리가 있으면 납작한 돌로 읽혔다).
shader_type spatial;
render_mode cull_back, depth_draw_never;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;   // 공용 자리(안 씀 — 결이 줄무늬라 재가 빗살처럼 보였다)
uniform float energy = 1.0;
uniform vec3 body : source_color = vec3(0.5, 0.49, 0.48);

varying vec3 wpos;
varying float thick;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	thick = wpos.y;   // 모델 좌표는 압축(양자화)돼 있어 세계 높이로 읽는다(깔리는 곳은 모두 높이 0인 바닥)
}

#include "res://src/view/shaders/hash.gdshaderinc"

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float big = vnoise(wpos.xz * 2.3) * 0.65 + vnoise(wpos.xz * 5.1) * 0.35;
	float grain = vnoise(wpos.xz * 17.0) * 0.5 + vnoise(wpos.xz * 41.0) * 0.5;
	ALPHA = smoothstep(0.03, 0.11, thick + (big - 0.5) * 0.12 + (grain - 0.5) * 0.05) * 0.94;
	ALBEDO = body * mix(0.72, 1.08, grain) * mix(0.85, 1.05, big);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
