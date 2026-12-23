// 버섯 숲의 버섯(시안 g01, tools/assets/shroom_kit.py · shroom_tex.py). 살은 어두운 갈회색이고 빛은 아랫면 주름,
// 얇은 갓 가장자리, 살 틈에서만 새어 나온다. 빛 자국 = arm_tex.b, 버섯마다 다른 몫 = 꼭짓점 색(R 가림 · G 밝기 · B 빛).
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec4 glow : source_color = vec4(0.35, 0.95, 0.85, 1.0);
uniform float energy = 1.0;
uniform float wash = 0.0;          // 온 살에 도는 여린 빛(작은 버섯은 살이 얇아 다 비친다 · 대는 갓 아래 빛을 받는다)
uniform float fill = 0.0;          // 굴 안에 퍼진 여린 빛을 살이 받는 몫(등불 밖에서도 살결이 읽히게)
uniform float depth = 1.0;
uniform float see_through = 0.0;   // 1 = 주인공을 가리면 둘레를 뚫는다(큰 버섯)
#include "res://src/view/shaders/occlude.gdshaderinc"

varying float beat;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	beat = 0.86 + 0.14 * sin(TIME * 0.8 + at.x * 1.7 + at.z * 2.3);   // 무리마다 다른 박자로 여리게 숨 쉰다
}

void fragment() {
	if (see_through > 0.5) {
		occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
	}
	vec3 c = texture(albedo_tex, UV).rgb * tint * COLOR.g;
	vec3 arm = texture(arm_tex, UV).rgb;
	ALBEDO = c * COLOR.r;
	ROUGHNESS = arm.g;
	SPECULAR = 0.35;
	AO = arm.r * COLOR.r;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = depth;
	EMISSION = glow.rgb * energy * beat * COLOR.b * (arm.b + wash * (0.4 + 1.6 * c.g))
		+ c * vec3(0.8, 1.0, 1.0) * COLOR.r * arm.r * fill;
}
