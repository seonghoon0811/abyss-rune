// 지도 바깥 바닥판(필드): 화면 가장자리를 넓게 덮으므로 가장 싸게 — 질감 한 장 + 법선 + 큰 얼룩, 질감 섞기·가장자리 자르기 없음.
// 안쪽 바닥보다 나중에 그려(render_priority -1) 이미 덮인 화소는 깊이 검사에서 바로 버려진다.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float scale_a = 3.2;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform float macro = 0.3;
uniform float saturation = 0.3;
uniform float roughness = 0.95;

varying vec2 wxz;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = wxz / scale_a;
	vec3 col = texture(albedo_a, uv).rgb * tint_a;
	NORMAL_MAP = texture(normal_a, uv).rgb;
	float big = texture(noise_rg, wxz / 260.0).g;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	ALBEDO = col * mix(1.0 - macro, 1.0 + macro * 0.35, big);
	ROUGHNESS = roughness;
}
