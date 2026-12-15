// 낮은 돌(길가 돌·잔해·바닥 판 등, 플레이어를 가리지 않는 것)용 삼면 투영 — 잘라 내기가 없어 더 싸다.
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/env_tri_core.gdshaderinc"
