// 적의 몸에서 튀는 조각(FoeFx): 마른 껍질·돌·결정·쇠판·나뭇결. 여러 개 묶음 하나로 그린다.
// 묶음 색 = 조각 색, 묶음 덧값 rgb = 스스로 내는 빛(식으면 0), a = 매끈함(0 돌 ~ 1 유리). 빛을 받아 둘레 불빛 색이 비친다.
shader_type spatial;
render_mode cull_back, shadows_disabled;

varying vec4 v_cus;
varying vec3 lp;

#include "res://src/view/shaders/hash.gdshaderinc"

void vertex() {
	v_cus = INSTANCE_CUSTOM;
	lp = VERTEX;
}

void fragment() {
	// 거친 조각은 면 안에 얼룩을 넣어 종이처럼 보이지 않게, 매끈한 조각은 고른 유리
	float g = hash21(floor(lp.xy * 9.0) + floor(lp.z * 9.0) * 7.0);
	ALBEDO = COLOR.rgb * mix(0.65 + 0.6 * g, 1.0, v_cus.a);
	ROUGHNESS = mix(0.95, 0.12, v_cus.a);
	SPECULAR = mix(0.2, 0.8, v_cus.a);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = v_cus.rgb * mix(1.0, 0.35 + fres * 1.6, v_cus.a);
}
