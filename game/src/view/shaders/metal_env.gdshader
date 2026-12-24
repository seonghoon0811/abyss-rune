shader_type spatial;
// 쇠붙이 하늘 반사(덧칠 한 번, next_pass). 화면 전체가 하늘 반사 지도를 읽으면(Environment 반사) 모든 땅·벽 점이
// 큐브맵을 한 번씩 더 읽는다(소프트웨어 측정 +20%). 쇠는 주인공 흉갑·방패 테·대검 날뿐이라, 그 점에서만
// 하늘을 식으로 계산해 더한다: 위 차가운 잿빛 → 지평선 조금 밝게 → 아래 흙빛 어둠(잿빛 세계, 해 없음).
// 거칠수록 하늘 평균색으로 흐리고, 프레넬(슐릭)로 비스듬한 면이 더 비친다. 바탕 재질과 같은 정점이라 같은 깊이에 겹친다.
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_back, fog_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap, repeat_enable;  // g = 거칠기, b = 금속(glTF)
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float metallic = 0.85;
uniform float roughness = 0.45;
uniform vec3 sky_top : source_color = vec3(0.16, 0.17, 0.2);
uniform vec3 sky_horizon : source_color = vec3(0.3, 0.29, 0.28);
uniform vec3 ground_horizon : source_color = vec3(0.22, 0.2, 0.18);
uniform vec3 ground_bottom : source_color = vec3(0.06, 0.055, 0.05);
uniform float strength = 1.0;

#include "res://src/view/shaders/add_space.gdshaderinc"

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	vec4 mr = texture(mr_tex, UV);
	float rough = clamp(roughness * mr.g, 0.04, 1.0);
	float met = clamp(metallic * mr.b, 0.0, 1.0);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 env = r.y >= 0.0 ? mix(sky_horizon, sky_top, pow(abs(r.y), 0.6)) : mix(ground_horizon, ground_bottom, pow(abs(-r.y), 0.6));
	vec3 avg = (sky_top + sky_horizon + ground_horizon + ground_bottom) * 0.25;
	env = mix(env, avg, rough * rough);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 f0 = mix(vec3(0.04), alb, met);
	vec3 fres = f0 + (max(vec3(1.0 - rough), f0) - f0) * pow(abs(1.0 - nv), 5.0);
	ALBEDO = add_space(env * fres * strength);
	ALPHA = 1.0;
}
