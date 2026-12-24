// 날아가거나 땅에 선 진짜 무기(방패·도끼): 손에 든 것과 같은 모델·질감. 나타날 때 불티에서 뭉치고, 끝나면 타서 흩어진다.
shader_type spatial;
render_mode cull_disabled;

#include "res://src/view/shaders/hero_gap.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_glow : source_color, hint_default_black, filter_linear_mipmap;
uniform float metal = 0.6;
uniform float rough = 0.55;
uniform float heat = 1.0;
uniform float melt : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float lit = 1.0;
uniform float open = 0.0;
varying vec3 v_m;

void vertex() {
	v_m = VERTEX;
}

void fragment() {
	// 주인공 앞(카메라 쪽)을 막아선 판은 몸 둘레만 성기게 뚫어 주인공이 보이게
	if (VERTEX.z > (VIEW_MATRIX * vec4(player_pos, 1.0)).z + 0.2) {
		float veil = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (hero_gap(VERTEX, VIEW_MATRIX, 0.12) < veil) {
			discard;
		}
	}
	float n = textureLod(noise3, v_m * 1.6 + seed, 0.0).r * 0.7 + textureLod(noise3, v_m * 5.0 + seed, 0.0).g * 0.3;
	float gone = max(melt, open) * 1.25 - 0.12 - n * 0.95;
	if (max(melt, open) > 0.0 && gone > 0.0) {
		discard;
	}
	ALBEDO = texture(tex_albedo, UV).rgb;
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = texture(tex_normal, UV).rgb;
	float edge = smoothstep(-0.16, 0.0, gone) * step(0.001, max(melt, open));
	vec3 g = texture(tex_glow, UV).rgb;
	EMISSION = g * (1.2 + 1.6 * heat) * lit + vec3(2.2, 0.55, 0.07) * edge * (0.4 + n);
}
