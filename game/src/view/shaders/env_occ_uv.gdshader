// 환경 모델(나무·큰 바위·폐허 조각 등 키 큰 것) — UV 질감 + 가림 처리.
shader_type spatial;
render_mode cull_back;
#define OCCLUDE
#include "res://src/view/shaders/occlude.gdshaderinc"
#include "res://src/view/shaders/env_uv_core.gdshaderinc"
