// 돌에 판 룬 자국(g1.3.553): 규칙은 rune_carve.gdshaderinc
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/rune_carve.gdshaderinc"

void vertex() {
	carve_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = carve(carve_at);
	ALBEDO = c.rgb * COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	EMISSION = glow.rgb * (0.4 + 0.6 * glow.rgb) * c.a * energy;
}
