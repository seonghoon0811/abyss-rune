// 벽·건물·폐허 돌(삼면 투영) + 가림 처리: 플레이어를 가리는 면은 플레이어 둘레가 디더로 옅어진다.
shader_type spatial;
render_mode cull_back;
#define OCCLUDE
#include "res://src/view/shaders/occlude.gdshaderinc"
#include "res://src/view/shaders/env_tri_core.gdshaderinc"
