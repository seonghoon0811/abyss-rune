// 바닥: 세계 좌표(x,z)로 질감을 깐다. 질감 A 위에 잡음 모양으로 질감 B(이끼·흙 등)를 섞고,
// 아주 큰 잡음으로 밝기를 흔들어 반복 무늬가 덜 보이게 한다.
// 화면 전체를 덮는 셰이더라 가볍게: 잡음은 계산하지 않고 미리 만든 그림(noise_rg.png) 한 장에서 읽고,
// 거칠기는 고정값(어두운 장면에서 차이가 거의 안 보임).
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D albedo_b : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float scale_a = 3.0;      // 질감 한 장이 덮는 길이(m)
uniform float scale_b = 4.0;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float mix_b = 0.0;        // 0 = B 안 씀, 1에 가까울수록 B가 넓게
uniform float mix_size = 14.0;    // 섞임 얼룩 크기(m)
uniform float macro = 0.22;       // 큰 얼룩 밝기 차이
uniform float normal_depth = 1.0;
uniform float roughness = 0.9;

varying vec2 wxz;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 uva = wxz / scale_a;
	vec3 col = texture(albedo_a, uva).rgb * tint_a;
	vec3 nrm = texture(normal_a, uva).rgb;
	float n = texture(noise_rg, wxz / (mix_size * 8.0)).r;
	float m = mix_b > 0.0 ? smoothstep(0.62 - mix_b * 0.45, 0.78 - mix_b * 0.45, n) : 0.0;
	if (m > 0.004) {
		vec2 uvb = wxz / scale_b;
		col = mix(col, texture(albedo_b, uvb).rgb * tint_b, m);
		nrm = mix(nrm, texture(normal_b, uvb).rgb, m);
	}
	float big = texture(noise_rg, wxz / 260.0).g;
	ALBEDO = col * mix(1.0 - macro, 1.0 + macro * 0.35, big);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
}
