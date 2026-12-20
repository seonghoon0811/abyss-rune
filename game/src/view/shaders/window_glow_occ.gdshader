// 불 켜진 창(g1.3.90)의 가림 처리 사본: 큰 건물·담 앞에 서면 둘레 면과 함께 디더로 뚫린다(EnvKit.occ_variant)
shader_type spatial;
render_mode cull_back;
#define WINDOW_OCC
#include "res://src/view/shaders/occlude.gdshaderinc"
#include "res://src/view/shaders/window_glow_core.gdshaderinc"
