shader_type spatial;
// 불(g1.3.78): 잿불·대장간·룬 금빛·뒤틀린 자줏빛 — 더하기로 빛나는 불. 공통 부분은 fire_common.gdshaderinc.
// 옛 판(g1.1.9~g1.3.77)은 Y축으로만 도는 판에 잡음으로 그린 불 모양이라 45° 위에서 보면 납작한 주황 삼각형이었다.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/fire_common.gdshaderinc"

void fragment() {
	vec3 col;
	if (halo > 0.5) {
		col = c_mid * halo_glow(UV) * gain;
	} else {
		float t = fire_temp(UV);
		col = ramp(t) * smoothstep(0.01, 0.12, t) * (0.6 + 2.6 * t) * gain;
	}
	ALBEDO = fx_space(col) * soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX);
	ALPHA = 1.0;
}
