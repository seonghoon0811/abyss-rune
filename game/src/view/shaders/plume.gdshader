// 깃털과 화살 깃(g1.3.956): 깃대에서 비스듬히 뻗은 잔가지와 벌어진 틈이 있는 한 장. 상자와 접힌 마름모로 두었더니 판자 조각으로 보였다.
// UV.x = 0.5가 깃대, 0과 1이 가장자리 · UV.y = 0 밑동에서 1 끝까지
shader_type spatial;
render_mode cull_disabled;
#include "res://src/view/shaders/tumble.gdshaderinc"

uniform vec3 tone : source_color = vec3(0.17, 0.17, 0.20);
uniform vec3 tip : source_color = vec3(0.10, 0.10, 0.12);
uniform vec3 quill : source_color = vec3(0.42, 0.36, 0.28);
uniform float bare = 0.18;      // 밑동에서 깃가지가 없는 길이
uniform float barbs = 46.0;     // 길이에 든 잔가지 수
uniform float sheen = 0.4;

void vertex() {
	VERTEX = tumbled(VERTEX, INSTANCE_CUSTOM.x);
	NORMAL = tumbled(NORMAL, INSTANCE_CUSTOM.x);
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float side = abs(x);
	float along = UV.y - side * 0.20;                       // 잔가지는 끝 쪽으로 누워 뻗는다
	float cell = along * barbs;
	float torn = fract(sin(floor(cell / 3.0) * 12.9898 + step(0.0, x) * 78.233) * 43758.5453);
	float wide = smoothstep(bare - 0.10, bare + 0.18, along) * (1.0 - smoothstep(0.62, 1.0, UV.y) * 0.92) * (0.72 + 0.28 * torn);
	float gap = step(0.6, torn) * step(0.45, fract(cell / 3.0)) * step(0.22 + 0.5 * fract(torn * 7.0), side);
	float shaft = step(side, mix(0.10, 0.03, UV.y));
	float vane = step(side, wide) * (1.0 - step(0.5, gap));
	ALPHA = max(vane, shaft);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float fine = 1.0 - clamp(fwidth(cell) * 1.2, 0.0, 1.0);
	float ridge = mix(0.5, abs(fract(cell) - 0.5) * 2.0, fine);
	vec3 c = mix(tone, tip, smoothstep(0.45, 0.95, UV.y) * 0.8) * (0.62 + 0.6 * ridge) * (0.8 + 0.4 * torn);
	ALBEDO = mix(c, quill, shaft);
	ROUGHNESS = mix(0.85, 0.45, sheen);
	SPECULAR = 0.3 * sheen;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
