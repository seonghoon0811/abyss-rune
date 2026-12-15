// 환경 모델(바위·나무·그루터기 등) — UV 질감 + 채도 조절. 가림 처리 없음(먼 것·낮은 것).
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/env_uv_core.gdshaderinc"
