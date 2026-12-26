// 흙먼지·김(그래픽 중·상): 그 자리의 흙빛과 불빛을 따른다. 본문은 fx_smoke.gdshaderinc.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#define FEEL_PLACE
#include "res://src/view/shaders/fx_smoke.gdshaderinc"
