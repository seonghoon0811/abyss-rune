// 환경 모델 UV 질감 재질 본문. env_uv.gdshader(보통) · env_occ_uv.gdshader(가림 처리)가 불러 씀. 값은 EnvKit이 모델의 StandardMaterial3D에서 옮긴다.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness = 0.92;
uniform float specular = 0.3;
uniform float normal_depth = 1.0;
uniform float saturation = 1.0;     // 사진 질감의 이끼·녹 색을 잿빛 세계에 맞춰 뺀다

void fragment() {
#ifdef OCCLUDE
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
#endif
	vec4 c = texture(albedo_tex, UV) * albedo_color;
	ALBEDO = mix(vec3(dot(c.rgb, vec3(0.299, 0.587, 0.114))), c.rgb, saturation);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
