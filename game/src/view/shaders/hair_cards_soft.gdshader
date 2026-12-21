// 판(카드) 머리카락 — 부드러운 가장자리 덧그림(상 단계만, hair_cards 의 next_pass).
// 본 판이 버린 옅은 덮임(alpha_cut 아래)만 반투명으로 섞어 가닥 끝이 톱니 없이 흐려지게. 깊이는 안 쓴다(본 판 깊이로 가려짐).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
uniform float soft_gain : hint_range(0.0, 2.0) = 1.0;

#include "res://src/view/shaders/hair_cards.gdshaderinc"

void fragment() {
	vec3 d; float tip; float seed;
	ALBEDO = hair_surface(UV, NORMAL, TANGENT, BINORMAL, d, tip, seed);
	v_dir = d;
	v_tip = tip;
	v_seed = seed;
	float a = hair_coverage(UV);
	// 본 판이 이미 그린 곳(a ≥ alpha_cut)은 겹쳐 그리지 않는다 — 두 번 그리면 가운데가 진해진다
	ALPHA = a < alpha_cut ? clamp(a * soft_gain, 0.0, 1.0) : 0.0;
	ROUGHNESS = hair_roughness;
	SPECULAR = 0.3;
}

void light() {
	hair_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, v_dir, v_tip, v_seed, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
