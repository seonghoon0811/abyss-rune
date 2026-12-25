// 돌에 판 룬 자국 + 가림 처리(성벽·망루에 새긴 글자가 주인공 앞에서 벽과 함께 뚫리게)
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/occlude.gdshaderinc"
#include "res://src/view/shaders/rune_carve.gdshaderinc"

void vertex() {
	carve_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
	vec4 c = carve(carve_at);
	ALBEDO = c.rgb * COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	EMISSION = glow.rgb * (0.4 + 0.6 * glow.rgb) * c.a * energy;
}
