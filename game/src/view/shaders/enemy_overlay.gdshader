// 적 덧그리기: 맞은 순간 번쩍(flash) + 커서가 올라간 적의 외곽 빛(hover). 둘 다 0이면 화면이 떼어 낸다.
// 외곽 빛은 차가운 잿빛 흰색(커서 집기 표시) — 적 공격 붉은색은 공격 예고에만.
// edge(g1.3.202): 어두운 땅에 묻히는 작은 몸·밤짐승의 늘 켜진 옅은 윤곽(종류마다 제 색, 주인공 테두리 0.5보다 약하게).
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform float flash = 0.0;
uniform float hover = 0.0;
uniform float edge = 0.0;
// 어두운 바닥에 선 큰 보스(482): 위를 보는 면에 얹는 옅은 빛. 카메라가 위에서 내려다보므로 몸이 바닥에서 떨어져 보인다.
uniform float edge_top = 0.0;
uniform vec4 edge_color : source_color = vec4(0.78, 0.7, 0.6, 1.0);
// 켜진 룬(g1.3.217, 기획서 17): 칠 차례가 온 적은 발에서 머리로 빛이 차오른다. rune = 차오른 높이 0~1(다 차면 친다), 음수면 꺼짐.
// 붉은색은 공격이 닿는 자리에만 쓰므로 여기는 등불의 흰 금빛.
uniform float rune = -1.0;
uniform float rune_power = 1.0;
uniform float base_y = 0.0;
uniform float body_h = 1.8;
varying float wy;
varying float up;

#include "res://src/view/shaders/add_space.gdshaderinc"
uniform vec4 flash_color : source_color = vec4(1.0, 0.86, 0.68, 1.0);
uniform vec4 rune_color : source_color = vec4(1.0, 0.8, 0.46, 1.0);
uniform vec4 hover_color : source_color = vec4(0.85, 0.82, 0.78, 1.0);

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float fe = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	vec3 c = flash_color.rgb * flash * (0.35 + 0.65 * f) + hover_color.rgb * hover * f * 0.9 + edge_color.rgb * (edge * fe + edge_top * smoothstep(0.1, 1.0, up));
	if (rune >= 0.0) {
		float h = (wy - base_y) / body_h;
		float below = 1.0 - smoothstep(rune - 0.04, rune + 0.04, h);
		float d = (h - rune) * 15.0;
		float line = exp(-d * d);
		float full = smoothstep(0.75, 1.0, rune);
		c += rune_color.rgb * rune_power * (line * 0.6 + below * (0.03 + (0.14 + 0.16 * full) * f));   // 온몸이 노란 그림자가 되지 않게 가는 띠와 테두리만(g1.3.478·480)
	}
	ALBEDO = add_space(c);
}
