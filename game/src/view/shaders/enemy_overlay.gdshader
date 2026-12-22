// 적 덧그리기: 맞은 순간 번쩍(flash) + 커서가 올라간 적의 외곽 빛(hover). 둘 다 0이면 화면이 떼어 낸다.
// 외곽 빛은 차가운 잿빛 흰색(커서 집기 표시) — 적 공격 붉은색은 공격 예고에만.
// edge(g1.3.202): 어두운 땅에 묻히는 작은 몸·밤짐승의 늘 켜진 옅은 윤곽(종류마다 제 색, 주인공 테두리 0.5보다 약하게).
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform float flash = 0.0;
uniform float hover = 0.0;
uniform float edge = 0.0;
uniform vec4 edge_color : source_color = vec4(0.78, 0.7, 0.6, 1.0);

#include "res://src/view/shaders/add_space.gdshaderinc"
uniform vec4 flash_color : source_color = vec4(1.0, 0.86, 0.68, 1.0);
uniform vec4 hover_color : source_color = vec4(0.85, 0.82, 0.78, 1.0);

#include "res://src/view/shaders/seep.gdshaderinc"
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float fe = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	ALBEDO = add_space(flash_color.rgb * flash * (0.35 + 0.65 * f) + hover_color.rgb * hover * f * 0.95 * seep(at - NODE_POSITION_WORLD, TIME) + edge_color.rgb * edge * fe);
}
