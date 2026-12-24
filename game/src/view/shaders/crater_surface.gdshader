// 내려찍은 자리 땅(g1.3.56) — 웹(Compatibility) 그리기 방식용. Forward+에서는 같은 그림을 Decal로 바닥에 투영한다.
// 그림(tools/fx/build_crater.py): 색·덮임, 법선(OpenGL), 가림·거칠기. 빛을 받는(lit) 판이라 횃불·내 등불에 패인 자리 그늘이 생긴다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float fade = 1.0;

void fragment() {
	vec4 a = texture(albedo_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = a.rgb * vec3(0.5, 0.42, 0.34);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	AO = orm.r;
	ROUGHNESS = orm.g;
	ALPHA = a.a * fade;
}
