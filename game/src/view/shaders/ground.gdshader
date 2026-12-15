// 바닥 가장자리 조각: 꼭짓점 색 R(안쪽 정도) + 잡음으로 잘라 낸다(discard). 본문은 ground_core.gdshaderinc.
// discard가 있는 셰이더는 깊이 먼저 검사(early-z)가 안 돼서, 가장자리 칸에만 쓴다.
shader_type spatial;
render_mode cull_back;
#define GROUND_EDGE
#include "res://src/view/shaders/ground_core.gdshaderinc"
