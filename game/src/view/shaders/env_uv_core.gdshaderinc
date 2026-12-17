// 환경 모델 UV 질감 재질 본문. env_uv.gdshader(보통) · env_occ_uv.gdshader(가림 처리)가 불러 씀. 값은 EnvKit이 모델의 StandardMaterial3D에서 옮긴다.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness = 0.92;
uniform float specular = 0.3;
uniform float normal_depth = 1.0;
uniform float saturation = 1.0;     // 사진 질감의 이끼·녹 색을 잿빛 세계에 맞춰 뺀다
// g1.3.79 건물 결 재질(EnvKit.MATS uvtex): 가림·거칠기 지도(ARM) + 아랫단 때. 사진 모델(나무·바위)은 arm_mix 0·grime 0이라 그대로.
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float arm_mix = 0.0;
#include "res://src/view/shaders/env_grime.gdshaderinc"

void vertex() {
	g_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	g_wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
#ifdef OCCLUDE
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
#endif
	vec4 c = texture(albedo_tex, UV) * albedo_color;
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.299, 0.587, 0.114))), c.rgb, saturation);
	// 꼭짓점 색 = 모델 굽기에서 넣은 가림 × 부품마다 색 차이(tools/assets/weather.py) — 꼭짓점 색 없는 모델은 흰색(1)
	ALBEDO = col * COLOR.rgb * grime_factor(dot(c.rgb, vec3(0.333)) / max(dot(albedo_color.rgb, vec3(0.333)), 0.05));
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	vec3 arm = texture(arm_tex, UV).rgb;
	ROUGHNESS = mix(roughness, arm.g, arm_mix);
	AO = mix(1.0, arm.r, arm_mix);
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = specular;
}
