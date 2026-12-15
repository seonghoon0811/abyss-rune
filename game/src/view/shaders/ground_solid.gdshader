// 바닥 안쪽 조각(네 꼭짓점 모두 안쪽): 잘라 내기 없음 → 깊이 먼저 검사가 되어 겹쳐 그리는 비용이 준다.
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/ground_core.gdshaderinc"
