// 판(카드) 머리카락 — 불투명 판(가위 알파): 깊이·그림자를 쓰는 본 판. 모든 그래픽 단계에서 그린다.
// 덮임이 alpha_cut 보다 옅은 곳은 버린다 → 가장자리는 hair_cards_soft 가 상 단계에서 부드럽게 덧그린다.
// 공용 계산은 hair_cards.gdshaderinc(두 겹 윤기·감싼 확산).
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

#include "res://src/view/shaders/hair_cards.gdshaderinc"

void fragment() {
	vec3 d; float tip; float seed;
	ALBEDO = hair_surface(UV, NORMAL, TANGENT, BINORMAL, d, tip, seed);
	v_dir = d;
	v_tip = tip;
	v_seed = seed;
	ALPHA = hair_coverage(UV);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = hair_roughness;
	SPECULAR = 0.3;
}

void light() {
	hair_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, v_dir, v_tip, v_seed, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
