// 환경 모델의 무늬 없는 색 재질(감실 안 어둠·초·룬 홈 등) + 가림 처리(g1.3.12).
// 질감 있는 재질만 가림 처리 사본이 있어서, 기둥 뒤에 서면 색 재질 조각(예: 감실 어둠 판)이 구멍 속에 그대로 남아
// 주인공을 가렸다. EnvKit.occ_variant가 StandardMaterial3D의 색·거칠기·빛남을 옮겨 쓴다.
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/occlude.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

void fragment() {
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
	ALBEDO = albedo_color.rgb * COLOR.rgb;   // g1.3.79: 꼭짓점 색(가림)
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	EMISSION = emission_color * emission_energy;
}
