// 주인공 외곽 테두리 빛(아트 규칙 2: 플레이어 = 화면 명도 1순위, 잿불 흰빛 외곽 + 작은 빛무리).
// 몸 위에 한 번 더 그리는 덧그리기(material_overlay): 화면과 비스듬한 면(외곽)일수록 더해지는 빛.
// 어두운 배경·디더 구멍 속에서도 실루엣이 먼저 읽히게 한다. 그림자·깊이 쓰기 없음.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;   // 보이는 화소 표시: behind.gdshader가 여기엔 안 그린다

uniform vec4 rim_color : source_color = vec4(1.0, 0.87, 0.7, 1.0);
uniform float rim_power = 2.6;
uniform float rim_strength = 0.5;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float f = pow(1.0 - facing, rim_power) * smoothstep(0.03, 0.22, facing);   // 거의 옆으로 선 얇은 면(칼날)은 하얀 점선이 된다(g1.3.562)
	ALBEDO = add_space(rim_color.rgb * f * rim_strength);
}
