// 깨진 유리와 병(g1.3.956): 가운데는 비치고, 깨진 모서리와 비스듬히 본 쪽만 희게 선다. 고른 잿빛 세모는 색종이로 보였다.
// UV2 = 세모의 무게중심 좌표 둘(셋째는 1에서 뺀 값). 병처럼 모서리가 없는 것은 edge = 0
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://src/view/shaders/tumble.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.50, 0.60, 0.58);
uniform float edge = 1.0;
uniform float body = 0.20;

varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX = tumbled(VERTEX, INSTANCE_CUSTOM.x);
	NORMAL = tumbled(NORMAL, INSTANCE_CUSTOM.x);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.5);
	float near = min(min(UV2.x, UV2.y), 1.0 - UV2.x - UV2.y);
	float width = 0.035 + 0.05 * texture(noise_tex, at.xz * 1.7).r;
	float lit = smoothstep(0.44, 0.60, texture(noise_tex, at.xz * 1.1 + at.y * 0.7 + 0.3).g);   // 모서리는 빛을 받는 토막만 선다
	float cut = edge * (1.0 - smoothstep(0.0, width, near)) * lit;
	float smear = smoothstep(0.45, 0.62, texture(noise_tex, at.xz * 0.9 + at.y).g);   // 묻은 때
	ALBEDO = mix(tint * mix(0.75, 0.35, smear), vec3(0.82, 0.88, 0.86), max(cut, rim * 0.6));
	ALPHA = clamp(body + (0.34 * smear + 0.22 * smoothstep(0.02, 0.26, near)) * edge + 0.5 * cut + 0.45 * rim, 0.0, 0.95);
	ROUGHNESS = 0.08 + 0.4 * smear;
	SPECULAR = 0.8;
}
